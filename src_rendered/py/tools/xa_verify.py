# [Alien pure view (python) | 741 fns, 0 structs | 27 effectful]
# effects: pmap=2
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Hygienic Result short-circuiting binder: (cons t val) continues, (cons nil err) returns early.
# macro
def xan_let_ok(bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xan-let-ok"), tail(bnds), *body]]]]

# Discovered pure macro (via alien-fmt --discover-macros)
# Construct a (cons nil msg) error Result by concatenating two string fragments.
# macro
def xan_err_cat(a, b):
    return [sym("cons"), None, [sym("cat"), a, b]]

# Type aliases for common native verifier container, result, and predicate shapes.
type XanStrList = list[str]

type XanSymList = list[str]

type XanIntList = list[int]

type XanStrMap = dict[str, str]

type XanStrSet = dict[str, bool]

type XanSymSet = dict[str, bool]

type XanIntSet = dict[int, bool]

type XanIntUSet = dict[int, bool]

type XanIntAnyUMap = dict[int, Any]

type XanIntCntUMap = dict[int, int]

type XanAnyUMap = dict[Any, Any]

type XanStrPair = tuple[str, str]

type XanResPair = tuple[bool, Any]

type XanRes[A] = tuple[bool, A]

type XanPred[A] = Callable[[A], bool]

# Write text to stdout without duplicating a trailing newline.
# !caps: !io
def xan_write_stdout(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, -1), 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# Write text to stderr, falling back to stdout if /dev/stderr is absent.
# !caps: (!io !fs-ro)
def xan_write_stderr(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        if al_num_eq(al_at(s, -1), 10):
            return print_err(al_sub(s, 0, al_wrap((n - 1))))
        else:
            return print_err(s)
    else:
        return xan_write_stdout(s)

# Print a formatted alien-verify CLI error to stderr and return exit code 1.
# !caps: (!io !fs-ro)
def xan_err(msg: str) -> int:
    xan_write_stderr(("alien-verify: error: " + msg + "\n"))
    return 1

# Tail-recursively prepend reversed list elements onto a tail without stack growth.
def xan_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xan_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Concatenate two lists in O(n) via tail-recursive reverse-append.
def xan_append_fast[A](xs: list[A], ys: list[A]) -> list[A]:
    return xan_rev_append(reverse(xs), ys)

# Tail-recursively verify that every element of a list satisfies a predicate function.
def xan_list_all_p[A](pred: XanPred[A], xs: list[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xan_list_all_p(pred, tail(xs))
    else:
        return None

# Tail-recursively transform each list element through a pure function into a reversed accumulator.
def xan_list_map_rev[A, B](f: Callable[[A], B], xs: list[A], acc: list[B]) -> list[B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xan_list_map_rev(f, tail(xs), cons(f(head(xs)), acc))

# Map a pure function over a list in linear time preserving element order.
def xan_list_map[A, B](f: Callable[[A], B], xs: list[A]) -> list[B]:
    return xan_list_map_rev(f, xs, None)

# Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
def xan_proper_list_len_loop(xs: Any, acc: int) -> int:
    if (xs is None):
        return acc
    elif pairp(xs):
        return xan_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Return the length of a proper list, or -1 if improper/dotted.
def xan_proper_list_len(xs: Any) -> int:
    return xan_proper_list_len_loop(xs, 0)

# Return true if a value is a proper nil-terminated list.
def xan_proper_list_p(xs: Any) -> bool:
    return al_bool((xan_proper_list_len(xs) >= 0))

# Verify that every element of a proper list is a symbol.
def xan_all_symbols_p(xs: Any) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and symbolp(head(xs))):
        return xan_all_symbols_p(tail(xs))
    else:
        return None

# Validate the 5-element shape, non-boolean symbol name, and variable list of a law/verify-theorem form.
def xan_law_form_valid_p(f):
    return (
        (
            (
                (xan_all_symbols_p(nth(2, f)) if (not al_eq(head(tail(f)), True)) else None)
                if (not (head(tail(f)) is None))
                else None
            )
            if symbolp(head(tail(f)))
            else None
        )
        if al_num_eq(xan_proper_list_len(f), 5)
        else None
    )

# Compute exact BigInt absolute value for GCD and linear-combination weights.
def xan_abs(n):
    if (n < 0):
        return (0 - n)
    else:
        return n

# Euclidean GCD loop over non-negative exact BigInts for Chvatal-Gomory cuts.
def xan_gcd_loop(a, b):
    if al_num_eq(b, 0):
        return a
    else:
        return xan_gcd_loop(b, (a % b))

# Compute the non-negative exact BigInt greatest common divisor of two integers.
def xan_gcd(a, b):
    aa = xan_abs(a)
    bb = xan_abs(b)
    if al_num_eq(aa, 0):
        return bb
    elif al_num_eq(bb, 0):
        return aa
    else:
        return xan_gcd_loop(aa, bb)

# Exact ceiling division for d > 0 using Alien's exact floor division / and mod
def xan_ceil_div(a, d):
    q = al_div(a, d)
    r = (a % d)
    if al_num_eq(r, 0):
        return q
    else:
        return (q + 1)

# Return true if a filesystem path exists and is not a directory according to sys-stat.
# !caps: !fs-ro
def xan_regular_file_p(path: str) -> bool:
    st = sys_stat(path)
    return (al_bool((not (st is None))) and al_bool((not al_truthy(nth(3, st)))))

# Format a nanosecond duration as milliseconds with one decimal place.
def xan_format_ms(dt_ns) -> str:
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Recognize a literal byte prefix without an interpreted per-byte loop.
def xan_str_starts_with_p(s: str, pfx: str) -> bool:
    return string_eq_at(s, 0, pfx)

# Return true if a literal byte substring is present.
def xan_str_contains_p(hay: str, needle: str) -> bool:
    return al_bool((string_find(hay, needle, 0) >= 0))

# Join fragments without allocating a second list for separators.
def xan_join(items: XanStrList, sep: str) -> str:
    return string_join(items, sep)

# Escape quotes, backslashes, and control characters for --json diagnostic output.
def xan_json_esc_loop(s: str, i: int, n: int, acc: XanStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        return xan_json_esc_loop(s, al_wrap((i + 1)), n, cons(
            ("\\\"" if al_num_eq(c, 34) else ("\\\\" if al_num_eq(c, 92) else ("\\n" if al_num_eq(c, 10) else ("\\r" if al_num_eq(c, 13) else ("\\t" if al_num_eq(c, 9) else (" " if (c < 32) else string_ref(s, i))))))),
            acc
        ))

# Format a string as a JSON-escaped double-quoted string literal.
def xan_json_str(s: str) -> str:
    return ("\"" + xan_json_esc_loop(s, 0, al_len(s), None) + "\"")

# Convert vector elements from high to low index into a list.
def xan_vec_to_list_loop[A](v: list[A], i: int, acc: list[A]) -> list[A]:
    if (i < 0):
        return acc
    else:
        return xan_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_at(v, i), acc))

# Convert a vector literal into a list for AST scanning.
def xan_vec_to_list[A](v: list[A]) -> list[A]:
    return xan_vec_to_list_loop(v, al_wrap((al_len(v) - 1)), None)

# Runtime exact domain bounds (matching compiled Alien runtime & xa_lean)
def xan_fx_min():
    return (0 - 1152921504606846976)

# Return Alien's maximum signed 61-bit tagged fixnum (2^60 - 1).
def xan_fx_max():
    return 1152921504606846975

# Return the minimum signed 64-bit integer (-2^63) for raw struct fields and packed i64 lanes.
def xan_i64_raw_min():
    return (0 - 9223372036854775808)

# Return the maximum signed 64-bit integer (2^63 - 1) for raw struct fields and packed i64 lanes.
def xan_i64_raw_max():
    return 9223372036854775807

# Return the maximum sound runtime container length bound (2^47).
def xan_vlen_max():
    return 140737488355328

# Return the minimum signed 32-bit element value (-2^31) for i32-vec bounds.
def xan_i32_min():
    return (0 - 2147483648)

# Return the maximum signed 32-bit element value (2^31 - 1) for i32-vec bounds.
def xan_i32_max():
    return 2147483647

# Return the runtime maximum element count cap for i64-vec and f64-vec allocations.
def xan_i64vec_cap():
    return 33554432

# Return the runtime maximum element count cap for i32-vec allocations.
def xan_i32vec_cap():
    return 134217724

# Return the runtime maximum element count cap for f32-vec allocations.
def xan_f32vec_cap():
    return 134217724

# Return the runtime maximum element count cap for u8-vec allocations.
def xan_u8vec_cap():
    return 268435456

# Source reader.  The verifier MUST read a program exactly as the compiler does, so it uses pure `try-parse-lisp` (the
# compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, bare-`.` dotted tails, f64 literals,
# ASCII case folding of symbols) instead of a private re-implementation.  The earlier private tokenizer did not know `|...|`
# (so `|a b|`, `|;|` or `|"|` desynchronised it from the compiler, and a program could be verified against a different
# AST than the one compiled) and read `1.5` as a symbol.  f64 values have no faithful model in the integer/Lean encoding, so a
# float literal anywhere in the source (code or quoted data) is rejected rather than modelled (`|1.5|` is a symbol, not a
# float literal, and is accepted).
def xan_has_f64_p(stk: list[Any]) -> bool:
    if (stk is None):
        return None
    else:
        x = head(stk)
        rest = tail(stk)
        if f64p(x):
            return True
        elif pairp(x):
            return xan_has_f64_p(cons(head(x), cons(tail(x), rest)))
        elif vecp(x):
            return xan_has_f64_p(xan_rev_append(reverse(xan_vec_to_list(x)), rest))
        else:
            return xan_has_f64_p(rest)

# Parses Alien source with pure `try-parse-lisp` without `!try`, reporting syntax and f64-literal errors as `(nil . msg)`.
def xan_parse_lisp(src: str) -> XanResPair:
    r = try_parse_lisp(src)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return cons(None, ("parse error: " + str(al_at(r, 1))))
    elif al_truthy(xan_has_f64_p([al_at(r, 1)])):
        return cons(
            None,
            "float literal is not modelled by the native verifier (f64 values are unmodelled; verification fails closed)"
        )
    else:
        return cons(True, al_at(r, 1))

# Recognize mutable/linear container base types that permit a leading '!' uniqueness sigil.
def xan_bang_base_p(s):
    return (
        al_equal(s, "vec") or
        (
            al_equal(s, "map") or
            (
                al_equal(s, "i64-vec") or
                (
                    al_equal(s, "f64-vec") or
                    (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or al_equal(s, "u8-vec")))
                )
            )
        )
    )

# Strip a valid leading '!' uniqueness prefix from a container type name and lowercase it.
def xan_unbang_type_str(sym_2):
    s = string_downcase((str(sym_2) if symbolp(sym_2) else sym_2))
    if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
        base = al_sub(s, 1, al_len(s))
        if al_truthy(xan_bang_base_p(base)):
            return base
        else:
            return s
    else:
        return s

# Recognize reserved built-in type and keyword names forbidden as type parameter or alias names.
def xan_builtin_type_name_p(s):
    return (
        al_equal(s, "any") or
        (
            al_equal(s, "val") or
            (
                al_equal(s, "t") or
                (
                    al_equal(s, "nil") or
                    (
                        al_equal(s, "_") or
                        (
                            al_equal(s, "i64") or
                            (
                                al_equal(s, "int") or
                                (
                                    al_equal(s, "fixnum") or
                                    (
                                        al_equal(s, "f64") or
                                        (
                                            al_equal(s, "float") or
                                            (
                                                al_equal(s, "bool") or
                                                (
                                                    al_equal(s, "boolean") or
                                                    (
                                                        al_equal(s, "str") or
                                                        (
                                                            al_equal(s, "string") or
                                                            (
                                                                al_equal(s, "sym") or
                                                                (
                                                                    al_equal(s, "symbol") or
                                                                    (
                                                                        al_equal(s, "slice") or
                                                                        (
                                                                            al_equal(s, "f64-vec") or
                                                                            (
                                                                                al_equal(s, "i64-vec") or
                                                                                (
                                                                                    al_equal(s, "f32-vec") or
                                                                                    (
                                                                                        al_equal(s, "i32-vec") or
                                                                                        (
                                                                                            al_equal(s, "u8-vec") or
                                                                                            (
                                                                                                al_equal(s, "vec") or
                                                                                                (
                                                                                                    al_equal(s, "vector") or
                                                                                                    (
                                                                                                        al_equal(s, "pvec") or
                                                                                                        (
                                                                                                            al_equal(s, "map") or
                                                                                                            (
                                                                                                                al_equal(s, "pid") or
                                                                                                                (
                                                                                                                    al_equal(s, "pair") or
                                                                                                                    (
                                                                                                                        al_equal(s, "list") or
                                                                                                                        (
                                                                                                                            al_equal(s, "fn") or
                                                                                                                            (
                                                                                                                                al_equal(s, "function") or
                                                                                                                                (
                                                                                                                                    al_equal(s, "?") or
                                                                                                                                    (
                                                                                                                                        al_equal(s, "tuple") or
                                                                                                                                        (
                                                                                                                                            al_equal(s, "future") or
                                                                                                                                            (
                                                                                                                                                al_equal(s, "values") or
                                                                                                                                                (
                                                                                                                                                    al_equal(s, "struct") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(s, "defstruct") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(s, "data") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(s, "type") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(s, "module") or
                                                                                                                                                                    (al_equal(s, "import") or (al_equal(s, "export") or al_equal(s, "__xan_nom")))
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check whether a symbol names a built-in Alien primitive or container type.
def xan_known_prim_type_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        s = xan_unbang_type_str(sym_2)
        return (
            al_equal(s, "i64") or
            (
                al_equal(s, "int") or
                (
                    al_equal(s, "fixnum") or
                    (
                        al_equal(s, "f64") or
                        (
                            al_equal(s, "float") or
                            (
                                al_equal(s, "bool") or
                                (
                                    al_equal(s, "boolean") or
                                    (
                                        al_equal(s, "str") or
                                        (
                                            al_equal(s, "string") or
                                            (
                                                al_equal(s, "sym") or
                                                (
                                                    al_equal(s, "symbol") or
                                                    (
                                                        al_equal(s, "slice") or
                                                        (
                                                            al_equal(s, "f64-vec") or
                                                            (
                                                                al_equal(s, "i64-vec") or
                                                                (
                                                                    al_equal(s, "f32-vec") or
                                                                    (
                                                                        al_equal(s, "i32-vec") or
                                                                        (
                                                                            al_equal(s, "u8-vec") or
                                                                            (
                                                                                al_equal(s, "vec") or
                                                                                (
                                                                                    al_equal(s, "vector") or
                                                                                    (
                                                                                        al_equal(s, "pvec") or
                                                                                        (
                                                                                            al_equal(s, "map") or
                                                                                            (
                                                                                                al_equal(s, "pid") or
                                                                                                (
                                                                                                    al_equal(s, "any") or
                                                                                                    (
                                                                                                        al_equal(s, "val") or
                                                                                                        (
                                                                                                            al_equal(s, "list") or
                                                                                                            (
                                                                                                                al_equal(s, "pair") or
                                                                                                                (al_equal(s, "fn") or (al_equal(s, "function") or al_equal(s, "future")))
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Return true if a token is the '->' return-type separator symbol.
def xan_arrow_sym_p(x):
    return (symbolp(x) and al_equal(str(x), "->"))

# Return true if a symbol begins with '!' (capability annotation or uniqueness sigil).
def xan_sym_bang_p(x):
    return (
        (lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Validate a lowercased capability name against Alien's static capability set.
def xan_cap_name_valid_p(low):
    return (
        al_equal(low, "io") or
        (
            al_equal(low, "fs-ro") or
            (
                al_equal(low, "fs-rw") or
                (
                    al_equal(low, "fs") or
                    (
                        al_equal(low, "net") or
                        (
                            al_equal(low, "exec") or
                            (
                                al_equal(low, "actors") or
                                (al_equal(low, "jit") or (al_equal(low, "try") or al_equal(low, "dyn")))
                            )
                        )
                    )
                )
            )
        )
    )

# Recognize an effect variable (!e): '!' followed by a non-builtin-cap, non-pure, non-unique-base name.
def xan_eff_var_p(x):
    return (
        (
            (
                (
                    lambda raw:
                        (
                            (
                                (
                                    (
                                        lambda low:
                                            (
                                                al_bool((not al_equal(low, "pure"))) and
                                                (
                                                    al_bool((not al_truthy(xan_cap_name_valid_p(low)))) and
                                                    al_bool((not al_truthy(xan_bang_base_p(low))))
                                                )
                                            )
                                    )(string_downcase(al_sub(raw, 1, al_len(raw))))
                                    if (not al_truthy(xan_has_slash_p(raw)))
                                    else None
                                )
                                if al_num_eq(al_at(raw, 0), 33)
                                else None
                            )
                            if (al_len(raw) > 1)
                            else None
                        )
                )(str(x))
                if (not al_eq(x, True))
                else None
            )
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# Detect whether a header token is a capability annotation (!cap or (!cap ...)).
def xan_cap_form_p(c0):
    return al_or(xan_sym_bang_p(c0), lambda: (xan_sym_bang_p(head(c0)) if pairp(c0) else None))

# Parse a single capability symbol or in-scope effect variable, rejecting removed !pure and undeclared effects.
def xan_parse_one_cap(sym_2, ep_set):
    if (not symbolp(sym_2)):
        return xan_err_cat("Unknown capability annotation: ", str(sym_2))
    else:
        raw = str(sym_2)
        if ((al_len(raw) < 2) or (not al_num_eq(al_at(raw, 0), 33))):
            return xan_err_cat("Unknown capability annotation: ", raw)
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            if al_equal(low, "pure"):
                return cons(None, "Capability error: functions are pure by default; !pure is removed")
            elif al_truthy(xan_cap_name_valid_p(low)):
                return cons(True, low)
            elif (al_truthy(xan_eff_var_p(sym_2)) and (not (ep_set is None)) and (sym_2 in ep_set)):
                return cons(True, string_downcase(raw))
            else:
                return xan_err_cat("Unknown capability annotation: ", raw)

# Validate and format a parenthesized list of capability annotations and in-scope effect variables.
def xan_parse_cap_list_loop(xs, hasother, acc, ep_set):
    if (xs is None):
        if (hasother is None):
            return cons(None, "Unknown capability annotation: empty capability list")
        else:
            return cons(True, [sym("effect"), None, bytes_concat(reverse(cons(")", acc)))])
    elif (not pairp(xs)):
        return cons(None, "Unknown capability annotation: invalid capability list")
    else:
        return xan_let_ok((pr(xan_parse_one_cap(head(xs), ep_set)))(), (
            lambda sep:
                (
                    lambda nacc:
                        xan_parse_cap_list_loop(tail(xs), True, nacc, ep_set)
                )(cons(str(head(xs)), cons(sep, acc)))
        )(("" if (tail(acc) is None) else " ")))

# Parse a function header capability clause into (vec cap-mode cap-err cap-spec).
def xan_parse_fn_cap_spec(c0, ep_set):
    if symbolp(c0):
        pr = xan_parse_one_cap(c0, ep_set)
        if (head(pr) is None):
            return [sym("effect"), tail(pr), str(c0)]
        else:
            return [sym("effect"), None, str(c0)]
    elif (pairp(c0) and al_truthy(xan_proper_list_p(c0))):
        res = xan_parse_cap_list_loop(c0, None, ["("], ep_set)
        if (head(res) is None):
            return [sym("effect"), tail(res), ""]
        else:
            return tail(res)
    else:
        return [sym("effect"), "Unknown capability annotation: invalid capability spec", ""]

# Validate every item in a non-empty (fn (...) R (!c1 !e ...)) effect list (rejecting !pure and undeclared !e).
def xan_valid_fn_eff_list_p(xs, ep_set):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    else:
        c = head(xs)
        if (not symbolp(c)):
            return None
        else:
            raw = str(c)
            if ((al_len(raw) < 2) or (not al_num_eq(al_at(raw, 0), 33))):
                return None
            else:
                low = string_downcase(al_sub(raw, 1, al_len(raw)))
                if (al_truthy(xan_cap_name_valid_p(low)) or
                    (al_truthy(xan_eff_var_p(c)) and (not (ep_set is None)) and (c in ep_set))):
                    return xan_valid_fn_eff_list_p(tail(xs), ep_set)
                else:
                    return None

# Validate the 3rd effect argument of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e ...).
def xan_valid_fn_eff_p(eff, ep_set):
    if (eff is None):
        return True
    elif symbolp(eff):
        raw = str(eff)
        if ((al_len(raw) < 2) or (not al_num_eq(al_at(raw, 0), 33))):
            return None
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            return (
                True
                if al_equal(low, "pure")
                else al_or(
                    xan_cap_name_valid_p(low),
                    lambda: (
                        (al_bool((not (ep_set is None))) and al_bool((eff in ep_set)))
                        if al_truthy(xan_eff_var_p(eff))
                        else None
                    )
                )
            )
    elif (pairp(eff) and al_truthy(xan_proper_list_p(eff))):
        return xan_valid_fn_eff_list_p(eff, ep_set)
    else:
        return None

# Compare two strings lexicographically by byte value for deterministic effect-set canonicalization.
def xan_str_lt_loop(a, b, i, na, nb):
    if ((i >= na) and (i >= nb)):
        return None
    elif (i >= na):
        return True
    elif (i >= nb):
        return None
    elif (al_at(a, i) < al_at(b, i)):
        return True
    elif (al_at(a, i) > al_at(b, i)):
        return None
    else:
        return xan_str_lt_loop(a, b, al_wrap((i + 1)), na, nb)

# Insert a lowercased effect name into a strictly sorted deduplicated list.
def xan_insert_str_sorted(s, xs):
    if (xs is None):
        return [s]
    elif al_equal(s, head(xs)):
        return xs
    elif al_truthy(xan_str_lt_loop(s, head(xs), 0, al_len(s), al_len(head(xs)))):
        return cons(s, xs)
    else:
        return cons(head(xs), xan_insert_str_sorted(s, tail(xs)))

# Fold a list of validated effect tokens into a sorted deduplicated list of lowercased effect names.
def xan_norm_fn_eff_list(xs, acc):
    if (xs is None):
        return acc
    else:
        return xan_norm_fn_eff_list(tail(xs), xan_insert_str_sorted(string_downcase(str(head(xs))), acc))

# Normalize a validated (fn ...) effect annotation to nil (pure) or a canonical sorted effect-name list.
def xan_norm_fn_eff(eff):
    if (eff is None):
        return None
    elif symbolp(eff):
        s = string_downcase(str(eff))
        if al_equal(s, "!pure"):
            return None
        else:
            return [s]
    elif pairp(eff):
        return xan_norm_fn_eff_list(eff, None)
    else:
        return None

# Recognize the ':when' guard keyword inside match clauses.
def xan_when_kw_p(x):
    return (symbolp(x) and al_equal(string_downcase(str(x)), ":when"))

# Decompose a match clause into validity flag, pattern, optional :when guard, and body expressions.
def xan_split_match_clause(cl):
    if ((not pairp(cl)) or (not al_truthy(xan_proper_list_p(cl)))):
        return [None, None, None, None, None]
    else:
        pat = head(cl)
        rest = tail(cl)
        if (pairp(rest) and al_truthy(xan_when_kw_p(head(rest)))):
            if (pairp(tail(rest)) and pairp(tail(tail(rest)))):
                return [True, pat, True, nth(1, rest), tail(tail(rest))]
            else:
                return [None, None, None, None, None]
        elif (rest is None):
            return [None, None, None, None, None]
        else:
            return [True, pat, None, True, rest]

# Recognize all Alien special forms and top-level keywords that cannot be redefined or used as bare values.
def xan_special_head_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("quote")):
        return True
    elif al_equal(__xar_case_k, sym("__xa_vec_lit")):
        return True
    elif al_equal(__xar_case_k, sym("__xan_float")):
        return True
    elif al_equal(__xar_case_k, sym("if")):
        return True
    elif al_equal(__xar_case_k, sym("let")):
        return True
    elif al_equal(__xar_case_k, sym("par-let")):
        return True
    elif al_equal(__xar_case_k, sym("let*")):
        return True
    elif al_equal(__xar_case_k, sym("mv-let")):
        return True
    elif al_equal(__xar_case_k, sym("bind")):
        return True
    elif al_equal(__xar_case_k, sym("values")):
        return True
    elif al_equal(__xar_case_k, sym("progn")):
        return True
    elif al_equal(__xar_case_k, sym("with-arena")):
        return True
    elif al_equal(__xar_case_k, sym("and")):
        return True
    elif al_equal(__xar_case_k, sym("or")):
        return True
    elif al_equal(__xar_case_k, sym("cond")):
        return True
    elif al_equal(__xar_case_k, sym("case")):
        return True
    elif al_equal(__xar_case_k, sym("match")):
        return True
    elif al_equal(__xar_case_k, sym("lambda")):
        return True
    elif al_equal(__xar_case_k, sym("->>")):
        return True
    elif al_equal(__xar_case_k, sym("def")):
        return True
    elif al_equal(__xar_case_k, sym("defun")):
        return True
    elif al_equal(__xar_case_k, sym("def-")):
        return True
    elif al_equal(__xar_case_k, sym("defun-local")):
        return True
    elif al_equal(__xar_case_k, sym("struct")):
        return True
    elif al_equal(__xar_case_k, sym("defstruct")):
        return True
    elif al_equal(__xar_case_k, sym("data")):
        return True
    elif al_equal(__xar_case_k, sym("law")):
        return True
    elif al_equal(__xar_case_k, sym("bidi-law")):
        return True
    elif al_equal(__xar_case_k, sym("verify-theorem")):
        return True
    elif al_equal(__xar_case_k, sym("module")):
        return True
    elif al_equal(__xar_case_k, sym("import")):
        return True
    elif al_equal(__xar_case_k, sym("export")):
        return True
    elif al_equal(__xar_case_k, sym("requires")):
        return True
    elif al_equal(__xar_case_k, sym("ensures")):
        return True
    elif al_equal(__xar_case_k, sym("decreases")):
        return True
    else:
        return None

# Recognize all top-level and module-level function definition heads.
def xan_def_head_p(hd):
    return (
        al_eq(hd, sym("def")) or
        (al_eq(hd, sym("defun")) or (al_eq(hd, sym("def-")) or al_eq(hd, sym("defun-local"))))
    )

# Recognize pure special forms permitted inside verified pure expressions.
def xan_pure_special_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("quote")):
        return True
    elif al_equal(__xar_case_k, sym("__xa_vec_lit")):
        return True
    elif al_equal(__xar_case_k, sym("__xan_float")):
        return True
    elif al_equal(__xar_case_k, sym("if")):
        return True
    elif al_equal(__xar_case_k, sym("let")):
        return True
    elif al_equal(__xar_case_k, sym("par-let")):
        return True
    elif al_equal(__xar_case_k, sym("let*")):
        return True
    elif al_equal(__xar_case_k, sym("mv-let")):
        return True
    elif al_equal(__xar_case_k, sym("bind")):
        return True
    elif al_equal(__xar_case_k, sym("values")):
        return True
    elif al_equal(__xar_case_k, sym("progn")):
        return True
    elif al_equal(__xar_case_k, sym("with-arena")):
        return True
    elif al_equal(__xar_case_k, sym("and")):
        return True
    elif al_equal(__xar_case_k, sym("or")):
        return True
    elif al_equal(__xar_case_k, sym("cond")):
        return True
    elif al_equal(__xar_case_k, sym("case")):
        return True
    elif al_equal(__xar_case_k, sym("match")):
        return True
    elif al_equal(__xar_case_k, sym("lambda")):
        return True
    else:
        return None

# Identify effectful, mutating, concurrency, dynamic-dispatch, and unmodeled float-reduction ops forbidden in pure code.
def xan_impure_op_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        raw = string_downcase(str(sym_2))
        s = (
            al_sub(raw, 7, al_len(raw))
            if ((al_len(raw) > 7) and al_equal(al_sub(raw, 0, 7), "__xa_b_"))
            else raw
        )
        return (
            al_equal(s, "defvar") or
            (
                al_equal(s, "setq") or
                (
                    al_equal(s, "while") or
                    (
                        al_equal(s, "print") or
                        (
                            al_equal(s, "print-err") or
                            (
                                al_equal(s, "write-stdout") or
                                (
                                    al_equal(s, "read-file") or
                                    (
                                        al_equal(s, "write-file") or
                                        (
                                            al_equal(s, "append-file") or
                                            (
                                                al_equal(s, "bytes-write-file") or
                                                (
                                                    al_equal(s, "bytes-patch-u32") or
                                                    (
                                                        al_equal(s, "read-line") or
                                                        (
                                                            al_equal(s, "mmap-file") or
                                                            (
                                                                al_equal(s, "cli-args") or
                                                                (
                                                                    al_equal(s, "spawn") or
                                                                    (
                                                                        al_equal(s, "pmap") or
                                                                        (
                                                                            al_equal(s, "pmap-vec") or
                                                                            (
                                                                                al_equal(s, "pfold") or
                                                                                (
                                                                                    al_equal(s, "par-run") or
                                                                                    (
                                                                                        al_equal(s, "future") or
                                                                                        (
                                                                                            al_equal(s, "force") or
                                                                                            (
                                                                                                al_equal(s, "futurep") or
                                                                                                (
                                                                                                    al_equal(s, "spawn-future") or
                                                                                                    (
                                                                                                        al_equal(s, "await") or
                                                                                                        (
                                                                                                            al_equal(s, "self") or
                                                                                                            (
                                                                                                                al_equal(s, "send") or
                                                                                                                (
                                                                                                                    al_equal(s, "recv") or
                                                                                                                    (
                                                                                                                        al_equal(s, "recv-timeout") or
                                                                                                                        (
                                                                                                                            al_equal(s, "monitor") or
                                                                                                                            (
                                                                                                                                al_equal(s, "make-pid") or
                                                                                                                                (
                                                                                                                                    al_equal(s, "xa-write-elf-raw") or
                                                                                                                                    (
                                                                                                                                        al_equal(s, "xa-try") or
                                                                                                                                        (
                                                                                                                                            al_equal(s, "error") or
                                                                                                                                            (
                                                                                                                                                al_equal(s, "return-val") or
                                                                                                                                                (
                                                                                                                                                    al_equal(s, "catch-return") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(s, "apply") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(s, "funcall") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(s, "sys-argv") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(s, "sys-stat") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(s, "sys-lstat") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(s, "sys-readlink") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(s, "sys-getcwd") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(s, "sys-mkdir") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(s, "sys-rename") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(s, "sys-unlink") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(s, "sys-time-ns") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(s, "sys-readdir") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(s, "sys-exec") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(s, "proc-spawn") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(s, "proc-write") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(s, "proc-read-line") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(s, "proc-wait") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(s, "unix-listen") or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(s, "unix-accept") or
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_equal(s, "unix-connect") or
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_equal(s, "unix-read-line") or
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            al_equal(s, "unix-read-line-bounded") or
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                al_equal(s, "unix-write") or
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    al_equal(s, "unix-write-bounded") or
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        al_equal(s, "unix-close") or
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            al_equal(s, "node-listen") or
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                al_equal(s, "node-connect") or
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    al_equal(s, "xa-jit-call") or
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        al_equal(s, "xa-jit-sandbox") or
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            al_equal(s, "xa-jit-sandbox-stats") or
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_equal(s, "xa-jit-sandbox-isolated") or
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_equal(s, "f64-vec-make") or
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        al_equal(s, "f64-vec-from-list") or
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            al_equal(s, "f64-vec-len") or
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                al_equal(s, "f64-vec-ref") or
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    al_equal(s, "f64-vec-set") or
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        al_equal(s, "f64-vec-add") or
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            al_equal(s, "f64-vec-mul") or
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                al_equal(s, "f64-vec-scale") or
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    al_equal(s, "f64-vec-axpy") or
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        al_equal(s, "f64-vec-dot") or
                                                                                                                                                                                                                                                                                                                        (al_equal(s, "f64-vec-sum") or (al_equal(s, "f32-vec-dot") or al_equal(s, "f32-vec-sum")))
                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Allowlist of pure built-in functions permitted during the static purity audit.
def xan_pure_builtin_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("+")):
        return True
    elif al_equal(__xar_case_k, sym("-")):
        return True
    elif al_equal(__xar_case_k, sym("*")):
        return True
    elif al_equal(__xar_case_k, sym("/")):
        return True
    elif al_equal(__xar_case_k, sym("mod")):
        return True
    elif al_equal(__xar_case_k, sym("fx+")):
        return True
    elif al_equal(__xar_case_k, sym("fx-")):
        return True
    elif al_equal(__xar_case_k, sym("fx*")):
        return True
    elif al_equal(__xar_case_k, sym("fx/")):
        return True
    elif al_equal(__xar_case_k, sym("fxmod")):
        return True
    elif al_equal(__xar_case_k, sym("fxand")):
        return True
    elif al_equal(__xar_case_k, sym("fxor")):
        return True
    elif al_equal(__xar_case_k, sym("fxxor")):
        return True
    elif al_equal(__xar_case_k, sym("fxshl")):
        return True
    elif al_equal(__xar_case_k, sym("fxshr")):
        return True
    elif al_equal(__xar_case_k, sym("<")):
        return True
    elif al_equal(__xar_case_k, sym(">")):
        return True
    elif al_equal(__xar_case_k, sym("<=")):
        return True
    elif al_equal(__xar_case_k, sym(">=")):
        return True
    elif al_equal(__xar_case_k, sym("=")):
        return True
    elif al_equal(__xar_case_k, sym("fx<")):
        return True
    elif al_equal(__xar_case_k, sym("fx>")):
        return True
    elif al_equal(__xar_case_k, sym("fx<=")):
        return True
    elif al_equal(__xar_case_k, sym("fx>=")):
        return True
    elif al_equal(__xar_case_k, sym("fx=")):
        return True
    elif al_equal(__xar_case_k, sym("eq")):
        return True
    elif al_equal(__xar_case_k, sym("equal")):
        return True
    elif al_equal(__xar_case_k, sym("cons")):
        return True
    elif al_equal(__xar_case_k, sym("car")):
        return True
    elif al_equal(__xar_case_k, sym("cdr")):
        return True
    elif al_equal(__xar_case_k, sym("cadr")):
        return True
    elif al_equal(__xar_case_k, sym("cddr")):
        return True
    elif al_equal(__xar_case_k, sym("caar")):
        return True
    elif al_equal(__xar_case_k, sym("cdar")):
        return True
    elif al_equal(__xar_case_k, sym("list")):
        return True
    elif al_equal(__xar_case_k, sym("append")):
        return True
    elif al_equal(__xar_case_k, sym("reverse")):
        return True
    elif al_equal(__xar_case_k, sym("length")):
        return True
    elif al_equal(__xar_case_k, sym("nth")):
        return True
    elif al_equal(__xar_case_k, sym("assoc")):
        return True
    elif al_equal(__xar_case_k, sym("member")):
        return True
    elif al_equal(__xar_case_k, sym("null")):
        return True
    elif al_equal(__xar_case_k, sym("not")):
        return True
    elif al_equal(__xar_case_k, sym("pairp")):
        return True
    elif al_equal(__xar_case_k, sym("numberp")):
        return True
    elif al_equal(__xar_case_k, sym("symbolp")):
        return True
    elif al_equal(__xar_case_k, sym("stringp")):
        return True
    elif al_equal(__xar_case_k, sym("vecp")):
        return True
    elif al_equal(__xar_case_k, sym("pvecp")):
        return True
    elif al_equal(__xar_case_k, sym("mapp")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("f64-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("vec")):
        return True
    elif al_equal(__xar_case_k, sym("vec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("vec-set")):
        return True
    elif al_equal(__xar_case_k, sym("vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("vec-get-or")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-empty")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-len")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-set")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-push")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-get-or")):
        return True
    elif al_equal(__xar_case_k, sym("list-head-or")):
        return True
    elif al_equal(__xar_case_k, sym("try-parse-lisp")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vec-make")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vec-from-list")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vec-set")):
        return True
    elif al_equal(__xar_case_k, sym("i64-vec-sum")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-make")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-from-list")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-set")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-add")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-scale")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-make")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-from-list")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-set")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-add")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-dot")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-sum")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-make")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-from-list")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-set")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-find")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vec-sum")):
        return True
    elif al_equal(__xar_case_k, sym("make-map")):
        return True
    elif al_equal(__xar_case_k, sym("map")):
        return True
    elif al_equal(__xar_case_k, sym("map-get")):
        return True
    elif al_equal(__xar_case_k, sym("map-get-or")):
        return True
    elif al_equal(__xar_case_k, sym("map-put")):
        return True
    elif al_equal(__xar_case_k, sym("map-has")):
        return True
    elif al_equal(__xar_case_k, sym("map-del")):
        return True
    elif al_equal(__xar_case_k, sym("map-len")):
        return True
    elif al_equal(__xar_case_k, sym("get")):
        return True
    elif al_equal(__xar_case_k, sym("get-or")):
        return True
    elif al_equal(__xar_case_k, sym("put")):
        return True
    elif al_equal(__xar_case_k, sym("has")):
        return True
    elif al_equal(__xar_case_k, sym("del")):
        return True
    elif al_equal(__xar_case_k, sym("string-length")):
        return True
    elif al_equal(__xar_case_k, sym("string-append")):
        return True
    elif al_equal(__xar_case_k, sym("cat")):
        return True
    elif al_equal(__xar_case_k, sym("substring")):
        return True
    elif al_equal(__xar_case_k, sym("sub")):
        return True
    elif al_equal(__xar_case_k, sym("char-code-at")):
        return True
    elif al_equal(__xar_case_k, sym("byte")):
        return True
    elif al_equal(__xar_case_k, sym("symbol-to-string")):
        return True
    elif al_equal(__xar_case_k, sym("string-to-symbol")):
        return True
    elif al_equal(__xar_case_k, sym("sym")):
        return True
    elif al_equal(__xar_case_k, sym("number-to-string")):
        return True
    elif al_equal(__xar_case_k, sym("str")):
        return True
    elif al_equal(__xar_case_k, sym("string-to-number")):
        return True
    elif al_equal(__xar_case_k, sym("int")):
        return True
    elif al_equal(__xar_case_k, sym("f64")):
        return True
    elif al_equal(__xar_case_k, sym("len")):
        return True
    elif al_equal(__xar_case_k, sym("at")):
        return True
    else:
        return None

# Return true if a symbol is any reserved special form, pure builtin, or impure builtin.
def xan_reserved_op_p(sym_2):
    return al_or(
        xan_special_head_p(sym_2),
        lambda: al_or(xan_pure_builtin_p(sym_2), lambda: xan_impure_op_p(sym_2))
    )

# Module name validation & flattening
# Validate the leading ASCII letter or underscore of a module-name path segment.
def xan_mod_seg_start_p(c):
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Validate subsequent characters (letter, digit, underscore, hyphen) in a module-name segment.
def xan_mod_seg_char_p(c):
    return al_or(
        xan_mod_seg_start_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Validate dot-separated module name segments (up to 8 segments, no empty segments).
def xan_mod_valid_name_loop(s, i, n, seg_len, seg_cnt):
    if (i >= n):
        return (al_bool((seg_len > 0)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if (al_num_eq(seg_len, 0) or (seg_cnt >= 8)):
                return None
            else:
                return xan_mod_valid_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
        elif al_num_eq(seg_len, 0):
            if al_truthy(xan_mod_seg_start_p(c)):
                return xan_mod_valid_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            else:
                return None
        elif al_truthy(xan_mod_seg_char_p(c)):
            return xan_mod_valid_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        else:
            return None

# Validate module name syntax (1..64 chars, valid dot-separated segments, no path traversal).
def xan_mod_valid_name_p(s):
    return (
        (
            (xan_mod_valid_name_loop(s, 0, al_len(s), 0, 1) if (al_len(s) <= 64) else None)
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Find the index of the final '/' byte in a symbol/module string, or -1 if none.
def xan_last_slash_loop(s, i, last):
    if (i >= al_len(s)):
        return last
    else:
        return xan_last_slash_loop(s, al_wrap((i + 1)), (i if al_num_eq(al_at(s, i), 47) else last))

# Return true if a string contains a '/' qualified-reference separator.
def xan_has_slash_p(s):
    return al_bool((xan_last_slash_loop(s, 0, -1) >= 0))

# Construct the flattened module-qualified symbol <module>__<name>.
def xan_mod_qual_sym(mname, name):
    return string_to_symbol((mname + "__" + name))

# Fast-path check for whether a program contains any top-level module or import forms.
def xan_mod_has_forms_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (al_eq(head(f), sym("module")) or al_eq(head(f), sym("import")))):
            return True
        else:
            return xan_mod_has_forms_p(tail(forms))

# Parse a plain or parameterized struct/data/type header into (name . type-params).
def xan_parse_type_header(hdr):
    if (symbolp(hdr) and (not (hdr is None)) and (not al_eq(hdr, True))):
        return cons(hdr, None)
    elif (pairp(hdr) and
        al_truthy(xan_proper_list_p(hdr)) and
        (xan_proper_list_len(hdr) >= 2) and
        symbolp(head(hdr)) and
        (not (head(hdr) is None)) and
        (not al_eq(head(hdr), True)) and
        al_truthy(xan_all_symbols_p(tail(hdr)))):
        return hdr
    else:
        return None

# Parse a plain or polymorphic def/defun/def- header into (name . type-params).
def xan_parse_def_header(hdr):
    return xan_parse_type_header(hdr)

# Tail-recursively validate generic/function type parameters against builtins, sigils, slashes, and duplicates.
def xan_validate_tparams_loop(tps, seen, ctx):
    if (tps is None):
        return cons(True, None)
    else:
        tp = head(tps)
        if ((not symbolp(tp)) or (tp is None) or al_eq(tp, True)):
            return cons(None, ("Invalid type parameter in " + ctx + ": " + str(tp)))
        else:
            raw = str(tp)
            low = string_downcase(raw)
            if (al_num_eq(al_len(raw), 0) or
                al_num_eq(al_at(raw, 0), 33) or
                al_truthy(xan_has_slash_p(raw)) or
                al_truthy(xan_builtin_type_name_p(low))):
                return cons(None, ("Invalid type parameter '" + raw + "' in " + ctx))
            elif (low in seen):
                return cons(None, ("Duplicate type parameter '" + low + "' in " + ctx))
            else:
                return xan_validate_tparams_loop(tail(tps), map_put(seen, low, True), ctx)

# Validate a list of type parameter symbols for struct, data, or type alias declarations (rejecting !e).
def xan_validate_tparams(tps, ctx):
    return xan_validate_tparams_loop(tps, {}, ctx)

# Tail-recursively split and validate polymorphic function header params into value type params and !e effect params.
def xan_split_def_params_loop(ps, seen_tp, seen_ep, tps, eps, ctx):
    if (ps is None):
        return cons(True, cons(reverse(tps), reverse(eps)))
    else:
        p = head(ps)
        if ((not symbolp(p)) or (p is None) or al_eq(p, True)):
            return cons(None, ("Invalid parameter in " + ctx + ": " + str(p)))
        else:
            raw = str(p)
            low = string_downcase(raw)
            if ((al_len(raw) > 0) and al_num_eq(al_at(raw, 0), 33)):
                if (not al_truthy(xan_eff_var_p(p))):
                    return cons(None, ("Invalid effect parameter '" + raw + "' in " + ctx))
                elif (low in seen_ep):
                    return cons(None, ("Duplicate effect parameter '" + low + "' in " + ctx))
                else:
                    return xan_split_def_params_loop(tail(ps), seen_tp, map_put(seen_ep, low, True), tps, cons(p, eps), ctx)
            elif (al_num_eq(al_len(raw), 0) or
                al_truthy(xan_has_slash_p(raw)) or
                al_truthy(xan_builtin_type_name_p(low))):
                return cons(None, ("Invalid type parameter '" + raw + "' in " + ctx))
            elif (low in seen_tp):
                return cons(None, ("Duplicate type parameter '" + low + "' in " + ctx))
            else:
                return xan_split_def_params_loop(tail(ps), map_put(seen_tp, low, True), seen_ep, cons(p, tps), eps, ctx)

# Split and validate def/def-/defun/defun-local header parameters into (tparams . eparams).
def xan_split_def_params(ps, ctx):
    return xan_split_def_params_loop(ps, {}, {}, None, None, ctx)

# Parse mixed bare symbol and typed (sym T) binder items for bind/mv-let, rejecting duplicates and malformed entries.
def xan_parse_bind_specs_loop(specs, seen, names, has_t, acc, ctx):
    if (specs is None):
        return cons(True, [reverse(names), reverse(acc), has_t])
    else:
        s = head(specs)
        if (symbolp(s) and (not (s is None)) and (not al_eq(s, True))):
            if (s in seen):
                return cons(None, ("Duplicate binder '" + str(s) + "' in " + ctx))
            else:
                return xan_parse_bind_specs_loop(tail(specs), map_put(seen, s, True), cons(s, names), has_t, cons([s, None, None], acc), ctx)
        elif (pairp(s) and
            al_truthy(xan_proper_list_p(s)) and
            al_num_eq(xan_proper_list_len(s), 2) and
            symbolp(head(s)) and
            (not (head(s) is None)) and
            (not al_eq(head(s), True))):
            nm = head(s)
            ty = head(tail(s))
            if (nm in seen):
                return cons(None, ("Duplicate binder '" + str(nm) + "' in " + ctx))
            else:
                return xan_parse_bind_specs_loop(tail(specs), map_put(seen, nm, True), cons(nm, names), True, cons([nm, True, ty], acc), ctx)
        else:
            return cons(None, ("Malformed binder in " + ctx + ": " + str(s)))

# Parse a non-empty bind/mv-let binder list into (vec names parsed-specs has-typed).
def xan_parse_bind_specs(specs, ctx):
    if ((not al_truthy(xan_proper_list_p(specs))) or (specs is None)):
        return cons(None, ("Malformed binder list in " + ctx))
    else:
        return xan_parse_bind_specs_loop(specs, {}, None, None, None, ctx)

# Parse mixed bare symbol and typed (sym T) lambda parameters into (vec pnames pspecs has-typed).
def xan_parse_lambda_params_loop(ps, seen, names, has_t, acc, ctx):
    if (ps is None):
        return cons(True, [reverse(names), reverse(acc), has_t])
    else:
        p = head(ps)
        if (symbolp(p) and (not (p is None)) and (not al_eq(p, True))):
            if (p in seen):
                return cons(None, ("Duplicate lambda parameter '" + str(p) + "' in " + ctx))
            else:
                return xan_parse_lambda_params_loop(tail(ps), map_put(seen, p, True), cons(p, names), has_t, cons([p, None, None], acc), ctx)
        elif (pairp(p) and
            al_truthy(xan_proper_list_p(p)) and
            al_num_eq(xan_proper_list_len(p), 2) and
            symbolp(head(p)) and
            (not (head(p) is None)) and
            (not al_eq(head(p), True))):
            nm = head(p)
            ty = head(tail(p))
            if (nm in seen):
                return cons(None, ("Duplicate lambda parameter '" + str(nm) + "' in " + ctx))
            else:
                return xan_parse_lambda_params_loop(tail(ps), map_put(seen, nm, True), cons(nm, names), True, cons([nm, True, ty], acc), ctx)
        else:
            return cons(None, ("Malformed lambda parameter in " + ctx + ": " + str(p)))

# Parse (lambda params [-> RetType] body...) into (vec pnames pspecs has-typed has-ret ret-ty body).
def xan_split_lambda(expr, ctx):
    if ((not pairp(expr)) or
        (not al_truthy(xan_proper_list_p(expr))) or
        (xan_proper_list_len(expr) < 3) or
        (not al_truthy(xan_proper_list_p(head(tail(expr)))))):
        return cons(None, ("Malformed lambda in " + ctx))
    else:
        return xan_let_ok((pv(xan_parse_lambda_params_loop(head(tail(expr)), {}, None, None, None, ctx)))(), (
            lambda rest:
                (
                    (
                        cons(None, ("Malformed lambda return annotation or empty body in " + ctx))
                        if ((not pairp(tail(rest))) or (not pairp(tail(tail(rest)))))
                        else cons(True, [al_at(pv, 0), al_at(pv, 1), al_at(pv, 2), True, head(tail(rest)), tail(tail(rest))])
                    )
                    if (pairp(rest) and al_truthy(xan_arrow_sym_p(head(rest))))
                    else (
                        cons(None, ("Empty lambda body in " + ctx))
                        if (rest is None)
                        else cons(True, [al_at(pv, 0), al_at(pv, 1), al_at(pv, 2), None, None, rest])
                    )
                )
        )(tail(tail(expr))))

# Non-failing extractor collecting bound symbol names from mixed bare and typed (sym T) binder lists.
def xan_extract_binder_names(specs, acc):
    if (not pairp(specs)):
        return reverse(acc)
    elif symbolp(head(specs)):
        return xan_extract_binder_names(tail(specs), cons(head(specs), acc))
    elif (pairp(head(specs)) and symbolp(head(head(specs)))):
        return xan_extract_binder_names(tail(specs), cons(head(head(specs)), acc))
    else:
        return xan_extract_binder_names(tail(specs), acc)

# Register module-local struct field accessors and updaters while forbidding builtin shadowing.
def xan_mod_add_struct_names(nstr, fields, defmap):
    if (fields is None):
        return cons(True, defmap)
    else:
        f0 = head(fields)
        fsym = (head(f0) if pairp(f0) else f0)
        if ((not symbolp(fsym)) or
            (fsym is None) or
            al_eq(fsym, True) or
            al_truthy(xan_has_slash_p(str(fsym)))):
            return xan_err_cat("Module error: invalid struct field in ", nstr)
        else:
            fnm = string_downcase(str(fsym))
            get_nm = (nstr + "-" + fnm)
            with_nm = (nstr + "-with-" + fnm)
            if (al_truthy(xan_reserved_op_p(string_to_symbol(get_nm))) or
                al_truthy(xan_reserved_op_p(string_to_symbol(with_nm)))):
                return xan_err_cat("Module error: struct accessor/updater shadows builtin in ", nstr)
            else:
                d1 = map_put(defmap, get_nm, True)
                d2 = map_put(d1, with_nm, True)
                return xan_mod_add_struct_names(nstr, tail(fields), d2)

# Register module-local ADT variant field accessors while forbidding builtin shadowing.
def xan_mod_add_data_var_fields(vn, fspecs, defmap):
    if (fspecs is None):
        return cons(True, defmap)
    else:
        f0 = head(fspecs)
        fsym = (head(f0) if pairp(f0) else f0)
        if ((not symbolp(fsym)) or
            (fsym is None) or
            al_eq(fsym, True) or
            al_truthy(xan_has_slash_p(str(fsym)))):
            return xan_err_cat("Module error: invalid field in variant ", vn)
        else:
            acc_nm = (vn + "-" + string_downcase(str(fsym)))
            if al_truthy(xan_reserved_op_p(string_to_symbol(acc_nm))):
                return cons(None, ("Module error: variant accessor '" + acc_nm + "' shadows builtin"))
            else:
                return xan_mod_add_data_var_fields(vn, tail(fspecs), map_put(defmap, acc_nm, True))

# Register module-local ADT variant constructors, predicates, and nullary/ctor tags.
def xan_mod_add_data_vars(tname, vars, defmap, adtset):
    if (vars is None):
        return cons(True, cons(defmap, adtset))
    else:
        v = head(vars)
        vsym = (v if symbolp(v) else (head(v) if pairp(v) else None))
        if ((not symbolp(vsym)) or
            (vsym is None) or
            al_eq(vsym, True) or
            al_truthy(xan_has_slash_p(str(vsym)))):
            return xan_err_cat("Module error: invalid variant in ", tname)
        else:
            vn = string_downcase(str(vsym))
            fspecs = (None if symbolp(v) else (tail(v) if al_truthy(xan_proper_list_p(tail(v))) else None))
            if (al_truthy(xan_reserved_op_p(vsym)) or
                al_truthy(xan_reserved_op_p(string_to_symbol((vn + "-p"))))):
                return cons(None, ("Module error: variant '" + vn + "' shadows builtin/special op"))
            else:
                d1 = map_put(map_put(defmap, (vn + "-p"), True), vn, True)
                return xan_let_ok((fr(xan_mod_add_data_var_fields(vn, fspecs, d1)))(), (
                    lambda a1:
                        xan_mod_add_data_vars(tname, tail(vars), fr, a1)
                )(map_put(adtset, vn, (sym("nullary") if (fspecs is None) else sym("ctor")))))

# Collect and validate symbol names from an (export ...) declaration, rejecting duplicates.
def xan_mod_collect_exps(syms, mname, exps, seen):
    if (syms is None):
        return cons(True, cons(exps, seen))
    else:
        s = head(syms)
        if ((not symbolp(s)) or (s is None) or al_eq(s, True) or al_truthy(xan_has_slash_p(str(s)))):
            return xan_err_cat("Module error: invalid export in module ", mname)
        else:
            nm = string_downcase(str(s))
            if (nm in seen):
                return cons(None, ("Module error: duplicate export '" + nm + "' in module " + mname))
            else:
                return xan_mod_collect_exps(tail(syms), mname, cons(nm, exps), map_put(seen, nm, True))

# Scan module body -> (cons t (vec exps defmap typmap adtset imps))
def xan_mod_scan_body(body, mname, exps, expseen, defmap, typmap, adtset, imps):
    if (body is None):
        return cons(True, [reverse(exps), defmap, typmap, adtset, reverse(imps)])
    else:
        f = head(body)
        if ((not pairp(f)) or (not al_truthy(xan_proper_list_p(f))) or (not symbolp(head(f)))):
            return xan_err_cat("Module error: malformed form inside module ", mname)
        else:
            hd = head(f)
            if al_eq(hd, sym("module")):
                return cons(None, "Module error: nested modules are not allowed")
            elif al_eq(hd, sym("import")):
                if ((tail(f) is None) or
                    (not symbolp(head(tail(f)))) or
                    (not al_truthy(xan_mod_valid_name_p(string_downcase(str(head(tail(f)))))))):
                    return xan_err_cat("Module error: invalid import inside module ", mname)
                else:
                    return xan_mod_scan_body(tail(body), mname, exps, expseen, defmap, typmap, adtset, cons(f, imps))
            elif al_eq(hd, sym("export")):
                return xan_let_ok((er(xan_mod_collect_exps(tail(f), mname, exps, expseen)))(), xan_mod_scan_body(tail(body), mname, head(er), tail(er), defmap, typmap, adtset, imps))
            elif al_truthy(xan_def_head_p(hd)):
                hdr = (xan_parse_def_header(head(tail(f))) if pairp(tail(f)) else None)
                if ((xan_proper_list_len(f) < 4) or
                    (hdr is None) or
                    al_truthy(xan_has_slash_p(str(head(hdr)))) or
                    (not al_truthy(xan_proper_list_p(nth(2, f))))):
                    return xan_err_cat("Module error: invalid def in module ", mname)
                elif al_truthy(xan_reserved_op_p(head(hdr))):
                    return cons(
                        None,
                        ("Module error: cannot redefine builtin/special op '" + str(head(hdr)) + "' in module " + mname)
                    )
                else:
                    return xan_let_ok((_tchk(xan_split_def_params(tail(hdr), ("def " + str(head(hdr)) + " in module " + mname))))(), xan_mod_scan_body(tail(body), mname, exps, expseen, map_put(defmap, string_downcase(str(head(hdr))), True), typmap, adtset, imps))
            elif al_eq(hd, sym("type")):
                hdr = (xan_parse_type_header(head(tail(f))) if al_num_eq(xan_proper_list_len(f), 3) else None)
                if ((hdr is None) or
                    al_truthy(xan_has_slash_p(str(head(hdr)))) or
                    al_truthy(xan_sym_bang_p(head(hdr)))):
                    return xan_err_cat("Module error: invalid type alias in module ", mname)
                else:
                    tn = string_downcase(str(head(hdr)))
                    if (al_truthy(xan_reserved_op_p(head(hdr))) or al_truthy(xan_builtin_type_name_p(tn))):
                        return cons(
                            None,
                            ("Module error: type alias '" + tn + "' shadows reserved/builtin name in module " + mname)
                        )
                    else:
                        return xan_let_ok((_tchk(xan_validate_tparams(tail(hdr), ("type " + tn + " in module " + mname))))(), xan_mod_scan_body(tail(body), mname, exps, expseen, defmap, map_put(typmap, tn, True), adtset, imps))
            elif (al_eq(hd, sym("struct")) or al_eq(hd, sym("defstruct"))):
                hdr = (xan_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
                if ((hdr is None) or al_truthy(xan_has_slash_p(str(head(hdr))))):
                    return xan_err_cat("Module error: invalid struct in module ", mname)
                else:
                    tn = string_downcase(str(head(hdr)))
                    if (al_truthy(xan_reserved_op_p(head(hdr))) or
                        al_truthy(xan_reserved_op_p(string_to_symbol(("make-" + tn)))) or
                        al_truthy(xan_reserved_op_p(string_to_symbol((tn + "-p"))))):
                        return cons(None, ("Module error: struct '" + tn + "' shadows builtin/special op in module " + mname))
                    else:
                        return xan_let_ok((_tchk(xan_validate_tparams(tail(hdr), ("struct " + tn + " in module " + mname))))(), (
                            lambda d0:
                                xan_let_ok((sr(xan_mod_add_struct_names(tn, tail(tail(f)), d0)))(), xan_mod_scan_body(tail(body), mname, exps, expseen, sr, map_put(typmap, tn, True), adtset, imps))
                        )(map_put(map_put(map_put(defmap, ("make-" + tn), True), (tn + "-p"), True), tn, True)))
            elif al_eq(hd, sym("data")):
                hdr = (xan_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
                if ((hdr is None) or al_truthy(xan_has_slash_p(str(head(hdr))))):
                    return xan_err_cat("Module error: invalid data in module ", mname)
                else:
                    tn = string_downcase(str(head(hdr)))
                    if (al_truthy(xan_reserved_op_p(head(hdr))) or
                        al_truthy(xan_reserved_op_p(string_to_symbol((tn + "-p"))))):
                        return cons(None, ("Module error: data '" + tn + "' shadows builtin/special op in module " + mname))
                    else:
                        return xan_let_ok((_tchk(xan_validate_tparams(tail(hdr), ("data " + tn + " in module " + mname))))(vr(xan_mod_add_data_vars(tn, tail(tail(f)), map_put(defmap, (tn + "-p"), True), adtset))), xan_mod_scan_body(tail(body), mname, exps, expseen, head(vr), map_put(typmap, tn, True), tail(vr), imps))
            elif (al_eq(hd, sym("law")) or al_eq(hd, sym("bidi-law")) or al_eq(hd, sym("verify-theorem"))):
                return xan_mod_scan_body(tail(body), mname, exps, expseen, defmap, typmap, adtset, imps)
            else:
                return cons(None, ("Module error: unsupported form (" + str(hd) + ") inside module " + mname))

# Verify that every symbol listed in a module's export set is actually defined in that module.
def xan_mod_verify_exports(exps, defmap, typmap, mname):
    if (exps is None):
        return cons(True, None)
    else:
        nm = head(exps)
        if ((nm in defmap) or (nm in typmap)):
            return xan_mod_verify_exports(tail(exps), defmap, typmap, mname)
        else:
            return cons(None, ("Module error: exported name '" + nm + "' not defined in module " + mname))

# Parse :as alias and :only symbol-list options on an (import ...) form.
def xan_mod_parse_import_opts(opts, alias, onlys, has_only):
    if (opts is None):
        return cons(True, [alias, onlys, has_only])
    else:
        kw = head(opts)
        if (symbolp(kw) and
            al_equal(string_downcase(str(kw)), ":as") and
            pairp(tail(opts)) and
            symbolp(head(tail(opts))) and
            (not al_truthy(xan_has_slash_p(str(head(tail(opts))))))):
            return xan_mod_parse_import_opts(tail(tail(opts)), string_downcase(str(head(tail(opts)))), onlys, has_only)
        elif (symbolp(kw) and
            al_equal(string_downcase(str(kw)), ":only") and
            pairp(tail(opts)) and
            al_truthy(xan_proper_list_p(head(tail(opts)))) and
            al_truthy(xan_all_symbols_p(head(tail(opts))))):
            return xan_mod_parse_import_opts(tail(tail(opts)), alias, head(tail(opts)), True)
        else:
            return cons(None, "Module error: invalid import option")

# Convert a list of symbols or strings into a lowercased string membership map.
def xan_mod_list_to_str_set[A](syms: list[A], m: XanStrSet) -> XanStrSet:
    if (syms is None):
        return m
    else:
        return xan_mod_list_to_str_set(tail(syms), map_put(m, string_downcase(str(head(syms))), True))

# Verify that every symbol requested in an import's :only list is exported by the target module.
def xan_mod_check_only_exported(onlys: XanSymList, exp_set: XanStrSet, target: str) -> XanResPair:
    if (onlys is None):
        return cons(True, None)
    else:
        nm = string_downcase(str(head(onlys)))
        if (nm in exp_set):
            return xan_mod_check_only_exported(tail(onlys), exp_set, target)
        else:
            return cons(None, ("Module error: '" + nm + "' is not exported by module " + target))

# Check whether an imported symbol's (module . name) origin is a nullary ADT constructor.
def xan_mod_is_nullary_orig_p(orig, mods):
    return (
        pairp(orig) and
        (
            al_bool((head(orig) in mods)) and
            al_eq((al_at(mods.get(head(orig)), 3)).get(tail(orig)), sym("nullary"))
        )
    )

# Merge a module's unqualified exports into an import environment, tracking ambiguities and nullary ADT origins.
def xan_mod_add_unqual_exps(exps, target, only_set, has_only, mods, umap, amb, uorig):
    if (exps is None):
        return [umap, amb, uorig]
    else:
        nm = head(exps)
        if (al_truthy(has_only) and (not (nm in only_set))):
            return xan_mod_add_unqual_exps(tail(exps), target, only_set, has_only, mods, umap, amb, uorig)
        else:
            q = xan_mod_qual_sym(target, nm)
            if ((nm in umap) and (not al_eq(umap.get(nm), q))):
                old_o = al_map_get_or(uorig, nm, None)
                any_null = (
                    True
                    if al_eq(old_o, sym("amb-null"))
                    else al_or(
                        xan_mod_is_nullary_orig_p(old_o, mods),
                        lambda: xan_mod_is_nullary_orig_p(cons(target, nm), mods)
                    )
                )
                uorig1 = (map_put(uorig, nm, sym("amb-null")) if al_truthy(any_null) else map_del(uorig, nm))
                return xan_mod_add_unqual_exps(tail(exps), target, only_set, has_only, mods, umap, map_put(amb, nm, True), uorig1)
            else:
                return xan_mod_add_unqual_exps(tail(exps), target, only_set, has_only, mods, map_put(umap, nm, q), amb, map_put(uorig, nm, cons(target, nm)))

# Build import resolution tables: (vec unqual-map ambig-map alias-map imported-set unqual-origin)
def xan_mod_build_impenv(imps, cur_mod, mods, umap, amb, amap, iset, uorig):
    if (imps is None):
        return cons(True, [umap, amb, amap, iset, uorig])
    else:
        f = head(imps)
        target = string_downcase(str(head(tail(f))))
        if ((not (cur_mod is None)) and al_equal(target, cur_mod)):
            return cons(None, ("Module error: circular import " + cur_mod + " -> " + cur_mod))
        elif (not (target in mods)):
            return cons(None, ("Module error: unknown imported module '" + target + "'"))
        else:
            return xan_let_ok((ov(xan_mod_parse_import_opts(tail(tail(f)), None, None, None)))(), (
                lambda alias:
                    (
                        lambda onlys:
                            (
                                lambda has_only:
                                    (
                                        lambda minfo:
                                            (
                                                lambda exps:
                                                    (
                                                        lambda expset:
                                                            xan_let_ok((cr(
                                                                (
                                                                    xan_mod_check_only_exported(onlys, expset, target)
                                                                    if al_truthy(has_only)
                                                                    else cons(True, None)
                                                                )
                                                            ))(), (
                                                                lambda only_set:
                                                                    (
                                                                        lambda amap1:
                                                                            (
                                                                                lambda iset1:
                                                                                    (
                                                                                        xan_mod_build_impenv(tail(imps), cur_mod, mods, umap, amb, amap1, iset1, uorig)
                                                                                        if (not (alias is None))
                                                                                        else (
                                                                                            lambda ur:
                                                                                                xan_mod_build_impenv(tail(imps), cur_mod, mods, al_at(ur, 0), al_at(ur, 1), amap1, iset1, al_at(ur, 2))
                                                                                        )(xan_mod_add_unqual_exps(exps, target, only_set, has_only, mods, umap, amb, uorig))
                                                                                    )
                                                                            )(map_put(iset, target, True))
                                                                    )((map_put(amap, alias, target) if (not (alias is None)) else amap))
                                                            )((xan_mod_list_to_str_set(onlys, {}) if al_truthy(has_only) else {})))
                                                    )(al_at(minfo, 5))
                                            )(al_at(minfo, 0))
                                    )(mods.get(target))
                            )(al_at(ov, 2))
                    )(al_at(ov, 1))
            )(al_at(ov, 0)))

# DFS cycle detection across modules
def xan_mod_cycle_dfs(mname, mods, visiting, visited):
    if (mname in visiting):
        return xan_err_cat("Module error: circular import involving ", mname)
    elif (mname in visited):
        return cons(True, visited)
    else:
        minfo = mods.get(mname)
        imps = al_at(minfo, 4)
        vis1 = map_put(visiting, mname, True)
        return xan_mod_cycle_imps(imps, mods, vis1, visited, mname)

# Traverse a module's import edges during DFS import-cycle detection.
def xan_mod_cycle_imps(imps, mods, visiting, visited, cur):
    if (imps is None):
        return cons(True, map_put(visited, cur, True))
    else:
        target = string_downcase(str(head(tail(head(imps)))))
        if (not (target in mods)):
            return xan_err_cat("Module error: unknown module ", target)
        else:
            return xan_let_ok((r(xan_mod_cycle_dfs(target, mods, visiting, visited)))(), xan_mod_cycle_imps(tail(imps), mods, visiting, r, cur))

# Rewrite identifier in module/top-level scope
def xan_mod_rewrite_sym(sym_2, cur_mod, local_defs, local_typs, impenv, mods, bnd):
    if ((not symbolp(sym_2)) or (sym_2 is None) or al_eq(sym_2, True) or (sym_2 in bnd)):
        return cons(True, sym_2)
    else:
        s = string_downcase(str(sym_2))
        sl = xan_last_slash_loop(s, 0, -1)
        if (sl >= 0):
            pfx = al_sub(s, 0, sl)
            nm = al_sub(s, al_wrap((sl + 1)), al_len(s))
            amap = al_at(impenv, 2)
            iset = al_at(impenv, 3)
            target = (amap.get(pfx) if (pfx in amap) else (pfx if (pfx in iset) else None))
            if (target is None):
                return cons(None, ("Module error: unimported qualified reference '" + s + "'"))
            else:
                minfo = mods.get(target)
                expset = al_at(minfo, 5)
                if (nm in expset):
                    return cons(True, xan_mod_qual_sym(target, nm))
                else:
                    return cons(None, ("Module error: '" + nm + "' is not exported by module " + target))
        elif ((not (cur_mod is None)) and ((s in local_defs) or (s in local_typs))):
            return cons(True, xan_mod_qual_sym(cur_mod, s))
        elif ((cur_mod is None) and ((s in local_defs) or (s in local_typs))):
            return cons(True, sym_2)
        elif (s in al_at(impenv, 1)):
            return cons(None, ("Module error: ambiguous unqualified import '" + s + "'"))
        elif (s in al_at(impenv, 0)):
            return cons(True, (al_at(impenv, 0)).get(s))
        else:
            return cons(True, sym_2)

# Qualify user-defined type references inside a type expression during module flattening.
def xan_mod_rw_type(ty, cur_mod, local_typs, impenv, mods, tparams):
    if symbolp(ty):
        if ((ty in tparams) or
            al_truthy(xan_known_prim_type_p(ty)) or
            al_truthy((
                lambda s:
                    (
                        al_equal(s, "fn") or
                        (
                            al_equal(s, "function") or
                            (
                                al_equal(s, "values") or
                                (al_equal(s, "struct") or (al_equal(s, "?") or (al_equal(s, "tuple") or al_equal(s, "future"))))
                            )
                        )
                    )
            )(string_downcase(str(ty))))):
            return cons(True, ty)
        else:
            return xan_mod_rewrite_sym(ty, cur_mod, {}, local_typs, impenv, mods, tparams)
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty))):
        if (symbolp(head(ty)) and
            al_equal(string_downcase(str(head(ty))), "fn") and
            (al_num_eq(xan_proper_list_len(ty), 3) or al_num_eq(xan_proper_list_len(ty), 4)) and
            al_truthy(xan_proper_list_p(head(tail(ty))))):
            return xan_let_ok((pr(xan_mod_rw_type_list(head(tail(ty)), cur_mod, local_typs, impenv, mods, tparams, None)))(rr(xan_mod_rw_type(nth(2, ty), cur_mod, local_typs, impenv, mods, tparams))), (
                cons(True, [head(ty), pr, rr, nth(3, ty)])
                if al_num_eq(xan_proper_list_len(ty), 4)
                else cons(True, [head(ty), pr, rr])
            ))
        else:
            return xan_mod_rw_type_list(ty, cur_mod, local_typs, impenv, mods, tparams, None)
    else:
        return cons(True, ty)

# Qualify a list of type argument expressions during module flattening.
def xan_mod_rw_type_list(xs, cur_mod, local_typs, impenv, mods, tparams, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((r(xan_mod_rw_type(head(xs), cur_mod, local_typs, impenv, mods, tparams)))(), xan_mod_rw_type_list(tail(xs), cur_mod, local_typs, impenv, mods, tparams, cons(r, acc)))

# Rewrite symbol references across a list of expressions in module scope.
def xan_mod_rw_expr_list(xs, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((r(xan_mod_rw_expr(head(xs), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)))(), xan_mod_rw_expr_list(tail(xs), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(r, acc)))

# Parse a let/let*/par-let binding LHS as either a bare symbol or a typed `(sym type)` pair.
def xan_let_lhs_parts(lhs):
    if (symbolp(lhs) and (not (lhs is None)) and (not al_eq(lhs, True))):
        return cons(lhs, None)
    elif (pairp(lhs) and
        al_num_eq(xan_proper_list_len(lhs), 2) and
        (not (head(tail(lhs)) is None)) and
        symbolp(head(lhs)) and
        (not (head(lhs) is None)) and
        (not al_eq(head(lhs), True))):
        return cons(head(lhs), head(tail(lhs)))
    else:
        return None

# Rewrite let/let*/par-let binding RHSes and optional type annotations, extending the local binder mask.
def xan_mod_rw_let_binds(binds, cur_mod, ldefs, ltyps, impenv, mods, tparams, eval_bnd, body_bnd, seq_p, acc):
    if (binds is None):
        return cons(True, cons(reverse(acc), body_bnd))
    else:
        b = head(binds)
        lp = (xan_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xan_proper_list_len(b), 2)) else None)
        if (lp is None):
            return cons(None, "Module error: malformed let binding")
        else:
            return xan_let_ok((nlhs(
                (
                    cons(True, head(lp))
                    if (tail(lp) is None)
                    else xan_let_ok((nty(xan_mod_rw_type(tail(lp), cur_mod, ltyps, impenv, mods, tparams)))(), cons(True, [head(lp), nty]))
                )
            ))(vr(xan_mod_rw_expr(head(tail(b)), cur_mod, ldefs, ltyps, impenv, mods, tparams, eval_bnd))), (
                lambda nbnd:
                    (
                        lambda neval:
                            xan_mod_rw_let_binds(tail(binds), cur_mod, ldefs, ltyps, impenv, mods, tparams, neval, nbnd, seq_p, cons([nlhs, vr], acc))
                    )((nbnd if al_truthy(seq_p) else eval_bnd))
            )(map_put(body_bnd, head(lp), True)))

# Rewrite mixed bare/typed binder lists (for bind/mv-let and lambda) in module scope.
def xan_mod_rw_typed_specs(pspecs, cur_mod, ltyps, impenv, mods, tparams, acc):
    if (pspecs is None):
        return cons(True, reverse(acc))
    else:
        sp = head(pspecs)
        if al_truthy(al_at(sp, 1)):
            return xan_let_ok((tr(xan_mod_rw_type(al_at(sp, 2), cur_mod, ltyps, impenv, mods, tparams)))(), xan_mod_rw_typed_specs(tail(pspecs), cur_mod, ltyps, impenv, mods, tparams, cons([al_at(sp, 0), tr], acc)))
        else:
            return xan_mod_rw_typed_specs(tail(pspecs), cur_mod, ltyps, impenv, mods, tparams, cons(al_at(sp, 0), acc))

# Rewrite match patterns in module scope, distinguishing nullary ADT constructors from pattern variables (patterns are
# pre-normalized by `xan-mnorm-eval`, so an `else` left here is an ordinary binder).
def xan_mod_rw_pat(pat, cur_mod, ldefs, ltyps, impenv, mods, bnd):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return cons(True, cons(pat, bnd))
    elif symbolp(pat):
        if al_eq(pat, sym("_")):
            return cons(True, cons(pat, bnd))
        else:
            s = string_downcase(str(pat))
            is_loc_null = (
                (
                    (lambda minfo: al_eq((al_at(minfo, 3)).get(s), sym("nullary")))(mods.get(cur_mod))
                    if (s in ldefs)
                    else None
                )
                if (not (cur_mod is None))
                else None
            )
            imp_orig = al_map_get_or(al_at(impenv, 4), s, None)
            if ((not al_truthy(is_loc_null)) and
                (not ((not (cur_mod is None)) and (s in ldefs))) and
                al_eq(imp_orig, sym("amb-null"))):
                return cons(
                    None,
                    ("Module error: ambiguous imported nullary ADT constructor '" + s + "' in match pattern")
                )
            elif (al_truthy(is_loc_null) or
                al_truthy(xan_mod_is_nullary_orig_p(imp_orig, mods)) or
                al_truthy(xan_has_slash_p(s))):
                return xan_let_ok((rr(xan_mod_rewrite_sym(pat, cur_mod, ldefs, ltyps, impenv, mods, {})))(), cons(True, cons(rr, bnd)))
            else:
                return cons(True, cons(pat, map_put(bnd, pat, True)))
    elif (pairp(pat) and al_truthy(xan_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return cons(True, cons(pat, bnd))
        elif (al_eq(hd, sym("cons")) or al_eq(hd, sym("or"))):
            return xan_let_ok((ar(xan_mod_rw_pat_list(tail(pat), cur_mod, ldefs, ltyps, impenv, mods, bnd, None)))(), cons(True, cons(cons(hd, head(ar)), tail(ar))))
        else:
            return xan_let_ok((hr(xan_mod_rewrite_sym(hd, cur_mod, ldefs, ltyps, impenv, mods, {})))(ar(xan_mod_rw_pat_list(tail(pat), cur_mod, ldefs, ltyps, impenv, mods, bnd, None))), cons(True, cons(cons(hr, head(ar)), tail(ar))))
    else:
        return cons(True, cons(pat, bnd))

# Locate the final '__' separator index in a flattened symbol name so names containing '__' split cleanly.
def xan_find_last_dunder_loop(s, i, n, last):
    if (al_wrap((i + 1)) >= n):
        return last
    elif (al_num_eq(al_at(s, i), 95) and al_num_eq(al_at(s, al_wrap((i + 1))), 95)):
        return xan_find_last_dunder_loop(s, al_wrap((i + 2)), n, i)
    else:
        return xan_find_last_dunder_loop(s, al_wrap((i + 1)), n, last)

# Check whether a flattened mod__variant string names a nullary ADT constructor.
def xan_mod_is_nullary_qual_p(qstr, mods):
    du = xan_find_last_dunder_loop(qstr, 0, al_len(qstr), -1)
    if (du < 0):
        return None
    else:
        mn = al_sub(qstr, 0, du)
        vn = al_sub(qstr, al_wrap((du + 2)), al_len(qstr))
        if (mn in mods):
            return al_eq((al_at(mods.get(mn), 3)).get(vn), sym("nullary"))
        else:
            return None

# Rewrite a list of nested match sub-patterns while threading newly bound pattern variables.
def xan_mod_rw_pat_list(ps, cur_mod, ldefs, ltyps, impenv, mods, bnd, acc):
    if (ps is None):
        return cons(True, cons(reverse(acc), bnd))
    else:
        return xan_let_ok((r(xan_mod_rw_pat(head(ps), cur_mod, ldefs, ltyps, impenv, mods, bnd)))(), xan_mod_rw_pat_list(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tail(r), cons(head(r), acc)))

# Rewrite match clause patterns, :when guards, and bodies in module scope.
def xan_mod_rw_match_clauses(cls, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return cons(None, "Module error: malformed match clause")
        else:
            return xan_let_ok((pr(xan_mod_rw_pat(al_at(sr, 1), cur_mod, ldefs, ltyps, impenv, mods, bnd)))(
                g1(
                    (
                        xan_mod_rw_expr(al_at(sr, 3), cur_mod, ldefs, ltyps, impenv, mods, tparams, tail(pr))
                        if al_truthy(al_at(sr, 2))
                        else cons(True, None)
                    )
                ),
                b1(xan_mod_rw_expr_list(al_at(sr, 4), cur_mod, ldefs, ltyps, impenv, mods, tparams, tail(pr), None))
            ), (
                lambda cl1:
                    xan_mod_rw_match_clauses(tail(cls), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cl1, acc))
            )((
                    cons(head(pr), cons(sym(":when"), cons(g1, b1)))
                    if al_truthy(al_at(sr, 2))
                    else cons(head(pr), b1)
                )))

# Rewrite all test and body expressions in cond clauses within module scope.
def xan_mod_rw_cond_clauses(cls, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xan_proper_list_p(cl)))):
            return cons(None, "Module error: malformed cond clause")
        else:
            return xan_let_ok((e1(xan_mod_rw_expr_list(cl, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), xan_mod_rw_cond_clauses(tail(cls), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(e1, acc)))

# Rewrite case branch bodies while keeping literal dispatch keys untouched.
def xan_mod_rw_case_clauses(cls, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and pairp(tail(cl)))):
            return cons(None, "Module error: malformed case clause")
        else:
            return xan_let_ok((e1(xan_mod_rw_expr_list(tail(cl), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), xan_mod_rw_case_clauses(tail(cls), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cons(head(cl), e1), acc)))

# Rewrite an expression in module or top-level scope, resolving qualified/imported names and rejecting builtin shadowing.
def xan_mod_rw_expr(expr, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd):
    if symbolp(expr):
        return xan_mod_rewrite_sym(expr, cur_mod, ldefs, ({} if (cur_mod is None) else ltyps), impenv, mods, bnd)
    elif (not pairp(expr)):
        return cons(True, expr)
    elif (not al_truthy(xan_proper_list_p(expr))):
        return cons(True, expr)
    else:
        hd = head(expr)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return cons(True, expr)
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
            if ((xan_proper_list_len(expr) < 3) or (not al_truthy(xan_proper_list_p(head(tail(expr)))))):
                return xan_err_cat("Module error: malformed ", str(hd))
            else:
                return xan_let_ok((br(xan_mod_rw_let_binds(head(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, bnd, al_eq(hd, sym("let*")), None)))(bd(xan_mod_rw_expr_list(tail(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, tail(br), None))), cons(True, cons(hd, cons(head(br), bd))))
        elif ((al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))) and (not (hd in bnd))):
            if (xan_proper_list_len(expr) < 4):
                return xan_err_cat("Module error: malformed ", str(hd))
            else:
                return xan_let_ok((bv(xan_parse_bind_specs(head(tail(expr)), ("module " + str(hd)))))(
                    bs1(xan_mod_rw_typed_specs(al_at(bv, 1), cur_mod, ltyps, impenv, mods, tparams, None)),
                    p1(xan_mod_rw_expr(nth(2, expr), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)),
                    bd(xan_mod_rw_expr_list(tail(tail(tail(expr))), cur_mod, ldefs, ltyps, impenv, mods, tparams, xan_mod_bind_syms(al_at(bv, 0), bnd), None))
                ), cons(True, cons(hd, cons(bs1, cons(p1, bd)))))
        elif (al_eq(hd, sym("lambda")) and (not (hd in bnd))):
            return xan_let_ok((lv(xan_split_lambda(expr, "module lambda")))(
                ps1(xan_mod_rw_typed_specs(al_at(lv, 1), cur_mod, ltyps, impenv, mods, tparams, None)),
                rr(
                    (
                        xan_mod_rw_type(al_at(lv, 4), cur_mod, ltyps, impenv, mods, tparams)
                        if al_truthy(al_at(lv, 3))
                        else cons(True, None)
                    )
                ),
                bd(xan_mod_rw_expr_list(al_at(lv, 5), cur_mod, ldefs, ltyps, impenv, mods, tparams, xan_mod_bind_syms(al_at(lv, 0), bnd), None))
            ), (
                lambda tail_2:
                    cons(True, cons(sym("lambda"), cons(ps1, tail_2)))
            )((cons(sym("->"), cons(rr, bd)) if al_truthy(al_at(lv, 3)) else bd)))
        elif al_eq(hd, sym("cond")):
            return xan_let_ok((c1(xan_mod_rw_cond_clauses(tail(expr), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), cons(True, cons(sym("cond"), c1)))
        elif al_eq(hd, sym("case")):
            if (xan_proper_list_len(expr) < 2):
                return cons(None, "Module error: malformed case")
            else:
                return xan_let_ok((s1(xan_mod_rw_expr(head(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xan_mod_rw_case_clauses(tail(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None))), cons(True, cons(sym("case"), cons(s1, c1))))
        elif al_eq(hd, sym("match")):
            if (xan_proper_list_len(expr) < 2):
                return cons(None, "Module error: malformed match")
            else:
                return xan_let_ok((s1(xan_mod_rw_expr(head(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd)))(c1(xan_mod_rw_match_clauses(tail(tail(expr)), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None))), cons(True, cons(sym("match"), cons(s1, c1))))
        else:
            hs = string_downcase(str(hd))
            shadow_res = (
                (
                    (al_bool((not (cur_mod is None))) and al_bool((hs in ldefs))) or
                    al_bool((hs in al_at(impenv, 0)))
                )
                if al_truthy(xan_reserved_op_p(hd))
                else None
            )
            if al_truthy(shadow_res):
                return cons(None, ("Module error: cannot shadow builtin/special op '" + hs + "'"))
            else:
                return xan_let_ok((h1(
                    (
                        cons(True, hd)
                        if al_truthy(xan_reserved_op_p(hd))
                        else xan_mod_rewrite_sym(hd, cur_mod, ldefs, ({} if (cur_mod is None) else ltyps), impenv, mods, bnd)
                    )
                ))(a1(xan_mod_rw_expr_list(tail(expr), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None))), cons(True, cons(h1, a1)))

# Insert a list of bound local variable symbols into a lexical binder set.
def xan_mod_bind_syms(syms, bnd):
    if (syms is None):
        return bnd
    else:
        return xan_mod_bind_syms(tail(syms), map_put(bnd, head(syms), True))

# Rewrite function parameter types and inline refinement predicates in module scope.
def xan_mod_rw_params(ps, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, acc):
    if (ps is None):
        return cons(True, cons(reverse(acc), bnd))
    elif (not pairp(ps)):
        return cons(None, "Module error: malformed parameter list")
    else:
        p = head(ps)
        if symbolp(p):
            return xan_mod_rw_params(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tparams, map_put(bnd, p, True), cons(p, acc))
        elif (pairp(p) and al_num_eq(xan_proper_list_len(p), 2) and symbolp(head(p))):
            return xan_let_ok((tr(xan_mod_rw_type(head(tail(p)), cur_mod, ltyps, impenv, mods, tparams)))(), xan_mod_rw_params(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tparams, map_put(bnd, head(p), True), cons([head(p), tr], acc)))
        elif (pairp(p) and al_num_eq(xan_proper_list_len(p), 3) and symbolp(head(p))):
            return xan_let_ok((tr(xan_mod_rw_type(head(tail(p)), cur_mod, ltyps, impenv, mods, tparams)))(), (
                lambda nbnd:
                    xan_let_ok((pr(xan_mod_rw_expr(nth(2, p), cur_mod, ldefs, ltyps, impenv, mods, tparams, nbnd)))(), xan_mod_rw_params(tail(ps), cur_mod, ldefs, ltyps, impenv, mods, tparams, nbnd, cons([head(p), tr, pr], acc)))
            )(map_put(bnd, head(p), True)))
        else:
            return cons(None, "Module error: malformed parameter")

# Rewrite field type expressions in a struct declaration during module flattening.
def xan_mod_rw_struct_fields(fs, cur_mod, ltyps, impenv, mods, tparams, acc):
    if (fs is None):
        return cons(True, reverse(acc))
    else:
        f = head(fs)
        if (pairp(f) and al_num_eq(xan_proper_list_len(f), 2) and symbolp(head(f))):
            return xan_let_ok((tr(xan_mod_rw_type(head(tail(f)), cur_mod, ltyps, impenv, mods, tparams)))(), xan_mod_rw_struct_fields(tail(fs), cur_mod, ltyps, impenv, mods, tparams, cons([head(f), tr], acc)))
        else:
            return xan_mod_rw_struct_fields(tail(fs), cur_mod, ltyps, impenv, mods, tparams, cons(f, acc))

# Qualify ADT variant names and rewrite variant field types during module flattening.
def xan_mod_rw_data_vars(vs, cur_mod, ltyps, impenv, mods, tparams, acc):
    if (vs is None):
        return cons(True, reverse(acc))
    else:
        v = head(vs)
        if symbolp(v):
            nv = (v if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(v))))
            return xan_mod_rw_data_vars(tail(vs), cur_mod, ltyps, impenv, mods, tparams, cons(nv, acc))
        elif (pairp(v) and al_truthy(xan_proper_list_p(v)) and symbolp(head(v))):
            nv = (head(v) if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(head(v)))))
            return xan_let_ok((fr(xan_mod_rw_struct_fields(tail(v), cur_mod, ltyps, impenv, mods, tparams, None)))(), xan_mod_rw_data_vars(tail(vs), cur_mod, ltyps, impenv, mods, tparams, cons(cons(nv, fr), acc)))
        else:
            return cons(None, "Module error: malformed data variant")

# Check whether a symbol is a type name or type constructor to disambiguate return refinements from parameterized types.
def xan_mod_is_type_head_p(sym_2, cur_mod, ltyps, impenv, mods):
    if (not symbolp(sym_2)):
        return None
    else:
        s = string_downcase(str(sym_2))
        return al_or(
            xan_known_prim_type_p(sym_2),
            lambda: (
                True
                if al_equal(s, "fn")
                else (
                    True
                    if al_equal(s, "function")
                    else (
                        True
                        if al_equal(s, "values")
                        else (
                            True
                            if al_equal(s, "struct")
                            else (
                                True
                                if al_equal(s, "?")
                                else (
                                    True
                                    if al_equal(s, "tuple")
                                    else (
                                        True
                                        if al_equal(s, "future")
                                        else (
                                            True
                                            if (s in ltyps)
                                            else al_or(
                                                (
                                                    (
                                                        lambda orig:
                                                            (pairp(orig) and al_bool((tail(orig) in al_at(mods.get(head(orig)), 2))))
                                                    )((al_at(impenv, 4)).get(s))
                                                    if (s in al_at(impenv, 4))
                                                    else None
                                                ),
                                                lambda: (
                                                    lambda sl:
                                                        (
                                                            (
                                                                lambda pfx:
                                                                    (
                                                                        lambda nm:
                                                                            (
                                                                                lambda amap:
                                                                                    (
                                                                                        lambda iset:
                                                                                            (
                                                                                                lambda tgt:
                                                                                                    (al_bool((not (tgt is None))) and al_bool((nm in al_at(mods.get(tgt), 2))))
                                                                                            )((amap.get(pfx) if (pfx in amap) else (pfx if (pfx in iset) else None)))
                                                                                    )(al_at(impenv, 3))
                                                                            )(al_at(impenv, 2))
                                                                    )(al_sub(s, al_wrap((sl + 1)), al_len(s)))
                                                            )(al_sub(s, 0, sl))
                                                            if (sl >= 0)
                                                            else None
                                                        )
                                                )(xan_last_slash_loop(s, 0, -1))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Check whether a flattened mod__type string names a declared module type.
def xan_mod_is_type_qual_p(qstr, mods):
    du = xan_find_last_dunder_loop(qstr, 0, al_len(qstr), -1)
    if (du < 0):
        return None
    else:
        mn = al_sub(qstr, 0, du)
        tn = al_sub(qstr, al_wrap((du + 2)), al_len(qstr))
        return (al_bool((mn in mods)) and al_bool((tn in al_at(mods.get(mn), 2))))

# Explicit-stack walk checking whether an expression contains an unquoted value reference to 'result',
# skipping declared type heads like (Result i64 str) so ADT/type names named Result are not confused with 'result'.
def xan_ret_mentions_result_loop(stk, cur_mod, ltyps, impenv, mods):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_equal(string_downcase(str(e)), "result"):
                return True
            else:
                return xan_ret_mentions_result_loop(rem, cur_mod, ltyps, impenv, mods)
        elif pairp(e):
            hd = head(e)
            if (symbolp(hd) and
                (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float")))):
                return xan_ret_mentions_result_loop(rem, cur_mod, ltyps, impenv, mods)
            elif (symbolp(hd) and al_truthy(xan_mod_is_type_head_p(hd, cur_mod, ltyps, impenv, mods))):
                return xan_ret_mentions_result_loop(cons(tail(e), rem), cur_mod, ltyps, impenv, mods)
            else:
                return xan_ret_mentions_result_loop(cons(hd, cons(tail(e), rem)), cur_mod, ltyps, impenv, mods)
        else:
            return xan_ret_mentions_result_loop(rem, cur_mod, ltyps, impenv, mods)

# Detect whether a return-annotation subform mentions 'result' as a value, distinguishing refinements from type args.
def xan_ret_mentions_result_p(expr, cur_mod, ltyps, impenv, mods):
    return xan_ret_mentions_result_loop([expr], cur_mod, ltyps, impenv, mods)

# Rewrite a return type or inline refined return spec (with 'result bound) during module flattening.
def xan_mod_rw_ret_spec(spec, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd):
    if (pairp(spec) and
        al_num_eq(xan_proper_list_len(spec), 2) and
        pairp(head(tail(spec))) and
        (not (symbolp(head(spec)) and
            al_truthy((
                lambda s0:
                    (
                        al_equal(s0, "?") or
                        (
                            al_equal(s0, "tuple") or
                            (al_equal(s0, "values") or (al_equal(s0, "fn") or al_equal(s0, "struct")))
                        )
                    )
            )(string_downcase(str(head(spec))))))) and
        (al_truthy(xan_ret_mentions_result_p(head(tail(spec)), cur_mod, ltyps, impenv, mods)) or
            (not al_truthy(xan_mod_is_type_head_p(head(head(tail(spec))), cur_mod, ltyps, impenv, mods))))):
        return xan_let_ok((tr(xan_mod_rw_type(head(spec), cur_mod, ltyps, impenv, mods, tparams)))(er(xan_mod_rw_expr(head(tail(spec)), cur_mod, ldefs, ltyps, impenv, mods, tparams, map_put(bnd, sym("result"), True)))), cons(True, [tr, er]))
    else:
        return xan_mod_rw_type(spec, cur_mod, ltyps, impenv, mods, tparams)

# Rewrite leading requires/ensures/decreases contract clauses and body expressions in module scope.
def xan_mod_rw_clauses_and_body(rest, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, acc):
    if (rest is None):
        return cons(True, reverse(acc))
    else:
        f = head(rest)
        if (pairp(f) and
            al_truthy(xan_proper_list_p(f)) and
            symbolp(head(f)) and
            (al_eq(head(f), sym("requires")) or
                al_eq(head(f), sym("ensures")) or
                al_eq(head(f), sym("decreases")))):
            ebnd = (map_put(bnd, sym("result"), True) if al_eq(head(f), sym("ensures")) else bnd)
            return xan_let_ok((er(xan_mod_rw_expr_list(tail(f), cur_mod, ldefs, ltyps, impenv, mods, tparams, ebnd, None)))(), xan_mod_rw_clauses_and_body(tail(rest), cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, cons(cons(head(f), er), acc)))
        else:
            return xan_let_ok((br(xan_mod_rw_expr_list(rest, cur_mod, ldefs, ltyps, impenv, mods, tparams, bnd, None)))(), cons(True, xan_rev_append(acc, br)))

# Flatten one top-level or module-body declaration (def, struct, data, law) into qualified top-level form.
def xan_mod_rw_form(f, cur_mod, ldefs, ltyps, impenv, mods):
    if ((not pairp(f)) or (not al_truthy(xan_proper_list_p(f))) or (not symbolp(head(f)))):
        return cons(True, [f])
    else:
        hd = head(f)
        if (al_eq(hd, sym("import")) or al_eq(hd, sym("export"))):
            return cons(True, None)
        elif al_truthy(xan_def_head_p(hd)):
            hdr = (xan_parse_def_header(head(tail(f))) if pairp(tail(f)) else None)
            if ((xan_proper_list_len(f) < 4) or (hdr is None) or (not al_truthy(xan_proper_list_p(nth(2, f))))):
                return cons(None, "Module error: malformed def/defun form")
            else:
                nm = head(hdr)
                raw_ps = tail(hdr)
                nnm = (nm if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(nm))))
                nhdr = (nnm if (raw_ps is None) else cons(nnm, raw_ps))
                ps = nth(2, f)
                return xan_let_ok((sp(xan_split_def_params(raw_ps, ("def " + str(nm)))))(), (
                    lambda tp_set:
                        xan_let_ok((pr(xan_mod_rw_params(ps, cur_mod, ldefs, ltyps, impenv, mods, tp_set, {}, None)))(), (
                            lambda ps1:
                                (
                                    lambda bnd:
                                        (
                                            lambda rest0:
                                                (
                                                    lambda has_ret:
                                                        xan_let_ok((rr(
                                                            (
                                                                xan_mod_rw_ret_spec(head(tail(rest0)), cur_mod, ldefs, ltyps, impenv, mods, tp_set, bnd)
                                                                if al_truthy(has_ret)
                                                                else cons(True, None)
                                                            )
                                                        ))(), (
                                                            lambda rest1:
                                                                (
                                                                    lambda has_cap:
                                                                        (
                                                                            lambda cap_tok:
                                                                                (
                                                                                    lambda rest2:
                                                                                        xan_let_ok((br(xan_mod_rw_clauses_and_body(rest2, cur_mod, ldefs, ltyps, impenv, mods, tp_set, bnd, None)))(), (
                                                                                            lambda tail1:
                                                                                                (
                                                                                                    lambda tail2:
                                                                                                        cons(True, [cons(hd, cons(nhdr, cons(ps1, tail2)))])
                                                                                                )((cons(sym("->"), cons(rr, tail1)) if al_truthy(has_ret) else tail1))
                                                                                        )((cons(cap_tok, br) if al_truthy(has_cap) else br)))
                                                                                )((tail(rest1) if al_truthy(has_cap) else rest1))
                                                                        )((head(rest1) if al_truthy(has_cap) else None))
                                                                )((
                                                                        (pairp(tail(rest1)) if al_truthy(xan_cap_form_p(head(rest1))) else None)
                                                                        if pairp(rest1)
                                                                        else None
                                                                    ))
                                                        )((tail(tail(rest0)) if al_truthy(has_ret) else rest0)))
                                                )((
                                                        (pairp(tail(rest0)) if al_truthy(xan_arrow_sym_p(head(rest0))) else None)
                                                        if pairp(rest0)
                                                        else None
                                                    ))
                                        )(tail(tail(tail(f))))
                                )(tail(pr))
                        )(head(pr)))
                )(xan_mod_bind_syms(head(sp), {})))
        elif al_eq(hd, sym("type")):
            hdr = (xan_parse_type_header(head(tail(f))) if al_num_eq(xan_proper_list_len(f), 3) else None)
            if (hdr is None):
                return cons(None, "Module error: malformed type alias")
            else:
                tn = head(hdr)
                ntn = (tn if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(tn))))
                tps = tail(hdr)
                nhdr = (ntn if (tps is None) else cons(ntn, tps))
                tp_set = xan_mod_bind_syms(tps, {})
                return xan_let_ok((_tchk(xan_validate_tparams(tps, ("type " + str(tn)))))(tr(xan_mod_rw_type(nth(2, f), cur_mod, ltyps, impenv, mods, tp_set))), cons(True, [[sym("type"), nhdr, tr]]))
        elif (al_eq(hd, sym("struct")) or al_eq(hd, sym("defstruct"))):
            hdr = (xan_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
            if (hdr is None):
                return cons(None, "Module error: malformed struct")
            else:
                tn = head(hdr)
                ntn = (tn if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(tn))))
                tps = tail(hdr)
                nhdr = (ntn if (tps is None) else cons(ntn, tps))
                tp_set = xan_mod_bind_syms(tps, {})
                return xan_let_ok((_tchk(xan_validate_tparams(tps, ("struct " + str(tn)))))(fr(xan_mod_rw_struct_fields(tail(tail(f)), cur_mod, ltyps, impenv, mods, tp_set, None))), cons(True, [cons(hd, cons(nhdr, fr))]))
        elif al_eq(hd, sym("data")):
            hdr = (xan_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
            if (hdr is None):
                return cons(None, "Module error: malformed data")
            else:
                tn = head(hdr)
                ntn = (tn if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(tn))))
                tps = tail(hdr)
                nhdr = (ntn if (tps is None) else cons(ntn, tps))
                tp_set = xan_mod_bind_syms(tps, {})
                return xan_let_ok((_tchk(xan_validate_tparams(tps, ("data " + str(tn)))))(vr(xan_mod_rw_data_vars(tail(tail(f)), cur_mod, ltyps, impenv, mods, tp_set, None))), cons(True, [cons(sym("data"), cons(nhdr, vr))]))
        elif (al_eq(hd, sym("law")) or al_eq(hd, sym("bidi-law")) or al_eq(hd, sym("verify-theorem"))):
            if (not al_truthy(xan_law_form_valid_p(f))):
                return cons(None, "Module error: malformed law form")
            else:
                lnm = head(tail(f))
                nlnm = (lnm if (cur_mod is None) else xan_mod_qual_sym(cur_mod, string_downcase(str(lnm))))
                lvars = nth(2, f)
                return xan_let_ok((_vchk(xan_check_unique_syms(lvars, {}, ("law " + str(nlnm)))))(), (
                    lambda lbnd:
                        xan_let_ok((lr(xan_mod_rw_expr(nth(3, f), cur_mod, ldefs, ltyps, impenv, mods, {}, lbnd)))(rr(xan_mod_rw_expr(nth(4, f), cur_mod, ldefs, ltyps, impenv, mods, {}, lbnd))), cons(True, [[hd, nlnm, lvars, lr, rr]]))
                )(xan_mod_bind_syms(lvars, {})))
        else:
            return xan_let_ok((er(xan_mod_rw_expr(f, cur_mod, ldefs, ltyps, impenv, mods, {}, {})))(), cons(True, [er]))

# Flatten a list of module or top-level forms into a single flat form stream.
def xan_mod_rw_form_list(fs, cur_mod, ldefs, ltyps, impenv, mods, acc):
    if (fs is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((r(xan_mod_rw_form(head(fs), cur_mod, ldefs, ltyps, impenv, mods)))(), xan_mod_rw_form_list(tail(fs), cur_mod, ldefs, ltyps, impenv, mods, xan_rev_append(r, acc)))

# Collect and scan all module declarations, top-level imports, and top-level forms before flattening.
def xan_mod_collect_all(forms, mods, mod_order, top_imps, top_forms):
    if (forms is None):
        return cons(True, [mods, reverse(mod_order), reverse(top_imps), reverse(top_forms)])
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xan_proper_list_p(f)) and al_eq(head(f), sym("module"))):
            if ((xan_proper_list_len(f) < 2) or (not symbolp(head(tail(f))))):
                return cons(None, "Module error: malformed module declaration")
            else:
                mname = string_downcase(str(head(tail(f))))
                if (not al_truthy(xan_mod_valid_name_p(mname))):
                    return cons(None, ("Module error: invalid module name '" + mname + "'"))
                elif (mname in mods):
                    return cons(None, ("Module error: duplicate module '" + mname + "'"))
                else:
                    return xan_let_ok((mv(xan_mod_scan_body(tail(tail(f)), mname, None, {}, {}, {}, {}, None)))(vr(xan_mod_verify_exports(al_at(mv, 0), al_at(mv, 1), al_at(mv, 2), mname))), (
                        lambda expset:
                            (
                                lambda rec:
                                    xan_mod_collect_all(tail(forms), map_put(mods, mname, rec), cons(mname, mod_order), top_imps, top_forms)
                            )([al_at(mv, 0), al_at(mv, 1), al_at(mv, 2), al_at(mv, 3), al_at(mv, 4), expset, tail(tail(f))])
                    )(xan_mod_list_to_str_set(al_at(mv, 0), {})))
        elif (pairp(f) and al_truthy(xan_proper_list_p(f)) and al_eq(head(f), sym("import"))):
            if ((tail(f) is None) or
                (not symbolp(head(tail(f)))) or
                (not al_truthy(xan_mod_valid_name_p(string_downcase(str(head(tail(f)))))))):
                return cons(None, "Module error: invalid top-level import")
            else:
                return xan_mod_collect_all(tail(forms), mods, mod_order, cons(f, top_imps), top_forms)
        else:
            return xan_mod_collect_all(tail(forms), mods, mod_order, top_imps, cons(f, top_forms))

# Run DFS cycle detection across all declared modules to reject circular imports.
def xan_mod_check_cycles(morder, mods, visited):
    if (morder is None):
        return cons(True, None)
    else:
        return xan_let_ok((r(xan_mod_cycle_dfs(head(morder), mods, {}, visited)))(), xan_mod_check_cycles(tail(morder), mods, r))

# Flatten every module's body in declaration order using its resolved import environment.
def xan_mod_flatten_mods(morder, mods, acc):
    if (morder is None):
        return cons(True, reverse(acc))
    else:
        mn = head(morder)
        minfo = mods.get(mn)
        return xan_let_ok((ier(xan_mod_build_impenv(al_at(minfo, 4), mn, mods, {}, {}, {}, {}, {})))(fr(xan_mod_rw_form_list(al_at(minfo, 6), mn, al_at(minfo, 1), al_at(minfo, 2), ier, mods, None))), xan_mod_flatten_mods(tail(morder), mods, xan_rev_append(fr, acc)))

# Collect top-level struct, data, and type alias names so top-level return specs recognize local type heads.
def xan_mod_collect_top_typs(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            al_truthy(xan_proper_list_p(f)) and
            pairp(tail(f)) and
            symbolp(head(f)) and
            (al_eq(head(f), sym("struct")) or
                al_eq(head(f), sym("defstruct")) or
                al_eq(head(f), sym("data")) or
                al_eq(head(f), sym("type")))):
            hdr = xan_parse_type_header(head(tail(f)))
            if (hdr is None):
                return xan_mod_collect_top_typs(tail(forms), acc)
            else:
                return xan_mod_collect_top_typs(tail(forms), map_put(acc, string_downcase(str(head(hdr))), True))
        else:
            return xan_mod_collect_top_typs(tail(forms), acc)

# Collect top-level def/defun/def-/defun-local names so top-level value definitions are not hijacked by unqualified imports.
def xan_mod_collect_top_defs(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            al_truthy(xan_proper_list_p(f)) and
            pairp(tail(f)) and
            symbolp(head(f)) and
            al_truthy(xan_def_head_p(head(f)))):
            hdr = xan_parse_def_header(head(tail(f)))
            if (hdr is None):
                return xan_mod_collect_top_defs(tail(forms), acc)
            else:
                return xan_mod_collect_top_defs(tail(forms), map_put(acc, string_downcase(str(head(hdr))), True))
        else:
            return xan_mod_collect_top_defs(tail(forms), acc)

# Validate exports, imports, and acyclic module dependencies and flatten all modules into top-level forms.
def xan_flatten_modules(forms):
    if (not al_truthy(xan_mod_has_forms_p(forms))):
        return cons(True, forms)
    else:
        return xan_let_ok((cv(xan_mod_collect_all(forms, {}, None, None, None)))(), (
            lambda mods:
                (
                    lambda morder:
                        (
                            lambda top_imps:
                                (
                                    lambda top_forms:
                                        (
                                            lambda top_defs:
                                                (
                                                    lambda top_typs:
                                                        xan_let_ok((cycr(xan_mod_check_cycles(morder, mods, {})))(), xan_let_ok((mr(xan_mod_flatten_mods(morder, mods, None)))(
                                                            tier(xan_mod_build_impenv(top_imps, None, mods, {}, {}, {}, {}, {})),
                                                            tfr(xan_mod_rw_form_list(top_forms, None, top_defs, top_typs, tier, mods, None))
                                                        ), cons(True, xan_append_fast(mr, tfr))))
                                                )(xan_mod_collect_top_typs(top_forms, {}))
                                        )(xan_mod_collect_top_defs(top_forms, {}))
                                )(al_at(cv, 3))
                        )(al_at(cv, 2))
                )(al_at(cv, 1))
        )(al_at(cv, 0)))

# Built-in ->> (thread-last) macro expansion (hygienic, runs after module flattening)
# Reject special forms, keywords, and booleans as step heads inside ->> pipelines.
def xan_thread_bad_head_p(hn):
    return (
        al_equal(hn, "quote") or
        (
            al_equal(hn, "__xa_vec_lit") or
            (
                al_equal(hn, "__xan_float") or
                (
                    al_equal(hn, "if") or
                    (
                        al_equal(hn, "cond") or
                        (
                            al_equal(hn, "case") or
                            (
                                al_equal(hn, "match") or
                                (
                                    al_equal(hn, "recv-match") or
                                    (
                                        al_equal(hn, "let") or
                                        (
                                            al_equal(hn, "let*") or
                                            (
                                                al_equal(hn, "par-let") or
                                                (
                                                    al_equal(hn, "mv-let") or
                                                    (
                                                        al_equal(hn, "bind") or
                                                        (
                                                            al_equal(hn, "lambda") or
                                                            (
                                                                al_equal(hn, "progn") or
                                                                (
                                                                    al_equal(hn, "and") or
                                                                    (
                                                                        al_equal(hn, "or") or
                                                                        (
                                                                            al_equal(hn, "def") or
                                                                            (
                                                                                al_equal(hn, "defun") or
                                                                                (
                                                                                    al_equal(hn, "def-") or
                                                                                    (
                                                                                        al_equal(hn, "defun-local") or
                                                                                        (
                                                                                            al_equal(hn, "struct") or
                                                                                            (
                                                                                                al_equal(hn, "defstruct") or
                                                                                                (
                                                                                                    al_equal(hn, "data") or
                                                                                                    (
                                                                                                        al_equal(hn, "module") or
                                                                                                        (
                                                                                                            al_equal(hn, "import") or
                                                                                                            (
                                                                                                                al_equal(hn, "export") or
                                                                                                                (
                                                                                                                    al_equal(hn, "setq") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "defvar") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "while") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "with-arena") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "catch-return") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "return-val") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "values") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "future") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "map") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(hn, "->>") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(hn, "quasiquote") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(hn, "unquote") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(hn, "unquote-splicing") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(hn, "defmacro") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(hn, "requires") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(hn, "ensures") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(hn, "decreases") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(hn, "law") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(hn, "bidi-law") or
                                                                                                                                                                                            (al_equal(hn, "verify-theorem") or (al_equal(hn, "nil") or al_equal(hn, "t")))
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Fast-path scan checking whether any form in the AST mentions the ->> thread-last macro.
def xan_has_thread_loop(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if al_eq(e, sym("->>")):
            return True
        elif pairp(e):
            return xan_has_thread_loop(cons(head(e), cons(tail(e), rem)))
        elif vecp(e):
            return xan_has_thread_loop(cons(xan_vec_to_list(e), rem))
        else:
            return xan_has_thread_loop(rem)

# Collect all existing lowercase symbol names in the program so ->> generates collision-free __th_N binders.
def xan_thread_used_loop(stk, used):
    if (stk is None):
        return used
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            return xan_thread_used_loop(rem, map_put(used, string_downcase(str(e)), True))
        elif pairp(e):
            return xan_thread_used_loop(cons(head(e), cons(tail(e), rem)), used)
        elif vecp(e):
            return xan_thread_used_loop(cons(xan_vec_to_list(e), rem), used)
        else:
            return xan_thread_used_loop(rem, used)

# Allocate the next fresh hygienic __th_N temporary symbol not present in the source AST.
def xan_thread_fresh(n, used):
    nm = ("__th_" + str(n))
    if (nm in used):
        return xan_thread_fresh(al_wrap((n + 1)), used)
    else:
        return (string_to_symbol(nm), al_wrap((n + 1)), map_put(used, nm, True))

# Thread a temporary variable into the final argument position of one ->> pipeline step.
def xan_thread_apply_step(st, tsym):
    if symbolp(st):
        if ((st is None) or al_eq(st, True) or al_truthy(xan_thread_bad_head_p(string_downcase(str(st))))):
            return xan_err_cat("Invalid ->> step: ", format_sexp(st))
        else:
            return cons(True, [st, tsym])
    elif (pairp(st) and al_truthy(xan_proper_list_p(st))):
        shd = head(st)
        if (symbolp(shd) and
            (not (shd is None)) and
            (not al_eq(shd, True)) and
            (not al_truthy(xan_thread_bad_head_p(string_downcase(str(shd)))))):
            return cons(True, xan_append_fast(st, [tsym]))
        else:
            return xan_err_cat("Invalid ->> step: ", format_sexp(st))
    else:
        return xan_err_cat("Invalid ->> step: ", format_sexp(st))

# Lower a multi-step ->> pipeline into a sequential let* binding chain.
def xan_thread_build_letstar(steps, prev_sym, n, used, acc):
    ar = xan_thread_apply_step(head(steps), prev_sym)
    if (head(ar) is None):
        return (None, tail(ar), n, used)
    elif (tail(steps) is None):
        return (True, [sym("let*"), reverse(acc), tail(ar)], n, used)
    else:
        nsym, n1, u1 = xan_thread_fresh(n, used)
        return xan_thread_build_letstar(tail(steps), nsym, n1, u1, cons([nsym, tail(ar)], acc))

# Extend the lexical binder map across a list of match sub-patterns during ->> expansion.
def xan_thread_pat_bind_list(ps, bnd):
    if (ps is None):
        return bnd
    else:
        return xan_thread_pat_bind_list(tail(ps), xan_thread_pat_bind(head(ps), bnd))

# Record variables bound by a match pattern so shadowed ->> calls are rejected as hygiene errors.
def xan_thread_pat_bind(pat, bnd):
    if symbolp(pat):
        if ((pat is None) or al_eq(pat, True) or al_eq(pat, sym("_"))):
            return bnd
        else:
            return map_put(bnd, pat, True)
    elif (pairp(pat) and al_truthy(xan_proper_list_p(pat))):
        hd = head(pat)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return bnd
        else:
            return xan_thread_pat_bind_list(tail(pat), bnd)
    else:
        return bnd

# Hygienically expand ->> pipelines across a list of expressions.
def xan_thread_expand_list(xs, n, used, bnd, acc):
    if (xs is None):
        return (True, reverse(acc), n, used)
    else:
        ok, v, n1, u1 = xan_thread_expand_expr(head(xs), n, used, bnd)
        if (ok is None):
            return (None, v, n1, u1)
        else:
            return xan_thread_expand_list(tail(xs), n1, u1, bnd, cons(v, acc))

# Expand ->> in let/let*/par-let binding RHSes while tracking shadowed local binders.
def xan_thread_expand_bnds(bnds, n, used, eval_bnd, body_bnd, seq_p, acc):
    if (bnds is None):
        return (True, reverse(acc), n, used, body_bnd)
    else:
        b = head(bnds)
        lp = (
            xan_let_lhs_parts(head(b))
            if (pairp(b) and al_truthy(xan_proper_list_p(b)) and al_num_eq(xan_proper_list_len(b), 2))
            else None
        )
        if (not (lp is None)):
            ok, rv, n1, u1 = xan_thread_expand_expr(head(tail(b)), n, used, eval_bnd)
            if (ok is None):
                return (None, rv, n1, u1, body_bnd)
            else:
                nbnd = map_put(body_bnd, head(lp), True)
                neval = (nbnd if al_truthy(seq_p) else eval_bnd)
                return xan_thread_expand_bnds(tail(bnds), n1, u1, neval, nbnd, seq_p, cons([head(b), rv], acc))
        else:
            return xan_thread_expand_bnds(tail(bnds), n, used, eval_bnd, body_bnd, seq_p, cons(b, acc))

# Expand ->> pipelines inside cond clause tests and bodies.
def xan_thread_expand_cond(cls, n, used, bnd, acc):
    if (cls is None):
        return (True, reverse(acc), n, used)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl))):
            ok, cl2, n1, u1 = xan_thread_expand_list(cl, n, used, bnd, None)
            if (ok is None):
                return (None, cl2, n1, u1)
            else:
                return xan_thread_expand_cond(tail(cls), n1, u1, bnd, cons(cl2, acc))
        else:
            return xan_thread_expand_cond(tail(cls), n, used, bnd, cons(cl, acc))

# Expand ->> pipelines inside case branch bodies while keeping literal keys intact.
def xan_thread_expand_case(cls, n, used, bnd, acc):
    if (cls is None):
        return (True, reverse(acc), n, used)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl))):
            ok, b2, n1, u1 = xan_thread_expand_list(tail(cl), n, used, bnd, None)
            if (ok is None):
                return (None, b2, n1, u1)
            else:
                return xan_thread_expand_case(tail(cls), n1, u1, bnd, cons(cons(head(cl), b2), acc))
        else:
            return xan_thread_expand_case(tail(cls), n, used, bnd, cons(cl, acc))

# Expand ->> pipelines inside match :when guards and bodies with pattern variables shadowed.
def xan_thread_expand_match(cls, n, used, bnd, acc):
    if (cls is None):
        return (True, reverse(acc), n, used)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and pairp(tail(cl))):
            pat = head(cl)
            rest = tail(cl)
            abnd = xan_thread_pat_bind(pat, bnd)
            if (al_truthy(xan_when_kw_p(head(rest))) and pairp(tail(rest)) and pairp(tail(tail(rest)))):
                ok, g2, n1, u1 = xan_thread_expand_expr(head(tail(rest)), n, used, abnd)
                if (ok is None):
                    return (None, g2, n1, u1)
                else:
                    ok2, b2, n2, u2 = xan_thread_expand_list(tail(tail(rest)), n1, u1, abnd, None)
                    if (ok2 is None):
                        return (None, b2, n2, u2)
                    else:
                        return xan_thread_expand_match(tail(cls), n2, u2, bnd, cons(cons(pat, cons(head(rest), cons(g2, b2))), acc))
            else:
                ok, b2, n1, u1 = xan_thread_expand_list(rest, n, used, abnd, None)
                if (ok is None):
                    return (None, b2, n1, u1)
                else:
                    return xan_thread_expand_match(tail(cls), n1, u1, bnd, cons(cons(pat, b2), acc))
        else:
            return xan_thread_expand_match(tail(cls), n, used, bnd, cons(cl, acc))

# Hygienically expand ->> pipelines within an expression, enforcing syntax and shadowing rules.
def xan_thread_expand_expr(expr, n, used, bnd):
    if (not pairp(expr)):
        return (True, expr, n, used)
    elif (not al_truthy(xan_proper_list_p(expr))):
        if (symbolp(head(expr)) and al_eq(head(expr), sym("->>"))):
            return (None, "Malformed ->>: improper argument list", n, used)
        else:
            return (True, expr, n, used)
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xan_thread_expand_list(expr, n, used, bnd, None)
        elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return (True, expr, n, used)
        elif al_eq(hd, sym("->>")):
            if (sym("->>") in bnd):
                return (None, "Hygiene violation: cannot call local variable '->>' in call-head position", n, used)
            elif (args is None):
                return (None, "Syntax error: ->> requires at least 1 argument", n, used)
            elif (tail(args) is None):
                return xan_thread_expand_expr(head(args), n, used, bnd)
            else:
                tsym, n1, u1 = xan_thread_fresh(n, used)
                ok, built, n2, u2 = xan_thread_build_letstar(tail(args), tsym, n1, u1, [[tsym, head(args)]])
                if (ok is None):
                    return (None, built, n2, u2)
                else:
                    return xan_thread_expand_expr(built, n2, u2, bnd)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("let*")) or al_eq(hd, sym("par-let"))) and
            pairp(args) and
            al_truthy(xan_proper_list_p(head(args)))):
            ok, b2, n1, u1, nbnd = xan_thread_expand_bnds(head(args), n, used, bnd, bnd, al_eq(hd, sym("let*")), None)
            if (ok is None):
                return (None, b2, n1, u1)
            else:
                ok2, bd2, n2, u2 = xan_thread_expand_list(tail(args), n1, u1, nbnd, None)
                if (ok2 is None):
                    return (None, bd2, n2, u2)
                else:
                    return (True, cons(hd, cons(b2, bd2)), n2, u2)
        elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and
            (not (hd in bnd)) and
            pairp(args) and
            pairp(tail(args))):
            ok, p2, n1, u1 = xan_thread_expand_expr(head(tail(args)), n, used, bnd)
            if (ok is None):
                return (None, p2, n1, u1)
            else:
                nbnd = (
                    xan_mod_bind_syms(xan_extract_binder_names(head(args), None), bnd)
                    if al_truthy(xan_proper_list_p(head(args)))
                    else bnd
                )
                ok2, bd2, n2, u2 = xan_thread_expand_list(tail(tail(args)), n1, u1, nbnd, None)
                if (ok2 is None):
                    return (None, bd2, n2, u2)
                else:
                    return (True, cons(hd, cons(head(args), cons(p2, bd2))), n2, u2)
        elif (al_eq(hd, sym("lambda")) and (not (hd in bnd)) and pairp(args)):
            nbnd = (
                xan_mod_bind_syms(xan_extract_binder_names(head(args), None), bnd)
                if al_truthy(xan_proper_list_p(head(args)))
                else bnd
            )
            lrest = tail(args)
            if (pairp(lrest) and
                al_truthy(xan_arrow_sym_p(head(lrest))) and
                pairp(tail(lrest)) and
                pairp(tail(tail(lrest)))):
                ok, bd2, n1, u1 = xan_thread_expand_list(tail(tail(lrest)), n, used, nbnd, None)
                if (ok is None):
                    return (None, bd2, n1, u1)
                else:
                    return (True, cons(hd, cons(head(args), cons(head(lrest), cons(head(tail(lrest)), bd2)))), n1, u1)
            else:
                ok, bd2, n1, u1 = xan_thread_expand_list(lrest, n, used, nbnd, None)
                if (ok is None):
                    return (None, bd2, n1, u1)
                else:
                    return (True, cons(hd, cons(head(args), bd2)), n1, u1)
        elif al_eq(hd, sym("cond")):
            ok, c2, n1, u1 = xan_thread_expand_cond(args, n, used, bnd, None)
            if (ok is None):
                return (None, c2, n1, u1)
            else:
                return (True, cons(hd, c2), n1, u1)
        elif (al_eq(hd, sym("case")) and pairp(args)):
            ok, k2, n1, u1 = xan_thread_expand_expr(head(args), n, used, bnd)
            if (ok is None):
                return (None, k2, n1, u1)
            else:
                ok2, c2, n2, u2 = xan_thread_expand_case(tail(args), n1, u1, bnd, None)
                if (ok2 is None):
                    return (None, c2, n2, u2)
                else:
                    return (True, cons(hd, cons(k2, c2)), n2, u2)
        elif (al_eq(hd, sym("match")) and pairp(args)):
            ok, s2, n1, u1 = xan_thread_expand_expr(head(args), n, used, bnd)
            if (ok is None):
                return (None, s2, n1, u1)
            else:
                ok2, c2, n2, u2 = xan_thread_expand_match(tail(args), n1, u1, bnd, None)
                if (ok2 is None):
                    return (None, c2, n2, u2)
                else:
                    return (True, cons(hd, cons(s2, c2)), n2, u2)
        else:
            ok, a2, n1, u1 = xan_thread_expand_list(args, n, used, bnd, None)
            if (ok is None):
                return (None, a2, n1, u1)
            else:
                return (True, cons(hd, a2), n1, u1)

# Expand ->> pipelines inside inline parameter refinement predicates while binding parameter names.
def xan_thread_expand_params(ps, n, used, bnd, acc):
    if (ps is None):
        return (True, reverse(acc), n, used, bnd)
    else:
        p = head(ps)
        if symbolp(p):
            return xan_thread_expand_params(tail(ps), n, used, map_put(bnd, p, True), cons(p, acc))
        elif (pairp(p) and
            al_truthy(xan_proper_list_p(p)) and
            al_num_eq(xan_proper_list_len(p), 2) and
            symbolp(head(p))):
            return xan_thread_expand_params(tail(ps), n, used, map_put(bnd, head(p), True), cons(p, acc))
        elif (pairp(p) and
            al_truthy(xan_proper_list_p(p)) and
            al_num_eq(xan_proper_list_len(p), 3) and
            symbolp(head(p))):
            nbnd = map_put(bnd, head(p), True)
            ok, pr2, n1, u1 = xan_thread_expand_expr(nth(2, p), n, used, nbnd)
            if (ok is None):
                return (None, pr2, n1, u1, nbnd)
            else:
                return xan_thread_expand_params(tail(ps), n1, u1, nbnd, cons([head(p), head(tail(p)), pr2], acc))
        else:
            return xan_thread_expand_params(tail(ps), n, used, bnd, cons(p, acc))

# Expand ->> pipelines in return refinements, contract clauses, and function body expressions.
def xan_thread_expand_rest(rest, n, used, bnd):
    if (pairp(rest) and
        al_truthy(xan_arrow_sym_p(head(rest))) and
        pairp(tail(rest)) and
        pairp(tail(tail(rest)))):
        rt = head(tail(rest))
        after = tail(tail(rest))
        ok, rt2, n1, u1 = (
    (
        lambda okp, pr2, np, up:
            ((None, pr2, np, up) if (okp is None) else (True, [head(rt), pr2], np, up))
    )(*(xan_thread_expand_expr(head(tail(rt)), n, used, map_put(bnd, sym("result"), True))))
    if (pairp(rt) and
        al_truthy(xan_proper_list_p(rt)) and
        al_num_eq(xan_proper_list_len(rt), 2) and
        pairp(head(tail(rt))) and
        (not (symbolp(head(rt)) and
            al_truthy((
                lambda s0:
                    (
                        al_equal(s0, "?") or
                        (
                            al_equal(s0, "tuple") or
                            (al_equal(s0, "values") or (al_equal(s0, "fn") or al_equal(s0, "struct")))
                        )
                    )
            )(string_downcase(str(head(rt))))))))
    else (True, rt, n, used)
)
        if (ok is None):
            return (None, rt2, n1, u1)
        elif (pairp(after) and al_truthy(xan_cap_form_p(head(after))) and pairp(tail(after))):
            ok2, b2, n2, u2 = xan_thread_expand_list(tail(after), n1, u1, bnd, None)
            if (ok2 is None):
                return (None, b2, n2, u2)
            else:
                return (True, cons(head(rest), cons(rt2, cons(head(after), b2))), n2, u2)
        else:
            ok2, b2, n2, u2 = xan_thread_expand_list(after, n1, u1, bnd, None)
            if (ok2 is None):
                return (None, b2, n2, u2)
            else:
                return (True, cons(head(rest), cons(rt2, b2)), n2, u2)
    elif (pairp(rest) and al_truthy(xan_cap_form_p(head(rest))) and pairp(tail(rest))):
        ok, b2, n1, u1 = xan_thread_expand_list(tail(rest), n, used, bnd, None)
        if (ok is None):
            return (None, b2, n1, u1)
        else:
            return (True, cons(head(rest), b2), n1, u1)
    else:
        return xan_thread_expand_list(rest, n, used, bnd, None)

# Expand ->> pipelines across all top-level definitions, laws, and expressions.
def xan_thread_expand_top_loop(forms, n, used, acc):
    if (forms is None):
        return cons(True, reverse(acc))
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xan_proper_list_p(f)) and symbolp(head(f))):
            hd = head(f)
            if (al_eq(hd, sym("struct")) or
                al_eq(hd, sym("defstruct")) or
                al_eq(hd, sym("data")) or
                al_eq(hd, sym("type")) or
                al_eq(hd, sym("export"))):
                return xan_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))
            elif (al_truthy(xan_def_head_p(hd)) and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                al_truthy(xan_proper_list_p(nth(2, f)))):
                ok, ps2, n1, u1, bnd = xan_thread_expand_params(nth(2, f), n, used, {}, None)
                if (ok is None):
                    return cons(None, ps2)
                else:
                    ok2, r2, n2, u2 = xan_thread_expand_rest(tail(tail(tail(f))), n1, u1, bnd)
                    if (ok2 is None):
                        return cons(None, r2)
                    else:
                        return xan_thread_expand_top_loop(tail(forms), n2, u2, cons(cons(hd, cons(head(tail(f)), cons(ps2, r2))), acc))
            elif ((al_eq(hd, sym("law")) or al_eq(hd, sym("bidi-law")) or al_eq(hd, sym("verify-theorem"))) and
                (xan_proper_list_len(f) >= 5) and
                symbolp(head(tail(f))) and
                al_truthy(xan_proper_list_p(nth(2, f)))):
                lbnd = (xan_mod_bind_syms(nth(2, f), {}) if al_truthy(xan_all_symbols_p(nth(2, f))) else {})
                ok1, l2, n1, u1 = xan_thread_expand_expr(nth(3, f), n, used, lbnd)
                if (ok1 is None):
                    return cons(None, l2)
                else:
                    ok2, r2, n2, u2 = xan_thread_expand_expr(nth(4, f), n1, u1, lbnd)
                    if (ok2 is None):
                        return cons(None, r2)
                    else:
                        return xan_thread_expand_top_loop(tail(forms), n2, u2, cons(
                            cons(hd, cons(head(tail(f)), cons(nth(2, f), cons(l2, cons(r2, tail(tail(tail(tail(tail(f)))))))))),
                            acc
                        ))
            else:
                ok, f2, n1, u1 = xan_thread_expand_expr(f, n, used, {})
                if (ok is None):
                    return cons(None, f2)
                else:
                    return xan_thread_expand_top_loop(tail(forms), n1, u1, cons(f2, acc))
        elif (pairp(f) and symbolp(head(f)) and al_eq(head(f), sym("->>"))):
            return cons(None, "Malformed ->>: improper argument list")
        else:
            return xan_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))

# Hygienically desugar all ->> thread-last forms across a flattened program.
def xan_expand_thread_forms(forms):
    if (not al_truthy(xan_has_thread_loop([forms]))):
        return cons(True, forms)
    else:
        used = xan_thread_used_loop([forms], {})
        return xan_thread_expand_top_loop(forms, 1, used, None)

# Reject invalid uniqueness prefixes like !i64 (only vec/map/typed-vecs allowed)
def xan_valid_bang_type_p(sym_2):
    s = string_downcase(str(sym_2))
    if ((al_len(s) > 0) and al_num_eq(al_at(s, 0), 33)):
        return (xan_bang_base_p(al_sub(s, 1, al_len(s))) if (al_len(s) > 1) else None)
    else:
        return True

# Return true if a resolved type expression carries a top-level '!' uniqueness sigil.
def xan_type_is_unique_p(ty):
    return al_or(
        (xan_sym_bang_p(ty) if symbolp(ty) else None),
        lambda: ((xan_sym_bang_p(head(ty)) if symbolp(head(ty)) else None) if pairp(ty) else None)
    )

# Construct (? inner) while collapsing nested (? (? T)) into (? T).
def xan_collapse_opt_type(inner):
    if (pairp(inner) and
        al_truthy(xan_proper_list_p(inner)) and
        al_num_eq(xan_proper_list_len(inner), 2) and
        symbolp(head(inner)) and
        al_equal(string_downcase(str(head(inner))), "?")):
        return inner
    else:
        return [sym("?"), inner]

# Return true if any element in a list of type expressions mentions future or (future T) directly or via struct/data fields.
def xan_type_list_mentions_future_p(xs, smap, dmap, visited):
    if (xs is None):
        return None
    elif al_truthy(xan_type_mentions_future_p(head(xs), smap, dmap, visited)):
        return True
    else:
        return xan_type_list_mentions_future_p(tail(xs), smap, dmap, visited)

# Return true if any (field-name . field-type) spec mentions future or (future T) directly or transitively.
def xan_fields_mention_future_p(fspecs, smap, dmap, visited):
    if (fspecs is None):
        return None
    elif al_truthy(xan_type_mentions_future_p(tail(head(fspecs)), smap, dmap, visited)):
        return True
    else:
        return xan_fields_mention_future_p(tail(fspecs), smap, dmap, visited)

# Return true if any ADT variant field spec mentions future or (future T) directly or transitively.
def xan_variants_mention_future_p(vs, smap, dmap, visited):
    if (vs is None):
        return None
    elif al_truthy(xan_fields_mention_future_p(tail(head(vs)), smap, dmap, visited)):
        return True
    else:
        return xan_variants_mention_future_p(tail(vs), smap, dmap, visited)

# Return true if a resolved type expression mentions future or (future T) directly or through referenced struct/data fields.
def xan_type_mentions_future_p(ty, smap, dmap, visited):
    if symbolp(ty):
        if al_equal(string_downcase(str(ty)), "future"):
            return True
        elif ((not (smap is None)) and (ty in smap) and (not (ty in visited))):
            return xan_fields_mention_future_p(al_at(smap.get(ty), 1), smap, dmap, map_put(visited, ty, True))
        elif ((not (dmap is None)) and (ty in dmap) and (not (ty in visited))):
            return xan_variants_mention_future_p(al_at(dmap.get(ty), 1), smap, dmap, map_put(visited, ty, True))
        else:
            return None
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        s = string_downcase(str(hd))
        if al_equal(s, "future"):
            return True
        elif ((al_eq(hd, sym("__xan_nom")) or al_equal(s, "struct")) and
            al_num_eq(xan_proper_list_len(ty), 2) and
            symbolp(head(tail(ty)))):
            return xan_type_mentions_future_p(head(tail(ty)), smap, dmap, visited)
        elif (al_equal(s, "fn") and
            (al_num_eq(xan_proper_list_len(ty), 3) or al_num_eq(xan_proper_list_len(ty), 4)) and
            al_truthy(xan_proper_list_p(head(tail(ty))))):
            return al_or(
                xan_type_list_mentions_future_p(head(tail(ty)), smap, dmap, visited),
                lambda: xan_type_mentions_future_p(nth(2, ty), smap, dmap, visited)
            )
        elif ((not (smap is None)) and (hd in smap)):
            return al_or(
                xan_type_list_mentions_future_p(tail(ty), smap, dmap, visited),
                lambda: (
                    xan_fields_mention_future_p(al_at(smap.get(hd), 1), smap, dmap, map_put(visited, hd, True))
                    if (not (hd in visited))
                    else None
                )
            )
        elif ((not (dmap is None)) and (hd in dmap)):
            return al_or(
                xan_type_list_mentions_future_p(tail(ty), smap, dmap, visited),
                lambda: (
                    xan_variants_mention_future_p(al_at(dmap.get(hd), 1), smap, dmap, map_put(visited, hd, True))
                    if (not (hd in visited))
                    else None
                )
            )
        else:
            return xan_type_list_mentions_future_p(tail(ty), smap, dmap, visited)
    else:
        return None

# Validate that every type argument in a parameterized type list is a well-formed type expression.
def xan_type_expr_list_p(xs, tmap, tparams, ep_set, intarg, allow_nom, allow_val):
    if (xs is None):
        return True
    elif pairp(xs):
        return (
            xan_type_expr_list_p(tail(xs), tmap, tparams, ep_set, intarg, allow_nom, allow_val)
            if al_truthy(xan_type_expr_p_in(head(xs), tmap, tparams, ep_set, intarg, allow_nom, allow_val))
            else None
        )
    else:
        return None

# Check syntactic well-formedness and arity of a type expression, enforcing top-level-only '!', effect scope, and return-only (values ...).
def xan_type_expr_p_in(expr, tmap, tparams, ep_set, intarg, allow_nom, allow_val):
    if symbolp(expr):
        if ((expr is None) or al_eq(expr, True)):
            return None
        elif al_truthy(xan_sym_bang_p(expr)):
            return (xan_valid_bang_type_p(expr) if (intarg is None) else None)
        else:
            return (
                True
                if ((not (tparams is None)) and (expr in tparams))
                else al_or(
                    xan_known_prim_type_p(expr),
                    lambda: (
                        al_bool((not (tmap is None))) and
                        (al_bool((expr in tmap)) and al_bool(al_num_eq(tmap.get(expr), 0)))
                    )
                )
            )
    elif (pairp(expr) and
        al_truthy(xan_proper_list_p(expr)) and
        symbolp(head(expr)) and
        (not (head(expr) is None)) and
        (not al_eq(head(expr), True))):
        hd = head(expr)
        args = tail(expr)
        s = string_downcase(str(hd))
        n = xan_proper_list_len(args)
        if (al_truthy(allow_nom) and al_eq(hd, sym("__xan_nom"))):
            return (
                al_bool(al_num_eq(n, 1)) and
                (
                    symbolp(head(args)) and
                    (
                        al_bool((not (head(args) is None))) and
                        (
                            al_bool((not al_eq(head(args), True))) and
                            (
                                al_bool((not (tmap is None))) and
                                (al_bool((head(args) in tmap)) and al_bool(al_num_eq(tmap.get(head(args)), 0)))
                            )
                        )
                    )
                )
            )
        elif al_truthy(xan_sym_bang_p(hd)):
            if (not (intarg is None)):
                return None
            elif al_equal(s, "!vec"):
                return (
                    xan_type_expr_p_in(head(args), tmap, tparams, ep_set, True, allow_nom, None)
                    if al_num_eq(n, 1)
                    else None
                )
            elif al_equal(s, "!map"):
                return (
                    xan_type_expr_list_p(args, tmap, tparams, ep_set, True, allow_nom, None)
                    if al_num_eq(n, 2)
                    else None
                )
            else:
                return None
        elif (al_equal(s, "list") or
            al_equal(s, "vec") or
            al_equal(s, "pvec") or
            al_equal(s, "?") or
            al_equal(s, "future")):
            return (
                xan_type_expr_p_in(head(args), tmap, tparams, ep_set, True, allow_nom, None)
                if al_num_eq(n, 1)
                else None
            )
        elif (al_equal(s, "map") or al_equal(s, "pair")):
            return (
                xan_type_expr_list_p(args, tmap, tparams, ep_set, True, allow_nom, None)
                if al_num_eq(n, 2)
                else None
            )
        elif al_equal(s, "tuple"):
            return (xan_type_expr_list_p(args, tmap, tparams, ep_set, True, allow_nom, None) if (n >= 1) else None)
        elif al_equal(s, "values"):
            return (
                (xan_type_expr_list_p(args, tmap, tparams, ep_set, True, allow_nom, None) if (n >= 1) else None)
                if al_truthy(allow_val)
                else None
            )
        elif al_equal(s, "struct"):
            return (
                al_bool(al_num_eq(n, 1)) and
                (
                    symbolp(head(args)) and
                    (
                        al_bool((not (head(args) is None))) and
                        (
                            al_bool((not al_eq(head(args), True))) and
                            (
                                al_bool((not al_truthy(xan_sym_bang_p(head(args))))) and
                                (
                                    al_bool((not (tmap is None))) and
                                    (al_bool((head(args) in tmap)) and al_bool(al_num_eq(tmap.get(head(args)), 0)))
                                )
                            )
                        )
                    )
                )
            )
        elif al_equal(s, "fn"):
            return (
                (
                    (
                        (
                            (True if al_num_eq(n, 2) else xan_valid_fn_eff_p(nth(2, args), ep_set))
                            if al_truthy(xan_type_expr_p_in(head(tail(args)), tmap, tparams, ep_set, True, allow_nom, True))
                            else None
                        )
                        if al_truthy(xan_type_expr_list_p(head(args), tmap, tparams, ep_set, True, allow_nom, None))
                        else None
                    )
                    if al_truthy(xan_proper_list_p(head(args)))
                    else None
                )
                if (al_num_eq(n, 2) or al_num_eq(n, 3))
                else None
            )
        elif ((not (tmap is None)) and (hd in tmap) and (tmap.get(hd) > 0)):
            return (
                xan_type_expr_list_p(args, tmap, tparams, ep_set, True, allow_nom, None)
                if al_num_eq(n, tmap.get(hd))
                else None
            )
        else:
            return None
    else:
        return None

# Check whether a raw top-level syntactic type expression is well-formed (forbidding internal __xan_nom wrappers).
def xan_type_expr_p(expr, tmap, tparams, ep_set, allow_val):
    return xan_type_expr_p_in(expr, tmap, tparams, ep_set, None, None, allow_val)

# Check whether an alias-expanded type expression is well-formed, permitting internal __xan_nom nominal wrappers.
def xan_type_expr_expanded_p(expr, tmap, tparams, ep_set, allow_val):
    return xan_type_expr_p_in(expr, tmap, tparams, ep_set, None, True, allow_val)

# Canonicalize type expression into internal kind representation:
# 'int | 'float | 'bool | 'null | 'str | 'sym | 'slice | 'pid | 'i64vec | 'i32vec | 'u8vec | 'f32vec | 'f64vec
# | 'vec | (cons 'vec ek) | 'pvec | (cons 'pvec ek) | 'map | (cons 'map (cons kk vk))
# | 'pair | (cons 'pair (cons ak bk)) | 'fn | (cons 'fn (cons aks rk))
# | (cons 'fn-eff (cons eff-list (cons aks rk))) | (cons 'opt inner)
# | (cons 'tuple elem-ks) | (cons 'values slot-ks)
# | 'list | (cons 'list elem-k) | (cons 'struct (cons sname args))
# | (cons 'data (cons dname args)) | (cons 'tparam sym) | 'any
# Canonicalize a list of type argument expressions into internal semantic kinds with intarg context.
def xan_type_kind_list_in(xs, smap, dmap, tp_bind, intarg, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        k = xan_type_kind_in(head(xs), smap, dmap, tp_bind, intarg)
        if (k is None):
            return cons(None, None)
        else:
            return xan_type_kind_list_in(tail(xs), smap, dmap, tp_bind, intarg, cons(k, acc))

# Canonicalize a validated type expression into internal kind representation while enforcing top-level-only '!'.
def xan_type_kind_in(expr, smap, dmap, tp_bind, intarg):
    if (expr is None):
        return None
    elif symbolp(expr):
        if ((not (tp_bind is None)) and (expr in tp_bind)):
            return tp_bind.get(expr)
        elif al_truthy(xan_sym_bang_p(expr)):
            if (al_truthy(intarg) or (not al_truthy(xan_valid_bang_type_p(expr)))):
                return None
            else:
                s = xan_unbang_type_str(expr)
                if al_equal(s, "i64-vec"):
                    return sym("i64vec")
                elif al_equal(s, "i32-vec"):
                    return sym("i32vec")
                elif al_equal(s, "u8-vec"):
                    return sym("u8vec")
                elif al_equal(s, "f32-vec"):
                    return sym("f32vec")
                elif al_equal(s, "f64-vec"):
                    return sym("f64vec")
                elif al_equal(s, "vec"):
                    return sym("vec")
                elif al_equal(s, "map"):
                    return sym("map")
                else:
                    return None
        else:
            s = string_downcase(str(expr))
            if (al_equal(s, "i64") or al_equal(s, "int") or al_equal(s, "fixnum")):
                return sym("int")
            elif (al_equal(s, "f64") or al_equal(s, "float")):
                return sym("float")
            elif (al_equal(s, "bool") or al_equal(s, "boolean")):
                return sym("bool")
            elif (al_equal(s, "str") or al_equal(s, "string")):
                return sym("str")
            elif (al_equal(s, "sym") or al_equal(s, "symbol")):
                return sym("sym")
            elif al_equal(s, "slice"):
                return sym("slice")
            elif al_equal(s, "pid"):
                return sym("pid")
            elif al_equal(s, "i64-vec"):
                return sym("i64vec")
            elif al_equal(s, "i32-vec"):
                return sym("i32vec")
            elif al_equal(s, "u8-vec"):
                return sym("u8vec")
            elif al_equal(s, "f32-vec"):
                return sym("f32vec")
            elif al_equal(s, "f64-vec"):
                return sym("f64vec")
            elif (al_equal(s, "vec") or al_equal(s, "vector")):
                return sym("vec")
            elif al_equal(s, "pvec"):
                return sym("pvec")
            elif al_equal(s, "map"):
                return sym("map")
            elif al_equal(s, "list"):
                return sym("list")
            elif al_equal(s, "pair"):
                return sym("pair")
            elif (al_equal(s, "fn") or al_equal(s, "function")):
                return sym("fn")
            elif (al_equal(s, "any") or al_equal(s, "val")):
                return sym("any")
            elif al_equal(s, "future"):
                return None
            elif ((not (smap is None)) and
                (expr in smap) and
                al_num_eq(xan_proper_list_len(al_at(smap.get(expr), 0)), 0)):
                return cons(sym("struct"), cons(expr, None))
            elif ((not (dmap is None)) and
                (expr in dmap) and
                al_num_eq(xan_proper_list_len(al_at(dmap.get(expr), 0)), 0)):
                return cons(sym("data"), cons(expr, None))
            else:
                return None
    elif (pairp(expr) and al_truthy(xan_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        s = string_downcase(str(hd))
        n = xan_proper_list_len(args)
        if (al_eq(hd, sym("__xan_nom")) and al_num_eq(n, 1) and symbolp(head(args))):
            nm = head(args)
            if ((not (smap is None)) and
                (nm in smap) and
                al_num_eq(xan_proper_list_len(al_at(smap.get(nm), 0)), 0)):
                return cons(sym("struct"), cons(nm, None))
            elif ((not (dmap is None)) and
                (nm in dmap) and
                al_num_eq(xan_proper_list_len(al_at(dmap.get(nm), 0)), 0)):
                return cons(sym("data"), cons(nm, None))
            else:
                return None
        elif al_truthy(xan_sym_bang_p(hd)):
            if (not (intarg is None)):
                return None
            elif (al_equal(s, "!vec") and al_num_eq(n, 1)):
                ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, True)
                if (ek is None):
                    return None
                else:
                    return cons(sym("vec"), ek)
            elif (al_equal(s, "!map") and al_num_eq(n, 2)):
                kk = xan_type_kind_in(nth(0, args), smap, dmap, tp_bind, True)
                vk = xan_type_kind_in(nth(1, args), smap, dmap, tp_bind, True)
                if ((kk is None) or (vk is None)):
                    return None
                else:
                    return cons(sym("map"), cons(kk, vk))
            else:
                return None
        elif (al_equal(s, "?") and al_num_eq(n, 1)):
            ik = xan_type_kind_in(head(args), smap, dmap, tp_bind, True)
            if (ik is None):
                return None
            elif (pairp(ik) and al_eq(head(ik), sym("opt"))):
                return ik
            else:
                return cons(sym("opt"), ik)
        elif (al_equal(s, "tuple") and (n >= 1)):
            kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, True, None)
            if (head(kr) is None):
                return None
            else:
                return cons(sym("tuple"), tail(kr))
        elif (al_equal(s, "values") and (n >= 1)):
            kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, True, None)
            if (head(kr) is None):
                return None
            else:
                return cons(sym("values"), tail(kr))
        elif al_equal(s, "future"):
            return None
        elif (al_equal(s, "list") and al_num_eq(n, 1)):
            ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, True)
            if (ek is None):
                return None
            else:
                return cons(sym("list"), ek)
        elif (al_equal(s, "vec") and al_num_eq(n, 1)):
            ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, True)
            if (ek is None):
                return None
            else:
                return cons(sym("vec"), ek)
        elif (al_equal(s, "pvec") and al_num_eq(n, 1)):
            ek = xan_type_kind_in(head(args), smap, dmap, tp_bind, True)
            if (ek is None):
                return None
            else:
                return cons(sym("pvec"), ek)
        elif (al_equal(s, "map") and al_num_eq(n, 2)):
            kk = xan_type_kind_in(nth(0, args), smap, dmap, tp_bind, True)
            vk = xan_type_kind_in(nth(1, args), smap, dmap, tp_bind, True)
            if ((kk is None) or (vk is None)):
                return None
            else:
                return cons(sym("map"), cons(kk, vk))
        elif (al_equal(s, "pair") and al_num_eq(n, 2)):
            ak = xan_type_kind_in(nth(0, args), smap, dmap, tp_bind, True)
            bk = xan_type_kind_in(nth(1, args), smap, dmap, tp_bind, True)
            if ((ak is None) or (bk is None)):
                return None
            else:
                return cons(sym("pair"), cons(ak, bk))
        elif (al_equal(s, "fn") and
            (al_num_eq(n, 2) or al_num_eq(n, 3)) and
            al_truthy(xan_proper_list_p(head(args)))):
            akr = xan_type_kind_list_in(head(args), smap, dmap, tp_bind, True, None)
            rk = xan_type_kind_in(head(tail(args)), smap, dmap, tp_bind, True)
            if ((head(akr) is None) or (rk is None)):
                return None
            else:
                enorm = (xan_norm_fn_eff(nth(2, args)) if al_num_eq(n, 3) else None)
                if (enorm is None):
                    return cons(sym("fn"), cons(tail(akr), rk))
                else:
                    return cons(sym("fn-eff"), cons(enorm, cons(tail(akr), rk)))
        elif (al_equal(s, "struct") and
            al_num_eq(n, 1) and
            symbolp(head(args)) and
            (not (smap is None)) and
            (head(args) in smap) and
            al_num_eq(xan_proper_list_len(al_at(smap.get(head(args)), 0)), 0)):
            return cons(sym("struct"), cons(head(args), None))
        elif ((not (smap is None)) and
            (hd in smap) and
            (n > 0) and
            al_num_eq(n, xan_proper_list_len(al_at(smap.get(hd), 0)))):
            kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, True, None)
            if (head(kr) is None):
                return None
            else:
                return cons(sym("struct"), cons(hd, tail(kr)))
        elif ((not (dmap is None)) and
            (hd in dmap) and
            (n > 0) and
            al_num_eq(n, xan_proper_list_len(al_at(dmap.get(hd), 0)))):
            kr = xan_type_kind_list_in(args, smap, dmap, tp_bind, True, None)
            if (head(kr) is None):
                return None
            else:
                return cons(sym("data"), cons(hd, tail(kr)))
        else:
            return None
    else:
        return None

# Canonicalize a validated top-level syntactic type expression into the verifier's internal kind representation.
def xan_type_kind(expr, smap, dmap, tp_bind):
    return xan_type_kind_in(expr, smap, dmap, tp_bind, None)

# Return true if a semantic kind represents any tagged vector type ('vec or (vec . elem)), excluding pvec.
def xan_vec_kind_p(k):
    return (al_eq(k, sym("vec")) or (pairp(k) and al_eq(head(k), sym("vec"))))

# Return true if a semantic kind represents any list type ('list, 'empty-list, or (list . elem)).
def xan_list_kind_p(k):
    return (
        al_eq(k, sym("list")) or
        (al_eq(k, sym("empty-list")) or (pairp(k) and al_eq(head(k), sym("list"))))
    )

# Return true if a semantic kind represents a nullable (? T) type.
def xan_opt_kind_p(k):
    return (pairp(k) and al_eq(head(k), sym("opt")))

# Return true if a semantic kind represents a fixed-arity (tuple T1 ... TN) type.
def xan_tuple_kind_p(k):
    return (pairp(k) and al_eq(head(k), sym("tuple")))

# Return true if a semantic kind represents a multi-value (values T1 ... TN) return type.
def xan_values_kind_p(k):
    return (pairp(k) and al_eq(head(k), sym("values")))

# Return true if any semantic kind in a list is 'any or nests 'any inside a compound type.
def xan_kind_has_any_list_p(ks):
    if (ks is None):
        return None
    elif al_truthy(xan_kind_has_any_p(head(ks))):
        return True
    else:
        return xan_kind_has_any_list_p(tail(ks))

# Return true if a semantic kind is 'any or nests 'any inside a container, pair, fn, opt, tuple, values, struct, or data kind.
def xan_kind_has_any_p(k):
    if al_eq(k, sym("any")):
        return True
    elif (not pairp(k)):
        return None
    else:
        tag = head(k)
        if (al_eq(tag, sym("list")) or
            al_eq(tag, sym("vec")) or
            al_eq(tag, sym("pvec")) or
            al_eq(tag, sym("opt"))):
            return xan_kind_has_any_p(tail(k))
        elif (al_eq(tag, sym("tuple")) or al_eq(tag, sym("values"))):
            return xan_kind_has_any_list_p(tail(k))
        elif (al_eq(tag, sym("map")) or al_eq(tag, sym("pair"))):
            return al_or(xan_kind_has_any_p(head(tail(k))), lambda: xan_kind_has_any_p(tail(tail(k))))
        elif al_eq(tag, sym("fn")):
            return al_or(xan_kind_has_any_list_p(head(tail(k))), lambda: xan_kind_has_any_p(tail(tail(k))))
        elif al_eq(tag, sym("fn-eff")):
            return al_or(
                xan_kind_has_any_list_p(head(tail(tail(k)))),
                lambda: xan_kind_has_any_p(tail(tail(tail(k))))
            )
        elif (al_eq(tag, sym("struct")) or al_eq(tag, sym("data"))):
            return xan_kind_has_any_list_p(tail(tail(k)))
        else:
            return None

# Pointwise strict semantic kind compatibility over two equal-length lists of kinds.
def xan_kind_list_compat_p(as_, es):
    if ((as_ is None) and (es is None)):
        return True
    elif ((as_ is None) or (es is None)):
        return None
    elif al_truthy(xan_kind_compat_p(head(as_), head(es))):
        return xan_kind_list_compat_p(tail(as_), tail(es))
    else:
        return None

# Check strict semantic kind compatibility (rejecting any/nested-any, supporting null, (? T), (tuple ...), (values ...), and pure->eff fn).
def xan_kind_compat_p(actual, expected):
    if (al_truthy(xan_kind_has_any_p(expected)) or al_truthy(xan_kind_has_any_p(actual))):
        return None
    elif al_equal(actual, expected):
        return True
    elif (al_eq(actual, sym("empty-list")) and al_truthy(xan_list_kind_p(expected))):
        return True
    elif (al_eq(actual, sym("null")) and
        (al_eq(expected, sym("bool")) or
            al_truthy(xan_list_kind_p(expected)) or
            al_truthy(xan_opt_kind_p(expected)))):
        return True
    elif (al_truthy(xan_opt_kind_p(expected)) and al_truthy(xan_opt_kind_p(actual))):
        return xan_kind_compat_p(tail(actual), tail(expected))
    elif (al_truthy(xan_opt_kind_p(expected)) and (not al_truthy(xan_opt_kind_p(actual)))):
        return xan_kind_compat_p(actual, tail(expected))
    elif (al_truthy(xan_tuple_kind_p(actual)) and al_truthy(xan_tuple_kind_p(expected))):
        return xan_kind_list_compat_p(tail(actual), tail(expected))
    elif (al_truthy(xan_values_kind_p(actual)) and al_truthy(xan_values_kind_p(expected))):
        return xan_kind_list_compat_p(tail(actual), tail(expected))
    elif (al_truthy(xan_values_kind_p(actual)) and al_num_eq(xan_proper_list_len(tail(actual)), 1)):
        return xan_kind_compat_p(head(tail(actual)), expected)
    elif (al_truthy(xan_values_kind_p(expected)) and al_num_eq(xan_proper_list_len(tail(expected)), 1)):
        return xan_kind_compat_p(actual, head(tail(expected)))
    elif (pairp(actual) and
        al_eq(head(actual), sym("fn")) and
        pairp(expected) and
        al_eq(head(expected), sym("fn-eff"))):
        return al_equal(tail(actual), tail(tail(expected)))
    else:
        return None

# True for an unvalidated (utd . K) kind.
def xan_utd_p(k):
    return (pairp(k) and al_eq(head(k), sym("utd")))

# Strip a top-level unvalidated wrapper, leaving validated kinds unchanged.
def xan_strip_utd(k):
    if al_truthy(xan_utd_p(k)):
        return tail(k)
    else:
        return k

# Kind of a value read from an unchecked position; opaque type parameters and 'any are left unchanged.
def xan_utd_kind(k):
    if ((k is None) or al_eq(k, sym("any")) or al_truthy(xan_utd_p(k))):
        return k
    elif (pairp(k) and al_eq(head(k), sym("tparam"))):
        return k
    else:
        return cons(sym("utd"), k)

# True for an unvalidated int, which may hold a BigInt, a float, nil or any other value at runtime.
def xan_utd_int_p(k):
    return (al_eq(tail(k), sym("int")) if al_truthy(xan_utd_p(k)) else None)

# True for a canonical bool, literal nil, or unvalidated bool, usable only in truthiness positions.
def xan_boolish_kind_p(k):
    return (
        True
        if al_eq(k, sym("bool"))
        else (
            True
            if al_eq(k, sym("null"))
            else (al_eq(tail(k), sym("bool")) if al_truthy(xan_utd_p(k)) else None)
        )
    )

# True for bool or nullable (? bool), neither of which is canonicalized at runtime entry/field boundaries (V-04).
def xan_bool_or_opt_bool_p(k):
    return (
        True
        if al_eq(k, sym("bool"))
        else (al_eq(tail(k), sym("bool")) if al_truthy(xan_opt_kind_p(k)) else None)
    )

# Unwrap a 1-arg (values T) kind to T while leaving multi-value (values T1 T2 ...) and non-values kinds intact.
def xan_unwrap_single_val(k):
    if (al_truthy(xan_values_kind_p(k)) and al_num_eq(xan_proper_list_len(tail(k)), 1)):
        return head(tail(k))
    else:
        return k

# True for a multi-value (values T1 T2 ...) kind with 2 or more slots.
def xan_multi_values_kind_p(k):
    return (al_bool((xan_proper_list_len(tail(k)) >= 2)) if al_truthy(xan_values_kind_p(k)) else None)

# Pointwise runtime-guarded kind compatibility across equal-length lists of slot kinds.
def xan_kind_guard_list_compat_p(as_, es, allow_bool):
    if ((as_ is None) and (es is None)):
        return True
    elif ((as_ is None) or (es is None)):
        return None
    elif al_truthy(xan_kind_guard_compat_p(head(as_), head(es), allow_bool)):
        return xan_kind_guard_list_compat_p(tail(as_), tail(es), allow_bool)
    else:
        return None

# Kind compatibility at a runtime-checked boundary (call arg, ctor/updater field, result): the guard re-validates
# the top-level shape, so (utd . K) passes where K is expected; unvalidated bool/(? bool) pass only with allow-bool,
# and unvalidated tuples or non-bool values into (? T) fail closed to prevent V-01/V-02/V-05 laundering.
def xan_kind_guard_compat_p(actual, expected, allow_bool):
    if al_truthy(xan_kind_compat_p(actual, expected)):
        return True
    elif (al_truthy(xan_values_kind_p(actual)) and al_truthy(xan_values_kind_p(expected))):
        return xan_kind_guard_list_compat_p(tail(actual), tail(expected), allow_bool)
    elif (al_truthy(xan_values_kind_p(actual)) and al_num_eq(xan_proper_list_len(tail(actual)), 1)):
        return xan_kind_guard_compat_p(head(tail(actual)), expected, allow_bool)
    elif (al_truthy(xan_values_kind_p(expected)) and al_num_eq(xan_proper_list_len(tail(expected)), 1)):
        return xan_kind_guard_compat_p(actual, head(tail(expected)), allow_bool)
    elif (al_truthy(xan_utd_p(actual)) and (not al_truthy(xan_utd_p(expected)))):
        inner = tail(actual)
        if al_truthy(xan_tuple_kind_p(inner)):
            return None
        elif al_truthy(xan_opt_kind_p(expected)):
            return (
                (
                    (
                        True
                        if al_eq(inner, sym("bool"))
                        else (al_eq(tail(inner), sym("bool")) if al_truthy(xan_opt_kind_p(inner)) else None)
                    )
                    if al_eq(tail(expected), sym("bool"))
                    else None
                )
                if al_truthy(allow_bool)
                else None
            )
        else:
            return (
                xan_kind_compat_p(inner, expected)
                if al_truthy((allow_bool if al_truthy(allow_bool) else al_bool((not al_eq(inner, sym("bool"))))))
                else None
            )
    else:
        return None

# First pass: collect type arities (tmap: sym -> arity) and raw type aliases (amap: sym -> (vec tparams target)),
# rejecting case-insensitive duplicate type names across struct, data, and type declarations.
def xan_collect_type_arities(forms, tmap, amap, anames, seen_low):
    if (forms is None):
        return cons(True, [tmap, amap, reverse(anames)])
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xan_proper_list_p(f)) and symbolp(head(f))):
            hd = head(f)
            if (al_eq(hd, sym("struct")) or al_eq(hd, sym("defstruct")) or al_eq(hd, sym("data"))):
                if (xan_proper_list_len(f) < 2):
                    return cons(None, ("Malformed " + str(hd) + " declaration"))
                else:
                    hdr = xan_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return xan_err_cat("Malformed header in ", str(hd))
                    else:
                        tn = head(hdr)
                        tps = tail(hdr)
                        tlow = string_downcase(str(tn))
                        ar = xan_proper_list_len(tps)
                        if (al_truthy(xan_sym_bang_p(tn)) or
                            al_truthy(xan_has_slash_p(str(tn))) or
                            al_truthy(xan_reserved_op_p(tn)) or
                            al_truthy(xan_builtin_type_name_p(tlow))):
                            return cons(None, ("Cannot redefine reserved type/op '" + str(tn) + "'"))
                        elif ((tn in tmap) or (tlow in seen_low)):
                            return cons(None, ("Duplicate type declaration '" + str(tn) + "'"))
                        else:
                            return xan_let_ok((_tc(xan_validate_tparams(tps, (str(hd) + " " + str(tn)))))(), xan_collect_type_arities(tail(forms), map_put(tmap, tn, ar), amap, anames, map_put(seen_low, tlow, True)))
            elif al_eq(hd, sym("type")):
                if (not al_num_eq(xan_proper_list_len(f), 3)):
                    return cons(None, "Malformed type alias declaration")
                else:
                    hdr = xan_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return cons(None, "Malformed header in type alias")
                    else:
                        tn = head(hdr)
                        tps = tail(hdr)
                        tlow = string_downcase(str(tn))
                        ar = xan_proper_list_len(tps)
                        if (al_truthy(xan_sym_bang_p(tn)) or
                            al_truthy(xan_has_slash_p(str(tn))) or
                            al_truthy(xan_reserved_op_p(tn)) or
                            al_truthy(xan_builtin_type_name_p(tlow))):
                            return cons(None, ("Cannot redefine reserved type/op '" + str(tn) + "'"))
                        elif ((tn in tmap) or (tlow in seen_low)):
                            return cons(None, ("Duplicate type declaration '" + str(tn) + "'"))
                        else:
                            return xan_let_ok((_tc(xan_validate_tparams(tps, ("type " + str(tn)))))(), xan_collect_type_arities(tail(forms), map_put(tmap, tn, ar), map_put(amap, tn, [tps, nth(2, f)]), cons(tn, anames), map_put(seen_low, tlow, True)))
            else:
                return xan_collect_type_arities(tail(forms), tmap, amap, anames, seen_low)
        else:
            return xan_collect_type_arities(tail(forms), tmap, amap, anames, seen_low)

# Tail-recursively count AST nodes in a type expression up to a cap to prevent exponential alias blowup.
def xan_type_node_count_loop(stk, cnt, cap):
    if (cnt > cap):
        return cnt
    elif (stk is None):
        return cnt
    else:
        e = head(stk)
        rem = tail(stk)
        if pairp(e):
            return xan_type_node_count_loop(cons(head(e), cons(tail(e), rem)), al_wrap((cnt + 1)), cap)
        else:
            return xan_type_node_count_loop(rem, al_wrap((cnt + 1)), cap)

# Return true if a type expression stays within the 2048-node expansion size bound.
def xan_type_size_ok_p(ty):
    return al_bool((xan_type_node_count_loop([ty], 0, 2048) <= 2048))

# Substitute formal type parameters across a list of type expressions.
def xan_subst_type_list(xs, subst, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xan_subst_type_list(tail(xs), subst, cons(xan_subst_type(head(xs), subst), acc))

# Capture-avoiding substitution of type parameter bindings into a normalized alias target expression.
def xan_subst_type(ty, subst):
    if symbolp(ty):
        return al_map_get_or(subst, ty, ty)
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        hs = string_downcase(str(hd))
        n = xan_proper_list_len(ty)
        if (al_eq(hd, sym("__xan_nom")) or al_equal(hs, "struct")):
            return ty
        elif (al_equal(hs, "?") and al_num_eq(n, 2)):
            return xan_collapse_opt_type(xan_subst_type(head(tail(ty)), subst))
        elif (al_equal(hs, "fn") and
            (al_num_eq(n, 3) or al_num_eq(n, 4)) and
            al_truthy(xan_proper_list_p(head(tail(ty))))):
            ps = xan_subst_type_list(head(tail(ty)), subst, None)
            rt = xan_subst_type(nth(2, ty), subst)
            if al_num_eq(n, 4):
                return [sym("fn"), ps, rt, nth(3, ty)]
            else:
                return [sym("fn"), ps, rt]
        else:
            return cons(hd, xan_subst_type_list(tail(ty), subst, None))
    else:
        return ty

# Normalize a list of type argument expressions against the alias DAG during cycle detection.
def xan_norm_type_expr_list(xs, tmap, amap, tp_set, visiting, norm_map, acc):
    if (xs is None):
        return cons(True, cons(reverse(acc), norm_map))
    else:
        return xan_let_ok((r(xan_norm_type_expr(head(xs), tmap, amap, tp_set, visiting, norm_map)))(), xan_norm_type_expr_list(tail(xs), tmap, amap, tp_set, visiting, tail(r), cons(head(r), acc)))

# Expand all type alias references within a type expression while detecting alias cycles via DFS,
# wrapping 0-arity nominal struct/data references in (__xan_nom S) so outer type parameters never capture them.
def xan_norm_type_expr(ty, tmap, amap, tp_set, visiting, norm_map):
    if symbolp(ty):
        if ((not (tp_set is None)) and (ty in tp_set)):
            return cons(True, cons(ty, norm_map))
        elif (ty in amap):
            return xan_let_ok((nm1(xan_norm_one_alias(ty, tmap, amap, visiting, norm_map)))(), (
                lambda narec:
                    (
                        lambda atps:
                            (
                                lambda anorm:
                                    (
                                        cons(
                                            None,
                                            ("Type alias '" + str(ty) + "' expects " + str(xan_proper_list_len(atps)) + " type argument(s)")
                                        )
                                        if (not (atps is None))
                                        else cons(True, cons(anorm, nm1))
                                    )
                            )(al_at(narec, 1))
                    )(al_at(narec, 0))
            )(nm1.get(ty)))
        elif ((not (tmap is None)) and (ty in tmap) and al_num_eq(tmap.get(ty), 0)):
            return cons(True, cons([sym("__xan_nom"), ty], norm_map))
        else:
            return cons(True, cons(ty, norm_map))
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        hs = string_downcase(str(hd))
        args = tail(ty)
        n = xan_proper_list_len(ty)
        if (al_equal(hs, "?") and al_num_eq(n, 2)):
            return xan_let_ok((ir(xan_norm_type_expr(head(args), tmap, amap, tp_set, visiting, norm_map)))(), cons(True, cons(xan_collapse_opt_type(head(ir)), tail(ir))))
        elif (al_equal(hs, "fn") and
            (al_num_eq(n, 3) or al_num_eq(n, 4)) and
            al_truthy(xan_proper_list_p(head(args)))):
            return xan_let_ok((pr(xan_norm_type_expr_list(head(args), tmap, amap, tp_set, visiting, norm_map, None)))(rr(xan_norm_type_expr(head(tail(args)), tmap, amap, tp_set, visiting, tail(pr)))), cons(
                True,
                cons(
                    (
                        [sym("fn"), head(pr), head(rr), nth(3, ty)]
                        if al_num_eq(n, 4)
                        else [sym("fn"), head(pr), head(rr)]
                    ),
                    tail(rr)
                )
            ))
        elif (al_equal(hs, "struct") and al_num_eq(n, 2) and symbolp(head(args))):
            return xan_let_ok((sr(xan_norm_type_expr(head(args), tmap, amap, None, visiting, norm_map)))(), (
                lambda sraw:
                    (
                        lambda sarg:
                            cons(True, cons([sym("struct"), sarg], tail(sr)))
                    )((
                            head(tail(sraw))
                            if (pairp(sraw) and
                                al_num_eq(xan_proper_list_len(sraw), 2) and
                                al_eq(head(sraw), sym("__xan_nom")))
                            else sraw
                        ))
            )(head(sr)))
        elif (hd in amap):
            return xan_let_ok((nm1(xan_norm_one_alias(hd, tmap, amap, visiting, norm_map)))(ar(xan_norm_type_expr_list(args, tmap, amap, tp_set, visiting, nm1, None))), (
                lambda exp_args:
                    (
                        lambda nm2:
                            (
                                lambda narec:
                                    (
                                        lambda atps:
                                            (
                                                lambda anorm:
                                                    (
                                                        cons(None, ("Type alias '" + str(hd) + "' arity mismatch"))
                                                        if (not al_num_eq(xan_proper_list_len(exp_args), xan_proper_list_len(atps)))
                                                        else (
                                                            lambda inst:
                                                                (
                                                                    cons(None, ("Type alias expansion size limit exceeded for '" + str(hd) + "'"))
                                                                    if (not al_truthy(xan_type_size_ok_p(inst)))
                                                                    else cons(True, cons(inst, nm2))
                                                                )
                                                        )(xan_subst_type(anorm, xan_bind_tparams(atps, exp_args, {})))
                                                    )
                                            )(al_at(narec, 1))
                                    )(al_at(narec, 0))
                            )(nm2.get(hd))
                    )(tail(ar))
            )(head(ar)))
        else:
            return xan_let_ok((ar(xan_norm_type_expr_list(args, tmap, amap, tp_set, visiting, norm_map, None)))(), cons(True, cons(cons(hd, head(ar)), tail(ar))))
    else:
        return cons(True, cons(ty, norm_map))

# Normalize one type alias via memoized DFS, rejecting direct, mutual, parameterized, and nested cycles.
def xan_norm_one_alias(an, tmap, amap, visiting, norm_map):
    if (an in visiting):
        return cons(None, ("Cyclic type alias involving '" + str(an) + "'"))
    elif (an in norm_map):
        return cons(True, norm_map)
    else:
        arec = amap.get(an)
        tps = al_at(arec, 0)
        target = al_at(arec, 1)
        tp_set = xan_mod_bind_syms(tps, {})
        return xan_let_ok((er(xan_norm_type_expr(target, tmap, amap, tp_set, map_put(visiting, an, True), norm_map)))(), (
            lambda ntgt, nm1:
                (cons(None, ("Type alias expansion size limit exceeded for '" + str(an) + "'")) if (not al_truthy(xan_type_size_ok_p(ntgt))) else (cons(None, ("Invalid expanded target type in type alias '" + str(an) + "': " + str(ntgt))) if (not al_truthy(xan_type_expr_expanded_p(ntgt, tmap, tp_set, None, True))) else cons(True, map_put(nm1, an, [tps, ntgt]))))
        )(head(er), tail(er)))

# Verify syntactic well-formedness and arity of every declared type alias target before DAG normalization.
def xan_check_alias_targets(anames, tmap, amap):
    if (anames is None):
        return cons(True, None)
    else:
        an = head(anames)
        arec = amap.get(an)
        tps = al_at(arec, 0)
        target = al_at(arec, 1)
        tp_set = xan_mod_bind_syms(tps, {})
        if (not al_truthy(xan_type_expr_p(target, tmap, tp_set, None, True))):
            return cons(None, ("Invalid target type in type alias '" + str(an) + "': " + str(target)))
        else:
            return xan_check_alias_targets(tail(anames), tmap, amap)

# Normalize all declared type aliases into an alias-free DAG map, rejecting any cycle.
def xan_norm_all_aliases(anames, tmap, amap, norm_map):
    if (anames is None):
        return cons(True, norm_map)
    else:
        return xan_let_ok((nm1(xan_norm_one_alias(head(anames), tmap, amap, {}, norm_map)))(), xan_norm_all_aliases(tail(anames), tmap, amap, nm1))

# Validate all type alias targets, reject all cycles, and return the normalized alias-expansion map.
def xan_validate_and_norm_aliases(anames, tmap, amap):
    if (anames is None):
        return cons(True, {})
    else:
        return xan_let_ok((_chk(xan_check_alias_targets(anames, tmap, amap)))(), xan_norm_all_aliases(anames, tmap, amap, {}))

# Expand normalized type aliases across a list of type expressions.
def xan_expand_type_list(xs, norm_amap, tp_set, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((r(xan_expand_type(head(xs), norm_amap, tp_set)))(), xan_expand_type_list(tail(xs), norm_amap, tp_set, cons(r, acc)))

# Expand all normalized type aliases in a type expression with capture-avoiding substitution and size cap.
def xan_expand_type(ty, norm_amap, tp_set):
    if symbolp(ty):
        if ((not (tp_set is None)) and (ty in tp_set)):
            return cons(True, ty)
        elif (ty in norm_amap):
            narec = norm_amap.get(ty)
            atps = al_at(narec, 0)
            anorm = al_at(narec, 1)
            if (not (atps is None)):
                return cons(
                    None,
                    ("Type alias '" + str(ty) + "' expects " + str(xan_proper_list_len(atps)) + " type argument(s)")
                )
            else:
                return cons(True, anorm)
        else:
            return cons(True, ty)
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        hs = string_downcase(str(hd))
        args = tail(ty)
        n = xan_proper_list_len(ty)
        if al_eq(hd, sym("__xan_nom")):
            return cons(True, ty)
        elif (al_equal(hs, "?") and al_num_eq(n, 2)):
            return xan_let_ok((ir(xan_expand_type(head(args), norm_amap, tp_set)))(), cons(True, xan_collapse_opt_type(ir)))
        elif (al_equal(hs, "fn") and
            (al_num_eq(n, 3) or al_num_eq(n, 4)) and
            al_truthy(xan_proper_list_p(head(args)))):
            return xan_let_ok((pr(xan_expand_type_list(head(args), norm_amap, tp_set, None)))(rr(xan_expand_type(head(tail(args)), norm_amap, tp_set))), cons(True, ([sym("fn"), pr, rr, nth(3, ty)] if al_num_eq(n, 4) else [sym("fn"), pr, rr])))
        elif (al_equal(hs, "struct") and al_num_eq(n, 2) and symbolp(head(args))):
            return xan_let_ok((sr(xan_expand_type(head(args), norm_amap, None)))(), (
                lambda sarg:
                    cons(True, [sym("struct"), sarg])
            )((
                    head(tail(sr))
                    if (pairp(sr) and al_num_eq(xan_proper_list_len(sr), 2) and al_eq(head(sr), sym("__xan_nom")))
                    else sr
                )))
        elif (hd in norm_amap):
            return xan_let_ok((exp_args(xan_expand_type_list(args, norm_amap, tp_set, None)))(), (
                lambda narec:
                    (
                        lambda atps:
                            (
                                lambda anorm:
                                    (
                                        cons(None, ("Type alias '" + str(hd) + "' arity mismatch"))
                                        if (not al_num_eq(xan_proper_list_len(exp_args), xan_proper_list_len(atps)))
                                        else (
                                            lambda inst:
                                                (
                                                    cons(None, ("Type alias expansion size limit exceeded for '" + str(hd) + "'"))
                                                    if (not al_truthy(xan_type_size_ok_p(inst)))
                                                    else cons(True, inst)
                                                )
                                        )(xan_subst_type(anorm, xan_bind_tparams(atps, exp_args, {})))
                                    )
                            )(al_at(narec, 1))
                    )(al_at(narec, 0))
            )(norm_amap.get(hd)))
        else:
            return xan_let_ok((exp_args(xan_expand_type_list(args, norm_amap, tp_set, None)))(), cons(True, cons(hd, exp_args)))
    else:
        return cons(True, ty)

# Validate a raw value-position type expression (forbidding top-level (values ...)), expand aliases, and re-validate.
def xan_resolve_type_expr(ty, tmap, norm_amap, tp_set, ep_set, ctx):
    if (not al_truthy(xan_type_expr_p(ty, tmap, tp_set, ep_set, None))):
        return cons(None, ("Invalid type in " + ctx + ": " + str(ty)))
    else:
        return xan_let_ok((exp(xan_expand_type(ty, norm_amap, tp_set)))(), (
            cons(None, ("Invalid expanded type in " + ctx + ": " + str(exp)))
            if (not al_truthy(xan_type_expr_expanded_p(exp, tmap, tp_set, ep_set, None)))
            else cons(True, exp)
        ))

# Validate a raw return-position type expression (permitting top-level (values ...)), expand aliases, and re-validate.
def xan_resolve_ret_type_expr(ty, tmap, norm_amap, tp_set, ep_set, ctx):
    if (not al_truthy(xan_type_expr_p(ty, tmap, tp_set, ep_set, True))):
        return cons(None, ("Invalid return type in " + ctx + ": " + str(ty)))
    else:
        return xan_let_ok((exp(xan_expand_type(ty, norm_amap, tp_set)))(), (
            cons(None, ("Invalid expanded return type in " + ctx + ": " + str(exp)))
            if (not al_truthy(xan_type_expr_expanded_p(exp, tmap, tp_set, ep_set, True)))
            else cons(True, exp)
        ))

# Verify that a list of binder/parameter/type-param symbols contains only valid, non-duplicate identifiers.
def xan_check_unique_syms(syms, seen, ctx):
    if (syms is None):
        return cons(True, None)
    else:
        s = head(syms)
        if ((not symbolp(s)) or (s is None) or al_eq(s, True)):
            return cons(None, ("Invalid binder in " + ctx + ": " + str(s)))
        elif (s in seen):
            return cons(None, ("Duplicate binder '" + str(s) + "' in " + ctx))
        else:
            return xan_check_unique_syms(tail(syms), map_put(seen, s, True), ctx)

# Parse and validate (name type) field specifications for a struct or ADT variant, expanding type aliases.
def xan_parse_field_specs(fs, tmap, norm_amap, tp_set, ctx, seen, acc):
    if (fs is None):
        return cons(True, reverse(acc))
    else:
        f = head(fs)
        if (not (pairp(f) and
            al_num_eq(xan_proper_list_len(f), 2) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            (not al_eq(head(f), True)))):
            return xan_err_cat("Malformed field spec in ", ctx)
        else:
            fnm = head(f)
            fty = head(tail(f))
            if (fnm in seen):
                return cons(None, ("Duplicate field '" + str(fnm) + "' in " + ctx))
            else:
                return xan_let_ok((ef(xan_resolve_type_expr(fty, tmap, norm_amap, tp_set, None, ctx)))(), xan_parse_field_specs(tail(fs), tmap, norm_amap, tp_set, ctx, map_put(seen, fnm, True), cons(cons(fnm, ef), acc)))

# Parse ADT variant declarations, checking uniqueness, builtin shadowing, and alias-expanded field types.
def xan_parse_data_variants(dname, vs, tmap, norm_amap, tp_set, vmap, acc):
    if (vs is None):
        return cons(True, cons(reverse(acc), vmap))
    else:
        v = head(vs)
        if (symbolp(v) and (not (v is None)) and (not al_eq(v, True))):
            if al_truthy(xan_reserved_op_p(v)):
                return cons(None, ("Data variant cannot shadow builtin '" + str(v) + "'"))
            elif (v in vmap):
                return cons(None, ("Duplicate data variant '" + str(v) + "'"))
            else:
                vrec = [dname, v, None]
                return xan_parse_data_variants(dname, tail(vs), tmap, norm_amap, tp_set, map_put(vmap, v, vrec), cons(cons(v, None), acc))
        elif (pairp(v) and
            al_truthy(xan_proper_list_p(v)) and
            symbolp(head(v)) and
            (not (head(v) is None)) and
            (not al_eq(head(v), True))):
            vn = head(v)
            if al_truthy(xan_reserved_op_p(vn)):
                return cons(None, ("Data variant cannot shadow builtin '" + str(vn) + "'"))
            elif (vn in vmap):
                return cons(None, ("Duplicate data variant '" + str(vn) + "'"))
            else:
                return xan_let_ok((fr(xan_parse_field_specs(tail(v), tmap, norm_amap, tp_set, ("variant " + str(vn)), {}, None)))(), (
                    lambda vrec:
                        xan_parse_data_variants(dname, tail(vs), tmap, norm_amap, tp_set, map_put(vmap, vn, vrec), cons(cons(vn, fr), acc))
                )([dname, vn, fr]))
        else:
            return xan_err_cat("Malformed variant in data ", str(dname))

# Detect cyclic struct definitions (struct A -> struct B -> struct A), respecting bound type parameters and __xan_nom refs.
def xan_type_struct_refs(ty, smap, tp_set, acc):
    if symbolp(ty):
        if (((tp_set is None) or (not (ty in tp_set))) and (ty in smap)):
            return cons(ty, acc)
        else:
            return acc
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty))):
        hd = head(ty)
        if (symbolp(hd) and (al_eq(hd, sym("__xan_nom")) or al_equal(string_downcase(str(hd)), "struct"))):
            return xan_type_struct_refs_list(tail(ty), smap, None, acc)
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "fn") and
            (al_num_eq(xan_proper_list_len(ty), 3) or al_num_eq(xan_proper_list_len(ty), 4)) and
            al_truthy(xan_proper_list_p(head(tail(ty))))):
            return xan_type_struct_refs(nth(2, ty), smap, tp_set, xan_type_struct_refs_list(head(tail(ty)), smap, tp_set, acc))
        else:
            acc1 = (cons(hd, acc) if (symbolp(hd) and (hd in smap)) else acc)
            return xan_type_struct_refs_list(tail(ty), smap, tp_set, acc1)
    else:
        return acc

# Collect struct names referenced across a list of type expressions for cycle detection.
def xan_type_struct_refs_list(xs, smap, tp_set, acc):
    if (xs is None):
        return acc
    else:
        return xan_type_struct_refs_list(tail(xs), smap, tp_set, xan_type_struct_refs(head(xs), smap, tp_set, acc))

# Collect all struct names referenced in a struct's field types.
def xan_struct_fields_refs(fields, smap, tp_set, acc):
    if (fields is None):
        return acc
    else:
        return xan_struct_fields_refs(tail(fields), smap, tp_set, xan_type_struct_refs(tail(head(fields)), smap, tp_set, acc))

# DFS cycle detector rejecting mutually recursive or self-referential struct definitions.
def xan_check_struct_cycle_dfs(sn, smap, visiting, visited):
    if (sn in visiting):
        return cons(None, ("Cyclic struct definition involving '" + str(sn) + "'"))
    elif (sn in visited):
        return cons(True, visited)
    else:
        srec = smap.get(sn)
        tp_set = xan_mod_bind_syms(al_at(srec, 0), {})
        refs = xan_struct_fields_refs(al_at(srec, 1), smap, tp_set, None)
        return xan_check_struct_cycle_refs(refs, smap, map_put(visiting, sn, True), visited, sn)

# Traverse outgoing struct-type reference edges during struct cycle DFS.
def xan_check_struct_cycle_refs(refs, smap, visiting, visited, cur):
    if (refs is None):
        return cons(True, map_put(visited, cur, True))
    else:
        return xan_let_ok((r(xan_check_struct_cycle_dfs(head(refs), smap, visiting, visited)))(), xan_check_struct_cycle_refs(tail(refs), smap, visiting, r, cur))

# Verify that no struct definition in the program participates in a value-type cycle.
def xan_check_all_struct_cycles(snames, smap, visited):
    if (snames is None):
        return cons(True, None)
    else:
        return xan_let_ok((r(xan_check_struct_cycle_dfs(head(snames), smap, {}, visited)))(), xan_check_all_struct_cycles(tail(snames), smap, r))

# Parse parameters (with optional inline type and inline refinement predicate), expanding type aliases.
# Returns (cons t (vec pnames ptypes has-typed inline-reqs))
def xan_parse_params(ps, tmap, norm_amap, tp_set, ep_set, ctx, seen, names, types, has_t, reqs):
    if (ps is None):
        return cons(True, [reverse(names), reverse(types), has_t, reverse(reqs)])
    elif (not pairp(ps)):
        return xan_err_cat("Malformed parameter list in ", ctx)
    else:
        p = head(ps)
        if symbolp(p):
            if ((p is None) or al_eq(p, True)):
                return xan_err_cat("Invalid parameter name in ", ctx)
            elif (p in seen):
                return cons(None, ("Duplicate parameter '" + str(p) + "' in " + ctx))
            else:
                return xan_parse_params(tail(ps), tmap, norm_amap, tp_set, ep_set, ctx, map_put(seen, p, True), cons(p, names), cons(None, types), has_t, reqs)
        elif (pairp(p) and
            (al_num_eq(xan_proper_list_len(p), 2) or al_num_eq(xan_proper_list_len(p), 3)) and
            symbolp(head(p)) and
            (not (head(p) is None)) and
            (not al_eq(head(p), True))):
            pn = head(p)
            pt = head(tail(p))
            if (pn in seen):
                return cons(None, ("Duplicate parameter '" + str(pn) + "' in " + ctx))
            else:
                return xan_let_ok((ept(xan_resolve_type_expr(pt, tmap, norm_amap, tp_set, ep_set, ctx)))(), (
                    lambda nreqs:
                        xan_parse_params(tail(ps), tmap, norm_amap, tp_set, ep_set, ctx, map_put(seen, pn, True), cons(pn, names), cons(ept, types), True, nreqs)
                )((cons(nth(2, p), reqs) if al_num_eq(xan_proper_list_len(p), 3) else reqs)))
        else:
            return xan_err_cat("Malformed parameter spec in ", ctx)

# Resolve annotations now, retaining them on binders for the symbolic RHS check.
def xan_norm_let_binds(binds, tmap, norm_amap, tp_set, ep_set, ctx, acc):
    if (binds is None):
        return cons(True, reverse(acc))
    elif (not pairp(binds)):
        return xan_err_cat("Malformed let bindings in ", ctx)
    else:
        b = head(binds)
        lp = (xan_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xan_proper_list_len(b), 2)) else None)
        if (lp is None):
            return xan_err_cat("Malformed let binding in ", ctx)
        else:
            return xan_let_ok((nlhs(
                (
                    cons(True, head(lp))
                    if symbolp(head(b))
                    else xan_let_ok((ty(xan_resolve_type_expr(tail(lp), tmap, norm_amap, tp_set, ep_set, ctx)))(), cons(True, [head(lp), ty]))
                )
            ))(nrhs(xan_norm_let_expr(head(tail(b)), tmap, norm_amap, tp_set, ep_set, ctx))), xan_norm_let_binds(tail(binds), tmap, norm_amap, tp_set, ep_set, ctx, cons([nlhs, nrhs], acc)))

# Resolve annotations on typed let/let*/par-let bindings across a list of expressions.
def xan_norm_let_list(xs, tmap, norm_amap, tp_set, ep_set, ctx, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((r(xan_norm_let_expr(head(xs), tmap, norm_amap, tp_set, ep_set, ctx)))(), xan_norm_let_list(tail(xs), tmap, norm_amap, tp_set, ep_set, ctx, cons(r, acc)))

# Resolve annotations on typed let bindings inside cond clauses.
def xan_norm_let_cond(cls, tmap, norm_amap, tp_set, ep_set, ctx, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl))):
            return xan_let_ok((r(xan_norm_let_list(cl, tmap, norm_amap, tp_set, ep_set, ctx, None)))(), xan_norm_let_cond(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(r, acc)))
        else:
            return xan_norm_let_cond(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cl, acc))

# Resolve annotations on typed let bindings inside case clause bodies while preserving literal keys.
def xan_norm_let_case(cls, tmap, norm_amap, tp_set, ep_set, ctx, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and pairp(tail(cl))):
            return xan_let_ok((r(xan_norm_let_list(tail(cl), tmap, norm_amap, tp_set, ep_set, ctx, None)))(), xan_norm_let_case(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cons(head(cl), r), acc)))
        else:
            return xan_norm_let_case(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cl, acc))

# Resolve annotations on typed let bindings inside match :when guards and clause bodies while preserving patterns.
def xan_norm_let_match(cls, tmap, norm_amap, tp_set, ep_set, ctx, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        sr = xan_split_match_clause(cl)
        if (al_at(sr, 0) is None):
            return xan_norm_let_match(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(cl, acc))
        else:
            return xan_let_ok((ng(
                (
                    xan_norm_let_expr(al_at(sr, 3), tmap, norm_amap, tp_set, ep_set, ctx)
                    if al_truthy(al_at(sr, 2))
                    else cons(True, None)
                )
            ))(nb(xan_norm_let_list(al_at(sr, 4), tmap, norm_amap, tp_set, ep_set, ctx, None))), (
                lambda ncl:
                    xan_norm_let_match(tail(cls), tmap, norm_amap, tp_set, ep_set, ctx, cons(ncl, acc))
            )((
                    cons(al_at(sr, 1), cons(sym(":when"), cons(ng, nb)))
                    if al_truthy(al_at(sr, 2))
                    else cons(al_at(sr, 1), nb)
                )))

# Recursively resolve typed let/let*/par-let binding annotations in an expression, skipping quotes/patterns.
def xan_norm_let_expr(expr, tmap, norm_amap, tp_set, ep_set, ctx):
    if (not (pairp(expr) and al_truthy(xan_proper_list_p(expr)))):
        return cons(True, expr)
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xan_norm_let_list(expr, tmap, norm_amap, tp_set, ep_set, ctx, None)
        elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return cons(True, expr)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and pairp(args)):
            return xan_let_ok((nb(xan_norm_let_binds(head(args), tmap, norm_amap, tp_set, ep_set, ctx, None)))(nbody(xan_norm_let_list(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(True, cons(hd, cons(nb, nbody))))
        elif ((al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))) and pairp(args) and pairp(tail(args))):
            return xan_let_ok((np(xan_norm_let_expr(head(tail(args)), tmap, norm_amap, tp_set, ep_set, ctx)))(nbody(xan_norm_let_list(tail(tail(args)), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(True, cons(hd, cons(head(args), cons(np, nbody)))))
        elif (al_eq(hd, sym("cond")) and pairp(args)):
            return xan_let_ok((nc(xan_norm_let_cond(args, tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(True, cons(hd, nc)))
        elif (al_eq(hd, sym("case")) and pairp(args)):
            return xan_let_ok((ns(xan_norm_let_expr(head(args), tmap, norm_amap, tp_set, ep_set, ctx)))(nc(xan_norm_let_case(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(True, cons(hd, cons(ns, nc))))
        elif (al_eq(hd, sym("match")) and pairp(args)):
            return xan_let_ok((ns(xan_norm_let_expr(head(args), tmap, norm_amap, tp_set, ep_set, ctx)))(nc(xan_norm_let_match(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None))), cons(True, cons(hd, cons(ns, nc))))
        elif (al_eq(hd, sym("lambda")) and pairp(args)):
            if (pairp(tail(args)) and al_truthy(xan_arrow_sym_p(head(tail(args)))) and pairp(tail(tail(args)))):
                return xan_let_ok((nbody(xan_norm_let_list(tail(tail(tail(args))), tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(True, cons(hd, cons(head(args), cons(head(tail(args)), cons(nth(2, args), nbody))))))
            else:
                return xan_let_ok((nbody(xan_norm_let_list(tail(args), tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(True, cons(hd, cons(head(args), nbody))))
        else:
            return xan_let_ok((na(xan_norm_let_list(args, tmap, norm_amap, tp_set, ep_set, ctx, None)))(), cons(True, cons(hd, na)))

# Parse contract clauses (requires / ensures / decreases) before function body
def xan_parse_clauses(rest, reqs, ens, decs):
    if (rest is None):
        return [reverse(reqs), reverse(ens), reverse(decs), None]
    else:
        f = head(rest)
        if (pairp(f) and al_truthy(xan_proper_list_p(f)) and symbolp(head(f))):
            if al_eq(head(f), sym("requires")):
                return xan_parse_clauses(tail(rest), xan_rev_append(tail(f), reqs), ens, decs)
            elif al_eq(head(f), sym("ensures")):
                return xan_parse_clauses(tail(rest), reqs, xan_rev_append(tail(f), ens), decs)
            elif al_eq(head(f), sym("decreases")):
                return xan_parse_clauses(tail(rest), reqs, ens, xan_rev_append(tail(f), decs))
            else:
                return [reverse(reqs), reverse(ens), reverse(decs), rest]
        else:
            return [reverse(reqs), reverse(ens), reverse(decs), rest]

# Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` symbol occur
# anywhere in a form, call heads included (quote and __xa_vec_lit subforms skipped)?
def xan_cc_ret_mentions_result_loop(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_equal(string_downcase(str(e)), "result"):
                return True
            else:
                return xan_cc_ret_mentions_result_loop(rem)
        elif pairp(e):
            hd = head(e)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xan_cc_ret_mentions_result_loop(rem)
            else:
                return xan_cc_ret_mentions_result_loop(cons(head(e), cons(tail(e), rem)))
        else:
            return xan_cc_ret_mentions_result_loop(rem)

# Mirror of the compiler's xa-ret-pred-head-p (second return-spec item starts with a refinement predicate).
def xan_cc_ret_pred_head_p(p0):
    return (
        (
            (
                lambda s:
                    (
                        al_equal(s, "=") or
                        (
                            al_equal(s, "<") or
                            (
                                al_equal(s, ">") or
                                (
                                    al_equal(s, "<=") or
                                    (
                                        al_equal(s, ">=") or
                                        (
                                            al_equal(s, "fx=") or
                                            (
                                                al_equal(s, "fx<") or
                                                (
                                                    al_equal(s, "fx>") or
                                                    (
                                                        al_equal(s, "fx<=") or
                                                        (
                                                            al_equal(s, "fx>=") or
                                                            (
                                                                al_equal(s, "f64=") or
                                                                (
                                                                    al_equal(s, "f64<") or
                                                                    (
                                                                        al_equal(s, "f64>") or
                                                                        (
                                                                            al_equal(s, "and") or
                                                                            (
                                                                                al_equal(s, "or") or
                                                                                (
                                                                                    al_equal(s, "not") or
                                                                                    (
                                                                                        al_equal(s, "eq") or
                                                                                        (
                                                                                            al_equal(s, "equal") or
                                                                                            (
                                                                                                al_equal(s, "null") or
                                                                                                (
                                                                                                    al_equal(s, "pairp") or
                                                                                                    (
                                                                                                        al_equal(s, "vecp") or
                                                                                                        (
                                                                                                            al_equal(s, "pvecp") or
                                                                                                            (
                                                                                                                al_equal(s, "mapp") or
                                                                                                                (al_equal(s, "numberp") or (al_equal(s, "stringp") or al_equal(s, "symbolp")))
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
            )(string_downcase(str(head(p0))))
            if symbolp(head(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Decide exactly like the compiler's return splitter whether `(T0 P0)` is a refinement (type T0 plus runtime
# ensures P0), so no contract the compiler emits is dropped (e.g. `(list (fail result))`, V-03).
def xan_cc_ret_split_p(rawret, tmap, tp_set):
    if (not (pairp(rawret) and al_num_eq(xan_proper_list_len(rawret), 2) and pairp(head(tail(rawret))))):
        return None
    else:
        t0 = head(rawret)
        p0 = head(tail(rawret))
        ment = (xan_cc_ret_mentions_result_loop([p0]) if (not (sym("result") in tp_set)) else None)
        if (not symbolp(t0)):
            return True
        else:
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "struct") or
                al_equal(ts, "?") or
                al_equal(ts, "tuple")):
                return None
            elif ((not (tmap is None)) and (t0 in tmap)):
                if (tmap.get(t0) > 0):
                    return ment
                else:
                    return True
            elif (al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "future")):
                return (ment if al_truthy(ment) else xan_cc_ret_pred_head_p(p0))
            else:
                return True

# Parse a plain or polymorphic def/defun/def-/defun-local form ->
# (cons t (vec nm pnames ptypes ret-ty cap-mode cap-spec reqs ens decs body fn-tparams fn-eparams))
def xan_parse_defun(f, tmap, norm_amap):
    if (xan_proper_list_len(f) < 4):
        return cons(None, "Malformed def/defun form")
    else:
        hdr = xan_parse_def_header(head(tail(f)))
        ps = nth(2, f)
        if (hdr is None):
            return cons(None, "Invalid function header")
        elif al_truthy(xan_reserved_op_p(head(hdr))):
            return cons(None, ("Cannot redefine builtin/special op '" + str(head(hdr)) + "'"))
        elif (not al_truthy(xan_proper_list_p(ps))):
            return xan_err_cat("Malformed parameter list in ", str(head(hdr)))
        else:
            nm = head(hdr)
            raw_ps = tail(hdr)
            return xan_let_ok((sp(xan_split_def_params(raw_ps, ("function " + str(nm)))))(), (
                lambda tps:
                    (
                        lambda eps:
                            (
                                lambda tp_set:
                                    (
                                        lambda ep_set:
                                            xan_let_ok((pv(xan_parse_params(ps, tmap, norm_amap, tp_set, ep_set, str(nm), {}, None, None, None, None)))(), (
                                                lambda pnames:
                                                    (
                                                        lambda ptypes:
                                                            (
                                                                lambda ireqs:
                                                                    (
                                                                        lambda rest0:
                                                                            (
                                                                                lambda has_ret:
                                                                                    (
                                                                                        lambda ret_spec:
                                                                                            (
                                                                                                lambda ret_is_ref:
                                                                                                    (
                                                                                                        lambda raw_ret_ty:
                                                                                                            (
                                                                                                                lambda iens:
                                                                                                                    xan_let_ok((_amb(
                                                                                                                        (
                                                                                                                            cons(
                                                                                                                                None,
                                                                                                                                ("Ambiguous return spec in " + str(nm) + ": the compiler treats it as a refinement because it mentions `result`" + " (rename the `result`/`Result` type or alias)")
                                                                                                                            )
                                                                                                                            if (al_truthy(ret_is_ref) and al_truthy(xan_type_expr_p(ret_spec, tmap, tp_set, ep_set, True)))
                                                                                                                            else cons(True, None)
                                                                                                                        )
                                                                                                                    ))(
                                                                                                                        ret_ty(
                                                                                                                            (
                                                                                                                                xan_resolve_ret_type_expr(raw_ret_ty, tmap, norm_amap, tp_set, ep_set, ("return type of " + str(nm)))
                                                                                                                                if al_truthy(has_ret)
                                                                                                                                else cons(True, None)
                                                                                                                            )
                                                                                                                        )
                                                                                                                    ), (
                                                                                                                        lambda rest1:
                                                                                                                            (
                                                                                                                                lambda has_cap:
                                                                                                                                    (
                                                                                                                                        lambda cinfo:
                                                                                                                                            (
                                                                                                                                                cons(None, al_at(cinfo, 1))
                                                                                                                                                if (not (al_at(cinfo, 1) is None))
                                                                                                                                                else (
                                                                                                                                                    lambda rest2:
                                                                                                                                                        (
                                                                                                                                                            lambda clv:
                                                                                                                                                                (
                                                                                                                                                                    lambda reqs:
                                                                                                                                                                        (
                                                                                                                                                                            lambda ens:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda decs:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda body:
                                                                                                                                                                                                (
                                                                                                                                                                                                    cons(None, ("Empty function body in " + str(nm)))
                                                                                                                                                                                                    if (body is None)
                                                                                                                                                                                                    else xan_let_ok((reqs1(xan_norm_let_list(reqs, tmap, norm_amap, tp_set, ep_set, str(nm), None)))(
                                                                                                                                                                                                        ens1(xan_norm_let_list(ens, tmap, norm_amap, tp_set, ep_set, str(nm), None)),
                                                                                                                                                                                                        decs1(xan_norm_let_list(decs, tmap, norm_amap, tp_set, ep_set, str(nm), None)),
                                                                                                                                                                                                        body1(xan_norm_let_list(body, tmap, norm_amap, tp_set, ep_set, str(nm), None))
                                                                                                                                                                                                    ), cons(
                                                                                                                                                                                                        True,
                                                                                                                                                                                                        [nm, pnames, ptypes, ret_ty, al_at(cinfo, 0), al_at(cinfo, 2), reqs1, ens1, decs1, body1, tps, eps]
                                                                                                                                                                                                    ))
                                                                                                                                                                                                )
                                                                                                                                                                                        )(al_at(clv, 3))
                                                                                                                                                                                )(al_at(clv, 2))
                                                                                                                                                                        )(al_at(clv, 1))
                                                                                                                                                                )(al_at(clv, 0))
                                                                                                                                                        )(xan_parse_clauses(rest2, reverse(ireqs), reverse(iens), None))
                                                                                                                                                )((tail(rest1) if al_truthy(has_cap) else rest1))
                                                                                                                                            )
                                                                                                                                    )((xan_parse_fn_cap_spec(head(rest1), ep_set) if al_truthy(has_cap) else [sym("pure"), None, ""]))
                                                                                                                            )((
                                                                                                                                    (pairp(tail(rest1)) if al_truthy(xan_cap_form_p(head(rest1))) else None)
                                                                                                                                    if pairp(rest1)
                                                                                                                                    else None
                                                                                                                                ))
                                                                                                                    )((tail(tail(rest0)) if al_truthy(has_ret) else rest0)))
                                                                                                            )(([head(tail(ret_spec))] if al_truthy(ret_is_ref) else None))
                                                                                                    )(((head(ret_spec) if al_truthy(ret_is_ref) else ret_spec) if al_truthy(has_ret) else None))
                                                                                            )((xan_cc_ret_split_p(ret_spec, tmap, tp_set) if al_truthy(has_ret) else None))
                                                                                    )((head(tail(rest0)) if al_truthy(has_ret) else None))
                                                                            )((
                                                                                    (pairp(tail(rest0)) if al_truthy(xan_arrow_sym_p(head(rest0))) else None)
                                                                                    if pairp(rest0)
                                                                                    else None
                                                                                ))
                                                                    )(tail(tail(tail(f))))
                                                            )(al_at(pv, 3))
                                                    )(al_at(pv, 1))
                                            )(al_at(pv, 0)))
                                    )(xan_mod_bind_syms(eps, {}))
                            )(xan_mod_bind_syms(tps, {}))
                    )(tail(sp))
            )(head(sp)))

# Collect all declarations: structs, datas, defuns, laws
# Returns (cons t (vec smap snames dmap vmap defuns dmap-fns laws effects allowed))
# Generate module-flattened constructor aliases (mod__make-S) when a struct name contains '__'.
def xan_struct_make_syms_loop(nstr, i, n, acc):
    if (al_wrap((i + 1)) >= n):
        return acc
    elif (al_num_eq(al_at(nstr, i), 95) and al_num_eq(al_at(nstr, al_wrap((i + 1))), 95)):
        cand = string_to_symbol((al_sub(nstr, 0, i) + "__make-" + al_sub(nstr, al_wrap((i + 2)), n)))
        return xan_struct_make_syms_loop(nstr, al_wrap((i + 1)), n, cons(cand, acc))
    else:
        return xan_struct_make_syms_loop(nstr, al_wrap((i + 1)), n, acc)

# Return all valid make-S constructor symbol spellings for a struct (plain and module-flattened).
def xan_struct_make_syms(sn):
    nstr = string_downcase(str(sn))
    mk1 = string_to_symbol(("make-" + nstr))
    return cons(mk1, xan_struct_make_syms_loop(nstr, 0, al_len(nstr), None))

# Collect generated accessor (S-f) and functional updater (S-with-f) symbols for a struct's fields.
def xan_struct_field_op_syms(nstr, fields, acc):
    if (fields is None):
        return reverse(acc)
    else:
        fn = string_downcase(str(head(head(fields))))
        return xan_struct_field_op_syms(nstr, tail(fields), cons(string_to_symbol((nstr + "-with-" + fn)), cons(string_to_symbol((nstr + "-" + fn)), acc)))

# Collect all auto-generated predicate, constructor, accessor, and updater symbols for a struct.
def xan_struct_op_syms(sn, fields):
    nstr = string_downcase(str(sn))
    mks = xan_struct_make_syms(sn)
    pr = string_to_symbol((nstr + "-p"))
    return xan_append_fast(cons(pr, mks), xan_struct_field_op_syms(nstr, fields, None))

# Collect generated field accessor (V-f) symbols for one ADT variant.
def xan_data_var_field_op_syms(vstr, fspecs, acc):
    if (fspecs is None):
        return reverse(acc)
    else:
        fn = string_downcase(str(head(head(fspecs))))
        return xan_data_var_field_op_syms(vstr, tail(fspecs), cons(string_to_symbol((vstr + "-" + fn)), acc))

# Collect constructor, predicate, and field-accessor symbols for all variants of an ADT.
def xan_data_var_op_syms(vars, acc):
    if (vars is None):
        return acc
    else:
        v = head(vars)
        vn = head(v)
        vstr = string_downcase(str(vn))
        fops = xan_data_var_field_op_syms(vstr, tail(v), None)
        return xan_data_var_op_syms(tail(vars), xan_append_fast(acc, cons(vn, cons(string_to_symbol((vstr + "-p")), fops))))

# Collect all auto-generated predicate, constructor, and accessor symbols for a data declaration.
def xan_data_op_syms(dname, vars):
    return cons(string_to_symbol((string_downcase(str(dname)) + "-p")), xan_data_var_op_syms(vars, None))

# Reserve generated struct/ADT operator symbols, failing closed on builtin or user-definition collisions.
def xan_claim_op_syms(ops, used, allowed, ctx):
    if (ops is None):
        return cons(True, cons(used, allowed))
    else:
        op = head(ops)
        if al_truthy(xan_reserved_op_p(op)):
            return cons(
                None,
                ("Name collision in " + ctx + ": generated op '" + str(op) + "' collides with reserved/builtin op")
            )
        elif (op in used):
            return cons(
                None,
                ("Name collision in " + ctx + ": generated op '" + str(op) + "' collides with existing definition")
            )
        else:
            return xan_claim_op_syms(tail(ops), map_put(used, op, True), map_put(allowed, op, True), ctx)

# Collect and validate all top-level struct, data, type, defun, and law declarations and check struct acyclicity.
def xan_collect_decls(forms, tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used):
    if (forms is None):
        return xan_let_ok((cr(xan_check_all_struct_cycles(reverse(snames), smap, {})))(), cons(
            True,
            [smap, reverse(snames), dmap, vmap, reverse(defuns), fnmap, reverse(laws), effects, allowed]
        ))
    else:
        f = head(forms)
        if ((not pairp(f)) or (not al_truthy(xan_proper_list_p(f))) or (not symbolp(head(f)))):
            return cons(None, "Unsupported non-list top-level form in verified program")
        else:
            hd = head(f)
            if (al_eq(hd, sym("struct")) or al_eq(hd, sym("defstruct"))):
                hdr = xan_parse_type_header(head(tail(f)))
                sn = head(hdr)
                tps = tail(hdr)
                tchk = xan_validate_tparams(tps, ("struct " + str(sn)))
                if ((sn in smap) or (sn in dmap)):
                    return cons(None, ("Duplicate type definition '" + str(sn) + "'"))
                elif (head(tchk) is None):
                    return tchk
                else:
                    tp_set = xan_mod_bind_syms(tps, {})
                    return xan_let_ok((fr(xan_parse_field_specs(tail(tail(f)), tmap, norm_amap, tp_set, ("struct " + str(sn)), {}, None)))(cl(xan_claim_op_syms(xan_struct_op_syms(sn, fr), used, allowed, ("struct " + str(sn))))), (
                        lambda srec:
                            xan_collect_decls(tail(forms), tmap, norm_amap, map_put(smap, sn, srec), cons(sn, snames), dmap, vmap, defuns, fnmap, laws, effects, tail(cl), head(cl))
                    )([tps, fr]))
            elif al_eq(hd, sym("data")):
                hdr = xan_parse_type_header(head(tail(f)))
                dn = head(hdr)
                tps = tail(hdr)
                tchk = xan_validate_tparams(tps, ("data " + str(dn)))
                if ((dn in smap) or (dn in dmap)):
                    return cons(None, ("Duplicate type definition '" + str(dn) + "'"))
                elif (head(tchk) is None):
                    return tchk
                else:
                    tp_set = xan_mod_bind_syms(tps, {})
                    return xan_let_ok((vr(xan_parse_data_variants(dn, tail(tail(f)), tmap, norm_amap, tp_set, vmap, None)))(), (
                        lambda vlist:
                            (
                                lambda vmap1:
                                    (
                                        lambda drec:
                                            (
                                                cons(None, ("Data type '" + str(dn) + "' must have at least one variant"))
                                                if (vlist is None)
                                                else xan_let_ok((cl(xan_claim_op_syms(xan_data_op_syms(dn, vlist), used, allowed, ("data " + str(dn)))))(), xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, map_put(dmap, dn, drec), vmap1, defuns, fnmap, laws, effects, tail(cl), head(cl)))
                                            )
                                    )([tps, vlist])
                            )(tail(vr))
                    )(head(vr)))
            elif al_eq(hd, sym("type")):
                return xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used)
            elif al_truthy(xan_def_head_p(hd)):
                return xan_let_ok((d(xan_parse_defun(f, tmap, norm_amap)))(), (
                    lambda nm:
                        (
                            lambda cap_mode:
                                (cons(
                                    None,
                                    ("Name collision: function '" + str(nm) + "' collides with existing function or struct/data op")
                                ) if ((nm in fnmap) or (nm in used)) else (cons(
                                    None,
                                    ("Verification error in " + str(nm) + ": effectful function cannot have requires/ensures/decreases contracts")
                                ) if (al_eq(cap_mode, sym("effect")) and
                                    ((not (al_at(d, 6) is None)) or (not (al_at(d, 7) is None)) or (not (al_at(d, 8) is None)))) else (
                                    lambda eff1, all1:
                                        xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, cons(d, defuns), map_put(fnmap, nm, d), laws, eff1, all1, map_put(used, nm, True))
                                )((map_put(effects, nm, al_at(d, 5)) if al_eq(cap_mode, sym("effect")) else effects), (map_put(allowed, nm, True) if al_eq(cap_mode, sym("pure")) else allowed))))
                        )(al_at(d, 4))
                )(al_at(d, 0)))
            elif (al_eq(hd, sym("law")) or al_eq(hd, sym("bidi-law")) or al_eq(hd, sym("verify-theorem"))):
                if (not al_truthy(xan_law_form_valid_p(f))):
                    return cons(None, "Malformed law/verify-theorem form")
                else:
                    lctx = ("law " + str(head(tail(f))))
                    return xan_let_ok((vchk(xan_check_unique_syms(nth(2, f), {}, lctx)))(
                        nlhs(xan_norm_let_expr(nth(3, f), tmap, norm_amap, {}, {}, lctx)),
                        nrhs(xan_norm_let_expr(nth(4, f), tmap, norm_amap, {}, {}, lctx))
                    ), (
                        lambda nf:
                            xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, cons(nf, laws), effects, allowed, used)
                    )([head(f), head(tail(f)), nth(2, f), nlhs, nrhs]))
            elif al_eq(hd, sym("export")):
                return xan_collect_decls(tail(forms), tmap, norm_amap, smap, snames, dmap, vmap, defuns, fnmap, laws, effects, allowed, used)
            else:
                return cons(None, ("Unsupported top-level form (" + str(hd) + ") in verified program"))

# Static Purity + Lexical Shadowing + Duplicate Binder + Match Exhaustiveness Auditor
# Validate match pattern structure, arities, and (or ...) branch consistency while detecting duplicate binders.
def xan_pat_collect_vars(pat, vmap, smap, seen, ctx):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return cons(True, seen)
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or ((pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return cons(True, seen)
        elif (pat in seen):
            return cons(None, ("Match error: duplicate pattern variable '" + str(pat) + "' in " + ctx))
        else:
            return cons(True, map_put(seen, pat, True))
    elif (pairp(pat) and al_truthy(xan_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return cons(True, seen)
        elif al_eq(hd, sym("or")):
            if (tail(pat) is None):
                return xan_err_cat("Match error: empty (or) pattern in ", ctx)
            else:
                return xan_pat_check_or_alts(tail(pat), vmap, smap, seen, ctx, None)
        elif al_eq(hd, sym("cons")):
            if (not al_num_eq(xan_proper_list_len(tail(pat)), 2)):
                return xan_err_cat("Match error: cons pattern expects 2 args in ", ctx)
            else:
                return xan_pat_collect_vars_list(tail(pat), vmap, smap, seen, ctx)
        elif (hd in vmap):
            nf = xan_proper_list_len(al_at(vmap.get(hd), 2))
            if (not al_num_eq(xan_proper_list_len(tail(pat)), nf)):
                return cons(None, ("Match error: variant '" + str(hd) + "' expects " + str(nf) + " fields in " + ctx))
            else:
                return xan_pat_collect_vars_list(tail(pat), vmap, smap, seen, ctx)
        elif (hd in smap):
            nf = xan_proper_list_len(al_at(smap.get(hd), 1))
            if (not al_num_eq(xan_proper_list_len(tail(pat)), nf)):
                return cons(None, ("Match error: struct '" + str(hd) + "' expects " + str(nf) + " fields in " + ctx))
            else:
                return xan_pat_collect_vars_list(tail(pat), vmap, smap, seen, ctx)
        else:
            return cons(None, ("Match error: unknown pattern constructor '" + str(hd) + "' in " + ctx))
    else:
        return xan_err_cat("Match error: invalid pattern in ", ctx)

# Validate a sequence of nested match sub-patterns while accumulating bound variables.
def xan_pat_collect_vars_list(ps, vmap, smap, seen, ctx):
    if (ps is None):
        return cons(True, seen)
    else:
        return xan_let_ok((r(xan_pat_collect_vars(head(ps), vmap, smap, seen, ctx)))(), xan_pat_collect_vars_list(tail(ps), vmap, smap, r, ctx))

# Check that every key in a list is present in a comparison map.
def xan_map_same_keys_loop[K, V](ks: list[K], m2: dict[K, V]) -> bool:
    return xan_list_all_p((lambda x: al_bool((x in m2))), ks)

# Extract the list of variables bound by a match pattern (excluding wildcards, literals, and nullary ADTs).
def xan_pat_var_list(pat, vmap, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or ((pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return acc
        else:
            return cons(pat, acc)
    elif (pairp(pat) and al_truthy(xan_proper_list_p(pat)) and symbolp(head(pat))):
        if (al_eq(head(pat), sym("quote")) or
            al_eq(head(pat), sym("__xa_vec_lit")) or
            al_eq(head(pat), sym("__xan_float"))):
            return acc
        elif al_eq(head(pat), sym("or")):
            if pairp(tail(pat)):
                return xan_pat_var_list(head(tail(pat)), vmap, acc)
            else:
                return acc
        else:
            return xan_pat_var_list_loop(tail(pat), vmap, acc)
    else:
        return acc

# Collect pattern-bound variables across a list of sub-patterns.
def xan_pat_var_list_loop(ps, vmap, acc):
    if (ps is None):
        return acc
    else:
        return xan_pat_var_list_loop(tail(ps), vmap, xan_pat_var_list(head(ps), vmap, acc))

# Verify that every branch of an (or ...) pattern binds the exact same set of pattern variables.
def xan_pat_check_or_alts(alts, vmap, smap, outer_seen, ctx, ref_info):
    if (alts is None):
        return cons(True, (outer_seen if (ref_info is None) else tail(ref_info)))
    else:
        return xan_let_ok((r(xan_pat_collect_vars(head(alts), vmap, smap, outer_seen, ctx)))(), (
            lambda alt_vars, alt_map:
                (
                    xan_pat_check_or_alts(tail(alts), vmap, smap, outer_seen, ctx, cons(alt_vars, alt_map))
                    if (ref_info is None)
                    else (
                        lambda ref_vars, ref_map:
                            (
                                xan_pat_check_or_alts(tail(alts), vmap, smap, outer_seen, ctx, ref_info)
                                if (al_truthy(xan_map_same_keys_loop(ref_vars, alt_map)) and
                                    al_truthy(xan_map_same_keys_loop(alt_vars, ref_map)))
                                else cons(None, ("Match error: (or ...) alternatives bind different variables in " + ctx))
                            )
                    )(head(ref_info), tail(ref_info))
                )
        )(xan_pat_var_list(head(alts), vmap, None), r))

# Return true if a match pattern always succeeds (wildcard or a variable that is not a nullary ADT constructor).
def xan_pat_irrefutable_p(pat, vmap):
    if al_eq(pat, sym("_")):
        return True
    elif (symbolp(pat) and (not (pat is None)) and (not al_eq(pat, True))):
        return al_bool((not ((pat in vmap) and (al_at(vmap.get(pat), 2) is None))))
    else:
        return None

# Return the owning ADT name if a pattern matches a declared ADT constructor, else nil.
def xan_pat_adt_type(pat, vmap):
    if (symbolp(pat) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
        return al_at(vmap.get(pat), 0)
    elif (pairp(pat) and
        al_truthy(xan_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (head(pat) in vmap)):
        return al_at(vmap.get(head(pat)), 0)
    else:
        return None

# Return the constructor name if a pattern unconditionally covers that variant (nullary or all-irrefutable subpats).
def xan_pat_top_ctor_covered(pat, vmap):
    if (symbolp(pat) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
        return pat
    elif (pairp(pat) and
        al_truthy(xan_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (head(pat) in vmap)):
        if al_truthy(xan_all_irref_pats_p(tail(pat), vmap)):
            return head(pat)
        else:
            return None
    else:
        return None

# Check that every sub-pattern in a constructor pattern is irrefutable.
def xan_all_irref_pats_p(ps, vmap):
    if (ps is None):
        return True
    else:
        return (
            xan_all_irref_pats_p(tail(ps), vmap)
            if al_truthy(xan_pat_irrefutable_p(head(ps), vmap))
            else None
        )

# Distribute nested `(or ...)` patterns inside constructor arguments into a list of flat patterns (bounded by cap).
def xan_dist_pat_or(pat, cap):
    if (cap <= 0):
        return [pat]
    elif (pairp(pat) and al_truthy(xan_proper_list_p(pat)) and al_eq(head(pat), sym("or"))):
        return xan_dist_pat_or_alts(tail(pat), cap, None)
    elif (pairp(pat) and
        al_truthy(xan_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (not al_eq(head(pat), sym("quote")))):
        arg_lists = xan_dist_pat_args(tail(pat), cap)
        return xan_wrap_ctor_arg_lists(head(pat), arg_lists, None)
    else:
        return [pat]

# Flatten alternatives of an `(or ...)` pattern for nested exhaustiveness distribution.
def xan_dist_pat_or_alts(alts, cap, acc):
    if ((alts is None) or (cap <= 0)):
        return reverse(acc)
    else:
        xs = xan_dist_pat_or(head(alts), cap)
        n = xan_proper_list_len(xs)
        return xan_dist_pat_or_alts(tail(alts), al_wrap((cap - n)), xan_rev_append(xs, acc))

# Cartesian-expand constructor argument lists that may contain nested `(or ...)` patterns, bounded by cap.
def xan_dist_pat_args(args, cap):
    if (args is None):
        return [None]
    else:
        heads = xan_dist_pat_or(head(args), cap)
        tails = xan_dist_pat_args(tail(args), cap)
        return xan_cart_cons_pats(heads, tails, cap, None)

# Prepend each head pattern onto every tail pattern list up to cap total combinations.
def xan_cart_cons_pats(heads, tails, cap, acc):
    if ((heads is None) or (cap <= 0)):
        return reverse(acc)
    else:
        row = xan_cons_each_tail(head(heads), tails, cap, None)
        n = xan_proper_list_len(row)
        return xan_cart_cons_pats(tail(heads), tails, al_wrap((cap - n)), xan_rev_append(row, acc))

# Prepend one head pattern onto each tail list up to cap entries.
def xan_cons_each_tail(h, tails, cap, acc):
    if ((tails is None) or (cap <= 0)):
        return reverse(acc)
    else:
        return xan_cons_each_tail(h, tail(tails), al_wrap((cap - 1)), cons(cons(h, head(tails)), acc))

# Wrap each expanded constructor argument list back with its constructor head symbol.
def xan_wrap_ctor_arg_lists(hd, arg_lists, acc):
    if (arg_lists is None):
        return reverse(acc)
    else:
        return xan_wrap_ctor_arg_lists(hd, tail(arg_lists), cons(cons(hd, head(arg_lists)), acc))

# Push each distributed pattern as a coverage item into acc.
def xan_push_or_items(pats, hasg, from_or, acc):
    if (pats is None):
        return acc
    else:
        return xan_push_or_items(tail(pats), hasg, from_or, cons([head(pats), hasg, from_or], acc))

# Flatten top-level and nested (or ...) match patterns into individual (pat has-guard from-or) coverage items.
def xan_expand_or_items(pat, hasg, from_or, acc):
    if (pairp(pat) and al_truthy(xan_proper_list_p(pat)) and al_eq(head(pat), sym("or"))):
        return xan_expand_or_alts(tail(pat), hasg, acc)
    else:
        dpats = xan_dist_pat_or(pat, 64)
        return xan_push_or_items(dpats, hasg, (from_or if al_truthy(from_or) else al_bool((not (tail(dpats) is None)))), acc)

# Flatten each alternative of an (or ...) pattern into the coverage item list.
def xan_expand_or_alts(alts, hasg, acc):
    if (alts is None):
        return acc
    else:
        return xan_expand_or_alts(tail(alts), hasg, xan_expand_or_items(head(alts), hasg, True, acc))

# Expand all clauses of a match expression into a flat list of coverage items for exhaustiveness checking.
def xan_expand_match_clauses(cls, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return cons(None, "Match error: malformed match clause")
        else:
            return xan_expand_match_clauses(tail(cls), xan_expand_or_items(al_at(sr, 1), al_at(sr, 2), None, acc))

# Return true if every variant of an ADT is present in the covered-variant map.
def xan_all_variants_cov_p(vlist, cov_map):
    if (vlist is None):
        return True
    elif (head(head(vlist)) in cov_map):
        return xan_all_variants_cov_p(tail(vlist), cov_map)
    else:
        return None

# Return true if any pattern item in a match expression references an ADT constructor.
def xan_items_has_adt_p(items, vmap):
    if (items is None):
        return None
    elif (not (xan_pat_adt_type(al_at(head(items), 0), vmap) is None)):
        return True
    else:
        return xan_items_has_adt_p(tail(items), vmap)

# Classify a literal match pattern as 'bool_true (t/'t), 'bool_false (nil/'nil), or nil.
def xan_pat_bool_lit(pat):
    if al_eq(pat, True):
        return sym("bool_true")
    elif (pat is None):
        return sym("bool_false")
    elif (pairp(pat) and al_num_eq(xan_proper_list_len(pat), 2) and al_eq(head(pat), sym("quote"))):
        if al_eq(head(tail(pat)), True):
            return sym("bool_true")
        elif (head(tail(pat)) is None):
            return sym("bool_false")
        else:
            return None
    else:
        return None

# Recursive nested-ADT exhaustiveness checker over unguarded pattern matrix
# Filter expanded match coverage items down to unguarded patterns for nested-ADT exhaustiveness analysis.
def xan_unguarded_pats(items, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        if al_truthy(al_at(it, 1)):
            return xan_unguarded_pats(tail(items), acc)
        else:
            return xan_unguarded_pats(tail(items), cons(al_at(it, 0), acc))

# Recursively verify whether a column of unguarded patterns exhausts an ADT (up to nesting depth 12).
def xan_pat_list_exhaustive_p(pats, dmap, vmap, depth):
    if ((depth > 12) or (pats is None)):
        return None
    elif al_truthy(xan_any_irref_in_pats_p(pats, vmap, al_bool(al_num_eq(depth, 0)))):
        return True
    else:
        dname = xan_first_adt_in_pats(pats, vmap)
        if ((dname is None) or (not (dname in dmap))):
            return None
        else:
            return xan_all_variants_nested_cov_p(al_at(dmap.get(dname), 1), pats, dmap, vmap, depth)

# Return true if any pattern in a column is irrefutable (or top-level t wildcard).
def xan_any_irref_in_pats_p(pats, vmap, allow_t_wild):
    if (pats is None):
        return None
    else:
        p = head(pats)
        if (al_truthy(xan_pat_irrefutable_p(p, vmap)) or (al_truthy(allow_t_wild) and al_eq(p, True))):
            return True
        else:
            return xan_any_irref_in_pats_p(tail(pats), vmap, allow_t_wild)

# Find the first ADT type referenced in a pattern column to split nested exhaustiveness by constructor.
def xan_first_adt_in_pats(pats, vmap):
    if (pats is None):
        return None
    else:
        a = xan_pat_adt_type(head(pats), vmap)
        if (not (a is None)):
            return a
        else:
            return xan_first_adt_in_pats(tail(pats), vmap)

# Specialize a pattern column to the sub-pattern rows matching one ADT variant constructor.
def xan_collect_ctor_subpats(vn, nf, pats, acc):
    if (pats is None):
        return reverse(acc)
    else:
        p = head(pats)
        if (al_num_eq(nf, 0) and al_eq(p, vn)):
            return xan_collect_ctor_subpats(vn, nf, tail(pats), cons(None, acc))
        elif (pairp(p) and al_eq(head(p), vn) and al_num_eq(xan_proper_list_len(tail(p)), nf)):
            return xan_collect_ctor_subpats(vn, nf, tail(pats), cons(tail(p), acc))
        else:
            return xan_collect_ctor_subpats(vn, nf, tail(pats), acc)

# Specialize a multi-column pattern matrix on column-0 ADT constructor `vn` (arity `nf`).
def xan_spec_rows_ctor(vn, nf, rows, vmap, acc):
    if (rows is None):
        return reverse(acc)
    else:
        row = head(rows)
        p0 = head(row)
        rest = tail(row)
        if (al_num_eq(nf, 0) and al_eq(p0, vn)):
            return xan_spec_rows_ctor(vn, nf, tail(rows), vmap, cons(rest, acc))
        elif (pairp(p0) and al_eq(head(p0), vn) and al_num_eq(xan_proper_list_len(tail(p0)), nf)):
            return xan_spec_rows_ctor(vn, nf, tail(rows), vmap, cons(xan_append_fast(tail(p0), rest), acc))
        elif al_truthy(xan_pat_irrefutable_p(p0, vmap)):
            return xan_spec_rows_ctor(vn, nf, tail(rows), vmap, cons(xan_append_fast(xan_repeat_kind(nf, sym("_"), None), rest), acc))
        else:
            return xan_spec_rows_ctor(vn, nf, tail(rows), vmap, acc)

# Keep only matrix rows whose column-0 pattern is irrefutable, dropping column 0.
def xan_filter_irref_col0(rows, vmap, acc):
    if (rows is None):
        return reverse(acc)
    else:
        row = head(rows)
        if al_truthy(xan_pat_irrefutable_p(head(row), vmap)):
            return xan_filter_irref_col0(tail(rows), vmap, cons(tail(row), acc))
        else:
            return xan_filter_irref_col0(tail(rows), vmap, acc)

# Verify that every variant of an ADT has an exhaustive specialized sub-pattern matrix.
def xan_all_variants_rows_cov_p(vlist, rows, dmap, vmap, depth):
    if (vlist is None):
        return True
    else:
        v = head(vlist)
        vn = head(v)
        nf = xan_proper_list_len(tail(v))
        srows = xan_spec_rows_ctor(vn, nf, rows, vmap, None)
        if al_truthy(xan_subpat_rows_exhaustive_p(srows, dmap, vmap, al_wrap((depth + 1)))):
            return xan_all_variants_rows_cov_p(tail(vlist), rows, dmap, vmap, depth)
        else:
            return None

# Check whether specialized sub-pattern rows for one ADT constructor are exhaustive (supports multi-column nested ADTs).
def xan_subpat_rows_exhaustive_p(rows, dmap, vmap, depth):
    if ((depth > 12) or (rows is None)):
        return None
    elif (head(rows) is None):
        return True
    elif (tail(head(rows)) is None):
        return xan_pat_list_exhaustive_p(xan_map_car(rows, None), dmap, vmap, al_wrap((depth + 1)))
    elif al_truthy(xan_any_all_irref_row_p(rows, vmap)):
        return True
    else:
        col0 = xan_map_car(rows, None)
        dname = xan_first_adt_in_pats(col0, vmap)
        if ((not (dname is None)) and (dname in dmap)):
            return xan_all_variants_rows_cov_p(al_at(dmap.get(dname), 1), rows, dmap, vmap, depth)
        else:
            return xan_subpat_rows_exhaustive_p(xan_filter_irref_col0(rows, vmap, None), dmap, vmap, al_wrap((depth + 1)))

# Extract the first element from each sub-pattern row for single-field nested ADT recursion.
def xan_map_car(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xan_map_car(tail(xs), cons(head(head(xs)), acc))

# Check whether at least one multi-field constructor row has exclusively irrefutable field patterns.
def xan_any_all_irref_row_p(rows, vmap):
    if (rows is None):
        return None
    elif al_truthy(xan_all_irref_pats_p(head(rows), vmap)):
        return True
    else:
        return xan_any_all_irref_row_p(tail(rows), vmap)

# Verify that every variant of an ADT has exhaustive specialized sub-pattern rows.
def xan_all_variants_nested_cov_p(vlist, pats, dmap, vmap, depth):
    if (vlist is None):
        return True
    else:
        v = head(vlist)
        vn = head(v)
        nf = xan_proper_list_len(tail(v))
        rows = xan_collect_ctor_subpats(vn, nf, pats, None)
        if al_truthy(xan_subpat_rows_exhaustive_p(rows, dmap, vmap, depth)):
            return xan_all_variants_nested_cov_p(tail(vlist), pats, dmap, vmap, depth)
        else:
            return None

# Entrypoint for static match exhaustiveness auditing over ADT, Bool, and guarded match arms.
def xan_check_match_exhaust(items, has_adt, cov_wild, ung_bt, ung_bf, saw_guard, prev_cov, adt_ty, mixed_adt, ung_adts, only_bool, dmap, vmap, ctx):
    return xan_check_match_exhaust_loop(items, items, has_adt, cov_wild, ung_bt, ung_bf, saw_guard, prev_cov, adt_ty, mixed_adt, ung_adts, only_bool, dmap, vmap, ctx)

# Walk expanded match items enforcing guard fallbacks, forbidding t in (or ...), and checking ADT/Bool coverage.
def xan_check_match_exhaust_loop(all_items, items, has_adt, cov_wild, ung_bt, ung_bf, saw_guard, prev_cov, adt_ty, mixed_adt, ung_adts, only_bool, dmap, vmap, ctx):
    if (items is None):
        adt_cov = (
            (
                (
                    al_or(
                        xan_all_variants_cov_p(al_at(dmap.get(adt_ty), 1), ung_adts),
                        lambda: xan_pat_list_exhaustive_p(xan_unguarded_pats(all_items, None), dmap, vmap, 0)
                    )
                    if (adt_ty in dmap)
                    else None
                )
                if (not al_truthy(mixed_adt))
                else None
            )
            if (not (adt_ty is None))
            else None
        )
        bool_cov = ((ung_bf if al_truthy(ung_bt) else None) if al_truthy(only_bool) else None)
        if (al_truthy(saw_guard) and
            (not al_truthy(cov_wild)) and
            (not al_truthy(adt_cov)) and
            (not al_truthy(bool_cov))):
            return cons(
                None,
                ("Match error in " + ctx + ": non-exhaustive match (guarded arm requires unguarded fallback)")
            )
        elif (al_truthy(has_adt) and (not al_truthy(cov_wild)) and (not al_truthy(adt_cov))):
            return cons(None, ("Match error in " + ctx + ": non-exhaustive ADT match"))
        elif (al_truthy(only_bool) and
            (al_truthy(ung_bt) or al_truthy(ung_bf)) and
            (not al_truthy(cov_wild)) and
            (not al_truthy(bool_cov))):
            return cons(None, ("Match error in " + ctx + ": non-exhaustive Bool match"))
        else:
            return cons(True, None)
    else:
        it = head(items)
        pat = al_at(it, 0)
        hasg = al_at(it, 1)
        from_or = al_at(it, 2)
        is_or_te = (al_eq(pat, True) if al_truthy(from_or) else None)
        if (al_truthy(has_adt) and al_truthy(is_or_te)):
            return cons(None, ("Match error in " + ctx + ": t inside (or ...) is not an ADT wildcard"))
        else:
            is_last = al_bool((tail(items) is None))
            irref = (None if al_truthy(is_or_te) else xan_pat_irrefutable_p(pat, vmap))
            atp = xan_pat_adt_type(pat, vmap)
            nadt = (atp if (adt_ty is None) else adt_ty)
            nmixed = (
                mixed_adt
                if al_truthy(mixed_adt)
                else (
                    al_bool((not (adt_ty is None))) and
                    (al_bool((not (atp is None))) and al_bool((not al_eq(adt_ty, atp))))
                )
            )
            adt_done = (
                (
                    (xan_all_variants_cov_p(al_at(dmap.get(nadt), 1), ung_adts) if (nadt in dmap) else None)
                    if (not al_truthy(nmixed))
                    else None
                )
                if (not (nadt is None))
                else None
            )
            now_prev = (
                prev_cov
                if al_truthy(prev_cov)
                else (
                    cov_wild
                    if al_truthy(cov_wild)
                    else (
                        adt_done
                        if al_truthy(adt_done)
                        else ((ung_bf if al_truthy(ung_bt) else None) if al_truthy(only_bool) else None)
                    )
                )
            )
            if al_truthy(hasg):
                if (al_truthy(is_last) and (not al_truthy(now_prev))):
                    return cons(
                        None,
                        ("Match error in " + ctx + ": non-exhaustive match (guarded arm requires unguarded fallback)")
                    )
                else:
                    nb = (
                        (irref if al_truthy(irref) else al_bool((not (xan_pat_bool_lit(pat) is None))))
                        if al_truthy(only_bool)
                        else None
                    )
                    return xan_check_match_exhaust_loop(all_items, tail(items), has_adt, cov_wild, ung_bt, ung_bf, True, now_prev, nadt, nmixed, ung_adts, nb, dmap, vmap, ctx)
            else:
                is_wc = (
                    irref
                    if al_truthy(irref)
                    else ((al_bool((not al_truthy(from_or))) and al_eq(pat, True)) if al_truthy(has_adt) else None)
                )
                bl = xan_pat_bool_lit(pat)
                nbt = (ung_bt if al_truthy(ung_bt) else al_eq(bl, sym("bool_true")))
                nbf = (ung_bf if al_truthy(ung_bf) else al_eq(bl, sym("bool_false")))
                cv = xan_pat_top_ctor_covered(pat, vmap)
                nuadts = (ung_adts if (cv is None) else map_put(ung_adts, cv, True))
                nb = ((is_wc if al_truthy(is_wc) else al_bool((not (bl is None)))) if al_truthy(only_bool) else None)
                return xan_check_match_exhaust_loop(all_items, tail(items), has_adt, (cov_wild if al_truthy(cov_wild) else is_wc), nbt, nbf, saw_guard, now_prev, nadt, nmixed, nuadts, nb, dmap, vmap, ctx)

# Pure expression auditor: purity, value leaks, binder uniqueness, typed bind/lambda validation, builtin shadow, match exhaustiveness
# Validate typed binder/lambda parameter specs against tmap/norm-amap/tp-set/ep-set, rejecting unique '!' types (even via aliases).
def xan_audit_typed_specs(pspecs, tctx, role, ctx):
    if (pspecs is None):
        return cons(True, None)
    else:
        sp = head(pspecs)
        if (not al_truthy(al_at(sp, 1))):
            return xan_audit_typed_specs(tail(pspecs), tctx, role, ctx)
        else:
            return xan_let_ok((exp(xan_resolve_type_expr(al_at(sp, 2), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), (role + " '" + str(al_at(sp, 0)) + "' in " + ctx))))(), (
                cons(
                    None,
                    ("Unique '!' type is forbidden in " + role + " '" + str(al_at(sp, 0)) + "' in " + ctx + ": " + str(exp))
                )
                if al_truthy(xan_type_is_unique_p(exp))
                else xan_audit_typed_specs(tail(pspecs), tctx, role, ctx)
            ))

# Validate embedded typed bind/mv-let, let annotations, and lambda annotations inside let/let*/par-let bindings of effectful bodies.
def xan_audit_eff_let_binds(binds, bnd, seq_p, tctx, ctx):
    if (not pairp(binds)):
        return cons(True, bnd)
    else:
        b = head(binds)
        lp = (xan_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xan_proper_list_len(b), 2)) else None)
        if (not (lp is None)):
            nm = head(lp)
            return xan_let_ok((_t(
                (
                    cons(True, None)
                    if (tail(lp) is None)
                    else xan_resolve_type_expr(tail(lp), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), ("let binder '" + str(nm) + "' in " + ctx))
                )
            ))(_r(xan_audit_eff_expr(head(tail(b)), bnd, tctx, ctx))), (
                lambda nbnd:
                    (
                        xan_audit_eff_let_binds(tail(binds), nbnd, True, tctx, ctx)
                        if al_truthy(seq_p)
                        else xan_let_ok((rr(xan_audit_eff_let_binds(tail(binds), bnd, None, tctx, ctx)))(), cons(True, map_put(rr, nm, True)))
                    )
            )(map_put(bnd, nm, True)))
        else:
            return xan_audit_eff_let_binds(tail(binds), bnd, seq_p, tctx, ctx)

# Validate embedded typed bind/mv-let and lambda annotations across match clauses of effectful bodies.
def xan_audit_eff_match(cls, bnd, tctx, ctx):
    if (not pairp(cls)):
        return cons(True, None)
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return xan_audit_eff_match(tail(cls), bnd, tctx, ctx)
        else:
            abnd = xan_thread_pat_bind(al_at(sr, 1), bnd)
            return xan_let_ok((_gr(
                (
                    xan_audit_eff_expr(al_at(sr, 3), abnd, tctx, ctx)
                    if al_truthy(al_at(sr, 2))
                    else cons(True, None)
                )
            ))(_br(xan_audit_eff_expr_list(al_at(sr, 4), abnd, tctx, ctx))), xan_audit_eff_match(tail(cls), bnd, tctx, ctx))

# Validate embedded typed bind/mv-let and lambda annotations across case branch bodies of effectful functions.
def xan_audit_eff_case(cls, bnd, tctx, ctx):
    if (not pairp(cls)):
        return cons(True, None)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and pairp(tail(cl))):
            return xan_let_ok((_r(xan_audit_eff_expr_list(tail(cl), bnd, tctx, ctx)))(), xan_audit_eff_case(tail(cls), bnd, tctx, ctx))
        else:
            return xan_audit_eff_case(tail(cls), bnd, tctx, ctx)

# Validate embedded typed bind/mv-let and lambda annotations across cond clauses of effectful functions.
def xan_audit_eff_cond(cls, bnd, tctx, ctx):
    if (not pairp(cls)):
        return cons(True, None)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xan_proper_list_p(cl))):
            return xan_let_ok((_r(xan_audit_eff_expr_list(cl, bnd, tctx, ctx)))(), xan_audit_eff_cond(tail(cls), bnd, tctx, ctx))
        else:
            return xan_audit_eff_cond(tail(cls), bnd, tctx, ctx)

# Validate type annotations inside bind/mv-let and lambda forms within effectful function bodies without restricting effects.
def xan_audit_eff_expr_list(xs, bnd, tctx, ctx):
    if (xs is None):
        return cons(True, None)
    else:
        return xan_let_ok((_r(xan_audit_eff_expr(head(xs), bnd, tctx, ctx)))(), xan_audit_eff_expr_list(tail(xs), bnd, tctx, ctx))

# Walk an effectful expression solely to validate embedded typed bind/mv-let and lambda annotations.
def xan_audit_eff_expr(expr, bnd, tctx, ctx):
    if ((not pairp(expr)) or (not al_truthy(xan_proper_list_p(expr)))):
        return cons(True, None)
    else:
        hd = head(expr)
        if (not symbolp(hd)):
            return xan_audit_eff_expr_list(expr, bnd, tctx, ctx)
        elif (al_eq(hd, sym("quote")) or
            al_eq(hd, sym("__xa_vec_lit")) or
            al_eq(hd, sym("__xan_float")) or
            (hd in bnd)):
            if (hd in bnd):
                return xan_audit_eff_expr_list(tail(expr), bnd, tctx, ctx)
            else:
                return cons(True, None)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
            (xan_proper_list_len(expr) >= 3)):
            return xan_let_ok((nbnd(xan_audit_eff_let_binds(head(tail(expr)), bnd, al_eq(hd, sym("let*")), tctx, ctx)))(), xan_audit_eff_expr_list(tail(tail(expr)), nbnd, tctx, ctx))
        elif al_eq(hd, sym("cond")):
            return xan_audit_eff_cond(tail(expr), bnd, tctx, ctx)
        elif (al_eq(hd, sym("case")) and (xan_proper_list_len(expr) >= 2)):
            return xan_let_ok((_sr(xan_audit_eff_expr(head(tail(expr)), bnd, tctx, ctx)))(), xan_audit_eff_case(tail(tail(expr)), bnd, tctx, ctx))
        elif (al_eq(hd, sym("match")) and (xan_proper_list_len(expr) >= 2)):
            return xan_let_ok((_sr(xan_audit_eff_expr(head(tail(expr)), bnd, tctx, ctx)))(), xan_audit_eff_match(tail(tail(expr)), bnd, tctx, ctx))
        elif (al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))):
            if (xan_proper_list_len(expr) < 4):
                return cons(None, ("Malformed " + str(hd) + " in " + ctx))
            else:
                return xan_let_ok((bv(xan_parse_bind_specs(head(tail(expr)), (str(hd) + " in " + ctx))))(
                    _bt(xan_audit_typed_specs(al_at(bv, 1), tctx, (str(hd) + " binder"), ctx)),
                    _pr(xan_audit_eff_expr(nth(2, expr), bnd, tctx, ctx))
                ), xan_audit_eff_expr_list(tail(tail(tail(expr))), xan_mod_bind_syms(al_at(bv, 0), bnd), tctx, ctx))
        elif al_eq(hd, sym("lambda")):
            return xan_let_ok((lv(xan_split_lambda(expr, ctx)))(
                _pt(xan_audit_typed_specs(al_at(lv, 1), tctx, "lambda parameter", ctx)),
                _rt(
                    (
                        xan_let_ok((rexp(xan_resolve_ret_type_expr(al_at(lv, 4), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), ("lambda return type in " + ctx))))(), (
                            cons(None, ("Unique '!' type is forbidden in lambda return type in " + ctx + ": " + str(rexp)))
                            if al_truthy(xan_type_is_unique_p(rexp))
                            else cons(True, rexp)
                        ))
                        if al_truthy(al_at(lv, 3))
                        else cons(True, None)
                    )
                )
            ), xan_audit_eff_expr_list(al_at(lv, 5), xan_mod_bind_syms(al_at(lv, 0), bnd), tctx, ctx))
        else:
            return xan_audit_eff_expr_list(tail(expr), bnd, tctx, ctx)

# Audit let/par-let/let* bindings for purity, well-formedness, and duplicate parallel binders.
def xan_audit_let_binds(binds, bnd, seq_p, seen, ctx, allowed, effects, dmap, smap, vmap, tctx):
    if (binds is None):
        return cons(True, bnd)
    elif (not pairp(binds)):
        return xan_err_cat("Malformed let bindings in ", ctx)
    else:
        b = head(binds)
        lp = (xan_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xan_proper_list_len(b), 2)) else None)
        if (lp is None):
            return xan_err_cat("Malformed let binding in ", ctx)
        else:
            nm = head(lp)
            if ((not al_truthy(seq_p)) and (nm in seen)):
                return cons(None, ("Duplicate binder '" + str(nm) + "' in parallel let/par-let in " + ctx))
            else:
                return xan_let_ok((vr(xan_audit_expr(head(tail(b)), (bnd if al_truthy(seq_p) else bnd), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), (
                    lambda nbnd:
                        (
                            xan_audit_let_binds(tail(binds), nbnd, True, seen, ctx, allowed, effects, dmap, smap, vmap, tctx)
                            if al_truthy(seq_p)
                            else xan_let_ok((rr(xan_audit_let_binds(tail(binds), bnd, None, map_put(seen, nm, True), ctx, allowed, effects, dmap, smap, vmap, tctx)))(), cons(True, map_put(rr, nm, True)))
                        )
                )(map_put(bnd, nm, True)))

# Run the static purity, hygiene, and exhaustiveness audit over every expression in a list.
def xan_audit_expr_list(xs, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx):
    if (xs is None):
        return cons(True, None)
    else:
        return xan_let_ok((r(xan_audit_expr(head(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_expr_list(tail(xs), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))

# Audit cond clauses, rejecting unbound 'else (Alien cond uses t) and auditing tests/bodies.
def xan_audit_cond_clauses(cls, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx):
    if (cls is None):
        return cons(True, None)
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and (xan_proper_list_len(cl) >= 2))):
            return xan_err_cat("Malformed cond clause in ", ctx)
        elif (al_eq(head(cl), sym("else")) and (not (sym("else") in bnd))):
            return cons(None, ("Invalid cond clause in " + ctx + ": cond uses t, not unbound else"))
        else:
            return xan_let_ok((r(xan_audit_expr_list(cl, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_cond_clauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))

# Audit case branch bodies for purity and hygiene.
def xan_audit_case_clauses(cls, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx):
    if (cls is None):
        return cons(True, None)
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and (xan_proper_list_len(cl) >= 2))):
            return xan_err_cat("Malformed case clause in ", ctx)
        else:
            return xan_let_ok((r(xan_audit_expr_list(tail(cl), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_case_clauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))

# Audit match clause patterns, :when guards, and bodies with pattern variables in scope.
def xan_audit_match_clauses(cls, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx):
    if (cls is None):
        return cons(True, None)
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return xan_err_cat("Match error: malformed match clause in ", ctx)
        else:
            return xan_let_ok((pr(xan_pat_collect_vars(al_at(sr, 1), vmap, smap, {}, ctx)))(), (
                lambda pvars:
                    (
                        lambda abnd:
                            xan_let_ok((gr(
                                (
                                    xan_audit_expr(al_at(sr, 3), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                                    if al_truthy(al_at(sr, 2))
                                    else cons(True, None)
                                )
                            ))(br(xan_audit_expr_list(al_at(sr, 4), abnd, ctx, allowed, effects, dmap, smap, vmap, tctx))), xan_audit_match_clauses(tail(cls), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
                    )(xan_mod_bind_syms(pvars, bnd))
            )(xan_pat_var_list(al_at(sr, 1), vmap, None)))

# Static purity and hygiene auditor rejecting impure ops, effectful/special value leaks, local-var calls, and non-exhaustive matches.
def xan_audit_expr(expr, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx):
    if vecp(expr):
        return cons(True, None)
    elif (not pairp(expr)):
        if (symbolp(expr) and (not (expr is None)) and (not al_eq(expr, True)) and (not (expr in bnd))):
            if (al_truthy(xan_impure_op_p(expr)) or (expr in effects)):
                return cons(
                    None,
                    ("Purity violation in " + ctx + ": effectful op/function cannot be used as value: " + str(expr))
                )
            elif al_truthy(xan_special_head_p(expr)):
                return cons(
                    None,
                    ("Purity violation in " + ctx + ": special form cannot be used as bare value: " + str(expr))
                )
            elif ((expr in vmap) or (expr in allowed)):
                return cons(True, None)
            else:
                return cons(True, None)
        else:
            return cons(True, None)
    elif (not al_truthy(xan_proper_list_p(expr))):
        return xan_err_cat("Improper call form in ", ctx)
    else:
        hd = head(expr)
        if (not symbolp(hd)):
            return cons(None, ("Purity violation in " + ctx + ": non-symbol call head"))
        elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return cons(True, None)
        elif al_truthy(xan_impure_op_p(hd)):
            return cons(None, ("Purity violation in " + ctx + ": forbidden impure form (" + str(hd) + " ...)"))
        elif (hd in bnd):
            return cons(
                None,
                ("Hygiene violation in " + ctx + ": cannot call local variable '" + str(hd) + "' in call-head position")
            )
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
            if (xan_proper_list_len(expr) < 3):
                return cons(None, ("Malformed " + str(hd) + " in " + ctx))
            else:
                return xan_let_ok((br(xan_audit_let_binds(head(tail(expr)), bnd, al_eq(hd, sym("let*")), {}, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_expr_list(tail(tail(expr)), br, ctx, allowed, effects, dmap, smap, vmap, tctx))
        elif (al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))):
            if (xan_proper_list_len(expr) < 4):
                return cons(None, ("Malformed " + str(hd) + " in " + ctx))
            else:
                return xan_let_ok((bv(xan_parse_bind_specs(head(tail(expr)), (str(hd) + " in " + ctx))))(_bt(xan_audit_typed_specs(al_at(bv, 1), tctx, (str(hd) + " binder"), ctx))), (
                    lambda prod:
                        xan_let_ok((pr(
                            (
                                (
                                    cons(None, ("Malformed (values) in " + ctx + ": requires at least 1 argument"))
                                    if (tail(prod) is None)
                                    else xan_audit_expr_list(tail(prod), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                                )
                                if (pairp(prod) and al_eq(head(prod), sym("values")) and al_truthy(xan_proper_list_p(prod)))
                                else xan_audit_expr(prod, bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                            )
                        ))(), (
                            lambda nbnd:
                                xan_audit_expr_list(tail(tail(tail(expr))), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
                        )(xan_mod_bind_syms(al_at(bv, 0), bnd)))
                )(nth(2, expr)))
        elif al_eq(hd, sym("lambda")):
            return xan_let_ok((lv(xan_split_lambda(expr, ctx)))(
                _pt(xan_audit_typed_specs(al_at(lv, 1), tctx, "lambda parameter", ctx)),
                _rt(
                    (
                        xan_let_ok((rexp(xan_resolve_ret_type_expr(al_at(lv, 4), al_at(tctx, 0), al_at(tctx, 1), al_at(tctx, 2), al_at(tctx, 3), ("lambda return type in " + ctx))))(), (
                            cons(None, ("Unique '!' type is forbidden in lambda return type in " + ctx + ": " + str(rexp)))
                            if al_truthy(xan_type_is_unique_p(rexp))
                            else cons(True, rexp)
                        ))
                        if al_truthy(al_at(lv, 3))
                        else cons(True, None)
                    )
                )
            ), (
                lambda nbnd:
                    xan_audit_expr_list(al_at(lv, 5), nbnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
            )(xan_mod_bind_syms(al_at(lv, 0), bnd)))
        elif al_eq(hd, sym("values")):
            if (xan_proper_list_len(tail(expr)) < 1):
                return cons(None, ("Malformed (values) in " + ctx + ": requires at least 1 argument"))
            else:
                return xan_audit_expr_list(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
        elif al_eq(hd, sym("cond")):
            return xan_audit_cond_clauses(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
        elif al_eq(hd, sym("case")):
            if (xan_proper_list_len(expr) < 2):
                return xan_err_cat("Malformed case in ", ctx)
            else:
                return xan_let_ok((sr(xan_audit_expr(head(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(), xan_audit_case_clauses(tail(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
        elif al_eq(hd, sym("match")):
            if (xan_proper_list_len(expr) < 2):
                return xan_err_cat("Malformed match in ", ctx)
            else:
                return xan_let_ok((sr(xan_audit_expr(head(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)))(items(xan_expand_match_clauses(tail(tail(expr)), None))), (
                    lambda has_adt:
                        xan_let_ok((exr(xan_check_match_exhaust(items, has_adt, None, None, None, None, None, None, None, {}, True, dmap, vmap, ctx)))(), xan_audit_match_clauses(tail(tail(expr)), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx))
                )(xan_items_has_adt_p(items, vmap)))
        elif (hd in effects):
            return cons(None, ("Purity violation in " + ctx + ": pure code cannot call effectful function " + str(hd)))
        elif (al_truthy(xan_pure_special_p(hd)) or al_truthy(xan_pure_builtin_p(hd)) or (hd in allowed)):
            return xan_audit_expr_list(tail(expr), bnd, ctx, allowed, effects, dmap, smap, vmap, tctx)
        else:
            return cons(
                None,
                ("Purity/verification error in " + ctx + ": disallowed or unknown op (" + str(hd) + " ...)")
            )

# Call Graph & Recursion / Mutual-Cycle Analysis
# Collect user-defined function calls within an expression for call-graph and recursion analysis.
def xan_collect_calls_expr(expr, fnmap, bnd, acc):
    if (not pairp(expr)):
        return acc
    elif (not al_truthy(xan_proper_list_p(expr))):
        return acc
    else:
        hd = head(expr)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit")) or al_eq(hd, sym("__xan_float"))):
            return acc
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
            bs = head(tail(expr))
            a1 = xan_collect_calls_binds(bs, fnmap, bnd, al_eq(hd, sym("let*")), acc)
            nb = xan_bind_let_names(bs, bnd)
            return xan_collect_calls_list(tail(tail(expr)), fnmap, nb, a1)
        elif (al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))):
            a1 = xan_collect_calls_expr(nth(2, expr), fnmap, bnd, acc)
            nb = xan_mod_bind_syms(xan_extract_binder_names(head(tail(expr)), None), bnd)
            return xan_collect_calls_list(tail(tail(tail(expr))), fnmap, nb, a1)
        elif al_eq(hd, sym("lambda")):
            nb = xan_mod_bind_syms(xan_extract_binder_names(head(tail(expr)), None), bnd)
            lrest = tail(tail(expr))
            lbody = (
                tail(tail(lrest))
                if (pairp(lrest) and al_truthy(xan_arrow_sym_p(head(lrest))) and pairp(tail(lrest)))
                else lrest
            )
            return xan_collect_calls_list(lbody, fnmap, nb, acc)
        elif al_eq(hd, sym("cond")):
            return xan_collect_calls_cond(tail(expr), fnmap, bnd, acc)
        elif al_eq(hd, sym("case")):
            return xan_collect_calls_case(tail(tail(expr)), fnmap, bnd, xan_collect_calls_expr(head(tail(expr)), fnmap, bnd, acc))
        elif al_eq(hd, sym("match")):
            return xan_collect_calls_match(tail(tail(expr)), fnmap, bnd, xan_collect_calls_expr(head(tail(expr)), fnmap, bnd, acc))
        else:
            a1 = (cons(hd, acc) if (symbolp(hd) and (not (hd in bnd)) and (hd in fnmap)) else acc)
            return xan_collect_calls_list(tail(expr), fnmap, bnd, a1)

# Add all variable names from a let binding list into the lexical shadow map during call collection.
def xan_bind_let_names(bs, bnd):
    if (bs is None):
        return bnd
    else:
        return xan_bind_let_names(tail(bs), map_put(bnd, head(xan_let_lhs_parts(head(head(bs)))), True))

# Collect user function calls inside let/let*/par-let binding RHS expressions.
def xan_collect_calls_binds(bs, fnmap, bnd, seq_p, acc):
    if (bs is None):
        return acc
    else:
        b = head(bs)
        a1 = xan_collect_calls_expr(head(tail(b)), fnmap, bnd, acc)
        nb = (map_put(bnd, head(xan_let_lhs_parts(head(b))), True) if al_truthy(seq_p) else bnd)
        return xan_collect_calls_binds(tail(bs), fnmap, nb, seq_p, a1)

# Collect user function calls across a list of expressions.
def xan_collect_calls_list(xs, fnmap, bnd, acc):
    if (xs is None):
        return acc
    else:
        return xan_collect_calls_list(tail(xs), fnmap, bnd, xan_collect_calls_expr(head(xs), fnmap, bnd, acc))

# Collect user function calls across all cond clause tests and bodies.
def xan_collect_calls_cond(cls, fnmap, bnd, acc):
    if (cls is None):
        return acc
    else:
        return xan_collect_calls_cond(tail(cls), fnmap, bnd, xan_collect_calls_list(head(cls), fnmap, bnd, acc))

# Collect user function calls across all case branch bodies.
def xan_collect_calls_case(cls, fnmap, bnd, acc):
    if (cls is None):
        return acc
    else:
        return xan_collect_calls_case(tail(cls), fnmap, bnd, xan_collect_calls_list(tail(head(cls)), fnmap, bnd, acc))

# Collect user function calls across match :when guards and bodies.
def xan_collect_calls_match(cls, fnmap, bnd, acc):
    if (cls is None):
        return acc
    else:
        sr = xan_split_match_clause(head(cls))
        __th_1 = (xan_collect_calls_expr(al_at(sr, 3), fnmap, bnd, acc) if al_truthy(al_at(sr, 2)) else acc)
        __th_2 = xan_collect_calls_list(al_at(sr, 4), fnmap, bnd, __th_1)
        return xan_collect_calls_match(tail(cls), fnmap, bnd, __th_2)

# Deduplicate a list of callee symbols while preserving order.
def xan_dedup_syms(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    elif (head(xs) in seen):
        return xan_dedup_syms(tail(xs), seen, acc)
    else:
        return xan_dedup_syms(tail(xs), map_put(seen, head(xs), True), cons(head(xs), acc))

# The purity audit already rejected calls from pure functions into effectful
# functions. Verification also skips effectful bodies, so their edges cannot
# affect pure recursion or contract checks.
def xan_build_cg(defuns, fnmap, cg):
    if (defuns is None):
        return cg
    else:
        d = head(defuns)
        if al_eq(al_at(d, 4), sym("effect")):
            return xan_build_cg(tail(defuns), fnmap, cg)
        else:
            nm = al_at(d, 0)
            bnd = xan_mod_bind_syms(al_at(d, 1), {})
            reqs = al_at(d, 6)
            ens = al_at(d, 7)
            decs = al_at(d, 8)
            c0 = xan_collect_calls_list(al_at(d, 9), fnmap, bnd, None)
            c1 = (c0 if (reqs is None) else xan_collect_calls_list(reqs, fnmap, bnd, c0))
            c2 = (
                c1
                if (ens is None)
                else xan_collect_calls_list(ens, fnmap, map_put(bnd, sym("result"), True), c1)
            )
            c3 = (c2 if (decs is None) else xan_collect_calls_list(decs, fnmap, bnd, c2))
            cs = (c3 if (tail(c3) is None) else xan_dedup_syms(c3, {}, None))
            return xan_build_cg(tail(defuns), fnmap, (cg if (cs is None) else map_put(cg, nm, cs)))

# Gabow's path-based SCC pass uses an explicit DFS stack with pending
# edge lists and function-name finish markers. The active path holds vertices
# awaiting a component and candidates holds possible component roots.
def xan_cg_trim_roots(candidates, preorder):
    if (cdar(candidates) > preorder):
        return xan_cg_trim_roots(tail(candidates), preorder)
    else:
        return candidates

# Pop an entire multi-node SCC off Gabow's active stack and classify every member as 'mutual.
def xan_cg_close(active, root, seen):
    fn = caar(active)
    rest = tail(active)
    new_seen = map_put(seen, fn, sym("mutual"))
    if al_eq(fn, root):
        return cons(rest, new_seen)
    else:
        return xan_cg_close(rest, root, new_seen)

# Skip Gabow DFS when a function's outgoing edges all point to leaf functions with no outgoing edges.
def xan_cg_nonterminal_edge_p(edges, cg):
    return (
        (True if (head(edges) in cg) else xan_cg_nonterminal_edge_p(tail(edges), cg))
        if (not (edges is None))
        else None
    )

# A positive preorder is live only within this scan. Finished vertices
# remain memoized as 'acyclic, 'self, or 'mutual for subsequent roots.
def xan_cg_scan(stack, cg, seen, active, candidates, preorder):
    if (stack is None):
        return seen
    elif (head(stack) is None):
        return xan_cg_scan(tail(stack), cg, seen, active, candidates, preorder)
    elif symbolp(head(stack)):
        fn = head(stack)
        if (not al_eq(fn, caar(candidates))):
            return xan_cg_scan(tail(stack), cg, seen, active, candidates, preorder)
        elif al_eq(fn, caar(active)):
            return xan_cg_scan(tail(stack), cg, map_put(seen, fn, (sym("self") if al_truthy(member(fn, cg.get(fn))) else sym("acyclic"))), tail(active), tail(candidates), preorder)
        else:
            closed = xan_cg_close(active, fn, seen)
            return xan_cg_scan(tail(stack), cg, tail(closed), head(closed), tail(candidates), preorder)
    else:
        edges = head(stack)
        fn = head(edges)
        rest = cons(tail(edges), tail(stack))
        index = seen.get(fn)
        if numberp(index):
            return xan_cg_scan(rest, cg, seen, active, xan_cg_trim_roots(candidates, index), preorder)
        elif (index is None):
            outgoing = cg.get(fn)
            if (outgoing is None):
                return xan_cg_scan(rest, cg, seen, active, candidates, preorder)
            else:
                entry = cons(fn, preorder)
                return xan_cg_scan(cons(outgoing, cons(fn, rest)), cg, map_put(seen, fn, preorder), cons(entry, active), cons(entry, candidates), al_wrap((preorder + 1)))
        else:
            return xan_cg_scan(rest, cg, seen, active, candidates, preorder)

# Launch Gabow's path-based SCC scan from one unvisited call-graph root function.
def xan_cg_scan_root(fn, outgoing, cg, seen):
    if (not al_truthy(xan_cg_nonterminal_edge_p(outgoing, cg))):
        return seen
    else:
        entry = cons(fn, 1)
        return xan_cg_scan([outgoing, fn], cg, map_put(seen, fn, 1), [entry], [entry], 2)

# Valid typed signatures always have a return annotation. Untyped functions
# are classified on demand when verification reaches them in source order.
def xan_cg_scan_typed(defuns, cg, seen):
    if (defuns is None):
        return seen
    else:
        d = head(defuns)
        fn = al_at(d, 0)
        next = (
            seen
            if (al_eq(al_at(d, 4), sym("effect")) or (al_at(d, 3) is None) or (fn in seen))
            else xan_cg_scan_root(fn, cg.get(fn), cg, seen)
        )
        return xan_cg_scan_typed(tail(defuns), cg, next)

# Construct a constant linear inequality k <= 0 with empty variable terms.
def xan_lin_const(k):
    return cons(k, None)

# Construct the unit linear expression 1 * x_v <= 0.
def xan_lin_var(v):
    return cons(0, [cons(v, 1)])

# Construct the single-term linear expression c * x_v <= 0 (or 0 <= 0 when c = 0).
def xan_lin_var_c(v, c):
    if al_num_eq(c, 0):
        return cons(0, None)
    else:
        return cons(0, [cons(v, c)])

# Scale every sparse (var . coeff) term by an exact BigInt weight, dropping zeroed terms.
def xan_lin_scale_coeffs(cs, w, acc):
    if (cs is None):
        return reverse(acc)
    else:
        p = head(cs)
        nc = (tail(p) * w)
        if al_num_eq(nc, 0):
            return xan_lin_scale_coeffs(tail(cs), w, acc)
        else:
            return xan_lin_scale_coeffs(tail(cs), w, cons(cons(head(p), nc), acc))

# Multiply a canonical linear inequality by an exact BigInt scalar, sharing it for unit weight.
def xan_lin_scale(lin, w):
    if al_num_eq(w, 0):
        return cons(0, None)
    elif al_eq(w, 1):
        return lin
    else:
        return cons((head(lin) * w), xan_lin_scale_coeffs(tail(lin), w, None))

# Merge two ascending sparse variable-coefficient lists by exact BigInt addition, cancelling zeroes.
def xan_lin_merge_coeffs(a, b, acc):
    if (a is None):
        return xan_rev_append(acc, b)
    elif (b is None):
        return xan_rev_append(acc, a)
    else:
        pa = head(a)
        pb = head(b)
        va = head(pa)
        vb = head(pb)
        if (va < vb):
            return xan_lin_merge_coeffs(tail(a), b, cons(pa, acc))
        elif (va > vb):
            return xan_lin_merge_coeffs(a, tail(b), cons(pb, acc))
        else:
            sc = (tail(pa) + tail(pb))
            if al_num_eq(sc, 0):
                return xan_lin_merge_coeffs(tail(a), tail(b), acc)
            else:
                return xan_lin_merge_coeffs(tail(a), tail(b), cons(cons(va, sc), acc))

# Add two canonical linear inequalities using exact BigInt arithmetic.
def xan_lin_add(l1, l2):
    return cons((head(l1) + head(l2)), xan_lin_merge_coeffs(tail(l1), tail(l2), None))

# Negate ordered exact nonzero coefficients, sharing the last result cell with the final list.
def xan_lin_neg_coeffs(cs, acc):
    if (cs is None):
        return reverse(acc)
    else:
        p = head(cs)
        neg = cons(head(p), (0 - tail(p)))
        rem = tail(cs)
        if (rem is None):
            return xan_rev_append(acc, [neg])
        else:
            return xan_lin_neg_coeffs(rem, cons(neg, acc))

# Negate a canonical linear form directly: exact negation cannot introduce zero coefficients.
def xan_lin_neg(l):
    return cons((0 - head(l)), xan_lin_neg_coeffs(tail(l), None))

# Subtract two canonical linear forms (l1 - l2) in exact BigInt arithmetic.
def xan_lin_sub(l1, l2):
    return xan_lin_add(l1, xan_lin_neg(l2))

# Return true if a canonical linear inequality is a constant contradiction (c0 <= 0 with c0 > 0).
def xan_lin_is_contra_p(l):
    return (al_bool((tail(l) is None)) and al_bool((head(l) > 0)))

# Return true if a canonical linear inequality is a trivial tautology (c0 <= 0 with c0 <= 0).
def xan_lin_is_taut_p(l):
    return (al_bool((tail(l) is None)) and al_bool((head(l) <= 0)))

# Look up the exact BigInt coefficient of a variable in an ascending sparse coefficient list.
def xan_lin_coeff(cs, v):
    if (cs is None):
        return 0
    else:
        p = head(cs)
        if al_num_eq(head(p), v):
            return tail(p)
        elif (head(p) > v):
            return 0
        else:
            return xan_lin_coeff(tail(cs), v)

# Return the gcd across sparse coefficients, stopping at a unit coefficient.
def xan_lin_coeffs_gcd(cs, g):
    if (cs is None):
        return g
    else:
        c = tail(head(cs))
        if (al_eq(c, 1) or al_eq(c, -1)):
            return 1
        else:
            ng = xan_gcd(g, c)
            if al_num_eq(ng, 1):
                return 1
            else:
                return xan_lin_coeffs_gcd(tail(cs), ng)

# Verify that a positive divisor d evenly divides every variable coefficient of a linear form.
def xan_lin_all_div_p(cs, d):
    if (cs is None):
        return True
    elif al_num_eq((tail(head(cs)) % d), 0):
        return xan_lin_all_div_p(tail(cs), d)
    else:
        return None

# Divide every variable coefficient by an exact common divisor d.
def xan_lin_div_coeffs(cs, d, acc):
    if (cs is None):
        return reverse(acc)
    else:
        p = head(cs)
        return xan_lin_div_coeffs(tail(cs), d, cons(cons(head(p), al_div(tail(p), d)), acc))

# Exact CG integer division cut: requires d > 0 and d | c_i for all i
def xan_lin_cg_div(l, d):
    if ((d <= 0) or (not al_truthy(xan_lin_all_div_p(tail(l), d)))):
        return None
    else:
        return cons(xan_ceil_div(head(l), d), xan_lin_div_coeffs(tail(l), d, None))

# Check structural validity of linear form against terms table (all vars must be int terms)
# Look up the semantic kind of a term ID in the terms table (mul/fdiv/fmod are always 'int).
def xan_term_kind(v, terms):
    if ((not numberp(v)) or (not (v in terms))):
        return None
    else:
        d = terms.get(v)
        tag = al_at(d, 0)
        if (al_eq(tag, sym("mul")) or
            al_eq(tag, sym("fdiv-c")) or
            al_eq(tag, sym("fmod-c")) or
            al_eq(tag, sym("fdiv")) or
            al_eq(tag, sym("fmod"))):
            return sym("int")
        elif al_eq(tag, sym("var")):
            return al_at(d, 2)
        elif al_eq(tag, sym("app")):
            return al_at(d, 3)
        else:
            return None

# Return true if a term ID denotes an integer-typed symbolic term.
def xan_term_is_int_p(v, terms):
    return al_eq(xan_term_kind(v, terms), sym("int"))

# Kernel check verifying sparse coefficients are strictly ascending, non-zero, and reference int terms.
def xan_lin_valid_coeffs_p(cs, prev, terms):
    if (cs is None):
        return True
    elif (not pairp(cs)):
        return None
    else:
        p = head(cs)
        if (not (pairp(p) and
            numberp(head(p)) and
            numberp(tail(p)) and
            (not al_num_eq(tail(p), 0)) and
            ((prev is None) or (prev < head(p))) and
            al_truthy(xan_term_is_int_p(head(p), terms)))):
            return None
        else:
            return xan_lin_valid_coeffs_p(tail(cs), head(p), terms)

# Kernel check verifying a linear inequality is canonically well-formed over integer terms.
def xan_lin_valid_p(l, terms):
    return (
        (xan_lin_valid_coeffs_p(tail(l), None, terms) if numberp(head(l)) else None)
        if pairp(l)
        else None
    )

# Pure lexicographic order on sparse monomials (guarantees multiplicative monotonicity over Z[x]).
def xan_mono_cmp(m1, m2):
    if ((m1 is None) and (m2 is None)):
        return 0
    elif (m1 is None):
        return -1
    elif (m2 is None):
        return 1
    else:
        p1 = head(m1)
        p2 = head(m2)
        v1 = head(p1)
        v2 = head(p2)
        e1 = tail(p1)
        e2 = tail(p2)
        if (v1 < v2):
            return 1
        elif (v1 > v2):
            return -1
        elif (e1 < e2):
            return -1
        elif (e1 > e2):
            return 1
        else:
            return xan_mono_cmp(tail(m1), tail(m2))

# Multiply two canonical sparse monomials by adding exponents of shared variables.
def xan_mono_mul(m1, m2, acc):
    if (m1 is None):
        return xan_rev_append(acc, m2)
    elif (m2 is None):
        return xan_rev_append(acc, m1)
    else:
        p1 = head(m1)
        p2 = head(m2)
        v1 = head(p1)
        v2 = head(p2)
        if (v1 < v2):
            return xan_mono_mul(tail(m1), m2, cons(p1, acc))
        elif (v1 > v2):
            return xan_mono_mul(m1, tail(m2), cons(p2, acc))
        else:
            return xan_mono_mul(tail(m1), tail(m2), cons(cons(v1, (tail(p1) + tail(p2))), acc))

# Construct a constant multivariate integer polynomial (nil for 0).
def xan_poly_const(k):
    if al_num_eq(k, 0):
        return None
    else:
        return [cons(None, k)]

# Construct a single-variable linear polynomial x_v over Z.
def xan_poly_var(v):
    return [cons([cons(v, 1)], 1)]

# Add two canonical lex-sorted multivariate polynomials over Z, cancelling zero terms.
def xan_poly_add(p1, p2, acc):
    if (p1 is None):
        return xan_rev_append(acc, p2)
    elif (p2 is None):
        return xan_rev_append(acc, p1)
    else:
        t1 = head(p1)
        t2 = head(p2)
        c = xan_mono_cmp(head(t1), head(t2))
        if (c < 0):
            return xan_poly_add(tail(p1), p2, cons(t1, acc))
        elif (c > 0):
            return xan_poly_add(p1, tail(p2), cons(t2, acc))
        else:
            sc = (tail(t1) + tail(t2))
            if al_num_eq(sc, 0):
                return xan_poly_add(tail(p1), tail(p2), acc)
            else:
                return xan_poly_add(tail(p1), tail(p2), cons(cons(head(t1), sc), acc))

# Multiply every term of a multivariate polynomial by an exact BigInt scalar.
def xan_poly_scale(p, k, acc):
    if (al_num_eq(k, 0) or (p is None)):
        return reverse(acc)
    else:
        t0 = head(p)
        return xan_poly_scale(tail(p), k, cons(cons(head(t0), (tail(t0) * k)), acc))

# Negate a multivariate integer polynomial.
def xan_poly_neg(p):
    return xan_poly_scale(p, -1, None)

# Subtract two multivariate integer polynomials (p1 - p2).
def xan_poly_sub(p1, p2):
    return xan_poly_add(p1, xan_poly_neg(p2), None)

# Multiply a polynomial by a single (monomial, coefficient) term while preserving lex order.
def xan_poly_mul_term(m, k, p, acc):
    if (p is None):
        return reverse(acc)
    else:
        t0 = head(p)
        return xan_poly_mul_term(m, k, tail(p), cons(cons(xan_mono_mul(m, head(t0), None), (k * tail(t0))), acc))

# Accumulate partial term products for multivariate polynomial multiplication.
def xan_poly_mul_loop(p1, p2, acc):
    if (p1 is None):
        return acc
    else:
        t0 = head(p1)
        prod = xan_poly_mul_term(head(t0), tail(t0), p2, None)
        return xan_poly_mul_loop(tail(p1), p2, xan_poly_add(acc, prod, None))

# Multiply two canonical multivariate integer polynomials over Z.
def xan_poly_mul(p1, p2):
    if ((p1 is None) or (p2 is None)):
        return None
    else:
        return xan_poly_mul_loop(p1, p2, None)

# Standalone Kernel Check for Pure Ring Polynomial Laws (law / bidi-law / verify-theorem)
# Kernel check ensuring a polynomial law variable or let binder is a non-reserved symbol.
def xan_k_poly_valid_binder_p(s):
    return (
        symbolp(s) and
        (
            al_bool((not (s is None))) and
            (al_bool((not al_eq(s, True))) and al_bool((not al_truthy(xan_reserved_op_p(s)))))
        )
    )

# Kernel ring evaluator compiling a pure (+, -, *, let, let*, progn) AST into a canonical polynomial over Z.
def xan_k_poly_of_ast(expr, env):
    if numberp(expr):
        return cons(True, xan_poly_const(expr))
    elif symbolp(expr):
        if ((not (expr is None)) and (not al_eq(expr, True)) and (expr in env)):
            return cons(True, env.get(expr))
        else:
            return cons(None, "unbound variable in polynomial law")
    elif (pairp(expr) and al_truthy(xan_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        n = xan_proper_list_len(args)
        if (hd in env):
            return xan_err_cat("local variable cannot be called in polynomial law: ", str(hd))
        elif al_eq(hd, sym("+")):
            if (n < 2):
                return cons(None, "bad + arity")
            else:
                return xan_k_poly_fold_add(args, env, None)
        elif al_eq(hd, sym("*")):
            if (n < 2):
                return cons(None, "bad * arity")
            else:
                return xan_k_poly_fold_mul(args, env, xan_poly_const(1))
        elif al_eq(hd, sym("-")):
            if al_num_eq(n, 1):
                return xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), cons(True, xan_poly_neg(r)))
            elif (n >= 2):
                return xan_let_ok((r0(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_sub(tail(args), env, r0))
            else:
                return cons(None, "bad - arity")
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))):
            if ((n < 2) or (not al_truthy(xan_proper_list_p(head(args))))):
                return cons(None, "malformed let in law")
            else:
                return xan_let_ok((br(xan_k_poly_eval_par_binds(head(args), env, env, {})))(), xan_k_poly_progn(tail(args), br))
        elif al_eq(hd, sym("let*")):
            if ((n < 2) or (not al_truthy(xan_proper_list_p(head(args))))):
                return cons(None, "malformed let* in law")
            else:
                return xan_let_ok((br(xan_k_poly_eval_seq_binds(head(args), env)))(), xan_k_poly_progn(tail(args), br))
        elif (al_eq(hd, sym("progn")) or al_eq(hd, sym("with-arena"))):
            if (args is None):
                return cons(None, "empty progn")
            else:
                return xan_k_poly_progn(args, env)
        else:
            return xan_err_cat("non-polynomial op in law: ", str(hd))
    else:
        return cons(None, "non-polynomial expr in law")

# Fold n-ary addition into a canonical polynomial in the kernel ring checker.
def xan_k_poly_fold_add(args, env, acc):
    if (args is None):
        return cons(True, acc)
    else:
        return xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_add(tail(args), env, xan_poly_add(acc, r, None)))

# Fold n-ary multiplication into a canonical polynomial in the kernel ring checker.
def xan_k_poly_fold_mul(args, env, acc):
    if (args is None):
        return cons(True, acc)
    else:
        return xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_mul(tail(args), env, xan_poly_mul(acc, r)))

# Fold left-associative subtraction into a canonical polynomial in the kernel ring checker.
def xan_k_poly_fold_sub(args, env, acc):
    if (args is None):
        return cons(True, acc)
    else:
        return xan_let_ok((r(xan_k_poly_of_ast(head(args), env)))(), xan_k_poly_fold_sub(tail(args), env, xan_poly_sub(acc, r)))

# Evaluate parallel let/par-let bindings in the kernel ring evaluator while rejecting duplicate binders.
def xan_k_poly_eval_par_binds(bs, eval_env, out_env, seen):
    if (bs is None):
        return cons(True, out_env)
    else:
        b = head(bs)
        if (not (pairp(b) and
            al_num_eq(xan_proper_list_len(b), 2) and
            al_truthy(xan_k_poly_valid_binder_p(head(b))))):
            return cons(None, "bad let binding")
        elif (head(b) in seen):
            return cons(None, "duplicate let binder")
        else:
            return xan_let_ok((vr(xan_k_poly_of_ast(head(tail(b)), eval_env)))(), xan_k_poly_eval_par_binds(tail(bs), eval_env, map_put(out_env, head(b), vr), map_put(seen, head(b), True)))

# Evaluate sequential let* bindings in the kernel ring evaluator.
def xan_k_poly_eval_seq_binds(bs, env):
    if (bs is None):
        return cons(True, env)
    else:
        b = head(bs)
        if (not (pairp(b) and
            al_num_eq(xan_proper_list_len(b), 2) and
            al_truthy(xan_k_poly_valid_binder_p(head(b))))):
            return cons(None, "bad let* binding")
        else:
            return xan_let_ok((vr(xan_k_poly_of_ast(head(tail(b)), env)))(), xan_k_poly_eval_seq_binds(tail(bs), map_put(env, head(b), vr)))

# Evaluate a progn/with-arena sequence in the kernel ring evaluator, checking every expression.
def xan_k_poly_progn(xs, env):
    if (tail(xs) is None):
        return xan_k_poly_of_ast(head(xs), env)
    else:
        return xan_let_ok((r(xan_k_poly_of_ast(head(xs), env)))(), xan_k_poly_progn(tail(xs), env))

# Map distinct law variables to fresh polynomial indeterminate IDs for kernel ring checking.
def xan_k_make_poly_env(vars, idx, env):
    if (vars is None):
        return cons(True, env)
    elif (not pairp(vars)):
        return cons(None, None)
    else:
        v = head(vars)
        if ((not al_truthy(xan_k_poly_valid_binder_p(v))) or (v in env)):
            return cons(None, None)
        else:
            return xan_k_make_poly_env(tail(vars), al_wrap((idx + 1)), map_put(env, v, xan_poly_var(idx)))

# Zero-trust kernel check certifying a ring identity (law/bidi-law/verify-theorem) by canonical polynomial equality.
def xan_k_check_poly_law(vars, lhs, rhs):
    er = xan_k_make_poly_env(vars, 0, {})
    if (head(er) is None):
        return None
    else:
        env = tail(er)
        pl = xan_k_poly_of_ast(lhs, env)
        pr = xan_k_poly_of_ast(rhs, env)
        return (
            (al_equal(tail(pl), tail(pr)) if al_truthy(head(pr)) else None)
            if al_truthy(head(pl))
            else None
        )

# Kernel check for polynomial identity over bank + terms definitions
def xan_k_poly_of_lin_rhs(v, c0, cs, pmap):
    return xan_k_poly_lin_loop(v, cs, pmap, xan_poly_const((0 - c0)))

# Substitute existing polynomial definitions into the remaining terms of a linear equality RHS.
def xan_k_poly_lin_loop(v, cs, pmap, acc):
    if (cs is None):
        return acc
    else:
        p = head(cs)
        u = head(p)
        c = tail(p)
        if al_num_eq(u, v):
            return xan_k_poly_lin_loop(v, tail(cs), pmap, acc)
        else:
            pu = al_map_get_or(pmap, u, xan_poly_var(u))
            term = xan_poly_scale(pu, (0 - c), None)
            return xan_k_poly_lin_loop(v, tail(cs), pmap, xan_poly_add(acc, term, None))

# Zero-trust kernel replayer verifying acyclic lin-def and mul-def polynomial substitutions against the CG bank.
def xan_k_poly_replay_defs(steps, bank, bank_n, terms, pmap):
    if (steps is None):
        return cons(True, pmap)
    else:
        st = head(steps)
        tag = (head(st) if pairp(st) else None)
        if (al_eq(tag, sym("lin-def")) and al_num_eq(xan_proper_list_len(st), 4)):
            v = nth(1, st)
            i1 = nth(2, st)
            i2 = nth(3, st)
            if ((not numberp(v)) or
                (v in pmap) or
                (not al_truthy(xan_term_is_int_p(v, terms))) or
                (not numberp(i1)) or
                (not numberp(i2)) or
                (i1 < 0) or
                (i1 >= bank_n) or
                (i2 < 0) or
                (i2 >= bank_n)):
                return cons(None, None)
            else:
                l1 = bank.get(i1)
                l2 = bank.get(i2)
                s = xan_lin_add(l1, l2)
                if (al_num_eq(head(s), 0) and (tail(s) is None) and al_num_eq(xan_lin_coeff(tail(l1), v), 1)):
                    pv = xan_k_poly_of_lin_rhs(v, head(l1), tail(l1), pmap)
                    return xan_k_poly_replay_defs(tail(steps), bank, bank_n, terms, map_put(pmap, v, pv))
                else:
                    return cons(None, None)
        elif (al_eq(tag, sym("mul-def")) and al_num_eq(xan_proper_list_len(st), 2)):
            v = nth(1, st)
            if ((not numberp(v)) or (v in pmap) or (not (v in terms))):
                return cons(None, None)
            else:
                td = terms.get(v)
                if (not al_eq(al_at(td, 0), sym("mul"))):
                    return cons(None, None)
                else:
                    va = al_at(td, 1)
                    vb = al_at(td, 2)
                    if (al_num_eq(va, v) or
                        al_num_eq(vb, v) or
                        (not al_truthy(xan_term_is_int_p(va, terms))) or
                        (not al_truthy(xan_term_is_int_p(vb, terms)))):
                        return cons(None, None)
                    else:
                        pa = al_map_get_or(pmap, va, xan_poly_var(va))
                        pb = al_map_get_or(pmap, vb, xan_poly_var(vb))
                        pv = xan_poly_mul(pa, pb)
                        return xan_k_poly_replay_defs(tail(steps), bank, bank_n, terms, map_put(pmap, v, pv))
        else:
            return cons(None, None)

# Zero-trust kernel check proving v1 = v2 via replayed linear and multiplicative polynomial definitions.
def xan_k_check_poly_def_eq(bank, bank_n, terms, v1, v2, def_steps):
    if ((not al_truthy(xan_term_is_int_p(v1, terms))) or
        (not al_truthy(xan_term_is_int_p(v2, terms))) or
        (not al_truthy(xan_proper_list_p(def_steps)))):
        return None
    else:
        r = xan_k_poly_replay_defs(def_steps, bank, bank_n, terms, {})
        if (head(r) is None):
            return None
        else:
            pmap = tail(r)
            p1 = al_map_get_or(pmap, v1, xan_poly_var(v1))
            p2 = al_map_get_or(pmap, v2, xan_poly_var(v2))
            return al_equal(p1, p2)

# Helper: check if pair (t1 . t2) or (t2 . t1) is in list of pairs (exact BigInt =)
def xan_pair_mem_sym_p(xs, a, b):
    if (xs is None):
        return None
    else:
        p = head(xs)
        if ((al_num_eq(head(p), a) and al_num_eq(tail(p), b)) or
            (al_num_eq(head(p), b) and al_num_eq(tail(p), a))):
            return True
        else:
            return xan_pair_mem_sym_p(tail(xs), a, b)

# Return true for exact integer vector kinds (i64vec, i32vec, u8vec), excluding quantizing f32vec.
def xan_exact_int_vec_kind_p(vt):
    return (al_eq(vt, sym("i64vec")) or (al_eq(vt, sym("i32vec")) or al_eq(vt, sym("u8vec"))))

# Kernel check proving two terms are semantically disjoint (distinct ADT ctors, bool lits, or exact str/sym lits).
def xan_terms_disjoint_p(t1, t2, terms):
    if ((not numberp(t1)) or (not numberp(t2)) or (not (t1 in terms)) or (not (t2 in terms))):
        return None
    else:
        d1 = terms.get(t1)
        d2 = terms.get(t2)
        if (al_eq(al_at(d1, 0), sym("app")) and al_eq(al_at(d2, 0), sym("app"))):
            op1 = al_at(d1, 1)
            op2 = al_at(d2, 1)
            if (pairp(op1) and al_eq(head(op1), sym("ctor")) and pairp(op2) and al_eq(head(op2), sym("ctor"))):
                return al_bool((not al_eq(tail(op1), tail(op2))))
            elif (pairp(op1) and
                al_eq(head(op1), sym("bool-lit")) and
                pairp(op2) and
                al_eq(head(op2), sym("bool-lit"))):
                return al_bool((not al_eq(tail(op1), tail(op2))))
            elif (pairp(op1) and al_eq(head(op1), sym("lit")) and pairp(op2) and al_eq(head(op2), sym("lit"))):
                k1 = al_at(d1, 3)
                k2 = al_at(d2, 3)
                return (
                    (al_eq(k1, sym("str")) or al_eq(k1, sym("sym"))) and
                    (al_eq(k1, k2) and al_bool((not al_equal(tail(op1), tail(op2)))))
                )
            else:
                return None
        else:
            return None

# Kernel Term-Equality Checker (xan-k-check-teq) -- enforces matching term kinds + exact int checks
# Kernel helper verifying pointwise term-equality proofs across argument lists for congruence.
def xan_k_check_teq_list(hyps_le, hyps_teq, terms, pfs, a1, a2, depth):
    if ((pfs is None) and (a1 is None) and (a2 is None)):
        return True
    elif ((not pairp(pfs)) or (not pairp(a1)) or (not pairp(a2))):
        return None
    else:
        return (
            xan_k_check_teq_list(hyps_le, hyps_teq, terms, tail(pfs), tail(a1), tail(a2), depth)
            if al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, head(pfs), head(a1), head(a2), al_wrap((depth + 1))))
            else None
        )

# Zero-trust kernel checker for term-equality proofs (refl, hyp, sym, trans, congr, lia-eq, struct-proj, vec axioms, ctor-inj).
def xan_k_check_teq(hyps_le, hyps_teq, terms, pf, t1, t2, depth):
    if ((depth > 64) or
        (not pairp(pf)) or
        (not al_truthy(xan_proper_list_p(pf))) or
        (not numberp(t1)) or
        (not numberp(t2)) or
        (not (t1 in terms)) or
        (not (t2 in terms)) or
        (not al_equal(xan_term_kind(t1, terms), xan_term_kind(t2, terms)))):
        return None
    else:
        tag = head(pf)
        if al_eq(tag, sym("refl")):
            return al_bool(al_num_eq(t1, t2))
        elif al_eq(tag, sym("hyp")):
            return xan_pair_mem_sym_p(hyps_teq, t1, t2)
        elif (al_eq(tag, sym("sym")) and al_num_eq(xan_proper_list_len(pf), 2)):
            return xan_k_check_teq(hyps_le, hyps_teq, terms, head(tail(pf)), t2, t1, al_wrap((depth + 1)))
        elif (al_eq(tag, sym("trans")) and al_num_eq(xan_proper_list_len(pf), 4)):
            mid = nth(1, pf)
            return (
                (
                    (
                        xan_k_check_teq(hyps_le, hyps_teq, terms, nth(3, pf), mid, t2, al_wrap((depth + 1)))
                        if al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, nth(2, pf), t1, mid, al_wrap((depth + 1))))
                        else None
                    )
                    if (mid in terms)
                    else None
                )
                if numberp(mid)
                else None
            )
        elif (al_eq(tag, sym("congr")) and al_num_eq(xan_proper_list_len(pf), 2)):
            d1 = terms.get(t1)
            d2 = terms.get(t2)
            return (
                (
                    (
                        (
                            xan_k_check_teq_list(hyps_le, hyps_teq, terms, head(tail(pf)), al_at(d1, 2), al_at(d2, 2), depth)
                            if al_truthy(xan_proper_list_p(head(tail(pf))))
                            else None
                        )
                        if al_equal(al_at(d1, 1), al_at(d2, 1))
                        else None
                    )
                    if al_eq(al_at(d2, 0), sym("app"))
                    else None
                )
                if al_eq(al_at(d1, 0), sym("app"))
                else None
            )
        elif (al_eq(tag, sym("lia-eq")) and al_num_eq(xan_proper_list_len(pf), 3)):
            if (not (al_truthy(xan_term_is_int_p(t1, terms)) and al_truthy(xan_term_is_int_p(t2, terms)))):
                return None
            else:
                lt_ineq = xan_lin_add(xan_lin_sub(xan_lin_var(t1), xan_lin_var(t2)), xan_lin_const(1))
                gt_ineq = xan_lin_add(xan_lin_sub(xan_lin_var(t2), xan_lin_var(t1)), xan_lin_const(1))
                return (
                    xan_k_check_refutation(cons(gt_ineq, hyps_le), hyps_teq, None, terms, nth(2, pf), al_wrap((depth + 1)))
                    if al_truthy(xan_k_check_refutation(cons(lt_ineq, hyps_le), hyps_teq, None, terms, nth(1, pf), al_wrap((depth + 1))))
                    else None
                )
        elif (al_eq(tag, sym("struct-proj")) and al_num_eq(xan_proper_list_len(pf), 2)):
            idx = head(tail(pf))
            d1 = terms.get(t1)
            if (not (numberp(idx) and
                (idx >= 0) and
                al_eq(al_at(d1, 0), sym("app")) and
                pairp(al_at(d1, 1)) and
                al_eq(head(al_at(d1, 1)), sym("sget")) and
                al_num_eq(xan_proper_list_len(al_at(d1, 2)), 1))):
                return None
            else:
                op1 = tail(al_at(d1, 1))
                sn1 = head(op1)
                fi1 = tail(op1)
                arg = head(al_at(d1, 2))
                if (not (al_num_eq(fi1, idx) and (arg in terms))):
                    return None
                else:
                    da = terms.get(arg)
                    return (
                        al_eq(al_at(da, 0), sym("app")) and
                        (
                            pairp(al_at(da, 1)) and
                            (
                                al_eq(head(al_at(da, 1)), sym("smake")) and
                                (
                                    al_eq(tail(al_at(da, 1)), sn1) and
                                    (
                                        al_bool((idx < xan_proper_list_len(al_at(da, 2)))) and
                                        al_bool(al_num_eq(nth(idx, al_at(da, 2)), t2))
                                    )
                                )
                            )
                        )
                    )
        elif (al_eq(tag, sym("vec-ref-set-same")) and al_num_eq(xan_proper_list_len(pf), 5)):
            eq_ij = nth(1, pf)
            vlen_id = nth(2, pf)
            cert_ge0 = nth(3, pf)
            cert_lt = nth(4, pf)
            d1 = terms.get(t1)
            if (not (al_eq(al_at(d1, 0), sym("app")) and
                pairp(al_at(d1, 1)) and
                al_eq(head(al_at(d1, 1)), sym("vref")) and
                al_truthy(xan_exact_int_vec_kind_p(tail(al_at(d1, 1)))) and
                al_num_eq(xan_proper_list_len(al_at(d1, 2)), 2))):
                return None
            else:
                vt = tail(al_at(d1, 1))
                vs = nth(0, al_at(d1, 2))
                j = nth(1, al_at(d1, 2))
                if (not ((vs in terms) and
                    (vlen_id in terms) and
                    al_truthy(xan_term_is_int_p(j, terms)) and
                    al_truthy(xan_term_is_int_p(vlen_id, terms)))):
                    return None
                else:
                    ds = terms.get(vs)
                    dl = terms.get(vlen_id)
                    if (not (al_eq(al_at(ds, 0), sym("app")) and
                        pairp(al_at(ds, 1)) and
                        al_eq(head(al_at(ds, 1)), sym("vset")) and
                        al_eq(tail(al_at(ds, 1)), vt) and
                        al_num_eq(xan_proper_list_len(al_at(ds, 2)), 3) and
                        al_eq(al_at(dl, 0), sym("app")) and
                        al_eq(al_at(dl, 1), sym("vlen")) and
                        al_num_eq(xan_proper_list_len(al_at(dl, 2)), 1) and
                        al_num_eq(head(al_at(dl, 2)), nth(0, al_at(ds, 2))))):
                        return None
                    else:
                        i = nth(1, al_at(ds, 2))
                        x = nth(2, al_at(ds, 2))
                        return (
                            (
                                (
                                    (
                                        (
                                            xan_k_check_refutation(cons(xan_lin_sub(xan_lin_var(vlen_id), xan_lin_var(i)), hyps_le), hyps_teq, None, terms, cert_lt, al_wrap((depth + 1)))
                                            if al_truthy(xan_k_check_refutation(cons(xan_lin_add(xan_lin_var(i), xan_lin_const(1)), hyps_le), hyps_teq, None, terms, cert_ge0, al_wrap((depth + 1))))
                                            else None
                                        )
                                        if al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, eq_ij, i, j, al_wrap((depth + 1))))
                                        else None
                                    )
                                    if al_truthy(xan_term_is_int_p(x, terms))
                                    else None
                                )
                                if al_truthy(xan_term_is_int_p(i, terms))
                                else None
                            )
                            if al_num_eq(x, t2)
                            else None
                        )
        elif (al_eq(tag, sym("vec-ref-make")) and al_num_eq(xan_proper_list_len(pf), 3)):
            cert_ge0 = nth(1, pf)
            cert_lt = nth(2, pf)
            d1 = terms.get(t1)
            if (not (al_eq(al_at(d1, 0), sym("app")) and
                pairp(al_at(d1, 1)) and
                al_eq(head(al_at(d1, 1)), sym("vref")) and
                al_truthy(xan_exact_int_vec_kind_p(tail(al_at(d1, 1)))) and
                al_num_eq(xan_proper_list_len(al_at(d1, 2)), 2))):
                return None
            else:
                vt = tail(al_at(d1, 1))
                vm = nth(0, al_at(d1, 2))
                j = nth(1, al_at(d1, 2))
                if (not ((vm in terms) and al_truthy(xan_term_is_int_p(j, terms)))):
                    return None
                else:
                    dm = terms.get(vm)
                    if (not (al_eq(al_at(dm, 0), sym("app")) and
                        pairp(al_at(dm, 1)) and
                        al_eq(head(al_at(dm, 1)), sym("vmake")) and
                        al_eq(tail(al_at(dm, 1)), vt) and
                        al_num_eq(xan_proper_list_len(al_at(dm, 2)), 2))):
                        return None
                    else:
                        n = nth(0, al_at(dm, 2))
                        x = nth(1, al_at(dm, 2))
                        return (
                            (
                                (
                                    (
                                        xan_k_check_refutation(cons(xan_lin_sub(xan_lin_var(n), xan_lin_var(j)), hyps_le), hyps_teq, None, terms, cert_lt, al_wrap((depth + 1)))
                                        if al_truthy(xan_k_check_refutation(cons(xan_lin_add(xan_lin_var(j), xan_lin_const(1)), hyps_le), hyps_teq, None, terms, cert_ge0, al_wrap((depth + 1))))
                                        else None
                                    )
                                    if al_truthy(xan_term_is_int_p(x, terms))
                                    else None
                                )
                                if al_truthy(xan_term_is_int_p(n, terms))
                                else None
                            )
                            if al_num_eq(x, t2)
                            else None
                        )
        elif (al_eq(tag, sym("ctor-inj")) and al_num_eq(xan_proper_list_len(pf), 5)):
            c1 = nth(1, pf)
            c2 = nth(2, pf)
            idx = nth(3, pf)
            eq_c = nth(4, pf)
            if (not (numberp(c1) and
                numberp(c2) and
                (c1 in terms) and
                (c2 in terms) and
                numberp(idx) and
                (idx >= 0))):
                return None
            else:
                d1 = terms.get(c1)
                d2 = terms.get(c2)
                return (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    xan_k_check_teq(hyps_le, hyps_teq, terms, eq_c, c1, c2, al_wrap((depth + 1)))
                                                    if al_num_eq(nth(idx, al_at(d2, 2)), t2)
                                                    else None
                                                )
                                                if al_num_eq(nth(idx, al_at(d1, 2)), t1)
                                                else None
                                            )
                                            if (idx < xan_proper_list_len(al_at(d2, 2)))
                                            else None
                                        )
                                        if (idx < xan_proper_list_len(al_at(d1, 2)))
                                        else None
                                    )
                                    if al_equal(al_at(d1, 1), al_at(d2, 1))
                                    else None
                                )
                                if al_eq(head(al_at(d1, 1)), sym("ctor"))
                                else None
                            )
                            if pairp(al_at(d1, 1))
                            else None
                        )
                        if al_eq(al_at(d2, 0), sym("app"))
                        else None
                    )
                    if al_eq(al_at(d1, 0), sym("app"))
                    else None
                )
        else:
            return None

# Kernel CG Bank Loader & Step Replayer
# Load initial linear inequality hypotheses into the kernel's 0-indexed CG proof bank.
def xan_k_load_bank(hyps, idx, bank):
    if (hyps is None):
        return cons(idx, bank)
    else:
        return xan_k_load_bank(tail(hyps), al_wrap((idx + 1)), map_put(bank, idx, head(hyps)))

# Kernel check computing a strictly positive-weight Farkas linear combination of existing bank inequalities.
def xan_k_eval_comb(wlist, bank, bank_n, acc):
    if (wlist is None):
        return cons(True, acc)
    elif (not pairp(wlist)):
        return cons(None, None)
    else:
        p = head(wlist)
        if (not (pairp(p) and
            numberp(head(p)) and
            numberp(tail(p)) and
            (head(p) >= 0) and
            (head(p) < bank_n) and
            (tail(p) > 0))):
            return cons(None, None)
        else:
            scaled = xan_lin_scale(bank.get(head(p)), tail(p))
            return xan_k_eval_comb(tail(wlist), bank, bank_n, xan_lin_add(acc, scaled))

# Check if inequality is strictly single-variable s*x_v + k <= 0 with s in {1, -1}
def xan_k_extract_unit_bound(lin, expected_v):
    cs = tail(lin)
    if (pairp(cs) and (tail(cs) is None) and al_num_eq(head(head(cs)), expected_v)):
        s = tail(head(cs))
        if (al_num_eq(s, 1) or al_num_eq(s, -1)):
            return cons(s, head(lin))
        else:
            return None
    else:
        return None

# Zero-trust kernel step replayer verifying comb, div, mccormick, mul-const, mul-sq, fdiv/fmod, poly-eq, and teq-le deductions.
def xan_k_replay_cg(steps, bank, bank_n, hyps_le, hyps_teq, terms, depth):
    if (steps is None):
        return cons(True, cons(bank_n, bank))
    elif (not pairp(steps)):
        return cons(None, None)
    else:
        st = head(steps)
        tag = (head(st) if (pairp(st) and al_truthy(xan_proper_list_p(st))) else None)
        if (al_eq(tag, sym("comb")) and
            al_num_eq(xan_proper_list_len(st), 2) and
            pairp(head(tail(st))) and
            al_truthy(xan_proper_list_p(head(tail(st))))):
            cr = xan_k_eval_comb(head(tail(st)), bank, bank_n, xan_lin_const(0))
            if (head(cr) is None):
                return cons(None, None)
            else:
                return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, tail(cr)), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
        elif (al_eq(tag, sym("div")) and al_num_eq(xan_proper_list_len(st), 3)):
            idx = nth(1, st)
            d = nth(2, st)
            if (not (numberp(idx) and numberp(d) and (idx >= 0) and (idx < bank_n) and (d > 0))):
                return cons(None, None)
            else:
                res = xan_lin_cg_div(bank.get(idx), d)
                if (res is None):
                    return cons(None, None)
                else:
                    return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
        elif (al_eq(tag, sym("mccormick")) and al_num_eq(xan_proper_list_len(st), 4)):
            mv = nth(1, st)
            i1 = nth(2, st)
            i2 = nth(3, st)
            if (not (numberp(mv) and
                (mv in terms) and
                numberp(i1) and
                numberp(i2) and
                (i1 >= 0) and
                (i1 < bank_n) and
                (i2 >= 0) and
                (i2 < bank_n))):
                return cons(None, None)
            else:
                td = terms.get(mv)
                if (not al_eq(al_at(td, 0), sym("mul"))):
                    return cons(None, None)
                else:
                    va = al_at(td, 1)
                    vb = al_at(td, 2)
                    if (not (al_truthy(xan_term_is_int_p(va, terms)) and al_truthy(xan_term_is_int_p(vb, terms)))):
                        return cons(None, None)
                    else:
                        b1 = xan_k_extract_unit_bound(bank.get(i1), va)
                        b2 = xan_k_extract_unit_bound(bank.get(i2), vb)
                        if ((b1 is None) or (b2 is None)):
                            return cons(None, None)
                        else:
                            s1 = head(b1)
                            k1 = tail(b1)
                            s2 = head(b2)
                            k2 = tail(b2)
                            l0 = xan_lin_const((0 - (k1 * k2)))
                            l1 = xan_lin_add(l0, xan_lin_var_c(mv, (0 - (s1 * s2))))
                            l2 = xan_lin_add(l1, xan_lin_var_c(va, (0 - (s1 * k2))))
                            l3 = xan_lin_add(l2, xan_lin_var_c(vb, (0 - (s2 * k1))))
                            return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, l3), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
        elif (al_eq(tag, sym("mul-const")) and al_num_eq(xan_proper_list_len(st), 6)):
            mv = nth(1, st)
            wa = nth(2, st)
            i1 = nth(3, st)
            i2 = nth(4, st)
            side = nth(5, st)
            if (not (numberp(mv) and
                (mv in terms) and
                numberp(wa) and
                (al_num_eq(wa, 0) or al_num_eq(wa, 1)) and
                numberp(side) and
                (al_num_eq(side, 1) or al_num_eq(side, -1)) and
                numberp(i1) and
                numberp(i2) and
                (i1 >= 0) and
                (i1 < bank_n) and
                (i2 >= 0) and
                (i2 < bank_n))):
                return cons(None, None)
            else:
                td = terms.get(mv)
                if (not al_eq(al_at(td, 0), sym("mul"))):
                    return cons(None, None)
                else:
                    va = al_at(td, 1)
                    vb = al_at(td, 2)
                    if (not (al_truthy(xan_term_is_int_p(va, terms)) and al_truthy(xan_term_is_int_p(vb, terms)))):
                        return cons(None, None)
                    else:
                        vc = (va if al_num_eq(wa, 0) else vb)
                        vo = (vb if al_num_eq(wa, 0) else va)
                        b1 = xan_k_extract_unit_bound(bank.get(i1), vc)
                        b2 = xan_k_extract_unit_bound(bank.get(i2), vc)
                        if ((not (b1 is None)) and
                            (not (b2 is None)) and
                            al_num_eq(head(b1), 1) and
                            al_num_eq(head(b2), -1) and
                            al_num_eq((tail(b1) + tail(b2)), 0)):
                            c = tail(b2)
                            eq_lin = xan_lin_sub(xan_lin_var(mv), xan_lin_var_c(vo, c))
                            res = (eq_lin if al_num_eq(side, 1) else xan_lin_neg(eq_lin))
                            return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                        else:
                            return cons(None, None)
        elif (al_eq(tag, sym("mul-sq")) and al_num_eq(xan_proper_list_len(st), 2)):
            mv = nth(1, st)
            if (not (numberp(mv) and (mv in terms))):
                return cons(None, None)
            else:
                td = terms.get(mv)
                if (al_eq(al_at(td, 0), sym("mul")) and
                    al_num_eq(al_at(td, 1), al_at(td, 2)) and
                    al_truthy(xan_term_is_int_p(al_at(td, 1), terms))):
                    return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, xan_lin_var_c(mv, -1)), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
                else:
                    return cons(None, None)
        elif (al_eq(tag, sym("fdiv-c")) and al_num_eq(xan_proper_list_len(st), 3)):
            qv = nth(1, st)
            w = nth(2, st)
            if (not (numberp(qv) and (qv in terms) and numberp(w) and (al_num_eq(w, 1) or al_num_eq(w, 2)))):
                return cons(None, None)
            else:
                td = terms.get(qv)
                if (not al_eq(al_at(td, 0), sym("fdiv-c"))):
                    return cons(None, None)
                else:
                    va = al_at(td, 1)
                    d = al_at(td, 2)
                    if ((not al_truthy(xan_term_is_int_p(va, terms))) or (not numberp(d)) or al_num_eq(d, 0)):
                        return cons(None, None)
                    else:
                        res = ((
                            xan_lin_sub(xan_lin_var_c(qv, d), xan_lin_var(va))
                            if al_num_eq(w, 1)
                            else xan_lin_add(xan_lin_sub(xan_lin_var(va), xan_lin_var_c(qv, d)), xan_lin_const((1 - d)))
                        ) if (d > 0) else (xan_lin_sub(xan_lin_var(va), xan_lin_var_c(qv, d)) if al_num_eq(w, 1) else xan_lin_add(xan_lin_sub(xan_lin_var_c(qv, d), xan_lin_var(va)), xan_lin_const((d + 1)))))
                        return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
        elif (al_eq(tag, sym("fmod-c")) and al_num_eq(xan_proper_list_len(st), 4)):
            rv = nth(1, st)
            qv = nth(2, st)
            w = nth(3, st)
            if (not (numberp(rv) and
                numberp(qv) and
                (rv in terms) and
                (qv in terms) and
                numberp(w) and
                (w >= 1) and
                (w <= 4))):
                return cons(None, None)
            else:
                tr = terms.get(rv)
                tq = terms.get(qv)
                if (not (al_eq(al_at(tr, 0), sym("fmod-c")) and
                    al_eq(al_at(tq, 0), sym("fdiv-c")) and
                    al_num_eq(al_at(tr, 1), al_at(tq, 1)) and
                    al_truthy(xan_term_is_int_p(al_at(tr, 1), terms)) and
                    numberp(al_at(tr, 2)) and
                    numberp(al_at(tq, 2)) and
                    al_num_eq(al_at(tr, 2), al_at(tq, 2)) and
                    (not al_num_eq(al_at(tr, 2), 0)))):
                    return cons(None, None)
                else:
                    va = al_at(tr, 1)
                    d = al_at(tr, 2)
                    res = (xan_lin_add(xan_lin_sub(xan_lin_var(rv), xan_lin_var(va)), xan_lin_var_c(qv, d)) if al_num_eq(w, 1) else (xan_lin_sub(xan_lin_sub(xan_lin_var(va), xan_lin_var(rv)), xan_lin_var_c(qv, d)) if al_num_eq(w, 2) else ((xan_lin_var_c(rv, -1) if (d > 0) else xan_lin_var(rv)) if al_num_eq(w, 3) else (
                        xan_lin_add(xan_lin_var(rv), xan_lin_const((1 - d)))
                        if (d > 0)
                        else xan_lin_add(xan_lin_var_c(rv, -1), xan_lin_const((d + 1)))
                    ))))
                    return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
        elif (al_eq(tag, sym("fdiv-var")) and al_num_eq(xan_proper_list_len(st), 6)):
            qv = nth(1, st)
            rv = nth(2, st)
            pv = nth(3, st)
            isign = nth(4, st)
            w = nth(5, st)
            if (not (numberp(qv) and
                numberp(rv) and
                numberp(pv) and
                (qv in terms) and
                (rv in terms) and
                (pv in terms) and
                numberp(isign) and
                (isign >= 0) and
                (isign < bank_n) and
                numberp(w) and
                (w >= 1) and
                (w <= 4))):
                return cons(None, None)
            else:
                tq = terms.get(qv)
                tr = terms.get(rv)
                tp = terms.get(pv)
                if (not (al_eq(al_at(tq, 0), sym("fdiv")) and
                    al_eq(al_at(tr, 0), sym("fmod")) and
                    al_eq(al_at(tp, 0), sym("mul")) and
                    al_num_eq(al_at(tq, 1), al_at(tr, 1)) and
                    al_num_eq(al_at(tq, 2), al_at(tr, 2)) and
                    al_num_eq(al_at(tp, 1), qv) and
                    al_num_eq(al_at(tp, 2), al_at(tq, 2)) and
                    al_truthy(xan_term_is_int_p(al_at(tq, 1), terms)) and
                    al_truthy(xan_term_is_int_p(al_at(tq, 2), terms)))):
                    return cons(None, None)
                else:
                    va = al_at(tq, 1)
                    vd = al_at(tq, 2)
                    sb = xan_k_extract_unit_bound(bank.get(isign), vd)
                    is_pos = (
                        al_bool((not (sb is None))) and
                        (al_bool(al_num_eq(head(sb), -1)) and al_bool((tail(sb) >= 1)))
                    )
                    is_neg = (al_bool((not (sb is None))) and (al_bool(al_num_eq(head(sb), 1)) and al_bool((tail(sb) >= 1))))
                    if (not (al_truthy(is_pos) or al_truthy(is_neg))):
                        return cons(None, None)
                    else:
                        res = (xan_lin_sub(xan_lin_add(xan_lin_var(pv), xan_lin_var(rv)), xan_lin_var(va)) if al_num_eq(w, 1) else (xan_lin_sub(xan_lin_var(va), xan_lin_add(xan_lin_var(pv), xan_lin_var(rv))) if al_num_eq(w, 2) else ((xan_lin_var_c(rv, -1) if al_truthy(is_pos) else xan_lin_var(rv)) if al_num_eq(w, 3) else (
                            xan_lin_add(xan_lin_sub(xan_lin_var(rv), xan_lin_var(vd)), xan_lin_const(1))
                            if al_truthy(is_pos)
                            else xan_lin_add(xan_lin_sub(xan_lin_var(vd), xan_lin_var(rv)), xan_lin_const(1))
                        ))))
                        return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
        elif (al_eq(tag, sym("poly-eq")) and al_num_eq(xan_proper_list_len(st), 5)):
            v1 = nth(1, st)
            v2 = nth(2, st)
            dsteps = nth(3, st)
            side = nth(4, st)
            if (numberp(side) and
                (al_num_eq(side, 1) or al_num_eq(side, -1)) and
                al_truthy(xan_proper_list_p(dsteps)) and
                al_truthy(xan_k_check_poly_def_eq(bank, bank_n, terms, v1, v2, dsteps))):
                res = (
                    xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2))
                    if al_num_eq(side, 1)
                    else xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1))
                )
                return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
            else:
                return cons(None, None)
        elif (al_eq(tag, sym("teq-le")) and al_num_eq(xan_proper_list_len(st), 5)):
            v1 = nth(1, st)
            v2 = nth(2, st)
            epf = nth(3, st)
            side = nth(4, st)
            if (numberp(side) and
                (al_num_eq(side, 1) or al_num_eq(side, -1)) and
                al_truthy(xan_term_is_int_p(v1, terms)) and
                al_truthy(xan_term_is_int_p(v2, terms)) and
                al_truthy(xan_k_check_teq(hyps_le, hyps_teq, terms, epf, v1, v2, al_wrap((depth + 1))))):
                res = (
                    xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2))
                    if al_num_eq(side, 1)
                    else xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1))
                )
                return xan_k_replay_cg(tail(steps), map_put(bank, bank_n, res), al_wrap((bank_n + 1)), hyps_le, hyps_teq, terms, depth)
            else:
                return cons(None, None)
        else:
            return cons(None, None)

# Main Zero-Trust Proof Kernel Entrypoint
def xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cert, depth):
    if ((depth > 64) or (not pairp(cert)) or (not al_truthy(xan_proper_list_p(cert)))):
        return None
    else:
        tag = head(cert)
        if (al_eq(tag, sym("cg")) and al_num_eq(xan_proper_list_len(cert), 3)):
            steps = nth(1, cert)
            cidx = nth(2, cert)
            if (not al_truthy(xan_proper_list_p(steps))):
                return None
            else:
                loaded = xan_k_load_bank(hyps_le, 0, {})
                rr = xan_k_replay_cg(steps, tail(loaded), head(loaded), hyps_le, hyps_teq, terms, depth)
                if (head(rr) is None):
                    return None
                else:
                    bn = head(tail(rr))
                    bk = tail(tail(rr))
                    return (
                        ((xan_lin_is_contra_p(bk.get(cidx)) if (cidx < bn) else None) if (cidx >= 0) else None)
                        if numberp(cidx)
                        else None
                    )
        elif (al_eq(tag, sym("split")) and al_num_eq(xan_proper_list_len(cert), 5)):
            lexpr = nth(1, cert)
            k = nth(2, cert)
            lcert = nth(3, cert)
            rcert = nth(4, cert)
            if (not (al_truthy(xan_lin_valid_p(lexpr, terms)) and numberp(k))):
                return None
            else:
                left_le = xan_lin_add(lexpr, xan_lin_const((0 - k)))
                right_le = xan_lin_add(xan_lin_neg(lexpr), xan_lin_const((k + 1)))
                return (
                    xan_k_check_refutation(cons(right_le, hyps_le), hyps_teq, hyps_tne, terms, rcert, al_wrap((depth + 1)))
                    if al_truthy(xan_k_check_refutation(cons(left_le, hyps_le), hyps_teq, hyps_tne, terms, lcert, al_wrap((depth + 1))))
                    else None
                )
        elif (al_eq(tag, sym("teq-contra")) and al_num_eq(xan_proper_list_len(cert), 4)):
            t1 = nth(1, cert)
            t2 = nth(2, cert)
            epf = nth(3, cert)
            return (
                (
                    (
                        xan_k_check_teq(hyps_le, hyps_teq, terms, epf, t1, t2, al_wrap((depth + 1)))
                        if al_truthy(xan_pair_mem_sym_p(hyps_tne, t1, t2))
                        else None
                    )
                    if numberp(t2)
                    else None
                )
                if numberp(t1)
                else None
            )
        elif (al_eq(tag, sym("ctor-disjoint")) and al_num_eq(xan_proper_list_len(cert), 4)):
            t1 = nth(1, cert)
            t2 = nth(2, cert)
            epf = nth(3, cert)
            return (
                (
                    (
                        xan_k_check_teq(hyps_le, hyps_teq, terms, epf, t1, t2, al_wrap((depth + 1)))
                        if al_truthy(xan_terms_disjoint_p(t1, t2, terms))
                        else None
                    )
                    if numberp(t2)
                    else None
                )
                if numberp(t1)
                else None
            )
        else:
            return None

# Append a directed equality-proof edge to one node's adjacency list in the CC proof graph.
def xan_s_adj_add_one(adj, a, b, pf):
    return map_put(adj, a, cons(cons(b, pf), adj.get(a)))

# Insert a bidirectional equality proof edge (forward and sym) into the CC proof graph.
def xan_s_adj_add(adj, a, b, pf):
    if al_num_eq(a, b):
        return adj
    else:
        return xan_s_adj_add_one(xan_s_adj_add_one(adj, a, b, pf), b, a, [sym("sym"), pf])

# Seed the congruence-closure proof graph with all path term-equality hypotheses.
def xan_s_cc_init_hyps(hyps_teq, adj):
    if (hyps_teq is None):
        return adj
    else:
        p = head(hyps_teq)
        return xan_s_cc_init_hyps(tail(hyps_teq), xan_s_adj_add(adj, head(p), tail(p), [sym("hyp")]))

# O(1) amortized two-stack BFS shortest path from src to dst in adj -> proof or nil
def xan_s_cc_bfs_step(edges, cur: int, pf, qfront, qback, dst: int, adj, visited: XanIntUSet):
    if (not (edges is None)):
        e = head(edges)
        nxt = head(e)
        epf = tail(e)
        if (nxt in visited):
            return xan_s_cc_bfs_step(tail(edges), cur, pf, qfront, qback, dst, adj, visited)
        else:
            npf = (epf if al_eq(head(pf), sym("refl")) else [sym("trans"), cur, pf, epf])
            if al_num_eq(nxt, dst):
                return npf
            else:
                return xan_s_cc_bfs_step(tail(edges), cur, pf, qfront, cons(cons(nxt, npf), qback), dst, adj, map_put(visited, nxt, True))
    elif (not (qfront is None)):
        item = head(qfront)
        ncur = head(item)
        npf = tail(item)
        if al_num_eq(ncur, dst):
            return npf
        else:
            return xan_s_cc_bfs_step(adj.get(ncur), ncur, npf, tail(qfront), qback, dst, adj, visited)
    elif (not (qback is None)):
        nf = reverse(qback)
        item = head(nf)
        ncur = head(item)
        npf = tail(item)
        if al_num_eq(ncur, dst):
            return npf
        else:
            return xan_s_cc_bfs_step(adj.get(ncur), ncur, npf, tail(nf), None, dst, adj, visited)
    else:
        return None

# Query the CC proof graph for a shortest certified term-equality proof between two term IDs.
def xan_s_cc_find_proof(adj, src, dst):
    if al_num_eq(src, dst):
        return [sym("refl"), src]
    elif (al_num_eq(al_len(adj), 0) or (adj.get(src) is None) or (adj.get(dst) is None)):
        return None
    else:
        v0: XanIntUSet = map_put({}, src, True)
        return xan_s_cc_bfs_step(adj.get(src), src, [sym("refl"), src], None, None, dst, adj, v0)

# Add struct-proj edges directly from terms table
def xan_s_cc_add_struct_projs(tids, terms, adj):
    if (tids is None):
        return adj
    else:
        tid = head(tids)
        td = terms.get(tid)
        if (al_eq(al_at(td, 0), sym("app")) and
            pairp(al_at(td, 1)) and
            al_eq(head(al_at(td, 1)), sym("sget")) and
            al_num_eq(xan_proper_list_len(al_at(td, 2)), 1)):
            op = tail(al_at(td, 1))
            sn = head(op)
            fi = tail(op)
            arg = head(al_at(td, 2))
            if (arg in terms):
                da = terms.get(arg)
                if (al_eq(al_at(da, 0), sym("app")) and
                    pairp(al_at(da, 1)) and
                    al_eq(head(al_at(da, 1)), sym("smake")) and
                    al_eq(tail(al_at(da, 1)), sn) and
                    (fi < xan_proper_list_len(al_at(da, 2)))):
                    return xan_s_cc_add_struct_projs(tail(tids), terms, xan_s_adj_add(adj, tid, nth(fi, al_at(da, 2)), [sym("struct-proj"), fi]))
                else:
                    return xan_s_cc_add_struct_projs(tail(tids), terms, adj)
            else:
                return xan_s_cc_add_struct_projs(tail(tids), terms, adj)
        else:
            return xan_s_cc_add_struct_projs(tail(tids), terms, adj)

# Group app terms by (op . kind), preserving deterministic first-seen tid order (never merging distinct kinds).
def xan_s_cc_group_apps_loop(tids, terms, acc, op_order):
    if (tids is None):
        return cons(acc, op_order)
    else:
        tid = head(tids)
        td = terms.get(tid)
        if al_eq(al_at(td, 0), sym("app")):
            key = cons(al_at(td, 1), al_at(td, 3))
            old = acc.get(key)
            ord1 = (cons(key, op_order) if (old is None) else op_order)
            return xan_s_cc_group_apps_loop(tail(tids), terms, map_put(acc, key, cons(tid, old)), ord1)
        else:
            return xan_s_cc_group_apps_loop(tail(tids), terms, acc, op_order)

# Keep only operator buckets with at least two application terms since singleton buckets can never form a congruence pair.
def xan_s_cc_multi_buckets(ks, opmap, acc):
    if (ks is None):
        return acc
    else:
        b = opmap.get(head(ks))
        if (pairp(b) and pairp(tail(b))):
            return xan_s_cc_multi_buckets(tail(ks), opmap, cons(reverse(b), acc))
        else:
            return xan_s_cc_multi_buckets(tail(ks), opmap, acc)

# Group application term IDs by operator symbol and discard singletons to accelerate congruence-closure pair scanning.
def xan_s_cc_build_buckets(tids, terms):
    gr = xan_s_cc_group_apps_loop(tids, terms, {}, None)
    return xan_s_cc_multi_buckets(tail(gr), head(gr), None)

# Congruence closure step over app terms
# Collect CC equality proofs for every corresponding pair of arguments to derive a 'congr edge.
def xan_s_cc_args_proofs(a1, a2, adj, acc):
    if ((a1 is None) and (a2 is None)):
        return cons(True, reverse(acc))
    elif ((a1 is None) or (a2 is None)):
        return cons(None, None)
    else:
        p = xan_s_cc_find_proof(adj, head(a1), head(a2))
        if (p is None):
            return cons(None, None)
        else:
            return xan_s_cc_args_proofs(tail(a1), tail(a2), adj, cons(p, acc))

# Propagate ADT constructor injectivity by adding 'ctor-inj proof edges between fields of equal constructor terms.
def xan_s_cc_inj_fields(c1, c2, a1, a2, idx, eq_c, adj, changed):
    if ((a1 is None) or (a2 is None)):
        return cons(adj, changed)
    else:
        u1 = head(a1)
        u2 = head(a2)
        if (xan_s_cc_find_proof(adj, u1, u2) is None):
            return xan_s_cc_inj_fields(c1, c2, tail(a1), tail(a2), al_wrap((idx + 1)), eq_c, xan_s_adj_add(adj, u1, u2, [sym("ctor-inj"), c1, c2, idx, eq_c]), True)
        else:
            return xan_s_cc_inj_fields(c1, c2, tail(a1), tail(a2), al_wrap((idx + 1)), eq_c, adj, changed)

# Check one pair of matching-operator app terms for constructor injectivity or congruence closure.
def xan_s_cc_pair_step(id1, d1, rest, terms, adj, changed):
    if (rest is None):
        return cons(adj, changed)
    else:
        id2 = head(rest)
        d2 = terms.get(id2)
        existing = xan_s_cc_find_proof(adj, id1, id2)
        if (not (existing is None)):
            if (pairp(al_at(d1, 1)) and al_eq(head(al_at(d1, 1)), sym("ctor"))):
                ir = xan_s_cc_inj_fields(id1, id2, al_at(d1, 2), al_at(d2, 2), 0, existing, adj, changed)
                return xan_s_cc_pair_step(id1, d1, tail(rest), terms, head(ir), tail(ir))
            else:
                return xan_s_cc_pair_step(id1, d1, tail(rest), terms, adj, changed)
        else:
            ar = xan_s_cc_args_proofs(al_at(d1, 2), al_at(d2, 2), adj, None)
            if al_truthy(head(ar)):
                return xan_s_cc_pair_step(id1, d1, tail(rest), terms, xan_s_adj_add(adj, id1, id2, [sym("congr"), tail(ar)]), True)
            else:
                return xan_s_cc_pair_step(id1, d1, tail(rest), terms, adj, changed)

# Run one pairwise congruence-discovery pass over a single operator bucket, adding newly justified equality edges to `adj`.
def xan_s_cc_round_bucket(tids, terms, adj, changed):
    if ((tids is None) or (tail(tids) is None)):
        return cons(adj, changed)
    else:
        id1 = head(tids)
        d1 = terms.get(id1)
        pr = xan_s_cc_pair_step(id1, d1, tail(tids), terms, adj, changed)
        return xan_s_cc_round_bucket(tail(tids), terms, head(pr), tail(pr))

# Execute one congruence-closure round across all multi-term operator buckets and report whether any equality was added.
def xan_s_cc_round_buckets(buckets, terms, adj, changed):
    if (buckets is None):
        return cons(adj, changed)
    else:
        br = xan_s_cc_round_bucket(head(buckets), terms, adj, changed)
        return xan_s_cc_round_buckets(tail(buckets), terms, head(br), tail(br))

# Repeat bucketed congruence-closure rounds up to `rounds` iterations until a fixed point is reached.
def xan_s_cc_saturate_buckets(buckets, terms, adj, rounds):
    if ((buckets is None) or (rounds <= 0)):
        return adj
    else:
        r = xan_s_cc_round_buckets(buckets, terms, adj, None)
        if (tail(r) is None):
            return head(r)
        else:
            return xan_s_cc_saturate_buckets(buckets, terms, head(r), al_wrap((rounds - 1)))

# Iterate congruence and injectivity rounds up to a fixed cap until no new proof edges are added.
def xan_s_cc_saturate(tids, terms, adj, rounds):
    return xan_s_cc_saturate_buckets(xan_s_cc_build_buckets(tids, terms), terms, adj, rounds)

# Scan disequality hypotheses for any pair proved equal in CC, emitting a 'teq-contra certificate.
def xan_s_cc_check_tne(hyps_tne, adj):
    if (hyps_tne is None):
        return None
    else:
        p = head(hyps_tne)
        pf = xan_s_cc_find_proof(adj, head(p), tail(p))
        if (not (pf is None)):
            return [sym("teq-contra"), head(p), tail(p), pf]
        else:
            return xan_s_cc_check_tne(tail(hyps_tne), adj)

# Search for a CC equality proof between one term and any later semantically disjoint term.
def xan_s_cc_check_disjoint_inner(id1, rest, terms, adj):
    if (rest is None):
        return None
    else:
        id2 = head(rest)
        if al_truthy(xan_terms_disjoint_p(id1, id2, terms)):
            pf = xan_s_cc_find_proof(adj, id1, id2)
            if (not (pf is None)):
                return [sym("ctor-disjoint"), id1, id2, pf]
            else:
                return xan_s_cc_check_disjoint_inner(id1, tail(rest), terms, adj)
        else:
            return xan_s_cc_check_disjoint_inner(id1, tail(rest), terms, adj)

# Check all pairs in a term list for disjoint-constructor/constant conflicts connected in the congruence graph.
def xan_s_cc_check_disjoint_list(tids, terms, adj):
    if ((tids is None) or (tail(tids) is None)):
        return None
    else:
        r = xan_s_cc_check_disjoint_inner(head(tids), tail(tids), terms, adj)
        if (not (r is None)):
            return r
        else:
            return xan_s_cc_check_disjoint_list(tail(tids), terms, adj)

# Scan all term pairs for a CC equality between distinct constructors/literals, emitting 'ctor-disjoint.
def xan_s_cc_check_disjoint(tids, terms, adj):
    if al_num_eq(al_len(adj), 0):
        return None
    else:
        return xan_s_cc_check_disjoint_list(map_keys(adj), terms, adj)

# Collect connected int pairs from CC to bridge into LIA
def xan_s_cc_collect_int_eqs_inner(id1, rest, terms, adj, acc):
    if (rest is None):
        return acc
    else:
        id2 = head(rest)
        if al_truthy(xan_term_is_int_p(id2, terms)):
            pf = xan_s_cc_find_proof(adj, id1, id2)
            if (not (pf is None)):
                return xan_s_cc_collect_int_eqs_inner(id1, tail(rest), terms, adj, cons([id1, id2, pf], acc))
            else:
                return xan_s_cc_collect_int_eqs_inner(id1, tail(rest), terms, adj, acc)
        else:
            return xan_s_cc_collect_int_eqs_inner(id1, tail(rest), terms, adj, acc)

# Collect integer-typed term pairs made equal by congruence closure for Nelson-Oppen propagation into the LIA solver.
def xan_s_cc_collect_int_eqs_list(tids, terms, adj, acc):
    if ((tids is None) or (tail(tids) is None)):
        return acc
    else:
        id1 = head(tids)
        if al_truthy(xan_term_is_int_p(id1, terms)):
            return xan_s_cc_collect_int_eqs_list(tail(tids), terms, adj, xan_s_cc_collect_int_eqs_inner(id1, tail(tids), terms, adj, acc))
        else:
            return xan_s_cc_collect_int_eqs_list(tail(tids), terms, adj, acc)

# Harvest all CC-proved equalities between integer-typed terms to bridge into the LIA solver.
def xan_s_cc_collect_int_eqs(tids, terms, adj, acc):
    if al_num_eq(al_len(adj), 0):
        return acc
    else:
        return xan_s_cc_collect_int_eqs_list(map_keys(adj), terms, adj, acc)

# Solver state: (vec bank bank-n steps-rev active step-limit)
# Append a derived linear inequality and its kernel-checkable proof step to the solver's CG bank.
def xan_s_emit_step(st, step, lin):
    bank = al_at(st, 0)
    bn = al_at(st, 1)
    srev = al_at(st, 2)
    act = al_at(st, 3)
    lim = al_at(st, 4)
    nbank = map_put(bank, bn, lin)
    return [nbank, al_wrap((bn + 1)), cons(step, srev), cons(cons(bn, lin), act), lim]

# Load inequalities in bank order, or return the first constant contradiction without building its suffix.
# local
def xan_s_load_hyps(hyps: list[Any], idx: int, bank: XanIntAnyUMap, act_rev: list[Any]):
    if (hyps is None):
        return cons(None, [bank, idx, None, reverse(act_rev), 6000])
    else:
        h = head(hyps)
        if al_truthy(xan_lin_is_contra_p(h)):
            return cons(idx, None)
        else:
            return xan_s_load_hyps(tail(hyps), al_wrap((idx + 1)), map_put(bank, idx, h), cons(cons(idx, h), act_rev))

# Inject CC int equalities into CG bank
def xan_s_inject_cc_eqs(eqs, st):
    if (eqs is None):
        return st
    else:
        e = head(eqs)
        v1 = al_at(e, 0)
        v2 = al_at(e, 1)
        pf = al_at(e, 2)
        st1 = xan_s_emit_step(st, [sym("teq-le"), v1, v2, pf, 1], xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2)))
        st2 = xan_s_emit_step(st1, [sym("teq-le"), v1, v2, pf, -1], xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1)))
        return xan_s_inject_cc_eqs(tail(eqs), st2)

# Inject fdiv-c, fmod-c, mul-sq axioms for terms in terms table
# Find the matching constant-divisor 'fdiv-c term ID paired with an 'fmod-c remainder term.
def xan_s_find_fdiv_c_pair(tids, terms, va, d):
    if (tids is None):
        return None
    else:
        tid = head(tids)
        td = terms.get(tid)
        if (al_eq(al_at(td, 0), sym("fdiv-c")) and
            al_num_eq(al_at(td, 1), va) and
            al_num_eq(al_at(td, 2), d)):
            return tid
        else:
            return xan_s_find_fdiv_c_pair(tail(tids), terms, va, d)

# Emit kernel-checkable mul-sq, fdiv-c, and fmod-c defining inequalities for static nonlinear terms.
def xan_s_inject_static_nl(tids, all_tids, terms, st):
    if (tids is None):
        return st
    else:
        tid = head(tids)
        td = terms.get(tid)
        tag = al_at(td, 0)
        if (al_eq(tag, sym("mul")) and al_num_eq(al_at(td, 1), al_at(td, 2))):
            return xan_s_inject_static_nl(tail(tids), all_tids, terms, xan_s_emit_step(st, [sym("mul-sq"), tid], xan_lin_var_c(tid, -1)))
        elif al_eq(tag, sym("fdiv-c")):
            va = al_at(td, 1)
            d = al_at(td, 2)
            if al_num_eq(d, 0):
                return xan_s_inject_static_nl(tail(tids), all_tids, terms, st)
            else:
                l1 = (
                    xan_lin_sub(xan_lin_var_c(tid, d), xan_lin_var(va))
                    if (d > 0)
                    else xan_lin_sub(xan_lin_var(va), xan_lin_var_c(tid, d))
                )
                l2 = (
                    xan_lin_add(xan_lin_sub(xan_lin_var(va), xan_lin_var_c(tid, d)), xan_lin_const((1 - d)))
                    if (d > 0)
                    else xan_lin_add(xan_lin_sub(xan_lin_var_c(tid, d), xan_lin_var(va)), xan_lin_const((d + 1)))
                )
                st1 = xan_s_emit_step(st, [sym("fdiv-c"), tid, 1], l1)
                st2 = xan_s_emit_step(st1, [sym("fdiv-c"), tid, 2], l2)
                return xan_s_inject_static_nl(tail(tids), all_tids, terms, st2)
        elif al_eq(tag, sym("fmod-c")):
            va = al_at(td, 1)
            d = al_at(td, 2)
            qv = (None if al_num_eq(d, 0) else xan_s_find_fdiv_c_pair(all_tids, terms, va, d))
            if (qv is None):
                return xan_s_inject_static_nl(tail(tids), all_tids, terms, st)
            else:
                l1 = xan_lin_add(xan_lin_sub(xan_lin_var(tid), xan_lin_var(va)), xan_lin_var_c(qv, d))
                l2 = xan_lin_sub(xan_lin_sub(xan_lin_var(va), xan_lin_var(tid)), xan_lin_var_c(qv, d))
                l3 = (xan_lin_var_c(tid, -1) if (d > 0) else xan_lin_var(tid))
                l4 = (
                    xan_lin_add(xan_lin_var(tid), xan_lin_const((1 - d)))
                    if (d > 0)
                    else xan_lin_add(xan_lin_var_c(tid, -1), xan_lin_const((d + 1)))
                )
                st1 = xan_s_emit_step(st, [sym("fmod-c"), tid, qv, 1], l1)
                st2 = xan_s_emit_step(st1, [sym("fmod-c"), tid, qv, 2], l2)
                st3 = xan_s_emit_step(st2, [sym("fmod-c"), tid, qv, 3], l3)
                st4 = xan_s_emit_step(st3, [sym("fmod-c"), tid, qv, 4], l4)
                return xan_s_inject_static_nl(tail(tids), all_tids, terms, st4)
        else:
            return xan_s_inject_static_nl(tail(tids), all_tids, terms, st)

# GCD normalize active list & deduplicate/subsume identical coeff vectors (keep max c0)
def xan_s_gcd_norm_loop(act, bank, bn, srev, out_act):
    if (act is None):
        return [None, bank, bn, srev, reverse(out_act)]
    else:
        item = head(act)
        idx = head(item)
        lin = tail(item)
        if al_truthy(xan_lin_is_contra_p(lin)):
            return [idx, bank, bn, srev, out_act]
        elif al_truthy(xan_lin_is_taut_p(lin)):
            return xan_s_gcd_norm_loop(tail(act), bank, bn, srev, out_act)
        else:
            g = xan_lin_coeffs_gcd(tail(lin), 0)
            if (g > 1):
                nlin = xan_lin_cg_div(lin, g)
                if al_truthy(xan_lin_is_contra_p(nlin)):
                    return [bn, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons([sym("div"), idx, g], srev), out_act]
                elif al_truthy(xan_lin_is_taut_p(nlin)):
                    return xan_s_gcd_norm_loop(tail(act), bank, bn, srev, out_act)
                else:
                    return xan_s_gcd_norm_loop(tail(act), map_put(bank, bn, nlin), al_wrap((bn + 1)), cons([sym("div"), idx, g], srev), cons(cons(bn, nlin), out_act))
            else:
                return xan_s_gcd_norm_loop(tail(act), bank, bn, srev, cons(item, out_act))

# Encode a unit singleton direction in one fixnum; other directions retain their exact structural keys.
# Term IDs are nonnegative, so v and -1-v distinguish the two signs without fixnum overflow.
# local
def xan_s_cs_key(cs: list[Any]) -> Any:
    if (pairp(cs) and (tail(cs) is None)):
        p = head(cs)
        v = head(p)
        c = tail(p)
        if al_num_eq(c, 1):
            return v
        elif al_num_eq(c, -1):
            return al_wrap((-1 - v))
        else:
            return cs
    else:
        return cs

# Look up the opposite direction using the fixnum encoding or exact coefficient negation.
# local
def xan_s_cs_opposite_key(key):
    if numberp(key):
        return al_wrap((-1 - key))
    else:
        return xan_lin_neg_coeffs(key, None)

# Deduplicate active inequalities sharing the same coefficient vector, keeping only the tightest constant term.
def xan_s_dedup_active_loop(act: list[Any], best_map: XanAnyUMap, key_order: list[Any]):
    if (act is None):
        return cons(None, xan_s_dedup_collect(key_order, best_map, None))
    else:
        item = head(act)
        lin = tail(item)
        key = xan_s_cs_key(tail(lin))
        opp = best_map.get(xan_s_cs_opposite_key(key))
        if ((not (opp is None)) and ((head(lin) + head(tail(opp))) > 0)):
            return cons(cons(item, opp), None)
        else:
            prev = best_map.get(key)
            if (not (prev is None)):
                if (head(lin) > head(tail(prev))):
                    return xan_s_dedup_active_loop(tail(act), map_put(best_map, key, item), key_order)
                else:
                    return xan_s_dedup_active_loop(tail(act), best_map, key_order)
            else:
                return xan_s_dedup_active_loop(tail(act), map_put(best_map, key, item), cons(key, key_order))

# Materialize the deduplicated active inequality list from the best-per-direction map.
def xan_s_dedup_collect(keys, best_map, acc):
    if (keys is None):
        return acc
    else:
        return xan_s_dedup_collect(tail(keys), best_map, cons(best_map.get(head(keys)), acc))

# Returns (cons contra-idx-or-nil updated-st)
def xan_s_norm_and_dedup(st):
    nr = xan_s_gcd_norm_loop(al_at(st, 3), al_at(st, 0), al_at(st, 1), al_at(st, 2), None)
    if (not (al_at(nr, 0) is None)):
        return cons(al_at(nr, 0), [al_at(nr, 1), al_at(nr, 2), al_at(nr, 3), None, al_at(st, 4)])
    else:
        dr = xan_s_dedup_active_loop(al_at(nr, 4), {}, None)
        if (not (head(dr) is None)):
            pair = head(dr)
            it1 = head(pair)
            it2 = tail(pair)
            bn = al_at(nr, 2)
            c_lin = xan_lin_const((head(tail(it1)) + head(tail(it2))))
            step = [sym("comb"), [cons(head(it1), 1), cons(head(it2), 1)]]
            nbank = map_put(al_at(nr, 1), bn, c_lin)
            return cons(bn, [nbank, al_wrap((bn + 1)), cons(step, al_at(nr, 3)), None, al_at(st, 4)])
        else:
            return cons(None, [al_at(nr, 1), al_at(nr, 2), al_at(nr, 3), tail(dr), al_at(st, 4)])

# Collect tightest unit single-var bounds from active:
# lo-map: v -> (cons k idx) meaning -v + k <= 0 (v >= k)
# hi-map: v -> (cons k idx) meaning  v + k <= 0 (v <= -k)
def xan_s_collect_bounds(act: list[Any], lom: XanIntAnyUMap, him: XanIntAnyUMap):
    if (act is None):
        return cons(lom, him)
    else:
        item = head(act)
        idx = head(item)
        lin = tail(item)
        cs = tail(lin)
        if (pairp(cs) and (tail(cs) is None)):
            v = head(head(cs))
            s = tail(head(cs))
            k = head(lin)
            if al_num_eq(s, -1):
                old = lom.get(v)
                if ((old is None) or (k > head(old))):
                    return xan_s_collect_bounds(tail(act), map_put(lom, v, cons(k, idx)), him)
                else:
                    return xan_s_collect_bounds(tail(act), lom, him)
            elif al_num_eq(s, 1):
                old = him.get(v)
                if ((old is None) or (k > head(old))):
                    return xan_s_collect_bounds(tail(act), lom, map_put(him, v, cons(k, idx)))
                else:
                    return xan_s_collect_bounds(tail(act), lom, him)
            else:
                return xan_s_collect_bounds(tail(act), lom, him)
        else:
            return xan_s_collect_bounds(tail(act), lom, him)

# Emit McCormick + mul-const + fdiv-var steps using discovered bounds
# Emit one McCormick bilinear envelope inequality for a 'mul term from a pair of unit bounds on its factors.
def xan_s_emit_one_mccormick(mv, va, vb, b1, s1, b2, s2, st, done):
    if ((b1 is None) or (b2 is None)):
        return cons(st, done)
    else:
        i1 = tail(b1)
        k1 = head(b1)
        i2 = tail(b2)
        k2 = head(b2)
        dk = ("mc:" + str(mv) + ":" + str(i1) + ":" + str(i2))
        if (dk in done):
            return cons(st, done)
        else:
            l0 = xan_lin_const((0 - (k1 * k2)))
            l1 = xan_lin_add(l0, xan_lin_var_c(mv, (0 - (s1 * s2))))
            l2 = xan_lin_add(l1, xan_lin_var_c(va, (0 - (s1 * k2))))
            l3 = xan_lin_add(l2, xan_lin_var_c(vb, (0 - (s2 * k1))))
            st1 = xan_s_emit_step(st, [sym("mccormick"), mv, i1, i2], l3)
            return cons(st1, map_put(done, dk, True))

# Locate the paired 'fmod remainder and 'mul quotient*divisor terms for a variable-divisor 'fdiv term.
def xan_s_find_fmod_and_mul(tids, terms, va, vd, qv):
    return xan_s_find_fmod_and_mul_loop(tids, terms, va, vd, qv, None, None)

# Scan term descriptors to match 'fmod(a, d) and 'mul(q, d) for a variable floor-division term.
def xan_s_find_fmod_and_mul_loop(tids, terms, va, vd, qv, rv, pv):
    if (tids is None):
        return cons(rv, pv)
    else:
        tid = head(tids)
        td = terms.get(tid)
        tag = al_at(td, 0)
        nrv = (
            tid
            if ((rv is None) and
                al_eq(tag, sym("fmod")) and
                al_num_eq(al_at(td, 1), va) and
                al_num_eq(al_at(td, 2), vd))
            else rv
        )
        npv = (
            tid
            if ((pv is None) and
                al_eq(tag, sym("mul")) and
                al_num_eq(al_at(td, 1), qv) and
                al_num_eq(al_at(td, 2), vd))
            else pv
        )
        return xan_s_find_fmod_and_mul_loop(tail(tids), terms, va, vd, qv, nrv, npv)

# Emit mul-const, McCormick bilinear envelopes, and variable-divisor fdiv-var axioms using discovered unit bounds.
def xan_s_enrich_nl(tids, all_tids, terms, lom, him, st, done):
    if (tids is None):
        return cons(st, done)
    else:
        tid = head(tids)
        td = terms.get(tid)
        tag = al_at(td, 0)
        if al_eq(tag, sym("mul")):
            va = al_at(td, 1)
            vb = al_at(td, 2)
            loa = lom.get(va)
            hia = him.get(va)
            lob = lom.get(vb)
            hib = him.get(vb)
            r0 = (
                (
                    lambda c:
                        (
                            lambda eq_lin:
                                (
                                    lambda s1:
                                        (
                                            lambda s2:
                                                cons(s2, map_put(done, ("mc0:" + str(tid)), True))
                                        )(xan_s_emit_step(s1, [sym("mul-const"), tid, 0, tail(hia), tail(loa), -1], xan_lin_neg(eq_lin)))
                                )(xan_s_emit_step(st, [sym("mul-const"), tid, 0, tail(hia), tail(loa), 1], eq_lin))
                        )(xan_lin_sub(xan_lin_var(tid), xan_lin_var_c(vb, c)))
                )(head(loa))
                if ((not (loa is None)) and
                    (not (hia is None)) and
                    al_num_eq((head(loa) + head(hia)), 0) and
                    (not (("mc0:" + str(tid)) in done)))
                else cons(st, done)
            )
            r1 = (
                (
                    lambda c:
                        (
                            lambda eq_lin:
                                (
                                    lambda s1:
                                        (
                                            lambda s2:
                                                cons(s2, map_put(tail(r0), ("mc1:" + str(tid)), True))
                                        )(xan_s_emit_step(s1, [sym("mul-const"), tid, 1, tail(hib), tail(lob), -1], xan_lin_neg(eq_lin)))
                                )(xan_s_emit_step(head(r0), [sym("mul-const"), tid, 1, tail(hib), tail(lob), 1], eq_lin))
                        )(xan_lin_sub(xan_lin_var(tid), xan_lin_var_c(va, c)))
                )(head(lob))
                if ((not (lob is None)) and
                    (not (hib is None)) and
                    al_num_eq((head(lob) + head(hib)), 0) and
                    (not (("mc1:" + str(tid)) in tail(r0))))
                else r0
            )
            r2 = xan_s_emit_one_mccormick(tid, va, vb, loa, -1, lob, -1, head(r1), tail(r1))
            r3 = xan_s_emit_one_mccormick(tid, va, vb, hia, 1, hib, 1, head(r2), tail(r2))
            r4 = xan_s_emit_one_mccormick(tid, va, vb, loa, -1, hib, 1, head(r3), tail(r3))
            r5 = xan_s_emit_one_mccormick(tid, va, vb, hia, 1, lob, -1, head(r4), tail(r4))
            return xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, head(r5), tail(r5))
        elif al_eq(tag, sym("fdiv")):
            va = al_at(td, 1)
            vd = al_at(td, 2)
            lod = lom.get(vd)
            hid = him.get(vd)
            is_pos = (al_bool((not (lod is None))) and al_bool((head(lod) >= 1)))
            is_neg = (al_bool((not (hid is None))) and al_bool((head(hid) >= 1)))
            dk = ("fdv:" + str(tid))
            if ((al_truthy(is_pos) or al_truthy(is_neg)) and (not (dk in done))):
                rp = xan_s_find_fmod_and_mul(all_tids, terms, va, vd, tid)
                rv = head(rp)
                pv = tail(rp)
                if ((rv is None) or (pv is None)):
                    return xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, st, done)
                else:
                    isign = (tail(lod) if al_truthy(is_pos) else tail(hid))
                    l1 = xan_lin_sub(xan_lin_add(xan_lin_var(pv), xan_lin_var(rv)), xan_lin_var(va))
                    l2 = xan_lin_sub(xan_lin_var(va), xan_lin_add(xan_lin_var(pv), xan_lin_var(rv)))
                    l3 = (xan_lin_var_c(rv, -1) if al_truthy(is_pos) else xan_lin_var(rv))
                    l4 = (
                        xan_lin_add(xan_lin_sub(xan_lin_var(rv), xan_lin_var(vd)), xan_lin_const(1))
                        if al_truthy(is_pos)
                        else xan_lin_add(xan_lin_sub(xan_lin_var(vd), xan_lin_var(rv)), xan_lin_const(1))
                    )
                    s1 = xan_s_emit_step(st, [sym("fdiv-var"), tid, rv, pv, isign, 1], l1)
                    s2 = xan_s_emit_step(s1, [sym("fdiv-var"), tid, rv, pv, isign, 2], l2)
                    s3 = xan_s_emit_step(s2, [sym("fdiv-var"), tid, rv, pv, isign, 3], l3)
                    s4 = xan_s_emit_step(s3, [sym("fdiv-var"), tid, rv, pv, isign, 4], l4)
                    return xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, s4, map_put(done, dk, True))
            else:
                return xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, st, done)
        else:
            return xan_s_enrich_nl(tail(tids), all_tids, terms, lom, him, st, done)

# Polynomial equality shortcut over linear defs + mul terms (structural HAMT keys, zero string allocs!)
# Collect opposite inequality pairs (l <= 0 and -l <= 0) representing exact linear equalities in the active set.
def xan_s_find_lin_defs(act, seen_map):
    return xan_s_find_eq_pairs(act, {}, None)

# Hash-match opposing active inequalities (l and -l) to identify exact equalities in O(n).
def xan_s_find_eq_pairs(act: list[Any], tbl: XanAnyUMap, eqs: list[Any]) -> list[Any]:
    if (act is None):
        return eqs
    else:
        it = head(act)
        lin = tail(it)
        cs_key = xan_s_cs_key(tail(lin))
        opp_key = cons((0 - head(lin)), xan_s_cs_opposite_key(cs_key))
        hit = tbl.get(opp_key)
        if (not (hit is None)):
            return xan_s_find_eq_pairs(tail(act), tbl, cons(cons(it, hit), eqs))
        else:
            return xan_s_find_eq_pairs(tail(act), map_put(tbl, cons(head(lin), cs_key), it), eqs)

# Iteratively extract acyclic lin-def and mul-def polynomial definitions for the polynomial contradiction shortcut.
def xan_s_build_poly_defs(eq_pairs, mul_tids, terms, pmap, dsteps_rev, rounds):
    if (rounds <= 0):
        return cons(pmap, reverse(dsteps_rev))
    else:
        r1 = xan_s_poly_def_pass_eqs(eq_pairs, pmap, dsteps_rev, None)
        r2 = xan_s_poly_def_pass_muls(mul_tids, terms, al_at(r1, 0), al_at(r1, 1), al_at(r1, 2))
        if (al_at(r2, 2) is None):
            return cons(al_at(r2, 0), reverse(al_at(r2, 1)))
        else:
            return xan_s_build_poly_defs(eq_pairs, mul_tids, terms, al_at(r2, 0), al_at(r2, 1), al_wrap((rounds - 1)))

# Choose an undefined variable with coefficient +1 or -1 in a linear equality to turn into a lin-def.
def xan_s_find_undef_unit_var(cs, pmap):
    return xan_s_find_undef_unit_loop(cs, pmap, None)

# Pick the largest-ID undefined unit-coefficient variable in a linear equality.
def xan_s_find_undef_unit_loop(cs, pmap, best):
    if (cs is None):
        return best
    else:
        p = head(cs)
        v = head(p)
        c = tail(p)
        if ((al_num_eq(c, 1) or al_num_eq(c, -1)) and (not (v in pmap))):
            if ((best is None) or (v > head(best))):
                return xan_s_find_undef_unit_loop(tail(cs), pmap, p)
            else:
                return xan_s_find_undef_unit_loop(tail(cs), pmap, best)
        else:
            return xan_s_find_undef_unit_loop(tail(cs), pmap, best)

# Run one pass recording 'lin-def polynomial definitions from discovered linear equalities.
def xan_s_poly_def_pass_eqs(eqs, pmap, dsteps_rev, changed):
    if (eqs is None):
        return [pmap, dsteps_rev, changed]
    else:
        ep = head(eqs)
        it1 = head(ep)
        it2 = tail(ep)
        l1 = tail(it1)
        uv = xan_s_find_undef_unit_var(tail(l1), pmap)
        if (uv is None):
            return xan_s_poly_def_pass_eqs(tail(eqs), pmap, dsteps_rev, changed)
        else:
            v = head(uv)
            c = tail(uv)
            pos_it = (it1 if al_num_eq(c, 1) else it2)
            neg_it = (it2 if al_num_eq(c, 1) else it1)
            pl = tail(pos_it)
            pv = xan_k_poly_of_lin_rhs(v, head(pl), tail(pl), pmap)
            return xan_s_poly_def_pass_eqs(tail(eqs), map_put(pmap, v, pv), cons([sym("lin-def"), v, head(pos_it), head(neg_it)], dsteps_rev), True)

# Run one pass recording 'mul-def polynomial definitions for 'mul terms.
def xan_s_poly_def_pass_muls(tids, terms, pmap, dsteps_rev, changed):
    if (tids is None):
        return [pmap, dsteps_rev, changed]
    else:
        v = head(tids)
        td = terms.get(v)
        if (al_eq(al_at(td, 0), sym("mul")) and (not (v in pmap))):
            va = al_at(td, 1)
            vb = al_at(td, 2)
            pa = al_map_get_or(pmap, va, xan_poly_var(va))
            pb = al_map_get_or(pmap, vb, xan_poly_var(vb))
            pv = xan_poly_mul(pa, pb)
            return xan_s_poly_def_pass_muls(tail(tids), terms, map_put(pmap, v, pv), cons([sym("mul-def"), v], dsteps_rev), True)
        else:
            return xan_s_poly_def_pass_muls(tail(tids), terms, pmap, dsteps_rev, changed)

# Attempt to refute the active set by finding a strict inequality v1 < v2 whose polynomial normal forms are equal.
def xan_s_try_poly_contra(act, all_tids, terms, st):
    eqs = xan_s_find_eq_pairs(act, {}, None)
    pr = xan_s_build_poly_defs(eqs, all_tids, terms, {}, None, 12)
    pmap = head(pr)
    dsteps = tail(pr)
    return xan_s_scan_poly_strict(act, pmap, dsteps, st)

# Scan active strict difference inequalities (v1 - v2 + k <= 0, k > 0) for matching polynomials and emit 'poly-eq.
def xan_s_scan_poly_strict(act, pmap, dsteps, st):
    if (act is None):
        return None
    else:
        it = head(act)
        idx = head(it)
        lin = tail(it)
        cs = tail(lin)
        if ((head(lin) > 0) and pairp(cs) and pairp(tail(cs)) and (tail(tail(cs)) is None)):
            p1 = head(cs)
            p2 = head(tail(cs))
            v1 = head(p1)
            c1 = tail(p1)
            v2 = head(p2)
            c2 = tail(p2)
            if (al_num_eq((c1 + c2), 0) and (al_num_eq(c1, 1) or al_num_eq(c1, -1))):
                pv1 = al_map_get_or(pmap, v1, xan_poly_var(v1))
                pv2 = al_map_get_or(pmap, v2, xan_poly_var(v2))
                if al_equal(pv1, pv2):
                    side = (-1 if al_num_eq(c1, 1) else 1)
                    peq_lin = (
                        xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1))
                        if al_num_eq(c1, 1)
                        else xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2))
                    )
                    st1 = xan_s_emit_step(st, [sym("poly-eq"), v1, v2, dsteps, side], peq_lin)
                    peq_idx = al_wrap((al_at(st1, 1) - 1))
                    c_lin = xan_lin_add(lin, peq_lin)
                    st2 = xan_s_emit_step(st1, [sym("comb"), [cons(idx, 1), cons(peq_idx, 1)]], c_lin)
                    c_idx = al_wrap((al_at(st2, 1) - 1))
                    return [sym("cg"), reverse(al_at(st2, 2)), c_idx]
                else:
                    return xan_s_scan_poly_strict(tail(act), pmap, dsteps, st)
            else:
                return xan_s_scan_poly_strict(tail(act), pmap, dsteps, st)
        else:
            return xan_s_scan_poly_strict(tail(act), pmap, dsteps, st)

# Collect variables used as operands OR results of mul/fdiv/fmod so unit-eq elim preserves NL structure
def xan_s_collect_nl_vars(tids, terms, m):
    if (tids is None):
        return m
    else:
        tid = head(tids)
        td = terms.get(tid)
        tag = al_at(td, 0)
        if (al_eq(tag, sym("mul")) or al_eq(tag, sym("fdiv")) or al_eq(tag, sym("fmod"))):
            return xan_s_collect_nl_vars(tail(tids), terms, map_put(map_put(map_put(m, tid, True), al_at(td, 1), True), al_at(td, 2), True))
        else:
            return xan_s_collect_nl_vars(tail(tids), terms, m)

# Unit-coefficient equality substitution pass (prefers largest non-NL unit var)
def xan_s_find_unit_eq(eqs, nl_vars):
    if (eqs is None):
        return None
    else:
        ep = head(eqs)
        it1 = head(ep)
        it2 = tail(ep)
        l1 = tail(it1)
        uv = xan_s_pick_unit_var(tail(l1), nl_vars, None)
        if (not (uv is None)):
            return [head(uv), tail(uv), it1, it2]
        else:
            return xan_s_find_unit_eq(tail(eqs), nl_vars)

# Select the largest-ID non-NL variable with coefficient +/-1 for Gaussian unit-equality elimination.
def xan_s_pick_unit_var(cs, nl_vars, best):
    if (cs is None):
        return best
    else:
        p = head(cs)
        if ((al_num_eq(tail(p), 1) or al_num_eq(tail(p), -1)) and (not (head(p) in nl_vars))):
            if ((best is None) or (head(p) > head(best))):
                return xan_s_pick_unit_var(tail(cs), nl_vars, p)
            else:
                return xan_s_pick_unit_var(tail(cs), nl_vars, best)
        else:
            return xan_s_pick_unit_var(tail(cs), nl_vars, best)

# Substitute a unit equality across all other active inequalities using certified positive-weight 'comb steps.
def xan_s_subst_var_loop(act, v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, out_act):
    if (act is None):
        return [None, bank, bn, srev, reverse(out_act)]
    else:
        it = head(act)
        idx = head(it)
        lin = tail(it)
        if (al_num_eq(idx, pos_idx) or al_num_eq(idx, neg_idx)):
            return xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, out_act)
        else:
            c = xan_lin_coeff(tail(lin), v)
            if al_num_eq(c, 0):
                return xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, cons(it, out_act))
            else:
                use_idx = (neg_idx if (c > 0) else pos_idx)
                use_lin = (neg_lin if (c > 0) else pos_lin)
                w = xan_abs(c)
                nlin = xan_lin_add(lin, xan_lin_scale(use_lin, w))
                step = [sym("comb"), [cons(idx, 1), cons(use_idx, w)]]
                if al_truthy(xan_lin_is_contra_p(nlin)):
                    return [bn, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), out_act]
                elif al_truthy(xan_lin_is_taut_p(nlin)):
                    return xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, bank, bn, srev, out_act)
                else:
                    return xan_s_subst_var_loop(tail(act), v, pos_idx, pos_lin, neg_idx, neg_lin, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), cons(cons(bn, nlin), out_act))

# Returns (vec contra-idx-or-nil st eq-trace)
def xan_s_elim_unit_eqs(st, nl_vars, eq_trace, max_iters):
    if (max_iters <= 0):
        return [None, st, eq_trace]
    else:
        eqs = xan_s_find_eq_pairs(al_at(st, 3), {}, None)
        u = xan_s_find_unit_eq(eqs, nl_vars)
        if (u is None):
            return [None, st, eq_trace]
        else:
            v = al_at(u, 0)
            c = al_at(u, 1)
            it1 = al_at(u, 2)
            it2 = al_at(u, 3)
            pos_it = (it1 if al_num_eq(c, 1) else it2)
            neg_it = (it2 if al_num_eq(c, 1) else it1)
            sr = xan_s_subst_var_loop(al_at(st, 3), v, head(pos_it), tail(pos_it), head(neg_it), tail(neg_it), al_at(st, 0), al_at(st, 1), al_at(st, 2), None)
            if (not (al_at(sr, 0) is None)):
                return [al_at(sr, 0), [al_at(sr, 1), al_at(sr, 2), al_at(sr, 3), None, al_at(st, 4)], eq_trace]
            else:
                st1 = [al_at(sr, 1), al_at(sr, 2), al_at(sr, 3), al_at(sr, 4), al_at(st, 4)]
                nr = xan_s_norm_and_dedup(st1)
                if (not (head(nr) is None)):
                    return [head(nr), tail(nr), eq_trace]
                else:
                    return xan_s_elim_unit_eqs(tail(nr), nl_vars, cons([v, [pos_it], [neg_it]], eq_trace), al_wrap((max_iters - 1)))

# Fourier-Motzkin variable selection (minimum fill-in |pos|*|neg|) with linear !map counters
def xan_s_count_signs_fused(act: list[Any], cs: list[Any], pcnt: XanIntCntUMap, ncnt: XanIntCntUMap, vlist: XanIntList, seen: XanIntUSet):
    if (not (cs is None)):
        p = head(cs)
        v = head(p)
        c = tail(p)
        is_new = al_bool((not (v in seen)))
        vlist1 = (cons(v, vlist) if al_truthy(is_new) else vlist)
        seen1: XanIntUSet = (map_put(seen, v, True) if al_truthy(is_new) else seen)
        old_p = (al_map_get_or(pcnt, v, 0) if (c > 0) else 0)
        pcnt1: XanIntCntUMap = (map_put(pcnt, v, al_wrap((old_p + 1))) if (c > 0) else pcnt)
        old_n = (al_map_get_or(ncnt, v, 0) if (c < 0) else 0)
        ncnt1: XanIntCntUMap = (map_put(ncnt, v, al_wrap((old_n + 1))) if (c < 0) else ncnt)
        return xan_s_count_signs_fused(act, tail(cs), pcnt1, ncnt1, vlist1, seen1)
    elif (not (act is None)):
        return xan_s_count_signs_fused(tail(act), tail(tail(head(act))), pcnt, ncnt, vlist, seen)
    else:
        return xan_s_pick_best_var(vlist, pcnt, ncnt, None, 0)

# Select the next Fourier-Motzkin elimination variable minimizing |pos| * |neg| fill-in.
def xan_s_pick_best_var(vlist: XanIntList, pcnt: dict[int, int], ncnt: dict[int, int], best_v, best_score):
    if (vlist is None):
        return best_v
    else:
        v = head(vlist)
        pc = al_map_get_or(pcnt, v, 0)
        nc = al_map_get_or(ncnt, v, 0)
        sc = (pc * nc)
        if ((best_v is None) or (sc < best_score)):
            return xan_s_pick_best_var(tail(vlist), pcnt, ncnt, v, sc)
        else:
            return xan_s_pick_best_var(tail(vlist), pcnt, ncnt, best_v, best_score)

# Partition active inequalities into positive-, negative-, and zero-coefficient buckets for a chosen variable.
def xan_s_part_by_var(act, v, pos, neg, zero):
    if (act is None):
        return [reverse(pos), reverse(neg), reverse(zero)]
    else:
        it = head(act)
        c = xan_lin_coeff(tail(tail(it)), v)
        if (c > 0):
            return xan_s_part_by_var(tail(act), v, cons(it, pos), neg, zero)
        elif (c < 0):
            return xan_s_part_by_var(tail(act), v, pos, cons(it, neg), zero)
        else:
            return xan_s_part_by_var(tail(act), v, pos, neg, cons(it, zero))

# Eliminate one variable between a single positive inequality and all negative inequalities via GCD-scaled 'comb steps.
def xan_s_fm_cross_inner(ip, lp, a, negs, v, bank, bn, srev, out_act, lim):
    if (negs is None):
        return [None, bank, bn, srev, out_act]
    elif (bn >= lim):
        return [sym("budget"), bank, bn, srev, out_act]
    else:
        nit = head(negs)
        in_ = head(nit)
        ln = tail(nit)
        b = (0 - xan_lin_coeff(tail(ln), v))
        g = xan_gcd(a, b)
        wp = al_div(b, g)
        wq = al_div(a, g)
        nlin = xan_lin_add(xan_lin_scale(lp, wp), xan_lin_scale(ln, wq))
        step = [sym("comb"), [cons(ip, wp), cons(in_, wq)]]
        if al_truthy(xan_lin_is_contra_p(nlin)):
            return [bn, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), out_act]
        elif al_truthy(xan_lin_is_taut_p(nlin)):
            return xan_s_fm_cross_inner(ip, lp, a, tail(negs), v, bank, bn, srev, out_act, lim)
        else:
            return xan_s_fm_cross_inner(ip, lp, a, tail(negs), v, map_put(bank, bn, nlin), al_wrap((bn + 1)), cons(step, srev), cons(cons(bn, nlin), out_act), lim)

# Compute all pairwise Fourier-Motzkin cross-combinations for one variable elimination step within the budget.
def xan_s_fm_cross(pos, negs, v, bank, bn, srev, out_act, lim):
    if (pos is None):
        return [None, bank, bn, srev, out_act]
    else:
        pit = head(pos)
        ip = head(pit)
        lp = tail(pit)
        a = xan_lin_coeff(tail(lp), v)
        ir = xan_s_fm_cross_inner(ip, lp, a, negs, v, bank, bn, srev, out_act, lim)
        if (not (al_at(ir, 0) is None)):
            return ir
        else:
            return xan_s_fm_cross(tail(pos), negs, v, al_at(ir, 1), al_at(ir, 2), al_at(ir, 3), al_at(ir, 4), lim)

# FM loop -> (vec status contra-idx-or-nil st trace) where status in 'contra | 'sat | 'budget
def xan_s_fm_loop(st, trace):
    act = al_at(st, 3)
    if (act is None):
        return [sym("sat"), None, st, trace]
    elif (al_at(st, 1) >= al_at(st, 4)):
        return [sym("budget"), None, st, trace]
    else:
        v = xan_s_count_signs_fused(act, None, {}, {}, None, {})
        if (v is None):
            return [sym("sat"), None, st, trace]
        else:
            pv = xan_s_part_by_var(act, v, None, None, None)
            pos = al_at(pv, 0)
            neg = al_at(pv, 1)
            zero = al_at(pv, 2)
            ntrace = cons([v, pos, neg], trace)
            if ((pos is None) or (neg is None)):
                return xan_s_fm_loop([al_at(st, 0), al_at(st, 1), al_at(st, 2), zero, al_at(st, 4)], ntrace)
            elif (xan_proper_list_len(zero) > 350):
                return [sym("budget"), None, st, trace]
            else:
                cr = xan_s_fm_cross(pos, neg, v, al_at(st, 0), al_at(st, 1), al_at(st, 2), zero, al_at(st, 4))
                if al_eq(al_at(cr, 0), sym("budget")):
                    return [sym("budget"), None, st, trace]
                elif (not (al_at(cr, 0) is None)):
                    return [
                        sym("contra"),
                        al_at(cr, 0),
                        [al_at(cr, 1), al_at(cr, 2), al_at(cr, 3), None, al_at(st, 4)],
                        ntrace
                    ]
                else:
                    st1 = [al_at(cr, 1), al_at(cr, 2), al_at(cr, 3), al_at(cr, 4), al_at(st, 4)]
                    nr = xan_s_norm_and_dedup(st1)
                    if (not (head(nr) is None)):
                        return [sym("contra"), head(nr), tail(nr), ntrace]
                    else:
                        return xan_s_fm_loop(tail(nr), ntrace)

# Exact Rational Witness Back-Substitution to Detect Integer Gaps for Branch-and-Bound
# Rational: (cons num den) with den > 0
def xan_rat_le_p(r1, r2):
    return al_bool(((head(r1) * tail(r2)) <= (head(r2) * tail(r1))))

# Return the larger of two exact rational numbers (treating nil as -infinity).
def xan_rat_max(r1, r2):
    if (r1 is None):
        return r2
    elif (r2 is None):
        return r1
    elif al_truthy(xan_rat_le_p(r1, r2)):
        return r2
    else:
        return r1

# Return the smaller of two exact rational numbers (treating nil as +infinity).
def xan_rat_min(r1, r2):
    if (r1 is None):
        return r2
    elif (r2 is None):
        return r1
    elif al_truthy(xan_rat_le_p(r1, r2)):
        return r1
    else:
        return r2

# Evaluate all already-assigned variables in a linear form during exact rational back-substitution.
def xan_eval_other_vars(cs, skip_v, asgn, acc):
    if (cs is None):
        return acc
    else:
        p = head(cs)
        u = head(p)
        c = tail(p)
        if al_num_eq(u, skip_v):
            return xan_eval_other_vars(tail(cs), skip_v, asgn, acc)
        else:
            val = al_map_get_or(asgn, u, 0)
            return xan_eval_other_vars(tail(cs), skip_v, asgn, (acc + (c * val)))

# For c*v + rest <= 0 with c > 0 => v <= (-rest)/c
def xan_trace_upper(pos, v, asgn, best):
    if (pos is None):
        return best
    else:
        lin = tail(head(pos))
        c = xan_lin_coeff(tail(lin), v)
        rest = (head(lin) + xan_eval_other_vars(tail(lin), v, asgn, 0))
        cand = cons((0 - rest), c)
        return xan_trace_upper(tail(pos), v, asgn, xan_rat_min(best, cand))

# For (-b)*v + rest <= 0 with b > 0 => v >= rest/b
def xan_trace_lower(neg, v, asgn, best):
    if (neg is None):
        return best
    else:
        lin = tail(head(neg))
        b = (0 - xan_lin_coeff(tail(lin), v))
        rest = (head(lin) + xan_eval_other_vars(tail(lin), v, asgn, 0))
        cand = cons(rest, b)
        return xan_trace_lower(tail(neg), v, asgn, xan_rat_max(best, cand))

# Returns (cons 'int-sat asgn) or (cons 'gap (cons v k)) where v has fractional gap at floor(hi)=k
def xan_s_backsub_int(trace, asgn):
    if (trace is None):
        return cons(sym("int-sat"), asgn)
    else:
        fr = head(trace)
        v = al_at(fr, 0)
        lo = xan_trace_lower(al_at(fr, 2), v, asgn, None)
        hi = xan_trace_upper(al_at(fr, 1), v, asgn, None)
        if ((lo is None) and (hi is None)):
            return xan_s_backsub_int(tail(trace), map_put(asgn, v, 0))
        elif (lo is None):
            k = al_div(head(hi), tail(hi))
            return xan_s_backsub_int(tail(trace), map_put(asgn, v, k))
        elif (hi is None):
            k = xan_ceil_div(head(lo), tail(lo))
            return xan_s_backsub_int(tail(trace), map_put(asgn, v, k))
        else:
            ilo = xan_ceil_div(head(lo), tail(lo))
            ihi = al_div(head(hi), tail(hi))
            if (ilo <= ihi):
                return xan_s_backsub_int(tail(trace), map_put(asgn, v, ilo))
            else:
                return cons(sym("gap"), cons(v, ihi))

# Single-pass classification of nonlinear terms:
# (vec static-nl-tids dyn-nl-tids has-mul nl-vars)
def xan_s_classify_nl_loop(tids: XanIntList, terms: dict[int, Any], snl: XanIntList, dnl: XanIntList, has_mul: bool, nlv: XanIntUSet) -> list[Any]:
    if (tids is None):
        return [reverse(snl), reverse(dnl), has_mul, nlv]
    else:
        tid = head(tids)
        td = terms.get(tid)
        tag = al_at(td, 0)
        if al_eq(tag, sym("mul")):
            a = al_at(td, 1)
            b = al_at(td, 2)
            snl1 = (cons(tid, snl) if al_num_eq(a, b) else snl)
            m1: XanIntUSet = map_put(nlv, tid, True)
            m2: XanIntUSet = map_put(m1, a, True)
            m3: XanIntUSet = map_put(m2, b, True)
            return xan_s_classify_nl_loop(tail(tids), terms, snl1, cons(tid, dnl), True, m3)
        elif al_eq(tag, sym("fdiv")):
            m1: XanIntUSet = map_put(nlv, tid, True)
            m2: XanIntUSet = map_put(m1, al_at(td, 1), True)
            m3: XanIntUSet = map_put(m2, al_at(td, 2), True)
            return xan_s_classify_nl_loop(tail(tids), terms, snl, cons(tid, dnl), has_mul, m3)
        elif al_eq(tag, sym("fmod")):
            m1: XanIntUSet = map_put(nlv, tid, True)
            m2: XanIntUSet = map_put(m1, al_at(td, 1), True)
            m3: XanIntUSet = map_put(m2, al_at(td, 2), True)
            return xan_s_classify_nl_loop(tail(tids), terms, snl, dnl, has_mul, m3)
        elif (al_eq(tag, sym("fdiv-c")) or al_eq(tag, sym("fmod-c"))):
            return xan_s_classify_nl_loop(tail(tids), terms, cons(tid, snl), dnl, has_mul, nlv)
        else:
            return xan_s_classify_nl_loop(tail(tids), terms, snl, dnl, has_mul, nlv)

# Scan all term IDs to classify nonlinear subterms (squares, products, divisions) for nonlinear bound-tightening lemmas.
def xan_s_classify_nl(all_tids, terms):
    return xan_s_classify_nl_loop(all_tids, terms, None, None, None, {})

# Certifying single-pass interval bound propagation for nonlinear terms:
# Given active inequalities and current single-var bounds (lom/him), derive tighter
# single-var bounds for variables (e.g. from y+z=w or q+r<=K) using exact CG comb/div steps.
def xan_s_try_bound_comb(cs, target_v, c_target, lom, him, acc_w, acc_lin):
    if (cs is None):
        return cons(acc_w, acc_lin)
    else:
        p = head(cs)
        u = head(p)
        cu = tail(p)
        if al_num_eq(u, target_v):
            return xan_s_try_bound_comb(tail(cs), target_v, c_target, lom, him, acc_w, acc_lin)
        else:
            b = (lom.get(u) if (cu > 0) else him.get(u))
            if (b is None):
                return None
            else:
                w = xan_abs(cu)
                b_idx = tail(b)
                b_k = head(b)
                b_lin = cons(b_k, [cons(u, (-1 if (cu > 0) else 1))])
                nlin = xan_lin_add(acc_lin, xan_lin_scale(b_lin, w))
                return xan_s_try_bound_comb(tail(cs), target_v, c_target, lom, him, cons(cons(b_idx, w), acc_w), nlin)

# Try tightening each variable's lower or upper bound from one linear inequality by combining it with current bounds on the other variables and emitting proof steps.
def xan_s_prop_one_ineq_vars(cs_rem, idx, lin, lom, him, st, chg):
    if ((cs_rem is None) or (al_at(st, 1) >= al_at(st, 4))):
        return [lom, him, st, chg]
    else:
        p = head(cs_rem)
        v = head(p)
        cv = tail(p)
        res = xan_s_try_bound_comb(tail(lin), v, cv, lom, him, [cons(idx, 1)], lin)
        if (res is None):
            return xan_s_prop_one_ineq_vars(tail(cs_rem), idx, lin, lom, him, st, chg)
        else:
            wlist = head(res)
            raw_lin = tail(res)
            abs_cv = xan_abs(cv)
            k_final = (xan_ceil_div(head(raw_lin), abs_cv) if (abs_cv > 1) else head(raw_lin))
            is_lo = al_bool((cv < 0))
            old_b = (lom.get(v) if al_truthy(is_lo) else him.get(v))
            if ((not (old_b is None)) and (k_final <= head(old_b))):
                return xan_s_prop_one_ineq_vars(tail(cs_rem), idx, lin, lom, him, st, chg)
            else:
                st1 = xan_s_emit_step(st, [sym("comb"), wlist], raw_lin)
                idx1 = al_wrap((al_at(st1, 1) - 1))
                st2 = (
                    xan_s_emit_step(st1, [sym("div"), idx1, abs_cv], cons(k_final, [cons(v, (-1 if al_truthy(is_lo) else 1))]))
                    if (abs_cv > 1)
                    else st1
                )
                b_idx = al_wrap((al_at(st2, 1) - 1))
                lom1 = (map_put(lom, v, cons(k_final, b_idx)) if al_truthy(is_lo) else lom)
                him1 = (him if al_truthy(is_lo) else map_put(him, v, cons(k_final, b_idx)))
                return xan_s_prop_one_ineq_vars(tail(cs_rem), idx, lin, lom1, him1, st2, True)

# Sweep one bound-propagation pass over active multi-variable inequalities (skipping unit and >32-variable rows) within the step budget.
def xan_s_prop_bounds_pass(act, lom, him, st, chg):
    if ((act is None) or (al_at(st, 1) >= al_at(st, 4))):
        return [lom, him, st, chg]
    else:
        it = head(act)
        idx = head(it)
        lin = tail(it)
        cs = tail(lin)
        if ((cs is None) or (tail(cs) is None) or (xan_proper_list_len(cs) > 32)):
            return xan_s_prop_bounds_pass(tail(act), lom, him, st, chg)
        else:
            r = xan_s_prop_one_ineq_vars(cs, idx, lin, lom, him, st, chg)
            return xan_s_prop_bounds_pass(tail(act), al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))

# Iterate alternating-direction linear bound-propagation passes up to `rounds` times until no bound tightens.
def xan_s_prop_bounds_rounds(act, lom, him, st, rounds):
    if (rounds <= 0):
        return [lom, him, st]
    else:
        r = xan_s_prop_bounds_pass(act, lom, him, st, None)
        if (al_at(r, 3) is None):
            return [al_at(r, 0), al_at(r, 1), al_at(r, 2)]
        else:
            return xan_s_prop_bounds_rounds(reverse(act), al_at(r, 0), al_at(r, 1), al_at(r, 2), al_wrap((rounds - 1)))

# Top-level certifying refutation search (with B&B split depth limit & preclassified NL info)
def xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs, nl_info, bb_depth):
    initial = xan_s_load_hyps(hyps_le, 0, {}, None)
    c0 = head(initial)
    if (not (c0 is None)):
        return [sym("cg"), None, c0]
    else:
        st0 = tail(initial)
        static_nl = al_at(nl_info, 0)
        dyn_nl = al_at(nl_info, 1)
        has_mul = al_at(nl_info, 2)
        nl_vars = al_at(nl_info, 3)
        st1 = (st0 if (cc_eqs is None) else xan_s_inject_cc_eqs(cc_eqs, st0))
        st2 = (st1 if (static_nl is None) else xan_s_inject_static_nl(static_nl, all_tids, terms, st1))
        nr0 = xan_s_norm_and_dedup(st2)
        if (not (head(nr0) is None)):
            return [sym("cg"), reverse(al_at(tail(nr0), 2)), head(nr0)]
        else:
            st3 = tail(nr0)
            er0 = (
                cons(st3, {})
                if (dyn_nl is None)
                else (
                    lambda bs0:
                        (
                            lambda pb0:
                                xan_s_enrich_nl(dyn_nl, all_tids, terms, al_at(pb0, 0), al_at(pb0, 1), al_at(pb0, 2), {})
                        )(xan_s_prop_bounds_rounds(al_at(st3, 3), head(bs0), tail(bs0), st3, 6))
                )(xan_s_collect_bounds(al_at(st3, 3), {}, {}))
            )
            nr1 = (
                cons(None, head(er0))
                if al_num_eq(al_at(head(er0), 1), al_at(st3, 1))
                else xan_s_norm_and_dedup(head(er0))
            )
            if (not (head(nr1) is None)):
                return [sym("cg"), reverse(al_at(tail(nr1), 2)), head(nr1)]
            else:
                poly_hit = (
                    None
                    if (has_mul is None)
                    else xan_s_try_poly_contra(al_at(tail(nr1), 3), dyn_nl, terms, tail(nr1))
                )
                if (not (poly_hit is None)):
                    return poly_hit
                else:
                    ue = xan_s_elim_unit_eqs(tail(nr1), nl_vars, None, 40)
                    if (not (al_at(ue, 0) is None)):
                        return [sym("cg"), reverse(al_at(al_at(ue, 1), 2)), al_at(ue, 0)]
                    else:
                        st4 = al_at(ue, 1)
                        eq_trace = al_at(ue, 2)
                        nr2 = (
                            cons(None, st4)
                            if (dyn_nl is None)
                            else (
                                lambda bs1:
                                    (
                                        lambda pb1:
                                            (
                                                lambda er1:
                                                    (
                                                        cons(None, head(er1))
                                                        if al_num_eq(al_at(head(er1), 1), al_at(st4, 1))
                                                        else xan_s_norm_and_dedup(head(er1))
                                                    )
                                            )(xan_s_enrich_nl(dyn_nl, all_tids, terms, al_at(pb1, 0), al_at(pb1, 1), al_at(pb1, 2), tail(er0)))
                                    )(xan_s_prop_bounds_rounds(al_at(st4, 3), head(bs1), tail(bs1), st4, 6))
                            )(xan_s_collect_bounds(al_at(st4, 3), {}, {}))
                        )
                        if (not (head(nr2) is None)):
                            return [sym("cg"), reverse(al_at(tail(nr2), 2)), head(nr2)]
                        else:
                            fmr = xan_s_fm_loop(tail(nr2), eq_trace)
                            if al_eq(al_at(fmr, 0), sym("contra")):
                                return [sym("cg"), reverse(al_at(al_at(fmr, 2), 2)), al_at(fmr, 1)]
                            elif (al_eq(al_at(fmr, 0), sym("sat")) and (bb_depth < 8)):
                                bsr = xan_s_backsub_int(al_at(fmr, 3), {})
                                if al_eq(head(bsr), sym("gap")):
                                    gv = head(tail(bsr))
                                    gk = tail(tail(bsr))
                                    lexpr = xan_lin_var(gv)
                                    left_le = xan_lin_add(lexpr, xan_lin_const((0 - gk)))
                                    right_le = xan_lin_add(xan_lin_neg(lexpr), xan_lin_const((gk + 1)))
                                    lcert = xan_s_refute_lia_ex(cons(left_le, hyps_le), hyps_teq, all_tids, terms, cc_eqs, nl_info, al_wrap((bb_depth + 1)))
                                    if (lcert is None):
                                        return None
                                    else:
                                        rcert = xan_s_refute_lia_ex(cons(right_le, hyps_le), hyps_teq, all_tids, terms, cc_eqs, nl_info, al_wrap((bb_depth + 1)))
                                        if (rcert is None):
                                            return None
                                        else:
                                            return [sym("split"), lexpr, gk, lcert, rcert]
                                else:
                                    return None
                            else:
                                return None

# Run LIA refutation with on-demand nonlinear term classification before delegating to `xan-s-refute-lia-ex`.
def xan_s_refute_lia(hyps_le, hyps_teq, all_tids, terms, cc_eqs, bb_depth):
    return xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs, xan_s_classify_nl(all_tids, terms), bb_depth)

# Full VC Refuter: CC + Vector Read-Over-Write + LIA + Mandatory Kernel Gate
# Build the ordered list of term IDs 0..n-1 for congruence closure and nonlinear enrichment passes.
def xan_s_collect_tids_loop(i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xan_s_collect_tids_loop(al_wrap((i + 1)), n, cons(i, acc))

# Find an exact opposing coefficient vector in a short hypothesis prefix. A miss still goes to full search.
# local
def xan_s_quick_opposite(hyps: list[Any], idx: int, cs: list[Any], threshold: Any) -> int | None:
    if ((hyps is None) or (idx > 32)):
        return None
    elif ((caar(hyps) > threshold) and al_equal(cdar(hyps), cs)):
        return idx
    else:
        return xan_s_quick_opposite(tail(hyps), al_wrap((idx + 1)), cs, threshold)

# Build a plain CG certificate for a constant contradiction or two exact opposing inequalities.
# Bank indices are in input order; the unmodified kernel replays all arithmetic and checks the conclusion.
# local
def xan_s_quick_cg(hyps: list[Any]) -> Any:
    if (hyps is None):
        return None
    else:
        h = head(hyps)
        if (tail(h) is None):
            if (head(h) > 0):
                return [sym("cg"), None, 0]
            else:
                return None
        elif (tail(hyps) is None):
            return None
        else:
            idx = xan_s_quick_opposite(tail(hyps), 1, xan_lin_neg_coeffs(tail(h), None), (0 - head(h)))
            if (idx is None):
                return None
            else:
                return [sym("cg"), [[sym("comb"), [cons(0, 1), cons(idx, 1)]]], xan_proper_list_len(hyps)]

# Attempt a pure LIA refutation using precomputed nonlinear metadata and return the certificate only if the kernel checker verifies it.
def xan_s_prove_lia_only_ex(hyps_le, hyps_teq, all_tids, terms, nl_info):
    cert = al_or(
        xan_s_quick_cg(hyps_le),
        lambda: xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, None, nl_info, 0)
    )
    if ((not (cert is None)) and
        al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, None, terms, cert, 0))):
        return cert
    else:
        return None

# Run the LIA refuter and immediately gate its certificate through the zero-trust kernel (for vector/NO lemmas).
def xan_s_prove_lia_only(hyps_le, hyps_teq, all_tids, terms):
    return xan_s_prove_lia_only_ex(hyps_le, hyps_teq, all_tids, terms, xan_s_classify_nl(all_tids, terms))

# Locate an existing 'vlen(v) term ID in the terms table for vector read-over-write axiom instantiation.
def xan_s_find_vlen_id(tids, terms, v):
    if (tids is None):
        return None
    else:
        tid = head(tids)
        td = terms.get(tid)
        if (al_eq(al_at(td, 0), sym("app")) and
            al_eq(al_at(td, 1), sym("vlen")) and
            al_num_eq(xan_proper_list_len(al_at(td, 2)), 1) and
            al_num_eq(head(al_at(td, 2)), v)):
            return tid
        else:
            return xan_s_find_vlen_id(tail(tids), terms, v)

# Add vector read-over-write / read-over-make edges verified by LIA bounds proofs (exact int vecs only, NEVER f32vec!)
def xan_s_cc_add_vec_axioms(tids, all_tids, hyps_le, hyps_teq, terms, adj):
    if (tids is None):
        return adj
    else:
        tid = head(tids)
        td = terms.get(tid)
        if (al_eq(al_at(td, 0), sym("app")) and
            pairp(al_at(td, 1)) and
            al_eq(head(al_at(td, 1)), sym("vref")) and
            al_truthy(xan_exact_int_vec_kind_p(tail(al_at(td, 1)))) and
            al_num_eq(xan_proper_list_len(al_at(td, 2)), 2)):
            vt = tail(al_at(td, 1))
            vs = nth(0, al_at(td, 2))
            j = nth(1, al_at(td, 2))
            ds = terms.get(vs)
            if (al_eq(al_at(ds, 0), sym("app")) and
                pairp(al_at(ds, 1)) and
                al_eq(head(al_at(ds, 1)), sym("vset")) and
                al_eq(tail(al_at(ds, 1)), vt) and
                al_num_eq(xan_proper_list_len(al_at(ds, 2)), 3)):
                v0 = nth(0, al_at(ds, 2))
                i = nth(1, al_at(ds, 2))
                x = nth(2, al_at(ds, 2))
                vlen_id = xan_s_find_vlen_id(all_tids, terms, v0)
                eq_ij = (
                    [sym("refl"), i]
                    if al_num_eq(i, j)
                    else (
                        lambda clt, cgt:
                            ([sym("lia-eq"), clt, cgt] if ((not (clt is None)) and (not (cgt is None))) else None)
                    )(xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_sub(xan_lin_var(i), xan_lin_var(j)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms), xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_sub(xan_lin_var(j), xan_lin_var(i)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms))
                )
                if ((not (vlen_id is None)) and (not (eq_ij is None))):
                    c_ge0 = xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_var(i), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms)
                    c_lt = xan_s_prove_lia_only(cons(xan_lin_sub(xan_lin_var(vlen_id), xan_lin_var(i)), hyps_le), hyps_teq, all_tids, terms)
                    if ((not (c_ge0 is None)) and (not (c_lt is None))):
                        return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, xan_s_adj_add(adj, tid, x, [sym("vec-ref-set-same"), eq_ij, vlen_id, c_ge0, c_lt]))
                    else:
                        return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
                else:
                    return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
            elif (al_eq(al_at(ds, 0), sym("app")) and
                pairp(al_at(ds, 1)) and
                al_eq(head(al_at(ds, 1)), sym("vmake")) and
                al_eq(tail(al_at(ds, 1)), vt) and
                al_num_eq(xan_proper_list_len(al_at(ds, 2)), 2)):
                n = nth(0, al_at(ds, 2))
                x = nth(1, al_at(ds, 2))
                c_ge0 = xan_s_prove_lia_only(cons(xan_lin_add(xan_lin_var(j), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms)
                c_lt = xan_s_prove_lia_only(cons(xan_lin_sub(xan_lin_var(n), xan_lin_var(j)), hyps_le), hyps_teq, all_tids, terms)
                if ((not (c_ge0 is None)) and (not (c_lt is None))):
                    return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, xan_s_adj_add(adj, tid, x, [sym("vec-ref-make"), c_ge0, c_lt]))
                else:
                    return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
            else:
                return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)
        else:
            return xan_s_cc_add_vec_axioms(tail(tids), all_tids, hyps_le, hyps_teq, terms, adj)

# Collect CC-relevant int terms (args of repeated-op app terms, hyps-tne int endpoints, or int nodes already in adj).
# Any int term outside this set has degree 0 in adj, no tne, and no repeated-op app parent, so Nelson-Oppen LIA->CC
# propagation on it can never trigger congr, ctor-inj, ctor-disjoint, or teq-contra.
def xan_s_add_int_args(args: XanIntList, terms: dict[int, Any], m: XanIntUSet) -> XanIntUSet:
    if (args is None):
        return m
    else:
        a = head(args)
        if al_truthy(xan_term_is_int_p(a, terms)):
            return xan_s_add_int_args(tail(args), terms, map_put(m, a, True))
        else:
            return xan_s_add_int_args(tail(args), terms, m)

# Record all integer-typed argument term IDs from applications in one congruence bucket for targeted Nelson-Oppen equality probing.
def xan_s_add_bucket_int_args(tids: XanIntList, terms: dict[int, Any], m: XanIntUSet) -> XanIntUSet:
    if (tids is None):
        return m
    else:
        td = terms.get(head(tids))
        return xan_s_add_bucket_int_args(tail(tids), terms, xan_s_add_int_args(al_at(td, 2), terms, m))

# Aggregate integer-typed application arguments across all multi-term congruence buckets into `m`.
def xan_s_add_buckets_int_args(buckets: list[XanIntList], terms: dict[int, Any], m: XanIntUSet) -> XanIntUSet:
    if (buckets is None):
        return m
    else:
        return xan_s_add_buckets_int_args(tail(buckets), terms, xan_s_add_bucket_int_args(head(buckets), terms, m))

# Record integer-typed endpoints of term-disequality hypotheses in the set of Nelson-Oppen relevant integer terms.
def xan_s_add_tne_ints(hyps_tne: list[tuple[int, int]], terms: dict[int, Any], m: XanIntUSet) -> XanIntUSet:
    if (hyps_tne is None):
        return m
    else:
        p = head(hyps_tne)
        a = head(p)
        b = tail(p)
        m1: XanIntUSet = (map_put(m, a, True) if al_truthy(xan_term_is_int_p(a, terms)) else m)
        m2: XanIntUSet = (map_put(m1, b, True) if al_truthy(xan_term_is_int_p(b, terms)) else m1)
        return xan_s_add_tne_ints(tail(hyps_tne), terms, m2)

# Record integer-typed nodes present in the congruence adjacency graph as Nelson-Oppen relevant integer terms.
def xan_s_add_adj_ints(ks: XanIntList, terms: dict[int, Any], m: XanIntUSet) -> XanIntUSet:
    if (ks is None):
        return m
    else:
        k = head(ks)
        if al_truthy(xan_term_is_int_p(k, terms)):
            return xan_s_add_adj_ints(tail(ks), terms, map_put(m, k, True))
        else:
            return xan_s_add_adj_ints(tail(ks), terms, m)

# Collect the minimal set of integer term IDs shared across congruence buckets, disequalities, and EUF edges to avoid wasteful Nelson-Oppen probing.
def xan_s_cc_relevant_ints(buckets: list[XanIntList], hyps_tne: list[tuple[int, int]], adj: dict[int, Any], terms: dict[int, Any]) -> XanIntList:
    m0: XanIntUSet = xan_s_add_buckets_int_args(buckets, terms, {})
    m1: XanIntUSet = xan_s_add_tne_ints(hyps_tne, terms, m0)
    m2: XanIntUSet = (m1 if al_num_eq(al_len(adj), 0) else xan_s_add_adj_ints(map_keys(adj), terms, m1))
    return map_keys(m2)

# Propagate LIA-proved equalities between CC-relevant int terms into CC (for congruence on app args!)
# Returns (cons changed-p adj)
def xan_s_cc_add_lia_eqs_inner(id1, rest, hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg):
    if (rest is None):
        return cons(chg, adj)
    else:
        id2 = head(rest)
        if (xan_s_cc_find_proof(adj, id1, id2) is None):
            clt = xan_s_prove_lia_only_ex(cons(xan_lin_add(xan_lin_sub(xan_lin_var(id1), xan_lin_var(id2)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms, nl_info)
            if (clt is None):
                return xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)
            else:
                cgt = xan_s_prove_lia_only_ex(cons(xan_lin_add(xan_lin_sub(xan_lin_var(id2), xan_lin_var(id1)), xan_lin_const(1)), hyps_le), hyps_teq, all_tids, terms, nl_info)
                if (cgt is None):
                    return xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)
                else:
                    return xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, xan_s_adj_add(adj, id1, id2, [sym("lia-eq"), clt, cgt]), True)
        else:
            return xan_s_cc_add_lia_eqs_inner(id1, tail(rest), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)

# Probe pairs of relevant integer terms via LIA for implied equalities and add justified `'lia-eq` edges to the EUF graph.
def xan_s_cc_add_lia_eqs_loop(tids, all_tids, hyps_le, hyps_teq, terms, nl_info, adj, chg):
    if ((tids is None) or (tail(tids) is None)):
        return cons(chg, adj)
    else:
        r = xan_s_cc_add_lia_eqs_inner(head(tids), tail(tids), hyps_le, hyps_teq, all_tids, terms, nl_info, adj, chg)
        return xan_s_cc_add_lia_eqs_loop(tail(tids), all_tids, hyps_le, hyps_teq, terms, nl_info, tail(r), head(r))

# MANDATORY KERNEL-GATED REFUTATION ENTRYPOINT
# Returns (cons 'ok cert) | (cons 'kernel-err msg) | (cons 'unproved nil)
def xan_prove_refutation_core(hyps_le, hyps_teq, hyps_tne, next_id, terms):
    all_tids = xan_s_collect_tids_loop(0, next_id, None)
    nl_info = xan_s_classify_nl(all_tids, terms)
    buckets = xan_s_cc_build_buckets(all_tids, terms)
    adj0 = xan_s_cc_init_hyps(hyps_teq, {})
    adj1 = xan_s_cc_add_struct_projs(all_tids, terms, adj0)
    adj2 = xan_s_cc_add_vec_axioms(all_tids, all_tids, hyps_le, hyps_teq, terms, adj1)
    adj3 = xan_s_cc_saturate_buckets(buckets, terms, adj2, 5)
    cc_hit = al_or(
        xan_s_cc_check_tne(hyps_tne, adj3),
        lambda: xan_s_cc_check_disjoint(all_tids, terms, adj3)
    )
    if (not (cc_hit is None)):
        if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cc_hit, 0)):
            return cons(sym("ok"), cc_hit)
        else:
            return cons(sym("kernel-err"), "Internal kernel rejection on CC certificate")
    else:
        cc_eqs = xan_s_cc_collect_int_eqs(all_tids, terms, adj3, None)
        lia_cert = xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs, nl_info, 0)
        if (not (lia_cert is None)):
            if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, lia_cert, 0)):
                return cons(sym("ok"), lia_cert)
            else:
                return cons(sym("kernel-err"), "Internal kernel rejection on LIA certificate")
        else:
            cc_ints = (None if (next_id > 48) else xan_s_cc_relevant_ints(buckets, hyps_tne, adj3, terms))
            if ((cc_ints is None) or (tail(cc_ints) is None)):
                return cons(sym("unproved"), None)
            else:
                no_r = xan_s_cc_add_lia_eqs_loop(cc_ints, all_tids, hyps_le, hyps_teq, terms, nl_info, adj3, None)
                if (head(no_r) is None):
                    return cons(sym("unproved"), None)
                else:
                    adj4 = tail(no_r)
                    adj5 = xan_s_cc_saturate_buckets(buckets, terms, adj4, 4)
                    cc_hit2 = al_or(
                        xan_s_cc_check_tne(hyps_tne, adj5),
                        lambda: xan_s_cc_check_disjoint(all_tids, terms, adj5)
                    )
                    if (not (cc_hit2 is None)):
                        if al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cc_hit2, 0)):
                            return cons(sym("ok"), cc_hit2)
                        else:
                            return cons(sym("kernel-err"), "Internal kernel rejection on NO-CC certificate")
                    else:
                        cc_eqs2 = xan_s_cc_collect_int_eqs(all_tids, terms, adj5, None)
                        lia_cert2 = (
                            None
                            if (cc_eqs2 is None)
                            else xan_s_refute_lia_ex(hyps_le, hyps_teq, all_tids, terms, cc_eqs2, nl_info, 0)
                        )
                        if (lia_cert2 is None):
                            return cons(sym("unproved"), None)
                        elif al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, lia_cert2, 0)):
                            return cons(sym("ok"), lia_cert2)
                        else:
                            return cons(sym("kernel-err"), "Internal kernel rejection on NO-LIA certificate")

# Run the refutation prover in a scratch arena, avoiding graph construction for a direct CG contradiction.
def xan_prove_refutation(hyps_le, hyps_teq, hyps_tne, next_id, terms):
    # with-arena
    cert = xan_s_quick_cg(hyps_le)
    if (cert is None):
        return xan_prove_refutation_core(hyps_le, hyps_teq, hyps_tne, next_id, terms)
    elif al_truthy(xan_k_check_refutation(hyps_le, hyps_teq, hyps_tne, terms, cert, 0)):
        return cons(sym("ok"), cert)
    else:
        return cons(sym("kernel-err"), "Internal kernel rejection on direct CG certificate")

# Create the initial symbolic state with canonical boolean literal terms t (id 0), nil (id 1), and t != nil.
def xan_st_init():
    t0 = map_put(map_put({}, 0, [sym("app"), cons(sym("bool-lit"), True), None, sym("bool")]), 1, [sym("app"), cons(sym("bool-lit"), None), None, sym("bool")])
    c0 = map_put(map_put({}, "bool:t", 0), "bool:nil", 1)
    return [2, t0, c0, None, None, [cons(0, 1)], 0, 0]

# Return the reserved symbolic term ID (0) representing boolean true.
def xan_st_true_id():
    return 0

# Return the reserved symbolic term ID (1) representing boolean false/nil.
def xan_st_false_id():
    return 1

# Allocate a new uncached symbolic term ID with the given descriptor in the state.
def xan_st_alloc_fresh(st, desc):
    id = al_at(st, 0)
    return cons(
        id,
        [
            al_wrap((id + 1)),
            map_put(al_at(st, 1), id, desc),
            al_at(st, 2),
            al_at(st, 3),
            al_at(st, 4),
            al_at(st, 5),
            al_at(st, 6),
            al_at(st, 7)
        ]
    )

# Hash-cons a deterministic symbolic term by string key so identical expressions share one term ID.
def xan_st_alloc_cached(st, key, desc):
    tc = al_at(st, 2)
    if (key in tc):
        return cons(tc.get(key), st)
    else:
        id = al_at(st, 0)
        return cons(
            id,
            [
                al_wrap((id + 1)),
                map_put(al_at(st, 1), id, desc),
                map_put(tc, key, id),
                al_at(st, 3),
                al_at(st, 4),
                al_at(st, 5),
                al_at(st, 6),
                al_at(st, 7)
            ]
        )

# Conjoin a canonical linear inequality hypothesis (lin <= 0) onto a symbolic path state.
def xan_st_add_le(st, lin):
    return [
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        cons(lin, al_at(st, 3)),
        al_at(st, 4),
        al_at(st, 5),
        al_at(st, 6),
        al_at(st, 7)
    ]

# Conjoin an exact integer equality (lin = 0) as both lin <= 0 and -lin <= 0.
def xan_st_add_eq_int(st, lin):
    return xan_st_add_le(xan_st_add_le(st, lin), xan_lin_neg(lin))

# Record a term equality hypothesis (t1 = t2), also adding linear equalities when both terms are integers.
def xan_st_add_teq(st, t1, t2):
    if al_num_eq(t1, t2):
        return st
    else:
        s1 = [
            al_at(st, 0),
            al_at(st, 1),
            al_at(st, 2),
            al_at(st, 3),
            cons(cons(t1, t2), al_at(st, 4)),
            al_at(st, 5),
            al_at(st, 6),
            al_at(st, 7)
        ]
        terms = al_at(s1, 1)
        if (al_truthy(xan_term_is_int_p(t1, terms)) and al_truthy(xan_term_is_int_p(t2, terms))):
            return xan_st_add_eq_int(s1, xan_lin_sub(xan_lin_var(t1), xan_lin_var(t2)))
        else:
            return s1

# Record a term disequality hypothesis (t1 != t2) onto a symbolic path state.
def xan_st_add_tne(st, t1, t2):
    return [
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        al_at(st, 4),
        cons(cons(t1, t2), al_at(st, 5)),
        al_at(st, 6),
        al_at(st, 7)
    ]

# Increment the state's verified VC and kernel-checked certificate counters.
def xan_st_bump_vc(st, n_vc, n_cert):
    return [
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        al_at(st, 4),
        al_at(st, 5),
        al_wrap((al_at(st, 6) + n_vc)),
        al_wrap((al_at(st, 7) + n_cert))
    ]

# Intern a cached symbolic term constrained to equal a specific exact BigInt constant.
def xan_st_int_const(st, n):
    key = ("int:" + str(n))
    tc = al_at(st, 2)
    if (key in tc):
        return cons(tc.get(key), st)
    else:
        ar = xan_st_alloc_cached(st, key, [sym("var"), ("__c_" + str(n)), sym("int")])
        id = head(ar)
        s1 = tail(ar)
        s2 = xan_st_add_eq_int(s1, xan_lin_add(xan_lin_var(id), xan_lin_const((0 - n))))
        return cons(id, s2)

# Intern a cached symbolic literal term (string, symbol, or empty list) with its semantic kind.
def xan_st_lit(st, val, kind):
    key = ("lit:" + str(kind) + ":" + str(val))
    return xan_st_alloc_cached(st, key, [sym("app"), cons(sym("lit"), val), None, kind])

# Conjoin lower and upper integer range hypotheses (lo <= vid <= hi) onto a symbolic state.
def xan_st_assume_range(st, vid, lo, hi):
    s1 = xan_st_add_le(st, xan_lin_add(xan_lin_var_c(vid, -1), xan_lin_const(lo)))
    s2 = xan_st_add_le(s1, xan_lin_add(xan_lin_var(vid), xan_lin_const((0 - hi))))
    return s2

# Intern the cached non-negative container length term vlen(vid) bounded by [0, xan-vlen-max].
def xan_st_vlen(st, vid):
    key = ("vlen:" + str(vid))
    tc = al_at(st, 2)
    if (key in tc):
        return cons(tc.get(key), st)
    else:
        ar = xan_st_alloc_cached(st, key, [sym("app"), sym("vlen"), [vid], sym("int")])
        lid = head(ar)
        s1 = xan_st_assume_range(tail(ar), lid, 0, xan_vlen_max())
        return cons(lid, s1)

# Intern the cached positive ADT structural size term sizeof(tid) >= 1 for termination proofs.
def xan_st_sizeof(st, tid):
    key = ("sizeof:" + str(tid))
    tc = al_at(st, 2)
    if (key in tc):
        return cons(tc.get(key), st)
    else:
        ar = xan_st_alloc_cached(st, key, [sym("app"), sym("sizeof"), [tid], sym("int")])
        sid = head(ar)
        s1 = xan_st_add_le(tail(ar), xan_lin_add(xan_lin_var_c(sid, -1), xan_lin_const(1)))
        return cons(sid, s1)

# Format a list of argument term IDs into a comma-separated hash-cons key fragment.
def xan_ids_key(ids, acc):
    if (ids is None):
        return bytes_concat(reverse(acc))
    else:
        return xan_ids_key(tail(ids), cons(("," + str(head(ids))), acc))

# Intern a cached uninterpreted/interpreted application term (app op arg-ids kind) in the state, keyed by kind.
def xan_st_app(st, op_key, op, arg_ids, kind):
    key = (op_key + ":" + format_sexp(kind) + "(" + xan_ids_key(arg_ids, None) + ")")
    return xan_st_alloc_cached(st, key, [sym("app"), op, arg_ids, kind])

# Check if a state is dead (contradictory under current path hypotheses)
# Returns (cons 'dead st-bumped) | (cons 'alive st) | (cons 'kernel-err msg)
def xan_st_check_dead(st):
    r = xan_prove_refutation(al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1))
    if al_eq(head(r), sym("ok")):
        return cons(sym("dead"), xan_st_bump_vc(st, 0, 1))
    elif al_eq(head(r), sym("kernel-err")):
        return r
    else:
        return cons(sym("alive"), st)

# Prove a single linear inequality lin <= 0 on state st (by refuting -lin + 1 <= 0, i.e., lin >= 1)
def xan_vc_prove_le(st, lin, desc):
    neg_goal = xan_lin_add(xan_lin_neg(lin), xan_lin_const(1))
    r = xan_prove_refutation(cons(neg_goal, al_at(st, 3)), al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1))
    if al_eq(head(r), sym("ok")):
        return cons(True, xan_st_bump_vc(st, 1, 1))
    elif al_eq(head(r), sym("kernel-err")):
        return cons(None, tail(r))
    else:
        return xan_err_cat("Verification failed: could not prove ", desc)

# Prove integer non-zero (v != 0) by refuting v = 0
def xan_vc_prove_nz(st, vid, desc):
    hyps1 = cons(xan_lin_var(vid), cons(xan_lin_var_c(vid, -1), al_at(st, 3)))
    r = xan_prove_refutation(hyps1, al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1))
    if al_eq(head(r), sym("ok")):
        return cons(True, xan_st_bump_vc(st, 1, 1))
    elif al_eq(head(r), sym("kernel-err")):
        return cons(None, tail(r))
    else:
        return xan_err_cat("Verification failed: could not prove ", desc)

# Prove integer equality v1 = v2
def xan_vc_prove_int_eq(st, v1, v2, desc):
    return xan_let_ok((r1(xan_vc_prove_le(st, xan_lin_sub(xan_lin_var(v1), xan_lin_var(v2)), desc)))(), xan_vc_prove_le(r1, xan_lin_sub(xan_lin_var(v2), xan_lin_var(v1)), desc))

# Prove range lo <= vid <= hi
def xan_vc_prove_range(st, vid, lo, hi, desc):
    return xan_let_ok((r1(xan_vc_prove_le(st, xan_lin_add(xan_lin_var_c(vid, -1), xan_lin_const(lo)), (desc + " >= " + str(lo)))))(), xan_vc_prove_le(r1, xan_lin_add(xan_lin_var(vid), xan_lin_const((0 - hi))), (desc + " <= " + str(hi))))

# Prove all states in a list are dead (used for proving any boolean condition!)
def xan_vc_refute_all_states(sts, desc, vc_acc, cert_acc):
    if (sts is None):
        return cons(True, cons(vc_acc, cert_acc))
    else:
        st = head(sts)
        r = xan_prove_refutation(al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 0), al_at(st, 1))
        if al_eq(head(r), sym("ok")):
            return xan_vc_refute_all_states(tail(sts), desc, al_wrap((vc_acc + 1)), al_wrap((cert_acc + 1)))
        elif al_eq(head(r), sym("kernel-err")):
            return cons(None, tail(r))
        else:
            return xan_err_cat("Verification failed: could not prove ", desc)

# Filter out provably dead states from a list (with branch limit!)
def xan_vc_prune_states(sts, acc):
    if (sts is None):
        return cons(True, reverse(acc))
    else:
        dr = xan_st_check_dead(head(sts))
        if al_eq(head(dr), sym("kernel-err")):
            return cons(None, tail(dr))
        elif al_eq(head(dr), sym("dead")):
            return xan_vc_prune_states(tail(sts), acc)
        else:
            return xan_vc_prune_states(tail(sts), cons(tail(dr), acc))

# Filter out provably dead (value, kind, state) evaluation branches using the kernel-gated refuter.
def xan_vc_prune_branches(brs, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        br = head(brs)
        dr = xan_st_check_dead(al_at(br, 2))
        if al_eq(head(dr), sym("kernel-err")):
            return cons(None, tail(dr))
        elif al_eq(head(dr), sym("dead")):
            return xan_vc_prune_branches(tail(brs), acc)
        else:
            return xan_vc_prune_branches(tail(brs), cons([al_at(br, 0), al_at(br, 1), tail(dr)], acc))

# Global VC Environment accessors
# genv = (vec smap dmap vmap fnmap tsigs cg cur-fn cur-p-ids cur-decs cur-adt-ps inline-depth sopmap tctx)
# Return the struct declarations map from the global VC environment.
def xan_ge_smap(g):
    return al_at(g, 0)

# Return the ADT data declarations map from the global VC environment.
def xan_ge_dmap(g):
    return al_at(g, 1)

# Return the ADT variant-to-declaration map from the global VC environment.
def xan_ge_vmap(g):
    return al_at(g, 2)

# Return the parsed defun declarations map from the global VC environment.
def xan_ge_fnmap(g):
    return al_at(g, 3)

# Return the verified typed function signatures map from the global VC environment.
def xan_ge_tsigs(g):
    return al_at(g, 4)

# Return the pure function call graph from the global VC environment.
def xan_ge_cg(g):
    return al_at(g, 5)

# Return the currently verified function name (or nil in contract/equiv contexts to disable self-IH).
def xan_ge_cur_fn(g):
    return al_at(g, 6)

# Return the symbolic parameter term IDs of the currently verified function.
def xan_ge_cur_pids(g):
    return al_at(g, 7)

# Return the evaluated entry decreases-measure term IDs for the currently verified recursive function.
def xan_ge_cur_decs(g):
    return al_at(g, 8)

# Return the (param-index . term-id) list of ADT parameters used for structural termination.
def xan_ge_cur_adts(g):
    return al_at(g, 9)

# Return the current non-recursive callee inlining depth (capped at 4).
def xan_ge_idepth(g):
    return al_at(g, 10)

# Return the struct operator lookup table (make-S, S-f, S-with-f) from the global VC environment.
def xan_ge_sopmap(g):
    return al_at(g, 11)

# Return the type resolution context (vec tmap norm-amap tp-bind tp-set ep-set) from the global VC environment.
def xan_ge_tctx(g):
    return al_at(g, 12)

# Return type parameter kinds for annotations in the current function's expressions.
def xan_ge_tparams(g):
    tc = al_vec_get_or(g, 12, None)
    if (tc is None):
        return None
    else:
        return al_at(tc, 2)

# Change lexical type scope when entering a callee while preserving the verification context.
def xan_ge_with_scope(g, depth, tp_bind):
    otctx = al_vec_get_or(g, 12, None)
    ntctx = (
        None
        if (otctx is None)
        else [al_at(otctx, 0), al_at(otctx, 1), tp_bind, al_at(otctx, 3), al_at(otctx, 4)]
    )
    return [
        al_at(g, 0),
        al_at(g, 1),
        al_at(g, 2),
        al_at(g, 3),
        al_at(g, 4),
        al_at(g, 5),
        al_at(g, 6),
        al_at(g, 7),
        al_at(g, 8),
        al_at(g, 9),
        depth,
        al_at(g, 11),
        ntctx
    ]

# Clone the global VC environment for inlining a callee with updated depth and callee type context.
def xan_ge_with_inline(g, d, new_tctx):
    return [
        al_at(g, 0),
        al_at(g, 1),
        al_at(g, 2),
        al_at(g, 3),
        al_at(g, 4),
        al_at(g, 5),
        al_at(g, 6),
        al_at(g, 7),
        al_at(g, 8),
        al_at(g, 9),
        d,
        al_at(g, 11),
        new_tctx
    ]

# Clone the global VC environment for verifying a lambda body with self-recursion IH disabled.
def xan_ge_for_lambda(g):
    return [
        al_at(g, 0),
        al_at(g, 1),
        al_at(g, 2),
        al_at(g, 3),
        al_at(g, 4),
        al_at(g, 5),
        None,
        al_at(g, 7),
        None,
        al_at(g, 9),
        al_at(g, 10),
        al_at(g, 11),
        al_at(g, 12)
    ]

# Constrain vlen(vid) = N for a fixed-arity (tuple T1 ... TN) symbolic term.
def xan_st_assume_tuple_len(st, vid, tk):
    n = xan_proper_list_len(tail(tk))
    lr = xan_st_vlen(st, vid)
    return xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))))

# Resolve a raw type expression inside a function body (bind/mv-let/lambda) into (expanded-type . kind).
def xan_vc_resolve_local_kind(raw_ty, genv, allow_val, ctx):
    tctx = xan_ge_tctx(genv)
    tmap = al_at(tctx, 0)
    norm_amap = al_at(tctx, 1)
    tp_bind = al_at(tctx, 2)
    tp_set = al_at(tctx, 3)
    ep_set = al_at(tctx, 4)
    return xan_let_ok((exp(
        (
            xan_resolve_ret_type_expr(raw_ty, tmap, norm_amap, tp_set, ep_set, ctx)
            if al_truthy(allow_val)
            else xan_resolve_type_expr(raw_ty, tmap, norm_amap, tp_set, ep_set, ctx)
        )
    ))(), (cons(
        None,
        ("Verification error in " + ctx + ": future / (future T) is impure concurrency and fails closed")
    ) if al_truthy(xan_type_mentions_future_p(exp, xan_ge_smap(genv), xan_ge_dmap(genv), {})) else (
        lambda k:
            (
                cons(None, ("Unmodeled type in " + ctx + ": " + str(exp)))
                if (k is None)
                else cons(True, cons(exp, k))
            )
    )(xan_type_kind(exp, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind))))

# Build type-param binding map from formal tparams and actual type-arg kinds
def xan_bind_tparams(tps, ks, m):
    if ((tps is None) or (ks is None)):
        return m
    else:
        return xan_bind_tparams(tail(tps), tail(ks), map_put(m, head(tps), head(ks)))

# Unify formal type expression against actual kind to infer polymorphic type parameters (an unvalidated actual
# binds through its validated shape; trust is tracked on values, never inside type arguments).
def xan_unify_one(fty, ak0, tp_set, bind):
    ak = xan_strip_utd(ak0)
    if (symbolp(fty) and (fty in tp_set)):
        if (fty in bind):
            prev = bind.get(fty)
            if al_truthy(xan_kind_compat_p(ak, prev)):
                return cons(True, bind)
            elif (al_eq(prev, sym("empty-list")) and al_truthy(xan_list_kind_p(ak))):
                return cons(True, map_put(bind, fty, ak))
            elif (al_eq(prev, sym("null")) and
                (al_truthy(xan_list_kind_p(ak)) or al_truthy(xan_opt_kind_p(ak)) or al_eq(ak, sym("bool")))):
                return cons(True, map_put(bind, fty, ak))
            else:
                return cons(None, None)
        else:
            return cons(True, map_put(bind, fty, ak))
    elif (pairp(fty) and al_truthy(xan_proper_list_p(fty)) and symbolp(head(fty))):
        hs = string_downcase(str(head(fty)))
        n = xan_proper_list_len(fty)
        if (al_equal(hs, "?") and al_num_eq(n, 2)):
            if al_truthy(xan_opt_kind_p(ak)):
                return xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
            elif al_eq(ak, sym("null")):
                return cons(True, bind)
            else:
                return xan_unify_one(head(tail(fty)), ak, tp_set, bind)
        elif (al_equal(hs, "tuple") and (n >= 2) and al_truthy(xan_tuple_kind_p(ak))):
            return xan_unify_list(tail(fty), tail(ak), tp_set, bind)
        elif (al_equal(hs, "values") and (n >= 2) and al_truthy(xan_values_kind_p(ak))):
            return xan_unify_list(tail(fty), tail(ak), tp_set, bind)
        elif (al_equal(hs, "list") and al_num_eq(n, 2) and pairp(ak) and al_eq(head(ak), sym("list"))):
            return xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
        elif ((al_equal(hs, "vec") or al_equal(hs, "!vec")) and
            al_num_eq(n, 2) and
            pairp(ak) and
            al_eq(head(ak), sym("vec"))):
            return xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
        elif (al_equal(hs, "pvec") and al_num_eq(n, 2) and pairp(ak) and al_eq(head(ak), sym("pvec"))):
            return xan_unify_one(head(tail(fty)), tail(ak), tp_set, bind)
        elif ((al_equal(hs, "map") or al_equal(hs, "!map")) and
            al_num_eq(n, 3) and
            pairp(ak) and
            al_eq(head(ak), sym("map")) and
            pairp(tail(ak))):
            return xan_let_ok((b1(xan_unify_one(nth(1, fty), head(tail(ak)), tp_set, bind)))(), xan_unify_one(nth(2, fty), tail(tail(ak)), tp_set, b1))
        elif (al_equal(hs, "pair") and
            al_num_eq(n, 3) and
            pairp(ak) and
            al_eq(head(ak), sym("pair")) and
            pairp(tail(ak))):
            return xan_let_ok((b1(xan_unify_one(nth(1, fty), head(tail(ak)), tp_set, bind)))(), xan_unify_one(nth(2, fty), tail(tail(ak)), tp_set, b1))
        elif (al_equal(hs, "fn") and
            (al_num_eq(n, 3) or al_num_eq(n, 4)) and
            al_truthy(xan_proper_list_p(nth(1, fty))) and
            pairp(ak) and
            (al_eq(head(ak), sym("fn")) or al_eq(head(ak), sym("fn-eff")))):
            ak_body = (tail(tail(ak)) if al_eq(head(ak), sym("fn-eff")) else tail(ak))
            if pairp(ak_body):
                return xan_let_ok((b1(xan_unify_list(nth(1, fty), head(ak_body), tp_set, bind)))(), xan_unify_one(nth(2, fty), tail(ak_body), tp_set, b1))
            else:
                return cons(True, bind)
        elif (pairp(ak) and
            (al_eq(head(ak), sym("struct")) or al_eq(head(ak), sym("data"))) and
            al_eq(head(fty), head(tail(ak)))):
            return xan_unify_list(tail(fty), tail(tail(ak)), tp_set, bind)
        else:
            return cons(True, bind)
    else:
        return cons(True, bind)

# Pointwise-unify formal field types against actual argument kinds to infer generic type parameters.
def xan_unify_list(ftys, aks, tp_set, bind):
    if ((ftys is None) and (aks is None)):
        return cons(True, bind)
    elif ((ftys is None) or (aks is None)):
        return cons(None, None)
    else:
        return xan_let_ok((r(xan_unify_one(head(ftys), head(aks), tp_set, bind)))(), xan_unify_list(tail(ftys), tail(aks), tp_set, r))

# Extract the list of raw field type expressions from (field-name . field-type) specs.
def xan_extract_field_types(fspecs, acc):
    if (fspecs is None):
        return reverse(acc)
    else:
        return xan_extract_field_types(tail(fspecs), cons(tail(head(fspecs)), acc))

# Resolve every formal type parameter against a unification map, failing if any remains unconstrained.
def xan_resolve_tp_args(tps, bind, acc):
    if (tps is None):
        return cons(True, reverse(acc))
    elif (head(tps) in bind):
        return xan_resolve_tp_args(tail(tps), bind, cons(bind.get(head(tps)), acc))
    else:
        return cons(None, None)

# Lookup struct op kind: returns nil or (vec 'make sname) | (vec 'get sname fidx fty) | (vec 'with sname fidx fty)
def xan_lookup_struct_op(sym_2, smap, snames):
    if (snames is None):
        return None
    else:
        sn = head(snames)
        sstr = string_downcase(str(sn))
        srec = smap.get(sn)
        fields = al_at(srec, 1)
        if al_eq(sym_2, sym_2(("make-" + sstr))):
            return [sym("make"), sn, srec]
        else:
            fr = xan_lookup_struct_field_op(sym_2, sstr, sn, srec, fields, 0)
            if (not (fr is None)):
                return fr
            else:
                return xan_lookup_struct_op(sym_2, smap, tail(snames))

# Match a symbol against a struct's generated field accessor (S-f) or updater (S-with-f) names.
def xan_lookup_struct_field_op(sym_2, sstr, sn, srec, fields, idx):
    if (fields is None):
        return None
    else:
        f = head(fields)
        fstr = string_downcase(str(head(f)))
        if al_eq(sym_2, sym_2((sstr + "-" + fstr))):
            return [sym("get"), sn, srec, idx, tail(f)]
        elif al_eq(sym_2, sym_2((sstr + "-with-" + fstr))):
            return [sym("with"), sn, srec, idx, tail(f)]
        else:
            return xan_lookup_struct_field_op(sym_2, sstr, sn, srec, tail(fields), al_wrap((idx + 1)))

# Evaluate a list of argument expressions sequentially across branches
# Returns (cons t (list (vec arg-ids arg-kinds st))) | (cons nil err)
# Evaluate argument expressions with optional per-argument expected kinds (bidirectional inference)
def xan_vc_eval_args_typed(args, exp_ks, env, st, genv):
    return xan_vc_eval_args_typed_loop(args, exp_ks, env, [[None, None, st]], genv)

# Sequentially symbolically evaluate argument expressions across live branches with a 128-branch explosion cap.
def xan_vc_eval_args_typed_loop(args: list[Any], exp_ks: list[Any], env, acc_brs, genv):
    if (args is None):
        return cons(True, xan_vc_rev_arg_brs(acc_brs, None))
    else:
        ek = al_list_head_or(exp_ks, None)
        next_eks = (tail(exp_ks) if pairp(exp_ks) else None)
        return xan_let_ok((r(xan_vc_eval_args_step_k(head(args), ek, env, acc_brs, genv, None)))(), (
            cons(None, "Verification failed: branch explosion limit (128) exceeded")
            if (xan_proper_list_len(r) > 128)
            else xan_vc_eval_args_typed_loop(tail(args), next_eks, env, r, genv)
        ))

# Evaluate one argument expression with its expected kind across all currently accumulated branches.
def xan_vc_eval_args_step_k(arg, ek, env, brs, genv, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        return xan_let_ok((er(xan_vc_eval(arg, env, al_at(b, 2), genv, ek)))(nacc(xan_vc_append_arg_results(er, al_at(b, 0), al_at(b, 1), acc))), xan_vc_eval_args_step_k(arg, ek, env, tail(brs), genv, nacc))

# Derive bidirectional expected field kinds for an ADT constructor call from an outer expected data kind.
def xan_vc_expected_adt_arg_ks(cname, genv, exp_k):
    vrec = xan_ge_vmap(genv).get(cname)
    dname = al_at(vrec, 0)
    fspecs = al_at(vrec, 2)
    if (pairp(exp_k) and al_eq(head(exp_k), sym("data")) and al_eq(head(tail(exp_k)), dname)):
        drec = xan_ge_dmap(genv).get(dname)
        tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(exp_k)), {})
        fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None)
        if al_truthy(head(fkr)):
            return tail(fkr)
        else:
            return None
    else:
        return None

# Derive bidirectional expected field kinds for a make-S call from an outer expected struct kind.
def xan_vc_expected_struct_arg_ks(sinfo, genv, exp_k):
    if al_eq(al_at(sinfo, 0), sym("make")):
        sn = al_at(sinfo, 1)
        srec = al_at(sinfo, 2)
        fspecs = al_at(srec, 1)
        if (pairp(exp_k) and al_eq(head(exp_k), sym("struct")) and al_eq(head(tail(exp_k)), sn)):
            tp_bind = xan_bind_tparams(al_at(srec, 0), tail(tail(exp_k)), {})
            fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None)
            if al_truthy(head(fkr)):
                return tail(fkr)
            else:
                return None
        else:
            return None
    else:
        return None

# Symbolically evaluate a call's argument list without bidirectional expected kinds.
def xan_vc_eval_args(args, env, st, genv):
    return xan_vc_eval_args_typed(args, None, env, st, genv)

# Untyped-expectation sequential argument evaluator enforcing the 128-branch cap.
def xan_vc_eval_args_loop(args, env, acc_brs, genv):
    if (args is None):
        return cons(True, xan_vc_rev_arg_brs(acc_brs, None))
    else:
        return xan_let_ok((r(xan_vc_eval_args_step(head(args), env, acc_brs, genv, None)))(), (
            cons(None, "Verification failed: branch explosion limit (128) exceeded")
            if (xan_proper_list_len(r) > 128)
            else xan_vc_eval_args_loop(tail(args), env, r, genv)
        ))

# Reverse accumulated per-branch argument ID and kind lists back into left-to-right argument order.
def xan_vc_rev_arg_brs(brs, acc):
    if (brs is None):
        return reverse(acc)
    else:
        b = head(brs)
        return xan_vc_rev_arg_brs(tail(brs), cons([reverse(al_at(b, 0)), reverse(al_at(b, 1)), al_at(b, 2)], acc))

# Evaluate one argument expression without an expected kind across all current branches.
def xan_vc_eval_args_step(arg, env, brs, genv, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        return xan_let_ok((er(xan_vc_eval(arg, env, al_at(b, 2), genv, None)))(nacc(xan_vc_append_arg_results(er, al_at(b, 0), al_at(b, 1), acc))), xan_vc_eval_args_step(arg, env, tail(brs), genv, nacc))

# Extend accumulated argument ID/kind prefixes with each branch, rejecting multi-value (values ...) args.
def xan_vc_append_arg_results(res_brs, prev_ids, prev_ks, acc):
    if (res_brs is None):
        return cons(True, acc)
    else:
        rb = head(res_brs)
        if al_truthy(xan_values_kind_p(al_at(rb, 1))):
            return cons(None, "Multi-value (values ...) cannot be used in a single-value argument position")
        else:
            return xan_vc_append_arg_results(tail(res_brs), prev_ids, prev_ks, cons([cons(al_at(rb, 0), prev_ids), cons(al_at(rb, 1), prev_ks), al_at(rb, 2)], acc))

# Prove predicate pred holds on state st -> (cons t st-bumped) | (cons nil err)
def xan_vc_prove_pred(pred, env, st, genv, desc):
    return xan_let_ok((cr(xan_vc_eval_cond(pred, env, st, genv)))(), (
        lambda fsts:
            xan_let_ok((counts(xan_vc_refute_all_states(fsts, desc, 0, 0)))(), cons(True, xan_st_bump_vc(st, (1 if al_num_eq(head(counts), 0) else head(counts)), tail(counts))))
    )(tail(cr)))

# Assume predicate pred holds on a list of states -> (cons t true-states) | (cons nil err)
def xan_vc_assume_pred_list(pred, env, sts, genv, acc):
    if (sts is None):
        return xan_vc_prune_states(reverse(acc), None)
    else:
        return xan_let_ok((cr(xan_vc_eval_cond(pred, env, head(sts), genv)))(), xan_vc_assume_pred_list(pred, env, tail(sts), genv, xan_rev_append(head(cr), acc)))

# Progressively assume a sequence of contract precondition predicates, pruning dead states after each.
def xan_vc_assume_preds(preds, env, sts, genv):
    if (preds is None):
        return cons(True, sts)
    else:
        return xan_let_ok((r(xan_vc_assume_pred_list(head(preds), env, sts, genv, None)))(), xan_vc_assume_preds(tail(preds), env, r, genv))

# Prove every predicate in a contract clause list (requires or ensures) holds on a symbolic state.
def xan_vc_prove_preds_on_st(preds, env, st, genv, ctx):
    if (preds is None):
        return cons(True, st)
    else:
        return xan_let_ok((r(xan_vc_prove_pred(head(preds), env, st, genv, ctx)))(), xan_vc_prove_preds_on_st(tail(preds), env, r, genv, ctx))

# Evaluate a condition expression into (cons t (cons true-states false-states)) | (cons nil err)
def xan_vc_eval_cond(expr, env, st, genv):
    if al_eq(expr, True):
        return cons(True, cons([st], None))
    elif (expr is None):
        return cons(True, cons(None, [st]))
    elif symbolp(expr):
        if (not (expr in env)):
            return xan_err_cat("Unbound variable in condition: ", str(expr))
        else:
            bk = env.get(expr)
            vid = head(bk)
            k = tail(bk)
            if (not al_truthy(xan_boolish_kind_p(k))):
                return xan_err_cat("Non-bool variable used as condition: ", str(expr))
            else:
                return xan_let_ok((t_pr(xan_vc_prune_states([xan_st_add_tne(st, vid, xan_st_false_id())], None)))(f_pr(xan_vc_prune_states([xan_st_add_teq(st, vid, xan_st_false_id())], None))), cons(True, cons(t_pr, f_pr)))
    elif (pairp(expr) and al_truthy(xan_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        alen = xan_proper_list_len(args)
        if (hd in env):
            return cons(None, ("Hygiene violation: cannot call local variable '" + str(hd) + "' in condition"))
        elif al_eq(hd, sym("not")):
            if (not al_num_eq(alen, 1)):
                return xan_err_cat("Arity error: 'not' expects 1 argument, got ", str(alen))
            else:
                return xan_let_ok((r(xan_vc_eval_cond(head(args), env, st, genv)))(), cons(True, cons(tail(r), head(r))))
        elif al_eq(hd, sym("and")):
            return xan_vc_cond_and(args, env, [st], None, genv)
        elif al_eq(hd, sym("or")):
            return xan_vc_cond_or(args, env, None, [st], genv)
        elif (al_eq(hd, sym("<")) or
            al_eq(hd, sym("<=")) or
            al_eq(hd, sym(">")) or
            al_eq(hd, sym(">=")) or
            al_eq(hd, sym("=")) or
            al_eq(hd, sym("fx<")) or
            al_eq(hd, sym("fx<=")) or
            al_eq(hd, sym("fx>")) or
            al_eq(hd, sym("fx>=")) or
            al_eq(hd, sym("fx="))):
            if (not al_num_eq(alen, 2)):
                return cons(None, ("Arity error: '" + str(hd) + "' expects 2 arguments, got " + str(alen)))
            else:
                is_fx = (
                    al_eq(hd, sym("fx<")) or
                    (
                        al_eq(hd, sym("fx<=")) or
                        (al_eq(hd, sym("fx>")) or (al_eq(hd, sym("fx>=")) or al_eq(hd, sym("fx="))))
                    )
                )
                return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_cond_cmp_brs(hd, is_fx, ar, None, None))
        elif al_eq(hd, sym("equal")):
            if (not al_num_eq(alen, 2)):
                return xan_err_cat("Arity error: 'equal' expects 2 arguments, got ", str(alen))
            else:
                return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_cond_equal_brs(ar, genv, None, None))
        elif al_eq(hd, sym("eq")):
            if (not al_num_eq(alen, 2)):
                return xan_err_cat("Arity error: 'eq' expects 2 arguments, got ", str(alen))
            else:
                return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_cond_eq_brs(ar, None, None))
        elif (al_eq(hd, sym("null")) or al_eq(hd, sym("pairp"))):
            if (not al_num_eq(alen, 1)):
                return cons(None, ("Arity error: '" + str(hd) + "' expects 1 argument, got " + str(alen)))
            else:
                return xan_let_ok((ar(xan_vc_eval(head(args), env, st, genv, None)))(), xan_vc_cond_list_pred(hd, ar, None, None))
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
            if (alen < 2):
                return cons(None, ("Malformed " + str(hd) + " in condition"))
            else:
                return xan_let_ok((br(xan_vc_eval_let_binds(head(args), env, [cons(env, st)], al_eq(hd, sym("let*")), genv)))(), xan_vc_cond_over_env_sts(tail(args), br, genv, None, None))
        else:
            return xan_let_ok((er(xan_vc_eval(expr, env, st, genv, sym("bool"))))(), xan_vc_cond_from_bool_brs(er, None, None))
    else:
        return cons(None, "Unsupported expression in boolean condition")

# Extract bare states from a list of (env . state) pairs.
def xan_vc_ests_states(ests, acc):
    if (ests is None):
        return reverse(acc)
    else:
        return xan_vc_ests_states(tail(ests), cons(tail(head(ests)), acc))

# Symbolically split states across short-circuiting (and ...), narrowing non-null vars across conjuncts.
def xan_vc_cond_and_ests(args, tests, fsts, genv):
    if ((args is None) or (tests is None)):
        return cons(True, cons(xan_vc_ests_states(tests, None), fsts))
    else:
        return xan_let_ok((r(xan_vc_cond_map_ests(head(args), tests, genv, None, None)))(), xan_vc_cond_and_ests(tail(args), head(r), xan_append_fast(fsts, xan_vc_ests_states(tail(r), None)), genv))

# Symbolically split states across short-circuiting (and ...), collecting surviving true and false path sets.
def xan_vc_cond_and(args, env, tsts, fsts, genv):
    return xan_vc_cond_and_ests(args, xan_vc_tag_env(env, tsts, None), fsts, genv)

# Symbolically split states across short-circuiting (or ...), narrowing non-null vars across falsy disjuncts.
def xan_vc_cond_or_ests(args, tsts, fests, genv):
    if ((args is None) or (fests is None)):
        return cons(True, cons(tsts, xan_vc_ests_states(fests, None)))
    else:
        return xan_let_ok((r(xan_vc_cond_map_ests(head(args), fests, genv, None, None)))(), xan_vc_cond_or_ests(tail(args), xan_append_fast(tsts, xan_vc_ests_states(head(r), None)), tail(r), genv))

# Symbolically split states across short-circuiting (or ...), collecting surviving true and false path sets.
def xan_vc_cond_or(args, env, tsts, fsts, genv):
    return xan_vc_cond_or_ests(args, tsts, xan_vc_tag_env(env, fsts, None), genv)

# Evaluate a boolean predicate across a list of states and partition into true- and false-state lists.
def xan_vc_cond_map_list(pred, env, sts, genv, tacc, facc):
    if (sts is None):
        return cons(True, cons(reverse(tacc), reverse(facc)))
    else:
        return xan_let_ok((r(xan_vc_eval_cond(pred, env, head(sts), genv)))(), xan_vc_cond_map_list(pred, env, tail(sts), genv, xan_rev_append(head(r), tacc), xan_rev_append(tail(r), facc)))

# Evaluate a let/let* body as a boolean condition across each bound (env . state) branch.
def xan_vc_cond_over_env_sts(body, ests, genv, tacc, facc):
    if (ests is None):
        return cons(True, cons(reverse(tacc), reverse(facc)))
    else:
        es = head(ests)
        env1 = head(es)
        st1 = tail(es)
        if (tail(body) is None):
            return xan_let_ok((r(xan_vc_eval_cond(head(body), env1, st1, genv)))(), xan_vc_cond_over_env_sts(body, tail(ests), genv, xan_rev_append(head(r), tacc), xan_rev_append(tail(r), facc)))
        else:
            return xan_let_ok((er(xan_vc_eval_progn(body, env1, st1, genv, sym("bool"))))(fr(xan_vc_cond_from_bool_brs(er, None, None))), xan_vc_cond_over_env_sts(body, tail(ests), genv, xan_rev_append(head(fr), tacc), xan_rev_append(tail(fr), facc)))

# Split bool-valued expression branches into truthy (val != nil) and falsy (val = nil) path states.
def xan_vc_cond_from_bool_brs(brs, tacc, facc):
    if (brs is None):
        return xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(True, cons(tp, fp)))
    else:
        b = head(brs)
        vid = al_at(b, 0)
        k = al_at(b, 1)
        st = al_at(b, 2)
        if (not al_truthy(xan_boolish_kind_p(k))):
            return xan_err_cat("Expected bool expression in condition, got ", str(k))
        else:
            return xan_vc_cond_from_bool_brs(tail(brs), cons(xan_st_add_tne(st, vid, xan_st_false_id()), tacc), cons(xan_st_add_teq(st, vid, xan_st_false_id()), facc))

# Admissible int operand kinds for a comparison (or a validated-result arithmetic op): both validated, or exactly
# one unvalidated and non-fx (the runtime traps on any non-integer operand there, so exact integer semantics hold).
def xan_int_operands_ok_p(ka, kb, is_fx):
    return (
        True
        if (al_eq(ka, sym("int")) and al_eq(kb, sym("int")))
        else (
            al_or(
                (xan_utd_int_p(kb) if al_eq(ka, sym("int")) else None),
                lambda: (al_eq(kb, sym("int")) if al_truthy(xan_utd_int_p(ka)) else None)
            )
            if (not al_truthy(is_fx))
            else None
        )
    )

# Result kind of a non-fx int arithmetic op, or nil when inadmissible: two unvalidated operands give an unvalidated
# result (float + float does not trap), any validated operand gives a validated int (mixed operands trap).
def xan_arith_result_kind(ka, kb, is_fx):
    if al_truthy(xan_int_operands_ok_p(ka, kb, is_fx)):
        return sym("int")
    elif ((not al_truthy(is_fx)) and al_truthy(xan_utd_int_p(ka)) and al_truthy(xan_utd_int_p(kb))):
        return cons(sym("utd"), sym("int"))
    else:
        return None

# Split numeric comparison branches (<, <=, >, >=, =, fx*) into true/false linear constraints, proving fixnum bounds on fx*.
def xan_vc_cond_cmp_brs(op, is_fx, brs, tacc, facc):
    if (brs is None):
        return xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(True, cons(tp, fp)))
    else:
        b = head(brs)
        a = nth(0, al_at(b, 0))
        v2 = nth(1, al_at(b, 0))
        ka = nth(0, al_at(b, 1))
        kb = nth(1, al_at(b, 1))
        st0 = al_at(b, 2)
        if (not al_truthy(xan_int_operands_ok_p(ka, kb, is_fx))):
            return cons(
                None,
                ("Numeric comparison '" + str(op) + "' requires int operands, got " + str(ka) + " and " + str(kb))
            )
        else:
            return xan_let_ok((sr(
                (
                    xan_let_ok((r1(xan_vc_prove_range(st0, a, xan_fx_min(), xan_fx_max(), (str(op) + " lhs fixnum"))))(), xan_vc_prove_range(r1, v2, xan_fx_min(), xan_fx_max(), (str(op) + " rhs fixnum")))
                    if al_truthy(is_fx)
                    else cons(True, st0)
                )
            ))(), (
                lambda st, d_ab, d_ba:
                    (xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), tacc), cons(xan_st_add_le(st, d_ba), facc)) if (al_eq(op, sym("<")) or al_eq(op, sym("fx<"))) else (xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, d_ab), tacc), cons(xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))), facc)) if (al_eq(op, sym("<=")) or al_eq(op, sym("fx<="))) else (xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))), tacc), cons(xan_st_add_le(st, d_ab), facc)) if (al_eq(op, sym(">")) or al_eq(op, sym("fx>"))) else (xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_le(st, d_ba), tacc), cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)) if (al_eq(op, sym(">=")) or al_eq(op, sym("fx>="))) else xan_vc_cond_cmp_brs(op, is_fx, tail(brs), cons(xan_st_add_teq(st, a, v2), tacc), cons(
                        xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))),
                        cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)
                    ))))))
            )(sr, xan_lin_sub(xan_lin_var(a), xan_lin_var(v2)), xan_lin_sub(xan_lin_var(v2), xan_lin_var(a))))

# Coinductive check: does kind k have exact mathematical equality (no IEEE-754 floats or untyped containers)?
def xan_kind_list_decidable_eq_p(ks, smap, dmap, seen):
    if (ks is None):
        return True
    elif al_truthy(xan_kind_decidable_eq_p(head(ks), smap, dmap, seen)):
        return xan_kind_list_decidable_eq_p(tail(ks), smap, dmap, seen)
    else:
        return None

# Coinductively check that every field of every variant of an ADT supports exact mathematical equality.
def xan_data_variants_decidable_eq_p(vs, tp_bind, smap, dmap, seen):
    if (vs is None):
        return True
    else:
        fkr = xan_vc_field_kinds(tail(head(vs)), smap, dmap, tp_bind, None)
        if (al_truthy(head(fkr)) and al_truthy(xan_kind_list_decidable_eq_p(tail(fkr), smap, dmap, seen))):
            return xan_data_variants_decidable_eq_p(tail(vs), tp_bind, smap, dmap, seen)
        else:
            return None

# Coinductively decide whether a semantic kind has exact equality (forbidding IEEE-754 floats and untyped containers).
def xan_kind_decidable_eq_p(k, smap, dmap, seen):
    if (al_eq(k, sym("int")) or
        al_eq(k, sym("bool")) or
        al_eq(k, sym("str")) or
        al_eq(k, sym("sym")) or
        al_eq(k, sym("empty-list")) or
        al_eq(k, sym("i64vec")) or
        al_eq(k, sym("i32vec")) or
        al_eq(k, sym("u8vec"))):
        return True
    elif (al_eq(k, sym("float")) or
        al_eq(k, sym("f32vec")) or
        al_eq(k, sym("f64vec")) or
        al_eq(k, sym("vec")) or
        al_eq(k, sym("map")) or
        al_eq(k, sym("list"))):
        return None
    elif (pairp(k) and al_eq(head(k), sym("list"))):
        return xan_kind_decidable_eq_p(tail(k), smap, dmap, seen)
    elif (pairp(k) and al_eq(head(k), sym("opt"))):
        return xan_kind_decidable_eq_p(tail(k), smap, dmap, seen)
    elif (pairp(k) and al_eq(head(k), sym("pair"))):
        return (
            xan_kind_decidable_eq_p(tail(tail(k)), smap, dmap, seen)
            if al_truthy(xan_kind_decidable_eq_p(head(tail(k)), smap, dmap, seen))
            else None
        )
    elif (pairp(k) and (al_eq(head(k), sym("tuple")) or al_eq(head(k), sym("values")))):
        return xan_kind_list_decidable_eq_p(tail(k), smap, dmap, seen)
    elif (pairp(k) and al_eq(head(k), sym("struct"))):
        key = str(k)
        if (key in seen):
            return True
        elif (not (head(tail(k)) in smap)):
            return None
        else:
            srec = smap.get(head(tail(k)))
            tp_bind = xan_bind_tparams(al_at(srec, 0), tail(tail(k)), {})
            fkr = xan_vc_field_kinds(al_at(srec, 1), smap, dmap, tp_bind, None)
            return (
                xan_kind_list_decidable_eq_p(tail(fkr), smap, dmap, map_put(seen, key, True))
                if al_truthy(head(fkr))
                else None
            )
    elif (pairp(k) and al_eq(head(k), sym("data"))):
        key = str(k)
        if (key in seen):
            return True
        elif (not (head(tail(k)) in dmap)):
            return None
        else:
            drec = dmap.get(head(tail(k)))
            tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(k)), {})
            return xan_data_variants_decidable_eq_p(al_at(drec, 1), tp_bind, smap, dmap, map_put(seen, key, True))
    else:
        return None

# May runtime `equal` on validated values of kind k be modelled as term equality? Only for scalars: elements,
# fields and payloads are never checked (NaN, floats, forged slots), so structural equal can be non-reflexive.
def xan_kind_runtime_equal_p(k):
    return (
        al_eq(k, sym("int")) or
        (
            al_eq(k, sym("bool")) or
            (
                al_eq(k, sym("str")) or
                (
                    al_eq(k, sym("sym")) or
                    (
                        al_eq(k, sym("empty-list")) or
                        (al_eq(k, sym("i64vec")) or (al_eq(k, sym("i32vec")) or al_eq(k, sym("u8vec"))))
                    )
                )
            )
        )
    )

# Split (equal a b) branches into equality and disequality states, failing closed on floats or mismatched types.
def xan_vc_cond_equal_brs(brs, genv, tacc, facc):
    if (brs is None):
        return xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(True, cons(tp, fp)))
    else:
        b = head(brs)
        a = nth(0, al_at(b, 0))
        v2 = nth(1, al_at(b, 0))
        ka = nth(0, al_at(b, 1))
        kb = nth(1, al_at(b, 1))
        st = al_at(b, 2)
        if (al_truthy(xan_utd_p(ka)) or al_truthy(xan_utd_p(kb))):
            return cons(
                None,
                ("equal is unmodeled on an unvalidated value (container element, ADT payload, generic field or bool): " + str(ka) + " / " + str(kb))
            )
        elif ((al_eq(ka, sym("bool")) or al_eq(ka, sym("null"))) and
            (al_eq(kb, sym("bool")) or al_eq(kb, sym("null")))):
            return xan_vc_cond_equal_brs(tail(brs), genv, cons(xan_st_add_teq(st, a, v2), tacc), cons(xan_st_add_tne(st, a, v2), facc))
        elif (not (al_truthy(xan_kind_compat_p(ka, kb)) or al_truthy(xan_kind_compat_p(kb, ka)))):
            return cons(None, ("equal requires matching types, got " + str(ka) + " and " + str(kb)))
        elif (not ((al_eq(ka, sym("empty-list")) and al_truthy(xan_list_kind_p(kb))) or
            (al_eq(kb, sym("empty-list")) and al_truthy(xan_list_kind_p(ka))) or
            (al_truthy(xan_kind_runtime_equal_p(ka)) and al_truthy(xan_kind_runtime_equal_p(kb))))):
            return cons(None, ("equal is unmodeled on float/container/struct/ADT type: " + str(ka) + " / " + str(kb)))
        elif al_eq(ka, sym("int")):
            d_ab = xan_lin_sub(xan_lin_var(a), xan_lin_var(v2))
            d_ba = xan_lin_sub(xan_lin_var(v2), xan_lin_var(a))
            return xan_vc_cond_equal_brs(tail(brs), genv, cons(xan_st_add_teq(st, a, v2), tacc), cons(
                xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))),
                cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)
            ))
        else:
            return xan_vc_cond_equal_brs(tail(brs), genv, cons(xan_st_add_teq(st, a, v2), tacc), cons(xan_st_add_tne(st, a, v2), facc))

# Split (eq a b) branches safely on proven 61-bit fixnums, booleans, and symbols, rejecting heap/BigInt eq.
def xan_vc_cond_eq_brs(brs, tacc, facc):
    if (brs is None):
        return xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(True, cons(tp, fp)))
    else:
        b = head(brs)
        a = nth(0, al_at(b, 0))
        v2 = nth(1, al_at(b, 0))
        ka = nth(0, al_at(b, 1))
        kb = nth(1, al_at(b, 1))
        st0 = al_at(b, 2)
        if (al_eq(ka, sym("int")) and al_eq(kb, sym("int"))):
            return xan_let_ok((r1(xan_vc_prove_range(st0, a, xan_fx_min(), xan_fx_max(), "eq lhs fixnum")))(r2(xan_vc_prove_range(r1, v2, xan_fx_min(), xan_fx_max(), "eq rhs fixnum"))), (
                lambda st, d_ab, d_ba:
                    xan_vc_cond_eq_brs(tail(brs), cons(xan_st_add_teq(st, a, v2), tacc), cons(
                        xan_st_add_le(st, xan_lin_add(d_ba, xan_lin_const(1))),
                        cons(xan_st_add_le(st, xan_lin_add(d_ab, xan_lin_const(1))), facc)
                    ))
            )(r2, xan_lin_sub(xan_lin_var(a), xan_lin_var(v2)), xan_lin_sub(xan_lin_var(v2), xan_lin_var(a))))
        elif (((al_eq(ka, sym("bool")) or al_eq(ka, sym("null"))) and
                (al_eq(kb, sym("bool")) or al_eq(kb, sym("null")))) or
            (al_eq(ka, sym("sym")) and al_eq(kb, sym("sym")))):
            return xan_vc_cond_eq_brs(tail(brs), cons(xan_st_add_teq(st0, a, v2), tacc), cons(xan_st_add_tne(st0, a, v2), facc))
        else:
            return cons(None, ("eq is unmodeled/unsafe on heap or mismatched types: " + str(ka) + ", " + str(kb)))

# Return true if a validated kind can never hold runtime nil (so (null x) is always false).
def xan_nonnull_validated_kind_p(k):
    if (al_eq(k, sym("int")) or
        al_eq(k, sym("float")) or
        al_eq(k, sym("str")) or
        al_eq(k, sym("sym")) or
        al_eq(k, sym("slice")) or
        al_eq(k, sym("pid")) or
        al_eq(k, sym("i64vec")) or
        al_eq(k, sym("i32vec")) or
        al_eq(k, sym("u8vec")) or
        al_eq(k, sym("f32vec")) or
        al_eq(k, sym("f64vec")) or
        al_eq(k, sym("vec")) or
        al_eq(k, sym("pvec")) or
        al_eq(k, sym("map")) or
        al_eq(k, sym("pair")) or
        al_eq(k, sym("fn"))):
        return True
    elif pairp(k):
        tag = head(k)
        return (
            al_eq(tag, sym("vec")) or
            (
                al_eq(tag, sym("pvec")) or
                (
                    al_eq(tag, sym("map")) or
                    (
                        al_eq(tag, sym("pair")) or
                        (
                            al_eq(tag, sym("fn")) or
                            (
                                al_eq(tag, sym("fn-eff")) or
                                (al_eq(tag, sym("tuple")) or (al_eq(tag, sym("struct")) or al_eq(tag, sym("data"))))
                            )
                        )
                    )
                )
            )
        )
    else:
        return None

# Split (null x) and (pairp x) branches using exact list-length, nullable (? T), or bool nil constraints.
def xan_vc_cond_list_pred(op, brs, tacc, facc):
    if (brs is None):
        return xan_let_ok((tp(xan_vc_prune_states(reverse(tacc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(True, cons(tp, fp)))
    else:
        b = head(brs)
        vid = al_at(b, 0)
        k = al_at(b, 1)
        st = al_at(b, 2)
        if (al_eq(op, sym("null")) and al_eq(k, sym("null"))):
            return xan_vc_cond_list_pred(op, tail(brs), cons(st, tacc), facc)
        elif (al_eq(op, sym("pairp")) and al_eq(k, sym("null"))):
            return xan_vc_cond_list_pred(op, tail(brs), tacc, cons(st, facc))
        elif (al_eq(op, sym("null")) and al_truthy(xan_boolish_kind_p(k))):
            return xan_vc_cond_list_pred(op, tail(brs), cons(xan_st_add_teq(st, vid, xan_st_false_id()), tacc), cons(xan_st_add_tne(st, vid, xan_st_false_id()), facc))
        elif (al_eq(op, sym("null")) and
            (al_truthy(xan_opt_kind_p(k)) or
                (al_truthy(xan_utd_p(k)) and al_truthy(xan_opt_kind_p(tail(k)))))):
            bk = xan_strip_utd(k)
            nlr = xan_st_lit(st, None, bk)
            nid = head(nlr)
            s1 = tail(nlr)
            return xan_vc_cond_list_pred(op, tail(brs), cons(xan_st_add_teq(s1, vid, nid), tacc), cons(xan_st_add_tne(s1, vid, nid), facc))
        elif (al_eq(op, sym("null")) and al_truthy(xan_nonnull_validated_kind_p(k))):
            return xan_vc_cond_list_pred(op, tail(brs), tacc, cons(st, facc))
        elif al_truthy(xan_list_kind_p(k)):
            lr = xan_st_vlen(st, vid)
            lid = head(lr)
            s1 = tail(lr)
            eq0 = xan_st_add_eq_int(s1, xan_lin_var(lid))
            ge1 = xan_st_add_le(s1, xan_lin_add(xan_lin_var_c(lid, -1), xan_lin_const(1)))
            if al_eq(op, sym("null")):
                return xan_vc_cond_list_pred(op, tail(brs), cons(eq0, tacc), cons(ge1, facc))
            else:
                return xan_vc_cond_list_pred(op, tail(brs), cons(ge1, tacc), cons(eq0, facc))
        else:
            return cons(None, (str(op) + " requires list or nullable operand in verified contract, got " + str(k)))

# Evaluate let / par-let / let* bindings -> (cons t (list (cons new-env st))) | (cons nil err)
def xan_vc_eval_let_binds(binds, outer_env, ests, seq_p, genv):
    if (binds is None):
        return cons(True, ests)
    else:
        b = head(binds)
        lp = xan_let_lhs_parts(head(b))
        nm = head(lp)
        ty = tail(lp)
        want = (
            xan_type_kind(ty, xan_ge_smap(genv), xan_ge_dmap(genv), xan_ge_tparams(genv))
            if al_truthy(ty)
            else None
        )
        rhs = head(tail(b))
        return xan_let_ok((_ty(
            (cons(
                None,
                ("Verification error in let binding " + str(nm) + ": future / (future T) is impure concurrency and fails closed")
            ) if (al_truthy(ty) and
                al_truthy(xan_type_mentions_future_p(ty, xan_ge_smap(genv), xan_ge_dmap(genv), {}))) else (xan_err_cat("Unsupported typed let binding: ", str(nm)) if (al_truthy(ty) and (want is None)) else cons(True, None)))
        ))(r(xan_vc_eval_one_bind(nm, rhs, want, outer_env, ests, seq_p, genv, None))), (
            cons(None, "Verification failed: branch explosion limit (128) exceeded in let")
            if (xan_proper_list_len(r) > 128)
            else xan_vc_eval_let_binds(tail(binds), outer_env, r, seq_p, genv)
        ))

# Symbolically evaluate one let/let*/par-let binding RHS across active (env . state) pairs and bind its result.
def xan_vc_eval_one_bind(nm, rhs, want, outer_env, ests, seq_p, genv, acc):
    if (ests is None):
        return cons(True, reverse(acc))
    else:
        es = head(ests)
        cur_env = head(es)
        st = tail(es)
        eval_env = (cur_env if al_truthy(seq_p) else outer_env)
        return xan_let_ok((er(xan_vc_eval(rhs, eval_env, st, genv, (None if al_eq(want, sym("any")) else want))))(
            _ty(xan_vc_check_let_kinds(nm, want, er)),
            nacc(xan_vc_bind_results(nm, cur_env, er, acc))
        ), xan_vc_eval_one_bind(nm, rhs, want, outer_env, tail(ests), seq_p, genv, nacc))

# Check all RHS exit kinds without granting runtime validation that a let annotation does not perform.
def xan_vc_check_let_kinds(nm, want, brs):
    if ((want is None) or al_eq(want, sym("any")) or (brs is None)):
        return cons(True, None)
    else:
        got = xan_strip_utd(al_at(head(brs), 1))
        if (al_truthy(xan_kind_compat_p(got, want)) or (pairp(got) and al_eq(head(got), want))):
            return xan_vc_check_let_kinds(nm, want, tail(brs))
        else:
            return cons(
                None,
                ("Type mismatch in let binding " + str(nm) + ": expected " + str(want) + ", got " + str(got))
            )

# Extend a lexical symbolic environment with a newly bound variable across all result branches, rejecting multi-value (values ...).
def xan_vc_bind_results(nm, base_env, brs, acc):
    if (brs is None):
        return cons(True, acc)
    else:
        b = head(brs)
        if al_truthy(xan_values_kind_p(al_at(b, 1))):
            return cons(
                None,
                ("Multi-value (values ...) cannot be bound in let/let*/par-let for '" + str(nm) + "' (use bind/mv-let)")
            )
        else:
            return xan_vc_bind_results(nm, base_env, tail(brs), cons(cons(map_put(base_env, nm, cons(al_at(b, 0), al_at(b, 1))), al_at(b, 2)), acc))

# Evaluate progn over a list of expressions (checking safety on all non-final exprs!)
def xan_vc_eval_progn(exprs, env, st, genv, exp_k):
    if (exprs is None):
        return cons(None, "Empty progn")
    elif (tail(exprs) is None):
        return xan_vc_eval(head(exprs), env, st, genv, exp_k)
    else:
        return xan_let_ok((er(xan_vc_eval(head(exprs), env, st, genv, None)))(), xan_vc_eval_progn_rest(tail(exprs), env, er, genv, exp_k, None))

# Continue evaluating remaining progn expressions across each branch produced by an earlier side expression.
def xan_vc_eval_progn_rest(exprs, env, brs, genv, exp_k, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((er(xan_vc_eval_progn(exprs, env, al_at(head(brs), 2), genv, exp_k)))(), xan_vc_eval_progn_rest(exprs, env, tail(brs), genv, exp_k, xan_rev_append(er, acc)))

# Symbolically evaluate a body expression sequence across every bound (env . state) pair.
def xan_vc_eval_over_ests(body, ests, genv, exp_k, acc):
    if (ests is None):
        return cons(True, reverse(acc))
    else:
        es = head(ests)
        return xan_let_ok((er(xan_vc_eval_progn(body, head(es), tail(es), genv, exp_k)))(), xan_vc_eval_over_ests(body, tail(ests), genv, exp_k, xan_rev_append(er, acc)))

# Check constant value of an integer var-id from its term/hyps (for constant divisor/mul detection)
def xan_vc_known_const(vid, hyps_le):
    return xan_vc_known_const_loop(vid, hyps_le, None, None)

# Scan unit bounds in linear hypotheses to detect when an integer variable is pinned to an exact constant.
def xan_vc_known_const_loop(vid, hyps, lo, hi):
    if (hyps is None):
        if ((not (lo is None)) and (not (hi is None)) and al_num_eq(lo, hi)):
            return lo
        else:
            return None
    else:
        l = head(hyps)
        cs = tail(l)
        if (pairp(cs) and (tail(cs) is None) and al_num_eq(head(head(cs)), vid)):
            s = tail(head(cs))
            k = head(l)
            if al_num_eq(s, -1):
                return xan_vc_known_const_loop(vid, tail(hyps), (k if ((lo is None) or (k > lo)) else lo), hi)
            elif al_num_eq(s, 1):
                u = (0 - k)
                return xan_vc_known_const_loop(vid, tail(hyps), lo, (u if ((hi is None) or (u < hi)) else hi))
            else:
                return xan_vc_known_const_loop(vid, tail(hyps), lo, hi)
        else:
            return xan_vc_known_const_loop(vid, tail(hyps), lo, hi)

# Evaluate binary arithmetic op on arg branches
# Compute exact BigInt 2^k for constant fxshl shift multiplication.
def xan_pow2_loop(k, acc):
    if (k <= 0):
        return acc
    else:
        return xan_pow2_loop(al_wrap((k - 1)), (acc * 2))

# Prove every integer-typed argument in a call or constructor fits within its required runtime domain [lo, hi].
def xan_vc_prove_int_args_range(aids, ks, lo, hi, st, desc):
    if (aids is None):
        return cons(True, st)
    else:
        aid = head(aids)
        k = head(ks)
        if al_eq(k, sym("int")):
            return xan_let_ok((r(xan_vc_prove_range(st, aid, lo, hi, desc)))(), xan_vc_prove_int_args_range(tail(aids), tail(ks), lo, hi, r, desc))
        else:
            return xan_vc_prove_int_args_range(tail(aids), tail(ks), lo, hi, st, desc)

# Discharge the i64 range of int and (? i64) boundary args: prove it for validated actuals; assume it for unvalidated
# int args where the boundary has a runtime guard (gs flag); reject unvalidated values at (? i64) boundaries.
def xan_vc_guard_int_args(aids, aks, ks, gs, lo, hi, st, desc):
    if (aids is None):
        return cons(True, st)
    else:
        aid = head(aids)
        ak = head(aks)
        k = head(ks)
        g = head(gs)
        if (al_truthy(xan_opt_kind_p(k)) and al_eq(tail(k), sym("int"))):
            if al_eq(ak, sym("int")):
                return xan_let_ok((r(xan_vc_prove_range(st, aid, lo, hi, desc)))(), xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, r, desc))
            elif al_truthy(xan_utd_p(ak)):
                return cons(None, ("Unvalidated value cannot cross (? i64) boundary in " + desc))
            else:
                return xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, st, desc)
        elif (not al_eq(k, sym("int"))):
            return xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, st, desc)
        elif al_truthy(xan_utd_int_p(ak)):
            return xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, (xan_st_assume_range(st, aid, lo, hi) if al_truthy(g) else st), desc)
        else:
            return xan_let_ok((r(xan_vc_prove_range(st, aid, lo, hi, desc)))(), xan_vc_guard_int_args(tail(aids), tail(aks), tail(ks), tail(gs), lo, hi, r, desc))

# Symbolically evaluate exact and fixnum arithmetic (+, -, *, /, mod, fx*, fxshl), generating overflow and div!=0 VCs.
def xan_vc_eval_arith_op(op, is_fx, brs, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        ids = al_at(b, 0)
        ks = al_at(b, 1)
        st0 = al_at(b, 2)
        a = nth(0, ids)
        v2 = nth(1, ids)
        ka = nth(0, ks)
        kb = nth(1, ks)
        rk = xan_arith_result_kind(ka, kb, is_fx)
        if (rk is None):
            return cons(
                None,
                ("Arithmetic op '" + str(op) + "' requires int operands, got " + str(ka) + " and " + str(kb))
            )
        else:
            return xan_let_ok((st(
                (
                    xan_let_ok((r1(xan_vc_prove_range(st0, a, xan_fx_min(), xan_fx_max(), (str(op) + " lhs fixnum"))))(), xan_vc_prove_range(r1, v2, xan_fx_min(), xan_fx_max(), (str(op) + " rhs fixnum")))
                    if al_truthy(is_fx)
                    else cons(True, st0)
                )
            ))(), (xan_let_ok((s1(
                (
                    xan_vc_prove_nz(st, v2, (str(op) + " divisor != 0"))
                    if (al_eq(op, sym("/")) or al_eq(op, sym("mod")))
                    else cons(True, st)
                )
            ))(), (
                lambda ar:
                    xan_vc_eval_arith_op(op, is_fx, tail(brs), cons([head(ar), rk, tail(ar)], acc))
            )(xan_st_alloc_fresh(s1, [sym("var"), "__utd_arith", sym("int")]))) if al_truthy(xan_utd_p(rk)) else ((
                lambda ar:
                    (
                        lambda rid:
                            (
                                lambda s1:
                                    xan_let_ok((sr1(
                                        (
                                            xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fx+ result fixnum")
                                            if al_truthy(is_fx)
                                            else cons(True, s1)
                                        )
                                    ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons([rid, rk, sr1], acc)))
                            )(xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_add(xan_lin_var(a), xan_lin_var(v2)))))
                    )(head(ar))
            )(xan_st_alloc_fresh(st, [sym("var"), "__add", sym("int")])) if (al_eq(op, sym("+")) or al_eq(op, sym("fx+"))) else ((
                lambda ar:
                    (
                        lambda rid:
                            (
                                lambda s1:
                                    xan_let_ok((sr1(
                                        (
                                            xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fx- result fixnum")
                                            if al_truthy(is_fx)
                                            else cons(True, s1)
                                        )
                                    ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons([rid, rk, sr1], acc)))
                            )(xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_sub(xan_lin_var(a), xan_lin_var(v2)))))
                    )(head(ar))
            )(xan_st_alloc_fresh(st, [sym("var"), "__sub", sym("int")])) if (al_eq(op, sym("-")) or al_eq(op, sym("fx-"))) else ((
                lambda ca:
                    (
                        lambda cb:
                            (
                                lambda res_pair:
                                    (
                                        lambda rid:
                                            (
                                                lambda s1:
                                                    xan_let_ok((sr1(
                                                        (
                                                            xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fx* result fixnum")
                                                            if al_truthy(is_fx)
                                                            else cons(True, s1)
                                                        )
                                                    ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons([rid, rk, sr1], acc)))
                                            )(tail(res_pair))
                                    )(head(res_pair))
                            )(((
                                    lambda ar:
                                        (
                                            lambda rid:
                                                (
                                                    lambda s1:
                                                        cons(rid, s1)
                                                )(xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(v2, ca))))
                                        )(head(ar))
                                )(xan_st_alloc_fresh(st, [sym("var"), "__mulc", sym("int")])) if (not (ca is None)) else ((
                                    lambda ar:
                                        (
                                            lambda rid:
                                                (
                                                    lambda s1:
                                                        cons(rid, s1)
                                                )(xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(a, cb))))
                                        )(head(ar))
                                )(xan_st_alloc_fresh(st, [sym("var"), "__mulc", sym("int")])) if (not (cb is None)) else (lambda k: xan_st_alloc_cached(st, k, [sym("mul"), a, v2]))(("mul:" + str(a) + ":" + str(v2))))))
                    )(xan_vc_known_const(v2, al_at(st, 3)))
            )(xan_vc_known_const(a, al_at(st, 3))) if (al_eq(op, sym("*")) or al_eq(op, sym("fx*"))) else (xan_let_ok((s1(xan_vc_prove_nz(st, v2, (str(op) + " divisor != 0"))))(), (
                lambda cd:
                    (
                        lambda is_div:
                            (
                                lambda pair:
                                    (
                                        lambda rid:
                                            (
                                                lambda s2:
                                                    xan_let_ok((sr1(
                                                        (
                                                            xan_vc_prove_range(s2, rid, xan_fx_min(), xan_fx_max(), (str(op) + " result fixnum"))
                                                            if al_truthy(is_fx)
                                                            else cons(True, s2)
                                                        )
                                                    ))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons([rid, rk, sr1], acc)))
                                            )(tail(pair))
                                    )(head(pair))
                            )((
                                    (
                                        lambda qr:
                                            (
                                                lambda qid:
                                                    (
                                                        lambda s2:
                                                            (
                                                                cons(qid, s2)
                                                                if al_truthy(is_div)
                                                                else xan_st_alloc_cached(s2, ("fmodc:" + str(a) + ":" + str(cd)), [sym("fmod-c"), a, cd])
                                                            )
                                                    )(tail(qr))
                                            )(head(qr))
                                    )(xan_st_alloc_cached(s1, ("fdivc:" + str(a) + ":" + str(cd)), [sym("fdiv-c"), a, cd]))
                                    if ((not (cd is None)) and (not al_num_eq(cd, 0)))
                                    else (
                                        lambda qr:
                                            (
                                                lambda qid:
                                                    (
                                                        lambda rr:
                                                            (
                                                                lambda rid:
                                                                    (
                                                                        lambda pr:
                                                                            cons((qid if al_truthy(is_div) else rid), tail(pr))
                                                                    )(xan_st_alloc_cached(tail(rr), ("mul:" + str(qid) + ":" + str(v2)), [sym("mul"), qid, v2]))
                                                            )(head(rr))
                                                    )(xan_st_alloc_cached(tail(qr), ("fmod:" + str(a) + ":" + str(v2)), [sym("fmod"), a, v2]))
                                            )(head(qr))
                                    )(xan_st_alloc_cached(s1, ("fdiv:" + str(a) + ":" + str(v2)), [sym("fdiv"), a, v2]))
                                ))
                    )((al_eq(op, sym("/")) or al_eq(op, sym("fx/"))))
            )(xan_vc_known_const(v2, al_at(s1, 3)))) if (al_eq(op, sym("/")) or
                al_eq(op, sym("mod")) or
                al_eq(op, sym("fx/")) or
                al_eq(op, sym("fxmod"))) else ((
                lambda ck:
                    (
                        cons(None, "fxshl requires provably constant shift count in 0..60")
                        if ((ck is None) or (ck < 0) or (ck > 60))
                        else (
                            lambda mult:
                                (
                                    lambda ar:
                                        (
                                            lambda rid:
                                                (
                                                    lambda s1:
                                                        xan_let_ok((sr1(xan_vc_prove_range(s1, rid, xan_fx_min(), xan_fx_max(), "fxshl result fixnum")))(), xan_vc_eval_arith_op(op, is_fx, tail(brs), cons([rid, rk, sr1], acc)))
                                                )(xan_st_add_eq_int(tail(ar), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(a, mult))))
                                        )(head(ar))
                                )(xan_st_alloc_fresh(st, [sym("var"), "__fxshl", sym("int")]))
                        )(xan_pow2_loop(ck, 1))
                    )
            )(xan_vc_known_const(v2, al_at(st, 3))) if al_eq(op, sym("fxshl")) else cons(None, ("Unsupported arithmetic op: " + str(op))))))))))

# Evaluate typed vector operations with FULL runtime bounds, cap & domain safety VCs
# Return the runtime maximum allocation length cap for a typed vector kind.
def xan_vc_vec_cap_for(vt):
    __xar_case_k = vt
    if al_equal(__xar_case_k, sym("i64vec")):
        return xan_i64vec_cap()
    elif al_equal(__xar_case_k, sym("i32vec")):
        return xan_i32vec_cap()
    elif al_equal(__xar_case_k, sym("u8vec")):
        return xan_u8vec_cap()
    elif al_equal(__xar_case_k, sym("f32vec")):
        return xan_f32vec_cap()
    elif al_equal(__xar_case_k, sym("f64vec")):
        return xan_i64vec_cap()
    else:
        return 0

# Prove a vector element value fits within the domain of i64-vec, i32-vec, u8-vec, or f32-vec.
def xan_vc_prove_vec_elem_range(st, vt, val_id, val_k):
    if al_eq(vt, sym("i64vec")):
        if (not al_eq(val_k, sym("int"))):
            return cons(None, "i64-vec element must be int")
        else:
            return xan_vc_prove_range(st, val_id, xan_i64_raw_min(), xan_i64_raw_max(), "i64-vec element i64")
    elif al_eq(vt, sym("i32vec")):
        if (not al_eq(val_k, sym("int"))):
            return cons(None, "i32-vec element must be int")
        else:
            return xan_vc_prove_range(st, val_id, xan_i32_min(), xan_i32_max(), "i32-vec element i32")
    elif al_eq(vt, sym("u8vec")):
        if (not al_eq(val_k, sym("int"))):
            return cons(None, "u8-vec element must be int")
        else:
            return xan_vc_prove_range(st, val_id, 0, 255, "u8-vec element u8")
    elif al_eq(vt, sym("f32vec")):
        if (al_eq(val_k, sym("float")) or al_eq(val_k, sym("int"))):
            return cons(True, st)
        else:
            return cons(None, "f32-vec element must be float or int")
    else:
        return cons(None, "unknown vector type")

# Return the symbolic element kind ('float for f32-vec, 'int for integer vectors).
def xan_vc_vec_elem_kind(vt):
    if al_eq(vt, sym("f32vec")):
        return sym("float")
    else:
        return sym("int")

# Return true if every kind in a non-empty list is equal to the first element's kind.
def xan_all_kinds_equal_loop(k0, ks):
    if (ks is None):
        return True
    elif al_equal(k0, head(ks)):
        return xan_all_kinds_equal_loop(k0, tail(ks))
    else:
        return None

# Return true if a non-empty tuple element-kind list is homogeneous.
def xan_all_kinds_equal_p(ks):
    return (xan_all_kinds_equal_loop(head(ks), tail(ks)) if pairp(ks) else None)

# Symbolically evaluate typed vector ops, tuple vec-len/vec-ref, and len/length, discharging bounds, cap, and domain VCs.
def xan_vc_eval_vec_op(op, brs, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        ids = al_at(b, 0)
        ks = al_at(b, 1)
        st = al_at(b, 2)
        nargs = xan_proper_list_len(ids)
        if (al_eq(op, sym("i64-vec-len")) or
            al_eq(op, sym("i32-vec-len")) or
            al_eq(op, sym("u8-vec-len")) or
            al_eq(op, sym("f32-vec-len"))):
            want = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-len")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-len")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-len")) else sym("f32vec")))))(op)
            if (not (al_num_eq(nargs, 1) and al_eq(nth(0, ks), want))):
                return cons(None, (str(op) + " requires 1 arg of type " + str(want)))
            else:
                lr = xan_st_vlen(st, nth(0, ids))
                return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
        elif al_eq(op, sym("vec-len")):
            if (not al_num_eq(nargs, 1)):
                return cons(None, "vec-len requires 1 arg")
            else:
                k0 = nth(0, ks)
                v0 = nth(0, ids)
                if al_truthy(xan_tuple_kind_p(k0)):
                    s1 = xan_st_assume_tuple_len(st, v0, k0)
                    lr = xan_st_vlen(s1, v0)
                    return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
                elif al_truthy(xan_vec_kind_p(k0)):
                    lr = xan_st_vlen(st, v0)
                    return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
                else:
                    return xan_err_cat("vec-len unsupported on type ", str(k0))
        elif al_eq(op, sym("vec-ref")):
            if (not al_num_eq(nargs, 2)):
                return cons(None, "vec-ref requires 2 args")
            else:
                k0 = nth(0, ks)
                k1 = nth(1, ks)
                v_id = nth(0, ids)
                i_id = nth(1, ids)
                if (not al_eq(k1, sym("int"))):
                    return cons(None, ("vec-ref requires int index, got " + str(k1)))
                elif al_truthy(xan_tuple_kind_p(k0)):
                    elem_ks = tail(k0)
                    tn = xan_proper_list_len(elem_ks)
                    s1 = xan_st_assume_tuple_len(st, v_id, k0)
                    lr = xan_st_vlen(s1, v_id)
                    lid = head(lr)
                    s1b = tail(lr)
                    c = xan_vc_known_const(i_id, al_at(s1b, 3))
                    if (not (c is None)):
                        if ((c < 0) or (c >= tn)):
                            return cons(None, ("vec-ref tuple index " + str(c) + " out of bounds for tuple of length " + str(tn)))
                        else:
                            return xan_let_ok((r1(xan_vc_prove_le(s1b, xan_lin_var_c(i_id, -1), "vec-ref tuple index >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), "vec-ref tuple index < len"))), (
                                lambda ek:
                                    (
                                        lambda vd:
                                            (
                                                xan_vc_eval_vec_op(op, tail(brs), cons([nth(c, al_at(vd, 2)), ek, r2], acc))
                                                if (al_eq(al_at(vd, 0), sym("app")) and
                                                    al_eq(al_at(vd, 1), sym("tuple")) and
                                                    (c < xan_proper_list_len(al_at(vd, 2))))
                                                else (
                                                    lambda ar:
                                                        xan_vc_eval_vec_op(op, tail(brs), cons([head(ar), xan_utd_kind(ek), tail(ar)], acc))
                                                )(xan_st_app(r2, ("tup-ref:" + str(c)), cons(sym("tup-ref"), c), [v_id], ek))
                                            )
                                    )((al_at(r2, 1)).get(v_id))
                            )(nth(c, elem_ks)))
                    elif (not al_truthy(xan_all_kinds_equal_p(elem_ks))):
                        return cons(None, "vec-ref on heterogeneous tuple requires a provably constant index")
                    else:
                        return xan_let_ok((r1(xan_vc_prove_le(s1b, xan_lin_var_c(i_id, -1), "vec-ref tuple index >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), "vec-ref tuple index < len"))), (
                            lambda ek:
                                (
                                    lambda ar:
                                        xan_vc_eval_vec_op(op, tail(brs), cons([head(ar), xan_utd_kind(ek), tail(ar)], acc))
                                )(xan_st_app(r2, "vref:tuple", cons(sym("vref"), sym("tuple")), [v_id, i_id], ek))
                        )(head(elem_ks)))
                elif (pairp(k0) and al_eq(head(k0), sym("vec"))):
                    ek = tail(k0)
                    lr = xan_st_vlen(st, v_id)
                    lid = head(lr)
                    s1 = tail(lr)
                    return xan_let_ok((r1(xan_vc_prove_le(s1, xan_lin_var_c(i_id, -1), "vec-ref index >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), "vec-ref index < len"))), (
                        lambda ar:
                            xan_vc_eval_vec_op(op, tail(brs), cons([head(ar), xan_utd_kind(ek), tail(ar)], acc))
                    )(xan_st_app(r2, "vref:vec", cons(sym("vref"), sym("vec")), [v_id, i_id], ek)))
                else:
                    return cons(None, ("vec-ref requires tuple or parameterized (vec T), got " + str(k0)))
        elif al_eq(op, sym("len")):
            if (not al_num_eq(nargs, 1)):
                return cons(None, "len requires 1 arg")
            else:
                k0 = nth(0, ks)
                v0 = nth(0, ids)
                if al_truthy(xan_tuple_kind_p(k0)):
                    s1 = xan_st_assume_tuple_len(st, v0, k0)
                    lr = xan_st_vlen(s1, v0)
                    return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
                elif (al_eq(k0, sym("i64vec")) or
                    al_eq(k0, sym("i32vec")) or
                    al_eq(k0, sym("u8vec")) or
                    al_eq(k0, sym("f32vec")) or
                    al_eq(k0, sym("f64vec")) or
                    al_eq(k0, sym("str")) or
                    al_truthy(xan_vec_kind_p(k0)) or
                    al_truthy(xan_list_kind_p(k0))):
                    lr = xan_st_vlen(st, v0)
                    return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
                else:
                    return xan_err_cat("len unsupported on type ", str(k0))
        elif al_eq(op, sym("length")):
            if (not al_num_eq(nargs, 1)):
                return cons(None, "length requires 1 arg")
            else:
                k0 = nth(0, ks)
                v0 = nth(0, ids)
                if al_truthy(xan_tuple_kind_p(k0)):
                    s1 = xan_st_assume_tuple_len(st, v0, k0)
                    lr = xan_st_vlen(s1, v0)
                    return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
                elif (al_eq(k0, sym("str")) or al_truthy(xan_vec_kind_p(k0)) or al_truthy(xan_list_kind_p(k0))):
                    lr = xan_st_vlen(st, v0)
                    return xan_vc_eval_vec_op(op, tail(brs), cons([head(lr), sym("int"), tail(lr)], acc))
                else:
                    return cons(None, ("length unsupported on typed vector/type " + str(k0) + " (use len)"))
        elif (al_eq(op, sym("i64-vec-make")) or
            al_eq(op, sym("i32-vec-make")) or
            al_eq(op, sym("u8-vec-make")) or
            al_eq(op, sym("f32-vec-make"))):
            if (not al_num_eq(nargs, 2)):
                return xan_err_cat(str(op), " requires 2 args")
            else:
                vt = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-make")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-make")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-make")) else sym("f32vec")))))(op)
                n_id = nth(0, ids)
                v_id = nth(1, ids)
                if (not al_eq(nth(0, ks), sym("int"))):
                    return xan_err_cat(str(op), " size must be int")
                else:
                    return xan_let_ok((r1(xan_vc_prove_range(st, n_id, 0, xan_vc_vec_cap_for(vt), (str(op) + " length cap"))))(r2(xan_vc_prove_vec_elem_range(r1, vt, v_id, nth(1, ks)))), (
                        lambda ar:
                            (
                                lambda vid:
                                    (
                                        lambda lr:
                                            (
                                                lambda s3:
                                                    xan_vc_eval_vec_op(op, tail(brs), cons([vid, vt, s3], acc))
                                            )(xan_st_add_eq_int(tail(lr), xan_lin_sub(xan_lin_var(head(lr)), xan_lin_var(n_id))))
                                    )(xan_st_vlen(tail(ar), vid))
                            )(head(ar))
                    )(xan_st_app(r2, ("vmake:" + str(vt)), cons(sym("vmake"), vt), [n_id, v_id], vt)))
        elif (al_eq(op, sym("i64-vec-ref")) or
            al_eq(op, sym("i32-vec-ref")) or
            al_eq(op, sym("u8-vec-ref")) or
            al_eq(op, sym("f32-vec-ref"))):
            if (not al_num_eq(nargs, 2)):
                return xan_err_cat(str(op), " requires 2 args")
            else:
                vt = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-ref")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-ref")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-ref")) else sym("f32vec")))))(op)
                v_id = nth(0, ids)
                i_id = nth(1, ids)
                if (not (al_eq(nth(0, ks), vt) and al_eq(nth(1, ks), sym("int")))):
                    return xan_err_cat(str(op), " type mismatch")
                else:
                    lr = xan_st_vlen(st, v_id)
                    lid = head(lr)
                    s1 = tail(lr)
                    return xan_let_ok((r1(xan_vc_prove_le(s1, xan_lin_var_c(i_id, -1), (str(op) + " index >= 0"))))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), (str(op) + " index < len")))), (
                        lambda ek:
                            (
                                lambda ar:
                                    (
                                        lambda rid:
                                            (
                                                lambda s2:
                                                    (
                                                        lambda s3:
                                                            xan_vc_eval_vec_op(op, tail(brs), cons([rid, ek, s3], acc))
                                                    )((xan_st_add_le(xan_st_add_le(s2, xan_lin_var_c(rid, -1)), xan_lin_add(xan_lin_var(rid), xan_lin_const(-255))) if al_eq(vt, sym("u8vec")) else (xan_st_add_le(xan_st_add_le(s2, xan_lin_add(xan_lin_var_c(rid, -1), xan_lin_const(xan_i32_min()))), xan_lin_add(xan_lin_var(rid), xan_lin_const((0 - xan_i32_max())))) if al_eq(vt, sym("i32vec")) else (xan_st_assume_range(s2, rid, xan_i64_raw_min(), xan_i64_raw_max()) if al_eq(vt, sym("i64vec")) else s2))))
                                            )(tail(ar))
                                    )(head(ar))
                            )(xan_st_app(r2, ("vref:" + str(vt)), cons(sym("vref"), vt), [v_id, i_id], ek))
                    )(xan_vc_vec_elem_kind(vt)))
        elif (al_eq(op, sym("i64-vec-set")) or
            al_eq(op, sym("i32-vec-set")) or
            al_eq(op, sym("u8-vec-set")) or
            al_eq(op, sym("f32-vec-set"))):
            if (not al_num_eq(nargs, 3)):
                return xan_err_cat(str(op), " requires 3 args")
            else:
                vt = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-set")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-set")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-set")) else sym("f32vec")))))(op)
                v_id = nth(0, ids)
                i_id = nth(1, ids)
                x_id = nth(2, ids)
                if (not (al_eq(nth(0, ks), vt) and al_eq(nth(1, ks), sym("int")))):
                    return xan_err_cat(str(op), " type mismatch")
                else:
                    lr = xan_st_vlen(st, v_id)
                    lid = head(lr)
                    s1 = tail(lr)
                    return xan_let_ok((r1(xan_vc_prove_le(s1, xan_lin_var_c(i_id, -1), (str(op) + " index >= 0"))))(
                        r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(i_id), xan_lin_var(lid)), xan_lin_const(1)), (str(op) + " index < len"))),
                        r3(xan_vc_prove_vec_elem_range(r2, vt, x_id, nth(2, ks)))
                    ), (
                        lambda ar:
                            (
                                lambda nid:
                                    (
                                        lambda nlr:
                                            (
                                                lambda s4:
                                                    xan_vc_eval_vec_op(op, tail(brs), cons([nid, vt, s4], acc))
                                            )(xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_var(lid))))
                                    )(xan_st_vlen(tail(ar), nid))
                            )(head(ar))
                    )(xan_st_app(r3, ("vset:" + str(vt)), cons(sym("vset"), vt), [v_id, i_id, x_id], vt)))
        elif (al_eq(op, sym("i32-vec-add")) or
            al_eq(op, sym("f32-vec-add")) or
            al_eq(op, sym("i32-vec-dot"))):
            if (not al_num_eq(nargs, 2)):
                return xan_err_cat(str(op), " requires 2 args")
            else:
                vt = (sym("f32vec") if al_eq(op, sym("f32-vec-add")) else sym("i32vec"))
                a_id = nth(0, ids)
                b_id = nth(1, ids)
                if (not (al_eq(nth(0, ks), vt) and al_eq(nth(1, ks), vt))):
                    return xan_err_cat(str(op), " type mismatch")
                else:
                    la = xan_st_vlen(st, a_id)
                    lb = xan_st_vlen(tail(la), b_id)
                    return xan_let_ok((er(xan_vc_prove_int_eq(tail(lb), head(la), head(lb), (str(op) + " equal lengths"))))(), (
                        (
                            lambda ar:
                                xan_vc_eval_vec_op(op, tail(brs), cons([head(ar), sym("int"), tail(ar)], acc))
                        )(xan_st_app(er, "i32dot", sym("i32dot"), [a_id, b_id], sym("int")))
                        if al_eq(op, sym("i32-vec-dot"))
                        else (
                            lambda ar:
                                (
                                    lambda nid:
                                        (
                                            lambda nlr:
                                                (
                                                    lambda s3:
                                                        xan_vc_eval_vec_op(op, tail(brs), cons([nid, vt, s3], acc))
                                                )(xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_var(head(la)))))
                                        )(xan_st_vlen(tail(ar), nid))
                                )(head(ar))
                        )(xan_st_app(er, ("vadd:" + str(vt)), cons(sym("vadd"), vt), [a_id, b_id], vt))
                    ))
        elif al_eq(op, sym("f32-vec-scale")):
            if (not al_num_eq(nargs, 2)):
                return cons(None, "f32-vec-scale requires 2 args")
            else:
                a_id = nth(0, ids)
                k_id = nth(1, ids)
                if (not (al_eq(nth(0, ks), sym("f32vec")) and al_eq(nth(1, ks), sym("float")))):
                    return cons(None, "f32-vec-scale type mismatch (expected f32-vec and f64)")
                else:
                    la = xan_st_vlen(st, a_id)
                    ar = xan_st_app(tail(la), "f32scale", sym("f32scale"), [a_id, k_id], sym("f32vec"))
                    nid = head(ar)
                    nlr = xan_st_vlen(tail(ar), nid)
                    s3 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_var(head(la))))
                    return xan_vc_eval_vec_op(op, tail(brs), cons([nid, sym("f32vec"), s3], acc))
        elif al_eq(op, sym("u8-vec-find")):
            if (not al_num_eq(nargs, 3)):
                return cons(None, "u8-vec-find requires 3 args")
            else:
                v_id = nth(0, ids)
                b_id = nth(1, ids)
                s_id = nth(2, ids)
                if (not (al_eq(nth(0, ks), sym("u8vec")) and
                    al_eq(nth(1, ks), sym("int")) and
                    al_eq(nth(2, ks), sym("int")))):
                    return cons(None, "u8-vec-find type mismatch")
                else:
                    lr = xan_st_vlen(st, v_id)
                    lid = head(lr)
                    s1 = tail(lr)
                    return xan_let_ok((r1(xan_vc_prove_range(s1, b_id, 0, 255, "u8-vec-find byte")))(
                        r2(xan_vc_prove_le(r1, xan_lin_var_c(s_id, -1), "u8-vec-find start >= 0")),
                        r3(xan_vc_prove_le(r2, xan_lin_sub(xan_lin_var(s_id), xan_lin_var(lid)), "u8-vec-find start <= len"))
                    ), (
                        lambda ar:
                            (
                                lambda rid:
                                    (
                                        lambda s4:
                                            (
                                                lambda s5:
                                                    xan_vc_eval_vec_op(op, tail(brs), cons([rid, sym("int"), s5], acc))
                                            )(xan_st_add_le(s4, xan_lin_add(xan_lin_sub(xan_lin_var(rid), xan_lin_var(lid)), xan_lin_const(1))))
                                    )(xan_st_add_le(tail(ar), xan_lin_add(xan_lin_var_c(rid, -1), xan_lin_const(-1))))
                            )(head(ar))
                    )(xan_st_app(r3, "u8find", sym("u8find"), [v_id, b_id, s_id], sym("int"))))
        elif (al_eq(op, sym("i64-vec-sum")) or al_eq(op, sym("i32-vec-sum")) or al_eq(op, sym("u8-vec-sum"))):
            want = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-sum")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-sum")) else sym("u8vec"))))(op)
            if (not (al_num_eq(nargs, 1) and al_eq(nth(0, ks), want))):
                return cons(None, (str(op) + " requires 1 arg of type " + str(want)))
            else:
                vid = nth(0, ids)
                lr = xan_st_vlen(st, vid)
                lid = head(lr)
                ar = xan_st_app(tail(lr), ("vsum:" + str(want)), cons(sym("vsum"), want), [vid], sym("int"))
                rid = head(ar)
                s0 = tail(ar)
                s1 = (xan_st_add_le(xan_st_add_le(s0, xan_lin_var_c(rid, -1)), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(lid, 255))) if al_eq(op, sym("u8-vec-sum")) else (xan_st_add_le(xan_st_add_le(s0, xan_lin_add(xan_lin_var_c(lid, xan_i32_min()), xan_lin_var_c(rid, -1))), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(lid, xan_i32_max()))) if al_eq(op, sym("i32-vec-sum")) else xan_st_add_le(xan_st_add_le(s0, xan_lin_add(xan_lin_var_c(lid, xan_i64_raw_min()), xan_lin_var_c(rid, -1))), xan_lin_sub(xan_lin_var(rid), xan_lin_var_c(lid, xan_i64_raw_max())))))
                return xan_vc_eval_vec_op(op, tail(brs), cons([rid, sym("int"), s1], acc))
        else:
            return xan_err_cat("Unsupported vector op: ", str(op))

# Symbolically evaluate safe stdlib helpers (map-get-or, get-or, vec-get-or, pvec-get-or, list-head-or, try-parse-lisp),
# checking argument types and fix61 defaults; element results are opaque terms of unvalidated (utd) kind.
def xan_vc_eval_safe_stdlib(op, brs, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        ids = al_at(b, 0)
        ks = al_at(b, 1)
        st = al_at(b, 2)
        nargs = xan_proper_list_len(ids)
        if (al_eq(op, sym("map-get-or")) or al_eq(op, sym("get-or"))):
            if (not al_num_eq(nargs, 3)):
                return xan_err_cat(str(op), " requires 3 args")
            else:
                mk = nth(0, ks)
                kk = nth(1, ks)
                dk = nth(2, ks)
                if (not (pairp(mk) and al_eq(head(mk), sym("map")) and pairp(tail(mk)))):
                    return xan_err_cat(str(op), " requires parameterized (map K V) container")
                else:
                    exp_kk = head(tail(mk))
                    exp_vk = tail(tail(mk))
                    if (not (al_truthy(xan_kind_compat_p(kk, exp_kk)) and al_truthy(xan_kind_compat_p(dk, exp_vk)))):
                        return xan_err_cat(str(op), " key/default type mismatch")
                    else:
                        return xan_let_ok((s1(
                            (
                                xan_vc_prove_range(st, nth(2, ids), xan_fx_min(), xan_fx_max(), (str(op) + " default fix61"))
                                if al_eq(exp_vk, sym("int"))
                                else cons(True, st)
                            )
                        ))(), (
                            lambda ar:
                                (
                                    lambda rid:
                                        xan_vc_eval_safe_stdlib(op, tail(brs), cons([rid, xan_utd_kind(exp_vk), tail(ar)], acc))
                                )(head(ar))
                        )(xan_st_app(s1, "map-get-or", sym("map-get-or"), ids, exp_vk)))
        elif al_eq(op, sym("vec-get-or")):
            if (not al_num_eq(nargs, 3)):
                return cons(None, "vec-get-or requires 3 args")
            else:
                vk = nth(0, ks)
                ik = nth(1, ks)
                dk = nth(2, ks)
                if (not (pairp(vk) and al_eq(head(vk), sym("vec")) and al_eq(ik, sym("int")))):
                    return cons(None, "vec-get-or requires parameterized (vec T) and i64 index")
                else:
                    ek = tail(vk)
                    if (not al_truthy(xan_kind_compat_p(dk, ek))):
                        return cons(None, "vec-get-or default type mismatch")
                    else:
                        return xan_let_ok((s1(
                            (
                                xan_vc_prove_range(st, nth(2, ids), xan_fx_min(), xan_fx_max(), "vec-get-or default fix61")
                                if al_eq(ek, sym("int"))
                                else cons(True, st)
                            )
                        ))(), (
                            lambda ar:
                                (
                                    lambda rid:
                                        xan_vc_eval_safe_stdlib(op, tail(brs), cons([rid, xan_utd_kind(ek), tail(ar)], acc))
                                )(head(ar))
                        )(xan_st_app(s1, "vec-get-or", sym("vec-get-or"), ids, ek)))
        elif al_eq(op, sym("pvec-get-or")):
            if (not al_num_eq(nargs, 3)):
                return cons(None, "pvec-get-or requires 3 args")
            else:
                pvk = nth(0, ks)
                ik = nth(1, ks)
                dk = nth(2, ks)
                if (not (pairp(pvk) and al_eq(head(pvk), sym("pvec")) and al_eq(ik, sym("int")))):
                    return cons(None, "pvec-get-or requires parameterized (pvec T) and i64 index")
                else:
                    ek = tail(pvk)
                    if (not al_truthy(xan_kind_compat_p(dk, ek))):
                        return cons(None, "pvec-get-or default type mismatch")
                    else:
                        return xan_let_ok((s1(
                            (
                                xan_vc_prove_range(st, nth(2, ids), xan_fx_min(), xan_fx_max(), "pvec-get-or default fix61")
                                if al_eq(ek, sym("int"))
                                else cons(True, st)
                            )
                        ))(), (
                            lambda ar:
                                (
                                    lambda rid:
                                        xan_vc_eval_safe_stdlib(op, tail(brs), cons([rid, xan_utd_kind(ek), tail(ar)], acc))
                                )(head(ar))
                        )(xan_st_app(s1, "pvec-get-or", sym("pvec-get-or"), ids, ek)))
        elif al_eq(op, sym("list-head-or")):
            if (not al_num_eq(nargs, 2)):
                return cons(None, "list-head-or requires 2 args")
            else:
                lk = nth(0, ks)
                dk = nth(1, ks)
                if al_eq(lk, sym("empty-list")):
                    return xan_vc_eval_safe_stdlib(op, tail(brs), cons([nth(1, ids), dk, st], acc))
                elif (pairp(lk) and al_eq(head(lk), sym("list"))):
                    ek = tail(lk)
                    if (not al_truthy(xan_kind_compat_p(dk, ek))):
                        return cons(None, "list-head-or default type mismatch")
                    else:
                        return xan_let_ok((s1(
                            (
                                xan_vc_prove_range(st, nth(1, ids), xan_fx_min(), xan_fx_max(), "list-head-or default fix61")
                                if al_eq(ek, sym("int"))
                                else cons(True, st)
                            )
                        ))(), (
                            lambda ar:
                                (
                                    lambda rid:
                                        xan_vc_eval_safe_stdlib(op, tail(brs), cons([rid, xan_utd_kind(ek), tail(ar)], acc))
                                )(head(ar))
                        )(xan_st_app(s1, "list-head-or", sym("list-head-or"), ids, ek)))
                else:
                    return cons(None, "list-head-or requires parameterized (list T) container")
        elif al_eq(op, sym("try-parse-lisp")):
            if (not (al_num_eq(nargs, 1) and al_eq(nth(0, ks), sym("str")))):
                return cons(None, "try-parse-lisp requires 1 str argument")
            else:
                ar = xan_st_app(st, "try-parse-lisp", sym("try-parse-lisp"), ids, sym("vec"))
                rid = head(ar)
                return xan_vc_eval_safe_stdlib(op, tail(brs), cons([rid, sym("vec"), tail(ar)], acc))
        else:
            return xan_err_cat("Unsupported safe stdlib op: ", str(op))

# Extract (ctor-name . field-ids) if a term ID directly denotes an ADT constructor application.
def xan_vc_ctor_info_of(tid, terms):
    if (not (tid in terms)):
        return None
    else:
        d = terms.get(tid)
        if (al_eq(al_at(d, 0), sym("app")) and
            pairp(al_at(d, 1)) and
            al_eq(head(al_at(d, 1)), sym("ctor"))):
            return cons(tail(al_at(d, 1)), al_at(d, 2))
        else:
            return None

# Search path term-equality hypotheses to find a known ADT constructor bound to a scrutinee term.
def xan_vc_find_bound_ctor_loop(sv, teqs, terms):
    if (teqs is None):
        return None
    else:
        p = head(teqs)
        other = (tail(p) if al_num_eq(head(p), sv) else (head(p) if al_num_eq(tail(p), sv) else None))
        if (other is None):
            return xan_vc_find_bound_ctor_loop(sv, tail(teqs), terms)
        else:
            ci = xan_vc_ctor_info_of(other, terms)
            if (not (ci is None)):
                return ci
            else:
                return xan_vc_find_bound_ctor_loop(sv, tail(teqs), terms)

# Return the known ADT constructor and field IDs for a scrutinee term from its descriptor or path equalities.
def xan_vc_find_bound_ctor(sv, st):
    c0 = xan_vc_ctor_info_of(sv, al_at(st, 1))
    if (not (c0 is None)):
        return c0
    else:
        return xan_vc_find_bound_ctor_loop(sv, al_at(st, 4), al_at(st, 1))

# Is a match pattern catch-all-like (_, else, t, a binding variable, or an (or ...) with such an alternative)?
def xan_pat_wild_like_p(pat, vmap):
    if (al_eq(pat, sym("_")) or al_eq(pat, sym("else")) or al_eq(pat, True)):
        return True
    elif (symbolp(pat) and (not (pat is None))):
        return al_bool((not ((pat in vmap) and (al_at(vmap.get(pat), 2) is None))))
    elif (pairp(pat) and al_eq(head(pat), sym("or"))):
        return xan_pats_any_wild_like_p(tail(pat), vmap)
    else:
        return None

# Does any pattern in a list look like a catch-all (see xan-pat-wild-like-p)?
def xan_pats_any_wild_like_p(ps, vmap):
    if (not pairp(ps)):
        return None
    elif al_truthy(xan_pat_wild_like_p(head(ps), vmap)):
        return True
    else:
        return xan_pats_any_wild_like_p(tail(ps), vmap)

# Match an arm against scrutinee (sv, sk0) -> (cons t (vec matched-env-sts fallthrough-sts)) | (cons nil err); a utd
# scrutinee matches on its stripped kind, binders stay utd, and catch-all or t/nil arms on it fail closed.
def xan_vc_match_pat(pat, sv, sk0, env, st, genv, from_or, is_top):
    u = xan_utd_p(sk0)
    sk = xan_strip_utd(sk0)
    if (al_truthy(u) and
        al_truthy(is_top) and
        pairp(sk) and
        (al_eq(head(sk), sym("data")) or al_eq(head(sk), sym("struct"))) and
        al_truthy(xan_pat_wild_like_p(pat, xan_ge_vmap(genv)))):
        return cons(
            None,
            ("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: " + str(sk))
        )
    elif (al_truthy(u) and (al_eq(pat, True) or (pat is None))):
        return cons(None, ("Pattern t/nil on an unvalidated value is unmodeled: " + str(sk)))
    elif (al_truthy(u) and (numberp(pat) or stringp(pat))):
        return cons(
            None,
            ("Literal pattern on an unvalidated value (payload, element or generic field) is unmodeled: " + str(sk))
        )
    elif al_eq(pat, sym("_")):
        return cons(True, [[cons(env, st)], None])
    elif (symbolp(pat) and (not (pat is None)) and (not al_eq(pat, True))):
        vmap = xan_ge_vmap(genv)
        if ((pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
            if (not (pairp(sk) and al_eq(head(sk), sym("data")) and al_eq(head(tail(sk)), al_at(vmap.get(pat), 0)))):
                return cons(None, ("ADT pattern '" + str(pat) + "' does not match scrutinee type " + str(sk)))
            else:
                bc = xan_vc_find_bound_ctor(sv, st)
                if (not (bc is None)):
                    if al_eq(head(bc), pat):
                        return cons(True, [[cons(env, st)], None])
                    else:
                        return cons(True, [None, [st]])
                else:
                    cr = xan_st_app(st, ("ctor:" + str(pat)), cons(sym("ctor"), pat), None, sk)
                    cid = head(cr)
                    s1 = tail(cr)
                    m_st = xan_st_add_teq(s1, sv, cid)
                    f_st = xan_st_add_tne(s1, sv, cid)
                    return xan_let_ok((mp(xan_vc_prune_states([m_st], None)))(fp(xan_vc_prune_states([f_st], None))), cons(True, [xan_vc_tag_env(env, mp, None), fp]))
        else:
            return cons(True, [[cons(map_put(env, pat, cons(sv, sk0)), st)], None])
    elif al_eq(pat, True):
        if al_eq(sk, sym("bool")):
            return xan_let_ok((mp(xan_vc_prune_states([xan_st_add_teq(st, sv, xan_st_true_id())], None)))(fp(xan_vc_prune_states([xan_st_add_tne(st, sv, xan_st_true_id())], None))), cons(True, [xan_vc_tag_env(env, mp, None), fp]))
        elif (al_truthy(is_top) and (not al_truthy(from_or)) and pairp(sk) and al_eq(head(sk), sym("data"))):
            return cons(True, [[cons(env, st)], None])
        else:
            return xan_err_cat("Pattern 't' is not a valid wildcard for type ", str(sk))
    elif (pat is None):
        if al_eq(sk, sym("bool")):
            return xan_let_ok((mp(xan_vc_prune_states([xan_st_add_teq(st, sv, xan_st_false_id())], None)))(fp(xan_vc_prune_states([xan_st_add_tne(st, sv, xan_st_false_id())], None))), cons(True, [xan_vc_tag_env(env, mp, None), fp]))
        elif al_truthy(xan_list_kind_p(sk)):
            lr = xan_st_vlen(st, sv)
            lid = head(lr)
            s1 = tail(lr)
            return xan_let_ok((mp(xan_vc_prune_states([xan_st_add_eq_int(s1, xan_lin_var(lid))], None)))(fp(xan_vc_prune_states([xan_st_add_le(s1, xan_lin_add(xan_lin_var_c(lid, -1), xan_lin_const(1)))], None))), cons(True, [xan_vc_tag_env(env, mp, None), fp]))
        else:
            return xan_err_cat("Pattern 'nil' does not match type ", str(sk))
    elif numberp(pat):
        if (not al_eq(sk, sym("int"))):
            return cons(None, ("Integer pattern " + str(pat) + " does not match type " + str(sk)))
        else:
            m_st = xan_st_add_eq_int(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((0 - pat))))
            f1 = xan_st_add_le(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((1 + (0 - pat)))))
            f2 = xan_st_add_le(st, xan_lin_add(xan_lin_var_c(sv, -1), xan_lin_const((pat + 1))))
            return xan_let_ok((mp(xan_vc_prune_states([m_st], None)))(fp(xan_vc_prune_states([f1, f2], None))), cons(True, [xan_vc_tag_env(env, mp, None), fp]))
    elif stringp(pat):
        if (not al_eq(sk, sym("str"))):
            return xan_err_cat("String pattern does not match type ", str(sk))
        else:
            lr = xan_st_lit(st, pat, sym("str"))
            lid = head(lr)
            s1 = tail(lr)
            return xan_let_ok((mp(xan_vc_prune_states([xan_st_add_teq(s1, sv, lid)], None)))(fp(xan_vc_prune_states([xan_st_add_tne(s1, sv, lid)], None))), cons(True, [xan_vc_tag_env(env, mp, None), fp]))
    elif (pairp(pat) and al_truthy(xan_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        if al_eq(hd, sym("or")):
            return xan_vc_match_or_alts(tail(pat), sv, sk0, env, [st], genv, None)
        elif (hd in xan_ge_vmap(genv)):
            vrec = xan_ge_vmap(genv).get(hd)
            dname = al_at(vrec, 0)
            fspecs = al_at(vrec, 2)
            if (not (pairp(sk) and al_eq(head(sk), sym("data")) and al_eq(head(tail(sk)), dname))):
                return cons(None, ("ADT pattern '" + str(hd) + "' does not match scrutinee type " + str(sk)))
            else:
                drec = xan_ge_dmap(genv).get(dname)
                tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(sk)), {})
                fks_r = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None)
                if (head(fks_r) is None):
                    return xan_err_cat("Could not resolve ADT field types for ", str(hd))
                else:
                    fks = tail(fks_r)
                    bc = xan_vc_find_bound_ctor(sv, st)
                    if (not (bc is None)):
                        if al_eq(head(bc), hd):
                            return xan_vc_match_subpats(tail(pat), tail(bc), fks, [cons(env, st)], None, genv)
                        else:
                            return cons(True, [None, [st]])
                    else:
                        ar = xan_vc_alloc_adt_fields(tail(pat), fks, st, None)
                        fids = head(ar)
                        s1 = tail(ar)
                        cr = xan_st_app(s1, ("ctor:" + str(hd)), cons(sym("ctor"), hd), fids, sk)
                        cid = head(cr)
                        s2 = tail(cr)
                        sr_sv = xan_st_sizeof(s2, sv)
                        s3 = xan_vc_add_adt_sizeof_eq(head(sr_sv), fids, fks, tail(sr_sv))
                        m_st = xan_st_add_teq(s3, sv, cid)
                        f_st = xan_st_add_tne(s2, sv, cid)
                        return xan_let_ok((mp(xan_vc_prune_states([m_st], None)))(fp(xan_vc_prune_states([f_st], None))), xan_vc_match_subpats(tail(pat), fids, fks, xan_vc_tag_env(env, mp, None), fp, genv))
        else:
            return xan_err_cat("Unsupported match pattern: ", str(hd))
    else:
        return cons(None, "Unsupported match pattern")

# Pair a symbolic environment with every state in a list.
def xan_vc_tag_env(env, sts, acc):
    if (sts is None):
        return reverse(acc)
    else:
        return xan_vc_tag_env(env, tail(sts), cons(cons(env, head(sts)), acc))

# Resolve formal struct/ADT field type specs into concrete semantic kinds under a type-parameter binding map.
def xan_vc_field_kinds(fspecs, smap, dmap, tp_bind, acc):
    if (fspecs is None):
        return cons(True, reverse(acc))
    else:
        k = xan_type_kind(tail(head(fspecs)), smap, dmap, tp_bind)
        if (k is None):
            return cons(None, None)
        else:
            return xan_vc_field_kinds(tail(fspecs), smap, dmap, tp_bind, cons(k, acc))

# Allocate fresh symbolic variables for unpacked ADT constructor fields. No range is assumed: payloads are never
# checked by `match` (a forged or generic payload may be a BigInt, float or any other value).
def xan_vc_alloc_adt_fields(pats, fks, st, acc):
    if (fks is None):
        return cons(reverse(acc), st)
    else:
        fk = head(fks)
        ar = xan_st_alloc_fresh(st, [sym("var"), "__adt_f", fk])
        return xan_vc_alloc_adt_fields(tail(pats), tail(fks), tail(ar), cons(head(ar), acc))

# Constrain sizeof(ctor) = 1 + sum(sizeof(adt_field_i)) to enable structural termination proofs.
def xan_vc_add_adt_sizeof_eq(sv_sz, fids, fks, st):
    r = xan_vc_sum_adt_sizes(fids, fks, st, xan_lin_const(1))
    return xan_st_add_eq_int(tail(r), xan_lin_sub(xan_lin_var(sv_sz), head(r)))

# Sum the structural sizeof terms of all ADT-typed fields of a constructor.
def xan_vc_sum_adt_sizes(fids, fks, st, lin_acc):
    if (fids is None):
        return cons(lin_acc, st)
    else:
        k = head(fks)
        if (pairp(k) and al_eq(head(k), sym("data"))):
            sr = xan_st_sizeof(st, head(fids))
            return xan_vc_sum_adt_sizes(tail(fids), tail(fks), tail(sr), xan_lin_add(lin_acc, xan_lin_var(head(sr))))
        else:
            return xan_vc_sum_adt_sizes(tail(fids), tail(fks), st, lin_acc)

# Match constructor sub-patterns left-to-right against unpacked field IDs, collecting matched and fallthrough states.
def xan_vc_match_subpats(pats, fids, fks, ests, fsts, genv):
    if ((pats is None) or (ests is None)):
        return cons(True, [ests, fsts])
    else:
        return xan_let_ok((r(xan_vc_match_subpat_one(head(pats), head(fids), head(fks), ests, genv, None, fsts)))(), xan_vc_match_subpats(tail(pats), tail(fids), tail(fks), al_at(r, 0), al_at(r, 1), genv))

# Match one constructor field pattern, expanding nested ADT fields into disjoint variants when refutable.
# The field value is bound as unvalidated (utd): `match` never checks payload types.
def xan_vc_match_subpat_one(pat, fid, fk, ests, genv, macc, facc):
    if (ests is None):
        return cons(True, [reverse(macc), facc])
    else:
        es = head(ests)
        env1 = head(es)
        st1 = tail(es)
        need_exp = (
            pairp(fk) and
            (
                al_eq(head(fk), sym("data")) and
                al_bool((not al_truthy(xan_pat_irrefutable_p(pat, xan_ge_vmap(genv)))))
            )
        )
        return xan_let_ok((er(
            (
                xan_vc_expand_adt_sts(fid, fk, [st1], genv, None)
                if al_truthy(need_exp)
                else cons(True, [st1])
            )
        ))(sr(xan_vc_match_arm_sts(pat, fid, xan_utd_kind(fk), env1, er, genv, None, None, None))), xan_vc_match_subpat_one(pat, fid, fk, tail(ests), genv, xan_rev_append(al_at(sr, 0), macc), xan_rev_append(al_at(sr, 1), facc)))

# Evaluate (or ...) pattern alternatives sequentially, threading unmatched states to subsequent alternatives.
def xan_vc_match_or_alts(alts, sv, sk, env, rem_sts, genv, macc):
    if ((alts is None) or (rem_sts is None)):
        return cons(True, [reverse(macc), rem_sts])
    else:
        return xan_let_ok((r(xan_vc_match_or_step(head(alts), sv, sk, env, rem_sts, genv, None, None)))(), xan_vc_match_or_alts(tail(alts), sv, sk, env, al_at(r, 1), genv, xan_rev_append(al_at(r, 0), macc)))

# Match one (or ...) alternative pattern across all remaining unmatched states.
def xan_vc_match_or_step(pat, sv, sk, env, sts, genv, macc, facc):
    if (sts is None):
        return cons(True, [reverse(macc), reverse(facc)])
    else:
        return xan_let_ok((r(xan_vc_match_pat(pat, sv, sk, env, head(sts), genv, True, None)))(), xan_vc_match_or_step(pat, sv, sk, env, tail(sts), genv, xan_rev_append(al_at(r, 0), macc), xan_rev_append(al_at(r, 1), facc)))

# Expand a data-typed value sv into disjoint variant states so nested ADT matches close cleanly!
def xan_vc_expand_adt_variants(vlist, sv, sk, tp_bind, st, genv, acc):
    if (vlist is None):
        return xan_vc_prune_states(reverse(acc), None)
    else:
        v = head(vlist)
        vn = head(v)
        fspecs = tail(v)
        fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None)
        if (head(fkr) is None):
            return xan_err_cat("Could not resolve ADT variant field types for ", str(vn))
        else:
            fks = tail(fkr)
            ar = xan_vc_alloc_adt_fields(fspecs, fks, st, None)
            fids = head(ar)
            s1 = tail(ar)
            cr = xan_st_app(s1, ("ctor:" + str(vn)), cons(sym("ctor"), vn), fids, sk)
            cid = head(cr)
            s2 = tail(cr)
            sr_sv = xan_st_sizeof(s2, sv)
            s3 = xan_vc_add_adt_sizeof_eq(head(sr_sv), fids, fks, tail(sr_sv))
            s4 = xan_st_add_teq(s3, sv, cid)
            return xan_vc_expand_adt_variants(tail(vlist), sv, sk, tp_bind, st, genv, cons(s4, acc))

# Expand every unexpanded ADT scrutinee state into disjoint variant cases before matching.
def xan_vc_expand_adt_sts(sv, sk, sts, genv, acc):
    if (sts is None):
        return cons(True, reverse(acc))
    else:
        st = head(sts)
        if (pairp(sk) and
            al_eq(head(sk), sym("data")) and
            (head(tail(sk)) in xan_ge_dmap(genv)) and
            (xan_vc_find_bound_ctor(sv, st) is None)):
            drec = xan_ge_dmap(genv).get(head(tail(sk)))
            tp_bind = xan_bind_tparams(al_at(drec, 0), tail(tail(sk)), {})
            return xan_let_ok((er(xan_vc_expand_adt_variants(al_at(drec, 1), sv, sk, tp_bind, st, genv, None)))(), xan_vc_expand_adt_sts(sv, sk, tail(sts), genv, xan_rev_append(er, acc)))
        else:
            return xan_vc_expand_adt_sts(sv, sk, tail(sts), genv, cons(st, acc))

# Check if pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
def xan_pat_is_ctor_refut_p(p, vmap, smap):
    if (symbolp(p) and (not (p is None)) and (p in vmap) and (al_at(vmap.get(p), 2) is None)):
        return True
    elif (pairp(p) and al_eq(head(p), sym("or"))):
        return xan_pats_any_ctor_refut_p(tail(p), vmap, smap)
    elif (pairp(p) and symbolp(head(p)) and ((head(p) in vmap) or (head(p) in smap))):
        return True
    else:
        return None

# True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
def xan_pats_any_ctor_refut_p(ps, vmap, smap):
    if (not pairp(ps)):
        return None
    elif al_truthy(xan_pat_is_ctor_refut_p(head(ps), vmap, smap)):
        return True
    else:
        return xan_pats_any_ctor_refut_p(tail(ps), vmap, smap)

# Pre-scan nested constructor sub-patterns inside `pat`, threading `marks` left-to-right across `(or ...)` alternatives.
def xan_prescan_nested_pat(pat, vmap, smap, marks):
    if (pairp(pat) and symbolp(head(pat)) and ((head(pat) in vmap) or (head(pat) in smap))):
        return xan_prescan_ctor_args(str(head(pat)), tail(pat), 0, vmap, smap, marks)
    else:
        return cons(True, marks)

# Pre-scan one constructor argument at key `k = "ctor:idx"`, walking nested `(or ...)` alternatives sequentially.
def xan_prescan_ctor_arg(k, a, vmap, smap, marks):
    if (pairp(a) and al_eq(head(a), sym("or"))):
        return xan_prescan_arg_or(k, tail(a), vmap, smap, marks)
    elif ((k in marks) and al_truthy(xan_pat_wild_like_p(a, vmap))):
        return cons(
            None,
            "Nested catch-all sub-pattern on an unvalidated ADT/struct payload is unmodeled; match every constructor explicitly"
        )
    else:
        return xan_let_ok((m1(xan_prescan_nested_pat(a, vmap, smap, marks)))(), cons(True, (map_put(m1, k, True) if al_truthy(xan_pat_is_ctor_refut_p(a, vmap, smap)) else m1)))

# Walk alternatives of a nested `(or ...)` inside a constructor argument, updating `marks` after each alternative.
def xan_prescan_arg_or(k, alts, vmap, smap, marks):
    if (not pairp(alts)):
        return cons(True, marks)
    else:
        return xan_let_ok((m1(xan_prescan_ctor_arg(k, head(alts), vmap, smap, marks)))(), xan_prescan_arg_or(k, tail(alts), vmap, smap, m1))

# Walk constructor sub-patterns `args` from left to right, rejecting marked catch-alls and updating `marks`.
def xan_prescan_ctor_args(cname, args, idx, vmap, smap, marks):
    if (not pairp(args)):
        return cons(True, marks)
    else:
        k = (cname + (":" + str(idx)))
        return xan_let_ok((m1(xan_prescan_ctor_arg(k, head(args), vmap, smap, marks)))(), xan_prescan_ctor_args(cname, tail(args), al_wrap((idx + 1)), vmap, smap, m1))

# Pre-scan one top-level clause pattern, threading `marks` sequentially across top-level `(or ...)` alternatives.
def xan_prescan_top_pat(pat, sk, utd_adt_p, vmap, smap, marks):
    if (pairp(pat) and al_eq(head(pat), sym("or"))):
        return xan_prescan_top_or(tail(pat), sk, utd_adt_p, vmap, smap, marks)
    elif (al_truthy(utd_adt_p) and al_truthy(xan_pat_wild_like_p(pat, vmap))):
        return cons(
            None,
            ("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: " + str(sk))
        )
    elif ((al_len(marks) > 0) and al_truthy(xan_pat_wild_like_p(pat, vmap))):
        return cons(
            None,
            "Catch-all match arm after a nested ADT/struct payload pattern is unmodeled (forged payload fallthrough); match every constructor explicitly"
        )
    else:
        return xan_prescan_nested_pat(pat, vmap, smap, marks)

# Walk top-level `(or ...)` alternatives sequentially so later catch-alls after refutable patterns fail closed.
def xan_prescan_top_or(alts, sk, utd_adt_p, vmap, smap, marks):
    if (not pairp(alts)):
        return cons(True, marks)
    else:
        return xan_let_ok((m1(xan_prescan_top_pat(head(alts), sk, utd_adt_p, vmap, smap, marks)))(), xan_prescan_top_or(tail(alts), sk, utd_adt_p, vmap, smap, m1))

# Pre-scan ALL clauses of a match before state-reduction short-circuiting so V-05 rejects:
# (1) any catch-all arm on an unvalidated ADT/struct scrutinee (even trailing after exhaustive constructors), and
# (2) any catch-all arm (outer, nested, or later inside an `(or ...)`) following a refutable nested ADT/struct pattern.
def xan_vc_prescan_match_utd(cls, sk, utd_adt_p, vmap, smap, marks):
    if (cls is None):
        return cons(True, None)
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return cons(None, "Malformed match clause")
        else:
            return xan_let_ok((marks2(xan_prescan_top_pat(al_at(sr, 1), sk, utd_adt_p, vmap, smap, marks)))(), xan_vc_prescan_match_utd(tail(cls), sk, utd_adt_p, vmap, smap, marks2))

# Match arm dispatcher across all clauses (pre-scans all arms for V-05 soundness, then expands ADT scrutinee!)
def xan_vc_eval_match_clauses(cls, sv, sk, env, sts, cov_adts, genv, exp_k, acc_brs):
    bk = xan_strip_utd(sk)
    utd_adt_p = (
        (pairp(bk) and (al_eq(head(bk), sym("data")) or al_eq(head(bk), sym("struct"))))
        if al_truthy(xan_utd_p(sk))
        else None
    )
    return xan_let_ok((_chk(xan_vc_prescan_match_utd(cls, bk, utd_adt_p, xan_ge_vmap(genv), xan_ge_smap(genv), {})))(), xan_let_ok((er(
        (
            xan_vc_expand_adt_sts(sv, bk, sts, genv, None)
            if (pairp(bk) and al_eq(head(bk), sym("data")))
            else cons(True, sts)
        )
    ))(), xan_vc_eval_match_clauses_loop(cls, sv, sk, env, er, cov_adts, genv, exp_k, acc_brs)))

# Retype a matched-ADT branch returning a known constructor `vn` from `(data D s1..sn)` to `exp-k = (data D t1..tn)`
# when `vn`'s instantiated field kinds are identical under both parameter lists (e.g. `(Err e)` / `(None)` short-circuit).
def xan_vc_retype_ctor_brs(brs, exp_k, genv, acc):
    if (brs is None):
        return reverse(acc)
    else:
        b = head(brs)
        rid = al_at(b, 0)
        rk = al_at(b, 1)
        st = al_at(b, 2)
        bk = xan_strip_utd(rk)
        ek = xan_strip_utd(exp_k)
        b2 = (
            (
                lambda ci:
                    (
                        b
                        if (ci is None)
                        else (
                            lambda vn:
                                (
                                    lambda drec:
                                        (
                                            lambda vrec:
                                                (
                                                    b
                                                    if (vrec is None)
                                                    else (
                                                        lambda fspecs:
                                                            (
                                                                lambda tp_b:
                                                                    (
                                                                        lambda tp_e:
                                                                            (
                                                                                lambda fkb:
                                                                                    (
                                                                                        lambda fke:
                                                                                            (
                                                                                                [rid, (xan_utd_kind(ek) if al_truthy(xan_utd_p(rk)) else ek), st]
                                                                                                if (al_truthy(head(fkb)) and al_truthy(head(fke)) and al_equal(tail(fkb), tail(fke)))
                                                                                                else b
                                                                                            )
                                                                                    )(xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_e, None))
                                                                            )(xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_b, None))
                                                                    )(xan_bind_tparams(al_at(drec, 0), tail(tail(ek)), {}))
                                                            )(xan_bind_tparams(al_at(drec, 0), tail(tail(bk)), {}))
                                                    )(tail(vrec))
                                                )
                                        )((None if (drec is None) else assoc(vn, al_at(drec, 1))))
                                )(xan_ge_dmap(genv).get(head(tail(bk))))
                        )(head(ci))
                    )
            )(xan_vc_find_bound_ctor(rid, st))
            if (pairp(bk) and
                al_eq(head(bk), sym("data")) and
                pairp(ek) and
                al_eq(head(ek), sym("data")) and
                al_eq(head(tail(bk)), head(tail(ek))) and
                (not al_equal(bk, ek)))
            else b
        )
        return xan_vc_retype_ctor_brs(tail(brs), exp_k, genv, cons(b2, acc))

# Walk match clauses, evaluating :when guards and bodies on matched states and failing on reachable fallthrough.
def xan_vc_eval_match_clauses_loop(cls, sv, sk, env, sts, cov_adts, genv, exp_k, acc_brs):
    if (sts is None):
        return cons(True, reverse(acc_brs))
    elif (cls is None):
        return cons(None, "Match error: reachable non-exhaustive fallthrough in verified function")
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_at(sr, 0) is None):
            return cons(None, "Malformed match clause")
        else:
            pat = al_at(sr, 1)
            hasg = al_at(sr, 2)
            guard = al_at(sr, 3)
            body = al_at(sr, 4)
            return xan_let_ok((mr(xan_vc_match_arm_sts(pat, sv, sk, env, sts, genv, True, None, None)))(), (
                lambda m_ests:
                    (
                        lambda f_sts:
                            xan_let_ok((gr(
                                (
                                    xan_vc_eval_guard_ests(guard, m_ests, genv, None, None)
                                    if al_truthy(hasg)
                                    else cons(True, cons(m_ests, None))
                                )
                            ))(), (
                                lambda run_ests:
                                    (
                                        lambda gfail_sts:
                                            xan_let_ok((br0(xan_vc_eval_over_ests(body, run_ests, genv, exp_k, None)))(), (
                                                lambda br:
                                                    (
                                                        lambda next_sts:
                                                            (
                                                                lambda cv:
                                                                    (
                                                                        lambda ncov:
                                                                            xan_vc_eval_match_clauses_loop(tail(cls), sv, sk, env, next_sts, ncov, genv, exp_k, xan_rev_append(br, acc_brs))
                                                                    )((cov_adts if (cv is None) else map_put(cov_adts, cv, True)))
                                                            )((None if al_truthy(hasg) else xan_pat_top_ctor_covered(pat, xan_ge_vmap(genv))))
                                                    )(xan_append_fast(f_sts, gfail_sts))
                                            )((br0 if (exp_k is None) else xan_vc_retype_ctor_brs(br0, exp_k, genv, None))))
                                    )(tail(gr))
                            )(head(gr)))
                    )(al_at(mr, 1))
            )(al_at(mr, 0)))

# Match a single clause's top-level pattern against every currently surviving fallthrough state.
def xan_vc_match_arm_sts(pat, sv, sk, env, sts, genv, is_top, macc, facc):
    if (sts is None):
        return cons(True, [reverse(macc), reverse(facc)])
    else:
        return xan_let_ok((r(xan_vc_match_pat(pat, sv, sk, env, head(sts), genv, None, is_top)))(), xan_vc_match_arm_sts(pat, sv, sk, env, tail(sts), genv, is_top, xan_rev_append(al_at(r, 0), macc), xan_rev_append(al_at(r, 1), facc)))

# Split pattern-matched (env . state) pairs across a :when guard into guard-true and guard-false paths.
def xan_vc_eval_guard_ests(guard, ests, genv, tacc, facc):
    if (ests is None):
        return cons(True, cons(reverse(tacc), reverse(facc)))
    else:
        es = head(ests)
        env1 = head(es)
        st1 = tail(es)
        return xan_let_ok((r(xan_vc_eval_cond(guard, env1, st1, genv)))(), xan_vc_eval_guard_ests(guard, tail(ests), genv, xan_rev_append(xan_vc_tag_env(env1, head(r), None), tacc), xan_rev_append(tail(r), facc)))

# Termination & Decreases Measure Verification on Self-Recursive Calls
def xan_vc_eval_measure_expr(mexpr, env, st, genv):
    return xan_let_ok((er(xan_vc_eval(mexpr, env, st, genv, None)))(), (
        cons(None, "decreases measure must be deterministic (single branch)")
        if (not al_num_eq(xan_proper_list_len(er), 1))
        else (
            lambda b:
                (
                    lambda id:
                        (
                            lambda k:
                                (
                                    lambda s1:
                                        (cons(True, cons(id, s1)) if al_eq(k, sym("int")) else ((lambda lr: cons(True, cons(head(lr), tail(lr))))(xan_st_vlen(s1, id)) if (al_eq(k, sym("i64vec")) or
                                            al_eq(k, sym("i32vec")) or
                                            al_eq(k, sym("u8vec")) or
                                            al_eq(k, sym("f32vec")) or
                                            al_truthy(xan_list_kind_p(k))) else ((lambda sr: cons(True, cons(head(sr), tail(sr))))(xan_st_sizeof(s1, id)) if (pairp(k) and al_eq(head(k), sym("data"))) else cons(None, ("Unsupported decreases measure type: " + str(k))))))
                                )(al_at(b, 2))
                        )(al_at(b, 1))
                )(al_at(b, 0))
        )(head(er))
    ))

# Evaluate all expressions in a (decreases ...) tuple into non-negative integer measure term IDs.
def xan_vc_eval_measures(decs, env, st, genv, acc):
    if (decs is None):
        return cons(True, cons(reverse(acc), st))
    else:
        return xan_let_ok((r(xan_vc_eval_measure_expr(head(decs), env, st, genv)))(), xan_vc_eval_measures(tail(decs), env, tail(r), genv, cons(head(r), acc)))

# Build lexicographic strict decrease negated states:
# Must prove: all cur_j >= 0, all arg_j >= 0, AND (arg_0 < cur_0 \/ (arg_0 = cur_0 /\ arg_1 < cur_1) \/ ...)
def xan_vc_prove_all_nonneg(ids, st, desc):
    if (ids is None):
        return cons(True, st)
    else:
        return xan_let_ok((r(xan_vc_prove_le(st, xan_lin_var_c(head(ids), -1), (desc + " >= 0"))))(), xan_vc_prove_all_nonneg(tail(ids), r, desc))

# V-06: the compiled `decreases` check traps unless every int measure is >= 0 on entry, so prove that under the
# requires for recursive and non-recursive functions alike (list/vector lengths and ADT sizes are never negative).
def xan_vc_prove_entry_measures(decs, env, st, genv, nm):
    if (decs is None):
        return cons(True, st)
    else:
        return xan_let_ok((er(xan_vc_eval(head(decs), env, st, genv, None)))(), (
            cons(None, "decreases measure must be deterministic (single branch)")
            if (not al_num_eq(xan_proper_list_len(er), 1))
            else (
                lambda b:
                    (
                        lambda id:
                            (
                                lambda k:
                                    (
                                        lambda s1:
                                            (
                                                xan_let_ok((s2(xan_vc_prove_le(s1, xan_lin_var_c(id, -1), ("decreases measure >= 0 on entry to " + str(nm)))))(), xan_vc_prove_entry_measures(tail(decs), env, s2, genv, nm))
                                                if al_eq(k, sym("int"))
                                                else xan_vc_prove_entry_measures(tail(decs), env, s1, genv, nm)
                                            )
                                    )(al_at(b, 2))
                            )(al_at(b, 1))
                    )(al_at(b, 0))
            )(head(er))
        ))

# Preserve updated VC and certificate counters from a sub-proof without leaking temporary path hypotheses.
def xan_st_with_counts(st, n_vc, n_cert):
    return [al_at(st, 0), al_at(st, 1), al_at(st, 2), al_at(st, 3), al_at(st, 4), al_at(st, 5), n_vc, n_cert]

# Lex decrease check: cur-ids and arg-ids (non-empty same length).
# To prove (a0 < c0 \/ (a0 = c0 /\ rest)):
# Refute (a0 > c0) AND refute (a0 = c0 /\ ~rest), NEVER leaking temporary a0 = c0 into returned state!
def xan_vc_prove_lex_dec(cur_ids, arg_ids, st):
    if (cur_ids is None):
        return cons(None, "Verification failed: decreases measure did not strictly decrease")
    else:
        c0 = head(cur_ids)
        a0 = head(arg_ids)
        return xan_let_ok((st1(xan_vc_prove_le(st, xan_lin_sub(xan_lin_var(a0), xan_lin_var(c0)), "decreases measure <= previous")))(), (
            lambda st_eq:
                (
                    (
                        lambda dr:
                            (cons(True, xan_st_bump_vc(st1, 1, 1)) if al_eq(head(dr), sym("dead")) else (cons(None, tail(dr)) if al_eq(head(dr), sym("kernel-err")) else cons(None, "Verification failed: decreases measure not strictly smaller")))
                    )(xan_st_check_dead(st_eq))
                    if (tail(cur_ids) is None)
                    else xan_let_ok((r2(xan_vc_prove_lex_dec(tail(cur_ids), tail(arg_ids), st_eq)))(), cons(True, xan_st_with_counts(st1, al_at(r2, 6), al_at(r2, 7))))
                )
        )(xan_st_add_eq_int(st1, xan_lin_sub(xan_lin_var(a0), xan_lin_var(c0)))))

# Collect entry and recursive-call sizeof term IDs for all ADT parameters in fixed parameter order.
def xan_vc_collect_adt_sizes(adt_ps, arg_ids, st, c_acc, a_acc):
    if (adt_ps is None):
        return [reverse(c_acc), reverse(a_acc), st]
    else:
        p = head(adt_ps)
        pidx = head(p)
        pvid = tail(p)
        avid = nth(pidx, arg_ids)
        sr1 = xan_st_sizeof(st, pvid)
        sr2 = xan_st_sizeof(tail(sr1), avid)
        return xan_vc_collect_adt_sizes(tail(adt_ps), arg_ids, tail(sr2), cons(head(sr1), c_acc), cons(head(sr2), a_acc))

# Structural ADT termination: FIXED global lexicographic order over (sizeof(adt_0), ..., sizeof(adt_{k-1})).
# Every sizeof(t) >= 1 >= 0, so lex order over Nat^k is strictly well-founded across all call sites!
def xan_vc_prove_adt_dec(adt_ps, arg_ids, st):
    if (adt_ps is None):
        return cons(None, "Verification failed: recursive call requires (decreases ...) or ADT structural param")
    else:
        sv = xan_vc_collect_adt_sizes(adt_ps, arg_ids, st, None, None)
        cids = al_at(sv, 0)
        aids = al_at(sv, 1)
        st1 = al_at(sv, 2)
        return xan_vc_prove_lex_dec(cids, aids, st1)

# Return true if any type expression in a list mentions a symbol from tps.
def xan_type_list_has_tparam_p(xs, tps):
    if (xs is None):
        return None
    elif al_truthy(xan_type_has_tparam_p(head(xs), tps)):
        return True
    else:
        return xan_type_list_has_tparam_p(tail(xs), tps)

# Return true if a type expression mentions any function type parameter from tps (recursively).
def xan_type_has_tparam_p(ty, tps):
    if (tps is None):
        return None
    elif symbolp(ty):
        return al_bool((not (member(ty, tps) is None)))
    elif (pairp(ty) and al_truthy(xan_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        s = string_downcase(str(head(ty)))
        if (al_eq(hd, sym("__xan_nom")) or al_equal(s, "struct")):
            return None
        elif (al_equal(s, "fn") and
            (al_num_eq(xan_proper_list_len(ty), 3) or al_num_eq(xan_proper_list_len(ty), 4)) and
            al_truthy(xan_proper_list_p(head(tail(ty))))):
            return al_or(
                xan_type_list_has_tparam_p(head(tail(ty)), tps),
                lambda: xan_type_has_tparam_p(nth(2, ty), tps)
            )
        else:
            return xan_type_list_has_tparam_p(tail(ty), tps)
    else:
        return None

# Apply per-slot utd wrapping to a polymorphic (values ...) return kind for slots mentioning tps.
def xan_mark_poly_ret_list(raw_tys, inst_ks, tps, acc):
    if ((raw_tys is None) or (inst_ks is None)):
        return reverse(acc)
    else:
        return xan_mark_poly_ret_list(tail(raw_tys), tail(inst_ks), tps, cons(xan_mark_poly_ret_kind(head(raw_tys), head(inst_ks), tps), acc))

# Return true if any semantic kind in a list contains an abstract (tparam . sym) kind.
def xan_kind_list_has_tparam_p(ks):
    if (ks is None):
        return None
    elif al_truthy(xan_kind_has_tparam_p(head(ks))):
        return True
    else:
        return xan_kind_list_has_tparam_p(tail(ks))

# Return true if a semantic kind contains an abstract (tparam . sym) kind.
def xan_kind_has_tparam_p(k):
    if (not pairp(k)):
        return None
    elif al_eq(head(k), sym("tparam")):
        return True
    elif (al_eq(head(k), sym("utd")) or
        al_eq(head(k), sym("list")) or
        al_eq(head(k), sym("vec")) or
        al_eq(head(k), sym("pvec")) or
        al_eq(head(k), sym("opt"))):
        return xan_kind_has_tparam_p(tail(k))
    elif (al_eq(head(k), sym("tuple")) or al_eq(head(k), sym("values"))):
        return xan_kind_list_has_tparam_p(tail(k))
    elif (al_eq(head(k), sym("map")) or al_eq(head(k), sym("pair"))):
        return al_or(xan_kind_has_tparam_p(head(tail(k))), lambda: xan_kind_has_tparam_p(tail(tail(k))))
    elif al_eq(head(k), sym("fn")):
        return al_or(xan_kind_list_has_tparam_p(head(tail(k))), lambda: xan_kind_has_tparam_p(tail(tail(k))))
    elif al_eq(head(k), sym("fn-eff")):
        return al_or(
            xan_kind_list_has_tparam_p(head(tail(tail(k)))),
            lambda: xan_kind_has_tparam_p(tail(tail(tail(k))))
        )
    elif (al_eq(head(k), sym("struct")) or al_eq(head(k), sym("data"))):
        return xan_kind_list_has_tparam_p(tail(tail(k)))
    else:
        return None

# Mark instantiated return kinds (and individual (values ...) slots) mentioning unguarded type parameters as utd (C6).
def xan_mark_poly_ret_kind(raw_rt, inst_k, tps):
    if (tps is None):
        return inst_k
    elif (al_truthy(xan_values_kind_p(inst_k)) and
        pairp(raw_rt) and
        symbolp(head(raw_rt)) and
        al_equal(string_downcase(str(head(raw_rt))), "values")):
        return cons(sym("values"), xan_mark_poly_ret_list(tail(raw_rt), tail(inst_k), tps, None))
    elif (al_truthy(xan_type_has_tparam_p(raw_rt, tps)) and
        (not al_truthy(xan_kind_has_tparam_p(inst_k)))):
        return xan_utd_kind(inst_k)
    else:
        return inst_k

# Bind callee params to argument ids/kinds: a guarded scalar/non-bool/non-opt/non-tuple param (gs flag) binds an
# unvalidated argument with the formal kind; polymorphic, bool, (? T), and tuple params keep their actual kind.
def xan_vc_bind_call_env(pnames, aids, aks, pks, gs, env):
    if (pnames is None):
        return env
    else:
        ak = head(aks)
        pk = head(pks)
        bk = (
            pk
            if (al_truthy(xan_utd_p(ak)) and
                al_truthy(head(gs)) and
                (not (pk is None)) and
                (not al_truthy(xan_bool_or_opt_bool_p(pk))) and
                (not al_truthy(xan_opt_kind_p(pk))) and
                (not al_truthy(xan_tuple_kind_p(pk))))
            else ak
        )
        return xan_vc_bind_call_env(tail(pnames), tail(aids), tail(aks), tail(pks), tail(gs), map_put(env, head(pnames), cons(head(aids), bk)))

# Per-parameter runtime-guard flags of a signature: any parameter mentioning a function type parameter is unguarded.
def xan_sig_param_guards(sig):
    tps = al_at(sig, 8)
    ptys = al_at(sig, 9)
    if (tps is None):
        return xan_repeat_kind(xan_proper_list_len(al_at(sig, 0)), True, None)
    else:
        return xan_list_map((lambda pt: al_bool((not al_truthy(xan_type_has_tparam_p(pt, tps))))), ptys)

# Does a signature's return type mention any function type parameter (unguarded polymorphic return, C6)?
def xan_sig_ret_bare_tparam_p(sig):
    return xan_type_has_tparam_p(al_at(sig, 10), al_at(sig, 8))

# Apply an inlined callee's runtime return guard to its result branches: an unvalidated result of a guarded concrete
# non-values/non-bool/non-opt/non-tuple kind is validated by the return guard; unguarded, values, bool, (? T), and tuple results stay utd.
def xan_vc_guard_ret_brs(brs, ret_k, guarded, acc):
    if (brs is None):
        return reverse(acc)
    else:
        b = head(brs)
        k = al_at(b, 1)
        eff_ret = xan_unwrap_single_val(ret_k)
        if (al_truthy(guarded) and
            (not al_truthy(xan_values_kind_p(ret_k))) and
            al_truthy(xan_utd_p(k)) and
            (not al_truthy(xan_bool_or_opt_bool_p(eff_ret))) and
            (not al_truthy(xan_opt_kind_p(eff_ret))) and
            (not al_truthy(xan_tuple_kind_p(eff_ret))) and
            al_truthy(xan_kind_compat_p(tail(k), eff_ret))):
            return xan_vc_guard_ret_brs(tail(brs), ret_k, guarded, cons(
                [
                    al_at(b, 0),
                    eff_ret,
                    (
                        xan_st_assume_range(al_at(b, 2), al_at(b, 0), xan_fx_min(), xan_fx_max())
                        if al_eq(eff_ret, sym("int"))
                        else al_at(b, 2)
                    )
                ],
                acc
            ))
        else:
            return xan_vc_guard_ret_brs(tail(brs), ret_k, guarded, cons(b, acc))

# Verify call argument count and kind compatibility against a function or constructor signature; the callee's
# or constructor's runtime guard re-validates an unvalidated (utd) argument's top-level shape.
def xan_vc_check_arg_kinds(aks, pkinds, fn_nm):
    if ((aks is None) and (pkinds is None)):
        return cons(True, None)
    elif ((aks is None) or (pkinds is None)):
        return xan_err_cat("Arity mismatch in call to ", str(fn_nm))
    elif (not al_truthy(xan_kind_guard_compat_p(head(aks), head(pkinds), True))):
        return cons(
            None,
            ("Type mismatch in call to " + str(fn_nm) + ": expected " + str(head(pkinds)) + ", got " + str(head(aks)))
        )
    else:
        return xan_vc_check_arg_kinds(tail(aks), tail(pkinds), fn_nm)

# Constant vector literals #(...) / (__xa_vec_lit ...) have kind 'vec and exact length n.
# Elements can be heterogeneous quoted datums, so do NOT assert element types.
def xan_vc_eval_vec_lit(st, n):
    ar = xan_st_alloc_fresh(st, [sym("var"), "__vec_lit", sym("vec")])
    vid = head(ar)
    lr = xan_st_vlen(tail(ar), vid)
    s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))))
    return cons(True, [[vid, sym("vec"), s2]])

# Evaluate one quoted datum inside a vector literal against an expected tuple slot kind.
def xan_vc_eval_vec_lit_datum(el, ek, st):
    if numberp(el):
        cr = xan_st_int_const(st, el)
        id = head(cr)
        s1 = tail(cr)
        if (not al_truthy(xan_kind_compat_p(sym("int"), ek))):
            return cons(None, ("Tuple literal element type mismatch: expected " + str(ek) + ", got int"))
        else:
            return xan_let_ok((s2(
                (
                    xan_vc_prove_range(s1, id, xan_fx_min(), xan_fx_max(), "tuple literal i64 element fix61")
                    if (al_eq(ek, sym("int")) or (al_truthy(xan_opt_kind_p(ek)) and al_eq(tail(ek), sym("int"))))
                    else cons(True, s1)
                )
            ))(), cons(True, cons(id, s2)))
    elif stringp(el):
        if (not al_truthy(xan_kind_compat_p(sym("str"), ek))):
            return cons(None, ("Tuple literal element type mismatch: expected " + str(ek) + ", got str"))
        else:
            ar = xan_st_lit(st, el, sym("str"))
            lr = xan_st_vlen(tail(ar), head(ar))
            s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - al_len(el)))))
            return cons(True, cons(head(ar), s2))
    elif al_eq(el, True):
        if (not al_truthy(xan_kind_compat_p(sym("bool"), ek))):
            return cons(None, ("Tuple literal element type mismatch: expected " + str(ek) + ", got bool"))
        else:
            return cons(True, cons(xan_st_true_id(), st))
    elif (el is None):
        if al_truthy(xan_list_kind_p(ek)):
            ar = xan_st_lit(st, None, ek)
            lr = xan_st_vlen(tail(ar), head(ar))
            s2 = xan_st_add_eq_int(tail(lr), xan_lin_var(head(lr)))
            return cons(True, cons(head(ar), s2))
        elif al_truthy(xan_opt_kind_p(ek)):
            ar = xan_st_lit(st, None, ek)
            return cons(True, cons(head(ar), tail(ar)))
        elif al_eq(ek, sym("bool")):
            return cons(True, cons(xan_st_false_id(), st))
        else:
            return cons(None, ("Tuple literal element type mismatch: expected " + str(ek) + ", got nil"))
    elif symbolp(el):
        if (not al_truthy(xan_kind_compat_p(sym("sym"), ek))):
            return cons(None, ("Tuple literal element type mismatch: expected " + str(ek) + ", got sym"))
        else:
            ar = xan_st_lit(st, el, sym("sym"))
            return cons(True, cons(head(ar), tail(ar)))
    elif vecp(el):
        return xan_let_ok((brs(xan_vc_eval_vec_lit_typed(st, xan_vec_to_list(el), ek)))(), (
            lambda b:
                (
                    cons(
                        None,
                        ("Tuple literal nested vector mismatch: expected " + str(ek) + ", got " + str(al_at(b, 1)))
                    )
                    if (not al_truthy(xan_kind_compat_p(al_at(b, 1), ek)))
                    else cons(True, cons(al_at(b, 0), al_at(b, 2)))
                )
        )(head(brs)))
    else:
        return cons(None, "Unsupported datum in tuple vector literal")

# Check all quoted elements of a vector literal against expected tuple element kinds.
def xan_vc_eval_tuple_lit_elems(els, eks, st, acc):
    if ((els is None) and (eks is None)):
        return cons(True, cons(reverse(acc), st))
    elif ((els is None) or (eks is None)):
        return cons(None, "Tuple literal arity mismatch")
    else:
        return xan_let_ok((r(xan_vc_eval_vec_lit_datum(head(els), head(eks), st)))(), xan_vc_eval_tuple_lit_elems(tail(els), tail(eks), tail(r), cons(head(r), acc)))

# Evaluate a vector literal against an optional expected tuple kind, verifying arity and per-slot types.
def xan_vc_eval_vec_lit_typed(st, els, exp_k):
    tup_k = (exp_k if al_truthy(xan_tuple_kind_p(exp_k)) else (tail(exp_k) if (al_truthy(xan_opt_kind_p(exp_k)) and al_truthy(xan_tuple_kind_p(tail(exp_k)))) else None))
    if (tup_k is None):
        return xan_vc_eval_vec_lit(st, xan_proper_list_len(els))
    else:
        eks = tail(tup_k)
        m = xan_proper_list_len(eks)
        n = xan_proper_list_len(els)
        if (not al_num_eq(n, m)):
            return cons(None, ("Tuple literal arity mismatch: expected " + str(m) + ", got " + str(n)))
        else:
            return xan_let_ok((er(xan_vc_eval_tuple_lit_elems(els, eks, st, None)))(), (
                lambda ids:
                    (
                        lambda s1:
                            (
                                lambda ar:
                                    (
                                        lambda tid:
                                            (lambda s2: cons(True, [[tid, tup_k, s2]]))(xan_st_assume_tuple_len(tail(ar), tid, tup_k))
                                    )(head(ar))
                            )(xan_st_app(s1, "tuple", sym("tuple"), ids, tup_k))
                    )(tail(er))
            )(head(er)))

# Verify every element kind in a (vec ...) construction fits an expected homogeneous element kind and fix61 bounds.
def xan_vc_check_vec_homog_elems(aids, aks, ek, st):
    if (aids is None):
        return cons(True, st)
    else:
        aid = head(aids)
        ak = head(aks)
        if (not al_truthy(xan_kind_guard_compat_p(ak, ek, True))):
            return cons(None, ("vec element type mismatch: expected " + str(ek) + ", got " + str(ak)))
        else:
            return xan_let_ok((s1(
                (
                    xan_vc_prove_range(st, aid, xan_fx_min(), xan_fx_max(), "vec i64 element fix61")
                    if (al_eq(ek, sym("int")) and al_eq(ak, sym("int")))
                    else cons(True, st)
                )
            ))(), xan_vc_check_vec_homog_elems(tail(aids), tail(aks), ek, s1))

# Check whether any kind in a list is unvalidated (utd) or invalid for an inferred tuple slot.
def xan_vc_infer_tuple_kinds(aks, has_utd, acc):
    if (aks is None):
        return cons(True, cons(reverse(acc), has_utd))
    else:
        ak = head(aks)
        if (al_truthy(xan_kind_has_any_p(ak)) or al_truthy(xan_values_kind_p(ak))):
            return cons(None, "vec element has unmodeled/multi-value kind")
        else:
            return xan_vc_infer_tuple_kinds(tail(aks), (has_utd if al_truthy(has_utd) else xan_utd_p(ak)), cons(xan_strip_utd(ak), acc))

# Prove fix61 bounds on every validated int slot of a constructed tuple.
def xan_vc_prove_tuple_slot_ranges(aids, aks, eks, st):
    if (aids is None):
        return cons(True, st)
    else:
        aid = head(aids)
        ak = head(aks)
        ek = head(eks)
        return xan_let_ok((s1(
            (
                xan_vc_prove_range(st, aid, xan_fx_min(), xan_fx_max(), "tuple i64 element fix61")
                if (al_eq(ak, sym("int")) and
                    (al_eq(ek, sym("int")) or (al_truthy(xan_opt_kind_p(ek)) and al_eq(tail(ek), sym("int")))))
                else cons(True, st)
            )
        ))(), xan_vc_prove_tuple_slot_ranges(tail(aids), tail(aks), tail(eks), s1))

# Return true if any semantic kind in a list is unvalidated (utd).
def xan_any_utd_p(ks):
    if (ks is None):
        return None
    elif al_truthy(xan_utd_p(head(ks))):
        return True
    else:
        return xan_any_utd_p(tail(ks))

# Build symbolic tuple or vector terms across all branches of a (vec e1 ... eN) call.
def xan_vc_eval_vec_ctor_brs(brs, mode, target_k, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        aids = al_at(b, 0)
        aks = al_at(b, 1)
        st = al_at(b, 2)
        n = xan_proper_list_len(aids)
        if al_eq(mode, sym("tuple")):
            eks = tail(target_k)
            return xan_let_ok((_tc(xan_vc_check_arg_kinds(aks, eks, sym("tuple"))))(s1(xan_vc_prove_tuple_slot_ranges(aids, aks, eks, st))), (
                lambda ar:
                    (
                        lambda tid:
                            (
                                lambda s2:
                                    (
                                        lambda rk:
                                            xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons([tid, rk, s2], acc))
                                    )((xan_utd_kind(target_k) if al_truthy(xan_any_utd_p(aks)) else target_k))
                            )(xan_st_assume_tuple_len(tail(ar), tid, target_k))
                    )(head(ar))
            )(xan_st_app(s1, "tuple", sym("tuple"), aids, target_k)))
        elif al_eq(mode, sym("pvec-typed")):
            ek = tail(target_k)
            return xan_let_ok((s1(xan_vc_check_vec_homog_elems(aids, aks, ek, st)))(), (
                lambda ar:
                    (
                        lambda vid:
                            (
                                lambda lr:
                                    (
                                        lambda s2:
                                            xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons([vid, target_k, s2], acc))
                                    )(xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n)))))
                            )(xan_st_vlen(tail(ar), vid))
                    )(head(ar))
            )(xan_st_app(s1, "vec", sym("vec"), aids, target_k)))
        elif al_eq(mode, sym("raw-vec")):
            ar = xan_st_alloc_fresh(st, [sym("var"), "__vec", sym("vec")])
            vid = head(ar)
            lr = xan_st_vlen(tail(ar), vid)
            s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - n))))
            return xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons([vid, sym("vec"), s2], acc))
        else:
            return xan_let_ok((ir(xan_vc_infer_tuple_kinds(aks, None, None)))(), (
                lambda eks:
                    (
                        lambda has_utd:
                            (
                                lambda tup_k:
                                    xan_let_ok((s1(xan_vc_prove_tuple_slot_ranges(aids, aks, eks, st)))(), (
                                        lambda ar:
                                            (
                                                lambda tid:
                                                    (
                                                        lambda s2:
                                                            (
                                                                lambda rk:
                                                                    xan_vc_eval_vec_ctor_brs(tail(brs), mode, target_k, cons([tid, rk, s2], acc))
                                                            )((xan_utd_kind(tup_k) if al_truthy(has_utd) else tup_k))
                                                    )(xan_st_assume_tuple_len(tail(ar), tid, tup_k))
                                            )(head(ar))
                                    )(xan_st_app(s1, "tuple", sym("tuple"), aids, tup_k)))
                            )(cons(sym("tuple"), eks))
                    )(tail(ir))
            )(head(ir)))

# Symbolically evaluate (vec e1 ... eN), validating tuple arity/slots when expected or inferring a tuple/vec kind.
def xan_vc_eval_vec_ctor(args, env, st, genv, exp_k):
    alen = xan_proper_list_len(args)
    inner_ek = (tail(exp_k) if al_truthy(xan_opt_kind_p(exp_k)) else exp_k)
    if al_truthy(xan_tuple_kind_p(inner_ek)):
        m = xan_proper_list_len(tail(inner_ek))
        if (not al_num_eq(alen, m)):
            return cons(None, ("Tuple arity mismatch: expected " + str(m) + " elements, got " + str(alen)))
        else:
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, tail(inner_ek), env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("tuple"), inner_ek, None))
    elif (pairp(inner_ek) and al_eq(head(inner_ek), sym("vec"))):
        return xan_let_ok((ar(xan_vc_eval_args_typed(args, xan_repeat_kind(alen, tail(inner_ek), None), env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("pvec-typed"), inner_ek, None))
    elif (al_eq(inner_ek, sym("vec")) or al_num_eq(alen, 0)):
        return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("raw-vec"), sym("vec"), None))
    else:
        return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_vec_ctor_brs(ar, sym("infer"), None, None))

# Narrow a nullable (? T) variable binding to its non-null unwrapped term in every (env . state) pair.
def xan_vc_narrow_var_in_ests(sym_2, ests, acc):
    if (ests is None):
        return reverse(acc)
    else:
        es = head(ests)
        env1 = head(es)
        st1 = tail(es)
        if (not (sym_2 in env1)):
            return xan_vc_narrow_var_in_ests(sym_2, tail(ests), cons(es, acc))
        else:
            bk = env1.get(sym_2)
            vid = head(bk)
            k = tail(bk)
            if (not (al_truthy(xan_opt_kind_p(k)) or
                (al_truthy(xan_utd_p(k)) and al_truthy(xan_opt_kind_p(tail(k)))))):
                return xan_vc_narrow_var_in_ests(sym_2, tail(ests), cons(es, acc))
            else:
                was_utd = xan_utd_p(k)
                inner = tail(xan_strip_utd(k))
                ar = xan_st_app(st1, "opt-unwrap", sym("opt-unwrap"), [vid], inner)
                uid = head(ar)
                s2 = tail(ar)
                nk = (xan_utd_kind(inner) if (al_truthy(was_utd) or al_eq(inner, sym("bool"))) else inner)
                s3 = (xan_st_assume_range(s2, uid, xan_fx_min(), xan_fx_max()) if ((not al_truthy(was_utd)) and al_eq(inner, sym("int"))) else (xan_st_assume_tuple_len(s2, uid, inner) if ((not al_truthy(was_utd)) and al_truthy(xan_tuple_kind_p(inner))) else s2))
                return xan_vc_narrow_var_in_ests(sym_2, tail(ests), cons(cons(map_put(env1, sym_2, cons(uid, nk)), s3), acc))

# Fold non-null narrowing over conjuncts of (and c1 c2 ...).
def xan_vc_narrow_nonnull_and(cs, ests):
    if (cs is None):
        return ests
    else:
        return xan_vc_narrow_nonnull_and(tail(cs), xan_vc_narrow_nonnull_ests(head(cs), True, ests))

# Fold non-null narrowing over falsy disjuncts of (or c1 c2 ...).
def xan_vc_narrow_nonnull_or_false(cs, ests):
    if (cs is None):
        return ests
    else:
        return xan_vc_narrow_nonnull_or_false(tail(cs), xan_vc_narrow_nonnull_ests(head(cs), None, ests))

# Narrow nullable (? T) variables in (env . state) pairs when a condition proves (not (null sym)).
def xan_vc_narrow_nonnull_ests(cond_e, polarity, ests):
    if ((ests is None) or
        (not pairp(cond_e)) or
        (not al_truthy(xan_proper_list_p(cond_e))) or
        (not symbolp(head(cond_e)))):
        return ests
    else:
        hd = head(cond_e)
        args = tail(cond_e)
        n = xan_proper_list_len(args)
        env0 = head(head(ests))
        if (al_eq(hd, sym("not")) and al_num_eq(n, 1) and (not (sym("not") in env0))):
            return xan_vc_narrow_nonnull_ests(head(args), al_bool((not al_truthy(polarity))), ests)
        elif (al_eq(hd, sym("and")) and al_truthy(polarity) and (not (sym("and") in env0))):
            return xan_vc_narrow_nonnull_and(args, ests)
        elif (al_eq(hd, sym("or")) and (not al_truthy(polarity)) and (not (sym("or") in env0))):
            return xan_vc_narrow_nonnull_or_false(args, ests)
        elif (al_eq(hd, sym("null")) and
            al_num_eq(n, 1) and
            (not al_truthy(polarity)) and
            symbolp(head(args)) and
            (not (sym("null") in env0))):
            return xan_vc_narrow_var_in_ests(head(args), ests, None)
        else:
            return ests

# Return true if any kind in a list is a multi-value (values ...) kind (nested values are forbidden).
def xan_vc_has_values_kind_p(ks):
    if (ks is None):
        return None
    elif al_truthy(xan_values_kind_p(head(ks))):
        return True
    else:
        return xan_vc_has_values_kind_p(tail(ks))

# Ensure every branch produced by a 1-arg (values e) wrapper is a single value (never forwarding multi-value (values ...)).
def xan_vc_check_single_value_brs(brs):
    if (brs is None):
        return cons(True, None)
    elif al_truthy(xan_values_kind_p(al_at(head(brs), 1))):
        return cons(None, "Nested multi-value (values ...) cannot be wrapped inside 1-arg (values ...)")
    else:
        return xan_vc_check_single_value_brs(tail(brs))

# Pack evaluated multi-arg (values e1 ... eN) branches into symbolic (app 'values aids (values k1 ... kN)) terms.
def xan_vc_eval_values_brs(brs, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        aids = al_at(b, 0)
        aks = al_at(b, 1)
        st = al_at(b, 2)
        if al_truthy(xan_vc_has_values_kind_p(aks)):
            return cons(None, "Nested (values ...) is not allowed inside (values ...)")
        else:
            vk = cons(sym("values"), aks)
            ar = xan_st_app(st, "values", sym("values"), aids, vk)
            return xan_vc_eval_values_brs(tail(brs), cons([head(ar), vk, tail(ar)], acc))

# Resolve typed bind/mv-let binder specs into expected kinds (nil for bare binders), rejecting unique '!' and future.
def xan_vc_resolve_bind_specs(pspecs, genv, ctx, acc):
    if (pspecs is None):
        return cons(True, reverse(acc))
    else:
        sp = head(pspecs)
        if (not al_truthy(al_at(sp, 1))):
            return xan_vc_resolve_bind_specs(tail(pspecs), genv, ctx, cons(None, acc))
        else:
            return xan_let_ok((rk(xan_vc_resolve_local_kind(al_at(sp, 2), genv, None, (ctx + " binder '" + str(al_at(sp, 0)) + "'"))))(), (
                cons(None, ("Unique '!' type is forbidden in " + ctx + " binder '" + str(al_at(sp, 0)) + "'"))
                if al_truthy(xan_type_is_unique_p(head(rk)))
                else xan_vc_resolve_bind_specs(tail(pspecs), genv, ctx, cons(tail(rk), acc))
            ))

# Return true if every entry in a binder-kind list carries an explicit resolved kind.
def xan_vc_all_nonnull_p(xs):
    if (xs is None):
        return True
    elif (head(xs) is None):
        return None
    else:
        return xan_vc_all_nonnull_p(tail(xs))

# Project opaque multi-value return slots into deterministic (val-slot i) symbolic terms, preserving utd/bool/opt-bool.
def xan_vc_project_val_slots(vid, slot_ks, idx, st, ids_acc, ks_acc):
    if (slot_ks is None):
        return [reverse(ids_acc), reverse(ks_acc), st]
    else:
        sk = head(slot_ks)
        base_sk = xan_strip_utd(sk)
        bk = (sk if al_truthy(xan_utd_p(sk)) else (xan_utd_kind(sk) if al_truthy(xan_bool_or_opt_bool_p(sk)) else sk))
        ar = xan_st_app(st, ("val-slot:" + str(idx)), cons(sym("val-slot"), idx), [vid], base_sk)
        sid = head(ar)
        s1 = tail(ar)
        s2 = (xan_st_assume_range(s1, sid, xan_fx_min(), xan_fx_max()) if al_eq(bk, sym("int")) else (xan_st_assume_tuple_len(s1, sid, bk) if al_truthy(xan_tuple_kind_p(bk)) else s1))
        return xan_vc_project_val_slots(vid, tail(slot_ks), al_wrap((idx + 1)), s2, cons(sid, ids_acc), cons(bk, ks_acc))

# Bind extracted multi-value slot terms into env while checking explicit binder type annotations and fix61 bounds.
def xan_vc_bind_one_slot_list(names, bks, slot_ids, slot_ks, env, st, ctx):
    if ((names is None) and (slot_ids is None)):
        return cons(True, cons(env, st))
    elif ((names is None) or (slot_ids is None)):
        return cons(None, ("Arity mismatch in " + ctx))
    else:
        nm = head(names)
        bk = head(bks)
        sid = head(slot_ids)
        sk = head(slot_ks)
        if (bk is None):
            return xan_vc_bind_one_slot_list(tail(names), tail(bks), tail(slot_ids), tail(slot_ks), map_put(env, nm, cons(sid, sk)), st, ctx)
        elif (not al_truthy(xan_kind_guard_compat_p(sk, bk, True))):
            return cons(
                None,
                ("Type mismatch in " + ctx + " for binder '" + str(nm) + "': expected " + str(bk) + ", got " + str(sk))
            )
        else:
            return xan_let_ok((s1(
                (
                    xan_vc_prove_range(st, sid, xan_fx_min(), xan_fx_max(), (ctx + " i64 binder fix61"))
                    if (al_eq(sk, sym("int")) and
                        (al_eq(bk, sym("int")) or (al_truthy(xan_opt_kind_p(bk)) and al_eq(tail(bk), sym("int")))))
                    else cons(True, st)
                )
            ))(), (
                lambda bound_k:
                    xan_vc_bind_one_slot_list(tail(names), tail(bks), tail(slot_ids), tail(slot_ks), map_put(env, nm, cons(sid, bound_k)), s1, ctx)
            )((sk if al_truthy(xan_utd_p(sk)) else (bk if al_truthy(xan_opt_kind_p(bk)) else ((sym("bool") if al_eq(sk, sym("null")) else sk) if al_eq(bk, sym("bool")) else sk)))))

# Convert direct (values ...) producer arg branches into bound (env . state) pairs for bind/mv-let.
def xan_vc_bind_from_arg_brs(names, bks, abrs, env, ctx, acc):
    if (abrs is None):
        return cons(True, reverse(acc))
    else:
        b = head(abrs)
        return xan_let_ok((es(xan_vc_bind_one_slot_list(names, bks, al_at(b, 0), al_at(b, 1), env, al_at(b, 2), ctx)))(), xan_vc_bind_from_arg_brs(names, bks, tail(abrs), env, ctx, cons(es, acc)))

# Convert general producer evaluation branches into bound (env . state) pairs for bind/mv-let.
def xan_vc_bind_from_prod_brs(names, bks, pbrs, env, ctx, acc):
    if (pbrs is None):
        return cons(True, reverse(acc))
    else:
        b = head(pbrs)
        pid = al_at(b, 0)
        pk = al_at(b, 1)
        st = al_at(b, 2)
        pd = (al_at(st, 1)).get(pid)
        pv = ([al_at(pd, 2), tail(pk), st] if (al_eq(al_at(pd, 0), sym("app")) and
            al_eq(al_at(pd, 1), sym("values")) and
            al_truthy(xan_values_kind_p(pk))) else (xan_vc_project_val_slots(pid, tail(pk), 0, st, None, None) if al_truthy(xan_values_kind_p(pk)) else [[pid], [pk], st]))
        return xan_let_ok((es(xan_vc_bind_one_slot_list(names, bks, al_at(pv, 0), al_at(pv, 1), env, al_at(pv, 2), ctx)))(), xan_vc_bind_from_prod_brs(names, bks, tail(pbrs), env, ctx, cons(es, acc)))

# Symbolically evaluate (bind specs prod body...) and (mv-let specs prod body...) with full (values ...) propagation.
def xan_vc_eval_bind(hd, args, env, st, genv, exp_k):
    if (xan_proper_list_len(args) < 3):
        return xan_err_cat("Malformed ", str(hd))
    else:
        ctx = str(hd)
        raw_specs = nth(0, args)
        prod = nth(1, args)
        body = tail(tail(args))
        return xan_let_ok((bv(xan_parse_bind_specs(raw_specs, ctx)))(bks(xan_vc_resolve_bind_specs(al_at(bv, 1), genv, ctx, None))), (
            lambda names:
                (
                    lambda nb:
                        (
                            (
                                cons(
                                    None,
                                    ("Arity mismatch in " + ctx + ": expected " + str(nb) + " value(s), got " + str(xan_proper_list_len(tail(prod))))
                                )
                                if (not al_num_eq(xan_proper_list_len(tail(prod)), nb))
                                else xan_let_ok((abrs(xan_vc_eval_args_typed(tail(prod), bks, env, st, genv)))(ests(xan_vc_bind_from_arg_brs(names, bks, abrs, env, ctx, None))), xan_vc_eval_over_ests(body, ests, genv, exp_k, None))
                            )
                            if (pairp(prod) and al_truthy(xan_proper_list_p(prod)) and al_eq(head(prod), sym("values")))
                            else (
                                lambda prod_ek:
                                    xan_let_ok((pbrs(xan_vc_eval(prod, env, st, genv, prod_ek)))(ests(xan_vc_bind_from_prod_brs(names, bks, pbrs, env, ctx, None))), xan_vc_eval_over_ests(body, ests, genv, exp_k, None))
                            )((
                                    (head(bks) if al_num_eq(nb, 1) else cons(sym("values"), bks))
                                    if al_truthy(xan_vc_all_nonnull_p(bks))
                                    else None
                                ))
                        )
                )(xan_proper_list_len(names))
        )(al_at(bv, 0)))

# Resolve mixed bare/typed lambda parameter specs against optional expected fn parameter kinds, rejecting unique '!'.
# Returns `(cons t (cons fn-pkinds env-pkinds))`: unannotated params emit zero AOT entry guard, so `env-pkinds` binds them as unvalidated (`utd`).
def xan_vc_resolve_lambda_params(pspecs, exp_pks, genv, fn_acc, env_acc):
    if (pspecs is None):
        return cons(True, cons(reverse(fn_acc), reverse(env_acc)))
    else:
        sp = head(pspecs)
        epk = (head(exp_pks) if pairp(exp_pks) else None)
        next_epks = (tail(exp_pks) if pairp(exp_pks) else None)
        if al_truthy(al_at(sp, 1)):
            return xan_let_ok((rk(xan_vc_resolve_local_kind(al_at(sp, 2), genv, None, ("lambda parameter '" + str(al_at(sp, 0)) + "'"))))(), (
                cons(None, ("Unique '!' type is forbidden in lambda parameter '" + str(al_at(sp, 0)) + "'"))
                if al_truthy(xan_type_is_unique_p(head(rk)))
                else xan_vc_resolve_lambda_params(tail(pspecs), next_epks, genv, cons(tail(rk), fn_acc), cons(tail(rk), env_acc))
            ))
        else:
            fk = (sym("any") if (epk is None) else epk)
            ek = (sym("any") if (epk is None) else xan_utd_kind(epk))
            return xan_vc_resolve_lambda_params(tail(pspecs), next_epks, genv, cons(fk, fn_acc), cons(ek, env_acc))

# Return per-parameter runtime-guard booleans for lambda specs (t only for explicitly annotated ((x T)) params).
def xan_vc_lambda_param_guards(pspecs, acc):
    if (pspecs is None):
        return reverse(acc)
    else:
        return xan_vc_lambda_param_guards(tail(pspecs), cons(al_bool((not (al_at(head(pspecs), 1) is None))), acc))

# Validate one exit branch against an expected return kind (handling 1-arg/multi-arg values, (? i64), utd, and fix61).
# `guarded-ret-p` is true only when AOT emits a runtime return guard (`def` non-`values` return or `lambda` with explicit
# `-> RetType`); without it an unvalidated (utd) result is rejected instead of being promoted.
def xan_vc_check_ret_value(rid, rk, ret_k, guarded_ret_p, st, nm):
    eff_ret = xan_unwrap_single_val(ret_k)
    eff_rk = xan_unwrap_single_val(rk)
    if ((guarded_ret_p is None) and
        (al_truthy(xan_utd_p(eff_rk)) or
            (al_truthy(xan_values_kind_p(eff_rk)) and al_truthy(xan_any_utd_p(tail(eff_rk)))))):
        return cons(
            None,
            ("Unvalidated value cannot be returned across unguarded return in " + nm + ": " + str(rk))
        )
    elif (not al_truthy(xan_kind_guard_compat_p(eff_rk, eff_ret, None))):
        return cons(None, ("Return type mismatch in " + nm + ": expected " + str(ret_k) + ", got " + str(rk)))
    elif (al_truthy(xan_values_kind_p(eff_ret)) and al_truthy(xan_values_kind_p(eff_rk))):
        rd = (al_at(st, 1)).get(rid)
        if (al_eq(al_at(rd, 0), sym("app")) and al_eq(al_at(rd, 1), sym("values"))):
            return xan_vc_check_values_ret_ranges(al_at(rd, 2), tail(eff_rk), tail(eff_ret), guarded_ret_p, st, nm)
        elif ((guarded_ret_p is None) and al_truthy(xan_any_utd_p(tail(eff_rk)))):
            return cons(None, ("Unvalidated value cannot be returned in unguarded (values ...) in " + nm))
        else:
            return cons(True, st)
    elif (al_truthy(xan_opt_kind_p(eff_ret)) and al_eq(tail(eff_ret), sym("int"))):
        if al_eq(eff_rk, sym("int")):
            return xan_vc_prove_range(st, rid, xan_fx_min(), xan_fx_max(), ("return (? i64) fix61 in " + nm))
        elif al_truthy(xan_utd_p(eff_rk)):
            return cons(None, ("Unvalidated value cannot be returned as (? i64) in " + nm))
        else:
            return cons(True, st)
    elif ((guarded_ret_p is None) and
        al_truthy(xan_utd_p(eff_rk)) and
        (not al_truthy(xan_bool_or_opt_bool_p(eff_ret)))):
        return cons(None, ("Unvalidated value cannot be returned without runtime return guard in " + nm))
    elif (not al_eq(eff_ret, sym("int"))):
        return cons(True, st)
    elif al_truthy(xan_utd_p(eff_rk)):
        if al_truthy(guarded_ret_p):
            return cons(True, xan_st_assume_range(st, rid, xan_fx_min(), xan_fx_max()))
        else:
            return cons(None, ("Unvalidated value cannot be returned across unguarded i64 return in " + nm))
    else:
        return xan_vc_prove_range(st, rid, xan_fx_min(), xan_fx_max(), ("return i64 fix61 in " + nm))

# Verify all exit branches of a lambda body against an explicit or inferred return kind, utd soundness, and fix61 bounds.
def xan_vc_check_lambda_brs(brs, ret_k, has_ret, inf_k, vc_acc, cert_acc):
    if (brs is None):
        if (inf_k is None):
            return cons(None, "Lambda body produced no reachable branches")
        else:
            return cons(True, [inf_k, vc_acc, cert_acc])
    else:
        b = head(brs)
        rid = al_at(b, 0)
        rk = al_at(b, 1)
        st = al_at(b, 2)
        if (not (ret_k is None)):
            return xan_let_ok((st_r(xan_vc_check_ret_value(rid, rk, ret_k, has_ret, st, "lambda")))(), xan_vc_check_lambda_brs(tail(brs), ret_k, has_ret, ret_k, al_wrap((vc_acc + al_at(st_r, 6))), al_wrap((cert_acc + al_at(st_r, 7)))))
        else:
            eff_rk = xan_unwrap_single_val(rk)
            if (al_truthy(xan_utd_p(eff_rk)) or
                (al_truthy(xan_values_kind_p(eff_rk)) and al_truthy(xan_any_utd_p(tail(eff_rk))))):
                return cons(None, ("Unvalidated value cannot be returned from unannotated lambda: " + str(rk)))
            else:
                next_k = (eff_rk if (inf_k is None) else (inf_k if al_truthy(xan_kind_compat_p(eff_rk, inf_k)) else (eff_rk if al_truthy(xan_kind_compat_p(inf_k, eff_rk)) else None)))
                if ((next_k is None) or al_truthy(xan_kind_has_any_p(next_k))):
                    return cons(
                        None,
                        ("Lambda branches have incompatible or unmodeled return types: " + str(inf_k) + " vs " + str(rk))
                    )
                else:
                    return xan_let_ok((st_r(xan_vc_check_ret_value(rid, eff_rk, next_k, None, st, "lambda")))(), xan_vc_check_lambda_brs(tail(brs), None, None, next_k, al_wrap((vc_acc + al_at(st_r, 6))), al_wrap((cert_acc + al_at(st_r, 7)))))

# Symbolically verify (lambda params [-> RetType] body...) and return a pure fn-typed term without leaking inner hyps.
def xan_vc_eval_lambda(expr, env, st, genv, exp_k):
    return xan_let_ok((lv(xan_split_lambda(expr, "verified function")))(), (
        lambda pnames:
            (
                lambda pspecs:
                    (
                        lambda has_ret:
                            (
                                lambda raw_ret:
                                    (
                                        lambda body:
                                            (
                                                lambda np:
                                                    (
                                                        lambda pguards:
                                                            (
                                                                lambda inner_ek:
                                                                    (
                                                                        lambda ek_body:
                                                                            (
                                                                                lambda exp_pks:
                                                                                    (
                                                                                        lambda exp_rk:
                                                                                            xan_let_ok((pk_pair(xan_vc_resolve_lambda_params(pspecs, exp_pks, genv, None, None)))(
                                                                                                ret_k(
                                                                                                    (
                                                                                                        xan_let_ok((rk(xan_vc_resolve_local_kind(raw_ret, genv, True, "lambda return type")))(), (
                                                                                                            cons(None, ("Unique '!' type is forbidden in lambda return type: " + str(head(rk))))
                                                                                                            if al_truthy(xan_type_is_unique_p(head(rk)))
                                                                                                            else cons(True, tail(rk))
                                                                                                        ))
                                                                                                        if al_truthy(has_ret)
                                                                                                        else cons(True, exp_rk)
                                                                                                    )
                                                                                                )
                                                                                            ), (
                                                                                                lambda pkinds:
                                                                                                    (
                                                                                                        lambda env_pkinds:
                                                                                                            (
                                                                                                                lambda base_vc:
                                                                                                                    (
                                                                                                                        lambda base_cert:
                                                                                                                            (
                                                                                                                                lambda st_in:
                                                                                                                                    (
                                                                                                                                        lambda pv:
                                                                                                                                            (
                                                                                                                                                lambda st1:
                                                                                                                                                    (
                                                                                                                                                        lambda lam_env:
                                                                                                                                                            (
                                                                                                                                                                lambda g_lam:
                                                                                                                                                                    xan_let_ok((brs(xan_vc_eval_progn(body, lam_env, st1, g_lam, ret_k)))(chk(xan_vc_check_lambda_brs(brs, ret_k, has_ret, None, 0, 0))), (
                                                                                                                                                                        lambda final_rk:
                                                                                                                                                                            (
                                                                                                                                                                                lambda fn_k:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda st_cnt:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda lam_desc:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda ar:
                                                                                                                                                                                                            cons(True, [[head(ar), fn_k, tail(ar)]])
                                                                                                                                                                                                    )(xan_st_alloc_fresh(st_cnt, [sym("var"), "__lambda", fn_k, lam_desc]))
                                                                                                                                                                                            )([pnames, pkinds, pguards, has_ret, final_rk, body, env])
                                                                                                                                                                                    )(xan_st_with_counts(st, al_wrap((base_vc + al_at(chk, 1))), al_wrap((base_cert + al_at(chk, 2)))))
                                                                                                                                                                            )(cons(sym("fn"), cons(pkinds, final_rk)))
                                                                                                                                                                    )(al_at(chk, 0)))
                                                                                                                                                            )(xan_ge_for_lambda(genv))
                                                                                                                                                    )(al_at(pv, 1))
                                                                                                                                            )(al_at(pv, 0))
                                                                                                                                    )(xan_vc_alloc_params_g(pnames, env_pkinds, pguards, 0, st_in, env, None, None, True))
                                                                                                                            )(xan_st_with_counts(st, 0, 0))
                                                                                                                    )(al_at(st, 7))
                                                                                                            )(al_at(st, 6))
                                                                                                    )(tail(pk_pair))
                                                                                            )(head(pk_pair)))
                                                                                    )((tail(ek_body) if pairp(ek_body) else None))
                                                                            )((
                                                                                    head(ek_body)
                                                                                    if (pairp(ek_body) and al_num_eq(xan_proper_list_len(head(ek_body)), np))
                                                                                    else None
                                                                                ))
                                                                    )((tail(inner_ek) if (pairp(inner_ek) and al_eq(head(inner_ek), sym("fn"))) else (tail(tail(inner_ek)) if (pairp(inner_ek) and al_eq(head(inner_ek), sym("fn-eff"))) else None)))
                                                            )((tail(exp_k) if al_truthy(xan_opt_kind_p(exp_k)) else exp_k))
                                                    )(xan_vc_lambda_param_guards(pspecs, None))
                                            )(xan_proper_list_len(pnames))
                                    )(al_at(lv, 5))
                            )(al_at(lv, 4))
                    )(al_at(lv, 3))
            )(al_at(lv, 1))
    )(al_at(lv, 0)))

# Partition symbolic `or` operand branches into truthy short-circuit results and falsy continuation states.
def xan_vc_eval_or_split_brs(brs, tbr_acc, fst_acc):
    if (brs is None):
        return cons(True, cons(reverse(tbr_acc), reverse(fst_acc)))
    else:
        b = head(brs)
        vid = al_at(b, 0)
        k = al_at(b, 1)
        s1 = al_at(b, 2)
        if (not al_truthy(xan_boolish_kind_p(k))):
            return xan_err_cat("Expected bool operand in value-position 'or', got ", str(k))
        else:
            return xan_let_ok((t_pr(xan_vc_prune_states([xan_st_add_tne(s1, vid, xan_st_false_id())], None)))(f_pr(xan_vc_prune_states([xan_st_add_teq(s1, vid, xan_st_false_id())], None))), (
                lambda tbrs:
                    xan_vc_eval_or_split_brs(tail(brs), xan_rev_append(tbrs, tbr_acc), xan_rev_append(f_pr, fst_acc))
            )(xan_vc_sts_to_brs(t_pr, vid, k, None)))

# Evaluate remaining value-position `or` operands across every narrowed falsy (env . state) pair.
def xan_vc_eval_or_on_ests(args, ests, genv, exp_k, acc):
    if (ests is None):
        return cons(True, reverse(acc))
    else:
        es = head(ests)
        return xan_let_ok((r(xan_vc_eval_or(args, head(es), tail(es), genv, exp_k)))(), xan_vc_eval_or_on_ests(args, tail(ests), genv, exp_k, xan_rev_append(r, acc)))

# Symbolically evaluate short-circuiting value-position `(or ...)` without duplicating operand effects or capturing temps.
def xan_vc_eval_or(args, env, st, genv, exp_k):
    if (args is None):
        return cons(True, [[xan_st_false_id(), sym("bool"), st]])
    elif (tail(args) is None):
        return xan_vc_eval(head(args), env, st, genv, exp_k)
    else:
        return xan_let_ok((er(xan_vc_eval(head(args), env, st, genv, None)))(
            sp(xan_vc_eval_or_split_brs(er, None, None)),
            fbrs(xan_vc_eval_or_on_ests(tail(args), xan_vc_narrow_nonnull_ests(head(args), None, xan_vc_tag_env(env, tail(sp), None)), genv, exp_k, None))
        ), cons(True, xan_append_fast(head(sp), fbrs)))

# Evaluate remaining value-position `and` operands across every narrowed truthy (env . state) pair.
def xan_vc_eval_and_on_ests(args, ests, genv, exp_k, acc):
    if (ests is None):
        return cons(True, reverse(acc))
    else:
        es = head(ests)
        return xan_let_ok((r(xan_vc_eval_and(args, head(es), tail(es), genv, exp_k)))(), xan_vc_eval_and_on_ests(args, tail(ests), genv, exp_k, xan_rev_append(r, acc)))

# Symbolically evaluate short-circuiting value-position `(and ...)` returning the final operand or false on short-circuit.
def xan_vc_eval_and(args, env, st, genv, exp_k):
    if (args is None):
        return cons(True, [[xan_st_true_id(), sym("bool"), st]])
    elif (tail(args) is None):
        return xan_vc_eval(head(args), env, st, genv, exp_k)
    else:
        return xan_let_ok((cr(xan_vc_eval_cond(head(args), env, st, genv)))(
            tbrs(xan_vc_eval_and_on_ests(tail(args), xan_vc_narrow_nonnull_ests(head(args), True, xan_vc_tag_env(env, head(cr), None)), genv, exp_k, None)),
            fbrs(xan_vc_eval_on_sts(None, env, tail(cr), genv, exp_k, None))
        ), cons(True, xan_append_fast(tbrs, fbrs)))

# Main Symbolic Expression Evaluator -> (cons t (list (vec val-id kind st))) | (cons nil err)
def xan_vc_eval(expr, env, st, genv, exp_k):
    if numberp(expr):
        cr = xan_st_int_const(st, expr)
        return cons(True, [[head(cr), sym("int"), tail(cr)]])
    elif al_eq(expr, True):
        return cons(True, [[xan_st_true_id(), sym("bool"), st]])
    elif (expr is None):
        if ((not (exp_k is None)) and al_truthy(xan_list_kind_p(exp_k))):
            ar = xan_st_lit(st, None, exp_k)
            lr = xan_st_vlen(tail(ar), head(ar))
            s2 = xan_st_add_eq_int(tail(lr), xan_lin_var(head(lr)))
            return cons(True, [[head(ar), exp_k, s2]])
        elif ((not (exp_k is None)) and al_truthy(xan_opt_kind_p(exp_k))):
            ar = xan_st_lit(st, None, exp_k)
            return cons(True, [[head(ar), exp_k, tail(ar)]])
        elif al_eq(exp_k, sym("bool")):
            return cons(True, [[xan_st_false_id(), sym("bool"), st]])
        else:
            return cons(True, [[xan_st_false_id(), sym("null"), st]])
    elif stringp(expr):
        ar = xan_st_lit(st, expr, sym("str"))
        lr = xan_st_vlen(tail(ar), head(ar))
        s2 = xan_st_add_eq_int(tail(lr), xan_lin_add(xan_lin_var(head(lr)), xan_lin_const((0 - al_len(expr)))))
        return cons(True, [[head(ar), sym("str"), s2]])
    elif vecp(expr):
        return xan_vc_eval_vec_lit_typed(st, xan_vec_to_list(expr), exp_k)
    elif symbolp(expr):
        if (expr in env):
            bk = env.get(expr)
            return cons(True, [[head(bk), tail(bk), st]])
        elif ((expr in xan_ge_vmap(genv)) and (al_at(xan_ge_vmap(genv).get(expr), 2) is None)):
            return cons(
                None,
                ("Nullary ADT constructor '" + str(expr) + "' must be called as (" + str(expr) + ") in expression position")
            )
        else:
            return xan_err_cat("Unbound variable in verified function: ", str(expr))
    elif (pairp(expr) and al_truthy(xan_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        alen = xan_proper_list_len(args)
        if (hd in env):
            return cons(None, ("Hygiene violation: cannot call local variable '" + str(hd) + "'"))
        elif al_eq(hd, sym("__xan_float")):
            return cons(None, "Unsupported float literal syntax in Alien")
        elif (al_eq(hd, sym("quote")) and al_num_eq(alen, 1)):
            qv = head(args)
            if symbolp(qv):
                ar = xan_st_lit(st, qv, sym("sym"))
                return cons(True, [[head(ar), sym("sym"), tail(ar)]])
            elif (qv is None):
                lk = (exp_k if ((not (exp_k is None)) and al_truthy(xan_list_kind_p(exp_k))) else sym("empty-list"))
                ar = xan_st_lit(st, None, lk)
                lr = xan_st_vlen(tail(ar), head(ar))
                s2 = xan_st_add_eq_int(tail(lr), xan_lin_var(head(lr)))
                return cons(True, [[head(ar), lk, s2]])
            else:
                return cons(None, "Unsupported quoted literal in verified contract")
        elif al_eq(hd, sym("__xa_vec_lit")):
            return xan_vc_eval_vec_lit_typed(st, args, exp_k)
        elif al_eq(hd, sym("and")):
            return xan_vc_eval_and(args, env, st, genv, exp_k)
        elif al_eq(hd, sym("or")):
            return xan_vc_eval_or(args, env, st, genv, exp_k)
        elif (al_eq(hd, sym("<")) or
            al_eq(hd, sym("<=")) or
            al_eq(hd, sym(">")) or
            al_eq(hd, sym(">=")) or
            al_eq(hd, sym("=")) or
            al_eq(hd, sym("fx<")) or
            al_eq(hd, sym("fx<=")) or
            al_eq(hd, sym("fx>")) or
            al_eq(hd, sym("fx>=")) or
            al_eq(hd, sym("fx=")) or
            al_eq(hd, sym("equal")) or
            al_eq(hd, sym("eq")) or
            al_eq(hd, sym("not")) or
            al_eq(hd, sym("null")) or
            al_eq(hd, sym("pairp"))):
            return xan_let_ok((cr(xan_vc_eval_cond(expr, env, st, genv)))(), (
                lambda tbrs, fbrs:
                    cons(True, xan_append_fast(tbrs, fbrs))
            )(xan_vc_sts_to_brs(head(cr), xan_st_true_id(), sym("bool"), None), xan_vc_sts_to_brs(tail(cr), xan_st_false_id(), sym("bool"), None)))
        elif (al_eq(hd, sym("+")) and (alen >= 2)):
            if al_num_eq(alen, 2):
                return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(sym("+"), None, ar, None))
            else:
                return xan_vc_eval(cons(sym("+"), cons([sym("+"), nth(0, args), nth(1, args)], tail(tail(args)))), env, st, genv, exp_k)
        elif (al_eq(hd, sym("*")) and (alen >= 2)):
            if al_num_eq(alen, 2):
                return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(sym("*"), None, ar, None))
            else:
                return xan_vc_eval(cons(sym("*"), cons([sym("*"), nth(0, args), nth(1, args)], tail(tail(args)))), env, st, genv, exp_k)
        elif (al_eq(hd, sym("-")) and al_num_eq(alen, 1)):
            return xan_vc_eval([sym("-"), 0, head(args)], env, st, genv, exp_k)
        elif (al_eq(hd, sym("-")) and (alen >= 2)):
            if al_num_eq(alen, 2):
                return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(sym("-"), None, ar, None))
            else:
                return xan_vc_eval(cons(sym("-"), cons([sym("-"), nth(0, args), nth(1, args)], tail(tail(args)))), env, st, genv, exp_k)
        elif ((al_eq(hd, sym("/")) or al_eq(hd, sym("mod"))) and al_num_eq(alen, 2)):
            return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(hd, None, ar, None))
        elif ((al_eq(hd, sym("fx+")) or
                al_eq(hd, sym("fx-")) or
                al_eq(hd, sym("fx*")) or
                al_eq(hd, sym("fx/")) or
                al_eq(hd, sym("fxmod")) or
                al_eq(hd, sym("fxshl"))) and
            al_num_eq(alen, 2)):
            return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_arith_op(hd, True, ar, None))
        elif (al_eq(hd, sym("if")) and (al_num_eq(alen, 2) or al_num_eq(alen, 3))):
            cond_e = nth(0, args)
            t_e = nth(1, args)
            e_e = (nth(2, args) if al_num_eq(alen, 3) else None)
            return xan_let_ok((cr(xan_vc_eval_cond(cond_e, env, st, genv)))(), (
                lambda t_ests:
                    (
                        lambda f_ests:
                            (
                                lambda tr0:
                                    (
                                        (
                                            lambda tk:
                                                (
                                                    lambda er0:
                                                        (
                                                            lambda er1:
                                                                (cons(True, xan_append_fast(tail(tr0), tail(er1))) if al_truthy(head(er1)) else er1)
                                                        )((
                                                                xan_vc_eval_over_ests([e_e], f_ests, genv, None, None)
                                                                if ((head(er0) is None) and (exp_k is None) and (not (tk is None)))
                                                                else er0
                                                            ))
                                                )(xan_vc_eval_over_ests([e_e], f_ests, genv, tk, None))
                                        )((
                                                xan_strip_utd(al_at(head(tail(tr0)), 1))
                                                if ((exp_k is None) and
                                                    pairp(tail(tr0)) and
                                                    (not al_eq(al_at(head(tail(tr0)), 1), sym("empty-list"))))
                                                else exp_k
                                            ))
                                        if al_truthy(head(tr0))
                                        else (
                                            tr0
                                            if (not (exp_k is None))
                                            else xan_let_ok((er0(xan_vc_eval_over_ests([e_e], f_ests, genv, None, None)))(), (
                                                lambda ek:
                                                    (
                                                        tr0
                                                        if (ek is None)
                                                        else xan_let_ok((tr1(xan_vc_eval_over_ests([t_e], t_ests, genv, ek, None)))(), cons(True, xan_append_fast(tr1, er0)))
                                                    )
                                            )((
                                                    xan_strip_utd(al_at(head(er0), 1))
                                                    if (pairp(er0) and (not al_eq(al_at(head(er0), 1), sym("empty-list"))))
                                                    else None
                                                )))
                                        )
                                    )
                            )(xan_vc_eval_over_ests([t_e], t_ests, genv, exp_k, None))
                    )(xan_vc_narrow_nonnull_ests(cond_e, None, xan_vc_tag_env(env, tail(cr), None)))
            )(xan_vc_narrow_nonnull_ests(cond_e, True, xan_vc_tag_env(env, head(cr), None))))
        elif al_eq(hd, sym("cond")):
            return xan_vc_eval_cond_clauses(args, [cons(env, st)], genv, exp_k, None)
        elif (al_eq(hd, sym("case")) and (alen >= 2)):
            return xan_let_ok((ccr(xan_case_validate_clauses(tail(args), None)))(sr(xan_vc_eval(head(args), env, st, genv, None))), xan_vc_eval_case_brs(tail(args), sr, env, genv, exp_k, None))
        elif (al_eq(hd, sym("match")) and (alen >= 2)):
            return xan_let_ok((sr(xan_vc_eval(head(args), env, st, genv, None)))(), xan_vc_eval_match_brs(tail(args), sr, env, genv, exp_k, None))
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
            if (alen < 2):
                return xan_err_cat("Malformed ", str(hd))
            else:
                return xan_let_ok((br(xan_vc_eval_let_binds(head(args), env, [cons(env, st)], al_eq(hd, sym("let*")), genv)))(), xan_vc_eval_over_ests(tail(args), br, genv, exp_k, None))
        elif (al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))):
            return xan_vc_eval_bind(hd, args, env, st, genv, exp_k)
        elif al_eq(hd, sym("values")):
            if al_num_eq(alen, 0):
                return cons(None, "Malformed (values): requires at least 1 argument")
            elif al_num_eq(alen, 1):
                ek1 = (
                    head(tail(exp_k))
                    if (al_truthy(xan_values_kind_p(exp_k)) and al_num_eq(xan_proper_list_len(tail(exp_k)), 1))
                    else exp_k
                )
                return xan_let_ok((er(xan_vc_eval(head(args), env, st, genv, ek1)))(_sv(xan_vc_check_single_value_brs(er))), cons(True, er))
            else:
                slot_eks = (
                    tail(exp_k)
                    if (al_truthy(xan_values_kind_p(exp_k)) and al_num_eq(xan_proper_list_len(tail(exp_k)), alen))
                    else None
                )
                return xan_let_ok((ar(xan_vc_eval_args_typed(args, slot_eks, env, st, genv)))(), xan_vc_eval_values_brs(ar, None))
        elif al_eq(hd, sym("lambda")):
            return xan_vc_eval_lambda(expr, env, st, genv, exp_k)
        elif (al_eq(hd, sym("progn")) or al_eq(hd, sym("with-arena"))):
            return xan_vc_eval_progn(args, env, st, genv, exp_k)
        elif (al_eq(hd, sym("cons")) and al_num_eq(alen, 2)):
            is_pair = (pairp(exp_k) and al_eq(head(exp_k), sym("pair")))
            head_ek = (head(tail(exp_k)) if al_truthy(is_pair) else (tail(exp_k) if (pairp(exp_k) and al_eq(head(exp_k), sym("list"))) else None))
            tail_ek = (tail(tail(exp_k)) if al_truthy(is_pair) else (exp_k if ((not (exp_k is None)) and al_truthy(xan_list_kind_p(exp_k))) else sym("empty-list")))
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, [head_ek, tail_ek], env, st, genv)))(), xan_vc_eval_cons_brs(ar, exp_k, None))
        elif al_eq(hd, sym("list")):
            if (args is None):
                return xan_vc_eval(None, env, st, genv, (exp_k if ((not (exp_k is None)) and al_truthy(xan_list_kind_p(exp_k))) else sym("empty-list")))
            else:
                return xan_vc_eval([sym("cons"), head(args), cons(sym("list"), tail(args))], env, st, genv, exp_k)
        elif al_eq(hd, sym("vec")):
            return xan_vc_eval_vec_ctor(args, env, st, genv, exp_k)
        elif (al_eq(hd, sym("i64-vec-len")) or
            al_eq(hd, sym("i32-vec-len")) or
            al_eq(hd, sym("u8-vec-len")) or
            al_eq(hd, sym("f32-vec-len")) or
            al_eq(hd, sym("i64-vec-make")) or
            al_eq(hd, sym("i32-vec-make")) or
            al_eq(hd, sym("u8-vec-make")) or
            al_eq(hd, sym("f32-vec-make")) or
            al_eq(hd, sym("i64-vec-ref")) or
            al_eq(hd, sym("i32-vec-ref")) or
            al_eq(hd, sym("u8-vec-ref")) or
            al_eq(hd, sym("f32-vec-ref")) or
            al_eq(hd, sym("i64-vec-set")) or
            al_eq(hd, sym("i32-vec-set")) or
            al_eq(hd, sym("u8-vec-set")) or
            al_eq(hd, sym("f32-vec-set")) or
            al_eq(hd, sym("i32-vec-add")) or
            al_eq(hd, sym("f32-vec-add")) or
            al_eq(hd, sym("i32-vec-dot")) or
            al_eq(hd, sym("f32-vec-scale")) or
            al_eq(hd, sym("u8-vec-find")) or
            al_eq(hd, sym("i64-vec-sum")) or
            al_eq(hd, sym("i32-vec-sum")) or
            al_eq(hd, sym("u8-vec-sum")) or
            al_eq(hd, sym("vec-len")) or
            al_eq(hd, sym("vec-ref")) or
            al_eq(hd, sym("len")) or
            al_eq(hd, sym("length"))):
            return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_vec_op(hd, ar, None))
        elif (al_eq(hd, sym("map-get-or")) or
            al_eq(hd, sym("get-or")) or
            al_eq(hd, sym("vec-get-or")) or
            al_eq(hd, sym("pvec-get-or"))):
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, [None, None, exp_k], env, st, genv)))(), xan_vc_eval_safe_stdlib(hd, ar, None))
        elif al_eq(hd, sym("list-head-or")):
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, [sym("empty-list"), exp_k], env, st, genv)))(), xan_vc_eval_safe_stdlib(hd, ar, None))
        elif al_eq(hd, sym("try-parse-lisp")):
            return xan_let_ok((ar(xan_vc_eval_args(args, env, st, genv)))(), xan_vc_eval_safe_stdlib(hd, ar, None))
        elif (hd in xan_ge_vmap(genv)):
            eks = xan_vc_expected_adt_arg_ks(hd, genv, exp_k)
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, eks, env, st, genv)))(), xan_vc_eval_adt_ctor(hd, ar, genv, exp_k, None))
        elif (hd in xan_ge_sopmap(genv)):
            sinfo = xan_ge_sopmap(genv).get(hd)
            eks = xan_vc_expected_struct_arg_ks(sinfo, genv, exp_k)
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, eks, env, st, genv)))(), xan_vc_eval_struct_op(sinfo, ar, genv, exp_k, None))
        elif (hd in xan_ge_tsigs(genv)):
            sig = xan_ge_tsigs(genv).get(hd)
            pkinds = (al_at(sig, 1) if (al_at(sig, 8) is None) else None)
            return xan_let_ok((ar(xan_vc_eval_args_typed(args, pkinds, env, st, genv)))(), xan_vc_eval_fn_call(hd, ar, genv, exp_k, None))
        else:
            return cons(None, ("Unsupported or unmodeled op in verified contract/body: (" + str(hd) + " ...)"))
    else:
        return cons(None, "Unsupported expression in verified function")

# Wrap each path state in a list with a shared symbolic result term ID and kind.
def xan_vc_sts_to_brs(sts, vid, k, acc):
    if (sts is None):
        return reverse(acc)
    else:
        return xan_vc_sts_to_brs(tail(sts), vid, k, cons([vid, k, head(sts)], acc))

# Symbolically evaluate an expression on every state in a list while enforcing the 128-branch cap.
def xan_vc_eval_on_sts(expr, env, sts, genv, exp_k, acc):
    if (sts is None):
        return cons(True, reverse(acc))
    else:
        return xan_let_ok((r(xan_vc_eval(expr, env, head(sts), genv, exp_k)))(), (
            lambda nacc:
                (
                    cons(None, "Verification failed: branch limit (128) exceeded")
                    if (xan_proper_list_len(nacc) > 128)
                    else xan_vc_eval_on_sts(expr, env, tail(sts), genv, exp_k, nacc)
                )
        )(xan_rev_append(r, acc)))

# Evaluate a cond test predicate across (env . state) pairs, returning narrowed true and false (env . state) lists.
def xan_vc_cond_map_ests(pred, ests, genv, tacc, facc):
    if (ests is None):
        return cons(True, cons(reverse(tacc), reverse(facc)))
    else:
        es = head(ests)
        env1 = head(es)
        st1 = tail(es)
        return xan_let_ok((r(xan_vc_eval_cond(pred, env1, st1, genv)))(), xan_vc_cond_map_ests(pred, tail(ests), genv, xan_rev_append(xan_vc_narrow_nonnull_ests(pred, True, xan_vc_tag_env(env1, head(r), None)), tacc), xan_rev_append(xan_vc_narrow_nonnull_ests(pred, None, xan_vc_tag_env(env1, tail(r), None)), facc)))

# Convert fallthrough (env . state) pairs of a cond expression into nil/false return branches.
def xan_vc_ests_to_false_brs(ests, acc):
    if (ests is None):
        return reverse(acc)
    else:
        return xan_vc_ests_to_false_brs(tail(ests), cons([xan_st_false_id(), sym("bool"), tail(head(ests))], acc))

# Symbolically evaluate cond clauses sequentially with nullable narrowing, returning false/nil on fallthrough.
def xan_vc_eval_cond_clauses(cls, ests, genv, exp_k, acc):
    if (ests is None):
        return cons(True, reverse(acc))
    elif (cls is None):
        if ((not (exp_k is None)) and
            (al_truthy(xan_list_kind_p(exp_k)) or al_truthy(xan_opt_kind_p(exp_k)))):
            return xan_let_ok((fr(xan_vc_eval_over_ests([None], ests, genv, exp_k, None)))(), cons(True, xan_rev_append(acc, fr)))
        else:
            return cons(True, xan_rev_append(acc, xan_vc_ests_to_false_brs(ests, None)))
    else:
        cl = head(cls)
        test = head(cl)
        body = tail(cl)
        return xan_let_ok((cr(xan_vc_cond_map_ests(test, ests, genv, None, None)))(), (
            lambda tests:
                (
                    lambda fests:
                        xan_let_ok((tr(xan_vc_eval_over_ests(body, tests, genv, exp_k, None)))(), xan_vc_eval_cond_clauses(tail(cls), fests, genv, exp_k, xan_rev_append(tr, acc)))
                )(tail(cr))
        )(head(cr)))

# Validate case clause structure and reject duplicate default (t/else) branches or improper datum lists.
def xan_case_validate_clauses(cls, seen_def):
    if (cls is None):
        return cons(True, None)
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xan_proper_list_p(cl)) and (xan_proper_list_len(cl) >= 2))):
            return cons(None, "Malformed case clause")
        else:
            keys = head(cl)
            if (al_eq(keys, sym("else")) or al_eq(keys, True)):
                if al_truthy(seen_def):
                    return cons(None, "Duplicate else clause in case")
                else:
                    return xan_case_validate_clauses(tail(cls), True)
            elif (pairp(keys) and (not al_truthy(xan_proper_list_p(keys)))):
                return cons(None, "Malformed case datum list")
            else:
                return xan_case_validate_clauses(tail(cls), seen_def)

# Split a state across a case clause's default marker, single datum, or datum list.
def xan_vc_case_match_keys(keys, sv, sk, st):
    if (al_eq(keys, sym("else")) or al_eq(keys, True)):
        return cons(True, cons([st], None))
    elif (keys is None):
        return cons(True, cons(None, [st]))
    elif (pairp(keys) and al_truthy(xan_proper_list_p(keys))):
        return xan_vc_case_match_key_list(keys, sv, sk, [st], None)
    else:
        return xan_vc_case_match_key_list([keys], sv, sk, [st], None)

# Match a case clause's list of literal datums sequentially, accumulating matched and unmatched states.
def xan_vc_case_match_key_list(ks, sv, sk, rem_sts, macc):
    if ((ks is None) or (rem_sts is None)):
        return cons(True, cons(reverse(macc), rem_sts))
    else:
        k = head(ks)
        return xan_let_ok((r(xan_vc_case_one_key(k, sv, sk, rem_sts, None, None)))(), xan_vc_case_match_key_list(tail(ks), sv, sk, tail(r), xan_rev_append(head(r), macc)))

# Split states on equality/disequality against one integer, symbol, or string case datum.
def xan_vc_case_one_key(k, sv, sk, sts, macc, facc):
    if (sts is None):
        return xan_let_ok((mp(xan_vc_prune_states(reverse(macc), None)))(fp(xan_vc_prune_states(reverse(facc), None))), cons(True, cons(mp, fp)))
    else:
        st = head(sts)
        if (numberp(k) and al_eq(sk, sym("int"))):
            return xan_vc_case_one_key(k, sv, sk, tail(sts), cons(xan_st_add_eq_int(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((0 - k)))), macc), cons(
                xan_st_add_le(st, xan_lin_add(xan_lin_var_c(sv, -1), xan_lin_const((k + 1)))),
                cons(xan_st_add_le(st, xan_lin_add(xan_lin_var(sv), xan_lin_const((1 + (0 - k))))), facc)
            ))
        elif (symbolp(k) and al_eq(sk, sym("sym"))):
            lr = xan_st_lit(st, k, sym("sym"))
            return xan_vc_case_one_key(k, sv, sk, tail(sts), cons(xan_st_add_teq(tail(lr), sv, head(lr)), macc), cons(xan_st_add_tne(tail(lr), sv, head(lr)), facc))
        elif (stringp(k) and al_eq(sk, sym("str"))):
            lr = xan_st_lit(st, k, sym("str"))
            return xan_vc_case_one_key(k, sv, sk, tail(sts), cons(xan_st_add_teq(tail(lr), sv, head(lr)), macc), cons(xan_st_add_tne(tail(lr), sv, head(lr)), facc))
        else:
            return cons(None, "Unsupported case key type in verified function")

# Symbolically evaluate case clauses across surviving scrutinee states, returning nil on fallthrough.
def xan_vc_eval_case_clauses(cls, sv, sk, env, sts, genv, exp_k, acc):
    if (sts is None):
        return cons(True, reverse(acc))
    elif (cls is None):
        if ((not (exp_k is None)) and al_truthy(xan_list_kind_p(exp_k))):
            return xan_let_ok((fr(xan_vc_eval_on_sts(None, env, sts, genv, exp_k, None)))(), cons(True, xan_rev_append(acc, fr)))
        else:
            return cons(True, xan_rev_append(acc, xan_vc_sts_to_brs(sts, xan_st_false_id(), sym("bool"), None)))
    else:
        cl = head(cls)
        keys = head(cl)
        body = tail(cl)
        return xan_let_ok((mr(xan_vc_case_split_sts(keys, sv, sk, sts, None, None)))(br(xan_vc_eval_over_ests(body, xan_vc_tag_env(env, head(mr), None), genv, exp_k, None))), xan_vc_eval_case_clauses(tail(cls), sv, sk, env, tail(mr), genv, exp_k, xan_rev_append(br, acc)))

# Partition a list of scrutinee states into those matching a case clause's keys and those falling through.
def xan_vc_case_split_sts(keys, sv, sk, sts, macc, facc):
    if (sts is None):
        return cons(True, cons(reverse(macc), reverse(facc)))
    else:
        return xan_let_ok((r(xan_vc_case_match_keys(keys, sv, sk, head(sts))))(), xan_vc_case_split_sts(keys, sv, sk, tail(sts), xan_rev_append(head(r), macc), xan_rev_append(tail(r), facc)))

# Dispatch symbolic case evaluation across every branch returned by evaluating the scrutinee.
def xan_vc_eval_case_brs(cls, sbrs, env, genv, exp_k, acc):
    if (sbrs is None):
        return cons(True, reverse(acc))
    else:
        b = head(sbrs)
        if al_truthy(xan_values_kind_p(al_at(b, 1))):
            return cons(None, "Multi-value (values ...) cannot be used as case scrutinee")
        else:
            return xan_let_ok((r(xan_vc_eval_case_clauses(cls, al_at(b, 0), al_at(b, 1), env, [al_at(b, 2)], genv, exp_k, None)))(), xan_vc_eval_case_brs(cls, tail(sbrs), env, genv, exp_k, xan_rev_append(r, acc)))

# Dispatch symbolic match evaluation across every branch returned by evaluating the scrutinee.
def xan_vc_eval_match_brs(cls, sbrs, env, genv, exp_k, acc):
    if (sbrs is None):
        return cons(True, reverse(acc))
    else:
        b = head(sbrs)
        if al_truthy(xan_values_kind_p(al_at(b, 1))):
            return cons(None, "Multi-value (values ...) cannot be used as match scrutinee")
        else:
            return xan_let_ok((r(xan_vc_eval_match_clauses(cls, al_at(b, 0), al_at(b, 1), env, [al_at(b, 2)], {}, genv, exp_k, None)))(), xan_vc_eval_match_brs(cls, tail(sbrs), env, genv, exp_k, xan_rev_append(r, acc)))

# Symbolically evaluate (cons h t), supporting typed `(pair A B)` construction as well as proper lists with vlen(cons) = vlen(t) + 1.
def xan_vc_eval_cons_brs(brs, exp_k, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        hid = nth(0, al_at(b, 0))
        tid = nth(1, al_at(b, 0))
        hk = nth(0, al_at(b, 1))
        tk = nth(1, al_at(b, 1))
        st = al_at(b, 2)
        if (pairp(exp_k) and al_eq(head(exp_k), sym("pair"))):
            ak = head(tail(exp_k))
            bk = tail(tail(exp_k))
            if (not al_truthy(xan_kind_compat_p(xan_strip_utd(hk), ak))):
                return cons(None, ("cons pair car type mismatch: expected " + str(ak) + ", got " + str(hk)))
            elif (not al_truthy(xan_kind_compat_p(xan_strip_utd(tk), bk))):
                return cons(None, ("cons pair cdr type mismatch: expected " + str(bk) + ", got " + str(tk)))
            else:
                return xan_let_ok((s0(
                    (
                        xan_vc_prove_range(st, hid, xan_fx_min(), xan_fx_max(), "cons pair car i64 fix61")
                        if (al_eq(ak, sym("int")) and (not al_truthy(xan_utd_p(hk))))
                        else cons(True, st)
                    )
                ))(
                    s1(
                        (
                            xan_vc_prove_range(s0, tid, xan_fx_min(), xan_fx_max(), "cons pair cdr i64 fix61")
                            if (al_eq(bk, sym("int")) and (not al_truthy(xan_utd_p(tk))))
                            else cons(True, s0)
                        )
                    )
                ), (
                    lambda ar:
                        xan_vc_eval_cons_brs(tail(brs), exp_k, cons([head(ar), exp_k, tail(ar)], acc))
                )(xan_st_app(s1, "cons", sym("cons"), [hid, tid], exp_k)))
        elif (not al_truthy(xan_list_kind_p(tk))):
            return xan_err_cat("cons tail must be a list in verified function, got ", str(tk))
        elif (pairp(tk) and
            al_eq(head(tk), sym("list")) and
            (not al_truthy(xan_kind_compat_p(xan_strip_utd(hk), tail(tk))))):
            return cons(None, ("cons element type mismatch: expected " + str(tail(tk)) + ", got " + str(hk)))
        else:
            lk = (cons(sym("list"), xan_strip_utd(hk)) if al_eq(tk, sym("empty-list")) else (sym("list") if al_eq(tk, sym("list")) else tk))
            return xan_let_ok((s0(
                (
                    xan_vc_prove_range(st, hid, xan_fx_min(), xan_fx_max(), "cons i64 element fix61")
                    if (pairp(lk) and
                        al_eq(head(lk), sym("list")) and
                        al_eq(tail(lk), sym("int")) and
                        (not al_truthy(xan_utd_p(hk))))
                    else cons(True, st)
                )
            ))(), (
                lambda ar:
                    (
                        lambda cid:
                            (
                                lambda l1:
                                    (
                                        lambda l2:
                                            (
                                                lambda s3:
                                                    xan_vc_eval_cons_brs(tail(brs), exp_k, cons([cid, lk, s3], acc))
                                            )(xan_st_add_eq_int(tail(l2), xan_lin_sub(xan_lin_var(head(l2)), xan_lin_add(xan_lin_var(head(l1)), xan_lin_const(1)))))
                                    )(xan_st_vlen(tail(l1), cid))
                            )(xan_st_vlen(tail(ar), tid))
                    )(head(ar))
            )(xan_st_app(s0, "cons", sym("cons"), [hid, tid], lk)))

# ADT constructor call (C a1 ... ak)
def xan_vc_eval_adt_ctor(cname, brs, genv, exp_k, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        aids = al_at(b, 0)
        aks = al_at(b, 1)
        st = al_at(b, 2)
        vrec = xan_ge_vmap(genv).get(cname)
        dname = al_at(vrec, 0)
        fspecs = al_at(vrec, 2)
        drec = xan_ge_dmap(genv).get(dname)
        tps = al_at(drec, 0)
        if al_truthy(xan_type_mentions_future_p(dname, xan_ge_smap(genv), xan_ge_dmap(genv), {})):
            return cons(
                None,
                ("Verification error: ADT '" + str(dname) + "' contains future/(future T) and fails closed in pure verification")
            )
        elif (not al_num_eq(xan_proper_list_len(aids), xan_proper_list_len(fspecs))):
            return xan_err_cat("Arity mismatch in ADT constructor ", str(cname))
        else:
            tp_set = xan_mod_bind_syms(tps, {})
            init_bind = (
                xan_bind_tparams(tps, tail(tail(exp_k)), {})
                if (pairp(exp_k) and al_eq(head(exp_k), sym("data")) and al_eq(head(tail(exp_k)), dname))
                else {}
            )
            ftys = xan_extract_field_types(fspecs, None)
            ur = xan_unify_list(ftys, aks, tp_set, init_bind)
            if (head(ur) is None):
                return xan_err_cat("Type mismatch in ADT constructor ", str(cname))
            else:
                tr = xan_resolve_tp_args(tps, tail(ur), None)
                if (head(tr) is None):
                    return xan_err_cat("Cannot infer type parameters for ADT constructor ", str(cname))
                else:
                    targs = tail(tr)
                    tp_bind = xan_bind_tparams(tps, targs, {})
                    fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None)
                    if ((head(fkr) is None) or (head(xan_vc_check_arg_kinds(aks, tail(fkr), cname)) is None)):
                        return xan_err_cat("Field type mismatch in ADT constructor ", str(cname))
                    else:
                        return xan_let_ok((brng(xan_vc_guard_int_args(aids, aks, tail(fkr), xan_repeat_kind(xan_proper_list_len(aids), al_bool((tps is None)), None), xan_fx_min(), xan_fx_max(), st, ("ADT " + str(cname) + " i64 field fix61"))))(), (
                            lambda rk:
                                (
                                    lambda ar:
                                        (
                                            lambda cid:
                                                (
                                                    lambda sr:
                                                        (
                                                            lambda s2:
                                                                xan_vc_eval_adt_ctor(cname, tail(brs), genv, exp_k, cons([cid, rk, s2], acc))
                                                        )(xan_vc_add_adt_sizeof_eq(head(sr), aids, xan_list_map((lambda k: xan_strip_utd(k)), aks), tail(sr)))
                                                )(xan_st_sizeof(tail(ar), cid))
                                        )(head(ar))
                                )(xan_st_app(brng, ("ctor:" + str(cname)), cons(sym("ctor"), cname), aids, rk))
                        )(cons(sym("data"), cons(dname, targs))))

# Struct ops: make-S, S-f, S-with-f
# Populate the struct-op lookup map with accessor ('get) and updater ('with) descriptors for a struct's fields.
def xan_build_sopmap_fields(sn, sstr, srec, fields, idx, m):
    if (fields is None):
        return m
    else:
        f = head(fields)
        fstr = string_downcase(str(head(f)))
        m1 = map_put(m, string_to_symbol((sstr + "-" + fstr)), [sym("get"), sn, srec, idx, tail(f)])
        m2 = map_put(m1, string_to_symbol((sstr + "-with-" + fstr)), [sym("with"), sn, srec, idx, tail(f)])
        return xan_build_sopmap_fields(sn, sstr, srec, tail(fields), al_wrap((idx + 1)), m2)

# Map every symbol alias in a list to a shared descriptor value.
def xan_put_sym_list(syms, val, m):
    if (syms is None):
        return m
    else:
        return xan_put_sym_list(tail(syms), val, map_put(m, head(syms), val))

# Build the complete struct-op lookup table mapping make-S, S-f, and S-with-f to their descriptors.
def xan_build_sopmap(snames, smap, m):
    if (snames is None):
        return m
    else:
        sn = head(snames)
        sstr = string_downcase(str(sn))
        srec = smap.get(sn)
        __th_1 = m
        __th_2 = xan_put_sym_list(xan_struct_make_syms(sn), [sym("make"), sn, srec], __th_1)
        __th_3 = xan_build_sopmap_fields(sn, sstr, srec, al_at(srec, 1), 0, __th_2)
        return xan_build_sopmap(tail(snames), smap, __th_3)

# Return true if every field of a struct has integer kind 'int.
def xan_struct_fields_all_int_p(fspecs, smap, dmap):
    if (fspecs is None):
        return True
    elif al_eq(xan_type_kind(tail(head(fspecs)), smap, dmap, None), sym("int")):
        return xan_struct_fields_all_int_p(tail(fspecs), smap, dmap)
    else:
        return None

# Detect monomorphic 1..6-field all-i64 structs that the compiler stores as raw 64-bit integers instead of fix61.
def xan_struct_is_raw_i64_p(srec, smap, dmap):
    tps = al_at(srec, 0)
    fspecs = al_at(srec, 1)
    nf = xan_proper_list_len(fspecs)
    return (
        (
            (xan_struct_fields_all_int_p(fspecs, smap, dmap) if (nf <= 6) else None)
            if (nf >= 1)
            else None
        )
        if (tps is None)
        else None
    )

# Symbolically evaluate make-S, S-f, and S-with-f (lowering updaters to make-S), checking field types and int bounds.
def xan_vc_eval_struct_op(sinfo, brs, genv, exp_k, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        aids = al_at(b, 0)
        aks = al_at(b, 1)
        st = al_at(b, 2)
        kind = al_at(sinfo, 0)
        sn = al_at(sinfo, 1)
        srec = al_at(sinfo, 2)
        tps = al_at(srec, 0)
        fspecs = al_at(srec, 1)
        is_raw = xan_struct_is_raw_i64_p(srec, xan_ge_smap(genv), xan_ge_dmap(genv))
        int_lo = (xan_i64_raw_min() if al_truthy(is_raw) else xan_fx_min())
        int_hi = (xan_i64_raw_max() if al_truthy(is_raw) else xan_fx_max())
        if al_truthy(xan_type_mentions_future_p(sn, xan_ge_smap(genv), xan_ge_dmap(genv), {})):
            return cons(
                None,
                ("Verification error: struct '" + str(sn) + "' contains future/(future T) and fails closed in pure verification")
            )
        elif al_eq(kind, sym("make")):
            if (not al_num_eq(xan_proper_list_len(aids), xan_proper_list_len(fspecs))):
                return xan_err_cat("Arity mismatch in make-", str(sn))
            else:
                tp_set = xan_mod_bind_syms(tps, {})
                init_bind = (
                    xan_bind_tparams(tps, tail(tail(exp_k)), {})
                    if (pairp(exp_k) and al_eq(head(exp_k), sym("struct")) and al_eq(head(tail(exp_k)), sn))
                    else {}
                )
                ftys = xan_extract_field_types(fspecs, None)
                ur = xan_unify_list(ftys, aks, tp_set, init_bind)
                if (head(ur) is None):
                    return xan_err_cat("Type mismatch in make-", str(sn))
                else:
                    tr = xan_resolve_tp_args(tps, tail(ur), None)
                    if (head(tr) is None):
                        return xan_err_cat("Cannot infer type params for make-", str(sn))
                    else:
                        targs = tail(tr)
                        tp_bind = xan_bind_tparams(tps, targs, {})
                        fkr = xan_vc_field_kinds(fspecs, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind, None)
                        if ((head(fkr) is None) or (head(xan_vc_check_arg_kinds(aks, tail(fkr), sn)) is None)):
                            return xan_err_cat("Field type mismatch in make-", str(sn))
                        else:
                            return xan_let_ok((brng(xan_vc_guard_int_args(aids, aks, tail(fkr), xan_repeat_kind(xan_proper_list_len(aids), al_bool((tps is None)), None), int_lo, int_hi, st, ("make-" + str(sn) + (" i64 raw64" if al_truthy(is_raw) else " i64 fix61")))))(), (
                                lambda rk:
                                    (
                                        lambda ar:
                                            xan_vc_eval_struct_op(sinfo, tail(brs), genv, exp_k, cons([head(ar), rk, tail(ar)], acc))
                                    )(xan_st_app(brng, ("smake:" + str(sn)), cons(sym("smake"), sn), aids, rk))
                            )(cons(sym("struct"), cons(sn, targs))))
        elif al_eq(kind, sym("get")):
            if (not al_num_eq(xan_proper_list_len(aids), 1)):
                return xan_err_cat("Struct accessor expects 1 arg for ", str(sn))
            else:
                sk = xan_strip_utd(nth(0, aks))
                sid = nth(0, aids)
                fidx = al_at(sinfo, 3)
                fty = al_at(sinfo, 4)
                if (not (pairp(sk) and al_eq(head(sk), sym("struct")) and al_eq(head(tail(sk)), sn))):
                    return xan_err_cat("Struct accessor type mismatch for ", str(sn))
                else:
                    tp_bind = xan_bind_tparams(tps, tail(tail(sk)), {})
                    fk = xan_type_kind(fty, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind)
                    if (fk is None):
                        return cons(None, "Could not resolve struct field type")
                    else:
                        checked = (
                            al_bool((tps is None)) and
                            (
                                al_bool((not al_truthy(xan_bool_or_opt_bool_p(fk)))) and
                                (
                                    al_bool((not al_truthy(xan_opt_kind_p(fk)))) and
                                    al_bool((not al_truthy(xan_tuple_kind_p(fk))))
                                )
                            )
                        )
                        rk = (fk if al_truthy(checked) else xan_utd_kind(fk))
                        ar = xan_st_app(st, ("sget:" + str(sn) + ":" + str(fidx)), cons(sym("sget"), cons(sn, fidx)), [sid], fk)
                        gid = head(ar)
                        s1 = tail(ar)
                        s1b = (
                            xan_st_assume_range(s1, gid, int_lo, int_hi)
                            if (al_truthy(checked) and al_eq(fk, sym("int")))
                            else s1
                        )
                        sd = (al_at(s1b, 1)).get(sid)
                        s2 = (
                            xan_st_add_teq(s1b, gid, nth(fidx, al_at(sd, 2)))
                            if (al_eq(al_at(sd, 0), sym("app")) and
                                pairp(al_at(sd, 1)) and
                                al_eq(head(al_at(sd, 1)), sym("smake")) and
                                al_eq(tail(al_at(sd, 1)), sn))
                            else s1b
                        )
                        return xan_vc_eval_struct_op(sinfo, tail(brs), genv, exp_k, cons([gid, rk, s2], acc))
        elif al_eq(kind, sym("with")):
            if (not al_num_eq(xan_proper_list_len(aids), 2)):
                return xan_err_cat("Struct updater expects 2 args for ", str(sn))
            else:
                sk = xan_strip_utd(nth(0, aks))
                sid = nth(0, aids)
                vid = nth(1, aids)
                vk = nth(1, aks)
                fidx = al_at(sinfo, 3)
                fty = al_at(sinfo, 4)
                if (not (pairp(sk) and al_eq(head(sk), sym("struct")) and al_eq(head(tail(sk)), sn))):
                    return xan_err_cat("Struct updater type mismatch for ", str(sn))
                else:
                    tp_bind = xan_bind_tparams(tps, tail(tail(sk)), {})
                    fk = xan_type_kind(fty, xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind)
                    if ((fk is None) or (not al_truthy(xan_kind_guard_compat_p(vk, fk, True)))):
                        return xan_err_cat("Struct updater value type mismatch for ", str(sn))
                    else:
                        return xan_let_ok((brng(xan_vc_guard_int_args([vid], [vk], [fk], [al_bool((tps is None))], int_lo, int_hi, st, (str(sn) + "-with i64" + (" raw64" if al_truthy(is_raw) else " fix61")))))(fr(xan_vc_build_updated_fields(sn, fspecs, tp_bind, sid, fidx, vid, 0, brng, genv, None))), (
                            lambda fids:
                                (
                                    lambda s1:
                                        (
                                            lambda ar:
                                                xan_vc_eval_struct_op(sinfo, tail(brs), genv, exp_k, cons([head(ar), sk, tail(ar)], acc))
                                        )(xan_st_app(s1, ("smake:" + str(sn)), cons(sym("smake"), sn), fids, sk))
                                )(tail(fr))
                        )(head(fr)))
        else:
            return cons(None, "Unknown struct op")

# Build the field-ID vector for S-with-f(s, v) by projecting unchanged fields via sget and substituting v at fidx.
def xan_vc_build_updated_fields(sn, fspecs, tp_bind, sid, fidx, vid, cur, st, genv, acc):
    if (fspecs is None):
        return cons(True, cons(reverse(acc), st))
    elif al_num_eq(cur, fidx):
        return xan_vc_build_updated_fields(sn, tail(fspecs), tp_bind, sid, fidx, vid, al_wrap((cur + 1)), st, genv, cons(vid, acc))
    else:
        fk = xan_type_kind(tail(head(fspecs)), xan_ge_smap(genv), xan_ge_dmap(genv), tp_bind)
        if (fk is None):
            return cons(None, "Could not resolve struct field type")
        else:
            ar = xan_st_app(st, ("sget:" + str(sn) + ":" + str(cur)), cons(sym("sget"), cons(sn, cur)), [sid], fk)
            return xan_vc_build_updated_fields(sn, tail(fspecs), tp_bind, sid, fidx, vid, al_wrap((cur + 1)), tail(ar), genv, cons(head(ar), acc))

# Instantiate a monomorphic or polymorphic function signature against call-site argument and expected return kinds.
def xan_vc_inst_fn_sig(sig, aks, exp_k, smap, dmap, fname):
    fn_tps = al_at(sig, 8)
    if (fn_tps is None):
        return cons(True, [al_at(sig, 1), al_at(sig, 2), None])
    else:
        ptypes = al_at(sig, 9)
        ret_ty = al_at(sig, 10)
        tp_set = xan_mod_bind_syms(fn_tps, {})
        ur0 = xan_unify_list(ptypes, aks, tp_set, {})
        if (head(ur0) is None):
            return xan_err_cat("Type mismatch in polymorphic call to ", str(fname))
        else:
            ur1 = (xan_unify_one(ret_ty, exp_k, tp_set, tail(ur0)) if (not (exp_k is None)) else ur0)
            if (head(ur1) is None):
                return xan_err_cat("Return type mismatch in polymorphic call to ", str(fname))
            else:
                tr = xan_resolve_tp_args(fn_tps, tail(ur1), None)
                if (head(tr) is None):
                    return xan_err_cat("Cannot infer type parameters in call to ", str(fname))
                else:
                    tp_bind = xan_bind_tparams(fn_tps, tail(tr), {})
                    pkr = xan_typed_param_kinds_in(ptypes, smap, dmap, tp_bind, None)
                    rk = xan_type_kind(ret_ty, smap, dmap, tp_bind)
                    if ((head(pkr) is None) or (rk is None)):
                        return xan_err_cat("Could not instantiate polymorphic signature of ", str(fname))
                    else:
                        return cons(True, [tail(pkr), rk, tp_bind])

# User Function Call Evaluator (Preconditions, Termination, IH / Non-Rec Inlining)
def xan_vc_eval_fn_call(fname, brs, genv, exp_k, acc):
    if (brs is None):
        return cons(True, reverse(acc))
    else:
        b = head(brs)
        aids = al_at(b, 0)
        aks = al_at(b, 1)
        st0 = al_at(b, 2)
        sig = xan_ge_tsigs(genv).get(fname)
        pnames = al_at(sig, 0)
        formal_ret_k = al_at(sig, 2)
        reqs = al_at(sig, 3)
        ens = al_at(sig, 4)
        decs = al_at(sig, 5)
        is_rec = al_at(sig, 6)
        return xan_let_ok((inst(xan_vc_inst_fn_sig(sig, aks, exp_k, xan_ge_smap(genv), xan_ge_dmap(genv), fname)))(), (
            lambda pkinds:
                (
                    lambda raw_ret_k:
                        (
                            lambda ret_k:
                                (
                                    lambda inst_tp_bind:
                                        (
                                            lambda g_call:
                                                (
                                                    lambda gs:
                                                        (
                                                            lambda ret_guarded:
                                                                (
                                                                    lambda res_k:
                                                                        xan_let_ok((tchk(xan_vc_check_arg_kinds(aks, pkinds, fname)))(st_a(xan_vc_guard_int_args(aids, aks, pkinds, gs, xan_fx_min(), xan_fx_max(), st0, ("call to " + str(fname) + " i64 arg fix61")))), (
                                                                            lambda cenv:
                                                                                xan_let_ok((st1(xan_vc_prove_preds_on_st(reqs, cenv, st_a, g_call, ("requires of " + str(fname)))))(), (xan_let_ok((s3(
                                                                                    (
                                                                                        xan_let_ok((mr(xan_vc_eval_measures(decs, cenv, st1, g_call, None)))(), (
                                                                                            lambda arg_decs:
                                                                                                (
                                                                                                    lambda s2:
                                                                                                        xan_let_ok((nn1(xan_vc_prove_all_nonneg(xan_ge_cur_decs(genv), s2, "decreases current")))(nn2(xan_vc_prove_all_nonneg(arg_decs, nn1, "decreases recursive"))), xan_vc_prove_lex_dec(xan_ge_cur_decs(genv), arg_decs, nn2))
                                                                                                )(tail(mr))
                                                                                        )(head(mr)))
                                                                                        if (not (xan_ge_cur_decs(genv) is None))
                                                                                        else xan_vc_prove_adt_dec(xan_ge_cur_adts(genv), aids, st1)
                                                                                    )
                                                                                ))(), (
                                                                                    lambda ar:
                                                                                        (
                                                                                            lambda rid:
                                                                                                (
                                                                                                    lambda s4a:
                                                                                                        (
                                                                                                            lambda s4:
                                                                                                                (
                                                                                                                    lambda ih_env:
                                                                                                                        xan_let_ok((ihr(xan_vc_assume_preds(ens, ih_env, [s4], g_call)))(), xan_vc_eval_fn_call(fname, tail(brs), genv, exp_k, xan_rev_append(xan_vc_sts_to_brs(ihr, rid, res_k, None), acc)))
                                                                                                                )(map_put(cenv, sym("result"), cons(rid, res_k)))
                                                                                                        )((xan_st_assume_range(s4a, rid, xan_fx_min(), xan_fx_max()) if al_eq(xan_unwrap_single_val(formal_ret_k), sym("int")) else (xan_st_assume_tuple_len(s4a, rid, res_k) if (al_truthy(ret_guarded) and al_truthy(xan_tuple_kind_p(res_k))) else s4a)))
                                                                                                )(tail(ar))
                                                                                        )(head(ar))
                                                                                )(xan_st_app(s3, ("fn:" + str(fname)), cons(sym("fn"), fname), aids, ret_k))) if al_eq(fname, xan_ge_cur_fn(genv)) else ((
                                                                                    lambda d:
                                                                                        (
                                                                                            lambda genv_in:
                                                                                                xan_let_ok((ir(xan_vc_eval_progn(al_at(d, 9), cenv, st1, genv_in, ret_k)))(), xan_vc_eval_fn_call(fname, tail(brs), genv, exp_k, xan_rev_append(xan_vc_guard_ret_brs(ir, ret_k, ret_guarded, None), acc)))
                                                                                        )(xan_ge_with_inline(g_call, al_wrap((xan_ge_idepth(genv) + 1)), xan_ge_tctx(g_call)))
                                                                                )(xan_ge_fnmap(genv).get(fname)) if ((not al_truthy(is_rec)) and (xan_ge_idepth(genv) < 4) and (fname in xan_ge_fnmap(genv))) else (
                                                                                    lambda ar:
                                                                                        (
                                                                                            lambda rid:
                                                                                                (
                                                                                                    lambda s2a:
                                                                                                        (
                                                                                                            lambda s2:
                                                                                                                (
                                                                                                                    lambda e_env:
                                                                                                                        xan_let_ok((er(xan_vc_assume_preds(ens, e_env, [s2], g_call)))(), xan_vc_eval_fn_call(fname, tail(brs), genv, exp_k, xan_rev_append(xan_vc_sts_to_brs(er, rid, res_k, None), acc)))
                                                                                                                )(map_put(cenv, sym("result"), cons(rid, res_k)))
                                                                                                        )((xan_st_assume_range(s2a, rid, xan_fx_min(), xan_fx_max()) if al_eq(xan_unwrap_single_val(formal_ret_k), sym("int")) else (xan_st_assume_tuple_len(s2a, rid, res_k) if (al_truthy(ret_guarded) and al_truthy(xan_tuple_kind_p(res_k))) else s2a)))
                                                                                                )(tail(ar))
                                                                                        )(head(ar))
                                                                                )(xan_st_app(st1, ("fn:" + str(fname)), cons(sym("fn"), fname), aids, ret_k)))))
                                                                        )(xan_vc_bind_call_env(pnames, aids, aks, pkinds, gs, {})))
                                                                )(xan_unwrap_single_val(xan_mark_poly_ret_kind(al_at(sig, 10), raw_ret_k, al_at(sig, 8))))
                                                        )((
                                                                al_bool((not al_truthy(xan_sig_ret_bare_tparam_p(sig)))) and
                                                                al_bool((not al_truthy(xan_values_kind_p(formal_ret_k))))
                                                            ))
                                                )(xan_sig_param_guards(sig))
                                        )((
                                                (
                                                    lambda dc:
                                                        (
                                                            lambda otctx:
                                                                (
                                                                    lambda ntctx:
                                                                        xan_ge_with_inline(genv, xan_ge_idepth(genv), ntctx)
                                                                )([
                                                                        al_at(otctx, 0),
                                                                        al_at(otctx, 1),
                                                                        inst_tp_bind,
                                                                        xan_mod_bind_syms(al_at(dc, 10), {}),
                                                                        xan_mod_bind_syms(al_at(dc, 11), {})
                                                                    ])
                                                        )(xan_ge_tctx(genv))
                                                )(xan_ge_fnmap(genv).get(fname))
                                                if (fname in xan_ge_fnmap(genv))
                                                else xan_ge_with_scope(genv, xan_ge_idepth(genv), inst_tp_bind)
                                            ))
                                )(al_at(inst, 2))
                        )(xan_unwrap_single_val(raw_ret_k))
                )(al_at(inst, 1))
        )(al_at(inst, 0)))

# Allocate fresh symbolic variables for a function's or lambda's parameters with per-param runtime-guard flags;
# unguarded (bare lambda) and bool/(? bool) parameters are bound as unvalidated (utd) without fix61/tuple assumptions.
def xan_vc_alloc_params_g(pnames, pkinds, pguards, idx, st, env, pids, adt_ps, bound_i64_p):
    if (pnames is None):
        return [st, env, reverse(pids), reverse(adt_ps)]
    else:
        pn = head(pnames)
        pk = head(pkinds)
        pg = (head(pguards) if pairp(pguards) else True)
        next_pgs = (tail(pguards) if pairp(pguards) else None)
        ar = xan_st_alloc_fresh(st, [sym("var"), str(pn), xan_strip_utd(pk)])
        vid = head(ar)
        s1 = (xan_st_assume_range(tail(ar), vid, xan_fx_min(), xan_fx_max()) if (al_truthy(pg) and al_truthy(bound_i64_p) and al_eq(pk, sym("int"))) else (xan_st_assume_tuple_len(tail(ar), vid, pk) if (al_truthy(pg) and al_truthy(xan_tuple_kind_p(pk))) else tail(ar)))
        bk = (xan_utd_kind(pk) if (not al_truthy(pg)) else (xan_utd_kind(pk) if al_truthy(xan_bool_or_opt_bool_p(pk)) else pk))
        nadt = (
            cons(cons(idx, vid), adt_ps)
            if (al_truthy(pg) and pairp(pk) and al_eq(head(pk), sym("data")))
            else adt_ps
        )
        return xan_vc_alloc_params_g(tail(pnames), tail(pkinds), next_pgs, al_wrap((idx + 1)), s1, map_put(env, pn, cons(vid, bk)), cons(vid, pids), nadt, bound_i64_p)

# Allocate fresh symbolic variables for a function's parameters, assuming fix61 bounds on i64 and exact vlen on tuples;
# `bool` and `(? bool)` parameters are never canonicalized at entry, so they are bound as unvalidated (V-04/H2).
def xan_vc_alloc_params(pnames, pkinds, idx, st, env, pids, adt_ps, bound_i64_p):
    return xan_vc_alloc_params_g(pnames, pkinds, None, idx, st, env, pids, adt_ps, bound_i64_p)

# Discharge return compatibility and fix61 bounds across all slots of a multi-value (values T1 ... TN) return.
# Only guarded lambda `-> (values ...)` may promote `(utd . int)` via its runtime slot guard; unguarded `def -> (values ...)` rejects unvalidated slots.
def xan_vc_check_values_ret_ranges(aids, aks, rks, guarded_ret_p, st, nm):
    if ((aids is None) and (rks is None)):
        return cons(True, st)
    elif ((aids is None) or (rks is None)):
        return cons(None, ("Return values arity mismatch in " + nm))
    else:
        aid = head(aids)
        ak = head(aks)
        rk = head(rks)
        if (not al_truthy(xan_kind_guard_compat_p(ak, rk, None))):
            return cons(
                None,
                ("Return values slot type mismatch in " + nm + ": expected " + str(rk) + ", got " + str(ak))
            )
        elif (al_truthy(xan_opt_kind_p(rk)) and al_eq(tail(rk), sym("int")) and al_truthy(xan_utd_p(ak))):
            return cons(None, ("Unvalidated value cannot be returned as (? i64) in " + nm))
        elif ((guarded_ret_p is None) and al_truthy(xan_utd_p(ak))):
            return cons(None, ("Unvalidated value cannot be returned in unguarded (values ...) slot in " + nm))
        else:
            return xan_let_ok((s1(
                (cons(True, xan_st_assume_range(st, aid, xan_fx_min(), xan_fx_max())) if (al_truthy(guarded_ret_p) and al_eq(rk, sym("int")) and al_truthy(xan_utd_p(ak))) else (xan_vc_prove_range(st, aid, xan_fx_min(), xan_fx_max(), ("return values i64 fix61 in " + nm)) if (al_eq(ak, sym("int")) and
                    (al_eq(rk, sym("int")) or (al_truthy(xan_opt_kind_p(rk)) and al_eq(tail(rk), sym("int"))))) else cons(True, st)))
            ))(), xan_vc_check_values_ret_ranges(tail(aids), tail(aks), tail(rks), guarded_ret_p, s1, nm))

# Check return type, fix61 return bounds and ensures on every exit branch; rejects ensures on multi-value returns.
def xan_vc_check_ensures_on_brs(brs, ret_k, ens, base_env, genv, nm, vc_acc, cert_acc):
    if (brs is None):
        return cons(True, cons(vc_acc, cert_acc))
    else:
        b = head(brs)
        rid = al_at(b, 0)
        rk = al_at(b, 1)
        st = al_at(b, 2)
        eff_ret = xan_unwrap_single_val(ret_k)
        guarded_ret_p = al_bool((not al_truthy(xan_values_kind_p(ret_k))))
        return xan_let_ok((st_r(xan_vc_check_ret_value(rid, rk, ret_k, guarded_ret_p, st, str(nm))))(), (
            xan_vc_check_ensures_on_brs(tail(brs), ret_k, ens, base_env, genv, nm, al_wrap((vc_acc + al_at(st_r, 6))), al_wrap((cert_acc + al_at(st_r, 7))))
            if (ens is None)
            else (
                cons(
                    None,
                    ("Verification error in " + str(nm) + ": ensures is not supported on multi-value (values ...) return")
                )
                if al_truthy(xan_multi_values_kind_p(eff_ret))
                else (
                    lambda res_env_k:
                        (
                            lambda eenv:
                                xan_let_ok((sf(xan_vc_prove_preds_on_st(ens, eenv, st_r, genv, ("ensures in " + str(nm)))))(), xan_vc_check_ensures_on_brs(tail(brs), ret_k, ens, base_env, genv, nm, al_wrap((vc_acc + al_at(sf, 6))), al_wrap((cert_acc + al_at(sf, 7)))))
                        )(map_put(base_env, sym("result"), cons(rid, res_env_k)))
                )((
                        rk
                        if (al_truthy(xan_opt_kind_p(eff_ret)) and
                            (al_eq(rk, sym("null")) or al_truthy(xan_nonnull_validated_kind_p(rk))))
                        else eff_ret
                    ))
            )
        ))

# Progressively assume requires predicates across (env . state) pairs while narrowing non-null (? T) vars.
def xan_vc_assume_preds_ests(preds, ests, genv):
    if (preds is None):
        return cons(True, ests)
    else:
        return xan_let_ok((r(xan_vc_cond_map_ests(head(preds), ests, genv, None, None)))(), xan_vc_assume_preds_ests(tail(preds), head(r), genv))

# Verify a single typed defun -> (cons t (vec has-spec vc-cnt cert-cnt)) | (cons nil err)
def xan_vc_verify_typed_defun(d, sig, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap):
    nm = al_at(d, 0)
    pnames = al_at(sig, 0)
    pkinds = al_at(sig, 1)
    ret_k = al_at(sig, 2)
    reqs = al_at(sig, 3)
    ens = al_at(sig, 4)
    decs = al_at(sig, 5)
    is_rec = al_at(sig, 6)
    in_mut = al_at(sig, 7)
    fn_tps = al_at(d, 10)
    fn_eps = al_at(d, 11)
    bnd = xan_mod_bind_syms(pnames, {})
    ebnd = map_put(bnd, sym("result"), True)
    c_calls = xan_collect_calls_list(reqs, fnmap, bnd, xan_collect_calls_list(ens, fnmap, ebnd, xan_collect_calls_list(decs, fnmap, bnd, None)))
    if (al_truthy(is_rec) and al_truthy(in_mut)):
        return cons(
            None,
            ("Verification error in " + str(nm) + ": mutually recursive typed function is not supported")
        )
    elif (al_truthy(is_rec) and (decs is None) and (not al_truthy(xan_has_adt_kind_p(pkinds)))):
        return cons(
            None,
            ("Verification error in " + str(nm) + ": recursive typed function requires (decreases ...) or ADT structural param")
        )
    elif al_truthy(member(nm, c_calls)):
        return cons(
            None,
            ("Verification error in " + str(nm) + ": function cannot call itself (or mutual cycle) inside requires/ensures/decreases")
        )
    else:
        st0 = xan_st_init()
        pv = xan_vc_alloc_params(pnames, pkinds, 0, st0, {}, None, None, True)
        st1 = al_at(pv, 0)
        env0 = al_at(pv, 1)
        pids = al_at(pv, 2)
        adt_ps = al_at(pv, 3)
        tp_bind = (None if (fn_tps is None) else xan_bind_fn_tparams(fn_tps, {}))
        tctx = [tmap, norm_amap, tp_bind, xan_mod_bind_syms(fn_tps, {}), xan_mod_bind_syms(fn_eps, {})]
        g_ct = [smap, dmap, vmap, fnmap, tsigs, cg, None, pids, None, adt_ps, 0, sopmap, tctx]
        g0 = [smap, dmap, vmap, fnmap, tsigs, cg, nm, pids, None, adt_ps, 0, sopmap, tctx]
        return xan_let_ok((req_ests(xan_vc_assume_preds_ests(reqs, [cons(env0, st1)], g_ct)))(), (
            cons(
                None,
                ("Verification error in " + str(nm) + ": requires precondition is unsatisfiable (vacuous contract rejected)")
            )
            if (req_ests is None)
            else xan_vc_verify_defun_on_req_sts(d, sig, req_ests, g0, g_ct, decs, ens, ret_k, 0, 0)
        ))

# Return true if any parameter kind in a list is an ADT ('data) eligible for structural recursion.
def xan_has_adt_kind_p(ks):
    if (ks is None):
        return None
    elif (pairp(head(ks)) and al_eq(head(head(ks)), sym("data"))):
        return True
    else:
        return xan_has_adt_kind_p(tail(ks))

# Evaluate entry decreases measures, symbolically run a defun body, and prove ensures over each requires branch.
def xan_vc_verify_defun_on_req_sts(d, sig, req_ests, g0, g_ct, decs, ens, ret_k, vc_acc, cert_acc):
    if (req_ests is None):
        return cons(
            True,
            [
                (
                    al_bool((not (al_at(sig, 3) is None))) or
                    (al_bool((not (ens is None))) or al_bool((not (decs is None))))
                ),
                vc_acc,
                cert_acc
            ]
        )
    else:
        nm = al_at(d, 0)
        es = head(req_ests)
        env0 = head(es)
        st = tail(es)
        return xan_let_ok((mr(
            (
                xan_vc_eval_measures(decs, env0, st, g_ct, None)
                if (not (decs is None))
                else cons(True, cons(None, st))
            )
        ))(
            st_m(
                (
                    cons(True, tail(mr))
                    if (decs is None)
                    else xan_vc_prove_entry_measures(decs, env0, tail(mr), g_ct, nm)
                )
            )
        ), (
            lambda cur_decs:
                (
                    lambda g1:
                        xan_let_ok((br(xan_vc_eval_progn(al_at(d, 9), env0, st_m, g1, ret_k)))(er(xan_vc_check_ensures_on_brs(br, ret_k, ens, env0, g_ct, nm, 0, 0))), xan_vc_verify_defun_on_req_sts(d, sig, tail(req_ests), g0, g_ct, decs, ens, ret_k, al_wrap((vc_acc + head(er))), al_wrap((cert_acc + tail(er)))))
                )([
                        al_at(g0, 0),
                        al_at(g0, 1),
                        al_at(g0, 2),
                        al_at(g0, 3),
                        al_at(g0, 4),
                        al_at(g0, 5),
                        al_at(g0, 6),
                        al_at(g0, 7),
                        cur_decs,
                        al_at(g0, 9),
                        0,
                        al_at(g0, 11),
                        al_at(g0, 12)
                    ])
        )(head(mr)))

# Safety check for untyped pure functions (strict fail-closed whitelist: rejects trapping ops,
# unproved arithmetic/vec/fx ops, bare nullary ADTs, non-values bind, non-exhaustive match,
# recursion, and calls to typed/contracted functions)
# Remove shadowed variable names from the untyped safety checker's constant-vector environment.
def xan_del_syms(syms, env):
    if (syms is None):
        return env
    else:
        return xan_del_syms(tail(syms), map_del(env, head(syms)))

# Recognize a constant (f64 <number>) literal form in the untyped safety checker.
def xan_untyped_f64_lit_p(e):
    return (
        (
            (
                al_eq(head(e), sym("f64")) and
                (al_bool(al_num_eq(xan_proper_list_len(tail(e)), 1)) and numberp(head(tail(e))))
            )
            if al_truthy(xan_proper_list_p(e))
            else None
        )
        if pairp(e)
        else None
    )

# Verify a compile-time constant vector element satisfies its typed-vector domain in untyped code.
def xan_untyped_elem_const_ok_p(vt, e):
    if al_eq(vt, sym("u8vec")):
        return (numberp(e) and (al_bool((e >= 0)) and al_bool((e <= 255))))
    elif al_eq(vt, sym("i32vec")):
        return (numberp(e) and (al_bool((e >= xan_i32_min())) and al_bool((e <= xan_i32_max()))))
    elif al_eq(vt, sym("i64vec")):
        return (numberp(e) and (al_bool((e >= xan_i64_raw_min())) and al_bool((e <= xan_i64_raw_max()))))
    elif (al_eq(vt, sym("f32vec")) or al_eq(vt, sym("f64vec"))):
        return (True if numberp(e) else xan_untyped_f64_lit_p(e))
    else:
        return None

# Verify every constant element in a literal list fits its target typed-vector domain.
def xan_untyped_elem_list_ok_p(vt, xs):
    if (xs is None):
        return True
    elif al_truthy(xan_untyped_elem_const_ok_p(vt, head(xs))):
        return xan_untyped_elem_list_ok_p(vt, tail(xs))
    else:
        return None

# Return true if a literal is an integer within signed 61-bit fixnum bounds.
def xan_untyped_is_fx_lit(x):
    return (numberp(x) and (al_bool((x >= xan_fx_min())) and al_bool((x <= xan_fx_max()))))

# Check that every argument in a list is a provably safe integer-constant expression.
def xan_untyped_int_const_list_p(xs):
    if (xs is None):
        return True
    elif al_truthy(xan_untyped_int_const_expr_p(head(xs))):
        return xan_untyped_int_const_list_p(tail(xs))
    else:
        return None

# Check that an untyped arithmetic expression consists solely of integer constants with non-zero divisors.
def xan_untyped_int_const_expr_p(e):
    if numberp(e):
        return True
    elif (pairp(e) and al_truthy(xan_proper_list_p(e)) and symbolp(head(e))):
        hd = head(e)
        args = tail(e)
        alen = xan_proper_list_len(tail(e))
        if ((al_eq(hd, sym("+")) or al_eq(hd, sym("*"))) and (alen >= 2)):
            return xan_untyped_int_const_list_p(args)
        elif (al_eq(hd, sym("-")) and (al_num_eq(alen, 1) or al_num_eq(alen, 2))):
            return xan_untyped_int_const_list_p(args)
        elif ((al_eq(hd, sym("/")) or al_eq(hd, sym("mod"))) and
            al_num_eq(alen, 2) and
            numberp(nth(1, args)) and
            (not al_num_eq(nth(1, args), 0))):
            return xan_untyped_int_const_expr_p(nth(0, args))
        else:
            return None
    else:
        return None

# Verify that a fixnum operation in untyped code operates on constant fixnums with no overflow or div-by-zero.
def xan_untyped_fx_const_ok_p(op, args):
    if (not al_num_eq(xan_proper_list_len(args), 2)):
        return None
    else:
        a = nth(0, args)
        b = nth(1, args)
        if (not (al_truthy(xan_untyped_is_fx_lit(a)) and al_truthy(xan_untyped_is_fx_lit(b)))):
            return None
        elif al_eq(op, sym("fx+")):
            return xan_untyped_is_fx_lit((a + b))
        elif al_eq(op, sym("fx-")):
            return xan_untyped_is_fx_lit((a - b))
        elif al_eq(op, sym("fx*")):
            return xan_untyped_is_fx_lit((a * b))
        elif al_eq(op, sym("fx/")):
            return (xan_untyped_is_fx_lit(al_div(a, b)) if (not al_num_eq(b, 0)) else None)
        elif al_eq(op, sym("fxmod")):
            return (xan_untyped_is_fx_lit((a % b)) if (not al_num_eq(b, 0)) else None)
        elif (al_eq(op, sym("fx<")) or
            al_eq(op, sym("fx<=")) or
            al_eq(op, sym("fx>")) or
            al_eq(op, sym("fx>=")) or
            al_eq(op, sym("fx=")) or
            al_eq(op, sym("fxand")) or
            al_eq(op, sym("fxor")) or
            al_eq(op, sym("fxxor"))):
            return True
        elif al_eq(op, sym("fxshl")):
            return (
                (xan_untyped_is_fx_lit((a * xan_pow2_loop(b, 1))) if (b <= 60) else None)
                if (b >= 0)
                else None
            )
        elif al_eq(op, sym("fxshr")):
            return (al_bool((b >= 0)) and al_bool((b <= 60)))
        else:
            return None

# Recognize any i64-vec-*, i32-vec-*, u8-vec-*, f32-vec-*, or f64-vec-* operator name.
def xan_is_typed_vec_op_p(hd):
    s = string_downcase(str(hd))
    return al_or(
        xan_str_starts_with_p(s, "i64-vec-"),
        lambda: al_or(
            xan_str_starts_with_p(s, "i32-vec-"),
            lambda: al_or(
                xan_str_starts_with_p(s, "u8-vec-"),
                lambda: al_or(xan_str_starts_with_p(s, "f32-vec-"), lambda: xan_str_starts_with_p(s, "f64-vec-"))
            )
        )
    )

# Returns (cons vec-kind len) or nil
def xan_untyped_const_vec_info(expr, env: dict[str, Any]):
    if symbolp(expr):
        return al_map_get_or(env, expr, None)
    elif (pairp(expr) and al_truthy(xan_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        if ((al_eq(hd, sym("i64-vec-make")) or
                al_eq(hd, sym("i32-vec-make")) or
                al_eq(hd, sym("u8-vec-make")) or
                al_eq(hd, sym("f32-vec-make")) or
                al_eq(hd, sym("f64-vec-make"))) and
            al_num_eq(xan_proper_list_len(args), 2)):
            vt = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-make")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-make")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-make")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-make")) else sym("f64vec"))))))(hd)
            n = nth(0, args)
            v = nth(1, args)
            if (numberp(n) and
                (n >= 0) and
                (n <= xan_vc_vec_cap_for(vt)) and
                al_truthy(xan_untyped_elem_const_ok_p(vt, v))):
                return cons(vt, n)
            else:
                return None
        elif ((al_eq(hd, sym("i64-vec-set")) or
                al_eq(hd, sym("i32-vec-set")) or
                al_eq(hd, sym("u8-vec-set")) or
                al_eq(hd, sym("f32-vec-set")) or
                al_eq(hd, sym("f64-vec-set"))) and
            al_num_eq(xan_proper_list_len(args), 3)):
            want = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-set")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-set")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-set")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-set")) else sym("f64vec"))))))(hd)
            vi = xan_untyped_const_vec_info(head(args), env)
            if ((not (vi is None)) and al_eq(head(vi), want)):
                return vi
            else:
                return None
        elif ((al_eq(hd, sym("i64-vec-from-list")) or
                al_eq(hd, sym("i32-vec-from-list")) or
                al_eq(hd, sym("u8-vec-from-list")) or
                al_eq(hd, sym("f32-vec-from-list")) or
                al_eq(hd, sym("f64-vec-from-list"))) and
            al_num_eq(xan_proper_list_len(args), 1)):
            vt = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-from-list")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-from-list")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-from-list")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-from-list")) else sym("f64vec"))))))(hd)
            a = head(args)
            els = (head(tail(a)) if (pairp(a) and al_eq(head(a), sym("quote")) and al_truthy(xan_proper_list_p(head(tail(a))))) else (tail(a) if (pairp(a) and al_eq(head(a), sym("list")) and al_truthy(xan_proper_list_p(tail(a)))) else sym("bad")))
            if ((not al_eq(els, sym("bad"))) and
                (xan_proper_list_len(els) <= xan_vc_vec_cap_for(vt)) and
                al_truthy(xan_untyped_elem_list_ok_p(vt, els))):
                return cons(vt, xan_proper_list_len(els))
            else:
                return None
        elif ((al_eq(hd, sym("i32-vec-add")) or
                al_eq(hd, sym("f32-vec-add")) or
                al_eq(hd, sym("f64-vec-add"))) and
            al_num_eq(xan_proper_list_len(args), 2)):
            want = (lambda __xar_k: (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-add")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-add")) else sym("f64vec"))))(hd)
            v1 = xan_untyped_const_vec_info(nth(0, args), env)
            v2 = xan_untyped_const_vec_info(nth(1, args), env)
            if ((not (v1 is None)) and
                (not (v2 is None)) and
                al_eq(head(v1), want) and
                al_eq(head(v2), want) and
                al_num_eq(tail(v1), tail(v2))):
                return v1
            else:
                return None
        elif ((al_eq(hd, sym("f32-vec-scale")) or al_eq(hd, sym("f64-vec-scale"))) and
            al_num_eq(xan_proper_list_len(args), 2)):
            want = (sym("f32vec") if al_eq(hd, sym("f32-vec-scale")) else sym("f64vec"))
            vi = xan_untyped_const_vec_info(nth(0, args), env)
            k = nth(1, args)
            if ((not (vi is None)) and al_eq(head(vi), want) and al_truthy(xan_untyped_f64_lit_p(k))):
                return vi
            else:
                return None
        else:
            return None
    else:
        return None

# Require untyped match expressions to include at least one unguarded irrefutable catch-all clause.
def xan_untyped_match_has_catchall_p(cls, vmap):
    if (cls is None):
        return None
    else:
        sr = xan_split_match_clause(head(cls))
        if (al_truthy(al_at(sr, 0)) and
            (not al_truthy(al_at(sr, 2))) and
            al_truthy(xan_pat_irrefutable_p(al_at(sr, 1), vmap))):
            return True
        else:
            return xan_untyped_match_has_catchall_p(tail(cls), vmap)

# Run the fail-closed untyped safety whitelist across a sequence of expressions.
def xan_untyped_safety_list(xs, bvars, env, tsigs, vmap, sopmap, fnmap, ctx):
    if (xs is None):
        return cons(True, None)
    else:
        return xan_let_ok((r(xan_untyped_safety_expr(head(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_list(tail(xs), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))

# Audit untyped let/let*/par-let bindings while tracking statically known constant-vector lengths.
def xan_untyped_safety_binds(bs, bvars, out_bvars, env, out_env, seq_p, tsigs, vmap, sopmap, fnmap, ctx):
    if (bs is None):
        return cons(True, cons(out_bvars, out_env))
    else:
        b = head(bs)
        lp = xan_let_lhs_parts(head(b))
        nm = head(lp)
        ty = tail(lp)
        rhs = head(tail(b))
        cur_bv = (out_bvars if al_truthy(seq_p) else bvars)
        cur_env = (out_env if al_truthy(seq_p) else env)
        return xan_let_ok((r(xan_untyped_safety_expr(rhs, cur_bv, cur_env, tsigs, vmap, sopmap, fnmap, ctx)))(), (
            lambda vi:
                (
                    lambda want:
                        (
                            lambda got:
                                (
                                    lambda nbv:
                                        (
                                            lambda nenv:
                                                (
                                                    cons(None, ("Cannot verify typed let binding " + str(nm) + " in untyped " + ctx))
                                                    if (al_truthy(ty) and
                                                        (not (al_eq(want, sym("any")) or
                                                            (al_truthy(want) and al_truthy(got) and al_truthy(xan_kind_compat_p(got, want))))))
                                                    else xan_untyped_safety_binds(tail(bs), bvars, nbv, env, nenv, seq_p, tsigs, vmap, sopmap, fnmap, ctx)
                                                )
                                        )((map_put(out_env, nm, vi) if (not (vi is None)) else map_del(out_env, nm)))
                                )(map_put(out_bvars, nm, True))
                        )((head(vi) if (not (vi is None)) else (sym("str") if stringp(rhs) else (sym("bool") if ((rhs is None) or al_eq(rhs, True)) else (sym("int") if al_truthy(xan_untyped_int_const_expr_p(rhs)) else None)))))
                )((xan_type_kind(ty, None, None, None) if al_truthy(ty) else None))
        )(xan_untyped_const_vec_info(rhs, cur_env)))

# Strict fail-closed safety checker for untyped pure functions, rejecting trapping ops, recursion, and typed-callee calls.
def xan_untyped_safety_expr(expr, bvars, env, tsigs, vmap, sopmap, fnmap, ctx):
    if (numberp(expr) or stringp(expr) or (expr is None) or al_eq(expr, True) or vecp(expr)):
        return cons(True, None)
    elif symbolp(expr):
        if (expr in bvars):
            return cons(True, None)
        elif (expr in vmap):
            return cons(
                None,
                ("Safety error in untyped " + ctx + ": nullary/ADT constructor '" + str(expr) + "' cannot be used bare in expression position")
            )
        else:
            return cons(
                None,
                ("Safety error in untyped " + ctx + ": unbound or unverified symbol '" + str(expr) + "'")
            )
    elif (not pairp(expr)):
        return cons(None, ("Safety error in untyped " + ctx + ": unsupported literal value"))
    elif (not al_truthy(xan_proper_list_p(expr))):
        return cons(None, ("Safety error in untyped " + ctx + ": improper list expression"))
    else:
        hd = head(expr)
        args = tail(expr)
        alen = xan_proper_list_len(args)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
            return cons(True, None)
        elif al_eq(hd, sym("__xan_float")):
            return cons(None, ("Safety error in untyped " + ctx + ": unsupported float literal syntax in Alien"))
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
            return xan_let_ok((br(xan_untyped_safety_binds(head(args), bvars, bvars, env, env, al_eq(hd, sym("let*")), tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_list(tail(args), head(br), tail(br), tsigs, vmap, sopmap, fnmap, ctx))
        elif (al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))):
            raw_vars = head(args)
            prod = head(tail(args))
            body = tail(tail(args))
            return xan_let_ok((bv(xan_parse_bind_specs(raw_vars, (str(hd) + " in " + ctx))))(), (cons(
                None,
                ("Safety error in untyped " + ctx + ": typed " + str(hd) + " binders require type annotations on enclosing function")
            ) if al_truthy(al_at(bv, 2)) else (cons(
                None,
                ("Safety error in untyped " + ctx + ": " + str(hd) + " requires (values ...) producer with matching arity")
            ) if (not (pairp(prod) and
                al_eq(head(prod), sym("values")) and
                al_truthy(xan_proper_list_p(prod)) and
                al_num_eq(xan_proper_list_len(al_at(bv, 0)), xan_proper_list_len(tail(prod))))) else xan_let_ok((pr(xan_untyped_safety_list(tail(prod), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_list(body, xan_mod_bind_syms(al_at(bv, 0), bvars), xan_del_syms(al_at(bv, 0), env), tsigs, vmap, sopmap, fnmap, ctx)))))
        elif (al_eq(hd, sym("if")) and (al_num_eq(alen, 2) or al_num_eq(alen, 3))):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif ((al_eq(hd, sym("progn")) or al_eq(hd, sym("with-arena"))) and (alen >= 1)):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif (al_eq(hd, sym("and")) or al_eq(hd, sym("or"))):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif (al_eq(hd, sym("not")) and al_num_eq(alen, 1)):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif al_eq(hd, sym("cond")):
            return xan_untyped_safety_cond(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif (al_eq(hd, sym("case")) and (alen >= 2)):
            return xan_let_ok((ccr(xan_case_validate_clauses(tail(args), None)))(sr(xan_untyped_safety_expr(head(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))), xan_untyped_safety_case(tail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
        elif (al_eq(hd, sym("match")) and (alen >= 2)):
            if (not al_truthy(xan_untyped_match_has_catchall_p(tail(args), vmap))):
                return cons(
                    None,
                    ("Safety error in untyped " + ctx + ": match requires an unconditional wildcard/variable catch-all clause")
                )
            else:
                return xan_let_ok((sr(xan_untyped_safety_expr(head(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_match(tail(args), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))
        elif (hd in tsigs):
            sig = tsigs.get(hd)
            if ((al_at(sig, 0) is None) and
                (al_at(sig, 3) is None) and
                (al_at(sig, 8) is None) and
                al_num_eq(alen, 0)):
                return cons(True, None)
            else:
                return cons(
                    None,
                    ("Safety error in untyped " + ctx + ": cannot call typed/contracted function '" + str(hd) + "' from untyped function (add type annotations to caller)")
                )
        elif ((al_eq(hd, sym("null")) or
                al_eq(hd, sym("pairp")) or
                al_eq(hd, sym("numberp")) or
                al_eq(hd, sym("stringp")) or
                al_eq(hd, sym("symbolp")) or
                al_eq(hd, sym("vecp")) or
                al_eq(hd, sym("pvecp")) or
                al_eq(hd, sym("mapp")) or
                al_eq(hd, sym("i64-vecp")) or
                al_eq(hd, sym("f64-vecp")) or
                al_eq(hd, sym("f32-vecp")) or
                al_eq(hd, sym("i32-vecp")) or
                al_eq(hd, sym("u8-vecp")) or
                al_eq(hd, sym("str"))) and
            al_num_eq(alen, 1)):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif ((al_eq(hd, sym("equal")) or al_eq(hd, sym("cons"))) and al_num_eq(alen, 2)):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif (al_eq(hd, sym("list")) or al_eq(hd, sym("vec"))):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif (al_eq(hd, sym("map")) and al_num_eq((alen % 2), 0)):
            return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        elif ((al_eq(hd, sym("make-map")) or al_eq(hd, sym("pvec-empty"))) and al_num_eq(alen, 0)):
            return cons(True, None)
        elif (al_eq(hd, sym("f64")) and al_num_eq(alen, 1) and numberp(head(args))):
            return cons(True, None)
        elif (al_eq(hd, sym("fx+")) or
            al_eq(hd, sym("fx-")) or
            al_eq(hd, sym("fx*")) or
            al_eq(hd, sym("fx/")) or
            al_eq(hd, sym("fxmod")) or
            al_eq(hd, sym("fx<")) or
            al_eq(hd, sym("fx<=")) or
            al_eq(hd, sym("fx>")) or
            al_eq(hd, sym("fx>=")) or
            al_eq(hd, sym("fx=")) or
            al_eq(hd, sym("fxand")) or
            al_eq(hd, sym("fxor")) or
            al_eq(hd, sym("fxxor")) or
            al_eq(hd, sym("fxshl")) or
            al_eq(hd, sym("fxshr"))):
            if al_truthy(xan_untyped_fx_const_ok_p(hd, args)):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(
                    None,
                    ("Safety error in untyped " + ctx + ": unprovable fixnum bounds/overflow in (" + str(hd) + " ...)")
                )
        elif (al_eq(hd, sym("+")) or
            al_eq(hd, sym("-")) or
            al_eq(hd, sym("*")) or
            al_eq(hd, sym("/")) or
            al_eq(hd, sym("mod"))):
            if al_truthy(xan_untyped_int_const_expr_p(expr)):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(
                    None,
                    ("Safety error in untyped " + ctx + ": unprovable integer operands/divisor in (" + str(hd) + " ...)")
                )
        elif (al_eq(hd, sym("<")) or
            al_eq(hd, sym("<=")) or
            al_eq(hd, sym(">")) or
            al_eq(hd, sym(">=")) or
            al_eq(hd, sym("="))):
            if (al_num_eq(alen, 2) and al_truthy(xan_untyped_int_const_list_p(args))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(
                    None,
                    ("Safety error in untyped " + ctx + ": unprovable integer comparison in (" + str(hd) + " ...)")
                )
        elif (al_eq(hd, sym("eq")) and al_num_eq(alen, 2)):
            a = nth(0, args)
            b = nth(1, args)
            if ((pairp(a) and al_eq(head(a), sym("quote")) and symbolp(head(tail(a)))) or
                (pairp(b) and al_eq(head(b), sym("quote")) and symbolp(head(tail(b)))) or
                (a is None) or
                (b is None) or
                al_eq(a, True) or
                al_eq(b, True) or
                al_truthy(xan_untyped_is_fx_lit(a)) or
                al_truthy(xan_untyped_is_fx_lit(b))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": eq on potentially heap/bigint values"))
        elif (al_eq(hd, sym("i64-vec-make")) or
            al_eq(hd, sym("i32-vec-make")) or
            al_eq(hd, sym("u8-vec-make")) or
            al_eq(hd, sym("f32-vec-make")) or
            al_eq(hd, sym("f64-vec-make"))):
            vt = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-make")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-make")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-make")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-make")) else sym("f64vec"))))))(hd)
            if (al_num_eq(alen, 2) and
                numberp(nth(0, args)) and
                (nth(0, args) >= 0) and
                (nth(0, args) <= xan_vc_vec_cap_for(vt)) and
                al_truthy(xan_untyped_elem_const_ok_p(vt, nth(1, args)))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable cap/element domain in " + str(hd)))
        elif (al_eq(hd, sym("i64-vec-from-list")) or
            al_eq(hd, sym("i32-vec-from-list")) or
            al_eq(hd, sym("u8-vec-from-list")) or
            al_eq(hd, sym("f32-vec-from-list")) or
            al_eq(hd, sym("f64-vec-from-list"))):
            if (not (xan_untyped_const_vec_info(expr, env) is None)):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable literal list/domain in " + str(hd)))
        elif (al_eq(hd, sym("i64-vec-len")) or
            al_eq(hd, sym("i32-vec-len")) or
            al_eq(hd, sym("u8-vec-len")) or
            al_eq(hd, sym("f32-vec-len")) or
            al_eq(hd, sym("f64-vec-len")) or
            al_eq(hd, sym("i64-vec-sum")) or
            al_eq(hd, sym("i32-vec-sum")) or
            al_eq(hd, sym("u8-vec-sum")) or
            al_eq(hd, sym("f32-vec-sum")) or
            al_eq(hd, sym("f64-vec-sum"))):
            want = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-len")) or al_equal(__xar_k, sym("i64-vec-sum")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-len")) or al_equal(__xar_k, sym("i32-vec-sum")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-len")) or al_equal(__xar_k, sym("u8-vec-sum")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-len")) or al_equal(__xar_k, sym("f32-vec-sum")) else sym("f64vec"))))))(hd)
            vi = (xan_untyped_const_vec_info(nth(0, args), env) if al_num_eq(alen, 1) else None)
            if ((not (vi is None)) and al_eq(head(vi), want)):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable vector type in " + str(hd)))
        elif (al_eq(hd, sym("i64-vec-ref")) or
            al_eq(hd, sym("i32-vec-ref")) or
            al_eq(hd, sym("u8-vec-ref")) or
            al_eq(hd, sym("f32-vec-ref")) or
            al_eq(hd, sym("f64-vec-ref"))):
            want = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-ref")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-ref")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-ref")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-ref")) else sym("f64vec"))))))(hd)
            vi = (xan_untyped_const_vec_info(nth(0, args), env) if al_num_eq(alen, 2) else None)
            idx = (nth(1, args) if al_num_eq(alen, 2) else None)
            if ((not (vi is None)) and
                al_eq(head(vi), want) and
                numberp(idx) and
                (idx >= 0) and
                (idx < tail(vi))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable kind/bounds in " + str(hd)))
        elif (al_eq(hd, sym("i64-vec-set")) or
            al_eq(hd, sym("i32-vec-set")) or
            al_eq(hd, sym("u8-vec-set")) or
            al_eq(hd, sym("f32-vec-set")) or
            al_eq(hd, sym("f64-vec-set"))):
            want = (lambda __xar_k: (sym("i64vec") if al_equal(__xar_k, sym("i64-vec-set")) else (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-set")) else (sym("u8vec") if al_equal(__xar_k, sym("u8-vec-set")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-set")) else sym("f64vec"))))))(hd)
            vi = (xan_untyped_const_vec_info(nth(0, args), env) if al_num_eq(alen, 3) else None)
            idx = (nth(1, args) if al_num_eq(alen, 3) else None)
            val = (nth(2, args) if al_num_eq(alen, 3) else None)
            if ((not (vi is None)) and
                al_eq(head(vi), want) and
                numberp(idx) and
                (idx >= 0) and
                (idx < tail(vi)) and
                al_truthy(xan_untyped_elem_const_ok_p(want, val))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable kind/bounds/domain in " + str(hd)))
        elif (al_eq(hd, sym("i32-vec-add")) or
            al_eq(hd, sym("f32-vec-add")) or
            al_eq(hd, sym("f64-vec-add")) or
            al_eq(hd, sym("i32-vec-dot")) or
            al_eq(hd, sym("f32-vec-dot")) or
            al_eq(hd, sym("f64-vec-dot"))):
            want = (lambda __xar_k: (sym("i32vec") if al_equal(__xar_k, sym("i32-vec-add")) or al_equal(__xar_k, sym("i32-vec-dot")) else (sym("f32vec") if al_equal(__xar_k, sym("f32-vec-add")) or al_equal(__xar_k, sym("f32-vec-dot")) else sym("f64vec"))))(hd)
            v1 = (xan_untyped_const_vec_info(nth(0, args), env) if al_num_eq(alen, 2) else None)
            v2 = (xan_untyped_const_vec_info(nth(1, args), env) if al_num_eq(alen, 2) else None)
            if ((not (v1 is None)) and
                (not (v2 is None)) and
                al_eq(head(v1), want) and
                al_eq(head(v2), want) and
                al_num_eq(tail(v1), tail(v2))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable kind/equal lengths in " + str(hd)))
        elif (al_eq(hd, sym("f32-vec-scale")) or al_eq(hd, sym("f64-vec-scale"))):
            want = (sym("f32vec") if al_eq(hd, sym("f32-vec-scale")) else sym("f64vec"))
            vi = (xan_untyped_const_vec_info(nth(0, args), env) if al_num_eq(alen, 2) else None)
            k = (nth(1, args) if al_num_eq(alen, 2) else None)
            if ((not (vi is None)) and al_eq(head(vi), want) and al_truthy(xan_untyped_f64_lit_p(k))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable kind/float scalar in " + str(hd)))
        elif al_eq(hd, sym("u8-vec-find")):
            vi = (xan_untyped_const_vec_info(nth(0, args), env) if al_num_eq(alen, 3) else None)
            b = (nth(1, args) if al_num_eq(alen, 3) else None)
            s = (nth(2, args) if al_num_eq(alen, 3) else None)
            if ((not (vi is None)) and
                al_eq(head(vi), sym("u8vec")) and
                numberp(b) and
                (b >= 0) and
                (b <= 255) and
                numberp(s) and
                (s >= 0) and
                (s <= tail(vi))):
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
            else:
                return cons(None, ("Safety error in untyped " + ctx + ": unprovable kind/bounds in u8-vec-find"))
        elif al_truthy(xan_is_typed_vec_op_p(hd)):
            return cons(None, ("Safety error in untyped " + ctx + ": unverified typed vector op " + str(hd)))
        elif ((hd in fnmap) and (not (hd in tsigs)) and (not (hd in sopmap)) and (not (hd in vmap))):
            fd = fnmap.get(hd)
            want_n = xan_proper_list_len(al_at(fd, 1))
            if (not al_num_eq(alen, want_n)):
                return cons(None, ("Safety error in untyped " + ctx + ": arity mismatch calling " + str(hd)))
            else:
                return xan_untyped_safety_list(args, bvars, env, tsigs, vmap, sopmap, fnmap, ctx)
        else:
            return cons(
                None,
                ("Safety error in untyped " + ctx + ": unverified or potentially trapping op (" + str(hd) + " ...) requires type annotations")
            )

# Audit all cond clauses under the untyped safety whitelist.
def xan_untyped_safety_cond(cls, bvars, env, tsigs, vmap, sopmap, fnmap, ctx):
    if (cls is None):
        return cons(True, None)
    else:
        return xan_let_ok((r(xan_untyped_safety_list(head(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_cond(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))

# Audit all case branch bodies under the untyped safety whitelist.
def xan_untyped_safety_case(cls, bvars, env, tsigs, vmap, sopmap, fnmap, ctx):
    if (cls is None):
        return cons(True, None)
    else:
        return xan_let_ok((r(xan_untyped_safety_list(tail(head(cls)), bvars, env, tsigs, vmap, sopmap, fnmap, ctx)))(), xan_untyped_safety_case(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))

# Audit match :when guards and bodies under the untyped safety whitelist while tracking shadowed pattern variables.
def xan_untyped_safety_match(cls, bvars, env, tsigs, vmap, sopmap, fnmap, ctx):
    if (cls is None):
        return cons(True, None)
    else:
        sr = xan_split_match_clause(head(cls))
        pvars = xan_pat_var_list(al_at(sr, 1), vmap, None)
        bv1 = xan_mod_bind_syms(pvars, bvars)
        env1 = xan_del_syms(pvars, env)
        return xan_let_ok((gr(
            (
                xan_untyped_safety_expr(al_at(sr, 3), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx)
                if al_truthy(al_at(sr, 2))
                else cons(True, None)
            )
        ))(br(xan_untyped_safety_list(al_at(sr, 4), bv1, env1, tsigs, vmap, sopmap, fnmap, ctx))), xan_untyped_safety_match(tail(cls), bvars, env, tsigs, vmap, sopmap, fnmap, ctx))

# Verify a law / bidi-law / verify-theorem
def xan_vc_verify_law(law_form, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap):
    lnm = nth(1, law_form)
    lvars = nth(2, law_form)
    lhs = nth(3, law_form)
    rhs = nth(4, law_form)
    if al_truthy(xan_k_check_poly_law(lvars, lhs, rhs)):
        return cons(True, cons(1, 1))
    else:
        pkinds = xan_repeat_kind(xan_proper_list_len(lvars), sym("int"), None)
        st0 = xan_st_init()
        pv = xan_vc_alloc_params(lvars, pkinds, 0, st0, {}, None, None, None)
        st1 = al_at(pv, 0)
        env0 = al_at(pv, 1)
        tctx = [tmap, norm_amap, None, {}, {}]
        g0 = [smap, dmap, vmap, fnmap, tsigs, cg, None, al_at(pv, 2), None, None, 0, sopmap, tctx]
        return xan_let_ok((sf(xan_vc_prove_pred([sym("equal"), lhs, rhs], env0, st1, g0, ("law " + str(lnm)))))(), cons(True, cons(al_at(sf, 6), al_at(sf, 7))))

# Build a list repeating a single semantic kind n times (for universally quantified law variables).
def xan_repeat_kind(n, k, acc):
    if (n <= 0):
        return acc
    else:
        return xan_repeat_kind(al_wrap((n - 1)), k, cons(k, acc))

# Return true if any element in a parameter-type list carries an explicit type annotation.
def xan_has_any_nonnull_p(xs):
    if (xs is None):
        return None
    elif (not (head(xs) is None)):
        return True
    else:
        return xan_has_any_nonnull_p(tail(xs))

# Bind a function's explicit type parameters to distinct opaque (tparam . sym) kinds for parametric verification.
def xan_bind_fn_tparams(tps, m):
    if (tps is None):
        return m
    else:
        return xan_bind_fn_tparams(tail(tps), map_put(m, head(tps), cons(sym("tparam"), head(tps))))

# Resolve every parameter type annotation in a typed signature under a type-parameter binding map.
def xan_typed_param_kinds_in(ptypes, smap, dmap, tp_bind, acc):
    if (ptypes is None):
        return cons(True, reverse(acc))
    else:
        k = xan_type_kind(head(ptypes), smap, dmap, tp_bind)
        if (k is None):
            return cons(None, None)
        else:
            return xan_typed_param_kinds_in(tail(ptypes), smap, dmap, tp_bind, cons(k, acc))

# Build typed signatures table for all fully-typed pure defuns (reject partially-typed signatures and pure future types!)
# Build a typed signature vector for a defun; when allow-eff-p is true, also builds signatures for typed !e functions.
def xan_try_build_tsig_core(d, smap, dmap, recursion, allow_eff_p):
    nm = al_at(d, 0)
    pnames = al_at(d, 1)
    ptypes = al_at(d, 2)
    ret_ty = al_at(d, 3)
    cap_mode = al_at(d, 4)
    reqs = al_at(d, 6)
    ens = al_at(d, 7)
    decs = al_at(d, 8)
    fn_tps = al_at(d, 10)
    fn_eps = al_at(d, 11)
    has_c = (
        al_bool((not (reqs is None))) or
        (al_bool((not (ens is None))) or al_bool((not (decs is None))))
    )
    has_t = (
        True
        if (not (ret_ty is None))
        else al_or(
            xan_has_any_nonnull_p(ptypes),
            lambda: (al_bool((not (fn_tps is None))) or al_bool((not (fn_eps is None))))
        )
    )
    if (((not al_truthy(allow_eff_p)) and al_eq(cap_mode, sym("effect"))) or
        (not (al_truthy(has_c) or al_truthy(has_t)))):
        return cons(True, None)
    elif (((not (ret_ty is None)) and al_truthy(xan_type_mentions_future_p(ret_ty, smap, dmap, {}))) or
        al_truthy(xan_type_list_mentions_future_p(ptypes, smap, dmap, {}))):
        return cons(
            None,
            ("Verification error in " + str(nm) + ": future / (future T) is impure concurrency and fails closed in pure verification")
        )
    else:
        tp_bind = (None if (fn_tps is None) else xan_bind_fn_tparams(fn_tps, {}))
        ret_k = (None if (ret_ty is None) else xan_type_kind(ret_ty, smap, dmap, tp_bind))
        pkr = xan_typed_param_kinds_in(ptypes, smap, dmap, tp_bind, None)
        if ((ret_k is None) or (head(pkr) is None)):
            return cons(
                None,
                ("Verification error in " + str(nm) + ": cannot verify contract or partially-typed/unmodeled signature")
            )
        else:
            kind = recursion.get(nm)
            return cons(
                True,
                [
                    pnames,
                    tail(pkr),
                    ret_k,
                    reqs,
                    ens,
                    decs,
                    (al_eq(kind, sym("self")) or al_eq(kind, sym("mutual"))),
                    al_eq(kind, sym("mutual")),
                    fn_tps,
                    ptypes,
                    ret_ty
                ]
            )

# Build a typed signature vector for a pure defun, skipping effectful and untyped functions.
def xan_try_build_tsig(d, smap, dmap, recursion):
    return xan_try_build_tsig_core(d, smap, dmap, recursion, None)

# Build the verified typed-signature table for all fully-typed pure defuns, rejecting partially-typed signatures.
def xan_build_tsigs(defuns, smap, dmap, recursion, tsigs):
    if (defuns is None):
        return cons(True, tsigs)
    else:
        d = head(defuns)
        return xan_let_ok((r(xan_try_build_tsig(d, smap, dmap, recursion)))(), (
            lambda tsigs1:
                xan_build_tsigs(tail(defuns), smap, dmap, recursion, tsigs1)
        )((tsigs if (r is None) else map_put(tsigs, al_at(d, 0), r))))

# Audit all pure defuns for purity, caps, hygiene, typed bind/lambda, and match exhaustiveness (and validate typed bind/lambda in effectful bodies).
def xan_audit_all_defuns(defuns, allowed, effects, dmap, smap, vmap, tmap, norm_amap):
    if (defuns is None):
        return cons(True, None)
    else:
        d = head(defuns)
        nm = al_at(d, 0)
        cap_mode = al_at(d, 4)
        name = str(nm)
        tctx = [tmap, norm_amap, xan_mod_bind_syms(al_at(d, 10), {}), xan_mod_bind_syms(al_at(d, 11), {})]
        if al_eq(cap_mode, sym("effect")):
            return xan_let_ok((_er(xan_audit_eff_expr_list(al_at(d, 9), xan_mod_bind_syms(al_at(d, 1), {}), tctx, name)))(), xan_audit_all_defuns(tail(defuns), allowed, effects, dmap, smap, vmap, tmap, norm_amap))
        else:
            bnd = xan_mod_bind_syms(al_at(d, 1), {})
            reqs = al_at(d, 6)
            ens = al_at(d, 7)
            decs = al_at(d, 8)
            empty = cons(True, None)
            return xan_let_ok((r1(
                (
                    empty
                    if (reqs is None)
                    else xan_audit_expr_list(reqs, bnd, ("requires of " + name), allowed, effects, dmap, smap, vmap, tctx)
                )
            ))(
                r2(
                    (
                        empty
                        if (ens is None)
                        else xan_audit_expr_list(ens, map_put(bnd, sym("result"), True), ("ensures of " + name), allowed, effects, dmap, smap, vmap, tctx)
                    )
                ),
                r3(
                    (
                        empty
                        if (decs is None)
                        else xan_audit_expr_list(decs, bnd, ("decreases of " + name), allowed, effects, dmap, smap, vmap, tctx)
                    )
                ),
                r4(xan_audit_expr_list(al_at(d, 9), bnd, name, allowed, effects, dmap, smap, vmap, tctx))
            ), xan_audit_all_defuns(tail(defuns), allowed, effects, dmap, smap, vmap, tmap, norm_amap))

# Audit all top-level law/bidi-law/verify-theorem forms for duplicate names, purity, and hygiene.
def xan_audit_all_laws(laws, allowed, effects, dmap, smap, vmap, seen, tmap, norm_amap):
    if (laws is None):
        return cons(True, None)
    else:
        f = head(laws)
        name = nth(1, f)
        lnm = str(name)
        bnd = xan_mod_bind_syms(nth(2, f), {})
        tctx = [tmap, norm_amap, {}, {}]
        if (name in seen):
            return cons(None, ("Duplicate law name '" + lnm + "'"))
        else:
            return xan_let_ok((r1(xan_audit_expr(nth(3, f), bnd, ("law " + lnm), allowed, effects, dmap, smap, vmap, tctx)))(r2(xan_audit_expr(nth(4, f), bnd, ("law " + lnm), allowed, effects, dmap, smap, vmap, tctx))), xan_audit_all_laws(tail(laws), allowed, effects, dmap, smap, vmap, map_put(seen, name, True), tmap, norm_amap))

# Verify every pure defun (full certifying VC verification for typed defuns; fail-closed whitelist for untyped).
def xan_verify_all_defuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, norm_amap, specs, vcs, certs):
    if (defuns is None):
        return cons(True, [specs, vcs, certs])
    else:
        d = head(defuns)
        nm = al_at(d, 0)
        cap_mode = al_at(d, 4)
        if al_eq(cap_mode, sym("effect")):
            return xan_verify_all_defuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, norm_amap, specs, vcs, certs)
        elif (nm in tsigs):
            return xan_let_ok((res(xan_vc_verify_typed_defun(d, tsigs.get(nm), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap)))(), xan_verify_all_defuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, recursion, tmap, norm_amap, (al_wrap((specs + 1)) if al_truthy(al_at(res, 0)) else specs), al_wrap((vcs + al_at(res, 1))), al_wrap((certs + al_at(res, 2)))))
        else:
            known = recursion.get(nm)
            outgoing = (cg.get(nm) if (known is None) else None)
            direct_self = member(nm, outgoing)
            next = (
                recursion
                if ((outgoing is None) or al_truthy(direct_self))
                else xan_cg_scan_root(nm, outgoing, cg, recursion)
            )
            kind = (next.get(nm) if (known is None) else known)
            if (al_truthy(direct_self) or al_eq(kind, sym("self")) or al_eq(kind, sym("mutual"))):
                return cons(
                    None,
                    ("Verification error in " + str(nm) + ": recursive untyped pure function is not supported (add type annotations and decreases/ADT measure)")
                )
            else:
                bvars = xan_mod_bind_syms(al_at(d, 1), {})
                return xan_let_ok((sr(xan_untyped_safety_list(al_at(d, 9), bvars, {}, tsigs, vmap, sopmap, fnmap, str(nm))))(), xan_verify_all_defuns(tail(defuns), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, next, tmap, norm_amap, specs, vcs, certs))

# Verify every law, bidi-law, and verify-theorem via kernel polynomial equality or certifying LIA/CC VCs.
def xan_verify_all_laws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, lcnt, vcs, certs):
    if (laws is None):
        return cons(True, [lcnt, vcs, certs])
    else:
        return xan_let_ok((vr(xan_vc_verify_law(head(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap)))(), xan_verify_all_laws(tail(laws), smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, al_wrap((lcnt + 1)), al_wrap((vcs + head(vr))), al_wrap((certs + tail(vr)))))

# Normalize one struct/defstruct form's parenthesized field list `(struct S ((f T) ...))` (as emitted by the
# `newtype` macro) into the flat `(struct S (f T) ...)` shape, mirroring the compiler's field-list reader.
def xan_norm_struct_form(f):
    if (pairp(f) and
        (al_eq(head(f), sym("struct")) or al_eq(head(f), sym("defstruct"))) and
        pairp(tail(f)) and
        pairp(tail(tail(f))) and
        (tail(tail(tail(f))) is None)):
        f0 = head(tail(tail(f)))
        if (pairp(f0) and al_truthy(xan_proper_list_p(f0)) and pairp(head(f0))):
            return cons(head(f), cons(head(tail(f)), f0))
        else:
            return f
    else:
        return f

# Apply xan-norm-struct-form to every top-level form and to every form directly inside a module body.
def xan_norm_struct_forms(forms, acc):
    if (not pairp(forms)):
        return reverse(acc)
    else:
        f = head(forms)
        return xan_norm_struct_forms(tail(forms), cons(
            (
                cons(sym("module"), cons(head(tail(f)), xan_norm_struct_forms(tail(tail(f)), None)))
                if (pairp(f) and
                    al_eq(head(f), sym("module")) and
                    pairp(tail(f)) and
                    al_truthy(xan_proper_list_p(f)))
                else xan_norm_struct_form(f)
            ),
            acc
        ))

# Compiler match semantics: a bare top-level `else` clause head is the non-binding catch-all, so it is rewritten to
# `_` once up front and every later pattern pass treats any remaining `else` as an ordinary binder.
def xan_mnorm_clauses(cls, racc):
    if (cls is None):
        return cons(True, reverse(racc))
    elif (not pairp(cls)):
        return cons(True, xan_rev_append(racc, cls))
    elif (pairp(head(cls)) and
        symbolp(head(head(cls))) and
        (not (head(head(cls)) is None)) and
        al_equal(string_downcase(str(head(head(cls)))), "else")):
        return xan_mnorm_clauses(tail(cls), cons(cons(sym("_"), tail(head(cls))), racc))
    else:
        return xan_mnorm_clauses(tail(cls), cons(head(cls), racc))

# Normalizes the clause heads of one `match`/`recv-match` form.
def xan_mnorm_match_form(e):
    if al_eq(head(e), sym("recv-match")):
        return xan_let_ok((ncls(xan_mnorm_clauses(tail(e), None)))(), cons(True, cons(head(e), ncls)))
    elif pairp(tail(e)):
        return xan_let_ok((ncls(xan_mnorm_clauses(tail(tail(e)), None)))(), cons(True, cons(head(e), cons(head(tail(e)), ncls))))
    else:
        return cons(True, e)

# Explicit-stack rewriter applying `xan-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
# quoted data is left untouched. Returns `(t . expr)`.
def xan_mnorm_eval(e, kstk):
    if ((not pairp(e)) or
        (not al_truthy(xan_proper_list_p(e))) or
        al_eq(head(e), sym("quote")) or
        al_eq(head(e), sym("__xa_vec_lit")) or
        al_eq(head(e), sym("__xan_float")) or
        al_eq(head(e), sym("quasiquote"))):
        return xan_mnorm_cont(cons(True, e), kstk)
    else:
        r = (
            xan_mnorm_match_form(e)
            if (al_eq(head(e), sym("match")) or al_eq(head(e), sym("recv-match")))
            else cons(True, e)
        )
        if (head(r) is None):
            return r
        else:
            return xan_mnorm_eval(head(tail(r)), cons([None, tail(tail(r))], kstk))

# Continuation step of `xan-mnorm-eval` rebuilding normalized lists bottom-up.
def xan_mnorm_cont(res, kstk):
    if (head(res) is None):
        return res
    elif (kstk is None):
        return res
    else:
        fr = head(kstk)
        done = cons(tail(res), al_at(fr, 0))
        todo = al_at(fr, 1)
        if (todo is None):
            return xan_mnorm_cont(cons(True, reverse(done)), tail(kstk))
        else:
            return xan_mnorm_eval(head(todo), cons([done, tail(todo)], tail(kstk)))

# Prepare & audit parsed AST forms -> (cons t (vec smap dmap vmap defuns fnmap laws tsigs cg sopmap recursion tmap norm-amap allowed effects)) | (cons nil err)
def xan_prepare_forms(raw_forms):
    return xan_let_ok((nforms(xan_mnorm_eval(xan_norm_struct_forms(raw_forms, None), None)))(
        flat(xan_flatten_modules(nforms)),
        forms(xan_expand_thread_forms(flat)),
        tav(xan_collect_type_arities(forms, {}, {}, None, {})),
        norm_amap(xan_validate_and_norm_aliases(al_at(tav, 2), al_at(tav, 0), al_at(tav, 1))),
        dv(xan_collect_decls(forms, al_at(tav, 0), norm_amap, {}, None, {}, {}, None, {}, None, {}, {}, {}))
    ), (
        lambda tmap:
            (
                lambda smap:
                    (
                        lambda snames:
                            (
                                lambda dmap:
                                    (
                                        lambda vmap:
                                            (
                                                lambda defuns:
                                                    (
                                                        lambda fnmap:
                                                            (
                                                                lambda laws:
                                                                    (
                                                                        lambda effects:
                                                                            (
                                                                                lambda allowed:
                                                                                    xan_let_ok((_a1(xan_audit_all_defuns(defuns, allowed, effects, dmap, smap, vmap, tmap, norm_amap)))(_a2(xan_audit_all_laws(laws, allowed, effects, dmap, smap, vmap, {}, tmap, norm_amap))), (
                                                                                        lambda cg:
                                                                                            (
                                                                                                lambda recursion:
                                                                                                    xan_let_ok((tsigs(xan_build_tsigs(defuns, smap, dmap, recursion, {})))(), cons(
                                                                                                        True,
                                                                                                        [
                                                                                                            smap,
                                                                                                            dmap,
                                                                                                            vmap,
                                                                                                            defuns,
                                                                                                            fnmap,
                                                                                                            laws,
                                                                                                            tsigs,
                                                                                                            cg,
                                                                                                            xan_build_sopmap(snames, smap, {}),
                                                                                                            recursion,
                                                                                                            tmap,
                                                                                                            norm_amap,
                                                                                                            allowed,
                                                                                                            effects
                                                                                                        ]
                                                                                                    ))
                                                                                            )(xan_cg_scan_typed(defuns, cg, {}))
                                                                                    )(xan_build_cg(defuns, fnmap, {})))
                                                                            )(al_at(dv, 8))
                                                                    )(al_at(dv, 7))
                                                            )(al_at(dv, 6))
                                                    )(al_at(dv, 5))
                                            )(al_at(dv, 4))
                                    )(al_at(dv, 3))
                            )(al_at(dv, 2))
                    )(al_at(dv, 1))
            )(al_at(dv, 0))
    )(al_at(tav, 0)))

# Master Verification Entrypoint for parsed AST forms
# Returns (cons t (vec defun-cnt spec-cnt law-cnt vc-cnt cert-cnt)) | (cons nil err-msg)
def xan_verify_forms(raw_forms):
    return xan_let_ok(p(xan_prepare_forms(raw_forms))(), (
        lambda smap, dmap, vmap, defuns, fnmap, laws, tsigs, cg, sopmap, tmap, norm_amap:
            xan_let_ok((vd(xan_verify_all_defuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, al_at(p, 9), tmap, norm_amap, 0, 0, 0)))(vl(xan_verify_all_laws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, 0, 0, 0))), cons(
                True,
                [
                    xan_proper_list_len(defuns),
                    al_at(vd, 0),
                    al_at(vl, 0),
                    al_wrap((al_at(vd, 1) + al_at(vl, 1))),
                    al_wrap((al_at(vd, 2) + al_at(vl, 2)))
                ]
            ))
    )(al_at(p, 0), al_at(p, 1), al_at(p, 2), al_at(p, 3), al_at(p, 4), al_at(p, 5), al_at(p, 6), al_at(p, 7), al_at(p, 8), al_at(p, 10), al_at(p, 11)))

# Parse an Alien source string with pure try-parse-lisp (failing closed on floats) and run full verification.
def xan_verify_source(src: str) -> XanResPair:
    return xan_let_ok(forms(xan_parse_lisp(src))(), xan_verify_forms(forms))

# Kernel-Certified Optimizer Equivalence Verification (--equiv-orig <orig.aln> --file <opt.aln>)
# Recursively normalize a list of subexpressions from fx ops to exact integer ring ops for equiv polynomial checking.
def xan_strip_fx_poly_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xan_strip_fx_poly_list(tail(xs), cons(xan_strip_fx_poly(head(xs)), acc))

# Strip verified-safe fx+/fx-/fx*/fxshl into exact ring ops (+, -, *) for kernel polynomial equivalence fallback.
def xan_strip_fx_poly(expr):
    if (numberp(expr) or symbolp(expr)):
        return expr
    elif (pairp(expr) and al_truthy(xan_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        if (al_eq(hd, sym("+")) or al_eq(hd, sym("fx+"))):
            return cons(sym("+"), xan_strip_fx_poly_list(args, None))
        elif (al_eq(hd, sym("-")) or al_eq(hd, sym("fx-"))):
            return cons(sym("-"), xan_strip_fx_poly_list(args, None))
        elif (al_eq(hd, sym("*")) or al_eq(hd, sym("fx*"))):
            return cons(sym("*"), xan_strip_fx_poly_list(args, None))
        elif (al_eq(hd, sym("fxshl")) and
            al_num_eq(xan_proper_list_len(args), 2) and
            numberp(nth(1, args)) and
            (nth(1, args) >= 0) and
            (nth(1, args) <= 60)):
            return [sym("*"), xan_strip_fx_poly(nth(0, args)), xan_pow2_loop(nth(1, args), 1)]
        else:
            return expr
    else:
        return expr

# Bind pnames2 into env2 using the exact symbolic (vid . kind) entries allocated for pnames1 in env1.
def xan_vc_bind_alpha_params(pnames1, pnames2, env1, env2):
    if ((pnames1 is None) or (pnames2 is None)):
        return env2
    else:
        return xan_vc_bind_alpha_params(tail(pnames1), tail(pnames2), env1, map_put(env2, head(pnames2), env1.get(head(pnames1))))

# Prove pointwise value equality across matching element/slot lists of (values ...) or (tuple ...) terms.
def xan_vc_prove_val_eq_list(st, ids1, ks1, ids2, ks2, g_eq, smap, dmap, nm, lam_depth):
    if ((ids1 is None) and (ids2 is None)):
        return cons(True, st)
    elif ((ids1 is None) or (ids2 is None) or (ks1 is None) or (ks2 is None)):
        return cons(None, ("Equivalence failed in " + str(nm) + ": compound value arity mismatch"))
    else:
        return xan_let_ok((s1(xan_vc_prove_val_eq(st, head(ids1), head(ks1), head(ids2), head(ks2), g_eq, smap, dmap, nm, None, lam_depth)))(), xan_vc_prove_val_eq_list(s1, tail(ids1), tail(ks1), tail(ids2), tail(ks2), g_eq, smap, dmap, nm, lam_depth))

# Prove certified semantic equality between two symbolic values (ints via LIA/poly, values/tuples componentwise, pure lambdas extensionally, decidable kinds via CC).
def xan_vc_prove_val_eq(st, id1, k1, id2, k2, g_eq, smap, dmap, nm, poly_ok, lam_depth):
    sk1 = xan_unwrap_single_val(xan_strip_utd(k1))
    sk2 = xan_unwrap_single_val(xan_strip_utd(k2))
    if (al_eq(sk1, sym("int")) and al_eq(sk2, sym("int"))):
        eqr = xan_vc_prove_int_eq(st, id1, id2, ("opt equivalence in " + str(nm)))
        if al_truthy(head(eqr)):
            return eqr
        elif al_truthy(poly_ok):
            return cons(True, xan_st_bump_vc(st, 1, 1))
        else:
            return eqr
    elif al_num_eq(id1, id2):
        return cons(True, xan_st_bump_vc(st, 1, 1))
    elif ((al_truthy(xan_values_kind_p(sk1)) and al_truthy(xan_values_kind_p(sk2))) or
        (al_truthy(xan_tuple_kind_p(sk1)) and al_truthy(xan_tuple_kind_p(sk2)))):
        tag = (sym("values") if al_truthy(xan_values_kind_p(sk1)) else sym("tuple"))
        d1 = (al_at(st, 1)).get(id1)
        d2 = (al_at(st, 1)).get(id2)
        if (al_eq(al_at(d1, 0), sym("app")) and
            al_eq(al_at(d1, 1), tag) and
            al_eq(al_at(d2, 0), sym("app")) and
            al_eq(al_at(d2, 1), tag) and
            al_num_eq(xan_proper_list_len(al_at(d1, 2)), xan_proper_list_len(al_at(d2, 2)))):
            return xan_vc_prove_val_eq_list(st, al_at(d1, 2), tail(sk1), al_at(d2, 2), tail(sk2), g_eq, smap, dmap, nm, lam_depth)
        elif al_truthy(xan_kind_decidable_eq_p(sk1, smap, dmap, {})):
            dr = xan_st_check_dead(xan_st_add_tne(st, id1, id2))
            if al_eq(head(dr), sym("dead")):
                return cons(True, xan_st_bump_vc(st, 1, 1))
            elif al_eq(head(dr), sym("kernel-err")):
                return cons(None, tail(dr))
            else:
                return cons(
                    None,
                    ("Equivalence failed in " + str(nm) + ": could not prove optimized value equals original")
                )
        else:
            return cons(None, ("Equivalence failed in " + str(nm) + ": unmodeled float/opaque equivalence"))
    elif (pairp(sk1) and
        al_eq(head(sk1), sym("fn")) and
        pairp(sk2) and
        al_eq(head(sk2), sym("fn")) and
        (lam_depth < 4)):
        d1 = (al_at(st, 1)).get(id1)
        d2 = (al_at(st, 1)).get(id2)
        if (not (al_eq(al_at(d1, 0), sym("var")) and
            (al_len(d1) >= 4) and
            al_eq(al_at(d2, 0), sym("var")) and
            (al_len(d2) >= 4))):
            return cons(None, ("Equivalence failed in " + str(nm) + ": unmodeled opaque function equivalence"))
        else:
            l1 = al_at(d1, 3)
            l2 = al_at(d2, 3)
            pnames1 = al_at(l1, 0)
            pkinds1 = al_at(l1, 1)
            pguards1 = al_at(l1, 2)
            has_ret1 = al_at(l1, 3)
            final_rk1 = al_at(l1, 4)
            body1 = al_at(l1, 5)
            env1 = al_at(l1, 6)
            pnames2 = al_at(l2, 0)
            pkinds2 = al_at(l2, 1)
            pguards2 = al_at(l2, 2)
            has_ret2 = al_at(l2, 3)
            final_rk2 = al_at(l2, 4)
            body2 = al_at(l2, 5)
            env2 = al_at(l2, 6)
            if (not (al_num_eq(xan_proper_list_len(pnames1), xan_proper_list_len(pnames2)) and
                al_equal(pkinds1, pkinds2) and
                al_equal(pguards1, pguards2) and
                al_eq(has_ret1, has_ret2) and
                al_equal(final_rk1, final_rk2))):
                return cons(None, ("Equivalence failed in " + str(nm) + ": lambda signature or guard mismatch"))
            else:
                st_in = xan_st_with_counts(st, 0, 0)
                pv = xan_vc_alloc_params_g(pnames1, pkinds1, pguards1, 0, st_in, env1, None, None, True)
                st_l = al_at(pv, 0)
                lam_env1 = al_at(pv, 1)
                lam_env2 = xan_vc_bind_alpha_params(pnames1, pnames2, lam_env1, env2)
                g_lam = xan_ge_for_lambda(g_eq)
                return xan_let_ok((brs1(xan_vc_eval_progn(body1, lam_env1, st_l, g_lam, final_rk1)))(er(xan_vc_check_equiv_brs1(brs1, body2, lam_env2, g_lam, final_rk1, has_ret1, smap, dmap, ("lambda in " + str(nm)), None, al_wrap((lam_depth + 1)), 0, 0))), cons(True, xan_st_bump_vc(st, al_wrap((head(er) + 1)), al_wrap((tail(er) + 1)))))
    elif al_truthy(xan_kind_decidable_eq_p(sk1, smap, dmap, {})):
        dr = xan_st_check_dead(xan_st_add_tne(st, id1, id2))
        if al_eq(head(dr), sym("dead")):
            return cons(True, xan_st_bump_vc(st, 1, 1))
        elif al_eq(head(dr), sym("kernel-err")):
            return cons(None, tail(dr))
        else:
            return cons(
                None,
                ("Equivalence failed in " + str(nm) + ": could not prove optimized value equals original")
            )
    else:
        return cons(None, ("Equivalence failed in " + str(nm) + ": unmodeled float/opaque equivalence"))

# Verify each optimized exit branch matches an original exit branch's type, fix61 range, and certified value equality.
def xan_vc_check_equiv_brs2(id1, k1, brs2, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, vc_acc, cert_acc):
    if (brs2 is None):
        return cons(True, cons(vc_acc, cert_acc))
    else:
        b2 = head(brs2)
        id2 = al_at(b2, 0)
        k2 = al_at(b2, 1)
        st2 = al_at(b2, 2)
        if (not (al_truthy(xan_kind_guard_compat_p(k2, ret_k, None)) and
            (al_truthy(xan_kind_compat_p(xan_strip_utd(k1), xan_strip_utd(k2))) or
                al_truthy(xan_kind_compat_p(xan_strip_utd(k2), xan_strip_utd(k1)))))):
            return cons(None, ("Equivalence failed in " + str(nm) + ": optimized branch type mismatch"))
        else:
            return xan_let_ok((st2b(xan_vc_check_ret_value(id2, k2, ret_k, ret_guarded_p, st2, ("opt " + str(nm)))))(sf(xan_vc_prove_val_eq(st2b, id1, k1, id2, k2, g_eq, smap, dmap, nm, poly_ok, lam_depth))), xan_vc_check_equiv_brs2(id1, k1, tail(brs2), g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, al_wrap((vc_acc + al_at(sf, 6))), al_wrap((cert_acc + al_at(sf, 7)))))

# For each original exit branch, symbolically run the optimized body in the same path state and prove value equality.
def xan_vc_check_equiv_brs1(brs1, body2, env0, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, vc_acc, cert_acc):
    if (brs1 is None):
        return cons(True, cons(vc_acc, cert_acc))
    else:
        b1 = head(brs1)
        id1 = al_at(b1, 0)
        k1 = al_at(b1, 1)
        st1 = al_at(b1, 2)
        return xan_let_ok((rrng(xan_vc_check_ret_value(id1, k1, ret_k, ret_guarded_p, st1, ("orig " + str(nm)))))(
            br2(xan_vc_eval_progn(body2, env0, rrng, g_eq, ret_k)),
            er(xan_vc_check_equiv_brs2(id1, k1, br2, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, 0, 0))
        ), xan_vc_check_equiv_brs1(tail(brs1), body2, env0, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, lam_depth, al_wrap((vc_acc + head(er))), al_wrap((cert_acc + tail(er)))))

# Prove behavioral equivalence between original and optimized function bodies across every narrowed requires entry pair.
def xan_vc_prove_equiv_on_sts(body1, body2, req_ests, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, vc_acc, cert_acc):
    if (req_ests is None):
        return cons(True, cons(vc_acc, cert_acc))
    else:
        es = head(req_ests)
        env1 = head(es)
        st1 = tail(es)
        return xan_let_ok((br1(xan_vc_eval_progn(body1, env1, st1, g_eq, ret_k)))(er(xan_vc_check_equiv_brs1(br1, body2, env1, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, 0, 0, 0))), xan_vc_prove_equiv_on_sts(body1, body2, tail(req_ests), g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, al_wrap((vc_acc + head(er))), al_wrap((cert_acc + tail(er)))))

# Set up shared symbolic parameters and deterministic uninterpreted callees to prove one rewritten defun equivalent.
def xan_vc_prove_defun_equiv(d1, d2, sig, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap):
    nm = al_at(d1, 0)
    pnames = al_at(sig, 0)
    pkinds = al_at(sig, 1)
    ret_k = al_at(sig, 2)
    ret_guarded_p = al_bool((not al_truthy(xan_values_kind_p(ret_k))))
    reqs = al_at(sig, 3)
    body1 = al_at(d1, 9)
    body2 = al_at(d2, 9)
    fn_tps = al_at(d1, 10)
    fn_eps = al_at(d1, 11)
    poly_ok = (
        (
            (
                (
                    (
                        xan_k_check_poly_law(pnames, xan_strip_fx_poly(head(body1)), xan_strip_fx_poly(head(body2)))
                        if (tail(body2) is None)
                        else None
                    )
                    if pairp(body2)
                    else None
                )
                if (tail(body1) is None)
                else None
            )
            if pairp(body1)
            else None
        )
        if al_eq(ret_k, sym("int"))
        else None
    )
    st0 = xan_st_init()
    pv = xan_vc_alloc_params(pnames, pkinds, 0, st0, {}, None, None, True)
    st1 = al_at(pv, 0)
    env0 = al_at(pv, 1)
    pids = al_at(pv, 2)
    adt_ps = al_at(pv, 3)
    tp_bind = (None if (fn_tps is None) else xan_bind_fn_tparams(fn_tps, {}))
    tctx = [tmap, norm_amap, tp_bind, xan_mod_bind_syms(fn_tps, {}), xan_mod_bind_syms(fn_eps, {})]
    g_ct = [smap, dmap, vmap, fnmap, tsigs, cg, None, pids, None, adt_ps, 0, sopmap, tctx]
    g_eq = [smap, dmap, vmap, fnmap, tsigs, cg, None, pids, None, adt_ps, 4, sopmap, tctx]
    return xan_let_ok((req_ests(xan_vc_assume_preds_ests(reqs, [cons(env0, st1)], g_ct)))(), (
        cons(None, ("Equivalence error in " + str(nm) + ": requires precondition is unsatisfiable"))
        if (req_ests is None)
        else xan_vc_prove_equiv_on_sts(body1, body2, req_ests, g_eq, ret_k, ret_guarded_p, smap, dmap, nm, poly_ok, 0, 0)
    ))

# Verify and prove equivalence for a modified effect-polymorphic (!e) function whose original and optimized bodies are both pure.
def xan_vc_prove_pure_eff_poly_equiv(d1, d2, p1, p2):
    nm = al_at(d1, 0)
    smap = al_at(p1, 0)
    dmap = al_at(p1, 1)
    vmap = al_at(p1, 2)
    fnmap1 = al_at(p1, 4)
    tsigs1 = al_at(p1, 6)
    cg1 = al_at(p1, 7)
    sopmap = al_at(p1, 8)
    rec1 = al_at(p1, 9)
    tmap = al_at(p1, 10)
    norm_amap = al_at(p1, 11)
    allowed1 = al_at(p1, 12)
    effects1 = al_at(p1, 13)
    fnmap2 = al_at(p2, 4)
    tsigs2 = al_at(p2, 6)
    cg2 = al_at(p2, 7)
    tmap2 = al_at(p2, 10)
    norm_amap2 = al_at(p2, 11)
    allowed2 = al_at(p2, 12)
    effects2 = al_at(p2, 13)
    bnd = xan_mod_bind_syms(al_at(d1, 1), {})
    tp_set = xan_mod_bind_syms(al_at(d1, 10), {})
    ep_set = xan_mod_bind_syms(al_at(d1, 11), {})
    tctx = [tmap, norm_amap, tp_set, ep_set]
    tctx2 = [tmap2, norm_amap2, tp_set, ep_set]
    name = str(nm)
    if (al_at(d1, 11) is None):
        return cons(
            None,
            ("Equivalence failed in " + name + ": cannot prove equivalence of modified effectful function")
        )
    else:
        return xan_let_ok((sig(xan_try_build_tsig_core(d1, smap, dmap, rec1, True)))(), (
            cons(
                None,
                ("Equivalence failed in " + name + ": cannot prove equivalence of modified untyped effectful function")
            )
            if (sig is None)
            else xan_let_ok((_a1r(
                (
                    cons(True, None)
                    if (al_at(d1, 6) is None)
                    else xan_audit_expr_list(al_at(d1, 6), bnd, ("requires of " + name), allowed1, effects1, dmap, smap, vmap, tctx)
                )
            ))(
                _a1e(
                    (
                        cons(True, None)
                        if (al_at(d1, 7) is None)
                        else xan_audit_expr_list(al_at(d1, 7), map_put(bnd, sym("result"), True), ("ensures of " + name), allowed1, effects1, dmap, smap, vmap, tctx)
                    )
                ),
                _a1d(
                    (
                        cons(True, None)
                        if (al_at(d1, 8) is None)
                        else xan_audit_expr_list(al_at(d1, 8), bnd, ("decreases of " + name), allowed1, effects1, dmap, smap, vmap, tctx)
                    )
                ),
                _a1b(xan_audit_expr_list(al_at(d1, 9), bnd, name, allowed1, effects1, dmap, smap, vmap, tctx)),
                _a2b(xan_audit_expr_list(al_at(d2, 9), bnd, ("opt " + name), allowed2, effects2, dmap, smap, vmap, tctx2)),
                _v1(xan_vc_verify_typed_defun(d1, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, norm_amap)),
                _v2(xan_vc_verify_typed_defun(d2, sig, smap, dmap, vmap, fnmap2, tsigs2, cg2, sopmap, tmap2, norm_amap2))
            ), xan_vc_prove_defun_equiv(d1, d2, sig, smap, dmap, vmap, fnmap1, tsigs1, cg1, sopmap, tmap, norm_amap))
        ))

# Verify that a function's name, parameters, types, capabilities, and contracts are unchanged by optimization.
def xan_defun_sig_equal_p(d1, d2):
    return (
        al_eq(al_at(d1, 0), al_at(d2, 0)) and
        (
            al_equal(al_at(d1, 1), al_at(d2, 1)) and
            (
                al_equal(al_at(d1, 2), al_at(d2, 2)) and
                (
                    al_equal(al_at(d1, 3), al_at(d2, 3)) and
                    (
                        al_eq(al_at(d1, 4), al_at(d2, 4)) and
                        (
                            al_equal(al_at(d1, 5), al_at(d2, 5)) and
                            (
                                al_equal(al_at(d1, 6), al_at(d2, 6)) and
                                (
                                    al_equal(al_at(d1, 7), al_at(d2, 7)) and
                                    (
                                        al_equal(al_at(d1, 8), al_at(d2, 8)) and
                                        (al_equal(al_at(d1, 10), al_at(d2, 10)) and al_equal(al_at(d1, 11), al_at(d2, 11)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check signature invariance on every defun and prove semantic equivalence for every defun whose body changed.
def xan_verify_opt_equiv_defuns(ds1, ds2, p1, p2, rw_cnt, vc_acc, cert_acc):
    if (ds1 is None):
        return cons(True, [rw_cnt, vc_acc, cert_acc])
    else:
        d1 = head(ds1)
        d2 = head(ds2)
        nm = al_at(d1, 0)
        if (not al_truthy(xan_defun_sig_equal_p(d1, d2))):
            return xan_err_cat("Equivalence failed: signature or contract changed for ", str(nm))
        elif al_equal(al_at(d1, 9), al_at(d2, 9)):
            return xan_verify_opt_equiv_defuns(tail(ds1), tail(ds2), p1, p2, rw_cnt, vc_acc, cert_acc)
        else:
            tsigs1 = al_at(p1, 6)
            tsigs2 = al_at(p2, 6)
            if al_eq(al_at(d1, 4), sym("effect")):
                return xan_let_ok((eqr(xan_vc_prove_pure_eff_poly_equiv(d1, d2, p1, p2)))(), xan_verify_opt_equiv_defuns(tail(ds1), tail(ds2), p1, p2, al_wrap((rw_cnt + 1)), al_wrap((vc_acc + head(eqr))), al_wrap((cert_acc + tail(eqr)))))
            elif (not ((nm in tsigs1) and (nm in tsigs2))):
                return cons(
                    None,
                    ("Equivalence failed in " + str(nm) + ": cannot prove equivalence of modified untyped function")
                )
            else:
                return xan_let_ok((eqr(xan_vc_prove_defun_equiv(d1, d2, tsigs1.get(nm), al_at(p1, 0), al_at(p1, 1), al_at(p1, 2), al_at(p1, 4), tsigs1, al_at(p1, 7), al_at(p1, 8), al_at(p1, 10), al_at(p1, 11))))(), xan_verify_opt_equiv_defuns(tail(ds1), tail(ds2), p1, p2, al_wrap((rw_cnt + 1)), al_wrap((vc_acc + head(eqr))), al_wrap((cert_acc + tail(eqr)))))

# Verify all defuns and laws in a prepared program AST so all callees are proven total and contract-sound.
def xan_verify_prepared_prog(p):
    smap = al_at(p, 0)
    dmap = al_at(p, 1)
    vmap = al_at(p, 2)
    defuns = al_at(p, 3)
    fnmap = al_at(p, 4)
    laws = al_at(p, 5)
    tsigs = al_at(p, 6)
    cg = al_at(p, 7)
    sopmap = al_at(p, 8)
    tmap = al_at(p, 10)
    norm_amap = al_at(p, 11)
    return xan_let_ok((vdr(xan_verify_all_defuns(defuns, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, al_at(p, 9), tmap, norm_amap, 0, 0, 0)))(), xan_verify_all_laws(laws, smap, dmap, vmap, fnmap, tsigs, cg, sopmap, tmap, norm_amap, 0, 0, 0))

# Master --equiv-orig driver: verify both original and optimized programs and certify equivalence of every rewrite.
def xan_verify_opt_equiv(orig_src: str, opt_src: str) -> XanResPair:
    return xan_let_ok(pr1(xan_parse_lisp(orig_src))(
        pr2(xan_parse_lisp(opt_src)),
        p1r(xan_prepare_forms(pr1)),
        p2r(xan_prepare_forms(pr2))
    ), (
        lambda p1:
            (
                lambda p2:
                    (
                        lambda ds1:
                            (
                                lambda ds2:
                                    (cons(None, "Equivalence failed: struct definitions differ between original and optimized") if (not al_equal(al_at(p1, 0), al_at(p2, 0))) else (cons(None, "Equivalence failed: data definitions differ between original and optimized") if (not al_equal(al_at(p1, 1), al_at(p2, 1))) else (cons(None, "Equivalence failed: law definitions differ between original and optimized") if (not al_equal(al_at(p1, 5), al_at(p2, 5))) else (cons(None, "Equivalence failed: type alias definitions differ between original and optimized") if (not (al_equal(al_at(p1, 10), al_at(p2, 10)) and al_equal(al_at(p1, 11), al_at(p2, 11)))) else (cons(None, "Equivalence failed: defun count differs between original and optimized") if (not al_num_eq(xan_proper_list_len(ds1), xan_proper_list_len(ds2))) else xan_let_ok(vp1(xan_verify_prepared_prog(p1))(
                                        vp2(xan_verify_prepared_prog(p2)),
                                        v(xan_verify_opt_equiv_defuns(ds1, ds2, p1, p2, 0, 0, 0))
                                    ), cons(True, [xan_proper_list_len(ds1), al_at(v, 0), al_at(v, 1), al_at(v, 2)])))))))
                            )(al_at(p2, 3))
                    )(al_at(p1, 3))
            )(p2r)
    )(p1r))

# Print a [PASS]/[FAIL] self-test result line and return its boolean outcome.
# !caps: !io
def xan_st_report(name, pass_, detail):
    print((("[PASS] " if al_truthy(pass_) else "[FAIL] ") + name + " -- " + detail))
    return pass_

# Assert that every adversarial source program in a list is rejected by xan-verify-source.
def xan_st_all_rejected(srcs: XanStrList, idx: int) -> XanResPair:
    if (srcs is None):
        return cons(True, idx)
    else:
        r = xan_verify_source(head(srcs))
        if (head(r) is None):
            return xan_st_all_rejected(tail(srcs), al_wrap((idx + 1)))
        else:
            return cons(None, ("case #" + str(idx) + " unexpectedly PASSED: " + head(srcs)))

# Assert that the direct CG candidate shares the kernel's exact arithmetic and indexing.
# local
def xan_st_direct_cg() -> bool:
    big = 1152921504606846976
    h1 = cons(big, [cons(0, 1), cons(1, -2)])
    h2 = cons((1 - big), [cons(0, -1), cons(1, 2)])
    zero_sum = cons((0 - big), tail(h2))
    hyps = [h1, xan_lin_const(0), h2]
    cert = xan_s_quick_cg(hyps)
    return (
        (
            (
                (
                    xan_k_check_refutation([xan_lin_const(big)], None, None, {}, xan_s_quick_cg([xan_lin_const(big)]), 0)
                    if (not al_truthy(xan_k_check_refutation([h1, xan_lin_const(0), zero_sum], None, None, {}, cert, 0)))
                    else None
                )
                if (xan_s_quick_cg([h1, zero_sum]) is None)
                else None
            )
            if al_truthy(xan_k_check_refutation(hyps, None, None, {}, cert, 0))
            else None
        )
        if (not (cert is None))
        else None
    )

# Exercise the solver's compact keys, exact fallback, and first-contradiction bank indexing.
# local
def xan_st_solver_keys() -> bool:
    vmax = xan_fx_max()
    unit = tail(xan_lin_var(vmax))
    nonunit = [cons(0, 1152921504606846976)]
    mixed = [cons(0, -1), cons(1, 1)]
    hyps = [xan_lin_var(0), xan_lin_const(7), xan_lin_const(8)]
    first = xan_s_load_hyps(hyps, 0, {}, None)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xan_st_direct_cg()
                                        if al_truthy(xan_k_check_refutation(hyps, None, None, {}, [sym("cg"), None, head(first)], 0))
                                        else None
                                    )
                                    if al_eq(head(first), 1)
                                    else None
                                )
                                if al_equal(xan_s_cs_opposite_key(xan_s_cs_key(mixed)), [cons(0, 1), cons(1, -1)])
                                else None
                            )
                            if al_equal(xan_s_cs_opposite_key(xan_s_cs_key(nonunit)), [cons(0, -1152921504606846976)])
                            else None
                        )
                        if al_eq(xan_s_cs_key(tail(xan_lin_var_c(0, -1))), -1)
                        else None
                    )
                    if al_eq(xan_s_cs_key(tail(xan_lin_var(0))), 0)
                    else None
                )
                if al_eq(xan_s_cs_opposite_key(xan_fx_min()), vmax)
                else None
            )
            if al_eq(xan_s_cs_opposite_key(vmax), xan_fx_min())
            else None
        )
        if al_eq(xan_s_cs_key(unit), vmax)
        else None
    )

# Test 1: Independent Kernel Forgery Rejection (direct attacks on xan-k-check-*)
# !caps: !io
def xan_st_kernel_forgeries():
    terms0 = map_put(map_put(map_put({}, 0, [sym("var"), "x", sym("int")]), 1, [sym("var"), "y", sym("int")]), 2, [sym("mul"), 0, 1])
    terms1 = map_put(map_put(map_put(map_put(terms0, 3, [sym("var"), "v", sym("i64vec")]), 4, [sym("app"), sym("vlen"), [3], sym("int")]), 5, [sym("app"), cons(sym("vset"), sym("i64vec")), [3, 0, 1], sym("i64vec")]), 6, [sym("app"), cons(sym("vref"), sym("i64vec")), [5, 0], sym("int")])
    h0 = xan_lin_var_c(0, -1)
    h1 = xan_lin_var_c(1, -1)
    h2 = xan_lin_add(xan_lin_var(0), xan_lin_const(-10))
    hyps = [h0, h1, h2]
    a1 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("comb"), [cons(0, -1), cons(2, -1)]]], 3], 0)
    a2 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("comb"), [cons(0, 0)]]], 3], 0)
    a3 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("comb"), [cons(99, 1)]]], 3], 0)
    a4 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("div"), 0, 2]], 3], 0)
    a5 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("div"), 0, 0]], 3], 0)
    a6 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("div"), 0, -1]], 3], 0)
    a7 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), None, 0], 0)
    a8 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("mccormick"), 0, 0, 1]], 3], 0)
    a9 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), [[sym("mul-sq"), 2]], 3], 0)
    a10 = xan_k_check_refutation(hyps, None, None, terms1, [sym("split"), xan_lin_var(3), 0, [sym("cg"), None, 0], [sym("cg"), None, 0]], 0)
    a11 = xan_k_check_refutation(hyps, [cons(0, 1)], None, terms1, [sym("teq-contra"), 0, 1, [sym("hyp")]], 0)
    a12 = xan_k_check_teq(hyps, None, terms1, [sym("vec-ref-set-same"), [sym("refl"), 0], 4, [sym("cg"), None, 0], [sym("cg"), None, 0]], 6, 1, 0)
    a13 = xan_k_check_poly_law([sym("x"), sym("y")], [sym("+"), [sym("*"), sym("x"), sym("y")], 1], [sym("+"), [sym("*"), sym("x"), sym("y")], 2])
    a14 = xan_k_check_poly_law([True], True, True)
    a15 = xan_k_check_poly_law([sym("x"), sym("x")], sym("x"), sym("x"))
    a16 = xan_k_check_poly_law([sym("x")], [sym("let"), [[sym("+"), 99]], [sym("+"), 1, 2]], 3)
    a17 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), None, 100000000000000000000], 0)
    a18 = xan_k_check_refutation(hyps, None, None, terms1, [sym("cg"), cons([sym("div"), 0, 2], 99), 0], 0)
    terms2 = map_put(map_put(map_put(map_put(terms1, 7, [sym("var"), "f", sym("float")]), 8, [sym("var"), "fv", sym("f32vec")]), 9, [sym("app"), cons(sym("vset"), sym("f32vec")), [8, 0, 7], sym("f32vec")]), 10, [sym("app"), cons(sym("vref"), sym("f32vec")), [9, 0], sym("float")])
    a19 = xan_k_check_teq(hyps, None, terms2, [sym("eq-from-lin"), [sym("cg"), None, 0], [sym("cg"), None, 0]], 0, 7, 0)
    a20 = xan_k_check_teq(hyps, None, terms2, [
        sym("vec-ref-set-same"),
        [sym("refl"), 0],
        4,
        [sym("cg"), [[sym("comb"), [cons(0, 1)]]], 3],
        [sym("cg"), [[sym("comb"), [cons(0, 1)]]], 3]
    ], 10, 7, 0)
    a21 = xan_k_check_refutation(None, None, [cons(0, 1)], terms1, [sym("teq-contra"), 100000000000000000000, 1, [sym("refl"), 1]], 0)
    a22 = al_bool((not al_num_eq(xan_lin_coeff([cons(0, 1)], 100000000000000000000), 0)))
    a23 = al_bool((xan_lin_merge_coeffs([cons(0, 1)], [cons(100000000000000000000, 1)], None) is None))
    h_odd1 = xan_lin_add(xan_lin_var_c(0, 2), xan_lin_const(-1))
    h_odd2 = xan_lin_add(xan_lin_var_c(0, -2), xan_lin_const(1))
    valid_cg = xan_k_check_refutation([h_odd1, h_odd2], None, None, terms1, [sym("cg"), [[sym("div"), 0, 2], [sym("div"), 1, 2], [sym("comb"), [cons(2, 1), cons(3, 1)]]], 4], 0)
    valid_d3 = xan_k_check_poly_law([sym("x"), sym("y")], [sym("*"), sym("y"), [sym("+"), sym("x"), [sym("*"), sym("x"), sym("x")]]], [sym("*"), [sym("+"), sym("x"), [sym("*"), sym("x"), sym("x")]], sym("y")])
    all_rej = (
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
                                                                                                ((xan_st_solver_keys() if al_truthy(valid_d3) else None) if al_truthy(valid_cg) else None)
                                                                                                if (a23 is None)
                                                                                                else None
                                                                                            )
                                                                                            if (a22 is None)
                                                                                            else None
                                                                                        )
                                                                                        if (a21 is None)
                                                                                        else None
                                                                                    )
                                                                                    if (a20 is None)
                                                                                    else None
                                                                                )
                                                                                if (a19 is None)
                                                                                else None
                                                                            )
                                                                            if (a18 is None)
                                                                            else None
                                                                        )
                                                                        if (a17 is None)
                                                                        else None
                                                                    )
                                                                    if (a16 is None)
                                                                    else None
                                                                )
                                                                if (a15 is None)
                                                                else None
                                                            )
                                                            if (a14 is None)
                                                            else None
                                                        )
                                                        if (a13 is None)
                                                        else None
                                                    )
                                                    if (a12 is None)
                                                    else None
                                                )
                                                if (a11 is None)
                                                else None
                                            )
                                            if (a10 is None)
                                            else None
                                        )
                                        if (a9 is None)
                                        else None
                                    )
                                    if (a8 is None)
                                    else None
                                )
                                if (a7 is None)
                                else None
                            )
                            if (a6 is None)
                            else None
                        )
                        if (a5 is None)
                        else None
                    )
                    if (a4 is None)
                    else None
                )
                if (a3 is None)
                else None
            )
            if (a2 is None)
            else None
        )
        if (a1 is None)
        else None
    )
    return xan_st_report("kernel-forgeries-rejected", all_rej, (
        "rejected=23/23 valid_cg=t valid_deg3=t"
        if al_truthy(all_rej)
        else "a forged certificate was accepted or valid proof failed"
    ))

# Test 2: Contracts (clamp, abs, max2, half-nonneg, plet, vectors, lists, fdiv-neg, fxshl)
# !caps: !io
def xan_st_contracts():
    src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def abs-val ((x i64)) -> i64\n" + "  (requires (> x -1152921504606846976))\n" + "  (ensures (>= result 0))\n" + "  (if (< x 0) (- 0 x) x))\n" + "(def max2 ((a i64) (b i64)) -> i64\n" + "  (ensures (and (>= result a) (>= result b)))\n" + "  (if (>= a b) a b))\n" + "(def half-nonneg ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (ensures (>= result 0))\n" + "  (/ n 2))\n" + "(def div-neg-const () -> i64\n" + "  (ensures (and (= result -4) (= (mod 7 -2) -1)))\n" + "  (/ 7 -2))\n" + "(def plet-contract ((x i64)) -> i64\n" + "  (requires (< x 1152921504606846975))\n" + "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n" + "  (let ((x 1) (y x)) (+ x y)))\n" + "(def sum-empty ((v i64-vec)) -> i64\n" + "  (requires (= (i64-vec-len v) 0))\n" + "  (ensures (= result 0))\n" + "  (i64-vec-sum v))\n" + "(def u8-sum-ok ((v u8-vec)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (u8-vec-sum v))\n" + "(def fxshl-ok ((x i64)) -> i64\n" + "  (requires (and (>= x -1000) (<= x 1000)))\n" + "  (ensures (= result (* x 4)))\n" + "  (fxshl x 2))\n" + "(def make-len ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 33554432)))\n" + "  (ensures (= result n))\n" + "  (i64-vec-len (i64-vec-make n 7)))\n" + "(def wide-vec-len () -> i64\n" + "  (ensures (= result 1))\n" + "  (i64-vec-len (i64-vec-set (i64-vec-make 1 9223372036854775807) 0 -9223372036854775808)))\n" + "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n" + "  (requires (and (>= i 0) (< i (i64-vec-len v)) (>= x -1000) (<= x 1000)))\n" + "  (ensures (= result (i64-vec-len v)))\n" + "  (i64-vec-len (i64-vec-set v i x)))\n" + "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n" + "  (requires (and (> (i64-vec-len v) 0) (>= x -1000) (<= x 1000)))\n" + "  (ensures (= result x))\n" + "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n" + "(def list-nonneg ((xs (list i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (length xs))\n" + "(def list-empty-len ((xs (list i64))) -> i64\n" + "  (requires (null xs))\n" + "  (ensures (= result 0))\n" + "  (len xs))\n" + "(def safe-div-mod ((a i64) (d i64)) -> i64\n" + "  (requires (> d 0))\n" + "  (ensures (and (>= result 0) (< result d)))\n" + "  (mod a d))\n" + "(def thread-arith ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (<= x 1000)))\n" + "  (ensures (= result (+ (* x 2) 2)))\n" + "  (->> x (+ 1) (* 2)))\n" + "(def thread-hygiene ((__th_1 i64)) -> i64\n" + "  (requires (and (>= __th_1 0) (<= __th_1 1000)))\n" + "  (ensures (= result (+ __th_1 3)))\n" + "  (->> __th_1 (+ 1) (+ 2)))\n" + "(def thread-inline-ref ((x i64 (and (->> x (<= 0)) (<= x 1000)))) -> (i64 (->> result (<= 2)))\n" + "  (->> x (+ 2)))\n" + "(def vec-lit-let () -> i64 (ensures (= result 1)) (let ((v #(1 2))) 1))\n" + "(def vec-lit-len () -> i64 (ensures (= result 2)) (len #(1 2)))\n" + "(def vec-lit-form-len () -> i64 (ensures (= result 2)) (len (__xa_vec_lit 1 \"a\")))\n" + "(def vec-lit-empty-len () -> i64 (ensures (= result 0)) (length #()))\n")
    r = xan_verify_source(src)
    return xan_st_report("contracts-lia-vec-div", head(r), (
        (
            lambda v:
                ("defuns=" + str(al_at(v, 0)) + " specs=" + str(al_at(v, 1)) + " vcs=" + str(al_at(v, 3)) + " kernel_certs=" + str(al_at(v, 4)))
        )(tail(r))
        if al_truthy(head(r))
        else tail(r)
    ))

# Test 3: ADTs, Structural Induction, Recursive Decreases, Non-Linear McCormick & Lex Decreases
# !caps: !io
def xan_st_rec_adt():
    src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (ensures (and (>= result -1000000) (<= result 1000000)))\n" + "  (match e\n" + "    ((Lit n) (if (< n -1000000) -1000000 (if (> n 1000000) 1000000 n)))\n" + "    ((Add a b) (let ((s (+ (eval-expr a) (eval-expr b))))\n" + "                 (if (< s -1000000) -1000000 (if (> s 1000000) 1000000 s))))))\n" + "(def size-expr ((e Expr)) -> i64\n" + "  (ensures (and (>= result 1) (<= result 1000000)))\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b)))))\n" + "                 (if (> s 1000000) 1000000 s)))))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e ((Lit _) 1) (t 0)))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e ((Add _ _) 1) (else 0)))\n" + "(def sum-to ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 1000000)))\n" + "  (decreases n)\n" + "  (ensures (and (>= result 0) (<= result (* n 1000000))))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def double-down ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 1000000000)))\n" + "  (decreases n)\n" + "  (ensures (= result (* 2 n)))\n" + "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n" + "(def fact ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 20)))\n" + "  (decreases n)\n" + "  (ensures (and (>= result 1) (<= result 1000000000)))\n" + "  (if (<= n 0) 1 (let ((p (* n (fact (- n 1))))) (if (> p 1000000000) 1000000000 p))))\n" + "(def lex-down ((m i64) (n i64)) -> i64\n" + "  (requires (and (>= m 0) (>= n 0)))\n" + "  (decreases m n)\n" + "  (ensures (>= result 0))\n" + "  (if (= m 0)\n" + "    (if (= n 0) 0 (lex-down 0 (- n 1)))\n" + "    (if (= n 0) (lex-down (- m 1) 5) (lex-down m (- n 1)))))\n" + "(def sq-nonneg ((x i64)) -> i64\n" + "  (requires (and (>= x -100000000) (<= x 100000000)))\n" + "  (ensures (>= result 0))\n" + "  (* x x))\n" + "(data Nat (Z) (S (n Nat)))\n" + "(def nat-lex ((a Nat) (b Nat)) -> i64\n" + "  (ensures (and (>= result 0) (<= result 1000000)))\n" + "  (match a\n" + "    (Z (match b (Z 0) ((S b1) (let ((r (+ 1 (nat-lex (Z) b1)))) (if (> r 1000000) 1000000 r)))))\n" + "    ((S a1) (let ((r (+ 1 (nat-lex a1 (S b))))) (if (> r 1000000) 1000000 r)))))\n" + "(def nl-rsum14 ((v1 i64) (v2 i64) (v3 i64) (v4 i64) (v5 i64) (v6 i64) (v7 i64)\n" + "                (v8 i64) (v9 i64) (v10 i64) (v11 i64) (v12 i64) (v13 i64) (v14 i64)) -> i64\n" + "  (requires (and (>= v1 0) (>= v2 0) (>= v3 0) (>= v4 0) (>= v5 0) (>= v6 0) (>= v7 0)\n" + "                 (>= v8 0) (>= v9 0) (>= v10 0) (>= v11 0) (>= v12 0) (>= v13 0) (>= v14 0)\n" + "                 (<= (+ v1 (+ v2 (+ v3 (+ v4 (+ v5 (+ v6 (+ v7 (+ v8 (+ v9 (+ v10 (+ v11 (+ v12 (+ v13 v14))))))))))))) 5)))\n" + "  (ensures (<= (* v1 v2) 25))\n" + "  (* v1 v2))\n")
    r = xan_verify_source(src)
    bad_recs = [
        "(def buggy-rec ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))",
        "(def no-dec ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (no-dec (- n 1))))",
        "(def bad-lex ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (>= result 0)) (if (= m 0) 0 (bad-lex m (+ n 1))))",
        "(def mut-a ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-b (- n 1)))) (def mut-b ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-a (- n 1))))",
        "(def mut-nc-a ((n i64)) -> i64 (mut-nc-b n)) (def mut-nc-b ((n i64)) -> i64 (mut-nc-a n))",
        "(data PN (PZ) (PS (n PN))) (def ping-pong ((a PN) (b PN)) -> i64 (ensures (= result 0)) (match a ((PS a1) (ping-pong a1 (PS b))) (PZ (match b ((PS b1) (ping-pong (PS a) b1)) (PZ 0)))))",
        "(def lex-leak ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (= result 999)) (if (= m 0) 999 (progn (lex-leak (- m 1) 5) 0)))",
        "(def self-req ((n i64)) -> i64 (requires (= (self-req n) 999)) (decreases n) (ensures (= result 999)) (if (= n 0) 0 (self-req (- n 1))))",
        "(def self-ens ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (and (>= result 0) (= (self-ens n) result))) (if (= n 0) 0 (self-ens (- n 1))))",
        "(def recf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (recf (- n 1)))) (law recf (n) (recf n) 0)"
    ]
    br = xan_st_all_rejected(bad_recs, 0)
    ok = (head(br) if al_truthy(head(r)) else None)
    return xan_st_report("adt-rec-decreases-nonlinear", ok, ((
        lambda v:
            ("specs=" + str(al_at(v, 1)) + " vcs=" + str(al_at(v, 3)) + " kernel_certs=" + str(al_at(v, 4)) + " bad_rec_rejected=" + str(tail(br)))
    )(tail(r)) if al_truthy(ok) else (tail(r) if (head(r) is None) else tail(br))))

# A diamond into a singleton recursive component must keep its callers
# acyclic. A cycle closed through a contract must still be rejected.
# !caps: !io
def xan_st_call_graph():
    diamond = xan_verify_source(("(def entry ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (if (= n 0) (left n) (right n)))\n" + "(def right ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n" + "(def left ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n" + "(def leaf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (= result 0)) (if (= n 0) 0 (leaf (- n 1))))"))
    mutual = xan_verify_source(("(def entry ((n i64)) -> i64 (requires (= (middle n) n)) n)\n" + "(def leaf ((n i64)) -> i64 (entry n))\n" + "(def middle ((n i64)) -> i64 (leaf n))"))
    self = xan_verify_source("(def entry ((n i64)) -> i64 (decreases n) (ensures (= (entry n) result)) n)")
    untyped = xan_verify_source("(def first (n) (second n)) (def second (n) (first n))")
    direct = xan_verify_source("(def direct (n) (progn (next n) (direct n))) (def next (n) (leaf n)) (def leaf (n) n)")
    ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xan_str_contains_p(tail(direct), "in direct: recursive untyped pure function")
                                        if (not al_truthy(head(direct)))
                                        else None
                                    )
                                    if al_truthy(xan_str_contains_p(tail(untyped), "in first: recursive untyped pure function"))
                                    else None
                                )
                                if (not al_truthy(head(untyped)))
                                else None
                            )
                            if al_truthy(xan_str_contains_p(tail(self), "inside requires/ensures/decreases"))
                            else None
                        )
                        if (not al_truthy(head(self)))
                        else None
                    )
                    if al_truthy(xan_str_contains_p(tail(mutual), "in entry: mutually recursive typed function"))
                    else None
                )
                if (not al_truthy(head(mutual)))
                else None
            )
            if al_equal(tail(diamond), [4, 4, 0, 45, 32])
            else None
        )
        if al_truthy(head(diamond))
        else None
    )
    return xan_st_report("call-graph-recursion", ok, (
        "diamond certified and typed contract cycles and untyped cycles rejected"
        if al_truthy(ok)
        else ("diamond=" + str(diamond) + " mutual=" + str(mutual) + " self=" + str(self) + " untyped=" + str(untyped) + " direct=" + str(direct))
    ))

# Test 4: Modules, Generics, Inline Refinements, Laws, Guards, Or-Pats, Hygiene
# !caps: !io
def xan_st_modules_laws_parity():
    src = ("(module math\n" + "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n" + "  (struct (Box a) (val a))\n" + "  (def add-pos ((a i64 (and (> a 0) (< a 1000000000))) (b i64 (and (> b 0) (< b 1000000000)))) -> (i64 (> result 0))\n" + "    (+ a b))\n" + "  (def box-id ((b (Box i64))) -> (Box i64)\n" + "    (make-Box (Box-val b)))\n" + "  (law add-zero (x) (+ x 0) x)\n" + "  (law factor-dist (a b c) (+ (* a b) (* a c)) (* a (+ b c)))\n" + "  (law sq-expand (x) (* (+ x 1) (+ x 1)) (+ (* x x) (+ (* 2 x) 1)))\n" + "  (law deg3-comm (x y) (* y (+ x (* x x))) (* (+ x (* x x)) y))\n" + "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n" + "(module other (verify-theorem add-zero (x) (+ x 0) x))\n" + "(module a__b\n" + "  (export SBox make-SBox SBox-x mk-sbox OptD NoneD SomeD optd-or Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v)\n" + "  (struct SBox (x i64))\n" + "  (struct Sdu__t (v i64))\n" + "  (data OptD (NoneD) (SomeD (v i64)))\n" + "  (data Ddu (x__y (v i64)) (zdu))\n" + "  (def mk-sbox ((v i64 (> v 0))) -> (SBox (> (SBox-x result) 0)) (make-SBox v))\n" + "  (def optd-or ((o OptD) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" + "    (match o (NoneD d) ((SomeD n) (if (> n 0) n 0)))))\n" + "(import a__b :only (OptD NoneD SomeD Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v))\n" + "(def use-optd ((o OptD)) -> (i64 (>= result 0))\n" + "  (match o (NoneD 0) ((SomeD n) (if (> n -1152921504606846976) (if (>= n 0) n (- 0 n)) 0))))\n" + "(def use-dunder-var ((d Ddu)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (match d ((x__y v) (if (>= v 0) v 0)) (zdu 0)))\n" + "(def use-dunder-st ((v i64 (> v 0))) -> (Sdu__t (> (Sdu__t-v result) 0)) (make-Sdu__t v))\n" + "(module m_\n" + "  (export Ts make-Ts Ts-x)\n" + "  (struct Ts (x i64)))\n" + "(import m_ :only (Ts make-Ts Ts-x))\n" + "(def use-m-us ((v i64 (> v 0))) -> (Ts (> (Ts-x result) 0)) (make-Ts v))\n" + "(def list-cons-ok () -> (list i64)\n" + "  (ensures (= (len result) 2))\n" + "  (cons 1 (cons 2 nil)))\n" + "(module app\n" + "  (import math :as m :only (add-pos))\n" + "  (export bumped bumped-th)\n" + "  (def inc1 ((x i64 (and (>= x 0) (< x 999999999)))) -> (i64 (>= result 1)) (+ x 1))\n" + "  (def bumped ((x i64 (and (> x 0) (< x 999999999)))) -> (i64 (>= result 2))\n" + "    (m/add-pos x 1))\n" + "  (def bumped-th ((x i64 (and (> x 0) (< x 999999998)))) -> (i64 (>= result 3))\n" + "    (->> x inc1 (m/add-pos 1))))\n" + "(law thread-law (x) (->> x (+ 1) (* 2)) (+ (* 2 x) 2))\n" + "(import math)\n" + "(import app :only (bumped))\n" + "(def io-logger ((msg str)) -> i64 (!io !fs-ro) (print msg) 0)\n" + "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" + "  (match o (None d) ((Some n) :when (> n 0) n) ((Some _) 0)))\n" + "(def score-result ((opt (Option (Result i64 str)))) -> (i64 (>= result 0))\n" + "  (match opt\n" + "    (None 0)\n" + "    ((Some (Ok n)) :when (and (> n 10) (< n 1000000)) (* n 2))\n" + "    ((Some (Ok n)) :when (> n 0) n)\n" + "    ((Some (Ok _)) 0)\n" + "    ((Some (Err _msg)) 0)))\n" + "(def nested-res ((flag bool) (x i64)) -> (Option (Result i64 str))\n" + "  (if flag (Some (Ok x)) (None)))\n" + "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n" + "  (match x (v :when (and (> v 10) (< v 1000000)) (* v 2)) (v :when (> v 0) v) (_ 0)))\n" + "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n" + "  (match x ((or 1 2) :when (> x 0) (+ x 10)) (_ 1)))\n" + "(def caller-bumped ((n i64 (and (> n 0) (< n 999999999)))) -> (i64 (>= result 2)) (bumped n))\n" + "(struct Point (x i64) (y i64))\n" + "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0)) (make-Point x 0))\n" + "(def raw-i64-ok () -> Point (make-Point (+ 1152921504606846975 10) 0))\n" + "(def req-only ((x i64 (> x 0))) -> i64 x)\n" + "(def list-ne ((xs list)) -> (list (not (null result))) (requires (not (null xs))) xs)\n" + "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n" + "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n" + "  (ensures (= result (i32-vec-len a)))\n" + "  (i32-vec-len (i32-vec-add a b)))\n" + "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n" + "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n" + "  (ensures (and (>= result -1) (< result (u8-vec-len v))))\n" + "  (u8-vec-find v 65 s))\n" + "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n" + "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n" + "  (ensures (= result (f32-vec-len a)))\n" + "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n" + "(def req-pos ((x i64)) -> i64 (requires (and (> x 0) (< x 1000000000))) (ensures (>= result 2)) (+ x 1))\n" + "(def use-req-let ((a i64) (b i64)) -> i64\n" + "  (requires (and (> a 0) (< a 1000000000) (> b 0) (< b 1000000000))) (ensures (>= result 4))\n" + "  (let ((p (req-pos a)) (q (req-pos b))) (+ p q)))\n" + "(def use-req-contract ((a i64)) -> i64\n" + "  (ensures (= result (if (and (> a 0) (< a 1000000000)) (req-pos a) 1)))\n" + "  (if (and (> a 0) (< a 1000000000)) (req-pos a) 1))\n" + "(def res-inc ((result i64)) -> i64 (requires (and (>= result 0) (< result 1000000000))) (ensures (>= result 1)) (+ result 1))\n" + "(def cond-else ((else bool)) -> i64 (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n" + "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n" + "(def hy-local ((x-y i64)) -> i64 (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n" + "(def hy-contract ((a-b i64)) -> i64 (ensures (let ((a_b 16)) (= result a-b))) a-b)\n" + "(def match-or ((x i64)) -> i64 (ensures (or (= result 10) (= result 0))) (match x ((or 1 2) 10) (_ 0)))\n" + "(def mb ((x i64)) -> i64 (ensures (>= result 0)) (match (< x 1) (nil 0) (t 1)))\n" + "(def bool-truthy-ok ((b bool)) -> i64 (ensures (or (= result 0) (= result 1))) (if b 1 0))\n" + "(def bool-ret-ok ((x i64)) -> bool (ensures (or (eq result t) (eq result nil))) (< x 1))\n")
    r = xan_verify_source(src)
    return xan_st_report("modules-generics-laws-parity", head(r), (
        (
            lambda v:
                ("defuns=" + str(al_at(v, 0)) + " specs=" + str(al_at(v, 1)) + " laws=" + str(al_at(v, 2)) + " vcs=" + str(al_at(v, 3)) + " kernel_certs=" + str(al_at(v, 4)))
        )(tail(r))
        if al_truthy(head(r))
        else tail(r)
    ))

# Test 5: Pure Integer Gaps (CG cuts + Branch-and-Bound) & SAT Non-False-Pass
# !caps: !io
def xan_st_int_gaps():
    ok_src = ("(def odd-eq-even ((x i64)) -> i64\n" + "  (ensures (= result 0))\n" + "  (if (= (* 2 x) 1) (/ 1 0) 0))\n" + "(def diamond-gap ((x i64) (y i64)) -> i64\n" + "  (ensures (= result 0))\n" + "  (if (and (= (+ x y) 1) (= (- x y) 0)) 999 0))\n" + "(def squeeze-int ((x i64)) -> i64\n" + "  (requires (and (>= (* 2 x) 3) (<= (* 2 x) 4)))\n" + "  (ensures (= result 2))\n" + "  x)\n")
    bad_sat = [
        "(def sat-bad ((x i64) (y i64)) -> i64 (requires (and (= (+ (* 2 x) (* 3 y)) 5) (>= x 1) (>= y 1))) (ensures (= result 999)) 0)",
        "(def false-clamp ((x i64) (lo i64) (hi i64)) -> i64 (ensures (and (>= result lo) (<= result hi))) (if (< x lo) lo (if (> x hi) hi x)))",
        "(def false-law-test ((x i64)) -> i64 x) (law bad-add (x) (+ x 1) (+ x 2))",
        "(law bad-dist (a b c) (* a (+ b c)) (+ (* a b) c))",
        "(def vacuous-req ((x i64)) -> i64 (requires (and (> x 0) (< x 0))) (ensures (= result 999)) (/ 1 0))",
        "(def vacuous-gap ((x i64)) -> i64 (requires (= (* 2 x) 1)) (ensures (= result 999)) 0)"
    ]
    r1 = xan_verify_source(ok_src)
    r2 = xan_st_all_rejected(bad_sat, 0)
    pass_ = (head(r2) if al_truthy(head(r1)) else None)
    return xan_st_report("integer-cg-bnb-and-sat", pass_, (("int_gap_specs=" + str(al_at(tail(r1), 1)) + " sat_rejected=" + str(tail(r2))) if al_truthy(pass_) else (tail(r1) if (head(r1) is None) else tail(r2))))

# Test 6: Hardening Fail-Closed Suite (60+ adversarial rejection cases matching xa_lean)
# !caps: !io
def xan_st_hardening():
    reject_srcs = [
        "(defun bad-ens (x) (ensures (= result x)) x)",
        "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
        "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
        "(def bad-req-untyped (x) (requires (> x 0)) x)",
        "(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))",
        "(def mod0 ((x i64)) -> i64 (mod x 0))",
        "(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))",
        "(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))",
        "(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))",
        "(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))",
        "(def bad-compare ((s str)) -> str (ensures (= result s)) s)",
        "(def bad-order ((s str)) -> str (requires (<= s s)) s)",
        "(def bad-measure ((s str)) -> str (decreases s) s)",
        "(data bad-data (cons (a i64) (b i64)))",
        "(def bad-truth (t) t)",
        "(def bad-default () (cond (else 0)))",
        "(def + ((x i64) (y i64)) -> i64 x)",
        "(def local-call (+ x) (+ x 1))",
        "(def local-let (x) (let ((+ x)) (+ x 1)))",
        "(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))",
        "(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))",
        "(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))",
        "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
        "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
        "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
        "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
        "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
        "(def fx-overflow ((x i64)) -> i64 (requires (= x 1152921504606846975)) (ensures (> result 0)) (fx+ x 1))",
        "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
        "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
        "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
        "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
        "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
        "(def bad-iv-ret ((v i64-vec)) -> i64 (requires (> (i64-vec-len v) 0)) (i64-vec-ref v 0))",
        "(def bad-iv-sum ((v i64-vec)) -> i64 (requires (= (i64-vec-len v) 1)) (i64-vec-sum v))",
        "(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))",
        "(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))",
        "(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))",
        "(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))",
        "(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))",
        "(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))",
        "(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))",
        "(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))",
        "(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))",
        "(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))",
        "(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))",
        "(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))",
        "(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))",
        "(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))",
        "(def bad-bool-eq-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
        "(def bad-bool-eq-t ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
        "(def bad-bool-eq-t2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-eq-g ((x bool)) -> i64 (bad-bool-eq-t2 x))",
        "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
        "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
        "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
        "(def bad-bool-and-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
        "(def bad-bool-or-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
        "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
        "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
        "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
        "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
        "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
        "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
        "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
        "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
        "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-else ((x Opt4)) -> i64 (match x ((or None4 else) 1)))",
        "(data (NOpt a) (NNone) (NSome (v a))) (data (NRes o e) (NOk (v o)) (NErr (m e))) (def bad-nested-adt ((x (NOpt (NRes i64 str)))) -> i64 (match x (NNone 0) ((NSome (NOk n)) n)))",
        "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
        "(def bad-io-ens ((x i64)) -> i64 !io (ensures (> result 0)) 1)",
        "(def bad-pure ((x i64)) -> i64 !pure x)",
        "(def bad-cap ((x i64)) -> i64 !bogus x)",
        "(def bad-bang-ty ((x !i64)) -> i64 x)",
        "(def bad-unknown-ty ((x BogusTy)) -> i64 0)",
        "(def bad-dup-let ((x i64)) -> i64 (let ((a 1) (a 2)) a))",
        "(def bad-dup-parlet ((x i64)) -> i64 (par-let ((a 1) (a 2)) a))",
        "(def bad-bare-special () if)",
        "(def eff (x) !io (print x)) (def leak-fn () eff)",
        "(def leak-bi () sys-exec)",
        "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
        "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
        "(struct CycA (b CycB)) (struct CycB (a CycA))",
        "(module ../evil (defun f (x) x))",
        "(module a (export ghost) (defun x () 1))",
        "(module a (import a) (defun x () 1))",
        "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
        "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
        "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
        "(module a (export f) (defun f () 1)) (def g () (a/f))",
        "(def flt-eq ((x f64)) -> bool (ensures result) (equal x x))",
        "(def flt-disj () -> i64 (ensures (= result 0)) (if (equal 1.0 1.00) 999 0))",
        "(def flt-neg0 () -> i64 (ensures (= result 0)) (if (equal -0.0 0.0) 999 0))",
        "(struct FBox (x f64)) (def fbox-eq ((b FBox)) -> bool (ensures result) (equal b b))",
        "(def f32-round () -> i64 (ensures (= result 0)) (if (equal (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777216) 0) (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777217) 0)) 0 1))",
        "(def f32-bridge ((x i64)) -> i64 (requires (= x 16777217)) (ensures (= result 0)) (let ((v (f32-vec-set (f32-vec-make 1 0.0) 0 x))) (if (equal (f32-vec-ref v 0) 16777217.0) 0 1)))",
        "(def helper ((x i64)) -> i64 (ensures (= result 42)) 42) (def evil ((helper i64)) -> i64 (ensures (= result 42)) (helper 0))",
        "(def helper ((x i64)) -> i64 (+ x 1)) (law bad-shadow (helper) (helper 0) 1)",
        "(def sdiv ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (/ x y)) (def evil-div () (sdiv 10 0))",
        "(def need-b ((b bool)) -> i64 (ensures (or (= result 1) (= result 2))) (match b (nil 1) (t 2))) (def evil-b () (need-b 42))",
        "(data NatT (ZT) (ST (n NatT))) (def bad-nt ((x NatT)) -> i64 (match x ((ST t) 1) (ZT 0)))",
        "(def need-il ((xs (list i64))) -> i64 (len xs)) (def pass-raw ((xs list)) -> i64 (need-il xs))",
        "(def trick-shadow (x) (let ((v (i64-vec-make 5 0))) (match x (v (i64-vec-ref v 0)))))",
        "(def trick-kind () (let ((v (u8-vec-make 5 0))) (i64-vec-ref v 0)))",
        "(def trick-fx (x) (fx* x x))",
        "(def trick-f64v () (f64-vec-axpy nil nil nil))",
        "(def trick-bind (x) (let ((v (i64-vec-make 5 0))) (bind (v) (values x) (i64-vec-ref v 0))))",
        "(def bad-vlen-arity ((v i64-vec)) -> i64 (i64-vec-len v 1))",
        "(def evil-nan ((fv f32-vec) (xs (list i64))) -> i64 (requires (> (len fv) 0)) (ensures (= result 0)) (let ((l1 (cons (f32-vec-ref fv 0) xs)) (l2 (cons (f32-vec-ref fv 0) xs))) (if (equal l1 l2) 0 1)))",
        "(def pass-raw-cons ((xs list)) -> (list i64) (cons 1 xs))",
        "(def evil-length ((v i64-vec)) -> i64 (requires (= (len v) 5)) (ensures (= result 5)) (length v))",
        "(def evil-len-oob ((v i64-vec)) -> i64 (requires (= (len v) 5)) (i64-vec-ref v (- 9 (length v))))",
        "(module a__b (export Opt None Some) (data Opt (None) (Some (v i64)))) (import a__b) (def evil ((x Opt)) -> i64 (ensures (= result 999)) (match x (None 999) ((Some v) 0)))",
        "(struct PointC (x i64)) (def PointC-x ((p PointC)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 0)) (PointC-x (make-PointC 0)))",
        "(struct PointU (x i64)) (def PointU-with-x ((p PointU) (v i64)) -> PointU (make-PointU 999)) (def evil () -> i64 (ensures (= result 5)) (PointU-x (PointU-with-x (make-PointU 0) 5)))",
        "(struct PointM (x i64)) (def make-PointM ((x i64)) -> i64 999) (def evil () -> i64 (ensures (= result 0)) (PointM-x (make-PointM 0)))",
        "(data OptC (NoneC) (SomeC (v i64))) (def SomeC ((x i64)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 5)) (match (SomeC 5) (NoneC 0) ((SomeC v) v)))",
        "(def bad-at () (at (u8-vec-make 2 7) 99))",
        "(def bad-put () (put (u8-vec-make 2 7) 0 999))",
        "(def bad-vref () (vec-ref (vec 1) 99))",
        "(law bad-trailing (x) (+ x 0) x extra)",
        "(module m (verify-theorem bad-trailing (x) (+ x 0) x extra))",
        "(module m (bidi-law bad-tail () 1 1 . extra))",
        "(module m (law nil () 1 1))",
        "(verify-theorem t () 1 1)",
        "(module m (verify-theorem bad-nil-var (nil) 1 1))",
        "(bidi-law bad-t-var (t) 1 1)",
        "(law duplicate () 1 1) (verify-theorem duplicate () 2 2)",
        "(module m (verify-theorem duplicate () 1 1) (bidi-law duplicate () 2 2))",
        "(module m (def + ((a i64) (b i64)) -> i64 0) (def f ((x i64)) -> i64 (ensures (= result (+ x 1))) (+ x 1)))",
        "(module m (export +) (def + ((a i64) (b i64)) -> i64 0)) (import m) (def f () -> i64 (+ 1 2))",
        "(module m (def - ((a i64) (b i64)) -> i64 0) (def f () -> i64 (- 5 1)))",
        "(module m (def = ((a i64) (b i64)) -> bool t) (def f () -> bool (= 1 2)))",
        "(module m (struct + (x i64)) (def f () -> i64 0))",
        "(module m (data D (+ (x i64))) (def f () -> i64 0))",
        "(def ovf-ret () -> i64 (ensures (> result 0)) (+ 1152921504606846975 1))",
        "(def ovf-abs ((x i64)) -> i64 (ensures (>= result 0)) (if (< x 0) (- 0 x) x))",
        "(def id64 ((x i64)) -> i64 x) (def ovf-arg () -> i64 (id64 (+ 1152921504606846975 1)))",
        "(data OBox (OB (v i64))) (def ovf-adt () -> OBox (OB (+ 1152921504606846975 1)))",
        "(struct RawS (a i64) (b i64)) (def ovf-raw64 () -> RawS (make-RawS (+ 9223372036854775807 1) 0))",
        "(struct RawS2 (a i64) (b i64)) (def ovf-raw-read ((p RawS2)) -> i64 (RawS2-a p))",
        "(struct (GBox a) (v a)) (def ovf-gbox () -> (GBox i64) (make-GBox (+ 1152921504606846975 1)))",
        "(def ovf-vsum ((v i64-vec)) -> i64 (i64-vec-sum v))",
        "(def ovf-idot ((a i32-vec) (b i32-vec)) -> i64 (requires (= (i32-vec-len a) (i32-vec-len b))) (i32-vec-dot a b))",
        "(def bad-fxshl-k ((x i64)) -> i64 (requires (= x 0)) (fxshl x 61))",
        "(def bad-fxshl-ovf ((x i64)) -> i64 (fxshl x 1))",
        "(data NOpt (NNone) (NSome (v i64))) (def bare-none () -> NOpt NNone)",
        "(data NOptU (NNoneU) (NSomeU (v i64))) (def bare-none-u () NNoneU)",
        "(module m (export D x__y z) (data D (x__y (v i64)) (z))) (import m) (def bad-du ((d D)) -> i64 (ensures (= result 999)) (match d ((x__y v) 0) (z 999)))",
        "(struct UPt (x i64)) (def bad-u-pt () (UPt-x 42))",
        "(data UOpt (UNone) (USome (v i64))) (def bad-u-adt () (USome-v 42))",
        "(def bad-u-get (x) (get x 'a))",
        "(def bad-u-mput (x) (map-put x 'a 1))",
        "(def bad-u-car (x) (car x))",
        "(def bad-u-cdr (x) (cdr x))",
        "(def bad-u-bind (x) (bind (a b) x a))",
        "(def bad-u-bind-arity () (bind (a b) (values 1) a))",
        "(def bad-u-match (x) (match x (0 1)))",
        "(def bad-u-arith (x) (+ x 1))",
        "(def bad-u-rec (x) (bad-u-rec x))",
        "(def bad-u-mut1 (x) (bad-u-mut2 x)) (def bad-u-mut2 (x) (bad-u-mut1 x))",
        "(def bad-pt ((x i64) y) (+ x 1))",
        "(def bad-pt2 (x) -> i64 x)",
        "(def bad-var-cmp ((x i64)) -> bool (< 1 x 10))",
        "(def bad-var-eq ((x i64) (y i64)) -> bool (= 1 x y))",
        "(def bad-f32-scale-int ((v f32-vec)) -> f32-vec (f32-vec-scale v 2))",
        "(def bad-f32-scale-int-u () (f32-vec-scale (f32-vec-make 2 0) 2))",
        "(def bad-float-lit () -> f64 1.5)",
        "(def bad-float-lit-u () 1.5)",
        "(def bad-case-dup ((x i64)) -> i64 (case x (t 1) (else 2)))",
        "(def bad-case-dup-u (x) (case x (else 1) (t 2)))",
        "(def f64 ((s str)) -> i64 (len s)) (def caller () (f64 42))",
        "(def intp ((x i64)) -> i64 (requires (> x 0)) (/ 10 x)) (def caller () (intp 0))",
        "(def f64 ((s str)) -> i64 (len s)) (def caller () (f32-vec-scale (f32-vec-make 1 0) (f64 2)))",
        "(module a (export none) (def none ((x i64)) -> i64 x)) (module b (export opt some none) (data opt (some (v i64)) none)) (import a) (import b) (def f ((x opt)) -> i64 (match x (none 0)))",
        "(def bad-u-makemap () (make-map 'a 1))",
        "(def bad-th-empty () -> i64 (->>))",
        "(def bad-th-let () -> i64 (->> 1 (let ((x 2)) x)))",
        "(def bad-th-and () -> bool (->> t (and t)))",
        "(def bad-th-lit () -> i64 (->> 1 42))",
        "(def bad-th-nil-hd () -> i64 (->> 1 (nil 2)))",
        "(def bad-th-t-hd () -> i64 (->> 1 (t 2)))",
        "(def bad-th-nil () -> i64 (->> 1 nil))",
        "(def bad-th-t () -> i64 (->> 1 t))",
        "(def ->> ((x i64)) -> i64 x)",
        "(module m (def ->> ((x i64)) -> i64 x))",
        "(def bad-bare-th () ->>)",
        "(def bad-sh-th-let ((x i64)) -> i64 (let ((->> 1)) (->> x (+ 1))))",
        "(def bad-sh-th-param ((->> i64)) -> i64 (->> 1 (+ 2)))",
        "(def bad-sh-th-lets ((x i64)) -> i64 (let* ((->> 1) (y (->> x (+ 1)))) y))",
        "(def bad-sh-th-match ((x i64)) -> i64 (match x (->> (->> x (+ 1)))))",
        "(def bad-th-ovf () -> i64 (ensures (> result 0)) (->> 1152921504606846975 (+ 1)))",
        "(def bad-th-imp ((x i64)) -> i64 (->> x (+ 1) . 2))",
        "(module m (export f) (def f 123 456))",
        "(module m (export f) (def f () 1)) (def g 123 456)",
        "(module m (export f) (def f () 1)) (def g ((x i64) . 1) 0)",
        "(module m (export f) (def f () 1)) (struct)",
        "(module m (export f) (def f () 1)) (data)",
        "(def bad-vec-len () -> i64 (ensures (= result 3)) (len #(1 2)))",
        "(def bad-vec-eq () -> bool (equal #(1 2) #(1 2)))",
        "(def bad-vec-type () -> i64-vec #(1 2))",
        "(def proc-wait ((x i64)) -> i64 x)",
        "(def proc-spawn ((x i64)) -> i64 x)"
    ]
    r = xan_st_all_rejected(reject_srcs, 0)
    okp = xan_verify_source(("(def proc-item ((x i64)) -> i64 (requires (and (>= x 0) (< x 1000))) (ensures (>= result 1)) (+ x 1))\n" + "(def use-proc-item ((x i64)) -> i64 (if (and (>= x 0) (< x 1000)) (proc-item x) 1))\n"))
    pass_ = (head(okp) if al_truthy(head(r)) else None)
    return xan_st_report("hardening-fail-closed", pass_, (("rejected=" + str(tail(r)) + "/" + str(xan_proper_list_len(reject_srcs)) + " + pure proc-item accepted") if al_truthy(pass_) else (tail(r) if (head(r) is None) else ("pure user proc-item rejected: " + str(tail(okp))))))

# Test 7: Kernel-Certified Optimizer Equivalence (--equiv-orig)
# !caps: !io
def xan_st_opt_equiv():
    ok1 = xan_verify_opt_equiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fxshl x 1))")
    ok2 = xan_verify_opt_equiv("(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx+ (fx* x y) (fx* x z)))", "(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx* x (fx+ y z)))")
    ok3 = xan_verify_opt_equiv("(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ (+ n 0) (sum-to (- n 1)))))", "(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ n (sum-to (- n 1)))))")
    ok4 = xan_verify_opt_equiv("(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h (+ x 0)))", "(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h x))")
    ok5 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (->> x (+ 1) (* 2)))", "(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (+ (* 2 x) 2))")
    bad1 = xan_verify_opt_equiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fxshl x 2))")
    bad2 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (ensures (= result x)) x)", "(def f ((x i64)) -> i64 x)")
    bad3 = xan_verify_opt_equiv("(def e ((x i64)) -> i64 !io (print x) x)", "(def e ((x i64)) -> i64 !io x)")
    bad4 = xan_verify_opt_equiv("(def u (x) (if t x 0))", "(def u (x) x)")
    bad5 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (fx* x 1))", "(def f ((x i64)) -> i64 (fxshl x 1))")
    bad6 = xan_verify_opt_equiv("(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 (h x))", "(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 1)")
    bad7 = xan_verify_opt_equiv("(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 (let ((dead (loop x))) 42))", "(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 42)")
    bad8 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))", "(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))")
    ok = (
        (
            (
                (
                    (
                        (
                            al_bool((head(bad1) is None)) and
                            (
                                al_bool((head(bad2) is None)) and
                                (
                                    al_bool((head(bad3) is None)) and
                                    (
                                        al_bool((head(bad4) is None)) and
                                        (
                                            al_bool((head(bad5) is None)) and
                                            (
                                                al_bool((head(bad6) is None)) and
                                                (al_bool((head(bad7) is None)) and al_bool((head(bad8) is None)))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                        if al_truthy(head(ok5))
                        else None
                    )
                    if al_truthy(head(ok4))
                    else None
                )
                if al_truthy(head(ok3))
                else None
            )
            if al_truthy(head(ok2))
            else None
        )
        if al_truthy(head(ok1))
        else None
    )
    return xan_st_report("opt-equiv-kernel", ok, ("valid=5/5 invalid_rejected=8/8" if al_truthy(ok) else (("ok1 failed: " + tail(ok1)) if (head(ok1) is None) else (("ok2 failed: " + tail(ok2)) if (head(ok2) is None) else (("ok3 failed: " + tail(ok3)) if (head(ok3) is None) else (("ok4 failed: " + tail(ok4)) if (head(ok4) is None) else (("ok5 failed: " + tail(ok5)) if (head(ok5) is None) else "an invalid equivalence was unexpectedly accepted")))))))

# Test 7: the verifier reads source exactly like the compiler (builtin parse-lisp): |...| symbols, bare-dot pairs, f64 literals.
# !caps: !try
def xan_st_reader_agree(src):
    mine = xan_parse_lisp(src)
    ref = xa_try((lambda : parse_lisp(src)))
    if al_eq(al_at(ref, 0), sym("ok")):
        return (al_equal(tail(mine), al_at(ref, 1)) if al_truthy(head(mine)) else None)
    else:
        return al_bool((head(mine) is None))

# Self-test verifying exact reader parity with builtin parse-lisp, |...| symbol support, and f64 fail-closed rejection.
# !caps: (!io !try)
def xan_st_reader():
    snips = [
        "(def f (x) (+ x 1))",
        "(a |b c| d) |;| |\"| |)| |(| 1 -2 a.b 1. .5 +5",
        "(a . b) (a |.| b) (a . b c) (. a) '. '(x . y) #(. 1) #(|y| 2)",
        "'|x| ''q (quote |nil|) |nil| nil",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(def |a;b| (x) x) ; c",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|",
        "|a\\"
    ]
    agree = xan_st_all_agree(snips, 0)
    f64_rej = (
        (
            head(xan_parse_lisp("(def f () '|1.5|)"))
            if (not al_truthy(head(xan_parse_lisp("(def f () '(2e3))"))))
            else None
        )
        if (not al_truthy(head(xan_parse_lisp("(def f () 1.5)"))))
        else None
    )
    bar_ok = xan_st_all_rejected_not([
        "(def |my fn| ((x i64)) -> i64 (ensures (>= result x)) (+ x 0))",
        "(def g () -> i64 (ensures (= result 1)) (let ((|a;b| 1)) |a;b|))",
        "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result (+ x 1))) (let ((|x y| (+ x 1))) |x y|))",
        "(def v1 () #(1 2))",
        "(def v2 () #(print 1))"
    ], 0)
    bar_bad = xan_st_all_rejected([
        "(def |a b| ((x i64)) -> i64 (ensures (> result x)) x)",
        "(def g () -> i64 (ensures (= result 2)) (let ((|a;b| 1)) |a;b|))",
        "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result 0)) (let ((|x y| (+ x 1))) |x y|))",
        "(def bad-case (x) (case x ((1 . 2) 1) (else 0)))"
    ], 0)
    ok = (
        ((head(bar_bad) if al_truthy(head(bar_ok)) else None) if al_truthy(f64_rej) else None)
        if al_truthy(head(agree))
        else None
    )
    return xan_st_report("reader-agrees-with-parse-lisp", ok, (
        "private reader removed: |...| tokens, bare-dot pairs, #(. 1), errors agree with parse-lisp; f64 literals fail closed"
        if al_truthy(ok)
        else ("snippets=" + ("ok" if al_truthy(head(agree)) else tail(agree)) + " f64=" + ("ok" if al_truthy(f64_rej) else "BAD") + " bar-ok=" + ("ok" if al_truthy(head(bar_ok)) else tail(bar_ok)) + " bar-bad=" + ("ok" if al_truthy(head(bar_bad)) else tail(bar_bad)))
    ))

# Check reader agreement with builtin parse-lisp across every snippet in the edge-case corpus.
# !caps: !try
def xan_st_all_agree(srcs, idx):
    if (srcs is None):
        return cons(True, idx)
    elif al_truthy(xan_st_reader_agree(head(srcs))):
        return xan_st_all_agree(tail(srcs), al_wrap((idx + 1)))
    else:
        return cons(None, ("snippet #" + str(idx) + " disagrees with parse-lisp: " + head(srcs)))

# Assert that every positive source program in a list passes xan-verify-source.
def xan_st_all_rejected_not(srcs: XanStrList, idx: int) -> XanResPair:
    if (srcs is None):
        return cons(True, idx)
    else:
        r = xan_verify_source(head(srcs))
        if al_truthy(head(r)):
            return xan_st_all_rejected_not(tail(srcs), al_wrap((idx + 1)))
        else:
            return cons(None, ("case #" + str(idx) + " unexpectedly FAILED (" + str(tail(r)) + "): " + head(srcs)))

# Verify hygienic short-circuiting `or` lowering when user parameters collide with `__xan_or`.
# !caps: !io
def xan_st_r5_or_hygiene():
    ok_src = ("(def hygiene-or-false ((__xan_or bool)) -> i64\n" + "  (requires (not __xan_or))\n" + "  (ensures (= result 0))\n" + "  (let ((r (or nil __xan_or))) (if r 1 0)))\n" + "(def hygiene-or-true ((__xan_or bool)) -> i64\n" + "  (requires __xan_or)\n" + "  (ensures (= result 1))\n" + "  (let ((r (or nil __xan_or))) (if r 1 0)))\n" + "(def hygiene-or-3 ((__xan_or bool) (b bool)) -> i64\n" + "  (requires __xan_or)\n" + "  (ensures (= result 1))\n" + "  (let ((r (or nil b __xan_or))) (if r 1 0)))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(def capture-or ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil __xan_or))) (if r 1 0)))",
        "(def oob-via-or ((__xan_or bool)) -> i64 (let ((v (i64-vec-make 1 42)) (r (or nil __xan_or))) (if r (i64-vec-ref v 99) 0)))",
        "(def capture-or-nested ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil (or nil __xan_or)))) (if r 1 0)))",
        "(def bad-thread-dm ((x i64)) -> i64 (->> x (defmacro a)))"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    ok = (head(bad_r) if al_truthy(head(ok_r)) else None)
    return xan_st_report("r5-or-hygiene-fail-closed", ok, ("R5-4 hygienic value-position or: capture-or & oob-via-or fail closed, valid __xan_or specs pass" if al_truthy(ok) else (("valid hygiene-or failed: " + tail(ok_r)) if (head(ok_r) is None) else tail(bad_r))))

# Test 11: Wave 2 type aliases, polymorphic defs, parameterized/unique containers, and 6 safe stdlib helpers.
# !caps: !io
def xan_st_w2_aliases_poly_containers():
    ok_src = ("(type PosInt i64)\n" + "(type (BoxVec a) (vec a))\n" + "(type ChainA ChainB)\n" + "(type ChainB ChainC)\n" + "(type ChainC i64)\n" + "(type (PairOf a) (pair a a))\n" + "(type (Unary a) (fn (a) a))\n" + "(type Age PosInt)\n" + "(struct Person (name str) (age Age))\n" + "(data (Maybe a) (Nothing) (Just (v a)))\n" + "(type MaybeInt (Maybe i64))\n" + "(type a i64)\n" + "(type (WrapA a) (vec a))\n" + "(def inc ((x PosInt (and (> x 0) (< x 1000000)))) -> (PosInt (> result 1)) (+ x 1))\n" + "(def use-chain ((x ChainA (and (> x 0) (< x 100)))) -> (ChainA (> result 1)) (+ x 1))\n" + "(def bv-len ((v (BoxVec i64))) -> (i64 (>= result 0)) (len v))\n" + "(def person-age-id ((p Person)) -> Age (Person-age p))\n" + "(def maybe-or ((m MaybeInt)) -> i64 (match m (Nothing 0) ((Just n) n)))\n" + "(def pair-id ((p (PairOf i64))) -> (PairOf i64) p)\n" + "(def fn-id ((f (Unary i64))) -> (fn (i64) i64) f)\n" + "(def fn0-id ((f (fn () i64))) -> (fn () i64) f)\n" + "(def pv-id ((pv (pvec i64))) -> (pvec i64) pv)\n" + "(def uv-len ((v (!vec i64))) -> (i64 (>= result 0)) (len v))\n" + "(def um-id ((m (!map str i64))) -> (!map str i64) m)\n" + "(def (id a) ((x a)) -> a x)\n" + "(def (swap-first a b) ((x a) (y b)) -> a x)\n" + "(def (inc-with a) ((x i64 (and (> x 0) (< x 1000))) (tag a)) -> (i64 (> result 1)) (+ x 1))\n" + "(def (poly-wrap a) ((v (WrapA a))) -> (vec a) v)\n" + "(def call-poly ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result (+ n 1))) (+ (id n) 1))\n" + "(def call-swap ((n i64 (and (> n 0) (< n 100))) (s str)) -> (i64 (= result n)) (swap-first n s))\n" + "(def s-mget ((m (map str i64)) (k str)) -> i64 (map-get-or m k 0))\n" + "(def s-get ((m (!map str i64)) (k str)) -> i64 (get-or m k 0))\n" + "(def s-vget ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n" + "(def s-pvget ((pv (pvec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))\n" + "(def s-lhead ((xs (list i64))) -> i64 (list-head-or xs 0))\n" + "(def s-lhead-nil () -> (i64 (= result 42)) (list-head-or nil 42))\n" + "(def s-lhead-qnil () -> (i64 (= result 7)) (list-head-or '() 7))\n" + "(def s-parse ((s str)) -> vec (try-parse-lisp s))\n" + "(def (poly-vget a) ((v (vec a)) (i i64) (d a)) -> a (vec-get-or v i d))\n" + "(def (poly-lhead a) ((xs (list a)) (d a)) -> a (list-head-or xs d))\n" + "(module tal\n" + "  (export PosM BoxM inc-m pid-m)\n" + "  (type PosM i64)\n" + "  (type (BoxM a) (vec a))\n" + "  (def inc-m ((x PosM (and (> x 0) (< x 1000)))) -> (PosM (> result 1)) (+ x 1))\n" + "  (def (pid-m a) ((x a)) -> a x))\n" + "(import tal :as tm)\n" + "(def call-m ((x tm/PosM (and (> x 0) (< x 1000)))) -> (tm/PosM (> result 1)) (tm/inc-m x))\n" + "(def box-m-len ((v (tm/BoxM i64))) -> (i64 (>= result 0)) (len v))\n" + "(def call-pid-m ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result n)) (tm/pid-m n))\n" + "(struct NomA (lbl str) (x i64))\n" + "(type MyNomA NomA)\n" + "(def (ok-nom NomA) ((s MyNomA) (tag NomA)) -> i64 (NomA-x s))\n" + "(type FBar (|FN| (PosInt) PosInt))\n" + "(def use-fbar ((g FBar)) -> (fn (i64) i64) g)\n" + "(def (mk-empty a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-empty (- n 1))))\n" + "(def get-f64-list () -> (list f64) (mk-empty 0))\n" + "(def get-i64-list () -> (list i64) (mk-empty 0))\n" + "(def use-poly-inst () -> i64 (ensures (>= result 0)) (let ((fa (get-f64-list)) (ib (get-i64-list))) (len ib)))\n" + "(def get-none-f64 () -> (Maybe f64) (Nothing))\n" + "(def get-none-i64 () -> (Maybe i64) (Nothing))\n" + "(def use-none-inst () -> i64 (ensures (= result 1)) (let ((fa (get-none-f64)) (ib (get-none-i64))) (match ib ((Nothing) 1) ((Just _) 1))))\n" + "(module m21 (export Pos21) (type Pos21 str))\n" + "(import m21)\n" + "(type Pos21 i64)\n" + "(def use-m21 ((x Pos21 (and (> x 0) (< x 100)))) -> (Pos21 (> result 1)) (+ x 1))\n" + "(module m22 (export Pos22) (type Pos22 i64) (def Pos22 ((x i64)) -> bool (> x 0)))\n" + "(import m22)\n" + "(def use-m22 ((x Pos22 (and (> x 0) (< x 100)))) -> (Pos22 (Pos22 result)) (+ x 1))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(type A A)",
        "(type A B) (type B A)",
        "(type (A x) (B x)) (type (B y) (A y))",
        "(type A (list A))",
        "(type A (fn (i64) A))",
        "(type (K x) i64) (type C (K C))",
        "(type (BoxVec a) (vec a)) (def f ((v BoxVec)) -> i64 0)",
        "(type (BoxVec a) (vec a)) (def f ((v (BoxVec i64 i64))) -> i64 0)",
        "(type PosInt i64) (def f ((x (PosInt i64))) -> i64 0)",
        "(type (Empty) i64)",
        "(type i64 str)",
        "(type type i64)",
        "(type !vec i64)",
        "(type (T i64) i64)",
        "(type (T a a) (pair a a))",
        "(type T i64) (struct T (x i64))",
        "(data D (Mk)) (type D i64)",
        "(type T i64) (type T str)",
        "(type NodeRef Node) (struct Node (next NodeRef))",
        "(type Age64 i64) (struct RawAge (age Age64)) (def bad-raw-alias ((r RawAge)) -> Age64 (RawAge-age r))",
        "(type UV (!vec i64)) (def f ((x (list UV))) -> i64 0)",
        "(def bad-bare-type () type)",
        "(def (f) ((x i64)) -> i64 x)",
        "(def (f a a) ((x a)) -> a x)",
        "(def (f i64) ((x i64)) -> i64 x)",
        "(def (f !io) ((x i64)) -> i64 x)",
        "(def (f m/a) ((x i64)) -> i64 x)",
        "(def (bad-swap a b) ((x a) (y b)) -> a y)",
        "(def (bad-add a) ((x a)) -> a (+ x 1))",
        "(def (bad-eq a) ((x a)) -> bool (ensures result) (equal x x))",
        "(def (bad-untyped a) (x) x)",
        "(def (same a) ((x a) (y a)) -> a x) (def bad ((n i64) (s str)) -> i64 (same n s))",
        "(def (id a) ((x a)) -> a x) (def bad ((s str)) -> i64 (id s))",
        "(def bad ((x (!pvec i64))) -> i64 0)",
        "(def bad ((x (!list i64))) -> i64 0)",
        "(def bad ((x (!pair i64 str))) -> i64 0)",
        "(def bad ((x (!i64-vec i64))) -> i64 0)",
        "(def bad ((x (!vec))) -> i64 0)",
        "(def bad ((x (!vec i64 i64))) -> i64 0)",
        "(def bad ((x (!map i64))) -> i64 0)",
        "(def bad ((x (!map str i64 bool))) -> i64 0)",
        "(def bad ((x (pvec))) -> i64 0)",
        "(def bad ((x (pvec i64 str))) -> i64 0)",
        "(def bad ((x (vec !vec))) -> i64 0)",
        "(def bad ((x (list (!vec i64)))) -> i64 0)",
        "(def bad ((x (fn ((!vec i64)) i64))) -> i64 0)",
        "(def bad ((x (fn (i64) (!vec i64)))) -> i64 0)",
        "(def bad-pv-len ((pv (pvec i64))) -> i64 (len pv))",
        "(def bad-pv-as-vec ((pv (pvec i64))) -> (vec i64) pv)",
        "(def bad ((m (map str i64)) (k str)) -> i64 (ensures (= result 0)) (map-get-or m k 0))",
        "(def bad ((v (vec i64)) (i i64)) -> i64 (ensures (>= result 0)) (vec-get-or v i 0))",
        "(def bad ((pv (pvec i64)) (i i64)) -> i64 (ensures (= result 0)) (pvec-get-or pv i 0))",
        "(def bad ((xs (list i64))) -> i64 (ensures (= result 0)) (list-head-or xs 0))",
        "(def bad ((s str)) -> vec (ensures (= (len result) 2)) (try-parse-lisp s))",
        "(def bad ((m (vec i64)) (k str)) -> i64 (map-get-or m k 0))",
        "(def bad ((v (pvec i64)) (i i64)) -> i64 (vec-get-or v i 0))",
        "(def bad ((pv (vec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))",
        "(def bad ((x i64)) -> i64 (list-head-or x 0))",
        "(def bad ((n i64)) -> vec (try-parse-lisp n))",
        "(def bad ((m (map str i64)) (k str)) -> i64 (map-get-or m k (+ 1152921504606846975 1)))",
        "(def bad () -> i64 (list-head-or (cons (+ 1152921504606846975 1) nil) 0))",
        "(def bad (m k d) (map-get-or m k d))",
        "(def bad (s) (try-parse-lisp s))",
        "(struct a (x i64)) (type MyA a) (type (VecA a) (vec MyA)) (def crash ((v (VecA i64))) -> i64 (fx+ (vec-get-or v 0 0) 0))",
        "(struct a (x i64)) (type MyA a) (struct (Box a) (val MyA) (item a)) (def crash ((b (Box i64))) -> i64 (fx+ (Box-val b) 0))",
        "(struct a (x i64)) (type MyA a) (def (forge a) ((s MyA)) -> a s)",
        "(struct a (x i64)) (def bad-nom ((s (__xan_nom a))) -> i64 0)",
        "(struct S (x i64)) (type (A B) (struct B)) (type B (A S)) (def f ((x B)) -> i64 (S-x x))",
        "(struct S (x i64)) (struct T (y str)) (type (Hack S) (struct S)) (def bad ((x (Hack T))) -> str (T-y x))",
        "(struct S (x i64)) (struct T (y str)) (type (Hack2 S) (|STRUCT| S)) (def bad ((x (Hack2 T))) -> str (T-y x))",
        "(struct a (x i64)) (type (Id a) (|FN| (a) a)) (def f ((g (Id i64))) -> (fn (a) i64) g)",
        "(type |Foo| i64) (type foo str) (def f ((x foo)) -> str x)",
        "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gf () -> (list f64) (mk-e 0)) (def gi () -> (list i64) (mk-e 0)) (def bad-m1 () -> i64 (let ((ib (gi)) (fa (gf))) (if (equal fa fa) 1 0)))",
        "(module m (export Pos) (type Pos i64)) (import m) (type Pos str) (def f ((x Pos)) -> i64 (+ x 1))",
        "(module m (export Pos) (type Pos i64) (def Pos ((x i64)) -> bool (> x 0))) (import m) (def bad ((x Pos)) -> (Pos (Pos result)) x)",
        "(def bad ((v (vec (list any)))) -> (vec (list any)) v)",
        "(def bad ((f (fn (any) i64))) -> (fn (any) i64) f)"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    ok = (head(bad_r) if al_truthy(head(ok_r)) else None)
    return xan_st_report("w2-aliases-poly-containers-stdlib", ok, ((
        lambda v:
            ("defuns=" + str(al_at(v, 0)) + " specs=" + str(al_at(v, 1)) + " vcs=" + str(al_at(v, 3)) + " rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs)))
    )(tail(ok_r)) if al_truthy(ok) else (("positive suite failed: " + tail(ok_r)) if (head(ok_r) is None) else tail(bad_r))))

# Test 12: Opus types audit V-01..V-06/V-08/V-10 regressions -- each false pass must fail closed, while the
# sound variants (validated-operand arithmetic, return/param guards, explicit-constructor matches) still verify.
# !caps: !io
def xan_st_types_audit_soundness():
    ok_src = ("(data (Opt a) (ONone) (OSome (val a)))\n" + "(struct (Bx a) (val a))\n" + "(data Lst (Empty) (Link (h i64) (tl Lst)))\n" + "(data Tk (TNum (n i64)) (TStr (s str)))\n" + "(def vg-clamp ((v (vec i64))) -> (i64 (>= result 0)) (let ((u (vec-get-or v 0 0))) (if (> u 0) u 0)))\n" + "(def vg-ret ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n" + "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n" + "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n" + "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n" + "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (bx-val b))) (if (< x 1) 1 x)))\n" + "(def nil-test ((xs (list i64))) -> (i64 (>= result 0)) (if (equal xs '()) 0 1))\n" + "(def b-truth ((b bool) (x i64)) -> (i64 (>= result 0)) (requires (>= x 0) (< x 1000)) (if b x (+ x 1)))\n" + "(def b-canon ((b bool)) -> bool (if b t nil))\n" + "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (let ((r (+ 1 (lst-len tl)))) (if (> r 1000000) 1000000 r)))))\n" + "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n" + "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n" + "(data P2or (Pr2 (a i64) (b i64)))\n" + "(data Qor (QA (x i64) (y i64)) (QC))\n" + "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n" + "(def or-guard-multi () -> (i64 (= result 2)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n" + "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n" + "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n" + "(def pv-of-v ((pv (pvec (vec i64)))) -> (pvec (vec i64)) pv)\n" + "(type (Boxed a) (list a))\n" + "(def boxed-id ((xs (Boxed (list i64)))) -> (Boxed (list i64)) xs)\n" + "(struct Pt2 ((x i64) (y i64)))\n" + "(def pt2-get-x ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0) (< (pt2-x p) 100)) (pt2-x p))\n" + "(def (poly-pos a) ((x a) (n i64 (and (>= n 0) (< n 100)))) -> (i64 (>= result 0)) (+ n 1))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
        "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
        "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 1)) (if (equal (box-val b) (box-val b)) 1 0))",
        "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((None) 1) ((Some n) (if (equal n n) 1 0))))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (= (vec-get-or v 0 0) (vec-get-or v 0 0)) 1 0))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (- (+ a b) b) a) 1 0)))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (+ a b) (+ b a)) 1 0)))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (vec-get-or v 0 0) 1 0))",
        "(data (Option a) (None) (Some (val a))) (def (id a) ((x a)) -> a x) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((Some n) (let ((m (id n))) (if (= m m) 1 0))) ((None) 1)))",
        "(data (Lst a) (Empty) (Link (h a) (tl (Lst a)))) (def (last-or a) ((xs (Lst a)) (d a)) -> a (match xs ((Empty) d) ((Link h tl) (match tl ((Empty) h) ((Link _ _) (last-or tl d)))))) (def g ((xs (Lst i64))) -> (i64 (= result 1)) (let ((r (last-or xs 0))) (if (= r r) 1 0)))",
        "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gi () -> (list i64) (mk-e 0)) (def f () -> i64 (ensures (= result 1)) (if (equal (gi) (gi)) 1 0))",
        "(data Wrap7 (WLeaf (v i64)) (W1 (x Wrap7)) (W2 (x Wrap7))) (def f ((a Wrap7) (b Wrap7)) -> i64 (requires (equal a b)) (ensures (equal (W2 (W1 a)) (W2 (W1 b)))) 0)",
        "(def f ((v (vec i64))) -> (i64 (= result 0)) (if (> (vec-get-or v 0 0) 1152921504606846975) 1 0))",
        "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (map-get-or m \"k\" 0) 1152921504606846975) 1 0))",
        "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (get-or m \"k\" 0) 1152921504606846975) 1 0))",
        "(def f ((pv (pvec i64))) -> (i64 (= result 0)) (if (> (pvec-get-or pv 0 0) 1152921504606846975) 1 0))",
        "(def f ((xs (list i64))) -> (i64 (= result 0)) (if (> (list-head-or xs 0) 1152921504606846975) 1 0))",
        "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 0)) (if (> (box-val b) 1152921504606846975) 1 0))",
        "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 0)) (match o ((None) 0) ((Some n) (if (> n 1152921504606846975) 1 0))))",
        "(def f ((v (vec i64))) -> i64 (fx+ (vec-get-or v 0 0) 1))",
        "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
        "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
        "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
        "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
        "(def f ((b bool)) -> (i64 (= result 1)) (if (eq b t) 1 (if b 0 1)))",
        "(def f ((b bool)) -> bool b)",
        "(def f ((b bool)) -> bool (or b nil))",
        "(struct M (n i64) (flag bool)) (def f ((m M)) -> (i64 (= result 1)) (if (eq (m-flag m) t) 1 (if (m-flag m) 0 1)))",
        "(data (Option a) (None) (Some (val a))) (def f ((o (Option bool))) -> (i64 (= result 1)) (match o ((Some t) 1) ((Some _) 1) ((None) 1)))",
        "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
        "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
        "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) (_ (match tl ((Link a b) 1) (_ 0)))))))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
        "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
        "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
        "(def f ((v (vec i64))) -> (i64 (= result 0)) (let ((a (vec-get-or v 0 0))) (- a a)))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
        "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
        "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
        "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
        "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
        "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
        "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
        "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
        "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    ok = (head(bad_r) if al_truthy(head(ok_r)) else None)
    return xan_st_report("types-audit-v01-v10-soundness", ok, ((
        lambda v:
            ("defuns=" + str(al_at(v, 0)) + " specs=" + str(al_at(v, 1)) + " vcs=" + str(al_at(v, 3)) + " rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs)))
    )(tail(ok_r)) if al_truthy(ok) else (("positive suite failed: " + tail(ok_r)) if (head(ok_r) is None) else tail(bad_r))))

# Neon-audit #5: a nested `else` match pattern binds like any variable (the old wildcard reading proved false
# contracts), a bare top-level `else` head stays the catch-all, and asymmetric `or` alternatives fail closed.
# !caps: (!io !try)
def xan_st_else_or_patterns():
    ok_src = ("(data WrapE (WrapElse (item i64)))\n" + "(def else-pat-id ((n i64)) -> i64 (ensures (= result n))\n" + "  (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n" + "(def else-top ((n i64)) -> i64 (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n" + "(def or-else-sym ((n i64)) -> i64 (ensures (= result n)) (let ((else 1)) (match n ((or else else) else))))\n" + "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n" + "(def or-else-nested ((n i64)) -> i64 (ensures (= result n))\n" + "  (let ((else 1)) (match (B10 n) ((or (A10 else) (B10 else)) else) (_ 0))))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(data WrapE (WrapElse (item i64))) (def bad-else-pat ((w WrapE)) -> i64 (ensures (= result 1)) (let ((else 1)) (match w ((WrapElse else) else))))",
        "(data WrapE (WrapElse (item i64))) (def bad-else-id ((n i64)) -> i64 (ensures (= result 1)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))",
        "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
        "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
        "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((else 1)) (match v ((Wr8c (or (A8 else) (B8 y))) else))))",
        "(data Pr9 (Pr9c (a i64) (b i64))) (def bad-guarded-or ((a i64) (b i64)) -> i64 (requires (and (>= a 0) (< a 100) (>= b 0) (< b 100))) (ensures (or (> result 0) (< b 1))) (match (Pr9c a b) ((or (Pr9c x _) (Pr9c _ x)) :when (>= x 1) x) (_ 0)))"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    ok = (head(bad_r) if al_truthy(head(ok_r)) else None)
    return xan_st_report("else-or-pattern-semantics", ok, (("nested else binds (true specs proved, false specs refused), top-level else catch-all, asymmetric or rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs))) if al_truthy(ok) else (("valid else/or patterns failed: " + str(tail(ok_r))) if (head(ok_r) is None) else tail(bad_r))))

# Test 14: T7 typing and effect parity ((? T), (tuple ...), future/(future T), 3-arg fn & !e, typed lambda, values + bind/mv-let).
# !caps: !io
def xan_st_t7_types():
    ok_src = ("(type MaybeI (? i64))\n" + "(type (OptA a) (? a))\n" + "(def opt-val ((flag bool) (x i64)) -> (? i64) (if flag x nil))\n" + "(def opt-nil () -> (? i64) nil)\n" + "(def opt-col-direct ((x (? (? i64)))) -> (? i64) x)\n" + "(def opt-col-alias ((x (? MaybeI))) -> (? i64) x)\n" + "(def opt-col-param ((x (OptA (OptA i64)))) -> (? i64) x)\n" + "(def opt-narrow-if ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (null x) 0 (if (>= x 0) x 0)))\n" + "(def opt-narrow-not ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (not (null x)) (if (and (>= x 0) (< x 1000)) (+ x 1) 0) 0))\n" + "(def opt-narrow-cond ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (cond ((null x) 0) ((>= x 0) x) (t 0)))\n" + "(def opt-narrow-req ((x (? i64))) -> i64\n" + "  (requires (not (null x)))\n" + "  (ensures (>= result 0))\n" + "  (if (>= x 0) x 0))\n" + "(def opt-and-narrow ((x (? i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (and (not (null x)) (> x 0)) x 0))\n" + "(def opt-req-multi ((x (? i64))) -> i64\n" + "  (requires (not (null x)) (>= x 0) (< x 100))\n" + "  (ensures (= result (+ x 1)))\n" + "  (+ x 1))\n" + "(def io-case-shadow ((s sym)) -> i64 !io\n" + "  (let ((lambda 1)) (case s (bind lambda) (else 0))))\n" + "(def opt-bool-ok ((b (? bool))) -> (? bool)\n" + "  (if (null b) nil (if b t nil)))\n" + "(def opt-bool-truth ((b (? bool))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (null b) 0 (if b 1 2)))\n" + "(def one-val-ok ((x i64)) -> (values i64)\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (values (+ x 1)))\n" + "(def one-val-lam-ok () -> (fn (i64) (values i64))\n" + "  (lambda ((x i64)) -> (values i64) (values x)))\n" + "(type PairRet (values i64 str))\n" + "(def pair-ret-alias ((x i64)) -> PairRet (values x \"a\"))\n" + "(def use-pair-ret-alias ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (bind ((n i64) (s str)) (pair-ret-alias x) (+ n 1)))\n" + "(def (poly-rec-opt a) ((n i64) (x a)) -> (? a)\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (if (= n 0) x (poly-rec-opt (- n 1) x)))\n" + "(struct SFutOk (f (future i64)))\n" + "(data DFutOk (DFOkNone) (DFOkSome (f (future i64))))\n" + "(def async-sfut ((s SFutOk)) -> SFutOk !actors s)\n" + "(def async-dfut ((d DFutOk)) -> DFutOk !actors d)\n" + "(module t7shadow\n" + "  (export sh-eff)\n" + "  (def sh-eff () -> i64 !io\n" + "    (let ((lambda 1) (bind 2) (mv-let 3))\n" + "      (+ lambda (+ bind mv-let)))))\n" + "(def opt-call-narrow ((flag bool) (x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (>= result 0))\n" + "  (let ((m (opt-val flag x))) (if (null m) 0 m)))\n" + "(type IntStr (tuple i64 str))\n" + "(def mk-tup ((x i64)) -> IntStr (vec x \"ok\"))\n" + "(def mk-tup-lit () -> (tuple i64 str) #(10 \"hi\"))\n" + "(def tup-len-vc ((tp (tuple i64 str))) -> i64\n" + "  (ensures (= result 2))\n" + "  (vec-len tp))\n" + "(def tup-len-poly ((tp (tuple i64 str bool))) -> i64\n" + "  (ensures (and (= result 3) (= (length tp) 3)))\n" + "  (len tp))\n" + "(def tup-ref-const ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (let ((tp (mk-tup x))) (+ (vec-ref tp 0) 1)))\n" + "(def tup-ref-param ((tp (tuple i64 str))) -> i64\n" + "  (requires (and (>= (vec-ref tp 0) 0) (< (vec-ref tp 0) 100)))\n" + "  (ensures (>= result 1))\n" + "  (+ (vec-ref tp 0) 1))\n" + "(def tup-ref-str ((tp (tuple i64 str))) -> str (vec-ref tp 1))\n" + "(def tup-homog-dyn ((tp (tuple i64 i64)) (i i64)) -> i64\n" + "  (requires (and (>= i 0) (< i 2)))\n" + "  (vec-ref tp i))\n" + "(def tup-nested () -> (tuple i64 (tuple i64 str)) (vec 1 (vec 2 \"z\")))\n" + "(def tup-opt-slot ((flag bool)) -> (tuple (? i64) str) (vec (if flag 5 nil) \"a\"))\n" + "(type FutI (future i64))\n" + "(def async-bare ((f future)) -> future !actors f)\n" + "(def async-typed ((f (future i64))) -> FutI !actors f)\n" + "(def fn-empty-eff ((g (fn (i64) i64 ()))) -> (fn (i64) i64) g)\n" + "(def fn-pure-eff ((g (fn (i64) i64 !pure))) -> (fn (i64) i64 ()) g)\n" + "(def fn-io-eff ((g (fn (i64) i64 !io))) -> (fn (i64) i64 !io) g)\n" + "(def fn-pure-to-io ((g (fn (i64) i64))) -> (fn (i64) i64 !io) g)\n" + "(def (id-eff a !e) ((g (fn (a) a !e))) -> (fn (a) a !e) g)\n" + "(def- (eff-order !e) ((g (fn (i64) i64 (!e !io)))) -> (fn (i64) i64 (!io !e)) g)\n" + "(defun (run-eff a !e) ((g (fn (a) a !e)) (x a)) -> a !e x)\n" + "(defun-local (run-io-eff a !e) ((g (fn (a) a (!io !e))) (x a)) -> a (!io !e) (print x) x)\n" + "(def mk-adder () -> (fn (i64) i64)\n" + "  (lambda ((x i64)) -> i64 (if (and (>= x -1000) (< x 1000)) (+ x 1) 0)))\n" + "(def mk-id-lam () -> (fn (i64) i64) (lambda ((x i64)) x))\n" + "(def mk-mixed-lam () -> (fn (i64 str) i64) (lambda ((x i64) y) -> i64 x))\n" + "(def use-mixed-let () -> i64 (ensures (= result 1)) (let ((g (lambda ((x i64) y) -> i64 x))) 1))\n" + "(def mk-thread-lam () -> (fn (i64) i64)\n" + "  (lambda ((x i64)) -> i64 (if (and (>= x 0) (< x 100)) (->> x (+ 1)) 0)))\n" + "(def pair-val ((x i64)) -> (values i64 str) (values x \"ok\"))\n" + "(def use-bind-vc ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 1)))\n" + "  (bind ((n i64) (s str)) (pair-val x) (+ n 1)))\n" + "(def use-mvlet-mixed ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (< x 100)))\n" + "  (ensures (= result (+ x 2)))\n" + "  (mv-let (n (s str)) (pair-val x) (->> n (+ 2))))\n" + "(def divmod-v ((a i64) (b i64)) -> (values i64 i64)\n" + "  (requires (and (> b 0) (>= a 0) (< a 1000)))\n" + "  (values (/ a b) (mod a b)))\n" + "(def use-divmod ((a i64) (b i64)) -> i64\n" + "  (requires (and (> b 0) (< b 100) (>= a 0) (< a 1000)))\n" + "  (ensures (= result a))\n" + "  (bind ((q i64) (r i64)) (divmod-v a b) (+ (* q b) r)))\n" + "(def bind-opt-slot () -> i64\n" + "  (ensures (= result 10))\n" + "  (bind ((a i64) (b (? i64))) (values 10 nil) (if (null b) a (+ a b))))\n" + "(def cond-opt-fall ((x i64)) -> ((? i64) (or (null result) (> result 0)))\n" + "  (cond ((> x 0) x)))\n" + "(module t7m\n" + "  (export NumM wrap-m)\n" + "  (type NumM i64)\n" + "  (def (eff-m !e) ((g (fn (NumM) NumM !e)) (x NumM)) -> NumM !e x)\n" + "  (def wrap-m ((x NumM)) -> (tuple (? NumM) str)\n" + "    (bind ((a NumM) (s str)) (values x \"m\")\n" + "      (let ((f (lambda ((z NumM)) -> NumM z))) (vec a s)))))\n" + "(import t7m :as m7)\n" + "(def use-m7 ((x m7/NumM)) -> i64\n" + "  (ensures (= result 2))\n" + "  (vec-len (m7/wrap-m x)))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(def bad ((x ?)) -> i64 0)",
        "(def bad ((x (?))) -> i64 0)",
        "(def bad ((x (? i64 str))) -> i64 0)",
        "(def bad ((x (? !vec))) -> i64 0)",
        "(def bad ((x (? (!vec i64)))) -> i64 0)",
        "(type UV (!vec i64)) (def bad ((x (? UV))) -> i64 0)",
        "(type ? i64)",
        "(def bad ((x (? i64))) -> i64 (+ x 1))",
        "(def bad ((x (? i64))) -> bool (< x 10))",
        "(def bad ((x (? i64))) -> i64 x)",
        "(def bad ((b bool)) -> (? i64) b)",
        "(def bad ((x (? i64))) -> i64 (if (null x) (+ x 1) 0))",
        "(def bad ((x (? i64))) -> i64 (cond ((null x) (+ x 1)) (t 0)))",
        "(def bad ((v i64-vec) (i (? i64))) -> i64 (i64-vec-ref v i))",
        "(def bad ((v (? i64-vec))) -> i64 (i64-vec-len v))",
        "(def bad ((tp (? (tuple i64 str)))) -> i64 (vec-ref tp 0))",
        "(def bad () -> (? i64) (+ 1152921504606846975 1))",
        "(def bad ((tp tuple)) -> i64 0)",
        "(def bad ((tp (tuple))) -> i64 0)",
        "(def bad ((tp (tuple i64 !vec))) -> i64 0)",
        "(def bad ((tp (tuple (!vec i64)))) -> i64 0)",
        "(type UV (!vec i64)) (def bad ((tp (tuple i64 UV))) -> i64 0)",
        "(type tuple i64)",
        "(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp 2))",
        "(def bad ((tp (tuple i64 str))) -> i64 (vec-ref tp -1))",
        "(def bad ((tp (tuple i64 str)) (i i64)) -> i64 (requires (and (>= i 0) (< i 2))) (vec-ref tp i))",
        "(def bad ((tp (tuple i64 i64)) (i i64)) -> i64 (vec-ref tp i))",
        "(def bad () -> (tuple i64 str) (vec \"oops\" \"hi\"))",
        "(def bad () -> (tuple i64 str) #(\"oops\" \"hi\"))",
        "(def bad () -> (tuple i64 str) (vec 1))",
        "(def bad () -> (tuple i64 str) #(1 \"hi\" 3))",
        "(def bad ((tp (tuple i64 str))) -> i64 (ensures (= result 3)) (vec-len tp))",
        "(def bad () -> (tuple i64 str) (vec (+ 1152921504606846975 1) \"hi\"))",
        "(def bad-utd-tup ((v (vec i64))) -> (i64 (= result 0)) (bind ((tp (tuple i64 str))) (values (vec (vec-get-or v 0 0) \"hi\")) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
        "(def bad ((f future)) -> future f)",
        "(def bad ((f (future i64))) -> (future i64) f)",
        "(def bad ((f (? (future i64)))) -> i64 0)",
        "(def bad ((tp (tuple i64 (future str)))) -> i64 0)",
        "(def bad ((x i64)) -> i64 (force (future x)))",
        "(def bad ((x i64)) -> i64 (await (spawn-future x)))",
        "(def bad ((f (future))) -> i64 !actors 0)",
        "(def bad ((f (future i64 str))) -> i64 !actors 0)",
        "(def bad ((f (future !vec))) -> i64 !actors 0)",
        "(type UV (!vec i64)) (def bad ((f (future UV))) -> i64 !actors 0)",
        "(type future i64)",
        "(def bad ((g (fn (i64) i64 !e))) -> i64 0)",
        "(def bad ((g (fn (i64) i64 (!io !e)))) -> i64 0)",
        "(def bad ((x i64)) -> i64 !e x)",
        "(def (bad !e) ((g (fn (i64) i64 !other))) -> i64 0)",
        "(def (bad !e) ((x i64)) -> i64 !other x)",
        "(def bad ((g (fn (i64) i64 (!pure !io)))) -> i64 0)",
        "(def bad ((g (fn (i64) i64 (!pure)))) -> i64 0)",
        "(def bad ((g (fn (i64) i64 !vec))) -> i64 0)",
        "(def (bad !io) ((x i64)) -> i64 x)",
        "(def (bad !pure) ((x i64)) -> i64 x)",
        "(def (bad !vec) ((x i64)) -> i64 x)",
        "(def (bad !i64-vec) ((x i64)) -> i64 x)",
        "(def (bad !e !e) ((x i64)) -> i64 x)",
        "(def (bad !) ((x i64)) -> i64 x)",
        "(struct (S !e) (x i64))",
        "(data (D !e) (Mk (x i64)))",
        "(type (T !e) (fn (i64) i64 !e))",
        "(def (bad !e) ((x !e)) -> !e x)",
        "(def bad ((g (fn (i64) i64 !io))) -> (fn (i64) i64) g)",
        "(def (bad !e) ((x i64)) -> i64 !e (ensures (= result x)) x)",
        "(def (ef !e) ((x i64)) -> i64 !e x) (def bad ((x i64)) -> i64 (ef x))",
        "(def bad () -> i64 (let ((g (lambda ((v !vec)) 0))) 0))",
        "(def bad () -> i64 (let ((g (lambda ((v (!vec i64))) -> i64 0))) 0))",
        "(type UV (!vec i64)) (def bad () -> i64 (let ((g (lambda ((v UV)) -> i64 0))) 0))",
        "(def bad () -> i64 !io (let ((g (lambda ((v !vec)) 0))) 0))",
        "(def bad () -> (fn (i64) str) (lambda ((x i64)) -> str x))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (+ x 1)))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (/ x 0)))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64) (x str)) -> i64 x))",
        "(def bad () -> (fn (i64) i64) (lambda ((x i64)) -> i64))",
        "(def bad () -> i64 (let ((g (lambda ((f (future i64))) -> i64 0))) 0))",
        "(def bad () -> i64 (let ((g (lambda ((h (fn (i64) i64 !e))) -> i64 0))) 0))",
        "(def bad () -> (values) 0)",
        "(def bad () -> i64 (values))",
        "(def bad () -> (values i64 !vec) (values 1 nil))",
        "(def bad () -> i64 (bind ((v !vec)) (values nil) 0))",
        "(def bad () -> i64 (mv-let ((v (!vec i64))) (values nil) 0))",
        "(type UV (!vec i64)) (def bad () -> i64 (bind ((v UV)) (values 1) 0))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a str) (b i64)) (pair-v 1) b))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64)) (pair-v 1) a))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (b str) (c i64)) (pair-v 1) a))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad () -> i64 (bind ((a i64) (a str)) (pair-v 1) 0))",
        "(def pair-v ((x i64)) -> (values i64 str) (values x \"ok\")) (def bad ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (= result x)) (bind ((n i64) (s str)) (pair-v x) (+ n 1)))",
        "(def bad () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\"))",
        "(def bad ((x (values i64 i64))) -> i64 0)",
        "(struct SVal (x (values i64 i64)))",
        "(data DVal (MkV (x (values i64 i64))))",
        "(def bad ((x (? (values i64 i64)))) -> i64 0)",
        "(def bad ((x (tuple (values i64 i64)))) -> i64 0)",
        "(def bad ((x (vec (values i64 i64)))) -> i64 0)",
        "(def bad () -> i64 (bind ((a (values i64 i64))) (values 1) 0))",
        "(def bad () -> i64 (let ((g (lambda ((x (values i64 i64))) 0))) 0))",
        "(type PR (values i64 i64)) (def bad ((x PR)) -> i64 0)",
        "(type PR (values i64 i64)) (struct SPR (x PR))",
        "(def bad () -> i64 (let ((p (values 1 42))) 0))",
        "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (let ((p (pair-ii x))) 0))",
        "(def (id a) ((x a)) -> a x) (def bad () -> i64 (bind (a b) (id (values 1 42)) a))",
        "(def (id a) ((x a)) -> a x) (def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind (a b) (id (pair-ii x)) a))",
        "(def bad () -> i64 (match (values 1 42) (_ 0)))",
        "(def bad () -> i64 (case (values 1 42) (else 0)))",
        "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> i64 (bind ((a i64) (b i64)) (values (pair-ii x) 1) (+ a b)))",
        "(def pair-ii ((x i64)) -> (values i64 i64) (values x 42)) (def bad ((x i64)) -> (values i64 i64) (values (pair-ii x)))",
        "(def bad ((x i64)) -> (values i64 i64) (ensures (= 1 1)) (values x 42))",
        "(def c2-f1 ((tp (tuple i64 str))) -> (i64 (= result 0)) (if (> (vec-ref tp 0) 1152921504606846975) 1 0))",
        "(def c2-f2 ((tp (tuple i64 str))) -> (i64 (= result 1)) (if (equal (vec-ref tp 0) (vec-ref tp 0)) 1 0))",
        "(def c2-f3 ((tp (tuple i64 str))) -> i64 (fx+ (vec-ref tp 0) 0))",
        "(def c2-f4 ((tp (tuple (tuple i64 i64) str))) -> i64 (vec-len (vec-ref tp 0)))",
        "(def c2-f5 ((tp (tuple i64 i64)) (i i64)) -> (i64 (= result 0)) (requires (and (>= i 0) (< i 2))) (if (> (vec-ref tp i) 1152921504606846975) 1 0))",
        "(def take-t ((tp (tuple i64 str))) -> i64 (vec-len tp)) (def c2-ex-call ((v (vec i64))) -> i64 (take-t (vec (vec-get-or v 0 0) \"hi\")))",
        "(def c2-ex-ret ((v (vec i64))) -> (tuple i64 str) (vec (vec-get-or v 0 0) \"hi\"))",
        "(def c2-ex-ens ((tp (tuple i64 str))) -> (tuple i64 str) (ensures (equal (vec-ref result 0) (vec-ref result 0))) tp)",
        "(struct STup (tp (tuple i64 str))) (def c2-ex-struct-mk ((v (vec i64))) -> STup (make-STup (vec (vec-get-or v 0 0) \"hi\")))",
        "(struct STup (tp (tuple i64 str))) (def c2-ex-struct-get ((s STup)) -> i64 (vec-len (STup-tp s)))",
        "(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-ovf () -> i64 (take-opt (+ 1152921504606846975 1)))",
        "(def take-opt ((x (? i64))) -> i64 (if (null x) 0 x)) (def c3-utd-arg ((v (vec i64))) -> i64 (take-opt (vec-get-or v 0 0)))",
        "(def c3-utd-ret ((v (vec i64))) -> (? i64) (vec-get-or v 0 0))",
        "(def c3-utd-lam ((v (vec i64))) -> (fn () (? i64)) (lambda () -> (? i64) (vec-get-or v 0 0)))",
        "(struct SOpt (x (? i64))) (def c3-struct-ovf () -> SOpt (make-SOpt (+ 1152921504606846975 1)))",
        "(def c4-def () -> (values i64) (+ 1152921504606846975 1))",
        "(def c4-def-v () -> (values i64) (values (+ 1152921504606846975 1)))",
        "(def c4-lam () -> (fn () (values i64)) (lambda () -> (values i64) (+ 1152921504606846975 1)))",
        "(def c4-opt () -> (values (? i64)) (+ 1152921504606846975 1))",
        "(def c5-lam-exp () -> (fn () (values i64 str)) (lambda () -> (values i64 str) (values (+ 1152921504606846975 1) \"a\")))",
        "(def c5-lam-inf () -> i64 (let ((g (lambda () (values (+ 1152921504606846975 1) 0)))) 0))",
        "(def c5-lam-opt () -> (fn () (values (? i64) str)) (lambda () -> (values (? i64) str) (values (+ 1152921504606846975 1) \"a\")))",
        "(def (id-mv a) ((x a)) -> (values a i64) (values x 0)) (def c6-mv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (id-mv (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
        "(def (rmv a) ((n i64) (x a)) -> (values a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values x 0) (rmv (- n 1) x))) (def c6-rmv ((v (vec i64))) -> (i64 (= result 0)) (bind (m k) (rmv 1 (vec-get-or v 0 0)) (if (> m 1152921504606846975) 1 0)))",
        "(def (id-opt a) ((x a)) -> (? a) x) (def c6-opt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (id-opt (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
        "(def (ropt a) ((n i64) (x a)) -> (? a) (requires (>= n 0)) (decreases n) (if (= n 0) x (ropt (- n 1) x))) (def c6-ropt ((v (vec i64))) -> (i64 (= result 0)) (let ((o (ropt 1 (vec-get-or v 0 0)))) (if (null o) 0 (if (> o 1152921504606846975) 1 0))))",
        "(def (id-tup a) ((x a)) -> (tuple a i64) (vec x 0)) (def c6-tup ((v (vec i64))) -> (i64 (= result 0)) (let ((tp (id-tup (vec-get-or v 0 0)))) (if (> (vec-ref tp 0) 1152921504606846975) 1 0)))",
        "(def (rtup a) ((n i64) (x a)) -> (tuple a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (vec x 0) (rtup (- n 1) x))) (def c6-rtup ((v (vec i64))) -> (i64 (= result 2)) (vec-len (rtup 1 (vec-get-or v 0 0))))",
        "(def h1-bool () -> i64 (let ((g (lambda ((b bool)) b))) 0))",
        "(def h1-int () -> i64 (let ((g (lambda ((v (vec i64))) (vec-get-or v 0 0)))) 0))",
        "(def h1-mv () -> i64 (let ((g (lambda ((v (vec i64))) (values (vec-get-or v 0 0) 0)))) 0))",
        "(def h2-ret ((b (? bool))) -> (? bool) b)",
        "(def h2-eq ((b (? bool))) -> (i64 (= result 1)) (if (null b) 1 (if (eq b t) 1 (if b 0 1))))",
        "(struct SB (flag (? bool))) (def h2-st-ret ((s SB)) -> (? bool) (SB-flag s))",
        "(struct SB (flag (? bool))) (def h2-st-eq ((s SB)) -> (i64 (= result 1)) (let ((f (SB-flag s))) (if (null f) 1 (if (eq f t) 1 (if f 0 1)))))",
        "(struct SFut (f (future i64))) (def h3-s ((s SFut)) -> SFut s)",
        "(struct SFut (f (future i64))) (struct OuterF (s SFut)) (def h3-nested ((o OuterF)) -> OuterF o)",
        "(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-d ((d DFut)) -> DFut d)",
        "(data DFut (DFNone) (DFSome (f (future i64)))) (def h3-ctor () -> i64 (let ((d (DFNone))) 0))",
        "(module m2sh (def bad () -> i64 (let ((lambda 1)) (lambda 2))))",
        "(module m2sh2 (def bad () -> i64 (let ((bind 1)) (bind 2))))",
        "(def m3-pure-bare () -> i64 (let ((g (lambda ((x i64)) -> !vec x))) 0))",
        "(def m3-pure-param () -> i64 (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
        "(type UV (!vec i64)) (def m3-pure-alias () -> i64 (let ((g (lambda ((x i64)) -> UV x))) 0))",
        "(def m3-eff-bare () -> i64 !io (let ((g (lambda ((x i64)) -> !vec x))) 0))",
        "(def m3-eff-param () -> i64 !io (let ((g (lambda ((x i64)) -> (!vec i64) x))) 0))",
        "(type UV (!vec i64)) (def m3-eff-alias () -> i64 !io (let ((g (lambda ((x i64)) -> UV x))) 0))",
        "(def launder-v1 ((v (vec i64))) -> (values i64) (vec-get-or v 0 0)) (def bad-v1 ((v (vec i64))) -> (i64 (= result 0)) (if (> (launder-v1 v) 1152921504606846975) 1 0))",
        "(def launder-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (launder-mv (- n 1) v))) (def bad-mv ((v (vec i64))) -> (i64 (= result 0)) (bind ((x i64) (y i64)) (launder-mv 0 v) (if (> x 1152921504606846975) 1 0)))",
        "(def bad-lam-unann-param () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))",
        "(def bad-lam-unann-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    eq_m1 = xan_verify_opt_equiv("(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fx* x 2))", "(def opt-inc ((x (? i64))) -> i64 (requires (not (null x)) (>= x 0) (< x 100)) (fxshl x 1))")
    ok = ((head(eq_m1) if al_truthy(head(bad_r)) else None) if al_truthy(head(ok_r)) else None)
    return xan_st_report("t7-types-values-nullable-tuple-lambda-eff", ok, ((
        lambda v:
            ("defuns=" + str(al_at(v, 0)) + " specs=" + str(al_at(v, 1)) + " vcs=" + str(al_at(v, 3)) + " rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs)) + " equiv_m1=ok")
    )(tail(ok_r)) if al_truthy(ok) else (("positive suite failed: " + tail(ok_r)) if (head(ok_r) is None) else (("M1 equiv failed: " + tail(eq_m1)) if (head(eq_m1) is None) else tail(bad_r)))))

# Round-6 soundness & regression suite: intra-clause `(or ...)` V-05 bypass rejection, exact impure op names
# (`Node` ADT variant), n-ary subtraction, `(pair A B)` cons, bidirectional `if` ADT inference, empty `case` keys,
# `cond`/`case` list fallthrough, and multi-field nested `(or ...)` ADT exhaustiveness.
# !caps: (!io !try)
def xan_st_r6_soundness_and_regressions():
    ok_src = ("(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(def tree-leaf-p ((t0 (Tree i64))) -> i64 (ensures (or (= result 0) (= result 1))) (match t0 ((Leaf _) 1) ((Node _ _) 0)))\n" + "(type IntOp (fn (i64) i64))\n" + "(type BinOp (fn (i64 i64) i64))\n" + "(def keep-pair-fn ((f IntOp) (g BinOp)) -> (pair IntOp BinOp) (cons f g))\n" + "(def cond-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (cond ((> x 0) (list x))))\n" + "(def case-list ((x i64)) -> (list i64) (ensures (>= (len result) 0)) (case x (1 (list x)) (() (list 9))))\n" + "(data (OptR6 a) (NoneR6) (SomeR6 (v a)))\n" + "(def phantom-let ((x i64)) -> (OptR6 i64) (let ((o (if (> x 0) (NoneR6) (SomeR6 x)))) o))\n" + "(data ColR6 (RedR6) (GreenR6) (BlueR6))\n" + "(data WrapR6 (WrR6 (c ColR6) (n i64)))\n" + "(def wrap-score ((w WrapR6)) -> i64 (ensures (and (>= result 0) (<= result 2)))\n" + "  (match w ((WrR6 (or RedR6 GreenR6) n) :when (> n 0) 2) ((WrR6 (or RedR6 GreenR6) _) 1) ((WrR6 BlueR6 _) 0)))\n" + "(def sub3 ((a i64) (b i64) (c i64)) -> i64\n" + "  (requires (and (>= a 0) (<= a 100) (>= b 0) (<= b 100) (>= c 0) (<= c 100)))\n" + "  (ensures (= result (- (- a b) c))) (- a b c))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(data ColE (RedE) (BlueE)) (data (QuadE a) (MkQE (c a) (d ColE) (u i64) (v i64))) (def evil ((q (QuadE ColE))) -> i64 (ensures (= result 1)) (match q ((MkQE c _ _ _) (match (MkQE c (RedE) 1 0) ((or (MkQE RedE RedE x _) (MkQE BlueE RedE x _) (MkQE _ _ _ x)) x)))))",
        "(data ColE (RedE) (BlueE)) (data (TrioE a) (MkTE (c a) (u i64) (v i64))) (def evil2 ((tr (TrioE ColE))) -> i64 (ensures (= result 1)) (match tr ((MkTE c _ _) (match (MkTE c 1 0) ((or (MkTE RedE x _) (MkTE BlueE x _) (MkTE _ _ x)) x)))))",
        "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil3 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((or (MkBE RedE) (MkBE BlueE) _) 1)))",
        "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil4 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((MkBE (or RedE BlueE _)) 1)))",
        "(data ColR6 (RedR6) (GreenR6) (BlueR6)) (data WrapR6 (WrR6 (c ColR6) (n i64))) (def bad-wrap ((w WrapR6)) -> i64 (match w ((WrR6 (or RedR6 GreenR6) _) 1)))"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    ok = (head(bad_r) if al_truthy(head(ok_r)) else None)
    return xan_st_report("r6-soundness-and-regressions", ok, ((
        lambda v:
            ("defuns=" + str(al_at(v, 0)) + " specs=" + str(al_at(v, 1)) + " rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs)))
    )(tail(ok_r)) if al_truthy(ok) else (("positive suite failed: " + str(tail(ok_r))) if (head(ok_r) is None) else tail(bad_r))))

# Verify typed let/let*/par-let bindings (plain, !unique, with-arena, aliased, and module-qualified) and reject invalid let types.
# !caps: (!io !try)
def xan_st_typed_lets():
    ok_src = ("(type Pos i64)\n" + "(def (typed-id a) ((x a)) -> a (let (((y a) x)) y))\n" + "(def typed-let-any () -> i64 (let (((unused any) (typed-id 1))) 0))\n" + "(module tm\n" + "  (export wrap-id Box)\n" + "  (struct Box (v i64))\n" + "  (def wrap-id ((n i64 (>= n 0))) -> (i64 (>= result 0))\n" + "    (let (((a i64) n)) a)))\n" + "(module tm2\n" + "  (import tm)\n" + "  (export gid gid-imp)\n" + "  (struct a (x i64))\n" + "  (def (gid a) ((v a)) -> a\n" + "    (let (((y a) v)) y))\n" + "  (def (gid-imp Box) ((v Box)) -> Box\n" + "    (if t (let* (((y Box) v)) y) v)))\n" + "(import tm)\n" + "(import tm2)\n" + "(def typed-let-mod-gen ((n i64)) -> (i64 (= result n))\n" + "  (gid-imp (gid n)))\n" + "(def typed-let-i64 ((n i64 (and (>= n 0) (<= n 1000)))) -> (i64 (>= result 1))\n" + "  (let (((a Pos) (+ n 1)))\n" + "    (let* (((b i64) (+ a 1)))\n" + "      (par-let (((c i64) a) ((d i64) b))\n" + "        (+ (wrap-id c) (- d b))))))\n" + "(def arena-typed-let ((n i64 (and (>= n 1) (<= n 1024)))) -> (i64 (= result n))\n" + "  (with-arena\n" + "    (let* (((v0 !i64-vec) (i64-vec-make n 0))\n" + "           ((v1 !i64-vec) (i64-vec-set v0 0 42)))\n" + "      (i64-vec-len v1))))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(def f () (let (((x i64) \"bad\")) 0))",
        "(def f () -> i64 (let (((x i64) \"bad\")) 0))",
        "(def f () -> i64 (let* (((x i64) 1) ((x str) x)) 0))",
        "(def f () -> i64 (par-let (((x i64) 1) ((y str) 2)) x))",
        "(def f ((n i64)) -> i64 (let (((x NoSuchType) n)) x))",
        "(def f ((v (vec i64))) -> i64 (let (((x (!vec !vec)) v)) 0))",
        "(def f ((n i64)) -> i64 (let (((x i64 extra) n)) x))"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    ok = (head(bad_r) if al_truthy(head(ok_r)) else None)
    return xan_st_report("typed-let-bindings", ok, (("typed let/let*/par-let/!unique/with-arena proved, invalid let types and RHS mismatches rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs))) if al_truthy(ok) else (("valid typed-let suite failed: " + str(tail(ok_r))) if (head(ok_r) is None) else tail(bad_r))))

# Verify Wave-8 verifier bug fixes: unguarded def (values ...), bare lambda params, unannotated lambda returns,
# effectful typed-let auditing, T7 --equiv-orig (values/tuple/fn/!e), and (? T) cond/and/or narrowing.
# !caps: (!io !try)
def xan_st_w8_bug_fixes():
    ok_src = ("(def good-1v ((x i64)) -> (values i64) (requires (< x 100)) (values (+ x 1)))\n" + "(def good-mv ((x i64)) -> (values i64 str) (values x \"ok\"))\n" + "(def good-lam-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () -> (values i64 i64) (values (vec-get-or v 0 0) 0)))\n" + "(def mk-typed () -> (fn (i64) i64) (lambda ((x i64)) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))\n" + "(def mk-valid-unann () -> (fn (i64) i64) (lambda ((x i64)) (fx+ x 0)))\n" + "(def eff-shadow () -> i64 !io (let (((lambda (fn (i64) i64)) (lambda ((z i64)) -> i64 z))) (lambda 2)))\n" + "(def f-cond-opt ((x i64)) -> (? i64) (cond ((> x 0) x)))\n" + "(def f-and-val ((x (? i64))) -> bool (and (not (null x)) (> x 0)))\n" + "(def f-or-val ((x (? i64))) -> bool (or (null x) (> x 0)))\n" + "(def f-or-cond ((x (? i64))) -> i64 (if (or (null x) (> x 0)) 1 0))\n" + "(def f-or-else ((x (? i64)) (y (? i64))) -> i64 (if (or (null x) (null y)) 0 (if (and (< x 100) (< y 100) (> x -100) (> y -100)) (+ x y) 0)))\n")
    ok_r = xan_verify_source(ok_src)
    bad_srcs = [
        "(def prove-false-1v ((v (vec i64))) -> (values i64) (ensures (<= result 1152921504606846975)) (values (vec-get-or v 0 0)))",
        "(def rec-mv ((n i64) (v (vec i64))) -> (values i64 i64) (requires (>= n 0)) (decreases n) (if (= n 0) (values (vec-get-or v 0 0) 0) (rec-mv (- n 1) v)))",
        "(def bad-def-mv ((v (vec i64))) -> (values i64 str) (values (vec-get-or v 0 0) \"ok\"))",
        "(def mk-bad () -> (fn (i64) i64) (lambda (x) -> i64 (if (> x 1152921504606846975) (/ 1 0) (fx+ x 0))))",
        "(def mk-bad-fx () -> (fn (i64) i64) (lambda (x) -> i64 (fx+ x 0)))",
        "(def mk-bad-tup () -> (fn ((tuple i64 str)) i64) (lambda (tp) -> i64 (if (= (vec-len tp) 2) 0 (/ 1 0))))",
        "(def mk-bad-ret ((v (vec i64))) -> (fn () i64) (lambda () (vec-get-or v 0 0)))",
        "(def mk-bad-ret-mv ((v (vec i64))) -> (fn () (values i64 i64)) (lambda () (values (vec-get-or v 0 0) 0)))",
        "(def eff-bad () -> i64 !io (let (((x i64) (lambda ((v !vec)) -> !vec v))) 0))",
        "(def eff-bad-star () -> i64 !io (let* (((x i64) 1) ((y i64) (lambda ((v !vec)) -> i64 0))) 0))",
        "(def bad-opt-bool ((b (? bool))) -> bool (and (not (null b)) (equal b t)))",
        "(def bad-shadow-null ((x (? i64))) -> bool (let ((null (lambda ((z (? i64))) -> bool nil))) (and (not (null x)) (> x 0))))",
        "(def bad-or-bool ((b (? bool))) -> bool (or (null b) (equal b t)))"
    ]
    bad_r = xan_st_all_rejected(bad_srcs, 0)
    eq1 = xan_verify_opt_equiv("(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))", "(def f-val ((n i64)) -> (values i64 str) (values n \"ok\"))\n(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"ok\"))")
    eq2 = xan_verify_opt_equiv("(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))", "(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 n))")
    eq3 = xan_verify_opt_equiv("(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))", "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e n)")
    eq_bad1 = xan_verify_opt_equiv("(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))", "(def f-val ((n i64)) -> (values i64 str) (values (fx+ n 1) \"ok\"))")
    eq_bad2 = xan_verify_opt_equiv("(def f-tup ((n i64)) -> (tuple i64 str) (vec (fx+ n 0) \"ok\"))", "(def f-tup ((n i64)) -> (tuple i64 str) (vec n \"bad\"))")
    eq_bad3 = xan_verify_opt_equiv("(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 0)))", "(def lam-f ((n i64)) -> (fn (i64) i64) (lambda ((x i64)) -> i64 (fx+ n 1)))")
    eq_bad4 = xan_verify_opt_equiv("(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))", "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 1))")
    eq_bad5 = xan_verify_opt_equiv("(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g (fx+ n 0)))", "(def (eff-imp !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall g n))")
    eq_bad6 = xan_verify_opt_equiv("(type Foo i64)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 0))", "(type Foo any)\n(def (f !e) ((n i64)) -> (fn (i64) i64) !e (lambda ((x Foo)) -> i64 (if (> x 1152921504606846975) (/ 1 0) 0)))")
    eq_ok = (
        (
            (
                (
                    al_bool((head(eq_bad1) is None)) and
                    (
                        al_bool((head(eq_bad2) is None)) and
                        (
                            al_bool((head(eq_bad3) is None)) and
                            (
                                al_bool((head(eq_bad4) is None)) and
                                (al_bool((head(eq_bad5) is None)) and al_bool((head(eq_bad6) is None)))
                            )
                        )
                    )
                )
                if al_truthy(head(eq3))
                else None
            )
            if al_truthy(head(eq2))
            else None
        )
        if al_truthy(head(eq1))
        else None
    )
    ok = ((eq_ok if al_truthy(head(bad_r)) else None) if al_truthy(head(ok_r)) else None)
    return xan_st_report("w8-bug-fixes", ok, (("positive=ok rejected=" + str(tail(bad_r)) + "/" + str(xan_proper_list_len(bad_srcs)) + " equiv_valid=3/3 equiv_bad_rejected=6/6") if al_truthy(ok) else (("positive suite failed: " + str(tail(ok_r))) if (head(ok_r) is None) else (tail(bad_r) if (head(bad_r) is None) else (("eq1 failed: " + str(tail(eq1))) if (head(eq1) is None) else (("eq2 failed: " + str(tail(eq2))) if (head(eq2) is None) else (("eq3 failed: " + str(tail(eq3))) if (head(eq3) is None) else "an invalid T7 equivalence was unexpectedly accepted")))))))

# Execute all 17 built-in self-test suites (kernel forgeries, contracts, ADTs, modules, gaps, hardening, equiv, reader,
# CG, or-hygiene, W2 aliases/poly containers, types-audit soundness, else/or patterns, T7 types/effects, R6 soundness, typed let bindings, W8 fixes).
# !caps: (!io !try)
def xan_run_self_test():
    t0 = sys_time_ns()
    p1 = xan_st_kernel_forgeries()
    p2 = xan_st_contracts()
    p3 = xan_st_rec_adt()
    p4 = xan_st_modules_laws_parity()
    p5 = xan_st_int_gaps()
    p6 = xan_st_hardening()
    p7 = xan_st_opt_equiv()
    p8 = xan_st_reader()
    p9 = xan_st_call_graph()
    p10 = xan_st_r5_or_hygiene()
    p11 = xan_st_w2_aliases_poly_containers()
    p12 = xan_st_types_audit_soundness()
    p13 = xan_st_else_or_patterns()
    p14 = xan_st_t7_types()
    p15 = xan_st_r6_soundness_and_regressions()
    p16 = xan_st_typed_lets()
    p17 = xan_st_w8_bug_fixes()
    ok = (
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
                                                        (((p17 if al_truthy(p16) else None) if al_truthy(p15) else None) if al_truthy(p14) else None)
                                                        if al_truthy(p13)
                                                        else None
                                                    )
                                                    if al_truthy(p12)
                                                    else None
                                                )
                                                if al_truthy(p11)
                                                else None
                                            )
                                            if al_truthy(p10)
                                            else None
                                        )
                                        if al_truthy(p9)
                                        else None
                                    )
                                    if al_truthy(p8)
                                    else None
                                )
                                if al_truthy(p7)
                                else None
                            )
                            if al_truthy(p6)
                            else None
                        )
                        if al_truthy(p5)
                        else None
                    )
                    if al_truthy(p4)
                    else None
                )
                if al_truthy(p3)
                else None
            )
            if al_truthy(p2)
            else None
        )
        if al_truthy(p1)
        else None
    )
    ms = xan_format_ms((sys_time_ns() - t0))
    print((("SELF-TEST ALL PASSED in " if al_truthy(ok) else "SELF-TEST FAILED in ") + ms + " ms"))
    if al_truthy(ok):
        return 0
    else:
        return 1

# CLI Argument Parsing & Exported Entrypoint
# Print CLI usage and summary for alien-verify.
# !caps: !io
def xan_print_help():
    print("Usage: alien-verify --file <path> [--equiv-orig <orig.aln>] [--json] [--stats] | --self-test | --help")
    print("  Pure-Alien certifying formal verifier (0 Lean, 0 Python, 0 libc).")
    print("  Checks purity, caps, types, match exhaustiveness, contracts, termination, laws &")
    print("  optimizer equivalence via an untrusted LIA/CC/poly solver gated by an independent kernel.")
    return 0

# Parse CLI flags (--file, --equiv-orig, --json, --stats, --self-test, --help) into an options map.
def xan_parse_args(args: XanStrList, opts: dict[str, Any]) -> XanResPair:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xan_parse_args(rest, map_put(opts, "help", True))
        elif al_equal(a, "--self-test"):
            return xan_parse_args(rest, map_put(opts, "self-test", True))
        elif al_equal(a, "--json"):
            return xan_parse_args(rest, map_put(opts, "json", True))
        elif al_equal(a, "--stats"):
            return xan_parse_args(rest, map_put(opts, "stats", True))
        elif al_equal(a, "--file"):
            if (rest is None):
                return cons(None, "--file requires a path")
            else:
                return xan_parse_args(tail(rest), map_put(opts, "file", head(rest)))
        elif al_equal(a, "--equiv-orig"):
            if (rest is None):
                return cons(None, "--equiv-orig requires a path")
            else:
                return xan_parse_args(tail(rest), map_put(opts, "equiv-orig", head(rest)))
        else:
            return xan_err_cat("unknown argument: ", a)

# Exported CLI entrypoint dispatching help, self-test, single-file verification, and --equiv-orig equivalence modes.
# !caps: (!io !fs-ro !try)
def xa_cli_main():
    t0 = sys_time_ns()
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xan_print_help()
    else:
        pr = xan_parse_args(args, {})
        if (head(pr) is None):
            return xan_err(tail(pr))
        else:
            opts = tail(pr)
            if al_truthy(al_map_get_or(opts, "help", None)):
                return xan_print_help()
            elif al_truthy(al_map_get_or(opts, "self-test", None)):
                return xan_run_self_test()
            else:
                fp = al_map_get_or(opts, "file", None)
                orig_fp = al_map_get_or(opts, "equiv-orig", None)
                if (fp is None):
                    return xan_err("missing --file <path> (or --self-test)")
                elif (not al_truthy(xan_regular_file_p(fp))):
                    return xan_err(("input file not found: " + fp))
                elif ((not (orig_fp is None)) and (not al_truthy(xan_regular_file_p(orig_fp)))):
                    return xan_err(("original file not found: " + orig_fp))
                elif (not (orig_fp is None)):
                    orig_src = read_file(orig_fp)
                    opt_src = read_file(fp)
                    er = xan_verify_opt_equiv(orig_src, opt_src)
                    ms = xan_format_ms((sys_time_ns() - t0))
                    if (head(er) is None):
                        if al_truthy(opts.get("json")):
                            print(("{\"ok\":false,\"stage\":\"verify-native-equiv\",\"orig\":" + xan_json_str(orig_fp) + ",\"file\":" + xan_json_str(fp) + ",\"error\":" + xan_json_str(tail(er)) + ",\"ms\":" + ms + "}"))
                            return 1
                        else:
                            return xan_err(tail(er))
                    else:
                        v = tail(er)
                        dcnt = al_at(v, 0)
                        rwcnt = al_at(v, 1)
                        vcnt = al_at(v, 2)
                        ccnt = al_at(v, 3)
                        if al_truthy(opts.get("json")):
                            print(("{\"ok\":true,\"stage\":\"verify-native-equiv\",\"orig\":" + xan_json_str(orig_fp) + ",\"file\":" + xan_json_str(fp) + ",\"defuns\":" + str(dcnt) + ",\"rewritten\":" + str(rwcnt) + ",\"vcs\":" + str(vcnt) + ",\"kernel_certs\":" + str(ccnt) + ",\"ms\":" + ms + "}"))
                        else:
                            print(("VERIFY-NATIVE-EQUIV OK defuns=" + str(dcnt) + " rewritten=" + str(rwcnt) + " vcs=" + str(vcnt) + " kernel_certs=" + str(ccnt) + " ms=" + ms))
                        return 0
                else:
                    src = read_file(fp)
                    vr = xan_verify_source(src)
                    ms = xan_format_ms((sys_time_ns() - t0))
                    if (head(vr) is None):
                        if al_truthy(opts.get("json")):
                            print(("{\"ok\":false,\"stage\":\"verify-native\",\"file\":" + xan_json_str(fp) + ",\"error\":" + xan_json_str(tail(vr)) + ",\"ms\":" + ms + "}"))
                            return 1
                        else:
                            return xan_err(tail(vr))
                    else:
                        v = tail(vr)
                        dcnt = al_at(v, 0)
                        scnt = al_at(v, 1)
                        lcnt = al_at(v, 2)
                        vcnt = al_at(v, 3)
                        ccnt = al_at(v, 4)
                        if al_truthy(opts.get("json")):
                            print(("{\"ok\":true,\"stage\":\"verify-native\",\"file\":" + xan_json_str(fp) + ",\"backend\":\"native\",\"defuns\":" + str(dcnt) + ",\"specs\":" + str(scnt) + ",\"laws\":" + str(lcnt) + ",\"vcs\":" + str(vcnt) + ",\"kernel_certs\":" + str(ccnt) + ",\"ms\":" + ms + "}"))
                        else:
                            print(("VERIFY-NATIVE OK defuns=" + str(dcnt) + " specs=" + str(scnt) + " laws=" + str(lcnt) + " vcs=" + str(vcnt) + " kernel_certs=" + str(ccnt) + " ms=" + ms))
                        return 0

