# [Alien pure view (python) | 996 fns, 0 structs | 83 effectful]
# effects: sys-exec=41, spawn=1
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

# Hygienic 3-way language dispatch (evaluates lang once): py | js/ts | rust.
# macro
def xar_lang_case(lang, py_expr, js_expr, rs_expr):
    return [sym("let"), [[sym("lang#"), lang]], [sym("if"), [sym("equal"), sym("lang#"), "py"], py_expr, [sym("if"), [sym("or"), [sym("equal"), sym("lang#"), "js"], [sym("equal"), sym("lang#"), "ts"]], js_expr, rs_expr]]]

# Discovered pure macro (via alien-fmt --discover-macros)
# Two-way string-equality shorthand used across dispatch checks to avoid repeating `equal`.
# macro
def xar_str_eq2(x, a, b):
    return [sym("or"), [sym("equal"), x, a], [sym("equal"), x, b]]

# Hygienic multi-substring assertion helper (evaluates hay once).
# macro
def xar_has_all_in(h, *needles):
    if (needles is None):
        return [sym("not"), None]
    elif (tail(needles) is None):
        return [sym("xar-str-contains-p"), h, head(needles)]
    else:
        return [sym("and"), [sym("xar-str-contains-p"), h, head(needles)], [sym("xar-has-all-in"), h, *tail(needles)]]

# Evaluate the haystack once and assert that every listed substring appears in it.
# macro
def xar_has_all(hay, *needles):
    if (needles is None):
        return [sym("progn"), hay, [sym("not"), None]]
    else:
        return [sym("let"), [[sym("h#"), hay]], [sym("xar-has-all-in"), sym("h#"), *needles]]

# Self-test parse-and-report wrapper (single-eval, 0-body safe).
# macro
def xar_with_parsed(label, forms_var, src_expr, *body):
    bforms = ([None] if (body is None) else body)
    return [sym("let"), [[sym("lbl#"), label], [sym("pres#"), [sym("xar-parse-lisp"), src_expr]]], [sym("if"), [sym("null"), [sym("car"), sym("pres#")]], [sym("xar-st-report"), sym("lbl#"), None, [sym("cdr"), sym("pres#")]], [sym("let"), [[forms_var, [sym("cdr"), sym("pres#")]]], *bforms]]]

# Write rendered py/js to temp dir, validate with python3/node, unlink, run body.
# macro
def xar_with_py_js_check(td, stem, py_out, js_out, py_ok, py_err, js_ok, js_err, *body):
    bforms = ([None] if (body is None) else body)
    return [sym("let*"), [[sym("td#"), td], [sym("stem#"), stem], [sym("pyo#"), py_out], [sym("jso#"), js_out], [sym("pyp#"), [sym("xar-path-join"), sym("td#"), [sym("cat"), sym("stem#"), ".py"]]], [sym("jsp#"), [sym("xar-path-join"), sym("td#"), [sym("cat"), sym("stem#"), ".js"]]]], [sym("progn"), [sym("write-file"), sym("pyp#"), sym("pyo#")], [sym("write-file"), sym("jsp#"), sym("jso#")], [sym("bind"), [py_ok, py_err], [sym("xar-validate-py"), sym("pyp#")], [sym("bind"), [js_ok, js_err], [sym("xar-validate-js"), sym("jsp#")], [sym("progn"), [sym("xar-safe-unlink"), sym("pyp#")], [sym("xar-safe-unlink"), sym("jsp#")], *bforms]]]]]

# Shared type aliases for common renderer containers and pure higher-order callbacks.
type XarStrList = list[str]

type XarStrSet = dict[str, bool]

type XarStrMap = dict[str, str]

type XarParseRes = tuple[bool, Any]

type XarMapFn[A, B] = Callable[[A], B]

type XarPred[A] = Callable[[A], bool]

# Write rendered output bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
# !caps: !io
def xar_write_stdout(s: str):
    if al_num_eq(al_len(s), 0):
        return None
    else:
        return write_stdout(s)

# Write a diagnostic directly to stderr (fd 2), never falling back to stdout.
# !caps: !io
def xar_write_stderr(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, -1), 10):
        return print_err(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print_err(s)

# Emit a prefixed `alien-render: error:` message to stderr and return CLI exit code 1.
# !caps: (!io !fs)
def xar_err(msg: str) -> int:
    xar_write_stderr(("alien-render: error: " + msg + "\n"))
    return 1

# Tail-recursive `rev-append` prepending reversed list elements onto an existing tail without stack
# growth.
def xar_rev_append[A](rxs: list[A], tail_2):
    if (rxs is None):
        return tail_2
    else:
        return xar_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Tail-recursive list concatenation built on `xar-rev-append` for pure-by-default stack safety.
def xar_append_fast[A](xs: list[A], ys: list[A]) -> list[A]:
    return xar_rev_append(reverse(xs), ys)

# Tail-recursively apply a pure transform function to every element of a list.
def xar_map_list_loop[A, B](xs: list[A], f: XarMapFn[A, B], acc: list[B]) -> list[B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xar_map_list_loop(tail(xs), f, cons(f(head(xs)), acc))

# Map a pure checked function over a list preserving element order.
def xar_map_list[A, B](xs: list[A], f: XarMapFn[A, B]) -> list[B]:
    return xar_map_list_loop(xs, f, None)

# Check whether a pure predicate holds for every element of a list.
def xar_all_p[A](xs: list[A], pred: XarPred[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xar_all_p(tail(xs), pred)
    else:
        return None

# Tail-recursive accumulator measuring a proper list's length, returning -1 if a dotted tail is
# encountered.
def xar_proper_list_len_loop(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xar_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Return the length of a proper list, or -1 for improper/dotted lists.
def xar_proper_list_len(xs):
    return xar_proper_list_len_loop(xs, 0)

# Predicate checking that a value is nil or a nil-terminated proper list.
def xar_proper_list_p(xs):
    return al_bool((xar_proper_list_len(xs) >= 0))

# Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
# !caps: !io
def xar_ms_since(t0):
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return al_div(dt, 1000000)

# Format a nanosecond duration as rounded milliseconds with one decimal digit (e.g. `12.3`).
def xar_format_ms(dt_ns):
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Return true if a path exists on disk and is not a directory.
# !caps: !fs-ro
def xar_regular_file_p(path):
    st = sys_stat(path)
    return (al_bool((not (st is None))) and al_bool((not al_truthy(nth(3, st)))))

# Unlink a temporary file only if the path is non-nil and refers to an existing regular file.
# !caps: !fs
def xar_safe_unlink(path):
    if ((not (path is None)) and al_truthy(xar_regular_file_p(path))):
        return sys_unlink(path)
    else:
        return None

# Join a directory prefix and child path with `/`, avoiding duplicate slashes.
def xar_path_join(dir: str, name: str) -> str:
    if al_num_eq(al_len(dir), 0):
        return name
    elif al_num_eq(al_at(dir, al_wrap((al_len(dir) - 1))), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Tail-recursively count newline bytes in a buffer using SSE2 `bytes-find-byte`.
def xar_count_lines_loop(s: str, i: int, n: int, acc: int) -> int:
    hit = bytes_find_byte(s, i, 10)
    if (hit < 0):
        return acc
    else:
        return xar_count_lines_loop(s, al_wrap((hit + 1)), n, al_wrap((acc + 1)))

# Count logical lines in a rendered source string, counting a final unterminated line as one.
def xar_count_lines(s: str) -> int:
    n = al_len(s)
    if al_num_eq(n, 0):
        return 0
    else:
        nls = xar_count_lines_loop(s, 0, n, 0)
        if al_num_eq(al_at(s, al_wrap((n - 1))), 10):
            return nls
        else:
            return al_wrap((nls + 1))

# Return true if a haystack byte string contains the given substring.
def xar_str_contains_p(hay: str, needle: str) -> bool:
    if al_num_eq(al_len(needle), 0):
        return True
    else:
        return al_bool((string_find(hay, needle, 0) >= 0))

# Build a run of spaces in 8-space chunks for deep indentation levels beyond the precomputed cache.
def xar_spaces_loop(n: int, acc: XarStrList) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 8):
        return xar_spaces_loop(al_wrap((n - 8)), cons("        ", acc))
    else:
        return xar_spaces_loop(al_wrap((n - 1)), cons(" ", acc))

# Return 4-space indentation for Python and Rust output, fast-pathing nesting depths 0..6.
def xar_indent(lvl: int) -> str:
    __xar_case_k = lvl
    if al_equal(__xar_case_k, 0):
        return ""
    elif al_equal(__xar_case_k, 1):
        return "    "
    elif al_equal(__xar_case_k, 2):
        return "        "
    elif al_equal(__xar_case_k, 3):
        return "            "
    elif al_equal(__xar_case_k, 4):
        return "                "
    elif al_equal(__xar_case_k, 5):
        return "                    "
    elif al_equal(__xar_case_k, 6):
        return "                        "
    else:
        return xar_spaces_loop(al_wrap((lvl * 4)), None)

# Return 2-space indentation for JS/TS output, fast-pathing nesting depths 0..6.
def xar_indent2(lvl: int) -> str:
    __xar_case_k = lvl
    if al_equal(__xar_case_k, 0):
        return ""
    elif al_equal(__xar_case_k, 1):
        return "  "
    elif al_equal(__xar_case_k, 2):
        return "    "
    elif al_equal(__xar_case_k, 3):
        return "      "
    elif al_equal(__xar_case_k, 4):
        return "        "
    elif al_equal(__xar_case_k, 5):
        return "          "
    elif al_equal(__xar_case_k, 6):
        return "            "
    else:
        return xar_spaces_loop(al_wrap((lvl * 2)), None)

# Select 2-space indentation for JS/TS and 4-space indentation for Python/Rust.
def xar_lang_indent(lang: str, lvl: int) -> str:
    if al_truthy(xar_str_eq2(lang, "js", "ts")):
        return xar_indent2(lvl)
    else:
        return xar_indent(lvl)

# Convert a 0..15 nibble into its lowercase ASCII hexadecimal byte.
def xar_hex_nibble(v: int) -> str:
    if (v < 10):
        return bytes_byte(al_wrap((48 + v)))
    else:
        return bytes_byte(al_wrap((87 + v)))

# Escape quotes, backslashes, and ASCII control bytes for double-quoted target string literals.
def xar_escape_ctrl(cc: int) -> str:
    __xar_case_k = cc
    if al_equal(__xar_case_k, 10):
        return "\\n"
    elif al_equal(__xar_case_k, 13):
        return "\\r"
    elif al_equal(__xar_case_k, 9):
        return "\\t"
    elif al_equal(__xar_case_k, 34):
        return "\\\""
    elif al_equal(__xar_case_k, 92):
        return "\\\\"
    else:
        return ("\\x" + xar_hex_nibble(((cc >> 4) & 15)) + xar_hex_nibble((cc & 15)))

# Tail-recursively slice and escape a byte string into a double-quoted host string literal.
def xar_escape_str_loop(s: str, i: int, n: int, seg: int, acc: XarStrList) -> str:
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(cons("\"", reverse(cons("\"", acc2))))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32) or al_num_eq(cc, 127)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_escape_ctrl(cc), acc2))
        else:
            return xar_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc)

# Render an Alien string as a double-quoted literal with standard escapes for quotes, backslashes,
# and control bytes.
def xar_escape_str(s: str) -> str:
    return xar_escape_str_loop(s, 0, al_len(s), 0, None)

# ---- non-UTF-8 string bytes -------------------------------------------------------------------------------------
# Alien strings are byte strings. Python/JS/TS/Rust source must be valid UTF-8, so every byte of the rendered text that
# is not part of a well-formed UTF-8 sequence is written as an escape: Python/JS/TS use the surrogateescape convention
# the views' al_* helpers already assume (byte 0xB -> U+DC<B>, `\udcXX`); Rust (str literals cannot hold raw bytes)
# uses U+FFFD (`\u{FFFD}`), a documented lossy view. Well-formed sequences pass through untouched.
# Verify that a byte at the given index is in bounds and within an inclusive UTF-8 byte range.
def xar_cont_p(s, i, n, lo, hi):
    return (al_bool((i < n)) and (al_bool((al_at(s, i) >= lo)) and al_bool((al_at(s, i) <= hi))))

# Return the valid UTF-8 sequence length (1..4) starting at the current offset, or 0 for
# ill-formed/surrogate/overlong bytes.
def xar_utf8_seq_len(s, i, n):
    c = al_at(s, i)
    if (c < 128):
        return 1
    elif ((c >= 194) and (c <= 223)):
        if al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)):
            return 2
        else:
            return 0
    elif al_num_eq(c, 224):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 160, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 237):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 159)) and al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif ((c >= 225) and (c <= 239)):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 240):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 144, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif ((c >= 241) and (c <= 243)):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif al_num_eq(c, 244):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 143)) and al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) and al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    else:
        return 0

# Format an isolated non-UTF-8 byte as `\udcXX` surrogateescape (Py/JS/TS) or `\u{FFFD}` (Rust).
def xar_bad_byte_esc(c, lang):
    if al_equal(lang, "rust"):
        return "\\u{FFFD}"
    else:
        return ("\\udc" + xar_hex_nibble(((c >> 4) & 15)) + xar_hex_nibble((c & 15)))

# SWAR fast-path scanning 4 bytes at a time with `0x80808080` to skip pure-ASCII spans in string literals.
def xar_ascii_scan4(s, i, lim):
    if (i > lim):
        return i
    elif al_num_eq((bytes_u32_at(s, i) & 2155905152), 0):
        return xar_ascii_scan4(s, al_wrap((i + 4)), lim)
    else:
        return i

# Find the first non-ASCII byte (>= 128) at or after `i` by combining 4-byte SWAR scanning with a scalar tail scan.
def xar_find_non_ascii(s, i, n):
    i0 = xar_ascii_scan4(s, i, al_wrap((n - 4)))
    return xar_find_non_ascii_tail(s, i0, n)

# Finish scanning for a byte >= 128 one byte at a time after `xar-ascii-scan4` stops at a high bit or the final <4 bytes.
def xar_find_non_ascii_tail(s, i, n):
    if (i >= n):
        return n
    elif (al_at(s, i) >= 128):
        return i
    else:
        return xar_find_non_ascii_tail(s, al_wrap((i + 1)), n)

# Tail-recursively pass valid UTF-8 spans through verbatim while escaping every ill-formed byte.
def xar_fix_bytes_loop(s, i, n, seg, lang, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(seg, 0)):
            return s
        else:
            return bytes_concat(reverse((cons(al_sub(s, seg, n), acc) if (n > seg) else acc)))
    else:
        c = al_at(s, i)
        if (c < 128):
            return xar_fix_bytes_loop(s, xar_find_non_ascii(s, al_wrap((i + 1)), n), n, seg, lang, acc)
        else:
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_fix_bytes_loop(s, al_wrap((i + k)), n, seg, lang, acc)
            else:
                return xar_fix_bytes_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), lang, cons(xar_bad_byte_esc(c, lang), (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))

# Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence.
def xar_fix_bytes(s, lang):
    n = al_len(s)
    p = xar_find_non_ascii(s, 0, n)
    if (p >= n):
        return s
    else:
        return xar_fix_bytes_loop(s, p, n, 0, lang, None)

# Tail-recursively populate a unique map-backed membership set from a list of keys.
# !unique: m: (!map a bool), -> (!map a bool)
def xar_list_to_set_loop[A](xs: list[A], m: dict[A, bool]) -> dict[A, bool]:
    if (xs is None):
        return m
    else:
        return xar_list_to_set_loop(tail(xs), map_put(m, head(xs), True))

# Convert a list of keys into an O(1)-lookup map set.
def xar_list_to_set[A](xs: list[A]) -> dict[A, bool]:
    return xar_list_to_set_loop(xs, {})

# Tail-recursively copy vector elements from back to front into a cons list.
def xar_vec_to_list_loop[A](v: list[A], i: int, acc: list[A]) -> list[A]:
    if (i < 0):
        return acc
    else:
        return xar_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_at(v, i), acc))

# Convert a vector into a proper list preserving element order.
def xar_vec_to_list[A](v: list[A]) -> list[A]:
    return xar_vec_to_list_loop(v, al_wrap((al_len(v) - 1)), None)

# Collapse whitespace (including UTF-8 U+2028/U+2029) and truncate to 120 bytes for `--annotate`
# comments.
def xar_compact_str_loop(s, i, n, seg, acc, last_ws):
    if ((i >= n) or (i >= 120)):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        out = (s if ((acc is None) and al_num_eq(seg, 0) and (i >= n)) else bytes_concat(reverse(acc2)))
        if (i < n):
            return (out + "...")
        else:
            return out
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 226) and (al_wrap((i + 2)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 128) and (al_num_eq(al_at(s, al_wrap((i + 2))), 168) or al_num_eq(al_at(s, al_wrap((i + 2))), 169))):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            if al_truthy(last_ws):
                return xar_compact_str_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), acc2, True)
            else:
                return xar_compact_str_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), cons(" ", acc2), True)
        elif (al_num_eq(cc, 10) or al_num_eq(cc, 13) or al_num_eq(cc, 9) or al_num_eq(cc, 32)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            if al_truthy(last_ws):
                return xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2, True)
            else:
                return xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(" ", acc2), True)
        else:
            return xar_compact_str_loop(s, al_wrap((i + 1)), n, seg, acc, None)

# Strip line breaks (including U+2028/U+2029) and break `*/` inside block comments so rendered
# comments stay syntactically safe.
def xar_sanitize_comment_loop(s, i, n, seg, is_block, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(seg, 0)):
            return s
        else:
            return bytes_concat(reverse((cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons(" ", acc2))
        elif (al_num_eq(cc, 226) and (al_wrap((i + 2)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 128) and (al_num_eq(al_at(s, al_wrap((i + 2))), 168) or al_num_eq(al_at(s, al_wrap((i + 2))), 169))):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), is_block, cons(" ", acc2))
        elif (al_truthy(is_block) and al_num_eq(cc, 42) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 47)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("* /", acc2))
        else:
            return xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, seg, is_block, acc)

# Make arbitrary text safe to embed inside a single-line or block comment in any target language.
def xar_sanitize_comment(s, is_block):
    return xar_sanitize_comment_loop(s, 0, al_len(s), 0, is_block, None)

# Format a single-line source annotation comment showing the original Alien S-expression for
# `--annotate`.
def xar_annotate_line(form, lang):
    pfx = ("# Alien: " if al_equal(lang, "py") else ("% Alien: " if al_equal(lang, "erl") else ("; Alien: " if al_equal(lang, "compact") else "// Alien: ")))
    raw = format_sexp(form)
    cmp = xar_compact_str_loop(raw, 0, al_len(raw), 0, None, None)
    return (pfx + cmp + "\n")

# Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
def xar_skip_shebang(s, n):
    if ((n >= 2) and al_num_eq(al_at(s, 0), 35) and al_num_eq(al_at(s, 1), 33)):
        nl = bytes_find_byte(s, 2, 10)
        if (nl < 0):
            return n
        else:
            return al_wrap((nl + 1))
    else:
        return 0

# Advance past ASCII whitespace and `;`-to-newline comments during raw-source scanning.
def xar_skip_ws(s, idx, n):
    p = bytes_skip_ws(s, idx)
    if (p >= n):
        return n
    elif al_num_eq(al_at(s, p), 59):
        nl = bytes_find_byte(s, al_wrap((p + 1)), 10)
        if (nl < 0):
            return n
        else:
            return xar_skip_ws(s, al_wrap((nl + 1)), n)
    else:
        return p

# Decode a single backslash-escaped character inside an Alien string literal.
def xar_unesc_char(ncc, s, idx1):
    __xar_case_k = ncc
    if al_equal(__xar_case_k, 110):
        return "\n"
    elif al_equal(__xar_case_k, 116):
        return "\t"
    elif al_equal(__xar_case_k, 114):
        return "\r"
    elif al_equal(__xar_case_k, 34):
        return "\""
    elif al_equal(__xar_case_k, 92):
        return "\\"
    else:
        return string_ref(s, idx1)

# Slow-path string literal scanner handling backslash escapes after a `\` is encountered.
def xar_scan_str_esc(s, idx, n, seg_start, acc):
    if (idx >= n):
        return cons(None, "unterminated string literal")
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, 34):
            acc2 = (cons(al_sub(s, seg_start, idx), acc) if (idx > seg_start) else acc)
            return cons(True, cons(al_wrap((idx + 1)), bytes_concat(reverse(acc2))))
        elif (al_num_eq(cc, 92) and (al_wrap((idx + 1)) < n)):
            acc2 = (cons(al_sub(s, seg_start, idx), acc) if (idx > seg_start) else acc)
            idx1 = al_wrap((idx + 1))
            rep = xar_unesc_char(al_at(s, idx1), s, idx1)
            nxt = al_wrap((idx + 2))
            return xar_scan_str_esc(s, nxt, n, nxt, cons(rep, acc2))
        else:
            return xar_scan_str_esc(s, al_wrap((idx + 1)), n, seg_start, acc)

# Locate the first backslash before a closing quote, or return -1 when the string needs no
# unescaping.
def xar_find_bs_before(s, idx, end):
    if (idx >= end):
        return -1
    elif al_num_eq(al_at(s, idx), 92):
        return idx
    else:
        return xar_find_bs_before(s, al_wrap((idx + 1)), end)

# Fast-path string literal scanner that slices directly when no backslash precedes the closing quote.
def xar_scan_str_fast(s, start, n):
    q = bytes_find_byte(s, start, 34)
    if (q < 0):
        return cons(None, "unterminated string literal")
    else:
        bs = xar_find_bs_before(s, start, q)
        if (bs < 0):
            return cons(True, cons(al_wrap((q + 1)), al_sub(s, start, q)))
        else:
            return xar_scan_str_esc(s, bs, n, start, None)

# |...| raw-text token scanner for the span-preserving rewriters below: at a token start `|` the token runs to the matching
# unescaped `|` (backslash escapes the next byte), exactly like the compiler's reader; elsewhere `|` is an ordinary atom byte.
def xar_bar_end(s, i, n):
    if (i >= n):
        return n
    else:
        c = al_at(s, i)
        if al_num_eq(c, 92):
            return xar_bar_end(s, al_wrap((i + 2)), n)
        elif al_num_eq(c, 124):
            return al_wrap((i + 1))
        else:
            return xar_bar_end(s, al_wrap((i + 1)), n)

# Return the end offset of an atom token, matching `|...|` escaped symbols identically to the
# compiler reader.
def xar_atom_end(s, i, n, from_):
    if al_num_eq(al_at(s, i), 124):
        return xar_bar_end(s, al_wrap((i + 1)), n)
    else:
        return bytes_scan_atom(s, from_)

# Reader: the compiler's own builtin parse-lisp (authoritative). The only adaptation is the renderer's AST convention for
# vector literals: #(a b) is carried as (__xa_vec_lit a b).
# Tail-recursively rewrite vector literals inside a cons list (preserving dotted tails) into
# `(__xa_vec_lit ...)` forms.
def xar_vl_list(x, acc):
    if pairp(x):
        return xar_vl_list(tail(x), cons(xar_vl(head(x)), acc))
    else:
        return xar_rev_append(acc, xar_vl(x))

# Rewrite a parsed vector literal into the renderer's `(__xa_vec_lit elem ...)` AST representation.
def xar_vl_vec(v, i, acc):
    if (i < 0):
        return cons(sym("__xa_vec_lit"), acc)
    else:
        return xar_vl_vec(v, al_wrap((i - 1)), cons(xar_vl(al_at(v, i)), acc))

# Recursively adapt `parse-lisp` output by converting vector literals into `(__xa_vec_lit ...)` AST
# nodes.
def xar_vl(x):
    if pairp(x):
        return xar_vl_list(x, None)
    elif vecp(x):
        return xar_vl_vec(x, al_wrap((al_len(x) - 1)), None)
    else:
        return x

# the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
def xar_lc_first(msg):
    if (stringp(msg) and (al_len(msg) > 0)):
        return (string_downcase(al_sub(msg, 0, 1)) + al_sub(msg, 1, al_len(msg)))
    else:
        return msg

# Zero-allocation check: does parsed AST contain any vector literal #( ... )?
def xar_has_vec_loop(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if vecp(x):
            return True
        elif pairp(x):
            return xar_has_vec_loop(cons(head(x), cons(tail(x), rem)))
        else:
            return xar_has_vec_loop(rem)

# Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
# lower-casing error text.
def xar_parse_lisp(src: str) -> XarParseRes:
    r = try_parse_lisp(src)
    if al_eq(al_at(r, 0), sym("ok")):
        ast = al_at(r, 1)
        return cons(True, (ast if ((string_find(src, "#(", 0) < 0) or (not al_truthy(xar_has_vec_loop([ast])))) else xar_vl(ast)))
    else:
        return cons(None, xar_lc_first(al_at(r, 1)))

# Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
# as bare identifiers.
def xar_kw_py() -> dict[Any, Any]:
    return xar_list_to_set(["False", "None", "True", "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with", "yield", "match", "case", "type"])

# Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
def xar_kw_js() -> dict[Any, Any]:
    return xar_list_to_set(["var", "let", "const", "function", "return", "class", "new", "delete", "in", "of", "default", "switch", "case", "break", "continue", "try", "catch", "finally", "throw", "typeof", "void", "this", "super", "import", "export", "null", "true", "false", "do", "while", "for", "if", "else", "with", "yield", "await", "async", "enum", "interface", "package", "private", "protected", "public", "static", "implements", "debugger", "arguments", "eval", "extends", "instanceof"])

# Reserved Rust keywords (including strict and reserved-for-future keywords).
def xar_kw_rust() -> dict[Any, Any]:
    return xar_list_to_set(["fn", "let", "mut", "match", "if", "else", "loop", "while", "for", "in", "return", "struct", "enum", "impl", "trait", "pub", "use", "mod", "type", "const", "static", "ref", "move", "self", "Self", "super", "crate", "where", "as", "break", "continue", "true", "false", "async", "await", "dyn", "box", "extern", "unsafe", "abstract", "become", "do", "final", "macro", "override", "priv", "try", "typeof", "unsized", "virtual", "yield"])

# Return the reserved-keyword map for the selected target language.
def xar_kw_map(lang: str) -> dict[Any, Any]:
    if al_equal(lang, "py"):
        return xar_kw_py()
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return xar_kw_js()
    else:
        return xar_kw_rust()

# Test whether an ASCII byte is alphanumeric or an underscore.
def xar_is_alnum_or_under(cc):
    return ((al_bool((cc >= 97)) and al_bool((cc <= 122))) or ((al_bool((cc >= 65)) and al_bool((cc <= 90))) or ((al_bool((cc >= 48)) and al_bool((cc <= 57))) or al_bool(al_num_eq(cc, 95)))))

# Uppercase an ASCII lowercase letter byte while leaving other bytes unchanged.
def xar_cap_cc(cc):
    if ((cc >= 97) and (cc <= 122)):
        return bytes_byte(al_wrap((cc - 32)))
    else:
        return bytes_byte(cc)

# Return true for targets that use camelCase identifier sanitization (JS and TS).
def xar_is_camel(lang):
    return xar_str_eq2(lang, "js", "ts")

# Map Lisp punctuation (`?`, `!`, `+`, `*`, `/`, `<`, `>`, `=`, `.`, `:`) to valid snake_case or
# camelCase identifier tokens.
def xar_san_special(cc, camel, has_out):
    __xar_case_k = cc
    if al_equal(__xar_case_k, 63):
        if al_truthy(camel):
            return "P"
        else:
            return "_p"
    elif al_equal(__xar_case_k, 33):
        if al_truthy(camel):
            return "Bang"
        else:
            return "_bang"
    elif al_equal(__xar_case_k, 43):
        if al_truthy(camel):
            return "Plus"
        else:
            return "_plus_"
    elif al_equal(__xar_case_k, 42):
        if al_truthy(camel):
            return "Star"
        else:
            return "_star_"
    elif al_equal(__xar_case_k, 47):
        if al_truthy(camel):
            return "Div"
        else:
            return "_div_"
    elif al_equal(__xar_case_k, 60):
        if al_truthy(camel):
            return "Lt"
        else:
            return "_lt_"
    elif al_equal(__xar_case_k, 62):
        if al_truthy(camel):
            return "Gt"
        else:
            return "_gt_"
    elif al_equal(__xar_case_k, 61):
        if al_truthy(camel):
            return "Eq"
        else:
            return "_eq_"
    elif al_equal(__xar_case_k, 46):
        if al_truthy(camel):
            return "Dot"
        else:
            return "_dot_"
    elif al_equal(__xar_case_k, 58):
        return "_"
    else:
        if al_truthy(has_out):
            return "_"
        else:
            return "_"

# Tail-recursively sanitize an Alien symbol into a valid snake_case or camelCase identifier, turning
# `->` into `to`/`_to_`.
def xar_san_loop(s, i, n, seg, camel, cap_next, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(seg, 0)):
            return s
        else:
            return bytes_concat(reverse((cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            tok = (("to" if (acc2 is None) else "To") if al_truthy(camel) else "_to_")
            return xar_san_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), camel, camel, cons(tok, acc2))
        elif al_num_eq(cc, 45):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            if al_truthy(camel):
                return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, al_bool((not (acc2 is None))), (cons("_", acc2) if (acc2 is None) else acc2))
            else:
                return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons("_", acc2))
        elif al_truthy(xar_is_alnum_or_under(cc)):
            if (al_truthy(cap_next) and (cc >= 97) and (cc <= 122)):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons(xar_cap_cc(cc), acc2))
            else:
                return xar_san_loop(s, al_wrap((i + 1)), n, seg, camel, None, acc)
        else:
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            tok = xar_san_special(cc, camel, al_bool((not (acc2 is None))))
            return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons(tok, acc2))

# Ensure a sanitized identifier is non-empty, does not start with a digit, and does not collide with
# a target keyword.
def xar_fix_ident_head(s, kw):
    s1 = ("_" if al_num_eq(al_len(s), 0) else s)
    c0 = al_at(s1, 0)
    s2 = (("_" + s1) if ((c0 >= 48) and (c0 <= 57)) else s1)
    if (s2 in kw):
        return (s2 + "_")
    else:
        return s2

# Find the byte index of the last `/` in a symbol name, or -1 if none exists.
def xar_last_slash_loop(s, i, n, last):
    if (i >= n):
        return last
    else:
        return xar_last_slash_loop(s, al_wrap((i + 1)), n, (i if al_num_eq(al_at(s, i), 47) else last))

# Split a dotted module path (e.g. `a.b.c`) into its component segment strings.
def xar_split_dot_loop(s: str, i: int, n: int, start: int, acc: XarStrList) -> XarStrList:
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), 46):
        return xar_split_dot_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(al_sub(s, start, i), acc))
    else:
        return xar_split_dot_loop(s, al_wrap((i + 1)), n, start, acc)

# Sanitize each segment of a dotted module path into a target-valid identifier.
def xar_fmt_mod_segs(segs: XarStrList, lang: str, kw: dict[Any, Any], acc: XarStrList) -> XarStrList:
    if (acc is None):
        return xar_map_list(segs, (lambda seg: xar_sanitize_ident(seg, lang, kw)))
    else:
        return xar_append_fast(reverse(acc), xar_map_list(segs, (lambda seg: xar_sanitize_ident(seg, lang, kw))))

# Render a dotted Alien module path using `::` in Rust and `.` in Python/JS/TS.
def xar_fmt_mod_path(modraw: str, lang: str, kw: dict[Any, Any]) -> str:
    sep = ("::" if al_equal(lang, "rust") else ".")
    segs = xar_split_dot_loop(modraw, 0, al_len(modraw), 0, None)
    fsegs = xar_fmt_mod_segs(segs, lang, kw, None)
    return string_join(fsegs, sep)

# Infer the target language (`rust`, `py`, or `ts`) from sentinel keys present in a keyword map.
def xar_kw_lang_from_map(kw):
    if ("mut" in kw):
        return "rust"
    elif ("elif" in kw):
        return "py"
    else:
        return "ts"

# Sanitize a raw symbol using the precomputed injective mangling override (`mg:`) when available,
# preserving `_`.
def xar_sanitize_ident(raw, lang, kw):
    if al_equal(raw, "_"):
        return "_"
    else:
        sc = kw.get(sym("scache"))
        hit = (None if (sc is None) else sc.get(raw))
        if (not (hit is None)):
            return hit
        else:
            mg = kw.get(("mg: " + raw))
            if (not (mg is None)):
                return mg
            else:
                return xar_sanitize_ident_base(raw, lang, kw)

# `p/m` is a module-qualified reference only when p names a module or import alias declared by the program
# (the keyword map built by xar-build-mangle carries "qm: <lowercase name>"). Any other name containing `/`
# (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized like every other special char,
# never turned into `a.b` / `a::b`. Without a mangling table (plain keyword map) the legacy rule applies.
def xar_qual_prefix_ok(pfx, kw):
    return (al_bool((not ("qm-on" in kw))) or al_bool((("qm: " + string_downcase(pfx)) in kw)))

# Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
# Lisp names.
def xar_sanitize_ident_base(raw, lang, kw):
    if al_equal(raw, "_"):
        return "_"
    else:
        n = al_len(raw)
        sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/") or (bytes_find_byte(raw, 0, 47) < 0)) else xar_last_slash_loop(raw, 0, n, -1))
        if ((sl > 0) and (al_wrap((sl + 1)) < n) and al_truthy(xar_qual_prefix_ok(al_sub(raw, 0, sl), kw))):
            pfx = al_sub(raw, 0, sl)
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            sep = ("::" if al_equal(lang, "rust") else ".")
            return (xar_fmt_mod_path(pfx, lang, kw) + sep + xar_sanitize_ident(mem, lang, kw))
        else:
            camel = xar_is_camel(lang)
            base = xar_san_loop(raw, 0, n, 0, camel, None, None)
            return xar_fix_ident_head(base, kw)

# Tail-recursively convert an Alien type or variant name into PascalCase, expanding `->` to `To`.
def xar_pascal_loop(s, i, n, cap_next, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            return xar_pascal_loop(s, al_wrap((i + 2)), n, True, cons("To", acc))
        elif (al_num_eq(cc, 45) or al_num_eq(cc, 95)):
            return xar_pascal_loop(s, al_wrap((i + 1)), n, True, acc)
        elif al_truthy(xar_is_alnum_or_under(cc)):
            ch = (xar_cap_cc(cc) if al_truthy(cap_next) else bytes_byte(cc))
            return xar_pascal_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        else:
            tok = xar_san_special(cc, True, al_bool((not (acc is None))))
            return xar_pascal_loop(s, al_wrap((i + 1)), n, True, cons(tok, acc))

# Sanitize a raw type or variant name into a keyword-safe PascalCase identifier.
def xar_pascal_ident(raw, kw):
    base = xar_pascal_loop(raw, 0, al_len(raw), True, None)
    return xar_fix_ident_head(base, kw)

# Sanitize dotted module segments and join them with `_` for flattened single-file Py/JS prefixes.
def xar_mod_flat_segs_loop(segs: XarStrList, lang: str, kw: dict[Any, Any], acc: XarStrList) -> str:
    if (segs is None):
        return string_join(reverse(acc), "_")
    else:
        return xar_mod_flat_segs_loop(tail(segs), lang, kw, cons(xar_sanitize_ident(head(segs), lang, kw), acc))

# Convert dotted module segments into concatenated PascalCase tokens for flattened Py/JS type
# prefixes.
def xar_mod_pascal_segs_loop(segs: XarStrList, kw: dict[Any, Any], acc: XarStrList) -> str:
    if (segs is None):
        return bytes_concat(reverse(acc))
    else:
        p = xar_pascal_loop(head(segs), 0, al_len(head(segs)), True, None)
        return xar_mod_pascal_segs_loop(tail(segs), kw, cons(xar_fix_ident_head(p, kw), acc))

# Build the flattened `mod_sub` value prefix used when lowering inline modules into top-level Py/JS
# code.
def xar_mod_flat_pfx(mlow: str, lang: str, kw: dict[Any, Any]) -> str:
    segs = xar_split_dot_loop(mlow, 0, al_len(mlow), 0, None)
    return xar_mod_flat_segs_loop(segs, lang, kw, None)

# Build the flattened PascalCase type prefix used when lowering inline module types into Py/JS.
def xar_mod_pascal_pfx(mlow: str, kw: dict[Any, Any]) -> str:
    segs = xar_split_dot_loop(mlow, 0, al_len(mlow), 0, None)
    return xar_mod_pascal_segs_loop(segs, kw, None)

# Check whether a lowercased module name was declared inline in the current file's symbol table.
def xar_inline_mod_p(mlow, stbl):
    return (al_bool((not (stbl is None))) and (al_bool((not (mlow is None))) and al_bool((("__inline_mod_" + mlow) in stbl))))

# Check whether an inline module defines a given value/function/accessor symbol.
def xar_mod_has_def_p(mlow, syml, stbl):
    return (((lambda md: (al_bool((not (md is None))) and al_bool((syml in md))))(stbl.get(("__mod_defs_" + mlow))) if (not (mlow is None)) else None) if (not (stbl is None)) else None)

# Check whether an inline module declares a given struct or algebraic data type.
def xar_mod_has_type_p(mlow, syml, stbl):
    return (al_bool((not (stbl is None))) and (al_bool((not (mlow is None))) and (al_bool((("__type_" + mlow + "/" + syml) in stbl)) or (al_bool((("__adt_" + mlow + "/" + syml) in stbl)) or al_bool(((mlow + "/" + syml) in stbl))))))

# Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
# bare member name.
def xar_resolve_mod_sym(raw, is_type, env, stbl):
    if (stbl is None):
        return (None, None)
    else:
        n = al_len(raw)
        sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(raw, 0, sl))
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            al = xar_env_aliases(env)
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            if al_truthy(xar_inline_mod_p(tm, stbl)):
                return (tm, mem)
            else:
                return (None, None)
        else:
            low = string_downcase(raw)
            cm = xar_env_curmod(env)
            hit_cm = (xar_mod_has_type_p(cm, low, stbl) if al_truthy(is_type) else xar_mod_has_def_p(cm, low, stbl))
            if al_truthy(hit_cm):
                return (cm, raw)
            else:
                uq = xar_env_unqual(env)
                tm = (None if (uq is None) else uq.get(low))
                if al_truthy(xar_inline_mod_p(tm, stbl)):
                    return (tm, raw)
                else:
                    return (None, None)

# Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
# types in Py/JS and honoring module-local declaration casing in TS/Rust.
def xar_lookup_pascal_in(raw, env, stbl, kw, lang):
    if al_truthy(xar_str_eq2(lang, "py", "js")):
        tmod, mem = xar_resolve_mod_sym(raw, True, env, stbl)
        if (not (tmod is None)):
            qlow = (tmod + "/" + string_downcase(mem))
            hit = (None if (stbl is None) else stbl.get(("__pascal_" + qlow)))
            mbase = (xar_pascal_loop(mem, 0, al_len(mem), True, None) if (hit is None) else hit)
            return xar_fix_ident_head((xar_mod_pascal_pfx(tmod, kw) + "__" + mbase), kw)
        else:
            return xar_lookup_pascal(raw, stbl, kw)
    else:
        cm = (None if (env is None) else xar_env_curmod(env))
        sl = xar_last_slash_loop(raw, 0, al_len(raw), -1)
        hit_cm = (stbl.get(("__pascal_" + cm + "/" + string_downcase(raw))) if ((not (cm is None)) and (sl < 0) and (not (stbl is None))) else None)
        if (not (hit_cm is None)):
            return xar_fix_ident_head(hit_cm, kw)
        else:
            return xar_lookup_pascal(raw, stbl, kw)

# Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
# `mod/Type` paths.
def xar_lookup_pascal(raw, stbl, kw):
    n = al_len(raw)
    sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
    if ((sl > 0) and (al_wrap((sl + 1)) < n)):
        pfx = al_sub(raw, 0, sl)
        mem = al_sub(raw, al_wrap((sl + 1)), n)
        lang = xar_kw_lang_from_map(kw)
        sep = ("::" if al_equal(lang, "rust") else ".")
        low = string_downcase(raw)
        hit = (None if (stbl is None) else stbl.get(("__pascal_" + low)))
        mbase = (xar_pascal_loop(mem, 0, al_len(mem), True, None) if (hit is None) else hit)
        return (xar_fmt_mod_path(pfx, lang, kw) + sep + xar_fix_ident_head(mbase, kw))
    else:
        low = string_downcase(raw)
        hit = (None if (stbl is None) else stbl.get(("__pascal_" + low)))
        base = (xar_pascal_loop(raw, 0, al_len(raw), True, None) if (hit is None) else hit)
        return xar_fix_ident_head(base, kw)

# Scope env: (vec rmap used kw curmod aliases unqual)
# Create a fresh scope environment initialized with the target language's plain keyword map.
def xar_env_empty(lang):
    return [{}, {}, xar_kw_map(lang), None, {}, {}]

# Create a fresh scope environment initialized with the program's injective-mangled keyword map from
# the symbol table.
def xar_env_empty_s(lang, stbl):
    return [{}, {}, xar_stbl_kw(stbl, lang), None, {}, {}]

# Read the raw-symbol-to-rendered-identifier rename map from a scope environment vector.
def xar_env_rmap(env: list[Any]):
    return al_at(env, 0)

# Read the set of rendered identifiers already bound in the current lexical scope.
def xar_env_used(env: list[Any]):
    return al_at(env, 1)

# Read the keyword and injective-mangling table from a scope environment vector.
def xar_env_kw(env: list[Any]):
    return al_at(env, 2)

# Read the enclosing inline module name (or nil at top level) from a scope environment.
def xar_env_curmod(env: list[Any]):
    return al_vec_get_or(env, 3, None)

# Read the import-alias map (`alias -> module`) from a scope environment.
def xar_env_aliases(env: list[Any]):
    return al_vec_get_or(env, 4, None)

# Read the unqualified-import map (`member -> module`) from a scope environment.
def xar_env_unqual(env: list[Any]):
    return al_vec_get_or(env, 5, None)

# Return a copy of the scope environment updated with a new module context, import aliases, and
# unqualified imports.
def xar_env_with_mod(env: list[Any], curmod, aliases, unqual) -> list[Any]:
    return [xar_env_rmap(env), xar_env_used(env), xar_env_kw(env), curmod, aliases, unqual]

# Return a copy of the scope environment with an updated set of used rendered names.
def xar_env_with_used(env: list[Any], used) -> list[Any]:
    return [xar_env_rmap(env), used, xar_env_kw(env), xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]

# Merge a list of rendered identifier names into a `used` set to prevent inner shadow collisions.
def xar_merge_used_loop(ks: XarStrList, dst: XarStrSet) -> XarStrSet:
    if (ks is None):
        return dst
    else:
        return xar_merge_used_loop(tail(ks), map_put(dst, head(ks), True))

# Pick the lowest unused `base_N` suffix that collides with neither local bindings nor program-wide
# mangled names.
def xar_env_fresh_loop(base, k, used, kw):
    cand = (base + "_" + str(k))
    if ((cand in used) or (("out: " + cand) in kw)):
        return xar_env_fresh_loop(base, al_wrap((k + 1)), used, kw)
    else:
        return cand

# Allocate a lexical binder in the scope environment, deduplicating shadows and renaming away from
# renderer-internal names.
def xar_env_alloc(raw_sym, env, lang, dedup_always):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_v")
    kw = xar_env_kw(env)
    base = xar_sanitize_ident(raw, lang, kw)
    rmap = xar_env_rmap(env)
    used = xar_env_used(env)
    need_fresh = al_or((al_bool((base in used)) if al_truthy(al_or(xar_is_camel(lang), lambda: dedup_always)) else None), lambda: al_or((al_bool((base in used)) if al_truthy(dedup_always) else None), lambda: al_bool((("int: " + base) in kw))))
    chosen = (xar_env_fresh_loop(base, 2, used, kw) if al_truthy(need_fresh) else base)
    nrmap = map_put(rmap, raw, chosen)
    nused = map_put(used, chosen, True)
    return (chosen, [nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])

# Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
# forced.
def xar_env_alloc_wild(raw_sym, env, lang, dedup_always):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_")
    if (al_equal(raw, "_") and (not al_truthy(dedup_always))):
        return ("_", env)
    else:
        return xar_env_alloc(raw_sym, env, lang, dedup_always)

# Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS),
# then base sanitization.
def xar_env_lookup_in(raw, env, stbl, lang):
    hit = xar_env_rmap(env).get(raw)
    if al_truthy(hit):
        return hit
    elif al_truthy(xar_str_eq2(lang, "py", "js")):
        tmod, mem = xar_resolve_mod_sym(raw, None, env, stbl)
        if (not (tmod is None)):
            kw = xar_env_kw(env)
            return xar_fix_ident_head((xar_mod_flat_pfx(tmod, lang, kw) + "__" + xar_sanitize_ident(mem, lang, kw)), kw)
        else:
            return xar_sanitize_ident(raw, lang, xar_env_kw(env))
    else:
        return xar_sanitize_ident(raw, lang, xar_env_kw(env))

# Look up a symbol's rendered identifier in the current lexical environment without inline-module
# resolution.
def xar_env_lookup(sym_2, env, lang):
    return xar_env_lookup_in(str(sym_2), env, None, lang)

# Look up a raw symbol string's rendered identifier in the current lexical environment.
def xar_env_lookup_str(raw, env, lang):
    return xar_env_lookup_in(raw, env, None, lang)

# Depth-first worklist walk collecting every unique symbol in first-occurrence order for
# deterministic injective mangling.
def xar_collect_syms_loop(stk, seen, acc):
    if (stk is None):
        return reverse(acc)
    else:
        x = head(stk)
        rest = tail(stk)
        if (x is None):
            return xar_collect_syms_loop(rest, seen, acc)
        elif al_eq(x, True):
            return xar_collect_syms_loop(rest, seen, acc)
        elif symbolp(x):
            nm = str(x)
            if (nm in seen):
                return xar_collect_syms_loop(rest, seen, acc)
            else:
                return xar_collect_syms_loop(rest, map_put(seen, nm, True), cons(nm, acc))
        elif pairp(x):
            return xar_collect_syms_loop(cons(head(x), cons(tail(x), rest)), seen, acc)
        elif vecp(x):
            return xar_collect_syms_loop(xar_append_fast(xar_vec_to_list(x), rest), seen, acc)
        else:
            return xar_collect_syms_loop(rest, seen, acc)

# Precompute the set of all base-sanitized identifiers so fresh `_N` suffixes never collide with
# another symbol's base.
def xar_mangle_bases(names: XarStrList, lang: str, kw: dict[Any, Any], acc: XarStrSet) -> XarStrSet:
    if (names is None):
        return acc
    else:
        return xar_mangle_bases(tail(names), lang, kw, map_put(acc, xar_sanitize_ident_base(head(names), lang, kw), True))

# Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
# form.
def xar_mangle_fresh(base: str, k: int, taken: dict[Any, Any], bases: XarStrSet) -> str:
    cand = (base + "_" + str(k))
    if ((cand in taken) or (cand in bases)):
        return xar_mangle_fresh(base, al_wrap((k + 1)), taken, bases)
    else:
        return cand

# Legacy first-occurrence injective mangling pass assigning `_2`/`_3` overrides for colliding
# sanitized names.
def xar_mangle_assign(names: XarStrList, lang: str, kw: dict[Any, Any], bases: XarStrSet, taken: dict[Any, Any], ov: XarStrMap):
    if (names is None):
        return (taken, ov)
    else:
        raw = head(names)
        b = xar_sanitize_ident_base(raw, lang, kw)
        if (al_equal(raw, "_") or (not (b in taken))):
            return xar_mangle_assign(tail(names), lang, kw, bases, map_put(taken, b, raw), ov)
        else:
            cand = xar_mangle_fresh(b, 2, taken, bases)
            return xar_mangle_assign(tail(names), lang, kw, bases, map_put(taken, cand, raw), map_put(ov, ("mg: " + raw), cand))

# Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
# emitted helpers.
def xar_mangle_reserved(lang: str) -> dict[Any, Any]:
    return xar_list_to_set(xar_helper_names())

# Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
# name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
# the builtin that legitimately owns the name (not defined by the program) keeps it.
def xar_internal_names() -> XarStrSet:
    return xar_list_to_set(["sym", "cons", "head", "tail", "concat", "apply", "isStruct", "raise_err", "catch_return", "return_val", "string_to_symbol", "map_put", "map_del", "force", "par_let", "parLet", "print", "str", "int", "list", "sum", "max", "min", "abs", "len", "isinstance", "float", "bool", "range", "dict", "set", "tuple", "String", "Number", "BigInt", "Math", "Array", "Map", "Error", "Object", "TextEncoder", "TextDecoder", "Float32Array", "Float64Array", "Int32Array", "Uint8Array", "Infinity", "NaN", "undefined", "vec", "Vec", "Some", "None", "Ok", "Err", "Box", "Val", "Option", "Result", "String", "f64", "i64"])

# Record every final program-wide mangled identifier under `out: <name>` so local fresh-name
# allocation avoids them.
def xar_mangle_marks(ks: XarStrList, kw: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return kw
    else:
        return xar_mangle_marks(tail(ks), map_put(kw, ("out: " + head(ks)), True))

# Names of top-level defs (raw), anywhere in the program including module bodies.
def xar_user_defs_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        f = head(stk)
        rest = tail(stk)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_user_defs_loop(rest, acc)
        elif ((al_eq(head(f), sym("def")) or al_eq(head(f), sym("defun")) or al_eq(head(f), sym("def-")) or al_eq(head(f), sym("defun-local"))) and pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_user_defs_loop(rest, map_put(acc, fraw, True))
        elif (al_eq(head(f), sym("defmacro")) and pairp(tail(f)) and symbolp(head(tail(f)))):
            return xar_user_defs_loop(rest, map_put(acc, str(head(tail(f))), True))
        elif (al_eq(head(f), sym("module")) and pairp(tail(f))):
            return xar_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        else:
            return xar_user_defs_loop(rest, acc)

# Declared module names and import aliases (lowercase), for the `p/m` qualification rule.
def xar_qual_mods_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        f = head(stk)
        rest = tail(stk)
        if (not (pairp(f) and symbolp(head(f)) and pairp(tail(f)) and symbolp(head(tail(f))))):
            return xar_qual_mods_loop(rest, acc)
        elif al_eq(head(f), sym("module")):
            return xar_qual_mods_loop(xar_append_fast(tail(tail(f)), rest), map_put(acc, ("qm: " + string_downcase(str(head(tail(f))))), True))
        elif al_eq(head(f), sym("import")):
            has_al, alias, _ho, _on = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
            a1 = map_put(acc, ("qm: " + string_downcase(str(head(tail(f))))), True)
            return xar_qual_mods_loop(rest, (map_put(a1, ("qm: " + string_downcase(str(alias))), True) if (al_truthy(has_al) and symbolp(alias)) else a1))
        else:
            return xar_qual_mods_loop(rest, acc)

# Insert a list of keys into a map under a shared string prefix (e.g. `int: ` for internal names).
def xar_mangle_marks_pfx(ks: XarStrList, pfx: str, kw: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return kw
    else:
        return xar_mangle_marks_pfx(tail(ks), pfx, map_put(kw, (pfx + head(ks)), True))

# Precompute sanitized target-language base identifiers in one pass, returning both the occupied base set and raw-to-base map for collision avoidance.
def xar_mangle_bases_and_map(names: XarStrList, lang: str, kw: dict[Any, Any], bases: XarStrSet, bmap: XarStrMap):
    if (names is None):
        return (bases, bmap)
    else:
        raw = head(names)
        b = xar_sanitize_ident_base(raw, lang, kw)
        return xar_mangle_bases_and_map(tail(names), lang, kw, map_put(bases, b, True), map_put(bmap, raw, b))

# Assign injective `mg:` renames across all program symbols while allowing non-redefined builtins to
# keep internal host names.
def xar_mangle_assign2(names: XarStrList, lang: str, kw: dict[Any, Any], bases: XarStrSet, bmap: XarStrMap, taken: dict[Any, Any], ov: XarStrMap, scache: XarStrMap, udefs: XarStrSet, inames: XarStrSet):
    if (names is None):
        return (taken, ov, scache)
    else:
        raw = head(names)
        b = bmap.get(raw)
        owner_ok = (al_equal(taken.get(b), sym("internal")) and al_bool((udefs.get(raw) is None)))
        cacheable = al_bool((bytes_find_byte(raw, 0, 47) < 0))
        if (al_equal(raw, "_") or (not (b in taken)) or al_truthy(owner_ok)):
            return xar_mangle_assign2(tail(names), lang, kw, bases, bmap, map_put(taken, b, raw), ov, (map_put(scache, raw, b) if al_truthy(cacheable) else scache), udefs, inames)
        else:
            cand = xar_mangle_fresh(b, 2, taken, bases)
            return xar_mangle_assign2(tail(names), lang, kw, bases, bmap, map_put(taken, cand, raw), map_put(ov, ("mg: " + raw), cand), (map_put(scache, raw, cand) if al_truthy(cacheable) else scache), udefs, inames)

# Tag renderer-internal and host-builtin names in the taken map so user defs colliding with them get
# renamed.
def xar_mark_internal(ks: XarStrList, taken: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return taken
    else:
        return xar_mark_internal(tail(ks), map_put(taken, head(ks), sym("internal")))

# Build the per-target keyword + injective-mangling table (`qm:`, `int:`, `mg:`, `out:`) for an
# entire parsed program.
def xar_build_mangle(forms, lang: str) -> dict[Any, Any]:
    kw00 = map_put(xar_kw_map(lang), "qm-on", True)
    kw0 = xar_merge_map(kw00, xar_qual_mods_loop(forms, {}))
    names = xar_collect_syms_loop([forms], {}, None)
    udefs = xar_user_defs_loop(forms, {})
    inames = xar_internal_names()
    taken0 = xar_mark_internal(map_keys(inames), xar_mangle_reserved(lang))
    kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0)
    bases, bmap = xar_mangle_bases_and_map(names, lang, kw0, {}, {})
    taken, ov, scache = xar_mangle_assign2(names, lang, kw0, bases, bmap, taken0, {}, {}, udefs, inames)
    return map_put(xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov)), sym("scache"), scache)

# Return a map containing all entries of the base map overlaid with entries from an extra map.
def xar_merge_map[K, V](m: dict[K, V], extra: dict[K, V]) -> dict[K, V]:
    return xar_merge_keys(m, extra, map_keys(extra))

# Tail-recursively copy a key list from an overlay map into a target map.
def xar_merge_keys[K, V](m: dict[K, V], extra: dict[K, V], ks: list[K]) -> dict[K, V]:
    if (ks is None):
        return m
    else:
        return xar_merge_keys(map_put(m, head(ks), extra.get(head(ks))), extra, tail(ks))

# Keyword map for LANG that carries the program's mangling table (falls back to plain).
def xar_stbl_kw(stbl, lang: str) -> dict[Any, Any]:
    k = (None if (stbl is None) else stbl.get(("__kw_" + lang)))
    if (k is None):
        return xar_kw_map(lang)
    else:
        return k

# Type / variant names go through PascalCase, which is not injective either
# (`foo-bar` and `foo_bar` -> FooBar).  Disambiguate with a numeric suffix.
# Check whether a symbol-table key is a recorded PascalCase type or variant entry (`__pascal_*`).
def xar_pascal_key_p(k: str) -> bool:
    return (al_bool((al_len(k) > 9)) and al_equal(al_sub(k, 0, 9), "__pascal_"))

# Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key.
def xar_pascal_ulow(k: str) -> str:
    low = al_sub(k, 9, al_len(k))
    sl = xar_last_slash_loop(low, 0, al_len(low), -1)
    if ((sl >= 0) and (al_wrap((sl + 1)) < al_len(low))):
        return al_sub(low, al_wrap((sl + 1)), al_len(low))
    else:
        return low

# Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
# collisions.
def xar_pascal_collect(ks: XarStrList, stbl: dict[Any, Any], bases: dict[Any, Any], order: XarStrList):
    if (ks is None):
        return (bases, reverse(order))
    else:
        k = head(ks)
        if (al_truthy(xar_pascal_key_p(k)) and (not (("low: " + xar_pascal_ulow(k)) in bases))):
            return xar_pascal_collect(tail(ks), stbl, map_put(map_put(bases, ("low: " + xar_pascal_ulow(k)), stbl.get(k)), ("all: " + stbl.get(k)), True), cons(xar_pascal_ulow(k), order))
        else:
            return xar_pascal_collect(tail(ks), stbl, bases, order)

# Pick the first unused numeric suffix (`Name2`, `Name3`, ...) that avoids both assigned and base
# PascalCase names.
def xar_pascal_fresh(b: str, k: int, taken: XarStrSet, all: dict[Any, Any]) -> str:
    cand = (b + str(k))
    if ((cand in taken) or (("all: " + cand) in all)):
        return xar_pascal_fresh(b, al_wrap((k + 1)), taken, all)
    else:
        return cand

# Assign disambiguated PascalCase names for any distinct Alien types/variants that collapse to the
# same PascalCase spelling.
def xar_pascal_assign(lows: XarStrList, bases: dict[Any, Any], taken: XarStrSet, final: XarStrMap) -> XarStrMap:
    if (lows is None):
        return final
    else:
        low = head(lows)
        b = bases.get(("low: " + low))
        if (b in taken):
            cand = xar_pascal_fresh(b, 2, taken, bases)
            return xar_pascal_assign(tail(lows), bases, map_put(taken, cand, True), map_put(final, low, cand))
        else:
            return xar_pascal_assign(tail(lows), bases, map_put(taken, b, True), final)

# Rewrite colliding `__pascal_*` entries in the symbol table with their disambiguated names.
def xar_pascal_apply(ks: XarStrList, stbl: dict[Any, Any], final: XarStrMap) -> dict[Any, Any]:
    if (ks is None):
        return stbl
    else:
        k = head(ks)
        hit = (final.get(xar_pascal_ulow(k)) if al_truthy(xar_pascal_key_p(k)) else None)
        return xar_pascal_apply(tail(ks), (stbl if (hit is None) else map_put(stbl, k, hit)), final)

# Make PascalCase type and variant rendering injective across the whole file so distinct types never
# share a class/enum name.
def xar_fix_pascal_collisions(stbl):
    ks = map_keys(stbl)
    bases, lows = xar_pascal_collect(ks, stbl, {}, None)
    final = xar_pascal_assign(lows, bases, {}, {})
    return xar_pascal_apply(ks, stbl, final)

# Strip a leading `!` uniqueness sigil from a type-name string, returning `(values had-bang
# base-name)`.
def xar_strip_bang(s):
    if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
        return (True, al_sub(s, 1, al_len(s)))
    else:
        return (None, s)

# Return true when a type symbol or parameterized unique container carries Alien's leading `!` linear/unique ownership sigil.
def xar_ty_is_unique_p(ty):
    if symbolp(ty):
        s = str(ty)
        return (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33)))
    elif (pairp(ty) and symbolp(head(ty))):
        isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        return (xar_str_eq2(hn, "vec", "map") if al_truthy(isb) else None)
    else:
        return None

# Strip a leading `!` from a unique type symbol or parameterized unique container to recover its underlying base type.
def xar_ty_unique_base(ty):
    if (not al_truthy(xar_ty_is_unique_p(ty))):
        return ty
    elif symbolp(ty):
        s = str(ty)
        return string_to_symbol(al_sub(s, 1, al_len(s)))
    elif (pairp(ty) and symbolp(head(ty))):
        s = str(head(ty))
        return cons(string_to_symbol(al_sub(s, 1, al_len(s))), tail(ty))
    else:
        return ty

# Extract lowercased generic type parameter names from a parameterized type header.
def xar_tparam_strs(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_tparam_strs(tail(xs), cons(string_downcase(str(head(xs))), acc))
    else:
        return reverse(acc)

# Split a `struct`/`data`/`type` header (plain symbol or `(Name T1 T2)`) into `(values sym raw-name
# tparams)`.
def xar_split_type_hdr(hdr):
    if (pairp(hdr) and symbolp(head(hdr))):
        return (head(hdr), str(head(hdr)), xar_tparam_strs(tail(hdr), None))
    else:
        return (hdr, (str(hdr) if symbolp(hdr) else ""), None)

# Return true when every element of a proper list is a symbol (validating generic type parameter lists).
def xar_all_syms_p(xs) -> bool:
    return (xar_all_p(xs, (lambda x: symbolp(x))) if al_truthy(xar_proper_list_p(xs)) else None)

# Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)` symbol list.
def xar_fn_hdr_p(hdr):
    return (True if symbolp(hdr) else (((((xar_all_syms_p(tail(hdr)) if (not al_eq(head(hdr), True)) else None) if (not (head(hdr) is None)) else None) if symbolp(head(hdr)) else None) if al_truthy(xar_proper_list_p(hdr)) else None) if pairp(hdr) else None))

# Split a function header (symbol or `(name tp1 ...)`) into `(values fn-sym raw-name tparams)`.
def xar_split_fn_hdr(hdr):
    if (pairp(hdr) and symbolp(head(hdr))):
        return (head(hdr), str(head(hdr)), xar_tparam_strs(tail(hdr), None))
    else:
        return (hdr, (str(hdr) if symbolp(hdr) else ""), None)

# Attach the active generic type-parameter set to an immutable symbol table copy for scoped type rendering.
def xar_stbl_with_tpset(stbl, tpset):
    if (tpset is None):
        return stbl
    else:
        return map_put(({} if (stbl is None) else stbl), "__cur_tpset", tpset)

# Resolve the active generic type-parameter set from an explicit argument or the symbol table's scoped slot.
def xar_eff_tpset(tpset, stbl):
    if (not (tpset is None)):
        return tpset
    elif (stbl is None):
        return None
    else:
        return stbl.get("__cur_tpset")

# Mark a symbol-table copy so Rust `(fn ...)` types inside aliases, structs, ADTs, containers, or nested fn types emit `Box<dyn Fn(...) -> R>`.
def xar_stbl_rust_dyn(stbl, lang):
    if al_equal(lang, "rust"):
        return map_put(({} if (stbl is None) else stbl), "__rust_dyn_fn", True)
    else:
        return stbl

# Find the first unused numeric suffix (`Base2`, `Base3`, ...) for disambiguating colliding generic type parameters.
def xar_tparam_fresh(base: str, k: int, taken: XarStrSet) -> str:
    cand = (base + str(k))
    if (cand in taken):
        return xar_tparam_fresh(base, al_wrap((k + 1)), taken)
    else:
        return cand

# Disambiguate generic type parameters per declaration into distinct PascalCase identifiers and a `raw-low -> rendered` lookup map.
def xar_disambig_tparams_loop(tps, kw, is_go, taken, acc_vs, tpmap):
    if (tps is None):
        return (reverse(acc_vs), tpmap)
    else:
        tp = head(tps)
        base = (xar_go_pascal_ident(tp, kw) if al_truthy(is_go) else xar_pascal_ident(tp, kw))
        chosen = (xar_tparam_fresh(base, 2, taken) if (base in taken) else base)
        ntaken = map_put(taken, chosen, True)
        ntpmap = (tpmap if (tp in tpmap) else map_put(tpmap, tp, chosen))
        return xar_disambig_tparams_loop(tail(tps), kw, is_go, ntaken, cons(chosen, acc_vs), ntpmap)

# Convert a declaration's generic type parameters into collision-free target identifiers and a scoped lookup map.
def xar_disambig_tparams(tps, kw, is_go):
    if (tps is None):
        return (None, None)
    else:
        return xar_disambig_tparams_loop(tps, kw, is_go, {}, None, {})

# Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
# sigil).
def xar_known_prim_type_p(nm0):
    _ub, nm = xar_strip_bang(nm0)
    return (al_equal(nm, "i64") or (al_equal(nm, "int") or (al_equal(nm, "fixnum") or (al_equal(nm, "f64") or (al_equal(nm, "float") or (al_equal(nm, "bool") or (al_equal(nm, "boolean") or (al_equal(nm, "str") or (al_equal(nm, "string") or (al_equal(nm, "sym") or (al_equal(nm, "symbol") or (al_equal(nm, "slice") or (al_equal(nm, "f64-vec") or (al_equal(nm, "i64-vec") or (al_equal(nm, "f32-vec") or (al_equal(nm, "i32-vec") or (al_equal(nm, "u8-vec") or (al_equal(nm, "vec") or (al_equal(nm, "vector") or (al_equal(nm, "pvec") or (al_equal(nm, "map") or (al_equal(nm, "pid") or (al_equal(nm, "any") or (al_equal(nm, "val") or (al_equal(nm, "list") or (al_equal(nm, "pair") or (al_equal(nm, "fn") or (al_equal(nm, "function") or (al_equal(nm, "values") or al_equal(nm, "struct"))))))))))))))))))))))))))))))

# Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file.
def xar_all_tparams_has_p(nm, stbl):
    return ((lambda atp: (al_bool((not (atp is None))) and al_bool((nm in atp))))(stbl.get("__all_tparams")) if (not (stbl is None)) else None)

# Look up the declared type-parameter list for a generic type across qualified, module-local,
# imported, and top-level scopes.
def xar_resolve_type_tparams(hn, stbl, mod_ctx):
    if (stbl is None):
        return None
    else:
        sl = xar_last_slash_loop(hn, 0, al_len(hn), -1)
        if ((sl > 0) and (al_wrap((sl + 1)) < al_len(hn))):
            pfx = al_sub(hn, 0, sl)
            mem = al_sub(hn, al_wrap((sl + 1)), al_len(hn))
            al = (None if (mod_ctx is None) else mod_ctx.get(("__al_" + pfx)))
            tm = (pfx if (al is None) else al)
            return stbl.get(("__type_tparams_" + tm + "/" + mem))
        else:
            hit_cm = (None if (mod_ctx is None) else (lambda cm: (None if (cm is None) else stbl.get(("__type_tparams_" + cm + "/" + hn))))(mod_ctx.get("__curmod")))
            if (not (hit_cm is None)):
                return hit_cm
            else:
                uq = (None if (mod_ctx is None) else mod_ctx.get(("__uq_" + hn)))
                hit_uq = (None if (uq is None) else stbl.get(("__type_tparams_" + uq + "/" + hn)))
                if (not (hit_uq is None)):
                    return hit_uq
                else:
                    return stbl.get(("__type_tparams_" + hn))

# Check whether a type name resolves to a known non-generic (0-arity) struct or ADT in the current
# module context.
def xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx):
    if (stbl is None):
        return None
    else:
        sl = xar_last_slash_loop(nm, 0, al_len(nm), -1)
        if ((sl > 0) and (al_wrap((sl + 1)) < al_len(nm))):
            pfx = al_sub(nm, 0, sl)
            mem = al_sub(nm, al_wrap((sl + 1)), al_len(nm))
            al = (None if (mod_ctx is None) else mod_ctx.get(("__al_" + pfx)))
            tm = (pfx if (al is None) else al)
            return (al_bool((("__type_" + tm + "/" + mem) in stbl)) and al_bool((stbl.get(("__type_tparams_" + tm + "/" + mem)) is None)))
        else:
            hit_cm = (None if (mod_ctx is None) else (lambda cm: (al_bool((not (cm is None))) and (al_bool((("__type_" + cm + "/" + nm) in stbl)) and al_bool((stbl.get(("__type_tparams_" + cm + "/" + nm)) is None)))))(mod_ctx.get("__curmod")))
            if al_truthy(hit_cm):
                return True
            else:
                uq = (None if (mod_ctx is None) else mod_ctx.get(("__uq_" + nm)))
                if ((not (uq is None)) and (("__type_" + uq + "/" + nm) in stbl) and (stbl.get(("__type_tparams_" + uq + "/" + nm)) is None)):
                    return True
                else:
                    return ((al_bool((nm in stbl)) or al_bool((("__type_" + nm) in stbl))) and al_bool((stbl.get(("__type_tparams_" + nm)) is None)))

# Return true when every element of a list is a valid Alien type expression in the current module
# context.
def xar_is_type_expr_list_ctx_p(xs, stbl, tpset, mod_ctx):
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xar_is_type_expr_ctx_p(head(xs), stbl, tpset, mod_ctx))):
        return xar_is_type_expr_list_ctx_p(tail(xs), stbl, tpset, mod_ctx)
    else:
        return None

# Validate whether an S-expression is a well-formed Alien type annotation (primitive, generic param,
# compound, or user type).
def xar_is_type_expr_ctx_p(ty, stbl, tpset, mod_ctx):
    if symbolp(ty):
        isb, nm = xar_strip_bang(string_downcase(str(ty)))
        if al_truthy(isb):
            return al_or(xar_known_prim_type_p(nm), lambda: (True if ((not (tpset is None)) and (nm in tpset)) else xar_all_tparams_has_p(nm, stbl)))
        else:
            return al_or(xar_known_prim_type_p(nm), lambda: (True if ((not (tpset is None)) and (nm in tpset)) else al_or(xar_all_tparams_has_p(nm, stbl), lambda: xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx))))
    elif (pairp(ty) and al_truthy(xar_proper_list_p(ty)) and symbolp(head(ty)) and (not (head(ty) is None)) and (not al_eq(head(ty), True))):
        isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        n = xar_proper_list_len(args)
        if (al_truthy(isb) and al_equal(hn, "vec")):
            return (xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) if al_num_eq(n, 1) else None)
        elif (al_truthy(isb) and al_equal(hn, "map")):
            return (xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) if al_num_eq(n, 2) else None)
        elif al_truthy(isb):
            return None
        elif (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            return (xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) if al_num_eq(n, 1) else None)
        elif al_truthy(xar_str_eq2(hn, "map", "pair")):
            return (xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) if al_num_eq(n, 2) else None)
        elif al_equal(hn, "values"):
            return xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx)
        elif al_equal(hn, "struct"):
            return (xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) if al_num_eq(n, 1) else None)
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            return (((xar_is_type_expr_ctx_p(head(tail(args)), stbl, tpset, mod_ctx) if al_truthy(xar_is_type_expr_list_ctx_p(head(args), stbl, tpset, mod_ctx)) else None) if al_truthy(xar_proper_list_p(head(args))) else None) if al_num_eq(n, 2) else None)
        else:
            tps = xar_resolve_type_tparams(string_downcase(str(head(ty))), stbl, mod_ctx)
            return ((xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) if al_num_eq(n, xar_proper_list_len(tps)) else None) if (not (tps is None)) else None)
    else:
        return None

# Convenience wrapper validating a type expression with local type parameters and no module context.
def xar_is_type_expr_in_p(ty, stbl, tpset):
    return xar_is_type_expr_ctx_p(ty, stbl, tpset, None)

# Convenience wrapper validating a type expression against the top-level symbol table.
def xar_is_type_expr_p(ty, stbl):
    return xar_is_type_expr_ctx_p(ty, stbl, None, None)

# Destructure a parameter or field item into `(values sym has-ty ty has-pred pred)` supporting `(x
# T)` and `(x T pred)` refinements.
def xar_split_typed_param(item):
    if (pairp(item) and symbolp(head(item)) and pairp(tail(item))):
        if (tail(tail(item)) is None):
            return (head(item), True, head(tail(item)), None, None)
        elif (tail(tail(tail(item))) is None):
            return (head(item), True, head(tail(item)), True, head(tail(tail(item))))
        else:
            return (sym("_"), None, None, None, None)
    elif symbolp(item):
        return (item, None, None, None, None)
    else:
        return (sym("_"), None, None, None, None)

# Destructure a possibly typed field/parameter `(name Type)` into `(values sym has-ty ty)`.
def xar_split_typed_item(item):
    sym_2, has_ty, ty, _hp, _p = xar_split_typed_param(item)
    return (sym_2, has_ty, ty)

# Split a `let` binder into `(values lhs has-ty ty)` when written with a gradual type annotation `(x
# Type)`.
def xar_split_let_lhs(lhs):
    if (pairp(lhs) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
        return (head(lhs), True, head(tail(lhs)))
    else:
        return (lhs, None, None)

# Render a list of Alien type expressions into target-language type strings in order.
def xar_render_type_list_in(tys, lang, kw, env, stbl, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xar_render_type_list_in(tail(tys), lang, kw, env, stbl, cons(xar_render_type_in(head(tys), lang, kw, env, stbl), acc))

# Render a list of Alien type expressions without a lexical/module scope environment.
def xar_render_type_list(tys, lang, kw, stbl, acc):
    return xar_render_type_list_in(tys, lang, kw, None, stbl, acc)

# Synthesize positional TypeScript function-type parameter lists (`a0: T0, a1: T1`).
def xar_ts_fn_args_loop(tys, idx, acc):
    if (tys is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_ts_fn_args_loop(tail(tys), al_wrap((idx + 1)), cons(("a" + str(idx) + ": " + head(tys)), acc))

# Translate an Alien type expression (primitives, typed arrays, containers, `values`, `fn`,
# user/generic types) into Python, TS, or Rust syntax.
def xar_render_type_in(ty, lang, kw, env, stbl):
    is_js = xar_str_eq2(lang, "js", "ts")
    if symbolp(ty):
        isb, nm0 = xar_strip_bang(string_downcase(str(ty)))
        nm = nm0
        raw_sym = (al_sub(str(ty), 1, al_len(str(ty))) if al_truthy(isb) else str(ty))
        eff_tp = xar_eff_tpset(None, stbl)
        if ((not (eff_tp is None)) and (nm in eff_tp)):
            hit = eff_tp.get(nm)
            if stringp(hit):
                return hit
            else:
                return xar_pascal_ident(nm, kw)
        elif (al_equal(nm, "i64") or al_equal(nm, "int") or al_equal(nm, "fixnum")):
            return xar_lang_case(lang, "int", "bigint", "i64")
        elif al_truthy(xar_str_eq2(nm, "f64", "float")):
            return xar_lang_case(lang, "float", "number", "f64")
        elif al_truthy(xar_str_eq2(nm, "bool", "boolean")):
            if al_truthy(is_js):
                return "boolean"
            else:
                return "bool"
        elif al_truthy(xar_str_eq2(nm, "str", "string")):
            return xar_lang_case(lang, "str", "string", "String")
        elif al_truthy(xar_str_eq2(nm, "sym", "symbol")):
            return xar_lang_case(lang, "str", "string", "Symbol")
        elif al_equal(nm, "slice"):
            return xar_lang_case(lang, "str", "string", "&str")
        elif al_equal(nm, "f64-vec"):
            return xar_lang_case(lang, "list[float]", "Float64Array", "Vec<f64>")
        elif al_equal(nm, "i64-vec"):
            return xar_lang_case(lang, "list[int]", "bigint[]", "Vec<i64>")
        elif al_equal(nm, "f32-vec"):
            return xar_lang_case(lang, "list[float]", "Float32Array", "Vec<f32>")
        elif al_equal(nm, "i32-vec"):
            return xar_lang_case(lang, "list[int]", "Int32Array", "Vec<i32>")
        elif al_equal(nm, "u8-vec"):
            return xar_lang_case(lang, "list[int]", "Uint8Array", "Vec<u8>")
        elif al_equal(nm, "pid"):
            return "Pid"
        elif (al_equal(nm, "any") or al_equal(nm, "val") or al_equal(nm, "t")):
            return xar_lang_case(lang, "Any", "unknown", "Val")
        elif (al_equal(nm, "list") or al_equal(nm, "vec") or al_equal(nm, "vector") or al_equal(nm, "pvec")):
            return xar_lang_case(lang, "list[Any]", "readonly unknown[]", "Vec<Val>")
        elif al_equal(nm, "map"):
            return xar_lang_case(lang, "dict[Any, Any]", "ReadonlyMap<unknown, unknown>", "HashMap<Val, Val>")
        elif al_equal(nm, "pair"):
            return xar_lang_case(lang, "tuple[Any, Any]", "[unknown, unknown]", "(Val, Val)")
        elif (env is None):
            return xar_lookup_pascal(raw_sym, stbl, kw)
        else:
            return xar_lookup_pascal_in(raw_sym, env, stbl, kw, lang)
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        stbl_sub = xar_stbl_rust_dyn(stbl, lang)
        if (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            elem = (xar_render_type_in(head(args), lang, kw, env, stbl_sub) if pairp(args) else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub))
            return xar_lang_case(lang, ("list[" + elem + "]"), (("readonly (" + elem + ")[]") if (al_truthy(xar_str_contains_p(elem, "=>")) or ((al_len(elem) >= 9) and al_equal(al_sub(elem, 0, 9), "readonly "))) else ("readonly " + elem + "[]")), ("Vec<" + elem + ">"))
        elif al_equal(hn, "map"):
            kt = (xar_render_type_in(head(args), lang, kw, env, stbl_sub) if pairp(args) else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub))
            vt = (xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub) if (pairp(args) and pairp(tail(args))) else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub))
            return xar_lang_case(lang, ("dict[" + kt + ", " + vt + "]"), ("ReadonlyMap<" + kt + ", " + vt + ">"), ("HashMap<" + kt + ", " + vt + ">"))
        elif al_equal(hn, "pair"):
            at = (xar_render_type_in(head(args), lang, kw, env, stbl_sub) if pairp(args) else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub))
            bt = (xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub) if (pairp(args) and pairp(tail(args))) else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub))
            return xar_lang_case(lang, ("tuple[" + at + ", " + bt + "]"), ("[" + at + ", " + bt + "]"), ("(" + at + ", " + bt + ")"))
        elif al_equal(hn, "values"):
            ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None)
            return xar_lang_case(lang, ("tuple[()]" if (ts is None) else ("tuple[" + string_join(ts, ", ") + "]")), ("[" + string_join(ts, ", ") + "]"), ("(" + string_join(ts, ", ") + ")"))
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            ps = (xar_render_type_list_in(head(args), lang, kw, env, stbl_sub, None) if (pairp(args) and al_truthy(xar_proper_list_p(head(args)))) else None)
            rt = (xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub) if (pairp(args) and pairp(tail(args))) else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub))
            rs_dyn = (al_equal(lang, "rust") and (al_bool((not (stbl is None))) and al_bool(("__rust_dyn_fn" in stbl))))
            return xar_lang_case(lang, ("Callable[[" + string_join(ps, ", ") + "], " + rt + "]"), ("((" + xar_ts_fn_args_loop(ps, 0, None) + ") => " + rt + ")"), (("Box<dyn Fn(" + string_join(ps, ", ") + ") -> " + rt + ">") if al_truthy(rs_dyn) else ("impl Fn(" + string_join(ps, ", ") + ") -> " + rt)))
        elif al_equal(hn, "struct"):
            if (pairp(args) and (tail(args) is None)):
                return xar_render_type_in(head(args), lang, kw, env, stbl)
            else:
                return xar_render_type_in(sym("any"), lang, kw, env, stbl)
        else:
            cname = (xar_lookup_pascal(str(head(ty)), stbl, kw) if (env is None) else xar_lookup_pascal_in(str(head(ty)), env, stbl, kw, lang))
            ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None)
            if (ts is None):
                return cname
            elif al_equal(lang, "py"):
                return (cname + "[" + string_join(ts, ", ") + "]")
            else:
                return (cname + "<" + string_join(ts, ", ") + ">")
    else:
        return xar_render_type_in(sym("any"), lang, kw, env, stbl)

# Translate an Alien type expression into target syntax without an active module scope.
def xar_render_type(ty, lang, kw, stbl):
    return xar_render_type_in(ty, lang, kw, None, stbl)

# Insert a list of generic type-parameter names into a lookup set.
def xar_tparam_strs_to_set(tps: XarStrList, m: XarStrSet) -> XarStrSet:
    if (tps is None):
        return m
    else:
        return xar_tparam_strs_to_set(tail(tps), map_put(m, head(tps), True))

# Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
# Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
# typed field `(x i64)` from a field list.
def xar_struct_fields_ctx(form, stbl, tpset, mod_ctx):
    r2 = tail(tail(form))
    if (r2 is None):
        return None
    elif pairp(tail(r2)):
        return r2
    else:
        f0 = head(r2)
        if (f0 is None):
            return None
        elif symbolp(f0):
            return r2
        elif pairp(f0):
            if (symbolp(head(f0)) and pairp(tail(f0)) and (tail(tail(f0)) is None) and al_truthy(xar_is_type_expr_ctx_p(head(tail(f0)), stbl, tpset, mod_ctx))):
                return r2
            else:
                return f0
        else:
            return r2

# Extract normalized struct field specs using a local type-parameter set and no module context.
def xar_struct_fields_with(form, stbl, tpset):
    return xar_struct_fields_ctx(form, stbl, tpset, None)

# Extract normalized struct field specs by deriving the type-parameter set directly from the struct
# header.
def xar_struct_fields(form, stbl):
    _sym, _raw, tps = xar_split_type_hdr(head(tail(form)))
    return xar_struct_fields_with(form, stbl, xar_tparam_strs_to_set(tps, {}))

# Strip optional type annotations from struct/variant field specs, returning bare field name symbols.
def xar_field_names_loop(fields, acc):
    if (fields is None):
        return reverse(acc)
    else:
        fnm, _has, _ty = xar_split_typed_item(head(fields))
        return xar_field_names_loop(tail(fields), cons(fnm, acc))

# Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
# function body.
def xar_split_contracts_loop(forms, reqs_rev, ens_rev, decs_rev):
    if (pairp(forms) and pairp(tail(forms)) and pairp(head(forms)) and symbolp(head(head(forms)))):
        hn = string_downcase(str(head(head(forms))))
        if al_equal(hn, "requires"):
            return xar_split_contracts_loop(tail(forms), xar_rev_append(tail(head(forms)), reqs_rev), ens_rev, decs_rev)
        elif al_equal(hn, "ensures"):
            return xar_split_contracts_loop(tail(forms), reqs_rev, xar_rev_append(tail(head(forms)), ens_rev), decs_rev)
        elif al_equal(hn, "decreases"):
            return xar_split_contracts_loop(tail(forms), reqs_rev, ens_rev, xar_rev_append(tail(head(forms)), decs_rev))
        else:
            return (reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms)
    else:
        return (reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), ([None] if (forms is None) else forms))

# Recognize the ten static capability names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
# `jit`, `try`, `dyn`).
def xar_cap_name_valid_p(low):
    return (al_equal(low, "io") or (al_equal(low, "fs-ro") or (al_equal(low, "fs-rw") or (al_equal(low, "fs") or (al_equal(low, "net") or (al_equal(low, "exec") or (al_equal(low, "actors") or (al_equal(low, "jit") or (al_equal(low, "try") or al_equal(low, "dyn"))))))))))

# Validate a single `!cap` capability annotation symbol.
def xar_cap_sym_valid_p(x):
    return ((lambda s: ((xar_cap_name_valid_p(string_downcase(al_sub(s, 1, al_len(s)))) if al_num_eq(al_at(s, 0), 33) else None) if (al_len(s) > 1) else None))(str(x)) if symbolp(x) else None)

# Validate that every element of a capability list `(!io !fs ...)` is a valid capability symbol.
def xar_cap_list_valid_p(xs) -> bool:
    return (xar_all_p(xs, xar_cap_sym_valid_p) if al_truthy(xar_proper_list_p(xs)) else None)

# Check whether a form is a valid capability spec (either a single `!cap` or a proper list of `!cap`
# symbols).
def xar_cap_spec_valid_p(c0):
    return al_or(xar_cap_sym_valid_p(c0), lambda: (((xar_cap_list_valid_p(c0) if pairp(c0) else None) if al_truthy(xar_proper_list_p(c0)) else None) if pairp(c0) else None))

# Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
# followed by a body.
def xar_split_defun_cap(rest):
    if (pairp(rest) and pairp(tail(rest))):
        c0 = head(rest)
        if al_truthy(xar_cap_spec_valid_p(c0)):
            return (True, c0, tail(rest))
        else:
            return (None, None, rest)
    else:
        return (None, None, rest)

# Format a multi-capability spec list back into `(!a !b)` text for rendered doc comments.
def xar_fmt_cap_spec_list(xs, acc):
    if (xs is None):
        return ("(" + string_join(reverse(acc), " ") + ")")
    else:
        return xar_fmt_cap_spec_list(tail(xs), cons(str(head(xs)), acc))

# Render a single or list capability spec as readable Alien text for header comments.
def xar_fmt_cap_spec(c0):
    if symbolp(c0):
        return str(c0)
    elif pairp(c0):
        return xar_fmt_cap_spec_list(c0, None)
    else:
        return ""

# Split a refined return type `(T pred)` from a compound type expression while honoring local type parameters.
def xar_split_ret_refinement_tp(rawret, stbl, tpset, mod_ctx):
    if (pairp(rawret) and al_truthy(xar_proper_list_p(rawret)) and pairp(tail(rawret)) and (tail(tail(rawret)) is None)):
        t0 = head(rawret)
        p0 = head(tail(rawret))
        if al_eq(p0, sym("result")):
            return (t0, True, p0)
        elif ((not pairp(p0)) or al_truthy(xar_is_type_expr_ctx_p(rawret, stbl, tpset, mod_ctx))):
            return (rawret, None, None)
        else:
            return (t0, True, p0)
    else:
        return (rawret, None, None)

# Split a refined return type `(T pred)` from a compound type expression (such as `(list i64)`) in
# function signatures.
def xar_split_ret_refinement_ctx(rawret, stbl, mod_ctx):
    return xar_split_ret_refinement_tp(rawret, stbl, None, mod_ctx)

# Top-level wrapper splitting a refined return type `(T pred)` without a module context.
def xar_split_ret_refinement(rawret, stbl):
    return xar_split_ret_refinement_ctx(rawret, stbl, None)

# Peel an optional `-> RetType` annotation off the start of a function's body forms.
def xar_split_defun_body(rest):
    if (pairp(rest) and symbolp(head(rest)) and al_eq(head(rest), sym("->")) and pairp(tail(rest)) and pairp(tail(tail(rest)))):
        return (True, head(tail(rest)), tail(tail(rest)))
    else:
        return (None, None, ([None] if (rest is None) else rest))

# Parse a function header's optional return type, capability spec, contract clauses
# (`requires`/`ensures`/`decreases`), and body.
def xar_split_defun_parts_ex(rest):
    has_ret, ret_ty, after_ret = xar_split_defun_body(rest)
    has_cap, cap_spec, rem = xar_split_defun_cap(after_ret)
    reqs, ens, decs, body = xar_split_contracts_loop(rem, None, None, None)
    return (has_ret, ret_ty, has_cap, cap_spec, reqs, ens, decs, body)

# Parse a function's return type, contracts, and body while ignoring its capability annotation.
def xar_split_defun_parts(rest):
    has_ret, ret_ty, _hc, _cs, reqs, ens, decs, body = xar_split_defun_parts_ex(rest)
    return (has_ret, ret_ty, reqs, ens, decs, body)

# Push elements of a (possibly dotted) S-expression onto an explicit worklist stack for
# tail-recursive traversal.
def xar_push_list_rev(xs, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xar_push_list_rev(tail(xs), cons(head(xs), stk))
    else:
        return cons(xs, stk)

# Test whether a callee name is an mmap, Unix-socket, or streaming subprocess pipe I/O primitive
# counted in the render summary banner.
def xar_is_io_builtin_p(hn):
    return (al_equal(hn, "mmap-file") or (al_equal(hn, "unix-listen") or (al_equal(hn, "unix-accept") or (al_equal(hn, "unix-connect") or (al_equal(hn, "unix-read-line") or (al_equal(hn, "unix-write") or (al_equal(hn, "unix-close") or (al_equal(hn, "proc-spawn") or (al_equal(hn, "proc-write") or (al_equal(hn, "proc-read-line") or al_equal(hn, "proc-wait")))))))))))

# Tail-recursive AST walk counting effectful primitives (`sys-exec`, JIT, `spawn`, `pmap`,
# mmap/socket I/O) outside quotes.
def xar_prescan_expr_loop(stk, sx, jt, sp, pm, io):
    if (stk is None):
        return (sx, jt, sp, pm, io)
    else:
        e = head(stk)
        rem = tail(stk)
        if (not pairp(e)):
            return xar_prescan_expr_loop(rem, sx, jt, sp, pm, io)
        else:
            hd = head(e)
            if (not symbolp(hd)):
                return xar_prescan_expr_loop(xar_push_list_rev(e, rem), sx, jt, sp, pm, io)
            else:
                hn = str(hd)
                if al_truthy(xar_str_eq2(hn, "quote", "__xa_vec_lit")):
                    return xar_prescan_expr_loop(rem, sx, jt, sp, pm, io)
                else:
                    nsx = (al_wrap((sx + 1)) if al_equal(hn, "sys-exec") else sx)
                    njt = (al_wrap((jt + 1)) if (al_equal(hn, "xa-jit-call") or al_equal(hn, "xa-jit-sandbox") or al_equal(hn, "xa-jit-sandbox-stats") or al_equal(hn, "xa-jit-sandbox-isolated")) else jt)
                    nsp = (al_wrap((sp + 1)) if al_equal(hn, "spawn") else sp)
                    npm = (al_wrap((pm + 1)) if al_equal(hn, "pmap") else pm)
                    nio = (al_wrap((io + 1)) if al_truthy(xar_is_io_builtin_p(hn)) else io)
                    return xar_prescan_expr_loop(xar_push_list_rev(tail(e), rem), nsx, njt, nsp, npm, nio)

# Check whether any field of a `data` variant sanitizes to a candidate JS/TS discriminant property
# name.
def xar_data_fields_have_name_p(fields, target, kw):
    if (fields is None):
        return None
    else:
        fsym, _has, _ty = xar_split_typed_item(head(fields))
        fnm = xar_sanitize_ident(str(fsym), "js", kw)
        if al_equal(fnm, target):
            return True
        else:
            return xar_data_fields_have_name_p(tail(fields), target, kw)

# Check whether any variant of an ADT already uses a candidate discriminant property name.
def xar_data_variants_have_field_p(variants, target, kw):
    if (variants is None):
        return None
    else:
        v = head(variants)
        if (pairp(v) and al_truthy(xar_data_fields_have_name_p(tail(v), target, kw))):
            return True
        else:
            return xar_data_variants_have_field_p(tail(variants), target, kw)

# Prepend `_` to the JS/TS ADT discriminant tag (`tag`, `_tag`, ...) until it avoids every variant
# field name.
def xar_data_pick_dtag_loop(variants, cand, kw):
    if al_truthy(xar_data_variants_have_field_p(variants, cand, kw)):
        return xar_data_pick_dtag_loop(variants, ("_" + cand), kw)
    else:
        return cand

# Choose a collision-free discriminant property name (`tag` by default) for a JS/TS tagged-union ADT.
def xar_data_pick_dtag(variants):
    return xar_data_pick_dtag_loop(variants, "tag", xar_kw_js())

# Mark which variant fields recursively reference the enclosing ADT so Rust rendering wraps them in
# `Box<T>`.
def xar_data_self_flags(fields, tlow, acc):
    if (fields is None):
        return reverse(acc)
    else:
        _fsym, has_ty, ty = xar_split_typed_item(head(fields))
        is_self = (((symbolp(ty) and al_equal(string_downcase(str(ty)), tlow)) or (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), tlow)))) if al_truthy(has_ty) else None)
        return xar_data_self_flags(tail(fields), tlow, cons(is_self, acc))

# Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
# variant names before reader case-folding.
def xar_scan_decl_cases_loop(src, idx, n, depth, kind, inmod, quoted, cases):
    p = xar_skip_ws(src, idx, n)
    if (p >= n):
        return cases
    else:
        cc = al_at(src, p)
        d_top = (2 if al_truthy(inmod) else 1)
        d_hdr = (3 if al_truthy(inmod) else 2)
        if al_num_eq(cc, 39):
            return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, depth, kind, inmod, (True if al_num_eq(depth, 0) else quoted), cases)
        elif al_num_eq(cc, 34):
            sr = xar_scan_str_fast(src, al_wrap((p + 1)), n)
            if (head(sr) is None):
                return cases
            else:
                nkind = (0 if (al_num_eq(depth, d_top) and (al_num_eq(kind, 1) or al_num_eq(kind, 2) or al_num_eq(kind, 3))) else kind)
                return xar_scan_decl_cases_loop(src, head(tail(sr)), n, depth, nkind, inmod, None, cases)
        elif (al_num_eq(cc, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            nkind = (0 if al_num_eq(depth, 0) else (6 if (al_num_eq(depth, d_top) and al_num_eq(kind, 4)) else (0 if (al_num_eq(depth, d_top) and (al_num_eq(kind, 1) or al_num_eq(kind, 2) or al_num_eq(kind, 3))) else kind)))
            return xar_scan_decl_cases_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
        elif al_num_eq(cc, 40):
            nkind = ((0 if al_truthy(quoted) else 1) if al_num_eq(depth, 0) else (1 if (al_num_eq(depth, 1) and al_num_eq(kind, 11)) else (7 if (al_num_eq(depth, d_top) and al_num_eq(kind, 2)) else (8 if (al_num_eq(depth, d_top) and al_num_eq(kind, 3)) else (5 if (al_num_eq(depth, d_top) and al_num_eq(kind, 4)) else (0 if (al_num_eq(depth, d_top) and (al_num_eq(kind, 1) or al_num_eq(kind, 2) or al_num_eq(kind, 3))) else (6 if (al_num_eq(depth, d_hdr) and al_num_eq(kind, 5)) else kind)))))))
            return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
        elif al_num_eq(cc, 41):
            if (depth <= 0):
                return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, 0, 0, None, None, cases)
            else:
                nd = al_wrap((depth - 1))
                ninmod = (None if al_num_eq(nd, 0) else inmod)
                nd_top = (2 if al_truthy(ninmod) else 1)
                nkind = (0 if al_num_eq(nd, 0) else (11 if (al_truthy(ninmod) and al_num_eq(nd, 1)) else (4 if (al_num_eq(nd, nd_top) and (al_num_eq(kind, 5) or al_num_eq(kind, 6) or al_num_eq(kind, 7) or al_num_eq(kind, 9))) else kind)))
                return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, nd, nkind, ninmod, None, cases)
        else:
            end0 = xar_atom_end(src, p, n, p)
            end = (al_wrap((p + 1)) if (end0 <= p) else end0)
            tok = al_sub(src, p, end)
            low = string_downcase(tok)
            if (al_num_eq(depth, d_top) and al_num_eq(kind, 1)):
                nk = (2 if al_equal(low, "data") else (3 if (al_equal(low, "struct") or al_equal(low, "defstruct") or al_equal(low, "type")) else (10 if (al_num_eq(depth, 1) and al_equal(low, "module")) else 0)))
                return xar_scan_decl_cases_loop(src, end, n, depth, nk, inmod, None, cases)
            elif (al_num_eq(depth, 1) and al_num_eq(kind, 10)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 11, True, None, cases)
            elif (al_num_eq(depth, d_top) and al_num_eq(kind, 2)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, map_put(cases, low, tok))
            elif (al_num_eq(depth, d_top) and al_num_eq(kind, 3)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 0, inmod, None, map_put(cases, low, tok))
            elif (al_num_eq(depth, d_hdr) and al_num_eq(kind, 7)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 9, inmod, None, map_put(cases, low, tok))
            elif (al_num_eq(depth, d_hdr) and al_num_eq(kind, 8)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 0, inmod, None, map_put(cases, low, tok))
            elif (al_num_eq(depth, d_top) and al_num_eq(kind, 4)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, map_put(cases, low, tok))
            elif (al_num_eq(depth, d_hdr) and al_num_eq(kind, 5)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 6, inmod, None, map_put(cases, low, tok))
            else:
                return xar_scan_decl_cases_loop(src, end, n, depth, kind, inmod, None, cases)

# Build a lowercased-to-original-case map for type and variant declarations from raw Alien source
# text.
def xar_scan_decl_cases(src):
    if ((src is None) or (not stringp(src))):
        return {}
    else:
        n = al_len(src)
        return xar_scan_decl_cases_loop(src, xar_skip_shebang(src, n), n, 0, 0, None, None, {})

# Advance past leading `;` comment delimiters so extracted docblock text begins at the comment body.
def xar_doc_strip_semi(s, i, end):
    if ((i < end) and al_num_eq(al_at(s, i), 59)):
        return xar_doc_strip_semi(s, al_wrap((i + 1)), end)
    else:
        return i

# Trim trailing CR bytes from CRLF comment lines so scanned docblocks stay LF-normalized.
def xar_doc_strip_cr(s, i, end):
    if ((end > i) and al_num_eq(al_at(s, al_wrap((end - 1))), 13)):
        return xar_doc_strip_cr(s, i, al_wrap((end - 1)))
    else:
        return end

# Detect decorative divider lines (`===`, `---`, `***`, etc.) so section rules never attach as docblocks.
def xar_doc_divider_loop(s, i, n, cnt):
    if (i >= n):
        return al_bool((cnt >= 3))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 9)):
            return xar_doc_divider_loop(s, al_wrap((i + 1)), n, cnt)
        elif (al_num_eq(c, 61) or al_num_eq(c, 45) or al_num_eq(c, 95) or al_num_eq(c, 42) or al_num_eq(c, 126) or al_num_eq(c, 35)):
            return xar_doc_divider_loop(s, al_wrap((i + 1)), n, al_wrap((cnt + 1)))
        else:
            return None

# Strip comment delimiters and one optional space from a comment line, resetting pending lines on divider banners.
def xar_doc_add_comment_line(src, i, end, pending):
    e = xar_doc_strip_cr(src, i, end)
    s0 = xar_doc_strip_semi(src, i, e)
    s1 = (al_wrap((s0 + 1)) if ((s0 < e) and al_num_eq(al_at(src, s0), 32)) else s0)
    line = al_sub(src, s1, e)
    if al_truthy(xar_doc_divider_loop(line, 0, al_len(line), 0)):
        return None
    else:
        return cons(line, pending)

# Tail-recursively check whether a slice contains only spaces, tabs, or CR bytes for docblock trimming.
def xar_doc_blank_loop(s, i, n):
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xar_doc_blank_loop(s, al_wrap((i + 1)), n)
        else:
            return None

# Check whether a scanned docblock line is whitespace-only so outer blank lines can be stripped.
def xar_doc_blank_line_p(s):
    return xar_doc_blank_loop(s, 0, al_len(s))

# Drop leading blank lines from an accumulated docblock line list before finalizing it.
def xar_doc_trim_head(xs):
    if (xs is None):
        return None
    elif al_truthy(xar_doc_blank_line_p(head(xs))):
        return xar_doc_trim_head(tail(xs))
    else:
        return xs

# Trim outer blank lines and restore top-to-bottom order for a collected docblock, returning nil if empty.
def xar_doc_finalize(pending):
    t1 = xar_doc_trim_head(pending)
    if (t1 is None):
        return None
    else:
        return xar_doc_trim_head(reverse(t1))

# Finalize pending docblock lines and store them under a form's positional key when non-empty.
def xar_doc_put(docmap, key, pending):
    lines = xar_doc_finalize(pending)
    if (lines is None):
        return docmap
    else:
        return map_put(docmap, key, lines)

# Advance past whitespace and comments at docblock-eligible depths, collecting contiguous comment lines and resetting on blank lines.
def xar_doc_skip_ws(src, i, n, at_bol, pending):
    if (i >= n):
        return (n, pending)
    else:
        cc = al_at(src, i)
        if (al_num_eq(cc, 32) or al_num_eq(cc, 9) or al_num_eq(cc, 13) or al_num_eq(cc, 11) or al_num_eq(cc, 12)):
            return xar_doc_skip_ws(src, al_wrap((i + 1)), n, at_bol, pending)
        elif al_num_eq(cc, 10):
            return xar_doc_skip_ws(src, al_wrap((i + 1)), n, True, (None if al_truthy(at_bol) else pending))
        elif al_num_eq(cc, 59):
            nl = bytes_find_byte(src, al_wrap((i + 1)), 10)
            end = (n if (nl < 0) else nl)
            nxt = (n if (nl < 0) else al_wrap((nl + 1)))
            npend = (xar_doc_add_comment_line(src, i, end, pending) if al_truthy(at_bol) else pending)
            return xar_doc_skip_ws(src, nxt, n, True, npend)
        else:
            return (i, pending)

# Walk raw Alien source tracking paren depth and top-level `(module ...)` state to index contiguous docblocks
# under `t:<idx>` (top-level) and `m:<mod>:<subidx>` (module-level) positional keys.
def xar_scan_docblocks_loop(src, idx, n, depth, mod_st, top_idx, sub_idx, quoted, at_bol, pending, docmap):
    collect_p = (al_bool((not al_truthy(quoted))) and (al_bool(al_num_eq(depth, 0)) or (al_bool(al_num_eq(depth, 1)) and al_bool(al_num_eq(mod_st, 3)))))
    p, pend = (xar_doc_skip_ws(src, idx, n, at_bol, pending) if al_truthy(collect_p) else (xar_skip_ws(src, idx, n), None))
    if (p >= n):
        return docmap
    else:
        cc = al_at(src, p)
        if (al_num_eq(cc, 39) or al_num_eq(cc, 96) or al_num_eq(cc, 44)):
            step = (2 if (al_num_eq(cc, 44) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64)) else 1)
            nmod = (0 if (al_num_eq(depth, 1) and (al_num_eq(mod_st, 1) or al_num_eq(mod_st, 2))) else mod_st)
            nq = (True if (al_num_eq(depth, 0) or (al_num_eq(depth, 1) and al_num_eq(mod_st, 3))) else quoted)
            return xar_scan_docblocks_loop(src, al_wrap((p + step)), n, depth, nmod, top_idx, sub_idx, nq, None, None, docmap)
        elif al_num_eq(cc, 34):
            nxt = xar_cs_skip_str(src, al_wrap((p + 1)), n)
            nmod = (0 if (al_num_eq(depth, 1) and (al_num_eq(mod_st, 1) or al_num_eq(mod_st, 2))) else mod_st)
            ntop = (al_wrap((top_idx + 1)) if al_num_eq(depth, 0) else top_idx)
            nsub = (al_wrap((sub_idx + 1)) if (al_num_eq(depth, 1) and al_num_eq(mod_st, 3)) else sub_idx)
            return xar_scan_docblocks_loop(src, nxt, n, depth, nmod, ntop, nsub, None, None, None, docmap)
        elif (al_num_eq(cc, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            nmod = (0 if al_num_eq(depth, 0) else (0 if (al_num_eq(depth, 1) and (al_num_eq(mod_st, 1) or al_num_eq(mod_st, 2))) else mod_st))
            return xar_scan_docblocks_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nmod, top_idx, sub_idx, None, None, None, docmap)
        elif al_num_eq(cc, 40):
            if al_num_eq(depth, 0):
                dm2 = (docmap if al_truthy(quoted) else xar_doc_put(docmap, ("t:" + str(top_idx)), pend))
                nmod = (0 if al_truthy(quoted) else 1)
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 1, nmod, top_idx, 0, None, None, None, dm2)
            elif (al_num_eq(depth, 1) and al_num_eq(mod_st, 3)):
                dm2 = (docmap if al_truthy(quoted) else xar_doc_put(docmap, ("m:" + str(top_idx) + ":" + str(sub_idx)), pend))
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 2, 3, top_idx, sub_idx, None, None, None, dm2)
            else:
                nmod = (0 if (al_num_eq(depth, 1) and (al_num_eq(mod_st, 1) or al_num_eq(mod_st, 2))) else mod_st)
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), nmod, top_idx, sub_idx, None, None, None, docmap)
        elif al_num_eq(cc, 41):
            if (depth <= 0):
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 0, 0, top_idx, 0, None, None, None, docmap)
            elif al_num_eq(depth, 1):
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
            elif (al_num_eq(depth, 2) and al_num_eq(mod_st, 3)):
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, docmap)
            else:
                return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, al_wrap((depth - 1)), mod_st, top_idx, sub_idx, None, None, None, docmap)
        else:
            end0 = xar_atom_end(src, p, n, p)
            end = (al_wrap((p + 1)) if (end0 <= p) else end0)
            if al_num_eq(depth, 0):
                return xar_scan_docblocks_loop(src, end, n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
            elif (al_num_eq(depth, 1) and al_num_eq(mod_st, 1)):
                tok = al_sub(src, p, end)
                low = string_downcase(tok)
                nmod = (2 if (al_equal(low, "module") or al_equal(tok, "|module|")) else 0)
                return xar_scan_docblocks_loop(src, end, n, 1, nmod, top_idx, 0, None, None, None, docmap)
            elif (al_num_eq(depth, 1) and al_num_eq(mod_st, 2)):
                return xar_scan_docblocks_loop(src, end, n, 1, 3, top_idx, 0, None, None, None, docmap)
            elif (al_num_eq(depth, 1) and al_num_eq(mod_st, 3)):
                return xar_scan_docblocks_loop(src, end, n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, docmap)
            else:
                return xar_scan_docblocks_loop(src, end, n, depth, mod_st, top_idx, sub_idx, None, None, None, docmap)

# Build a positional docblock map from raw Alien source text, returning an empty map for non-string or nil input.
def xar_scan_docblocks(src):
    if ((src is None) or (not stringp(src))):
        return {}
    else:
        n = al_len(src)
        return xar_scan_docblocks_loop(src, xar_skip_shebang(src, n), n, 0, 0, 0, 0, None, True, None, {})

# Compute the base PascalCase identifier for a type or variant, honoring original source casing when
# scanned.
def xar_pascal_base_for(raw, cases):
    low = string_downcase(raw)
    orig = (lambda c: (raw if (c is None) else c))((None if (cases is None) else cases.get(low)))
    return xar_pascal_loop(orig, 0, al_len(orig), True, None)

# Record declared generic type parameters (and their disambiguated Python TypeVar names) in the symbol table.
def xar_add_tparams_map(tps, stbl):
    if (tps is None):
        return stbl
    else:
        tvars, _tpm = xar_disambig_tparams(tps, xar_kw_py(), None)
        old = stbl.get("__all_tparams")
        m0 = ({} if (old is None) else old)
        m1 = xar_tparam_strs_to_set(tps, m0)
        oldv = stbl.get("__all_tvar_names")
        v0 = ({} if (oldv is None) else oldv)
        v1 = xar_tparam_strs_to_set(tvars, v0)
        return map_put(map_put(map_put(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", True)

# Register a list of value/function symbols as members defined inside an inline module.
def xar_mod_add_defs_list(mdefs, names):
    if (names is None):
        return mdefs
    else:
        return xar_mod_add_defs_list(map_put(mdefs, string_downcase(str(head(names))), True), tail(names))

# Register generated `<struct>-<field>` getters and `<struct>-with-<field>` updaters in an inline
# module's definition set.
def xar_mod_add_struct_def_names(mdefs, slow, fnames):
    if (fnames is None):
        return mdefs
    else:
        fn = string_downcase(str(head(fnames)))
        d1 = map_put(map_put(mdefs, (slow + "-" + fn), True), (slow + "-with-" + fn), True)
        return xar_mod_add_struct_def_names(d1, slow, tail(fnames))

# Register ADT variant constructors, `-p` predicates, and `<variant>-<field>` accessors in an inline
# module's definition set.
def xar_mod_add_data_var_defs(mdefs, variants):
    if (variants is None):
        return mdefs
    else:
        v = head(variants)
        if symbolp(v):
            vlow = string_downcase(str(v))
            return xar_mod_add_data_var_defs(map_put(map_put(mdefs, vlow, True), (vlow + "-p"), True), tail(variants))
        elif (pairp(v) and symbolp(head(v))):
            vlow = string_downcase(str(head(v)))
            fnames = xar_field_names_loop(tail(v), None)
            d0 = map_put(map_put(mdefs, vlow, True), (vlow + "-p"), True)
            d1 = xar_mod_add_variant_field_defs(d0, vlow, fnames)
            return xar_mod_add_data_var_defs(d1, tail(variants))
        else:
            return xar_mod_add_data_var_defs(mdefs, tail(variants))

# Register `<variant>-<field>` accessor names for one ADT variant in an inline module's definition
# set.
def xar_mod_add_variant_field_defs(mdefs, vlow, fnames):
    if (fnames is None):
        return mdefs
    else:
        fn = string_downcase(str(head(fnames)))
        return xar_mod_add_variant_field_defs(map_put(mdefs, (vlow + "-" + fn), True), vlow, tail(fnames))

# Record an inline module's `(export ...)` symbols (or `*`/`:all` wildcard export) in the symbol
# table.
def xar_prescan_mod_exps(args, stbl, mlow):
    if (args is None):
        return stbl
    else:
        a = head(args)
        if symbolp(a):
            low = string_downcase(str(a))
            if al_truthy(xar_str_eq2(low, "*", ":all")):
                return xar_prescan_mod_exps(tail(args), map_put(stbl, ("__mod_exp_all_" + mlow), True), mlow)
            else:
                cur = stbl.get(("__mod_exps_" + mlow))
                m1 = map_put(({} if (cur is None) else cur), low, True)
                return xar_prescan_mod_exps(tail(args), map_put(stbl, ("__mod_exps_" + mlow), m1), mlow)
        else:
            return xar_prescan_mod_exps(tail(args), stbl, mlow)

# Add a lowercased value/function name to an inline module's `__mod_defs_<mod>` registry when inside
# a module.
def xar_mod_put_def(stbl, mod_pfx, sym_low):
    if (mod_pfx is None):
        return stbl
    else:
        cur = stbl.get(("__mod_defs_" + mod_pfx))
        return map_put(stbl, ("__mod_defs_" + mod_pfx), map_put(({} if (cur is None) else cur), sym_low, True))

# Register every variant of a `data` ADT in the symbol table with its fields, owning ADT, recursion
# flags, and PascalCase base.
def xar_prescan_data_variants(tlow, variants, stbl, cases, mod_pfx):
    if (variants is None):
        return stbl
    else:
        v = head(variants)
        if symbolp(v):
            vraw = str(v)
            vlow = string_downcase(vraw)
            pbase = xar_pascal_base_for(vraw, cases)
            key = (vlow if (mod_pfx is None) else (mod_pfx + "/" + vlow))
            st0 = map_put(map_put(map_put(map_put(stbl, key, None), ("__adt_" + key), tlow), ("__adt_self_" + key), None), ("__pascal_" + key), pbase)
            return xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        elif (pairp(v) and symbolp(head(v))):
            vraw = str(head(v))
            vlow = string_downcase(vraw)
            pbase = xar_pascal_base_for(vraw, cases)
            fnames = xar_field_names_loop(tail(v), None)
            sflags = xar_data_self_flags(tail(v), tlow, None)
            key = (vlow if (mod_pfx is None) else (mod_pfx + "/" + vlow))
            st0 = map_put(map_put(map_put(map_put(stbl, key, fnames), ("__adt_" + key), tlow), ("__adt_self_" + key), sflags), ("__pascal_" + key), pbase)
            return xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        else:
            return xar_prescan_data_variants(tlow, tail(variants), stbl, cases, mod_pfx)

# First pre-scan pass registering inline modules, exports, defs, `struct`/`data` headers, type
# parameters, and ADT variants.
def xar_prescan_type_hdrs_loop(forms, stbl, cases, mod_pfx):
    if (forms is None):
        return stbl
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_prescan_type_hdrs_loop(rem, stbl, cases, mod_pfx)
        else:
            hn = str(head(f))
            if (al_equal(hn, "module") and pairp(tail(f)) and symbolp(head(tail(f)))):
                mpfx = string_downcase(str(head(tail(f))))
                s0 = map_put(stbl, ("__inline_mod_" + mpfx), True)
                s1 = xar_prescan_type_hdrs_loop(tail(tail(f)), s0, cases, mpfx)
                return xar_prescan_type_hdrs_loop(rem, s1, cases, mod_pfx)
            elif (al_equal(hn, "export") and (not (mod_pfx is None))):
                return xar_prescan_type_hdrs_loop(rem, xar_prescan_mod_exps(tail(f), stbl, mod_pfx), cases, mod_pfx)
            elif ((al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")) and pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                return xar_prescan_type_hdrs_loop(rem, xar_mod_put_def(stbl, mod_pfx, string_downcase(fraw)), cases, mod_pfx)
            elif (al_equal(hn, "type") and pairp(tail(f)) and pairp(tail(tail(f))) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _tsym, traw, tps = xar_split_type_hdr(head(tail(f)))
                tlow = string_downcase(traw)
                tpbase = xar_pascal_base_for(traw, cases)
                key = (tlow if (mod_pfx is None) else (mod_pfx + "/" + tlow))
                st0 = map_put(map_put(map_put(stbl, ("__type_" + key), True), ("__pascal_" + key), tpbase), "__has_type_alias", True)
                st1 = (st0 if (tps is None) else map_put(st0, ("__type_tparams_" + key), tps))
                st2 = xar_mod_put_def(st1, mod_pfx, tlow)
                return xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and pairp(tail(f)) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _ssym, sname, tps = xar_split_type_hdr(head(tail(f)))
                slow = string_downcase(sname)
                pbase = xar_pascal_base_for(sname, cases)
                key = (slow if (mod_pfx is None) else (mod_pfx + "/" + slow))
                st0 = map_put(map_put(stbl, ("__type_" + key), True), ("__pascal_" + key), pbase)
                st1 = (st0 if (tps is None) else xar_add_tparams_map(tps, map_put(st0, ("__type_tparams_" + key), tps)))
                st2 = xar_mod_put_def(xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, slow), mod_pfx, ("make-" + slow)), mod_pfx, (slow + "-p"))
                return xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            elif (al_equal(hn, "data") and pairp(tail(f)) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _tsym, traw, tps = xar_split_type_hdr(head(tail(f)))
                tlow = string_downcase(traw)
                tpbase = xar_pascal_base_for(traw, cases)
                dtag = xar_data_pick_dtag(tail(tail(f)))
                key = (tlow if (mod_pfx is None) else (mod_pfx + "/" + tlow))
                st0 = map_put(map_put(map_put(stbl, ("__type_" + key), True), ("__adt_dtag_" + key), dtag), ("__pascal_" + key), tpbase)
                st1 = (st0 if (tps is None) else xar_add_tparams_map(tps, map_put(st0, ("__type_tparams_" + key), tps)))
                st2 = xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, tlow), mod_pfx, (tlow + "-p"))
                md0 = ({} if (mod_pfx is None) else al_map_get_or(st2, ("__mod_defs_" + mod_pfx), {}))
                md1 = xar_mod_add_data_var_defs(md0, tail(tail(f)))
                st3 = (st2 if (mod_pfx is None) else map_put(st2, ("__mod_defs_" + mod_pfx), md1))
                st4 = xar_prescan_data_variants(tlow, tail(tail(f)), st3, cases, mod_pfx)
                return xar_prescan_type_hdrs_loop(rem, map_put(st4, "__has_adt", True), cases, mod_pfx)
            else:
                return xar_prescan_type_hdrs_loop(rem, stbl, cases, mod_pfx)

# Create a module-resolution context map seeded with the current inline module name (if any).
def xar_mod_ctx_empty(curmod):
    if (curmod is None):
        return {}
    else:
        return map_put({}, "__curmod", curmod)

# Bind explicitly listed `:only` imported symbols to their source module in a pre-scan module
# context.
def xar_mod_ctx_add_only(ctx, tm, xs):
    if (xs is None):
        return ctx
    elif pairp(xs):
        return xar_mod_ctx_add_only(map_put(ctx, ("__uq_" + string_downcase(str(head(xs)))), tm), tm, tail(xs))
    else:
        return ctx

# Bind all exported or defined symbols of an imported inline module into a pre-scan module context.
def xar_mod_ctx_add_all_mod(ctx, tm, mdefs):
    if (mdefs is None):
        return ctx
    else:
        return xar_mod_ctx_add_only_keys(ctx, tm, map_keys(mdefs))

# Tail-recursively register a list of lowercased member keys as unqualified imports from a target
# module.
def xar_mod_ctx_add_only_keys(ctx, tm, ks):
    if (ks is None):
        return ctx
    else:
        return xar_mod_ctx_add_only_keys(map_put(ctx, ("__uq_" + head(ks)), tm), tm, tail(ks))

# Update a pre-scan module context with an `(import ...)` form's alias (`:as`), `:only` filter, or
# whole-module exports.
def xar_mod_ctx_apply_import(ctx, f, stbl):
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return ctx
    else:
        tm = string_downcase(str(head(tail(f))))
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
        apfx = (string_downcase(str(alias)) if al_truthy(has_al) else tm)
        c1 = map_put(ctx, ("__al_" + apfx), tm)
        if al_truthy(has_al):
            return c1
        elif (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))):
            return xar_mod_ctx_add_only(c1, tm, onlys)
        else:
            exps = (None if (stbl is None) else stbl.get(("__mod_exps_" + tm)))
            if (not (exps is None)):
                return xar_mod_ctx_add_all_mod(c1, tm, exps)
            else:
                return xar_mod_ctx_add_all_mod(c1, tm, (None if (stbl is None) else stbl.get(("__mod_defs_" + tm))))

# Second pre-scan pass resolving `struct` field lists (now that all type headers are known) and
# registering struct accessors.
def xar_prescan_type_fields_loop(forms, stbl, mod_ctx, mod_pfx):
    if (forms is None):
        return stbl
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_prescan_type_fields_loop(rem, stbl, mod_ctx, mod_pfx)
        else:
            hn = str(head(f))
            if (al_equal(hn, "module") and pairp(tail(f)) and symbolp(head(tail(f)))):
                mpfx = string_downcase(str(head(tail(f))))
                s1 = xar_prescan_type_fields_loop(tail(tail(f)), stbl, xar_mod_ctx_empty(mpfx), mpfx)
                return xar_prescan_type_fields_loop(rem, s1, mod_ctx, mod_pfx)
            elif al_equal(hn, "import"):
                return xar_prescan_type_fields_loop(rem, stbl, xar_mod_ctx_apply_import(mod_ctx, f, stbl), mod_pfx)
            elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and pairp(tail(f)) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _ssym, sname, tps = xar_split_type_hdr(head(tail(f)))
                slow = string_downcase(sname)
                tpset = xar_tparam_strs_to_set(tps, {})
                fields = xar_struct_fields_ctx(f, stbl, tpset, mod_ctx)
                fnames = xar_field_names_loop(fields, None)
                st0 = (map_put(map_put(stbl, sname, fnames), slow, fnames) if (mod_pfx is None) else (lambda qlow: (lambda md0: map_put(map_put(map_put(stbl, (mod_pfx + "/" + sname), fnames), qlow, fnames), ("__mod_defs_" + mod_pfx), xar_mod_add_struct_def_names(md0, slow, fnames)))(al_map_get_or(stbl, ("__mod_defs_" + mod_pfx), {})))((mod_pfx + "/" + slow)))
                return xar_prescan_type_fields_loop(rem, st0, mod_ctx, mod_pfx)
            else:
                return xar_prescan_type_fields_loop(rem, stbl, mod_ctx, mod_pfx)

# Extract refinement predicate expressions from typed function parameters so effect pre-scanning
# inspects them too.
def xar_prescan_param_preds(ps, acc):
    if (ps is None):
        return reverse(acc)
    elif pairp(ps):
        _sym, _ht, _ty, hp, pred = xar_split_typed_param(head(ps))
        return xar_prescan_param_preds(tail(ps), (cons(pred, acc) if al_truthy(hp) else acc))
    else:
        return reverse(acc)

# Third pre-scan pass counting functions, types, effectful definitions, and effectful primitives
# across top-level and module bodies.
def xar_prescan_top_loop_mod(forms, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx):
    if (forms is None):
        return [df, st, ef, sx, jt, sp, pm, stbl, io]
    else:
        f = head(forms)
        rem = tail(forms)
        if (not pairp(f)):
            return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
        else:
            hd = head(f)
            if (not symbolp(hd)):
                nsx, njt, nsp, npm, nio = xar_prescan_expr_loop([f], sx, jt, sp, pm, io)
                return xar_prescan_top_loop_mod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
            else:
                hn = str(hd)
                if (al_equal(hn, "module") and pairp(tail(f)) and symbolp(head(tail(f)))):
                    mpfx = string_downcase(str(head(tail(f))))
                    mres = xar_prescan_top_loop_mod(tail(tail(f)), df, st, ef, sx, jt, sp, pm, io, stbl, cases, xar_mod_ctx_empty(mpfx), mpfx)
                    return xar_prescan_top_loop_mod(rem, al_at(mres, 0), al_at(mres, 1), al_at(mres, 2), al_at(mres, 3), al_at(mres, 4), al_at(mres, 5), al_at(mres, 6), al_at(mres, 8), al_at(mres, 7), cases, mod_ctx, mod_pfx)
                elif al_equal(hn, "import"):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xar_mod_ctx_apply_import(mod_ctx, f, stbl), mod_pfx)
                elif al_equal(hn, "export"):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                elif (al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")):
                    tps = ((lambda _fs, _fr, ts: ts)(*(xar_split_fn_hdr(head(tail(f))))) if (pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f))))) else None)
                    tpset = (None if (tps is None) else xar_tparam_strs_to_set(tps, {}))
                    rest = (tail(tail(tail(f))) if (pairp(tail(f)) and pairp(tail(tail(f)))) else None)
                    ppreds = (xar_prescan_param_preds(head(tail(tail(f))), None) if (pairp(tail(f)) and pairp(tail(tail(f)))) else None)
                    hr, rty, hc, _cs, reqs, ens, decs, body = xar_split_defun_parts_ex(rest)
                    _rbase, hrp, rpred = (xar_split_ret_refinement_tp(rty, stbl, tpset, mod_ctx) if al_truthy(hr) else (None, None, None))
                    e0 = xar_push_list_rev(ppreds, xar_push_list_rev(reqs, xar_push_list_rev(ens, xar_push_list_rev(decs, xar_push_list_rev(body, None)))))
                    all_e = (cons(rpred, e0) if al_truthy(hrp) else e0)
                    nsx, njt, nsp, npm, nio = xar_prescan_expr_loop(all_e, sx, jt, sp, pm, io)
                    return xar_prescan_top_loop_mod(rem, al_wrap((df + 1)), st, (al_wrap((ef + 1)) if al_truthy(hc) else ef), nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
                elif (al_equal(hn, "type") and pairp(tail(f)) and pairp(tail(tail(f)))):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                elif (al_equal(hn, "defstruct") or al_equal(hn, "struct") or al_equal(hn, "data")):
                    if (pairp(tail(f)) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                        return xar_prescan_top_loop_mod(rem, df, al_wrap((st + 1)), ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                    else:
                        return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                else:
                    nsx, njt, nsp, npm, nio = xar_prescan_expr_loop([f], sx, jt, sp, pm, io)
                    return xar_prescan_top_loop_mod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)

# Run the three-phase pre-scan (type headers, struct fields, effect/def counts) and return the
# summary stats vector.
def xar_prescan_top_loop(forms, df, st, ef, sx, jt, sp, pm, io, stbl, cases):
    s1 = xar_prescan_type_hdrs_loop(forms, stbl, cases, None)
    s1b = (s1 if ("__has_adt" in s1) else map_put(s1, "__no_adt", True))
    s2 = xar_prescan_type_fields_loop(forms, s1b, {}, None)
    return xar_prescan_top_loop_mod(forms, df, st, ef, sx, jt, sp, pm, io, s2, cases, {}, None)

# Pre-scan parsed forms using a pre-extracted raw-source declaration casing table.
def xar_prescan_with_cases(forms, cases):
    return xar_prescan_top_loop(forms, 0, 0, 0, 0, 0, 0, 0, 0, {}, cases)

# Pre-scan parsed forms with an empty casing table when original source text is unavailable.
def xar_prescan(forms):
    return xar_prescan_with_cases(forms, {})

# Format non-zero effect counts (`sys-exec`, `xa-jit-call`, `spawn`, `pmap`, `io`) into a
# comma-separated banner summary.
def xar_format_effects(stats: list[Any]):
    sx = al_at(stats, 3)
    jt = al_at(stats, 4)
    sp = al_at(stats, 5)
    pm = al_at(stats, 6)
    io = al_vec_get_or(stats, 8, 0)
    p5 = ([("io=" + str(io))] if (io > 0) else None)
    p4 = (cons(("pmap=" + str(pm)), p5) if (pm > 0) else p5)
    p3 = (cons(("spawn=" + str(sp)), p4) if (sp > 0) else p4)
    p2 = (cons(("xa-jit-call=" + str(jt)), p3) if (jt > 0) else p3)
    p1 = (cons(("sys-exec=" + str(sx)), p2) if (sx > 0) else p2)
    if (p1 is None):
        return None
    else:
        return string_join(p1, ", ")

# Emit deduplicated `T = TypeVar("T")` declarations for all generic TypeVar names used in a Python rendering.
def xar_render_py_tvar_names(vs: XarStrList, acc: XarStrList) -> str:
    if (vs is None):
        return bytes_concat(reverse(acc))
    else:
        tv = head(vs)
        return xar_render_py_tvar_names(tail(vs), cons((tv + " = TypeVar(\"" + tv + "\")\n"), acc))

# Emit `T = TypeVar("T")` declarations for all generic type parameters used in a Python rendering.
def xar_render_py_tvar_lines(ks: XarStrList, kw: dict[Any, Any], acc: XarStrList) -> str:
    if (ks is None):
        return bytes_concat(reverse(acc))
    else:
        tv = xar_pascal_ident(head(ks), kw)
        return xar_render_py_tvar_lines(tail(ks), kw, cons((tv + " = TypeVar(\"" + tv + "\")\n"), acc))

# Emit the target-language file header banner (summary stats, effects, JS BigInt note, and Python
# dataclass/typing imports).
def xar_render_banner(stats, lang):
    df = al_at(stats, 0)
    st = al_at(stats, 1)
    ef = al_at(stats, 2)
    stbl = al_at(stats, 7)
    has_gen = (al_bool((not (stbl is None))) and al_bool(("__has_generics" in stbl)))
    cmt = ("# " if al_equal(lang, "py") else "// ")
    lname = ("python" if al_equal(lang, "py") else lang)
    head_2 = (cmt + "[Alien pure view (" + lname + ") | " + str(df) + " fns, " + str(st) + " structs | " + str(ef) + " effectful]\n")
    eff = xar_format_effects(stats)
    eff_line = ("" if (eff is None) else (cmt + "effects: " + eff + "\n"))
    int_line = ((cmt + "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n" + cmt + "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n") if (al_equal(lang, "js") or al_equal(lang, "ts")) else "")
    py_dc = ("from __future__ import annotations\nfrom dataclasses import dataclass\n" if (al_equal(lang, "py") and (st > 0)) else "")
    py_gen = ((lambda atv: (lambda vs: (("" if (st > 0) else "from __future__ import annotations\n") + "from typing import Generic, TypeVar\n" + xar_render_py_tvar_names(vs, None)))((None if (atv is None) else map_keys(atv))))(stbl.get("__all_tvar_names")) if (al_equal(lang, "py") and al_truthy(has_gen)) else "")
    return (head_2 + eff_line + int_line + py_dc + py_gen)

# Render Alien `nil` as `null` in JS/TS and `None` in Python/Rust.
def xar_lit_nil(lang):
    if al_truthy(xar_str_eq2(lang, "js", "ts")):
        return "null"
    else:
        return "None"

# Render Alien `t` as `True` in Python and `true` in JS/TS/Rust.
def xar_lit_true(lang):
    if al_equal(lang, "py"):
        return "True"
    else:
        return "true"

# Render boolean false as `False` in Python and `false` in JS/TS/Rust.
def xar_lit_false(lang):
    if al_equal(lang, "py"):
        return "False"
    else:
        return "false"

# Integer literal: exact in every target.  In JS/TS every Alien integer is a BigInt (`123n`) so arithmetic
# never silently loses precision; beyond i64 (Rust) it is rendered as a bigint(...) call.
def xar_render_int_lit(q, lang):
    if al_truthy(xar_str_eq2(lang, "js", "ts")):
        return (str(q) + "n")
    elif al_equal(lang, "rust"):
        if ((q > 9223372036854775807) or (q < -9223372036854775808)):
            return ("bigint(\"" + str(q) + "\")")
        else:
            return str(q)
    else:
        return str(q)

# Identify Alien primitive heads guaranteed to yield booleans (`t`/`nil`) so `and`/`or` rendering can emit native boolean operators safely.
def xar_bool_head_p(hn):
    n = al_len(hn)
    if al_num_eq(n, 0):
        return None
    else:
        __xar_case_k = al_at(hn, 0)
        if al_equal(__xar_case_k, 60):
            return (al_equal(hn, "<") or al_equal(hn, "<="))
        elif al_equal(__xar_case_k, 62):
            return (al_equal(hn, ">") or al_equal(hn, ">="))
        elif al_equal(__xar_case_k, 61):
            return al_equal(hn, "=")
        elif al_equal(__xar_case_k, 102):
            return (al_equal(hn, "fx<") or (al_equal(hn, "fx<=") or (al_equal(hn, "fx>") or (al_equal(hn, "fx>=") or (al_equal(hn, "fx=") or (al_equal(hn, "f64<") or (al_equal(hn, "f64>") or (al_equal(hn, "f64<=") or (al_equal(hn, "f64>=") or (al_equal(hn, "f64=") or (al_equal(hn, "f64p") or (al_equal(hn, "f64-vecp") or al_equal(hn, "f32-vecp")))))))))))))
        elif al_equal(__xar_case_k, 101):
            return (al_equal(hn, "eq") or al_equal(hn, "equal"))
        elif al_equal(__xar_case_k, 110):
            return (al_equal(hn, "null") or (al_equal(hn, "not") or al_equal(hn, "numberp")))
        elif al_equal(__xar_case_k, 112):
            return al_equal(hn, "pairp")
        elif al_equal(__xar_case_k, 115):
            return (al_equal(hn, "symbolp") or al_equal(hn, "stringp"))
        elif al_equal(__xar_case_k, 118):
            return al_equal(hn, "vecp")
        elif al_equal(__xar_case_k, 109):
            return (al_equal(hn, "mapp") or al_equal(hn, "map-has"))
        elif al_equal(__xar_case_k, 104):
            return al_equal(hn, "has")
        elif al_equal(__xar_case_k, 105):
            return (al_equal(hn, "i64-vecp") or al_equal(hn, "i32-vecp"))
        elif al_equal(__xar_case_k, 117):
            return al_equal(hn, "u8-vecp")
        else:
            return None

# True when EXPR statically yields t/nil only (so host truthiness is faithful).
def xar_static_bool_p(expr, env):
    if al_eq(expr, True):
        return True
    elif (not pairp(expr)):
        return None
    elif (not symbolp(head(expr))):
        return None
    else:
        hn = str(head(expr))
        if (not (xar_env_rmap(env).get(hn) is None)):
            return None
        elif al_truthy(xar_str_eq2(hn, "and", "or")):
            return (xar_all_static_bool_p(tail(expr), env) if al_truthy(xar_proper_list_p(tail(expr))) else None)
        else:
            return xar_bool_head_p(hn)

# Wrap a rendered expression in `al_truthy(...)` to enforce Alien truthiness (only `nil` is false;
# `0`, `""`, `[]` are truthy).
def xar_truthy_call(s, lang):
    return ("al_truthy(" + s + ")")

# Negate a rendered boolean condition using Python `not` or JS/TS/Rust `!`.
def xar_not_str(s, lang):
    if al_equal(lang, "py"):
        return ("(not " + s + ")")
    else:
        return ("(!" + xar_wrap_recv(s) + ")")

# Map logical `and`/`or` to `and`/`or` in Python and `&&`/`||` in JS/TS/Rust.
def xar_cond_op(hn, lang):
    if al_equal(hn, "and"):
        if al_equal(lang, "py"):
            return "and"
        else:
            return "&&"
    elif al_equal(lang, "py"):
        return "or"
    else:
        return "||"

# Render a list of operand expressions as host boolean conditions for short-circuit `and`/`or`.
def xar_render_cond_list(xs, env, stbl, lang, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xar_render_cond_list(tail(xs), env, stbl, lang, cons(xar_render_cond(head(xs), env, stbl, lang), acc))

def xar_cmp_head_p(hn):
    return (al_equal(hn, "=") or (al_equal(hn, "fx=") or (al_equal(hn, "f64=") or (al_equal(hn, "<") or (al_equal(hn, "fx<") or (al_equal(hn, "f64<") or (al_equal(hn, "<=") or (al_equal(hn, "fx<=") or (al_equal(hn, "f64<=") or (al_equal(hn, ">") or (al_equal(hn, "fx>") or (al_equal(hn, "f64>") or (al_equal(hn, ">=") or (al_equal(hn, "fx>=") or al_equal(hn, "f64>=")))))))))))))))

def xar_wrap_al_bool(s, lang):
    if (al_equal(lang, "py") or al_truthy(xar_str_eq2(lang, "js", "ts"))):
        return ("al_bool(" + s + ")")
    else:
        return s

def xar_raw_bool_call_p(hn, n):
    return (True if (al_equal(hn, "not") and al_num_eq(n, 1)) else (True if (al_equal(hn, "null") and al_num_eq(n, 1)) else al_or((al_bool(al_num_eq(n, 2)) if al_truthy(xar_str_eq2(hn, "map-has", "has")) else None), lambda: (True if ((al_equal(hn, "i64-vecp") or al_equal(hn, "f64-vecp") or al_equal(hn, "f32-vecp") or al_equal(hn, "i32-vecp") or al_equal(hn, "u8-vecp")) and al_num_eq(n, 1)) else (al_bool((n >= 2)) if al_truthy(xar_cmp_head_p(hn)) else None)))))

def xar_py_num_eq_chain(vals, acc):
    if ((vals is None) or (tail(vals) is None)):
        if (acc is None):
            return "True"
        elif (tail(acc) is None):
            return head(acc)
        else:
            return ("(" + string_join(reverse(acc), " and ") + ")")
    else:
        return xar_py_num_eq_chain(tail(vals), cons(("al_num_eq(" + head(vals) + ", " + head(tail(vals)) + ")"), acc))

# Render host-boolean primitive calls without al_bool(...) wrapper (returns nil if not such a call).
# Used directly in condition position (xar-render-cond) and wrapped with al_bool(...) in value position
# for py/js/ts so predicates return True/None (py) or true/null (js/ts) instead of False/false.
def xar_render_raw_bool_call(hn, args, n, env, stbl, lang):
    if (al_equal(hn, "not") and al_num_eq(n, 1)):
        return xar_not_str(xar_render_cond(head(args), env, stbl, lang), lang)
    elif (al_equal(hn, "null") and al_num_eq(n, 1)):
        a0 = xar_render_expr(head(args), env, stbl, lang)
        if al_equal(lang, "py"):
            return ("(" + a0 + " is None)")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return ("(" + a0 + " === null)")
        else:
            return (xar_wrap_recv(a0) + ".is_none()")
    elif (al_truthy(xar_str_eq2(hn, "map-has", "has")) and al_num_eq(n, 2)):
        m = xar_render_expr(head(args), env, stbl, lang)
        k = xar_render_expr(head(tail(args)), env, stbl, lang)
        if al_equal(lang, "py"):
            return ("(" + k + " in " + m + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return (xar_wrap_recv(m) + ".has(" + k + ")")
        else:
            return (xar_wrap_recv(m) + ".contains_key(" + k + ")")
    elif ((al_equal(hn, "i64-vecp") or al_equal(hn, "f64-vecp") or al_equal(hn, "f32-vecp") or al_equal(hn, "i32-vecp") or al_equal(hn, "u8-vecp")) and al_num_eq(n, 1)):
        v = xar_render_expr(head(args), env, stbl, lang)
        js_ctor = ("Float64Array" if al_equal(hn, "f64-vecp") else ("Float32Array" if al_equal(hn, "f32-vecp") else ("Int32Array" if al_equal(hn, "i32-vecp") else ("Uint8Array" if al_equal(hn, "u8-vecp") else None))))
        if al_equal(lang, "py"):
            return ("isinstance(" + v + ", list)")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            if (js_ctor is None):
                return ("Array.isArray(" + v + ")")
            else:
                return ("(" + v + " instanceof " + js_ctor + ")")
        else:
            return (xar_sanitize_ident(hn, "rust", xar_env_kw(env)) + "(" + v + ")")
    elif ((al_equal(hn, "=") or al_equal(hn, "fx=") or al_equal(hn, "f64=")) and (n >= 2) and al_equal(lang, "py")):
        return xar_py_num_eq_chain(xar_render_expr_list(args, env, stbl, lang, None), None)
    elif (al_truthy(xar_cmp_head_p(hn)) and (n >= 2)):
        return xar_render_infix_raw(hn, args, env, stbl, lang)
    else:
        return None

# Render EXPR as a host-language boolean condition with Alien truthiness.
def xar_render_cond(expr, env, stbl, lang):
    hn = (str(head(expr)) if (pairp(expr) and symbolp(head(expr))) else "")
    local = al_bool((not (xar_env_rmap(env).get(hn) is None)))
    args = (tail(expr) if pairp(expr) else None)
    n = xar_proper_list_len(args)
    if ((not al_truthy(local)) and al_equal(hn, "not") and al_num_eq(n, 1)):
        return xar_not_str(xar_render_cond(head(args), env, stbl, lang), lang)
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and (n >= 2)):
        return ("(" + string_join(xar_render_cond_list(args, env, stbl, lang, None), (" " + xar_cond_op(hn, lang) + " ")) + ")")
    else:
        rb = (xar_render_raw_bool_call(hn, args, n, env, stbl, lang) if ((not al_truthy(local)) and pairp(expr) and symbolp(head(expr))) else None)
        if (not (rb is None)):
            return rb
        else:
            s = xar_render_expr(expr, env, stbl, lang)
            if al_truthy(xar_static_bool_p(expr, env)):
                return s
            else:
                return xar_truthy_call(s, lang)

# Return true for side-effect-free atomic expressions safe to duplicate in a conditional `or`
# expression.
def xar_atom_expr_p(e):
    return (symbolp(e) or (numberp(e) or (f64p(e) or (stringp(e) or (al_bool((e is None)) or al_eq(e, True))))))

# Check whether every operand of an `and`/`or` chain statically produces only `t`/`nil`.
def xar_all_static_bool_p(xs, env):
    if (xs is None):
        return True
    elif al_truthy(xar_static_bool_p(head(xs), env)):
        return xar_all_static_bool_p(tail(xs), env)
    else:
        return None

# Lower value-position `and`/`or` into short-circuit ternaries or `al_or` thunks so the deciding
# operand is returned without re-evaluation.
def xar_andor_value_str(hn, first, rest_s, first_s, first_bool, all_bool, env, stbl, lang):
    if al_truthy(all_bool):
        return ("(" + first_s + " " + xar_cond_op(hn, lang) + " " + rest_s + ")")
    elif (al_truthy(first_bool) and al_equal(hn, "and")):
        fc = xar_render_cond(first, env, stbl, lang)
        return xar_lang_case(lang, ("(" + rest_s + " if " + fc + " else None)"), ("(" + fc + " ? " + rest_s + " : null)"), ("(if " + fc + " { " + rest_s + " } else { None })"))
    elif (al_truthy(first_bool) and al_equal(hn, "or")):
        fc = xar_render_cond(first, env, stbl, lang)
        return xar_lang_case(lang, ("(True if " + fc + " else " + rest_s + ")"), ("(" + fc + " ? true : " + rest_s + ")"), ("(if " + fc + " { true } else { " + rest_s + " })"))
    elif al_equal(hn, "and"):
        c = xar_truthy_call(first_s, lang)
        return xar_lang_case(lang, ("(" + rest_s + " if " + c + " else None)"), ("(" + c + " ? " + rest_s + " : null)"), ("(if " + c + " { " + rest_s + " } else { None })"))
    elif al_truthy(xar_atom_expr_p(first)):
        c = xar_truthy_call(first_s, lang)
        return xar_lang_case(lang, ("(" + first_s + " if " + c + " else " + rest_s + ")"), ("(" + c + " ? " + first_s + " : " + rest_s + ")"), ("(if " + c + " { " + first_s + " } else { " + rest_s + " })"))
    else:
        return xar_lang_case(lang, ("al_or(" + first_s + ", lambda: " + rest_s + ")"), ("al_or(" + first_s + ", () => " + rest_s + ")"), ("al_or(" + first_s + ", || " + rest_s + ")"))

# `and` / `or` in value position: Alien returns the deciding operand, nil is the only false.
def xar_render_andor_tail(hn, args, env, stbl, lang):
    first = head(args)
    rest = tail(args)
    if (rest is None):
        return (xar_render_expr(first, env, stbl, lang), xar_static_bool_p(first, env))
    else:
        first_s = xar_render_expr(first, env, stbl, lang)
        first_bool = xar_static_bool_p(first, env)
        rest_s, rest_bool = xar_render_andor_tail(hn, rest, env, stbl, lang)
        all_bool = (rest_bool if al_truthy(first_bool) else None)
        return (xar_andor_value_str(hn, first, rest_s, first_s, first_bool, all_bool, env, stbl, lang), all_bool)

# Render Alien `and`/`or` forms preserving short-circuiting and value-returning semantics for 0, 1, and multi-argument calls.
def xar_render_andor(hn, args, env, stbl, lang):
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        if al_equal(hn, "and"):
            return xar_lit_true(lang)
        else:
            return xar_lit_nil(lang)
    elif al_num_eq(n, 1):
        return xar_render_expr(head(args), env, stbl, lang)
    else:
        s, _b = xar_render_andor_tail(hn, args, env, stbl, lang)
        return s

# Wrap a rendered integer expression to the 61-bit fixnum range.
def xar_fx_wrap(s):
    return ("al_wrap(" + s + ")")

# Identify fixnum arithmetic/shift ops (`fx+`, `fx-`, `fx*`, `fx/`, `fxshl`) whose result must wrap
# to signed 61-bit range.
def xar_fx_wrap_op_p(hn):
    return (al_equal(hn, "fx+") or (al_equal(hn, "fx-") or (al_equal(hn, "fx*") or (al_equal(hn, "fx/") or al_equal(hn, "fxshl")))))

# Master list of `al_*` semantics helpers and `sym` whose calls trigger conditional prelude emission
# and identifier reservation.
def xar_helper_names():
    return ["al_truthy", "al_bool", "al_num_eq", "al_or", "al_eq", "al_equal", "al_at", "al_vec_ref", "al_map_get_or", "al_vec_get_or", "al_list_head_or", "al_div", "al_mod", "al_wrap", "al_len", "al_sub", "al_bytes", "al_int", "al_idx", "sym"]

# Scan rendered output for `<helper>(` occurrences to emit only the prelude helpers actually
# referenced.
def xar_helpers_used_loop(hs, body, acc):
    if (hs is None):
        return reverse(acc)
    else:
        return xar_helpers_used_loop(tail(hs), body, (cons(head(hs), acc) if al_truthy(xar_str_contains_p(body, (head(hs) + "("))) else acc))

# Emit Python implementations of the referenced `al_*` and `sym` helpers preserving Alien truthiness,
# byte strings, and 61-bit wrap.
def xar_prelude_py(used):
    return ((("class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)\n" + "    __slots__ = (\"name\",)\n" + "    def __init__(self, name): self.name = name\n" + "    def __repr__(self): return self.name\n" + "_al_syms = {}\n" + "def sym(s): return _al_syms.setdefault(s, _AlSym(s))\n") if ("sym" in used) else "") + ("def al_truthy(x): return x is not None and x is not False  # only nil is false (0, \"\", [] are true)\n" if ("al_truthy" in used) else "") + ("def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)\n" if ("al_bool" in used) else "") + ("def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)\n" if ("al_num_eq" in used) else "") + ("def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand\n" if ("al_or" in used) else "") + (("def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None\n" + "    if a is b: return True\n" + "    if (a is None or a is False) and (b is None or b is False): return True\n" + "    return True if (type(a) is int and type(b) is int and a == b) else None\n") if ("al_eq" in used) else "") + (("def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None\n" + "    if a is b: return True\n" + "    if (a is None or a is False) and (b is None or b is False): return True\n" + "    if type(a) is not type(b): return None\n" + "    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None\n" + "    if isinstance(a, dict):\n" + "        if len(a) != len(b): return None\n" + "        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}\n" + "        for k, v in a.items():\n" + "            hit = bm.get((type(k), k))\n" + "            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None\n" + "        return True\n" + "    if hasattr(a, \"__dataclass_fields__\"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None\n" + "    return True if a == b else None\n") if ("al_equal" in used) else "") + (("def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error\n" + "    if type(a) is int and type(b) is int: return a // b\n" + "    if type(a) is float and type(b) is float:\n" + "        if b == 0.0:\n" + "            if a == 0.0 or a != a: return float(\"nan\")\n" + "            return float(\"-inf\") if ((a < 0.0) != (str(b) == \"-0.0\")) else float(\"inf\")\n" + "        return a / b\n" + "    raise TypeError(\"Cannot mix integer and float operands\")\n") if ("al_div" in used) else "") + (("def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n" + "    if type(x) is int: return x\n" + "    if type(x) is float:\n" + "        if x != x or x == float(\"inf\") or x == float(\"-inf\"): raise ValueError(\"int of a non-finite float\")\n" + "        return int(x)\n" + "    if type(x) is str:\n" + "        i, n = 0, len(x)\n" + "        while i < n and x[i] in \" \\t\\n\\r\": i += 1\n" + "        j = i + 1 if i < n and x[i] in \"+-\" else i\n" + "        k = j\n" + "        while k < n and \"0\" <= x[k] <= \"9\": k += 1\n" + "        return int(x[i:k]) if k > j else 0\n" + "    raise TypeError(\"int: unsupported operand\")\n") if ("al_int" in used) else "") + (("def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n" + "    if v is None: return None\n" + "    return v.encode(\"utf-8\", \"surrogateescape\")[i] if isinstance(v, str) else v[i]\n") if ("al_at" in used) else "") + (("def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count\n" + "    return len(v.encode(\"utf-8\", \"surrogateescape\")) if isinstance(v, str) else len(v)\n") if ("al_len" in used) else "") + (("def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes\n" + "    if not isinstance(s, str): return s[i:j]\n" + "    return s.encode(\"utf-8\", \"surrogateescape\")[i:j].decode(\"utf-8\", \"surrogateescape\")\n") if ("al_sub" in used) else "") + ("def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error\n" if ("al_vec_ref" in used) else "") + (("def al_map_get_or(m, k, d):  # preserves nil values when key is present\n" + "    if not isinstance(m, dict): raise TypeError(\"map-get-or: expected map\")\n" + "    return m[k] if k in m else d\n") if ("al_map_get_or" in used) else "") + (("def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default\n" + "    if not isinstance(v, list): raise TypeError(\"vec-get-or: expected vec\")\n" + "    if type(i) is not int: raise TypeError(\"index must be an integer\")\n" + "    k = i + len(v) if i < 0 else i\n" + "    return v[k] if 0 <= k < len(v) else d\n") if ("al_vec_get_or" in used) else "") + (("def al_list_head_or(xs, d):  # head of list or default when empty\n" + "    if xs is None: return d\n" + "    if not isinstance(xs, (list, tuple)): raise TypeError(\"list-head-or: expected list\")\n" + "    return d if len(xs) == 0 else xs[0]\n") if ("al_list_head_or" in used) else "") + ("def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits\n" if ("al_wrap" in used) else ""))

# Emit JS or TypeScript implementations of the referenced `al_*` and `sym` helpers (BigInt
# arithmetic, UTF-8 byte strings, structural `equal`).
def xar_prelude_js(used, ts):
    a = (": any" if al_truthy(ts) else "")
    r = (": any" if al_truthy(ts) else "")
    return ((("const sym = (s" + (": string" if al_truthy(ts) else "") + ")" + (": symbol" if al_truthy(ts) else "") + " => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name\n") if ("sym" in used) else "") + (("const al_truthy = (x" + a + ") => x !== null && x !== undefined && x !== false; // only nil is false (0, \"\", [] are true)\n") if ("al_truthy" in used) else "") + (("const al_bool = (x" + a + ")" + r + " => (x ? true : null); // Alien predicates return true or null (nil)\n") if ("al_bool" in used) else "") + (("const al_or = (a" + a + ", b" + a + ") => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand\n") if ("al_or" in used) else "") + (("const al_eq = (a" + a + ", b" + a + ")" + r + " => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)\n") if ("al_eq" in used) else "") + (("function al_equal(a" + a + ", b" + a + ")" + r + " { // equal: structural; returns true or null\n" + "  if (a === b) return true;\n" + "  if (Array.isArray(a) !== Array.isArray(b)) return null;\n" + "  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;\n" + "  if (a && b && typeof a === \"object\" && typeof b === \"object\") {\n" + "    if (a.constructor !== b.constructor) return null;\n" + "    const ka = Object.keys(a), kb = Object.keys(b);\n" + "    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;\n" + "  }\n" + "  return null;\n" + "}\n") if ("al_equal" in used) else "") + (("function al_bytes(s" + a + ")" + r + " { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF\n" + "  const out" + (": number[]" if al_truthy(ts) else "") + " = [];\n" + "  for (const ch of s) {\n" + "    const c = ch.codePointAt(0)" + ("!" if al_truthy(ts) else "") + ";\n" + "    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);\n" + "    else for (const b of new TextEncoder().encode(ch)) out.push(b);\n" + "  }\n" + "  return Uint8Array.from(out);\n" + "}\n") if (("al_at" in used) or ("al_len" in used) or ("al_sub" in used)) else "") + (("function al_idx(i" + a + ")" + (": number" if al_truthy(ts) else "") + " { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien\n" + "  if (typeof i !== \"bigint\") throw new TypeError(\"index must be an integer\");\n" + "  return Number(i);\n" + "}\n") if (("al_idx" in used) or ("al_at" in used) or ("al_sub" in used) or ("al_vec_ref" in used) or ("al_vec_get_or" in used)) else "") + (("function al_at(v" + a + ", i" + a + ")" + r + " { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n" + "  if (v === null) return null;\n" + "  const b = typeof v === \"string\" ? al_bytes(v) : v; // strings are byte strings (UTF-8)\n" + "  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);\n" + "  if (k < 0 || k >= b.length) throw new Error(\"Index out of bounds\");\n" + "  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt\n" + "}\n") if ("al_at" in used) else "") + (("function al_len(v" + a + ")" + r + " { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)\n" + "  return BigInt(typeof v === \"string\" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));\n" + "}\n") if ("al_len" in used) else "") + (("function al_sub(s" + a + ", i" + a + ", j" + a + ")" + r + " { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)\n" + "  if (typeof s !== \"string\") return s.slice(al_idx(i), al_idx(j));\n" + "  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));\n" + "}\n") if ("al_sub" in used) else "") + (("function al_vec_ref(v" + a + ", i" + a + ")" + r + " { // negative i counts from the end; out of range is an error\n" + "  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);\n" + "  if (k < 0 || k >= v.length) throw new Error(\"Index out of bounds\");\n" + "  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt\n" + "}\n") if ("al_vec_ref" in used) else "") + (("function al_map_get_or(m" + a + ", k" + a + ", d" + a + ")" + r + " { // preserves nil values when key is present\n" + "  if (!(m instanceof Map)) throw new TypeError(\"map-get-or: expected map\");\n" + "  return m.has(k) ? m.get(k) : d;\n" + "}\n") if ("al_map_get_or" in used) else "") + (("function al_vec_get_or(v" + a + ", i" + a + ", d" + a + ")" + r + " { // negative i counts from the end; out of range returns default\n" + "  if (!Array.isArray(v)) throw new TypeError(\"vec-get-or: expected vec\");\n" + "  const idx = al_idx(i);\n" + "  const k = idx < 0 ? v.length + idx : idx;\n" + "  return (k >= 0 && k < v.length) ? v[k] : d;\n" + "}\n") if ("al_vec_get_or" in used) else "") + (("function al_list_head_or(xs" + a + ", d" + a + ")" + r + " { // head of list or default\n" + "  if (xs === null || xs === undefined) return d;\n" + "  if (!Array.isArray(xs)) throw new TypeError(\"list-head-or: expected list\");\n" + "  return xs.length === 0 ? d : xs[0];\n" + "}\n") if ("al_list_head_or" in used) else "") + (("function al_int(x" + a + ")" + r + " { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n" + "  if (typeof x === \"bigint\") return x;\n" + "  if (typeof x === \"number\") { if (!Number.isFinite(x)) throw new RangeError(\"int of a non-finite float\"); return BigInt(Math.trunc(x)); }\n" + "  if (typeof x === \"string\") { const m = /^[ \\t\\n\\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }\n" + "  throw new TypeError(\"int: unsupported operand\");\n" + "}\n") if ("al_int" in used) else "") + (("function al_div(a" + a + ", b" + a + ")" + r + " { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error\n" + "  if (typeof a === \"bigint\" && typeof b === \"bigint\") {\n" + "    if (b === 0n) throw new Error(\"division by zero\");\n" + "    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;\n" + "  }\n" + "  if (typeof a === \"number\" && typeof b === \"number\") return a / b;\n" + "  throw new TypeError(\"Cannot mix integer and float operands\");\n" + "}\n") if ("al_div" in used) else "") + (("function al_mod(a" + a + ", b" + a + ")" + r + " { // integer floored modulo: result has the sign of b\n" + "  if (typeof a !== \"bigint\" || typeof b !== \"bigint\") throw new TypeError(\"mod expects integer operands\");\n" + "  if (b === 0n) throw new Error(\"division by zero\");\n" + "  const m = a % b;\n" + "  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;\n" + "}\n") if ("al_mod" in used) else "") + (("const al_wrap = (x" + a + ")" + r + " => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)\n") if ("al_wrap" in used) else ""))

# Emit Rust semantics comments and `al_div`/`al_mod`/`al_wrap` helpers for any `al_*` calls present
# in the view.
def xar_prelude_rust(used):
    return ((("// al_truthy(v): false only for nil (0, \"\", empty vec are true); al_or(a, f): first non-nil\n" + "// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end\n" + "// al_vec_ref(v, i): negative i counts from the end, out of range is an error\n" + "// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default\n") if (("al_truthy" in used) or ("al_or" in used) or ("al_eq" in used) or ("al_equal" in used) or ("al_at" in used) or ("al_vec_ref" in used) or ("al_map_get_or" in used) or ("al_vec_get_or" in used) or ("al_list_head_or" in used)) else "") + ("fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored\n" if ("al_div" in used) else "") + ("fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored\n" if ("al_mod" in used) else "") + ("fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits\n" if ("al_wrap" in used) else ""))

# Definitions for exactly the al_* helpers that BODY calls (empty when none).
# Remove a specific helper name from a used-helper list (used to omit `sym` from Rust preludes).
def xar_drop_name(xs, n):
    if (xs is None):
        return None
    elif al_equal(head(xs), n):
        return xar_drop_name(tail(xs), n)
    else:
        return cons(head(xs), xar_drop_name(tail(xs), n))

# Emit the minimal prelude block defining every `al_*`/`sym` helper called in the rendered body,
# including transitive dependencies.
def xar_render_prelude(body, lang):
    names0 = xar_helpers_used_loop(xar_helper_names(), body, None)
    names = (xar_drop_name(names0, "sym") if al_equal(lang, "rust") else names0)
    if (names is None):
        return ""
    else:
        nset = xar_list_to_set(names)
        used0 = (map_put(nset, "al_truthy", True) if ("al_or" in nset) else nset)
        used = (map_put(used0, "al_idx", True) if (("al_at" in used0) or ("al_sub" in used0) or ("al_vec_ref" in used0) or ("al_vec_get_or" in used0)) else used0)
        cmt = ("# " if al_equal(lang, "py") else "// ")
        code = (xar_prelude_py(used) if al_equal(lang, "py") else (xar_prelude_js(used, None) if al_equal(lang, "js") else (xar_prelude_js(used, True) if al_equal(lang, "ts") else xar_prelude_rust(used))))
        return (cmt + "Alien semantics helpers used below\n" + code)

# Parenthesize negative literals or unbracketed compound expressions before attaching method/indexing
# suffixes.
def xar_wrap_recv(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return "()"
    else:
        c0 = al_at(s, 0)
        c1 = al_at(s, -1)
        if (al_num_eq(c0, 45) or (al_truthy(xar_str_contains_p(s, " ")) and (not (al_num_eq(c0, 40) and al_num_eq(c1, 41))) and (not (al_num_eq(c0, 91) and al_num_eq(c1, 93))))):
            return ("(" + s + ")")
        else:
            return s

# Host literal for an f64: finite values print as their shortest round-trip text; +-inf (an overflowing literal such
# as 1e999) and NaN have no bare-text form in any target language.
def xar_f64_lit(x, lang):
    t0 = str(x)
    if (not al_num_eq(x, x)):
        if al_equal(lang, "py"):
            return "float('nan')"
        elif al_equal(lang, "rust"):
            return "f64::NAN"
        else:
            return "NaN"
    elif al_equal(t0, "inf"):
        if al_equal(lang, "py"):
            return "float('inf')"
        elif al_equal(lang, "rust"):
            return "f64::INFINITY"
        else:
            return "Infinity"
    elif al_equal(t0, "-inf"):
        if al_equal(lang, "py"):
            return "(-float('inf'))"
        elif al_equal(lang, "rust"):
            return "f64::NEG_INFINITY"
        else:
            return "(-Infinity)"
    else:
        return t0

# Render an integer or f64 literal using BigInt `n` suffixes in JS/TS and finite/NaN/Inf host syntax
# for floats.
def xar_num_lit(x, lang):
    if f64p(x):
        return xar_f64_lit(x, lang)
    elif (al_equal(lang, "js") or al_equal(lang, "ts")):
        return xar_render_int_lit(x, lang)
    else:
        return str(x)

# Return true only for finite `f64` values (excluding NaN, `inf`, and `-inf`) that are valid in
# native match/case patterns.
def xar_finite_f64_p(x):
    return (((lambda s: (al_bool((not al_equal(s, "inf"))) and al_bool((not al_equal(s, "-inf")))))(str(x)) if al_num_eq(x, x) else None) if f64p(x) else None)

# Render a quoted proper list as a host list/vec literal, or fold an improper dotted tail into nested
# `cons(...)` calls.
def xar_render_quote_list(xs, lang, acc):
    if (xs is None):
        inner = string_join(reverse(acc), ", ")
        if al_equal(lang, "rust"):
            return ("vec![" + inner + "]")
        else:
            return ("[" + inner + "]")
    elif (pairp(xs) and (not (symbolp(head(xs)) and al_eq(head(xs), sym("__xa_vec_lit"))))):
        return xar_render_quote_list(tail(xs), lang, cons(xar_render_quote(head(xs), lang), acc))
    else:
        rhead = xar_render_quote(xs, lang)
        rrev = acc
        return xar_fold_cons_pair(rrev, rhead)

# Fold reversed leading elements of a dotted pair onto a rendered tail string via nested `cons(head,
# tail)`.
def xar_fold_cons_pair(ritems, tail_str):
    if (ritems is None):
        return tail_str
    else:
        return xar_fold_cons_pair(tail(ritems), ("cons(" + head(ritems) + ", " + tail_str + ")"))

# Render any quoted Alien datum (nil, bool, int, float, string, interned `sym(...)`, vector, list, or
# dotted pair) into host syntax.
def xar_render_quote(q, lang):
    if (q is None):
        return xar_lit_nil(lang)
    elif al_eq(q, True):
        return xar_lit_true(lang)
    elif numberp(q):
        return xar_render_int_lit(q, lang)
    elif f64p(q):
        return xar_f64_lit(q, lang)
    elif stringp(q):
        return xar_escape_str(q)
    elif symbolp(q):
        return ("sym(" + xar_escape_str(str(q)) + ")")
    elif vecp(q):
        return xar_render_quote_list(xar_vec_to_list(q), lang, None)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return xar_render_quote_list(tail(q), lang, None)
        else:
            return xar_render_quote_list(q, lang, None)
    else:
        return xar_escape_str(format_sexp(q))

# Render a quasiquoted list into host list/vec syntax, expanding top-level splices as `*expr`/`...expr`
# in Py/JS/TS or `unquote_splicing(expr)` in Rust and improper tails via `cons(...)`.
def xar_render_qq_list(xs, env, stbl, lang, depth, proper, acc):
    if (xs is None):
        inner = string_join(reverse(acc), ", ")
        if al_equal(lang, "rust"):
            return ("vec![" + inner + "]")
        else:
            return ("[" + inner + "]")
    elif (pairp(xs) and (not (symbolp(head(xs)) and al_eq(head(xs), sym("__xa_vec_lit"))))):
        it = head(xs)
        el = ((lambda es: (("*" + xar_wrap_recv(es)) if al_equal(lang, "py") else (("..." + xar_wrap_recv(es)) if al_truthy(xar_str_eq2(lang, "js", "ts")) else ("unquote_splicing(" + es + ")"))))(xar_render_expr(head(tail(it)), env, stbl, lang)) if (al_num_eq(depth, 1) and al_truthy(proper) and pairp(it) and symbolp(head(it)) and al_eq(head(it), sym("unquote-splicing")) and pairp(tail(it))) else xar_render_qq(it, env, stbl, lang, depth))
        return xar_render_qq_list(tail(xs), env, stbl, lang, depth, proper, cons(el, acc))
    else:
        return xar_fold_cons_pair(acc, xar_render_qq(xs, env, stbl, lang, depth))

# Render a quasiquoted template while tracking nesting depth so `unquote`/`unquote-splicing` evaluate
# only at depth 1 and quoted data never gets misparsed as host code.
def xar_render_qq(q, env, stbl, lang, depth):
    if ((q is None) or al_eq(q, True) or numberp(q) or f64p(q) or stringp(q) or symbolp(q)):
        return xar_render_quote(q, lang)
    elif vecp(q):
        return xar_render_qq_list(xar_vec_to_list(q), env, stbl, lang, depth, True, None)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("unquote")) and pairp(tail(q))):
            if al_num_eq(depth, 1):
                return xar_render_expr(head(tail(q)), env, stbl, lang)
            else:
                inner = xar_render_qq(head(tail(q)), env, stbl, lang, al_wrap((depth - 1)))
                if al_equal(lang, "rust"):
                    return ("vec![sym(\"unquote\"), " + inner + "]")
                else:
                    return ("[sym(\"unquote\"), " + inner + "]")
        elif (symbolp(head(q)) and al_eq(head(q), sym("unquote-splicing")) and pairp(tail(q))):
            if al_num_eq(depth, 1):
                return ("unquote_splicing(" + xar_render_expr(head(tail(q)), env, stbl, lang) + ")")
            else:
                inner = xar_render_qq(head(tail(q)), env, stbl, lang, al_wrap((depth - 1)))
                if al_equal(lang, "rust"):
                    return ("vec![sym(\"unquote-splicing\"), " + inner + "]")
                else:
                    return ("[sym(\"unquote-splicing\"), " + inner + "]")
        elif (symbolp(head(q)) and al_eq(head(q), sym("quasiquote")) and pairp(tail(q))):
            inner = xar_render_qq(head(tail(q)), env, stbl, lang, al_wrap((depth + 1)))
            if al_equal(lang, "rust"):
                return ("vec![sym(\"quasiquote\"), " + inner + "]")
            else:
                return ("[sym(\"quasiquote\"), " + inner + "]")
        elif (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return xar_render_qq_list(tail(q), env, stbl, lang, depth, xar_proper_list_p(tail(q)), None)
        else:
            return xar_render_qq_list(q, env, stbl, lang, depth, xar_proper_list_p(q), None)
    else:
        return xar_escape_str(format_sexp(q))

# Render a list of argument expressions into host syntax strings in evaluation order.
def xar_render_expr_list(xs, env, stbl, lang, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_render_expr_list(tail(xs), env, stbl, lang, cons(xar_render_expr(head(xs), env, stbl, lang), acc))
    else:
        return reverse(cons(xar_render_expr(xs, env, stbl, lang), acc))

# Map arithmetic, bitwise, comparison, and boolean builtins to their target-language infix operator
# token.
def xar_infix_op(hn, lang):
    if (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+")):
        return "+"
    elif (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
        return "-"
    elif (al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
        return "*"
    elif al_truthy(xar_str_eq2(hn, "/", "fx/")):
        if al_equal(lang, "py"):
            return "//"
        else:
            return "/"
    elif al_equal(hn, "f64/"):
        return "/"
    elif al_truthy(xar_str_eq2(hn, "mod", "fxmod")):
        return "%"
    elif al_equal(hn, "fxand"):
        return "&"
    elif al_equal(hn, "fxor"):
        return "|"
    elif al_equal(hn, "fxxor"):
        return "^"
    elif al_equal(hn, "fxshl"):
        return "<<"
    elif al_equal(hn, "fxshr"):
        return ">>"
    elif (al_equal(hn, "<") or al_equal(hn, "fx<") or al_equal(hn, "f64<")):
        return "<"
    elif (al_equal(hn, "<=") or al_equal(hn, "fx<=") or al_equal(hn, "f64<=")):
        return "<="
    elif (al_equal(hn, ">") or al_equal(hn, "fx>") or al_equal(hn, "f64>")):
        return ">"
    elif (al_equal(hn, ">=") or al_equal(hn, "fx>=") or al_equal(hn, "f64>=")):
        return ">="
    elif (al_equal(hn, "=") or al_equal(hn, "fx=") or al_equal(hn, "f64=") or al_equal(hn, "eq") or al_equal(hn, "equal")):
        if al_truthy(xar_str_eq2(lang, "js", "ts")):
            return "==="
        else:
            return "=="
    elif al_equal(hn, "and"):
        if al_equal(lang, "py"):
            return "and"
        else:
            return "&&"
    elif al_equal(hn, "or"):
        if al_equal(lang, "py"):
            return "or"
        else:
            return "||"
    else:
        return None

# Render an infix operator expression and apply 61-bit `al_wrap` when the head is a wrapping fixnum
# op.
def xar_render_infix(hn, args, env, stbl, lang):
    s = xar_render_infix_raw(hn, args, env, stbl, lang)
    if (al_truthy(xar_fx_wrap_op_p(hn)) and (xar_proper_list_len(args) >= 1)):
        return xar_fx_wrap(s)
    else:
        return s

# Left-fold a floored helper call: (/ a b c) -> al_div(al_div(a, b), c)
def xar_render_helper_fold(fn, vals, acc):
    if (vals is None):
        return acc
    else:
        return xar_render_helper_fold(fn, tail(vals), (fn + "(" + acc + ", " + head(vals) + ")"))

# Render 0-ary identity, unary negation/pass-through, or n-ary parenthesized infix chains for
# operator builtins.
def xar_render_infix_raw(hn, args, env, stbl, lang):
    op = xar_infix_op(hn, lang)
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        if al_truthy(xar_str_eq2(hn, "+", "fx+")):
            return xar_render_int_lit(0, lang)
        elif al_equal(hn, "f64+"):
            return "0.0"
        elif al_truthy(xar_str_eq2(hn, "*", "fx*")):
            return xar_render_int_lit(1, lang)
        elif al_equal(hn, "f64*"):
            return "1.0"
        elif al_equal(hn, "and"):
            return xar_lit_true(lang)
        elif al_equal(hn, "or"):
            return xar_lit_nil(lang)
        else:
            return (xar_sanitize_ident(hn, lang, xar_env_kw(env)) + "()")
    elif al_num_eq(n, 1):
        a0 = xar_render_expr(head(args), env, stbl, lang)
        if (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
            return ("(-" + xar_wrap_recv(a0) + ")")
        elif (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+") or al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*") or al_equal(hn, "and") or al_equal(hn, "or")):
            return a0
        else:
            return (xar_sanitize_ident(hn, lang, xar_env_kw(env)) + "(" + a0 + ")")
    elif (al_truthy(xar_str_eq2(hn, "fxshl", "fxshr")) and al_num_eq(n, 2)):
        a0 = xar_render_expr(head(args), env, stbl, lang)
        a1_ast = head(tail(args))
        a1 = xar_render_expr(a1_ast, env, stbl, lang)
        rhs = (a1 if (numberp(a1_ast) and (a1_ast >= 0) and (a1_ast <= 63)) else ("(" + a1 + " & " + xar_render_int_lit(63, lang) + ")"))
        return ("(" + a0 + " " + op + " " + rhs + ")")
    else:
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return ("(" + string_join(vals, (" " + op + " ")) + ")")

# Lower a value-position `(cond ...)` into nested host ternary/if-expressions with Alien truthiness.
def xar_render_cond_expr_loop(clauses, env, stbl, lang):
    if (clauses is None):
        return xar_lit_nil(lang)
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_cond_expr_loop(rem, env, stbl, lang)
        else:
            test = head(cl)
            body = tail(cl)
            bexpr = (xar_render_expr(test, env, stbl, lang) if (body is None) else (xar_render_expr(head(body), env, stbl, lang) if (tail(body) is None) else xar_render_progn_expr(body, env, stbl, lang)))
            if (al_eq(test, True) or (pairp(test) and al_eq(head(test), sym("quote")) and al_eq(head(tail(test)), True))):
                return bexpr
            else:
                tc = xar_render_cond(test, env, stbl, lang)
                rest_e = xar_render_cond_expr_loop(rem, env, stbl, lang)
                return xar_lang_case(lang, ("(" + bexpr + " if " + tc + " else " + rest_e + ")"), ("(" + tc + " ? " + bexpr + " : " + rest_e + ")"), ("(if " + tc + " { " + bexpr + " } else { " + rest_e + " })"))

# Lower a value-position `(progn ...)` into a Python tuple-slice `(...)[-1]`, JS IIFE, or Rust block
# expression.
def xar_render_progn_expr(exprs, env, stbl, lang):
    if (exprs is None):
        return xar_lit_nil(lang)
    elif (tail(exprs) is None):
        return xar_render_expr(head(exprs), env, stbl, lang)
    else:
        return xar_lang_case(lang, (lambda vals: ("(" + string_join(vals, ", ") + ")[-1]"))(xar_render_expr_list(exprs, env, stbl, lang, None)), (lambda bstr: ("(() => {\n" + bstr + "})()"))(xar_render_stmts(exprs, "ret", 1, env, stbl, lang, None)), (lambda bstr: ("{\n" + bstr + "}"))(xar_render_stmts(exprs, "ret", 1, env, stbl, lang, None)))

# Allocate unique Python lambda parameter names for `mv-let`/`bind` targets so duplicate binders stay
# valid Python.
def xar_py_bind_unique(syms, env, lang, acc):
    if (syms is None):
        return (reverse(acc), env)
    else:
        sym_2, _ht, _ty = xar_split_let_lhs(head(syms))
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        return xar_py_bind_unique(tail(syms), env2, lang, cons(nm, acc))

# Evaluate `let` RHS expressions against the outer scope while allocating fresh Python lambda
# parameters for parallel binding.
def xar_py_let_expr_prep(bnds, outer_env, env, stbl, acc_ps, acc_as):
    if (bnds is None):
        return (reverse(acc_ps), reverse(acc_as), env)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        rstr = xar_render_expr(rhs, outer_env, stbl, "py")
        sym_2, _ht, _ty = xar_split_let_lhs(lhs)
        nm, env2 = xar_env_alloc_wild(sym_2, env, "py", True)
        return xar_py_let_expr_prep(tail(bnds), outer_env, env2, stbl, cons(nm, acc_ps), cons(rstr, acc_as))

# Lower expression-position `(let ...)` in Python to an immediately invoked lambda preserving
# parallel binding semantics.
def xar_py_let_expr(bnds, body, env, stbl):
    if (not al_truthy(xar_proper_list_p(bnds))):
        return xar_render_progn_expr(body, env, stbl, "py")
    elif (bnds is None):
        return xar_render_progn_expr(body, env, stbl, "py")
    else:
        ps, as_, env2 = xar_py_let_expr_prep(bnds, env, env, stbl, None, None)
        bstr = xar_render_progn_expr(body, env2, stbl, "py")
        return ("(lambda " + string_join(ps, ", ") + ": " + bstr + ")(" + string_join(as_, ", ") + ")")

# Lower expression-position `(let* ...)` in Python to nested immediately invoked lambdas preserving
# sequential scoping.
def xar_py_letstar_expr(bnds, body, env, stbl):
    if ((bnds is None) or (not pairp(bnds))):
        return xar_render_progn_expr(body, env, stbl, "py")
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        rstr = xar_render_expr(rhs, env, stbl, "py")
        sym_2, _ht, _ty = xar_split_let_lhs(lhs)
        nm, env2 = xar_env_alloc_wild(sym_2, env, "py", True)
        inner = xar_py_letstar_expr(tail(bnds), body, env2, stbl)
        return ("(lambda " + nm + ": " + inner + ")(" + rstr + ")")

# Lower expression-position `(mv-let ...)`/`(bind ...)` in Python via starred tuple unpacking into a
# lambda.
def xar_py_mvlet_expr(vars, prod, body, env, stbl):
    pstr = xar_render_expr(prod, env, stbl, "py")
    if ((vars is None) or (not al_truthy(xar_proper_list_p(vars)))):
        return ("(" + pstr + ", " + xar_render_progn_expr(body, env, stbl, "py") + ")[-1]")
    else:
        ps, env2 = xar_py_bind_unique(vars, env, "py", None)
        bstr = xar_render_progn_expr(body, env2, stbl, "py")
        return ("(lambda " + string_join(ps, ", ") + ": " + bstr + ")(*(" + pstr + "))")

# The default clause of `case` is keyed `else` or `t` (`otherwise` is an ordinary key in Alien).
def xar_case_default_p(kpat):
    return (al_eq(kpat, sym("else")) or al_eq(kpat, True))

# A clause key of nil is an empty key list: it never matches (Alien `case`).
def xar_case_keys(kpat):
    if (kpat is None):
        return None
    elif pairp(kpat):
        return kpat
    else:
        return [kpat]

# Build a Python `or`-chain comparing a `case` key temporary against all keys in a clause (or `False`
# for an empty key list).
def xar_py_case_key_cond(kvar, keys, env):
    if (keys is None):
        return "False"
    else:
        checks = xar_py_case_key_checks(kvar, keys, env, None)
        return string_join(checks, " or ")

# Build individual `kvar == <quoted-key>` equality checks for a Python expression-mode `case` clause.
def xar_py_case_key_checks(kvar, keys, env, acc):
    if (keys is None):
        return reverse(acc)
    else:
        kstr = xar_render_quote(head(keys), "py")
        return xar_py_case_key_checks(kvar, tail(keys), env, cons(("al_equal(" + kvar + ", " + kstr + ")"), acc))

# Lower expression-position `(case ...)` in Python to nested ternary expressions respecting
# `else`/`t` defaults.
def xar_py_case_expr_loop(kvar, clauses, env, stbl):
    if (clauses is None):
        return "None"
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_py_case_expr_loop(kvar, rem, env, stbl)
        else:
            kpat = head(cl)
            body = tail(cl)
            bstr = xar_render_progn_expr(body, env, stbl, "py")
            if al_truthy(xar_case_default_p(kpat)):
                return bstr
            else:
                keys = xar_case_keys(kpat)
                cond_s = xar_py_case_key_cond(kvar, keys, env)
                rest_s = xar_py_case_expr_loop(kvar, rem, env, stbl)
                return ("(" + bstr + " if " + cond_s + " else " + rest_s + ")")

# Format untyped lambda parameters with target-native variadic prefixes (`*xs` in Py, `...xs` in JS/TS).
def xar_fmt_untyped_params(ps, has_rest, lang, acc):
    if (ps is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(ps)
        is_last = al_bool((tail(ps) is None))
        entry = (("*" + nm) if (al_truthy(has_rest) and al_truthy(is_last) and al_equal(lang, "py")) else (("..." + nm) if (al_truthy(has_rest) and al_truthy(is_last) and al_truthy(xar_str_eq2(lang, "js", "ts"))) else nm))
        return xar_fmt_untyped_params(tail(ps), has_rest, lang, cons(entry, acc))

# Render an anonymous `(lambda ...)` as a Python lambda, JS/TS arrow function block, or Rust closure.
def xar_render_lambda_expr(params, body, env, stbl, lang):
    ps, has_rest, env2 = xar_bind_params(params, env, stbl, lang)
    pstr = xar_fmt_untyped_params(ps, has_rest, lang, None)
    if al_equal(lang, "py"):
        bstr = xar_render_progn_expr(body, env2, stbl, lang)
        return ("(lambda " + pstr + ": " + bstr + ")")
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        b1 = ([None] if (body is None) else body)
        bstr = xar_render_stmts(b1, "ret", 1, env2, stbl, lang, None)
        return ("((" + pstr + ") => {\n" + bstr + "})")
    else:
        b1 = ([None] if (body is None) else body)
        bstr = xar_render_stmts(b1, "ret", 1, env2, stbl, lang, None)
        return ("(|" + pstr + "| {\n" + bstr + "})")

# Lower compound special forms (`let`, `let*`, `mv-let`, `case`, `match`, `recv-match`, `progn`,
# `cond`, `lambda`, `error`, `catch-return`) in expression position.
def xar_render_compound_expr(expr, env, stbl, lang):
    hd = head(expr)
    args = tail(expr)
    hn = str(hd)
    if (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*") or al_equal(hn, "mv-let") or al_equal(hn, "bind") or al_equal(hn, "case") or al_equal(hn, "match") or al_equal(hn, "recv-match")):
        if al_truthy(xar_str_eq2(lang, "js", "ts")):
            bstr = xar_render_stmts([expr], "ret", 1, env, stbl, lang, None)
            return ("(() => {\n" + bstr + "})()")
        elif al_equal(lang, "rust"):
            bstr = xar_render_stmts([expr], "ret", 1, env, stbl, lang, None)
            return ("{\n" + bstr + "}")
        elif al_truthy(xar_str_eq2(hn, "let", "par-let")):
            return xar_py_let_expr(head(args), tail(args), env, stbl)
        elif al_equal(hn, "let*"):
            return xar_py_letstar_expr(head(args), tail(args), env, stbl)
        elif al_truthy(xar_str_eq2(hn, "mv-let", "bind")):
            return xar_py_mvlet_expr(head(args), head(tail(args)), tail(tail(args)), env, stbl)
        elif al_equal(hn, "case"):
            if (args is None):
                return "None"
            else:
                kv, env2 = xar_env_alloc(sym("__xar_k"), env, "py", True)
                kstr = xar_render_expr(head(args), env, stbl, "py")
                body_s = xar_py_case_expr_loop(kv, tail(args), env2, stbl)
                return ("(lambda " + kv + ": " + body_s + ")(" + kstr + ")")
        elif al_equal(hn, "match"):
            if (args is None):
                return "None"
            else:
                is_adt = xar_match_adt_in_p(tail(args), env, stbl)
                mv, env2 = xar_env_alloc(sym("__xar_m"), env, "py", True)
                mstr = xar_render_expr(head(args), env, stbl, "py")
                body_s = xar_py_match_expr_loop(mv, tail(args), env2, stbl, is_adt)
                return ("(lambda " + mv + ": " + body_s + ")(" + mstr + ")")
        else:
            return xar_py_recv_match_expr(args, env, stbl)
    elif al_truthy(xar_str_eq2(hn, "progn", "with-arena")):
        return xar_render_progn_expr(args, env, stbl, lang)
    elif al_equal(hn, "cond"):
        return xar_render_cond_expr_loop(args, env, stbl, lang)
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xar_render_lambda_expr(head(args), tail(args), env, stbl, lang)
        else:
            return xar_render_lambda_expr(None, None, env, stbl, lang)
    elif al_equal(hn, "error"):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        arg_s = ("\"error\"" if (vals is None) else string_join(vals, ", "))
        if al_equal(lang, "py"):
            return ("raise_err(" + arg_s + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return ("(() => { throw new Error(" + arg_s + "); })()")
        else:
            return ("panic!(\"{}\", " + al_list_head_or(vals, "\"error\"") + ")")
    elif al_equal(hn, "catch-return"):
        if al_truthy(xar_str_eq2(lang, "js", "ts")):
            bstr = xar_render_stmts([expr], "ret", 1, env, stbl, lang, None)
            return ("(() => {\n" + bstr + "})()")
        else:
            bstr = xar_render_progn_expr(args, env, stbl, lang)
            if al_equal(lang, "py"):
                return ("catch_return(lambda: " + bstr + ")")
            else:
                return ("catch_return(|| " + bstr + ")")
    elif al_equal(hn, "return-val"):
        vstr = (xar_lit_nil(lang) if (args is None) else xar_render_expr(head(args), env, stbl, lang))
        return ("return_val(" + vstr + ")")
    else:
        return xar_lit_nil(lang)

# Group flat `(map k1 v1 k2 v2 ...)` arguments into Python `k: v`, JS `[k, v]`, or Rust `(k, v)` map
# literal entries.
def xar_render_map_pairs(vals: XarStrList, lang: str, acc: XarStrList) -> XarStrList:
    if (vals is None):
        return reverse(acc)
    else:
        k = head(vals)
        v = al_list_head_or(tail(vals), xar_lit_nil(lang))
        rem = (tail(tail(vals)) if pairp(tail(vals)) else None)
        pair_s = xar_lang_case(lang, (k + ": " + v), ("[" + k + ", " + v + "]"), ("(" + k + ", " + v + ")"))
        return xar_render_map_pairs(rem, lang, cons(pair_s, acc))

# Render a `(map ...)` constructor as a Python dict, JS/TS `new Map(...)`, or Rust
# `HashMap::from(...)`.
def xar_render_map_expr(args, env, stbl, lang):
    if (args is None):
        return xar_lang_case(lang, "{}", "new Map()", "HashMap::new()")
    else:
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        pairs = xar_render_map_pairs(vals, lang, None)
        joined = string_join(pairs, ", ")
        return xar_lang_case(lang, ("{" + joined + "}"), ("new Map([" + joined + "])"), ("HashMap::from([" + joined + "])"))

# Wrap recursive ADT constructor arguments in `Box::new(...)` for Rust enum variants that
# self-reference.
def xar_wrap_rust_box_args(vals, self_flags, acc):
    if (vals is None):
        return reverse(acc)
    else:
        v = head(vals)
        is_self = (head(self_flags) if pairp(self_flags) else None)
        nv = (("Box::new(" + v + ")") if al_truthy(is_self) else v)
        rem_flags = (tail(self_flags) if pairp(self_flags) else None)
        return xar_wrap_rust_box_args(tail(vals), rem_flags, cons(nv, acc))

# Identify core special forms whose heads must never be intercepted as shadowed local calls.
def xar_special_head_p(hn):
    return (al_equal(hn, "quote") or (al_equal(hn, "quasiquote") or (al_equal(hn, "__xa_vec_lit") or (al_equal(hn, "if") or (al_equal(hn, "and") or (al_equal(hn, "or") or (al_equal(hn, "let") or (al_equal(hn, "par-let") or (al_equal(hn, "let*") or (al_equal(hn, "cond") or (al_equal(hn, "case") or (al_equal(hn, "match") or (al_equal(hn, "lambda") or (al_equal(hn, "progn") or (al_equal(hn, "setq") or (al_equal(hn, "while") or (al_equal(hn, "with-arena") or (al_equal(hn, "mv-let") or (al_equal(hn, "bind") or (al_equal(hn, "recv-match") or (al_equal(hn, "future") or al_equal(hn, "->>"))))))))))))))))))))))

# Reject special forms and declarations as `->>` pipeline steps, matching the compiler's thread-last
# expansion rules.
def xar_thread_bad_head_p(hn):
    return (al_equal(hn, "quote") or (al_equal(hn, "__xa_vec_lit") or (al_equal(hn, "if") or (al_equal(hn, "cond") or (al_equal(hn, "case") or (al_equal(hn, "match") or (al_equal(hn, "recv-match") or (al_equal(hn, "let") or (al_equal(hn, "let*") or (al_equal(hn, "par-let") or (al_equal(hn, "mv-let") or (al_equal(hn, "bind") or (al_equal(hn, "lambda") or (al_equal(hn, "progn") or (al_equal(hn, "and") or (al_equal(hn, "or") or (al_equal(hn, "def") or (al_equal(hn, "defun") or (al_equal(hn, "def-") or (al_equal(hn, "defun-local") or (al_equal(hn, "struct") or (al_equal(hn, "defstruct") or (al_equal(hn, "data") or (al_equal(hn, "module") or (al_equal(hn, "import") or (al_equal(hn, "export") or (al_equal(hn, "setq") or (al_equal(hn, "defvar") or (al_equal(hn, "while") or (al_equal(hn, "with-arena") or (al_equal(hn, "catch-return") or (al_equal(hn, "return-val") or (al_equal(hn, "values") or (al_equal(hn, "future") or (al_equal(hn, "map") or al_equal(hn, "->>"))))))))))))))))))))))))))))))))))))

# Validate that a `->>` step is a callable symbol or proper call list whose head is not a disallowed
# special form.
def xar_thread_step_ok_p(st):
    if symbolp(st):
        return (al_bool((not (st is None))) and (al_bool((not al_eq(st, True))) and al_bool((not al_truthy(xar_thread_bad_head_p(string_downcase(str(st))))))))
    elif (pairp(st) and al_truthy(xar_proper_list_p(st))):
        shd = head(st)
        return (pairp(shd) or (symbolp(shd) and (al_bool((not (shd is None))) and (al_bool((not al_eq(shd, True))) and al_bool((not al_truthy(xar_thread_bad_head_p(string_downcase(str(shd))))))))))
    else:
        return None

# Collect all symbols occurring in a `->>` form so synthetic `__th_N` temporaries never capture user
# variables.
def xar_thread_used_loop(stk, used):
    if (stk is None):
        return used
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            return xar_thread_used_loop(rem, map_put(used, string_downcase(str(e)), True))
        elif pairp(e):
            return xar_thread_used_loop(cons(head(e), cons(tail(e), rem)), used)
        else:
            return xar_thread_used_loop(rem, used)

# Generate a hygienic `__th_N` temporary symbol unused by both the `->>` AST and the current scope
# rename map.
def xar_thread_fresh(n, used, env):
    nm = ("__th_" + str(n))
    if ((nm in used) or ((not (env is None)) and (not (xar_env_rmap(env).get(nm) is None)))):
        return xar_thread_fresh(al_wrap((n + 1)), used, env)
    else:
        return (string_to_symbol(nm), al_wrap((n + 1)), map_put(used, nm, True))

# Append the threaded temporary as the last argument of one `->>` step, raising on invalid step
# syntax.
def xar_thread_apply_step(st, tsym):
    if (not al_truthy(xar_thread_step_ok_p(st))):
        raise RuntimeError(("Invalid ->> step: " + format_sexp(st)))
    elif symbolp(st):
        return [st, tsym]
    else:
        return append(st, [tsym])

# Desugar `->>` steps into a sequential `let*` chain of hygienic `__th_N` bindings matching the
# compiler.
def xar_desugar_thread_steps(steps, prev, n, used, env, acc):
    applied = xar_thread_apply_step(head(steps), prev)
    if (tail(steps) is None):
        return [sym("let*"), reverse(acc), applied]
    else:
        nsym, n1, u1 = xar_thread_fresh(n, used, env)
        return xar_desugar_thread_steps(tail(steps), nsym, n1, u1, env, cons([nsym, applied], acc))

# Expand a thread-last `(->> init step ...)` pipeline into an equivalent `let*` form before
# rendering.
def xar_desugar_thread(args, env):
    if ((args is None) or (not al_truthy(xar_proper_list_p(args)))):
        raise RuntimeError("Syntax error: ->> requires at least 1 argument")
    elif (tail(args) is None):
        return head(args)
    else:
        used = xar_thread_used_loop([args], {})
        tsym, n1, u1 = xar_thread_fresh(1, used, env)
        return xar_desugar_thread_steps(tail(args), tsym, n1, u1, env, [[tsym, head(args)]])

# Dispatch any symbol-headed S-expression through local shadowing, builtins, typed arrays, compound
# forms, ADT constructors, or user calls.
def xar_render_builtin_expr(expr, env, stbl, lang):
    hd = head(expr)
    args = tail(expr)
    hn = str(hd)
    n = xar_proper_list_len(args)
    if ((not al_truthy(xar_special_head_p(hn))) and (not (xar_env_rmap(env).get(hn) is None))):
        return (xar_env_lookup_in(hn, env, stbl, lang) + "(" + string_join(xar_render_expr_list(args, env, stbl, lang, None), ", ") + ")")
    elif al_equal(hn, "quote"):
        if pairp(args):
            return xar_render_quote(head(args), lang)
        else:
            return xar_lit_nil(lang)
    elif al_equal(hn, "quasiquote"):
        if pairp(args):
            return xar_render_qq(head(args), env, stbl, lang, 1)
        else:
            return xar_lit_nil(lang)
    elif (al_equal(hn, "unquote") and al_num_eq(n, 1)):
        return ("unquote(" + xar_render_expr(head(args), env, stbl, lang) + ")")
    elif (al_equal(hn, "unquote-splicing") and al_num_eq(n, 1)):
        return ("unquote_splicing(" + xar_render_expr(head(args), env, stbl, lang) + ")")
    elif al_equal(hn, "->>"):
        return xar_render_expr(xar_desugar_thread(args, env), env, stbl, lang)
    elif al_equal(hn, "__xa_vec_lit"):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        if al_equal(lang, "rust"):
            return ("vec![" + string_join(vals, ", ") + "]")
        else:
            return ("[" + string_join(vals, ", ") + "]")
    elif al_truthy(xar_str_eq2(hn, "and", "or")):
        return xar_render_andor(hn, args, env, stbl, lang)
    elif (al_equal(hn, "eq") and al_num_eq(n, 2)):
        return ("al_eq(" + string_join(xar_render_expr_list(args, env, stbl, lang, None), ", ") + ")")
    elif (al_equal(hn, "equal") and al_num_eq(n, 2) and (al_equal(lang, "py") or al_truthy(xar_str_eq2(lang, "js", "ts")))):
        return ("al_equal(" + string_join(xar_render_expr_list(args, env, stbl, lang, None), ", ") + ")")
    elif (al_equal(hn, "/") and (n >= 2)):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return xar_render_helper_fold("al_div", tail(vals), head(vals))
    elif (al_equal(hn, "fx/") and (n >= 2) and (not al_equal(lang, "py"))):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return xar_fx_wrap(xar_render_helper_fold("al_div", tail(vals), head(vals)))
    elif (al_truthy(xar_str_eq2(hn, "mod", "fxmod")) and (n >= 2) and (not al_equal(lang, "py"))):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return xar_render_helper_fold("al_mod", tail(vals), head(vals))
    elif al_truthy(xar_raw_bool_call_p(hn, n)):
        return xar_wrap_al_bool(xar_render_raw_bool_call(hn, args, n, env, stbl, lang), lang)
    elif al_truthy(xar_infix_op(hn, lang)):
        return xar_render_infix(hn, args, env, stbl, lang)
    elif (al_equal(hn, "if") and (n >= 2)):
        c = xar_render_cond(head(args), env, stbl, lang)
        th = xar_render_expr(head(tail(args)), env, stbl, lang)
        el = (xar_render_expr(head(tail(tail(args))), env, stbl, lang) if (n >= 3) else xar_lit_nil(lang))
        if al_equal(lang, "py"):
            return ("(" + th + " if " + c + " else " + el + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return ("(" + c + " ? " + th + " : " + el + ")")
        else:
            return ("(if " + c + " { " + th + " } else { " + el + " })")
    elif ((al_equal(hn, "vec-ref") or al_equal(hn, "at") or al_equal(hn, "i64-vec-ref") or al_equal(hn, "f32-vec-ref") or al_equal(hn, "i32-vec-ref") or al_equal(hn, "u8-vec-ref")) and al_num_eq(n, 2)):
        v0 = xar_render_expr(head(args), env, stbl, lang)
        i = xar_render_expr(head(tail(args)), env, stbl, lang)
        lit_ok = ((xar_str_eq2(lang, "py", "rust") if (head(tail(args)) >= 0) else None) if numberp(head(tail(args))) else None)
        if al_equal(hn, "at"):
            return ("al_at(" + v0 + ", " + i + ")")
        elif al_truthy(lit_ok):
            return (xar_wrap_recv(v0) + "[" + i + "]")
        else:
            return ("al_vec_ref(" + v0 + ", " + i + ")")
    elif ((al_equal(hn, "i64-vec-make") or al_equal(hn, "f32-vec-make") or al_equal(hn, "i32-vec-make") or al_equal(hn, "u8-vec-make")) and al_num_eq(n, 2)):
        cnt = xar_render_expr(head(args), env, stbl, lang)
        fill = xar_render_expr(head(tail(args)), env, stbl, lang)
        js_ctor = ("Float32Array" if al_equal(hn, "f32-vec-make") else ("Int32Array" if al_equal(hn, "i32-vec-make") else ("Uint8Array" if al_equal(hn, "u8-vec-make") else None)))
        if al_equal(lang, "py"):
            return ("([" + fill + "] * " + xar_wrap_recv(cnt) + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            if (js_ctor is None):
                return ("new Array(al_idx(" + cnt + ")).fill(" + fill + ")")
            else:
                return ("new " + js_ctor + "(al_idx(" + cnt + ")).fill(" + (("Number(" + fill + ")") if (al_equal(hn, "u8-vec-make") or al_equal(hn, "i32-vec-make")) else fill) + ")")
        else:
            return ("vec![" + fill + "; (" + cnt + ") as usize]")
    elif ((al_equal(hn, "i64-vec-from-list") or al_equal(hn, "f32-vec-from-list") or al_equal(hn, "i32-vec-from-list") or al_equal(hn, "u8-vec-from-list")) and al_num_eq(n, 1)):
        xs = xar_render_expr(head(args), env, stbl, lang)
        js_ctor = ("Float32Array" if al_equal(hn, "f32-vec-from-list") else ("Int32Array" if al_equal(hn, "i32-vec-from-list") else ("Uint8Array" if al_equal(hn, "u8-vec-from-list") else None)))
        if al_equal(lang, "py"):
            return ("list(" + xs + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            if (js_ctor is None):
                return ("[..." + xs + "]")
            elif (al_equal(hn, "u8-vec-from-list") or al_equal(hn, "i32-vec-from-list")):
                return (js_ctor + ".from(" + xs + ", Number)")
            else:
                return ("new " + js_ctor + "(" + xs + ")")
        else:
            return (xar_wrap_recv(xs) + ".clone()")
    elif ((al_equal(hn, "i64-vec-sum") or al_equal(hn, "f64-vec-sum") or al_equal(hn, "f32-vec-sum") or al_equal(hn, "i32-vec-sum") or al_equal(hn, "u8-vec-sum")) and al_num_eq(n, 1)):
        v = xar_render_expr(head(args), env, stbl, lang)
        if al_equal(lang, "py"):
            return ("sum(" + v + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            if al_equal(hn, "i64-vec-sum"):
                return (xar_wrap_recv(v) + ".reduce((a, b) => a + b, 0n)")
            elif (al_equal(hn, "i32-vec-sum") or al_equal(hn, "u8-vec-sum")):
                return (xar_wrap_recv(v) + ".reduce((a, b) => a + BigInt(b), 0n)")
            else:
                return (xar_wrap_recv(v) + ".reduce((a, b) => a + b, 0)")
        else:
            return (xar_wrap_recv(v) + ".iter().sum()")
    elif (al_truthy(xar_str_eq2(hn, "map-get", "get")) and al_num_eq(n, 2)):
        m = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang))
        k = xar_render_expr(head(tail(args)), env, stbl, lang)
        return (m + ".get(" + k + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) and al_num_eq(n, 3)):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return ("al_map_get_or(" + string_join(vals, ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) and al_num_eq(n, 3)):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return ("al_vec_get_or(" + string_join(vals, ", ") + ")")
    elif (al_equal(hn, "list-head-or") and al_num_eq(n, 2)):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return ("al_list_head_or(" + string_join(vals, ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-put", "put")) and al_num_eq(n, 3)):
        fn = xar_env_lookup_str("map-put", env, lang)
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return (fn + "(" + string_join(vals, ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-del", "del")) and al_num_eq(n, 2)):
        fn = xar_env_lookup_str("map-del", env, lang)
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return (fn + "(" + string_join(vals, ", ") + ")")
    elif ((al_equal(hn, "slice") or al_equal(hn, "substring") or al_equal(hn, "sub")) and al_num_eq(n, 3)):
        s = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang))
        i = xar_render_expr(head(tail(args)), env, stbl, lang)
        j = xar_render_expr(head(tail(tail(args))), env, stbl, lang)
        if (al_equal(lang, "py") or al_equal(lang, "js") or al_equal(lang, "ts")):
            return ("al_sub(" + s + ", " + i + ", " + j + ")")
        else:
            return ("(&" + s + "[" + i + ".." + j + "] /* approximate: byte-string sub, panics off a UTF-8 boundary */)")
    elif (al_truthy(xar_str_eq2(hn, "char-code-at", "byte")) and al_num_eq(n, 2)):
        s = xar_render_expr(head(args), env, stbl, lang)
        i = xar_render_expr(head(tail(args)), env, stbl, lang)
        return ("al_at(" + s + ", " + i + ")")
    elif ((al_equal(hn, "string-length") or al_equal(hn, "vec-len") or al_equal(hn, "map-len") or al_equal(hn, "length") or al_equal(hn, "slice-len") or al_equal(hn, "i64-vec-len") or al_equal(hn, "f32-vec-len") or al_equal(hn, "i32-vec-len") or al_equal(hn, "u8-vec-len") or al_equal(hn, "len")) and al_num_eq(n, 1)):
        x = xar_render_expr(head(args), env, stbl, lang)
        if (al_equal(lang, "py") or al_equal(lang, "js") or al_equal(lang, "ts")):
            return ("al_len(" + x + ")")
        else:
            return (xar_wrap_recv(x) + ".len()")
    elif al_truthy(xar_str_eq2(hn, "string-append", "cat")):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        if al_equal(lang, "rust"):
            return ("concat(" + string_join(vals, ", ") + ")")
        elif (vals is None):
            return "\"\""
        elif (tail(vals) is None):
            return head(vals)
        else:
            return ("(" + string_join(vals, " + ") + ")")
    elif (al_equal(hn, "str") and al_num_eq(n, 1)):
        x = xar_render_expr(head(args), env, stbl, lang)
        if al_equal(lang, "py"):
            return ("str(" + x + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return ("String(" + x + ")")
        else:
            return (xar_wrap_recv(x) + ".to_string()")
    elif (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) and al_num_eq(n, 1)):
        fn = xar_env_lookup_str("string-to-symbol", env, lang)
        x = xar_render_expr(head(args), env, stbl, lang)
        return (fn + "(" + x + ")")
    elif (al_equal(hn, "int") and al_num_eq(n, 1)):
        x = xar_render_expr(head(args), env, stbl, lang)
        if (al_equal(lang, "py") or al_truthy(xar_str_eq2(lang, "js", "ts"))):
            return ("al_int(" + x + ")")
        else:
            return ("(" + xar_wrap_recv(x) + " as i64)")
    elif (al_equal(hn, "car") and al_num_eq(n, 1)):
        return ("head(" + xar_render_expr(head(args), env, stbl, lang) + ")")
    elif (al_equal(hn, "cdr") and al_num_eq(n, 1)):
        return ("tail(" + xar_render_expr(head(args), env, stbl, lang) + ")")
    elif (al_equal(hn, "cadr") and al_num_eq(n, 1)):
        return ("head(tail(" + xar_render_expr(head(args), env, stbl, lang) + "))")
    elif (al_equal(hn, "cddr") and al_num_eq(n, 1)):
        return ("tail(tail(" + xar_render_expr(head(args), env, stbl, lang) + "))")
    elif (al_equal(hn, "list") and al_num_eq(n, 0)):
        return xar_lit_nil(lang)
    elif al_truthy(xar_str_eq2(hn, "list", "vec")):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        if al_equal(lang, "rust"):
            return ("vec![" + string_join(vals, ", ") + "]")
        else:
            return ("[" + string_join(vals, ", ") + "]")
    elif (al_equal(hn, "make-map") and al_num_eq(n, 0)):
        if al_equal(lang, "py"):
            return "{}"
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return "new Map()"
        else:
            return "Map::new()"
    elif al_equal(hn, "map"):
        return xar_render_map_expr(args, env, stbl, lang)
    elif (al_equal(hn, "funcall") and (n >= 1)):
        f = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang))
        rest_vals = xar_render_expr_list(tail(args), env, stbl, lang, None)
        return (f + "(" + string_join(rest_vals, ", ") + ")")
    elif (al_equal(hn, "apply") and al_num_eq(n, 2)):
        f = xar_wrap_recv(xar_render_expr(head(args), env, stbl, lang))
        a = xar_render_expr(head(tail(args)), env, stbl, lang)
        if al_equal(lang, "py"):
            return (f + "(*" + xar_wrap_recv(a) + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return (f + "(..." + xar_wrap_recv(a) + ")")
        else:
            return ("apply(" + f + ", " + a + ")")
    elif al_equal(hn, "values"):
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        if al_truthy(xar_str_eq2(lang, "js", "ts")):
            return ("[" + string_join(vals, ", ") + "]")
        elif al_num_eq(xar_proper_list_len(vals), 1):
            return head(vals)
        else:
            return ("(" + string_join(vals, ", ") + ")")
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*") or al_equal(hn, "mv-let") or al_equal(hn, "bind") or al_equal(hn, "progn") or al_equal(hn, "with-arena") or al_equal(hn, "cond") or al_equal(hn, "case") or al_equal(hn, "match") or al_equal(hn, "recv-match") or al_equal(hn, "lambda") or al_equal(hn, "error") or al_equal(hn, "catch-return") or al_equal(hn, "return-val")):
        return xar_render_compound_expr(expr, env, stbl, lang)
    elif (al_equal(hn, "mmap-file") or al_equal(hn, "f64-vec-axpy") or al_equal(hn, "f64-vec-set") or al_equal(hn, "f32-vec-set") or al_equal(hn, "f32-vec-dot") or al_equal(hn, "f32-vec-add") or al_equal(hn, "f32-vec-scale") or al_equal(hn, "i32-vec-set") or al_equal(hn, "i32-vec-add") or al_equal(hn, "i32-vec-dot") or al_equal(hn, "u8-vec-set") or al_equal(hn, "u8-vec-find") or al_equal(hn, "xa-jit-sandbox-stats") or al_equal(hn, "xa-jit-sandbox-isolated") or al_equal(hn, "unix-listen") or al_equal(hn, "unix-accept") or al_equal(hn, "unix-connect") or al_equal(hn, "unix-read-line") or al_equal(hn, "unix-write") or al_equal(hn, "unix-close")):
        fn = xar_env_lookup_str(hn, env, lang)
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return (fn + "(" + string_join(vals, ", ") + ")")
    elif al_truthy(xar_adt_ctor_head_p(hn, env, stbl)):
        adt_key, base_key, vmem, tmod = xar_resolve_adt_var(hn, env, stbl)
        kw = xar_env_kw(env)
        vname = xar_lookup_pascal_in(hn, env, stbl, kw, lang)
        enum_raw = stbl.get(adt_key)
        enum_key = (enum_raw if (tmod is None) else (tmod + "/" + enum_raw))
        ctor = ((xar_lookup_pascal_in(enum_key, env, stbl, kw, lang) + "::" + vname) if al_equal(lang, "rust") else vname)
        vals0 = xar_render_expr_list(args, env, stbl, lang, None)
        vals = (xar_wrap_rust_box_args(vals0, stbl.get(("__adt_self_" + base_key)), None) if al_equal(lang, "rust") else vals0)
        if (al_equal(lang, "rust") and (vals is None)):
            return ctor
        else:
            return (ctor + "(" + string_join(vals, ", ") + ")")
    else:
        fn = xar_env_lookup_in(str(hd), env, stbl, lang)
        vals = xar_render_expr_list(args, env, stbl, lang, None)
        return (fn + "(" + string_join(vals, ", ") + ")")

# Resolve a variant constructor symbol across qualified, module-local, imported, and top-level ADT
# entries in the symbol table.
def xar_resolve_adt_var(raw, env, stbl):
    if ((stbl is None) or ("__no_adt" in stbl) or (not stringp(raw))):
        return (None, None, raw, None)
    else:
        n = al_len(raw)
        sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(raw, 0, sl))
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            meml = string_downcase(mem)
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            bk = (tm + "/" + meml)
            ak = ("__adt_" + bk)
            if (ak in stbl):
                return (ak, bk, mem, tm)
            else:
                return (None, None, raw, None)
        else:
            low = string_downcase(raw)
            cm = (None if (env is None) else xar_env_curmod(env))
            if ((not (cm is None)) and (("__adt_" + cm + "/" + low) in stbl)):
                bk = (cm + "/" + low)
                return (("__adt_" + bk), bk, raw, cm)
            else:
                uq = (None if (env is None) else xar_env_unqual(env))
                tm = (None if (uq is None) else uq.get(low))
                if ((not (tm is None)) and (("__adt_" + tm + "/" + low) in stbl)):
                    bk = (tm + "/" + low)
                    return (("__adt_" + bk), bk, raw, tm)
                else:
                    ak = ("__adt_" + low)
                    if (ak in stbl):
                        return (ak, low, raw, None)
                    else:
                        return (None, None, raw, None)

# Test whether a call head resolves to a declared ADT variant constructor.
def xar_adt_ctor_head_p(hn, env, stbl):
    ak, _bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
    return al_bool((not (ak is None)))

# Test whether a bare symbol resolves to a 0-field (unit) ADT variant in the active module scope.
def xar_adt_zero_field_in_p(pat, env, stbl):
    if (symbolp(pat) and (not (stbl is None))):
        ak, bk, _m, _tm = xar_resolve_adt_var(str(pat), env, stbl)
        return (al_bool((not (ak is None))) and al_bool((stbl.get(bk) is None)))
    else:
        return None

# Test whether a bare symbol is a top-level 0-field ADT variant.
def xar_adt_zero_field_p(pat, stbl):
    return xar_adt_zero_field_in_p(pat, None, stbl)

# Resolve a struct or ADT variant name to its canonical symbol-table key across module aliases,
# current module, and imports.
def xar_stbl_resolve_key(hn, env, stbl):
    if (stbl is None):
        return None
    else:
        n = al_len(hn)
        sl = (-1 if (al_equal(hn, "/") or al_equal(hn, "fx/") or al_equal(hn, "f64/")) else xar_last_slash_loop(hn, 0, n, -1))
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(hn, 0, sl))
            meml = string_downcase(al_sub(hn, al_wrap((sl + 1)), n))
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            qk = (tm + "/" + meml)
            if (qk in stbl):
                return qk
            else:
                return None
        else:
            low = string_downcase(hn)
            cm = (None if (env is None) else xar_env_curmod(env))
            if ((not (cm is None)) and ((cm + "/" + low) in stbl)):
                return (cm + "/" + low)
            else:
                uq = (None if (env is None) else xar_env_unqual(env))
                tm = (None if (uq is None) else uq.get(low))
                if ((not (tm is None)) and ((tm + "/" + low) in stbl)):
                    return (tm + "/" + low)
                elif (hn in stbl):
                    return hn
                elif (low in stbl):
                    return low
                else:
                    return None

# Return true if a struct or variant name is registered in the symbol table within the current scope.
def xar_stbl_has_in_p(hn, env, stbl):
    return al_bool((not (xar_stbl_resolve_key(hn, env, stbl) is None)))

# Fetch the ordered field-name list for a resolved struct or ADT variant from the symbol table.
def xar_stbl_get_fields_in(hn, env, stbl):
    k = xar_stbl_resolve_key(hn, env, stbl)
    if (k is None):
        return None
    else:
        return stbl.get(k)

# Top-level convenience check testing whether a struct or variant name exists in the symbol table.
def xar_stbl_has_p(hn, stbl):
    return xar_stbl_has_in_p(hn, None, stbl)

# Top-level convenience lookup returning a struct or variant's field names from the symbol table.
def xar_stbl_get_fields(hn, stbl):
    return xar_stbl_get_fields_in(hn, None, stbl)

# Top-level expression renderer handling literals, symbols, zero-field ADT constructors, vectors,
# builtin forms, and indirect calls.
def xar_render_expr(expr, env, stbl, lang):
    if (expr is None):
        return xar_lit_nil(lang)
    elif al_eq(expr, True):
        return xar_lit_true(lang)
    elif numberp(expr):
        return xar_render_int_lit(expr, lang)
    elif f64p(expr):
        return xar_f64_lit(expr, lang)
    elif stringp(expr):
        return xar_escape_str(expr)
    elif symbolp(expr):
        if ((xar_env_rmap(env).get(str(expr)) is None) and al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))):
            ak, _bk, _m, tmod = xar_resolve_adt_var(str(expr), env, stbl)
            kw = xar_env_kw(env)
            vname = xar_lookup_pascal_in(str(expr), env, stbl, kw, lang)
            if al_equal(lang, "rust"):
                enum_raw = stbl.get(ak)
                enum_key = (enum_raw if (tmod is None) else (tmod + "/" + enum_raw))
                return (xar_lookup_pascal_in(enum_key, env, stbl, kw, lang) + "::" + vname)
            else:
                return (vname + "()")
        else:
            return xar_env_lookup_in(str(expr), env, stbl, lang)
    elif vecp(expr):
        vals = xar_render_expr_list(xar_vec_to_list(expr), env, stbl, lang, None)
        if al_equal(lang, "rust"):
            return ("vec![" + string_join(vals, ", ") + "]")
        else:
            return ("[" + string_join(vals, ", ") + "]")
    elif pairp(expr):
        hd = head(expr)
        if symbolp(hd):
            return xar_render_builtin_expr(expr, env, stbl, lang)
        else:
            fn = xar_wrap_recv(xar_render_expr(hd, env, stbl, lang))
            vals = xar_render_expr_list(tail(expr), env, stbl, lang, None)
            return (fn + "(" + string_join(vals, ", ") + ")")
    else:
        return xar_lit_nil(lang)

# Expression-mode helper for (match ...) in Python
# Compile an Alien match pattern into an inline Python boolean test expression for expression-mode
# `(match ...)`.
def xar_pat_expr_cond_in(pat, scrut, env, stbl):
    if (pat is None):
        return ("(" + scrut + " is None)")
    elif al_eq(pat, True):
        return ("(" + scrut + " is True)")
    elif (numberp(pat) or f64p(pat)):
        return ("al_equal(" + scrut + ", " + xar_num_lit(pat, "py") + ")")
    elif stringp(pat):
        return ("(" + scrut + " == " + xar_escape_str(pat) + ")")
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "nil"):
            return ("(" + scrut + " is None)")
        elif al_equal(nm, "t"):
            return ("(" + scrut + " is True)")
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            return ("isinstance(" + scrut + ", " + xar_lookup_pascal_in(nm, env, stbl, xar_stbl_kw(stbl, "py"), "py") + ")")
        else:
            return "True"
    elif (not pairp(pat)):
        return "True"
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        return ("al_equal(" + scrut + ", " + xar_render_quote(head(tail(pat)), "py") + ")")
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        return ("al_equal(" + scrut + ", " + xar_render_quote(pat, "py") + ")")
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return xar_pat_or_cond_in(args, scrut, env, stbl, None)
        elif al_equal(hn, "cons"):
            if al_num_eq(xar_proper_list_len(args), 2):
                return ("(is_pair(" + scrut + ") and " + xar_pat_expr_cond_in(head(args), ("head(" + scrut + ")"), env, stbl) + " and " + xar_pat_expr_cond_in(head(tail(args)), ("tail(" + scrut + ")"), env, stbl) + ")")
            else:
                return "False"
        elif al_equal(hn, "list"):
            return xar_pat_list_cond_in(args, scrut, env, stbl)
        elif al_equal(hn, "vec"):
            return xar_pat_vec_cond_in(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            sname = xar_lookup_pascal_in(hn, env, stbl, xar_stbl_kw(stbl, "py"), "py")
            return xar_pat_struct_cond_in(sname, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        else:
            return "False"
    else:
        return "False"

# Convenience wrapper compiling a Python expression-mode pattern test with no active module scope.
def xar_pat_expr_cond(pat, scrut, stbl):
    return xar_pat_expr_cond_in(pat, scrut, None, stbl)

# Combine sub-pattern tests of an `(or p1 p2 ...)` match pattern into a Python disjunction.
def xar_pat_or_cond_in(pats, scrut, env, stbl, acc):
    if (pats is None):
        if (acc is None):
            return "False"
        else:
            return ("(" + string_join(reverse(acc), " or ") + ")")
    else:
        return xar_pat_or_cond_in(tail(pats), scrut, env, stbl, cons(xar_pat_expr_cond_in(head(pats), scrut, env, stbl), acc))

# Compile a `(list p1 ...)` pattern into nested Python `is_pair`/`head`/`tail` checks ending with `is
# None`.
def xar_pat_list_cond_in(pats, scrut, env, stbl):
    if (pats is None):
        return ("(" + scrut + " is None)")
    else:
        return ("(is_pair(" + scrut + ") and " + xar_pat_expr_cond_in(head(pats), ("head(" + scrut + ")"), env, stbl) + " and " + xar_pat_list_cond_in(tail(pats), ("tail(" + scrut + ")"), env, stbl) + ")")

# Compile a `(vec p1 ...)` pattern into a Python `isinstance(..., list)` + length + element test
# conjunction.
def xar_pat_vec_cond_in(pats, idx, n, scrut, env, stbl, acc):
    if (pats is None):
        hdr = ("isinstance(" + scrut + ", list) and len(" + scrut + ") == " + str(n))
        return ("(" + string_join(cons(hdr, reverse(acc)), " and ") + ")")
    else:
        return xar_pat_vec_cond_in(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_pat_expr_cond_in(head(pats), (scrut + "[" + str(idx) + "]"), env, stbl), acc))

# Build Python attribute sub-tests for each non-wildcard field pattern of a struct/variant match.
def xar_pat_struct_fields_cond_in(fields, args, scrut, env, stbl, acc):
    if ((fields is None) or (args is None)):
        return reverse(acc)
    else:
        f = xar_sanitize_ident(str(head(fields)), "py", xar_stbl_kw(stbl, "py"))
        sub = xar_pat_expr_cond_in(head(args), (scrut + "." + f), env, stbl)
        return xar_pat_struct_fields_cond_in(tail(fields), tail(args), scrut, env, stbl, (acc if al_equal(sub, "True") else cons(sub, acc)))

# Combine a Python `isinstance(scrut, Class)` check with all field sub-pattern checks.
def xar_pat_struct_cond_in(sname, fields, args, scrut, env, stbl):
    hdr = ("isinstance(" + scrut + ", " + sname + ")")
    subs = xar_pat_struct_fields_cond_in(fields, args, scrut, env, stbl, None)
    if (subs is None):
        return hdr
    else:
        return ("(" + string_join(cons(hdr, subs), " and ") + ")")

# Extract `(var-sym . access-expr)` bindings from a pattern for expression-mode `match` or `if`-chain
# lowering.
def xar_pat_collect_binds_in(pat, access, env, stbl, lang, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        nm = str(pat)
        if (al_equal(nm, "_") or al_equal(nm, "nil") or al_equal(nm, "t") or al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))):
            return acc
        else:
            return cons(cons(pat, access), acc)
    elif (not pairp(pat)):
        return acc
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")) or al_eq(head(pat), sym("or")))):
        return acc
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if (al_equal(hn, "cons") and al_num_eq(xar_proper_list_len(args), 2)):
            hacc = ("head(" + access + ")")
            tacc = ("tail(" + access + ")")
            return xar_pat_collect_binds_in(head(tail(args)), tacc, env, stbl, lang, xar_pat_collect_binds_in(head(args), hacc, env, stbl, lang, acc))
        elif al_equal(hn, "list"):
            return xar_pat_collect_list_binds_in(args, access, env, stbl, lang, acc)
        elif al_equal(hn, "vec"):
            return xar_pat_collect_vec_binds_in(args, 0, access, env, stbl, lang, acc)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return xar_pat_collect_struct_binds_in(xar_stbl_get_fields_in(hn, env, stbl), args, access, env, stbl, lang, acc)
        else:
            return acc
    else:
        return acc

# Recursively collect variable bindings from each element of a `(list ...)` pattern via `head`/`tail`
# chains.
def xar_pat_collect_list_binds_in(pats, access, env, stbl, lang, acc):
    if (pats is None):
        return acc
    else:
        return xar_pat_collect_list_binds_in(tail(pats), ("tail(" + access + ")"), env, stbl, lang, xar_pat_collect_binds_in(head(pats), ("head(" + access + ")"), env, stbl, lang, acc))

# Recursively collect variable bindings from each indexed slot of a `(vec ...)` pattern.
def xar_pat_collect_vec_binds_in(pats, idx, access, env, stbl, lang, acc):
    if (pats is None):
        return acc
    else:
        return xar_pat_collect_vec_binds_in(tail(pats), al_wrap((idx + 1)), access, env, stbl, lang, xar_pat_collect_binds_in(head(pats), (access + "[" + str(idx) + "]"), env, stbl, lang, acc))

# Recursively collect variable bindings from each named field of a struct/variant pattern.
def xar_pat_collect_struct_binds_in(fields, args, access, env, stbl, lang, acc):
    if ((fields is None) or (args is None)):
        return acc
    else:
        f = xar_sanitize_ident(str(head(fields)), lang, xar_stbl_kw(stbl, lang))
        facc = (access + "." + f)
        return xar_pat_collect_struct_binds_in(tail(fields), tail(args), access, env, stbl, lang, xar_pat_collect_binds_in(head(args), facc, env, stbl, lang, acc))

# Pattern variable set helpers (for `or`-pattern shared bindings & expansion)
def xar_pat_bind_vars_in(pat, env, stbl, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        nm = str(pat)
        if (al_equal(nm, "_") or al_equal(nm, "nil") or al_equal(nm, "t") or al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))):
            return acc
        else:
            return map_put(acc, nm, True)
    elif (not pairp(pat)):
        return acc
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
        return acc
    elif symbolp(head(pat)):
        return xar_pats_bind_vars_in(tail(pat), env, stbl, acc)
    else:
        return acc

def xar_pats_bind_vars_in(ps, env, stbl, acc):
    if (ps is None):
        return acc
    else:
        return xar_pats_bind_vars_in(tail(ps), env, stbl, xar_pat_bind_vars_in(head(ps), env, stbl, acc))

def xar_map_same_keys_loop(ks, b):
    if (ks is None):
        return True
    elif (not (head(ks) in b)):
        return None
    else:
        return xar_map_same_keys_loop(tail(ks), b)

def xar_map_same_keys_p(a, b):
    return (xar_map_same_keys_loop(map_keys(a), b) if al_num_eq(al_len(a), al_len(b)) else None)

def xar_or_same_vars_loop(ps, v0, env, stbl):
    if (ps is None):
        return True
    elif (not al_truthy(xar_map_same_keys_p(v0, xar_pat_bind_vars_in(head(ps), env, stbl, {})))):
        return None
    else:
        return xar_or_same_vars_loop(tail(ps), v0, env, stbl)

def xar_or_same_vars_in_p(ps, env, stbl):
    if (ps is None):
        return None
    else:
        v0 = xar_pat_bind_vars_in(head(ps), env, stbl, {})
        return xar_or_same_vars_loop(tail(ps), v0, env, stbl)

def xar_shared_add_vars(ks, rmap, shared):
    if (ks is None):
        return shared
    else:
        k = head(ks)
        v = rmap.get(k)
        return xar_shared_add_vars(tail(ks), rmap, (shared if (v is None) else map_put(shared, k, v)))

def xar_pat_has_or_binds_in_p(pat, env, stbl):
    if ((not pairp(pat)) or (not symbolp(head(pat)))):
        return None
    elif (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
        return None
    elif al_equal(str(head(pat)), "or"):
        return al_bool((al_len(xar_pats_bind_vars_in(tail(pat), env, stbl, {})) > 0))
    else:
        return xar_pats_has_or_binds_in_p(tail(pat), env, stbl)

def xar_pats_has_or_binds_in_p(ps, env, stbl):
    if (ps is None):
        return None
    elif al_truthy(xar_pat_has_or_binds_in_p(head(ps), env, stbl)):
        return True
    else:
        return xar_pats_has_or_binds_in_p(tail(ps), env, stbl)

def xar_pat_cart_prepend_one(h, tails, acc):
    if (tails is None):
        return reverse(acc)
    else:
        return xar_pat_cart_prepend_one(h, tail(tails), cons(cons(h, head(tails)), acc))

def xar_pat_cart_prepend(heads, tails, acc):
    if (heads is None):
        return acc
    else:
        return xar_pat_cart_prepend(tail(heads), tails, xar_append_fast(acc, xar_pat_cart_prepend_one(head(heads), tails, None)))

def xar_pat_expand_args(args, env, stbl):
    if (args is None):
        return [None]
    else:
        h_alts = xar_pat_expand_ors_in(head(args), env, stbl)
        t_alts = xar_pat_expand_args(tail(args), env, stbl)
        return xar_pat_cart_prepend(h_alts, t_alts, None)

def xar_pat_wrap_head(hd, combos, acc):
    if (combos is None):
        return reverse(acc)
    else:
        return xar_pat_wrap_head(hd, tail(combos), cons(cons(hd, head(combos)), acc))

def xar_pat_expand_or_list(ps, env, stbl, acc):
    if (ps is None):
        return acc
    else:
        return xar_pat_expand_or_list(tail(ps), env, stbl, xar_append_fast(acc, xar_pat_expand_ors_in(head(ps), env, stbl)))

def xar_pat_expand_ors_in(pat, env, stbl):
    if (not al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl))):
        return [pat]
    elif al_equal(str(head(pat)), "or"):
        return xar_pat_expand_or_list(tail(pat), env, stbl, None)
    else:
        return xar_pat_wrap_head(head(pat), xar_pat_expand_args(tail(pat), env, stbl), None)

def xar_or_plain_clauses(alts, body, rem):
    if (alts is None):
        return rem
    else:
        return cons(cons(head(alts), body), xar_or_plain_clauses(tail(alts), body, rem))

def xar_negate_cond_list(conds, lang, acc):
    if (conds is None):
        return reverse(acc)
    else:
        c = head(conds)
        nc = (("(not " + c + ")") if al_equal(lang, "py") else ("(!" + xar_wrap_recv(c) + ")"))
        return xar_negate_cond_list(tail(conds), lang, cons(nc, acc))

def xar_prepend_prev_negs(prev_conds, cond_s, lang):
    if (prev_conds is None):
        return cond_s
    else:
        negs = xar_negate_cond_list(reverse(prev_conds), lang, None)
        sep = (" and " if al_equal(lang, "py") else " && ")
        return ("(" + string_join(xar_append_fast(negs, [cond_s]), sep) + ")")

# Split a `match` clause into `(values pattern has-guard guard-expr body-forms)`, handling optional
# `:when` guards.
def xar_split_match_clause(cl):
    if (pairp(cl) and pairp(tail(cl)) and pairp(tail(tail(cl))) and symbolp(head(tail(cl))) and al_equal(string_downcase(str(head(tail(cl)))), ":when") and pairp(tail(tail(tail(cl))))):
        return (head(cl), True, head(tail(tail(cl))), tail(tail(tail(cl))))
    else:
        return ((head(cl) if pairp(cl) else sym("_")), None, None, (tail(cl) if pairp(cl) else [None]))

# Separate a `recv-match` clause list into pattern clauses plus an optional `(:after timeout ...)`
# fallback.
def xar_split_recv_clauses(clauses, acc_p):
    if (clauses is None):
        return (reverse(acc_p), None, None, None)
    else:
        cl = head(clauses)
        if (pairp(cl) and pairp(head(cl)) and symbolp(head(head(cl))) and al_equal(string_downcase(str(head(head(cl)))), ":after")):
            a0 = head(cl)
            to_e = (head(tail(a0)) if pairp(tail(a0)) else 0)
            abody = ([None] if (tail(cl) is None) else tail(cl))
            return (reverse(acc_p), True, to_e, abody)
        else:
            return xar_split_recv_clauses(tail(clauses), cons(cl, acc_p))

def xar_pat_is_adt_in_p(pat, env, stbl):
    if (pairp(pat) and symbolp(head(pat)) and al_equal(str(head(pat)), "or")):
        return xar_pats_any_adt_in_p(tail(pat), env, stbl)
    elif (pairp(pat) and symbolp(head(pat)) and al_truthy(xar_adt_ctor_head_p(str(head(pat)), env, stbl))):
        return True
    elif (symbolp(pat) and al_truthy((lambda sn: ((((xar_adt_ctor_head_p(str(pat), env, stbl) if (not al_equal(sn, "nil")) else None) if (not al_equal(sn, "t")) else None) if (not al_equal(sn, "else")) else None) if (not al_equal(sn, "_")) else None))(string_downcase(str(pat))))):
        return True
    else:
        return None

def xar_pats_any_adt_in_p(ps, env, stbl):
    if (ps is None):
        return None
    elif al_truthy(xar_pat_is_adt_in_p(head(ps), env, stbl)):
        return True
    else:
        return xar_pats_any_adt_in_p(tail(ps), env, stbl)

# Detect whether any clause in a `match` discriminates on an ADT variant (so bare `t` acts as a
# wildcard fallback rather than boolean true).
def xar_match_adt_in_p(clauses, env, stbl):
    if ((clauses is None) or (stbl is None)):
        return None
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return xar_match_adt_in_p(tail(clauses), env, stbl)
        elif al_truthy(xar_pat_is_adt_in_p(head(cl), env, stbl)):
            return True
        else:
            return xar_match_adt_in_p(tail(clauses), env, stbl)

# Top-level wrapper checking whether a `match` clause list matches on ADT variants.
def xar_match_adt_p(clauses, stbl):
    return xar_match_adt_in_p(clauses, None, stbl)

def xar_py_wrap_pat_guard(bnds, guard, env, stbl):
    if (bnds is None):
        return xar_render_cond(guard, env, stbl, "py")
    else:
        ps, as_, env2 = xar_py_pat_binds_prep(bnds, env, None, None)
        gstr = xar_render_cond(guard, env2, stbl, "py")
        return ("(lambda " + string_join(ps, ", ") + ": " + gstr + ")(" + string_join(as_, ", ") + ")")

def xar_py_match_expr_or_alts(mv, alts, guard, body, rem, env, stbl, is_adt, prev_conds):
    if (alts is None):
        return xar_py_match_expr_loop(mv, rem, env, stbl, is_adt)
    else:
        pat = head(alts)
        is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
        cond_s = ("True" if al_truthy(is_wild) else xar_pat_expr_cond_in(pat, mv, env, stbl))
        bnds = (None if al_truthy(is_wild) else reverse(xar_pat_collect_binds_in(pat, mv, env, stbl, "py", None)))
        b_expr = xar_py_wrap_pat_binds(bnds, body, env, stbl)
        g_expr = xar_py_wrap_pat_guard(bnds, guard, env, stbl)
        c1 = (g_expr if al_equal(cond_s, "True") else ("(" + cond_s + " and " + g_expr + ")"))
        full_cond = xar_prepend_prev_negs(prev_conds, c1, "py")
        return ("(" + b_expr + " if " + full_cond + " else " + xar_py_match_expr_or_alts(mv, tail(alts), guard, body, rem, env, stbl, is_adt, cons(cond_s, prev_conds)) + ")")

# Lower expression-position `(match ...)` in Python into nested ternary expressions with optional
# `:when` guards and pattern bindings.
def xar_py_match_expr_loop(mv, clauses, env, stbl, is_adt):
    if (clauses is None):
        return "None"
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_py_match_expr_loop(mv, rem, env, stbl, is_adt)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            body = ([None] if (raw_body is None) else raw_body)
            if al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)):
                alts = xar_pat_expand_ors_in(pat, env, stbl)
                if al_truthy(has_g):
                    return xar_py_match_expr_or_alts(mv, alts, guard, body, rem, env, stbl, is_adt, None)
                else:
                    return xar_py_match_expr_loop(mv, xar_or_plain_clauses(alts, body, rem), env, stbl, is_adt)
            else:
                is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
                cond_s = ("True" if al_truthy(is_wild) else xar_pat_expr_cond_in(pat, mv, env, stbl))
                bnds = (None if al_truthy(is_wild) else reverse(xar_pat_collect_binds_in(pat, mv, env, stbl, "py", None)))
                b_expr = xar_py_wrap_pat_binds(bnds, body, env, stbl)
                g_expr = (xar_py_wrap_pat_guard(bnds, guard, env, stbl) if al_truthy(has_g) else None)
                full_cond = (cond_s if (not al_truthy(has_g)) else (g_expr if al_equal(cond_s, "True") else ("(" + cond_s + " and " + g_expr + ")")))
                if ((not al_truthy(has_g)) and al_equal(cond_s, "True")):
                    return b_expr
                else:
                    return ("(" + b_expr + " if " + full_cond + " else " + xar_py_match_expr_loop(mv, rem, env, stbl, is_adt) + ")")

# Lower expression-position `(recv-match ...)` in Python using `recv()` or `recv_timeout(...)` with
# an `:after` timeout branch.
def xar_py_recv_match_expr(args, env, stbl):
    pcls, has_after, to_e, abody = xar_split_recv_clauses(args, None)
    is_adt = xar_match_adt_in_p(pcls, env, stbl)
    if (not al_truthy(has_after)):
        mv, env2 = xar_env_alloc(sym("__xar_m"), env, "py", True)
        body_s = xar_py_match_expr_loop(mv, pcls, env2, stbl, is_adt)
        return ("(lambda " + mv + ": " + body_s + ")(recv())")
    else:
        msgv, env1 = xar_env_alloc(sym("__xar_msg"), env, "py", True)
        mv, env2 = xar_env_alloc(sym("__xar_m"), env1, "py", True)
        tstr = xar_render_expr(to_e, env, stbl, "py")
        a_expr = xar_render_progn_expr(abody, env1, stbl, "py")
        m_expr = ("None" if (pcls is None) else xar_py_match_expr_loop(mv, pcls, env2, stbl, is_adt))
        val_expr = ("None" if (pcls is None) else ("(lambda " + mv + ": " + m_expr + ")(" + msgv + "[1])"))
        return ("(lambda " + msgv + ": (" + a_expr + " if (" + msgv + " is None) else " + val_expr + "))(recv_timeout(" + tstr + "))")

# Wrap a Python expression-mode match body or guard in an immediately invoked lambda binding
# extracted pattern variables.
def xar_py_wrap_pat_binds(bnds, body, env, stbl):
    if (bnds is None):
        return xar_render_progn_expr(body, env, stbl, "py")
    else:
        ps, as_, env2 = xar_py_pat_binds_prep(bnds, env, None, None)
        bstr = xar_render_progn_expr(body, env2, stbl, "py")
        return ("(lambda " + string_join(ps, ", ") + ": " + bstr + ")(" + string_join(as_, ", ") + ")")

# Allocate fresh Python parameter names for extracted `(sym . access-expr)` pattern bindings.
def xar_py_pat_binds_prep(bnds, env, acc_ps, acc_as):
    if (bnds is None):
        return (reverse(acc_ps), reverse(acc_as), env)
    else:
        sym_2 = head(head(bnds))
        aexpr = tail(head(bnds))
        nm, env2 = xar_env_alloc(sym_2, env, "py", True)
        return xar_py_pat_binds_prep(tail(bnds), env2, cons(nm, acc_ps), cons(aexpr, acc_as))

# Python 3.10+ native `match` statement pattern compiler
# Test whether a pattern symbol is a variable binder rather than `_`, `nil`, `t`, or a 0-field ADT variant (a
# top-level `else` head was already normalized to `_`).
def xar_py_pat_is_var_in_p(pat, env, stbl):
    return ((lambda nm: (al_bool((not al_equal(nm, "_"))) and (al_bool((not al_equal(nm, "nil"))) and (al_bool((not al_equal(nm, "t"))) and al_bool((not al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))))))))(str(pat)) if symbolp(pat) else None)

# Check whether a pattern binds any variables (used to disallow binding inside Python `or`
# sub-patterns).
def xar_py_pat_has_binds_in_p(pat, env, stbl):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return None
    elif symbolp(pat):
        return xar_py_pat_is_var_in_p(pat, env, stbl)
    elif (not pairp(pat)):
        return None
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
        return None
    elif symbolp(head(pat)):
        return xar_py_pats_any_bind_in_p(tail(pat), env, stbl)
    else:
        return None

# Return true if any pattern in a list binds a variable.
def xar_py_pats_any_bind_in_p(ps, env, stbl):
    if (ps is None):
        return None
    elif al_truthy(xar_py_pat_has_binds_in_p(head(ps), env, stbl)):
        return True
    else:
        return xar_py_pats_any_bind_in_p(tail(ps), env, stbl)

# Flatten nested (cons p1 (cons p2 ... tail)) for Python PEP 634 sequence patterns.
# Returns (values heads-list tail-pat ok-p). Valid PEP 634 tails: nil, 'nil, (list ...), _, else, or bare var.
def xar_py_cons_flatten(pat, env, stbl, acc):
    if (pairp(pat) and symbolp(head(pat)) and al_equal(str(head(pat)), "cons") and al_num_eq(xar_proper_list_len(tail(pat)), 2)):
        return xar_py_cons_flatten(head(tail(tail(pat))), env, stbl, cons(head(tail(pat)), acc))
    elif ((pat is None) or (symbolp(pat) and al_equal(str(pat), "nil")) or (pairp(pat) and symbolp(head(pat)) and al_eq(head(pat), sym("quote")) and (head(tail(pat)) is None))):
        return (reverse(acc), None, True)
    elif (pairp(pat) and symbolp(head(pat)) and al_equal(str(head(pat)), "list") and al_truthy(xar_proper_list_p(tail(pat)))):
        return (xar_append_fast(reverse(acc), tail(pat)), None, True)
    elif (symbolp(pat) and al_equal(str(pat), "_")):
        return (reverse(acc), sym("_"), True)
    elif al_truthy(xar_py_pat_is_var_in_p(pat, env, stbl)):
        return (reverse(acc), pat, True)
    else:
        return (None, None, None)

# Python PEP 634 `case 0:` / `case 1:` / `case 1.0:` uses `==`, conflating bool/int/float.
# Reject bare and quoted numeric literals here so Python falls back to the `al_equal` if-chain!
# Check whether a pattern can be compiled directly to a Python 3.10+ `match`/`case` pattern without
# losing semantics or irrefutability rules.
def xar_py_pat_can_match_in_p(pat, env, stbl, is_last):
    if ((pat is None) or al_eq(pat, True) or stringp(pat)):
        return True
    elif (numberp(pat) or f64p(pat)):
        return None
    elif symbolp(pat):
        nm = str(pat)
        return (True if al_equal(nm, "_") else (True if al_equal(nm, "nil") else (True if al_equal(nm, "t") else al_or(xar_adt_zero_field_in_p(pat, env, stbl), lambda: is_last))))
    elif (not pairp(pat)):
        return None
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        return (symbolp(head(tail(pat))) or (al_bool((head(tail(pat)) is None)) or (al_eq(head(tail(pat)), True) or stringp(head(tail(pat))))))
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        return None
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return ((xar_py_pats_can_match_in_p(args, env, stbl, is_last) if al_truthy(xar_py_pats_no_quote_p(args)) else None) if al_truthy(xar_or_same_vars_in_p(args, env, stbl)) else None)
        elif al_equal(hn, "cons"):
            if al_num_eq(xar_proper_list_len(args), 2):
                heads, _tail, ok_f = xar_py_cons_flatten(pat, env, stbl, None)
                return (xar_py_pats_can_match_in_p(heads, env, stbl, True) if al_truthy(ok_f) else None)
            else:
                return None
        elif al_truthy(xar_str_eq2(hn, "list", "vec")):
            return xar_py_pats_can_match_in_p(args, env, stbl, True)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return (xar_py_pats_can_match_in_p(args, env, stbl, True) if al_num_eq(xar_proper_list_len(args), xar_proper_list_len(xar_stbl_get_fields_in(hn, env, stbl))) else None)
        else:
            return None
    else:
        return None

# Verify that every sub-pattern in a list is eligible for Python native `match`/`case` compilation.
def xar_py_pats_can_match_in_p(ps, env, stbl, is_last):
    if (ps is None):
        return True
    elif al_truthy(xar_py_pat_can_match_in_p(head(ps), env, stbl, is_last)):
        return xar_py_pats_can_match_in_p(tail(ps), env, stbl, is_last)
    else:
        return None

# Reject quoted symbols inside Python `or` patterns since they require guard temporaries unsupported
# across `|` alternatives.
def xar_py_pats_no_quote_p(ps):
    if (ps is None):
        return True
    else:
        p = head(ps)
        if (pairp(p) and symbolp(head(p)) and al_eq(head(p), sym("quote")) and symbolp(head(tail(p)))):
            return None
        elif pairp(p):
            return (xar_py_pats_no_quote_p(tail(ps)) if al_truthy(xar_py_pats_no_quote_p(p)) else None)
        else:
            return xar_py_pats_no_quote_p(tail(ps))

# Determine whether an entire `(match ...)` can use Python 3.10+ native `match`/`case`, falling back
# to `if`/`elif` otherwise.
def xar_py_match_all_ok_in_p(clauses, env, stbl):
    if (clauses is None):
        return True
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return None
        else:
            pat, has_g, _g, _b = xar_split_match_clause(cl)
            if al_truthy(xar_py_pat_can_match_in_p(pat, env, stbl, (True if (rem is None) else has_g))):
                return xar_py_match_all_ok_in_p(rem, env, stbl)
            else:
                return None

# Allocate an unused `_xa_mN` temporary identifier for guarding quoted-symbol patterns in Python
# `match`.
def xar_py_fresh_temp(gid, env):
    used = xar_env_used(env)
    cand = ("_xa_m" + str(gid))
    if (cand in used):
        return xar_py_fresh_temp(al_wrap((gid + 1)), env)
    else:
        nenv = [xar_env_rmap(env), map_put(used, cand, True), xar_env_kw(env), xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]
        return (cand, nenv, al_wrap((gid + 1)))

def xar_str_list_has_p(xs, s):
    if (xs is None):
        return None
    elif al_equal(head(xs), s):
        return True
    else:
        return xar_str_list_has_p(tail(xs), s)

def xar_py_star_norm_lines(svs, lvl, acc):
    if (svs is None):
        return bytes_concat(reverse(acc))
    else:
        v = head(svs)
        return xar_py_star_norm_lines(tail(svs), lvl, cons((xar_indent(lvl) + v + " = " + v + " or None\n"), acc))

def xar_py_star_guard_args(svs, acc):
    if (svs is None):
        return reverse(acc)
    else:
        return xar_py_star_guard_args(tail(svs), cons(("(" + head(svs) + " or None)"), acc))

# Compile Python `match` pattern -> (values pat-str guards-rev star-vars-rev env gid)
# `shared` maps bound symbol names from earlier `or` alternatives to their already-allocated rendered names.
# `stars` collects capture variable names bound via `*rest` so empty `[]` is normalized to `None` (Alien `nil`).
def xar_py_compile_pat_in(pat, env, stbl, guards, stars, gid, shared):
    if (pat is None):
        return ("None", guards, stars, env, gid)
    elif al_eq(pat, True):
        return ("True", guards, stars, env, gid)
    elif (numberp(pat) or f64p(pat)):
        return (xar_num_lit(pat, "py"), guards, stars, env, gid)
    elif stringp(pat):
        return (xar_escape_str(pat), guards, stars, env, gid)
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "_"):
            return ("_", guards, stars, env, gid)
        elif al_equal(nm, "nil"):
            return ("None", guards, stars, env, gid)
        elif al_equal(nm, "t"):
            return ("True", guards, stars, env, gid)
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            return ((xar_lookup_pascal_in(nm, env, stbl, xar_stbl_kw(stbl, "py"), "py") + "()"), guards, stars, env, gid)
        elif ((not (shared is None)) and (nm in shared)):
            return (shared.get(nm), guards, stars, env, gid)
        else:
            vn, env2 = xar_env_alloc(pat, env, "py", True)
            return (vn, guards, stars, env2, gid)
    elif (pairp(pat) and symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        qv = head(tail(pat))
        if (qv is None):
            return ("None", guards, stars, env, gid)
        elif al_eq(qv, True):
            return ("True", guards, stars, env, gid)
        elif (numberp(qv) or f64p(qv)):
            return (xar_num_lit(qv, "py"), guards, stars, env, gid)
        elif stringp(qv):
            return (xar_escape_str(qv), guards, stars, env, gid)
        else:
            gv, env2, gid2 = xar_py_fresh_temp(gid, env)
            gcond = (gv + " == " + xar_render_quote(qv, "py"))
            return (gv, cons(gcond, guards), stars, env2, gid2)
    elif (pairp(pat) and symbolp(head(pat))):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            if (args is None):
                return ("_", guards, stars, env, gid)
            else:
                p0, g1, s1, env1, gid1 = xar_py_compile_pat_in(head(args), env, stbl, guards, stars, gid, shared)
                v0 = xar_pat_bind_vars_in(head(args), env, stbl, {})
                or_sh = xar_shared_add_vars(map_keys(v0), xar_env_rmap(env1), ({} if (shared is None) else shared))
                ps, g2, s2, env2, gid2 = xar_py_compile_pat_list_in(tail(args), env1, stbl, g1, s1, gid1, or_sh, [p0])
                return (string_join(ps, " | "), g2, s2, env2, gid2)
        elif al_equal(hn, "cons"):
            heads, tail_pat, _ok = xar_py_cons_flatten(pat, env, stbl, None)
            ps, g1, s1, env1, gid1 = xar_py_compile_pat_list_in(heads, env, stbl, guards, stars, gid, shared, None)
            if (tail_pat is None):
                return (("[" + string_join(ps, ", ") + "]"), g1, s1, env1, gid1)
            else:
                tstr, g2, s2, env2, gid2 = xar_py_compile_pat_in(tail_pat, env1, stbl, g1, s1, gid1, shared)
                is_w = al_equal(tstr, "_")
                rest_p = ("*_" if al_truthy(is_w) else ("*" + tstr))
                s3 = (s2 if (al_truthy(is_w) or al_truthy(xar_str_list_has_p(s2, tstr))) else cons(tstr, s2))
                return (("[" + string_join(xar_append_fast(ps, [rest_p]), ", ") + "]"), g2, s3, env2, gid2)
        elif al_equal(hn, "list"):
            if (args is None):
                return ("None", guards, stars, env, gid)
            else:
                ps, g2, s2, env2, gid2 = xar_py_compile_pat_list_in(args, env, stbl, guards, stars, gid, shared, None)
                return (("[" + string_join(ps, ", ") + "]"), g2, s2, env2, gid2)
        elif al_equal(hn, "vec"):
            ps, g2, s2, env2, gid2 = xar_py_compile_pat_list_in(args, env, stbl, guards, stars, gid, shared, None)
            return (("[" + string_join(ps, ", ") + "]"), g2, s2, env2, gid2)
        else:
            sname = xar_lookup_pascal_in(hn, env, stbl, xar_stbl_kw(stbl, "py"), "py")
            ps, g2, s2, env2, gid2 = xar_py_compile_pat_list_in(args, env, stbl, guards, stars, gid, shared, None)
            return ((sname + "(" + string_join(ps, ", ") + ")"), g2, s2, env2, gid2)
    else:
        return ("_", guards, stars, env, gid)

# Compile a list of sub-patterns for Python native `match`, threading guard expressions, lexical env,
# and temp IDs.
def xar_py_compile_pat_list_in(pats, env, stbl, guards, stars, gid, shared, acc):
    if (pats is None):
        return (reverse(acc), guards, stars, env, gid)
    else:
        ps, g2, s2, env2, gid2 = xar_py_compile_pat_in(head(pats), env, stbl, guards, stars, gid, shared)
        return xar_py_compile_pat_list_in(tail(pats), env2, stbl, g2, s2, gid2, shared, cons(ps, acc))

def xar_py_compile_pat(pat, env, stbl, guards, gid):
    return xar_py_compile_pat_in(pat, env, stbl, guards, None, gid, None)

# Emit Python 3.10+ `case <pat> [if <guards>]:` blocks for every clause of a native `match`
# statement.
def xar_render_py_match_clauses(clauses, mode, lvl, env, stbl, is_adt, acc):
    if (clauses is None):
        return bytes_concat(reverse(acc))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_py_match_clauses(rem, mode, lvl, env, stbl, is_adt, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
            pstr, guards0, stars0, env2, _gid = (("_", None, None, env, 0) if al_truthy(is_wild) else xar_py_compile_pat(pat, env, stbl, None, 0))
            svs = reverse(stars0)
            g0 = (xar_render_cond(guard, env2, stbl, "py") if al_truthy(has_g) else None)
            g1 = (("(lambda " + string_join(svs, ", ") + ": " + g0 + ")(" + string_join(xar_py_star_guard_args(svs, None), ", ") + ")") if (al_truthy(has_g) and (not (svs is None))) else g0)
            guards = (cons(g1, guards0) if al_truthy(has_g) else guards0)
            pad = xar_indent(lvl)
            gstr = ("" if (guards is None) else (" if " + string_join(reverse(guards), " and ")))
            hdr = (pad + "case " + pstr + gstr + ":\n")
            norm_s = xar_py_star_norm_lines(svs, al_wrap((lvl + 1)), None)
            b1 = ([None] if (raw_body is None) else raw_body)
            bstr = (norm_s + xar_render_stmts(b1, mode, al_wrap((lvl + 1)), env2, stbl, "py", None))
            return xar_render_py_match_clauses(rem, mode, lvl, env, stbl, is_adt, cons(bstr, cons(hdr, acc)))

# JS/TS/Py-fallback `match` via clean if/else if/else chain
# Compile an Alien match pattern into a JS/TS/Rust-fallback boolean condition expression against the
# scrutinee.
def xar_js_pat_cond_in(pat, scrut, env, stbl, lang):
    if (pat is None):
        return ("(" + scrut + " === null)")
    elif al_eq(pat, True):
        return ("(" + scrut + " === true)")
    elif (numberp(pat) or f64p(pat)):
        return ("(" + scrut + " === " + xar_num_lit(pat, lang) + ")")
    elif stringp(pat):
        return ("(" + scrut + " === " + xar_escape_str(pat) + ")")
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "nil"):
            return ("(" + scrut + " === null)")
        elif al_equal(nm, "t"):
            return ("(" + scrut + " === true)")
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            return xar_js_pat_struct_in(nm, None, None, scrut, env, stbl, lang)
        else:
            return "true"
    elif (not pairp(pat)):
        return "true"
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        return ("(" + scrut + " === " + xar_render_quote(head(tail(pat)), lang) + ")")
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        return ("(" + scrut + " === " + xar_render_quote(pat, lang) + ")")
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return xar_js_pat_or_in(args, scrut, env, stbl, lang, None)
        elif al_equal(hn, "cons"):
            if al_num_eq(xar_proper_list_len(args), 2):
                return ("(isPair(" + scrut + ") && " + xar_js_pat_cond_in(head(args), ("head(" + scrut + ")"), env, stbl, lang) + " && " + xar_js_pat_cond_in(head(tail(args)), ("tail(" + scrut + ")"), env, stbl, lang) + ")")
            else:
                return "false"
        elif al_equal(hn, "list"):
            return xar_js_pat_list_in(args, scrut, env, stbl, lang)
        elif al_equal(hn, "vec"):
            return xar_js_pat_vec_in(args, 0, xar_proper_list_len(args), scrut, env, stbl, lang, None)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return xar_js_pat_struct_in(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl, lang)
        else:
            return "false"
    else:
        return "false"

# Convenience wrapper compiling a JS/TS pattern condition without an active module scope.
def xar_js_pat_cond(pat, scrut, stbl, lang):
    return xar_js_pat_cond_in(pat, scrut, None, stbl, lang)

# Combine sub-pattern tests of an `(or ...)` pattern into a `||` disjunction for `if`-chain lowering.
def xar_js_pat_or_in(pats, scrut, env, stbl, lang, acc):
    if (pats is None):
        if (acc is None):
            return "false"
        else:
            return ("(" + string_join(reverse(acc), " || ") + ")")
    else:
        return xar_js_pat_or_in(tail(pats), scrut, env, stbl, lang, cons(xar_js_pat_cond_in(head(pats), scrut, env, stbl, lang), acc))

# Compile a `(list ...)` pattern into nested `isPair`/`head`/`tail` checks terminated by `=== null`.
def xar_js_pat_list_in(pats, scrut, env, stbl, lang):
    if (pats is None):
        return ("(" + scrut + " === null)")
    else:
        return ("(isPair(" + scrut + ") && " + xar_js_pat_cond_in(head(pats), ("head(" + scrut + ")"), env, stbl, lang) + " && " + xar_js_pat_list_in(tail(pats), ("tail(" + scrut + ")"), env, stbl, lang) + ")")

# Compile a `(vec ...)` pattern into an `Array.isArray` + exact-length + per-index check conjunction.
def xar_js_pat_vec_in(pats, idx, n, scrut, env, stbl, lang, acc):
    if (pats is None):
        hdr = ("Array.isArray(" + scrut + ") && " + scrut + ".length === " + str(n))
        return ("(" + string_join(cons(hdr, reverse(acc)), " && ") + ")")
    else:
        return xar_js_pat_vec_in(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, lang, cons(xar_js_pat_cond_in(head(pats), (scrut + "[" + str(idx) + "]"), env, stbl, lang), acc))

# Build field-access sub-conditions for every non-trivial field pattern of a struct or ADT match in
# JS/TS.
def xar_js_pat_struct_fields_in(fields, args, scrut, env, stbl, lang, acc):
    if ((fields is None) or (args is None)):
        return reverse(acc)
    else:
        f = xar_sanitize_ident(str(head(fields)), lang, xar_stbl_kw(stbl, lang))
        sub = xar_js_pat_cond_in(head(args), (scrut + "." + f), env, stbl, lang)
        return xar_js_pat_struct_fields_in(tail(fields), tail(args), scrut, env, stbl, lang, (acc if al_equal(sub, "true") else cons(sub, acc)))

# Compile a struct or ADT variant test using the collision-free discriminant tag for ADTs or
# `isStruct(...)` for structs.
def xar_js_pat_struct_in(hn, fields, args, scrut, env, stbl, lang):
    adt_key, _bk, _m, tmod = xar_resolve_adt_var(hn, env, stbl)
    kw = xar_stbl_kw(stbl, lang)
    hdr = ((lambda tlow: (lambda dkey: (lambda dt: (lambda dtag: (lambda tag_s: ("(" + scrut + " !== null && typeof " + scrut + " === \"object\" && " + scrut + "." + dtag + " === " + xar_escape_str(tag_s) + ")"))(xar_lookup_pascal_in(hn, env, stbl, kw, lang)))(("tag" if (dt is None) else dt)))(stbl.get(("__adt_dtag_" + dkey))))((tlow if (tmod is None) else (tmod + "/" + tlow))))(stbl.get(adt_key)) if (not (adt_key is None)) else (lambda sname: ("isStruct(" + scrut + ", " + xar_escape_str(sname) + ")"))(xar_lookup_pascal_in(hn, env, stbl, kw, lang)))
    subs = xar_js_pat_struct_fields_in(fields, args, scrut, env, stbl, lang, None)
    if (subs is None):
        return hdr
    else:
        return ("(" + string_join(cons(hdr, subs), " && ") + ")")

# Dedicated Rust predicate renderer for non-ADT `if`-chain match fallback (never emits JS syntax!)
def xar_rust_and_parts(parts):
    if (parts is None):
        return "true"
    elif (tail(parts) is None):
        return head(parts)
    else:
        return ("(" + string_join(parts, " && ") + ")")

def xar_rust_keep_nontrivial(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xar_rust_keep_nontrivial(tail(xs), (acc if al_equal(head(xs), "true") else cons(head(xs), acc)))

def xar_rust_pat_cond_in(pat, scrut, env, stbl):
    if (pat is None):
        return (xar_wrap_recv(scrut) + ".is_none()")
    elif al_eq(pat, True):
        return ("(" + scrut + " == true)")
    elif (numberp(pat) or f64p(pat)):
        return ("(" + scrut + " == " + xar_num_lit(pat, "rust") + ")")
    elif stringp(pat):
        return ("(" + scrut + " == " + xar_escape_str(pat) + ")")
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "nil"):
            return (xar_wrap_recv(scrut) + ".is_none()")
        elif al_equal(nm, "t"):
            return ("(" + scrut + " == true)")
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            return xar_rust_pat_struct_in(nm, None, None, scrut, env, stbl)
        else:
            return "true"
    elif (not pairp(pat)):
        return "true"
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        return ("(" + scrut + " == " + xar_render_quote(head(tail(pat)), "rust") + ")")
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        return ("(" + scrut + " == " + xar_render_quote(pat, "rust") + ")")
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return xar_rust_pat_or_in(args, scrut, env, stbl, None)
        elif al_equal(hn, "cons"):
            if al_num_eq(xar_proper_list_len(args), 2):
                c0 = xar_rust_pat_cond_in(head(args), ("head(" + scrut + ")"), env, stbl)
                c1 = xar_rust_pat_cond_in(head(tail(args)), ("tail(" + scrut + ")"), env, stbl)
                ps = xar_rust_keep_nontrivial([("is_pair(" + scrut + ")"), c0, c1], None)
                return xar_rust_and_parts(ps)
            else:
                return "false"
        elif al_equal(hn, "list"):
            return xar_rust_pat_list_in(args, scrut, env, stbl)
        elif al_equal(hn, "vec"):
            return xar_rust_pat_vec_in(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return xar_rust_pat_struct_in(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        else:
            return "false"
    else:
        return "false"

def xar_rust_pat_or_in(pats, scrut, env, stbl, acc):
    if (pats is None):
        if (acc is None):
            return "false"
        else:
            return ("(" + string_join(reverse(acc), " || ") + ")")
    else:
        return xar_rust_pat_or_in(tail(pats), scrut, env, stbl, cons(xar_rust_pat_cond_in(head(pats), scrut, env, stbl), acc))

def xar_rust_pat_list_in(pats, scrut, env, stbl):
    if (pats is None):
        return (xar_wrap_recv(scrut) + ".is_none()")
    else:
        c0 = xar_rust_pat_cond_in(head(pats), ("head(" + scrut + ")"), env, stbl)
        c1 = xar_rust_pat_list_in(tail(pats), ("tail(" + scrut + ")"), env, stbl)
        ps = xar_rust_keep_nontrivial([("is_pair(" + scrut + ")"), c0, c1], None)
        return xar_rust_and_parts(ps)

def xar_rust_pat_vec_in(pats, idx, n, scrut, env, stbl, acc):
    if (pats is None):
        hdr = ("is_vec(" + scrut + ") && " + xar_wrap_recv(scrut) + ".len() == " + str(n))
        subs = xar_rust_keep_nontrivial(reverse(acc), None)
        return ("(" + string_join(cons(hdr, subs), " && ") + ")")
    else:
        return xar_rust_pat_vec_in(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_rust_pat_cond_in(head(pats), (scrut + "[" + str(idx) + "]"), env, stbl), acc))

def xar_rust_pat_struct_fields_in(fields, args, scrut, env, stbl, acc):
    if ((fields is None) or (args is None)):
        return reverse(acc)
    else:
        f = xar_sanitize_ident(str(head(fields)), "rust", xar_stbl_kw(stbl, "rust"))
        sub = xar_rust_pat_cond_in(head(args), (scrut + "." + f), env, stbl)
        return xar_rust_pat_struct_fields_in(tail(fields), tail(args), scrut, env, stbl, (acc if al_equal(sub, "true") else cons(sub, acc)))

def xar_rust_pat_struct_in(hn, fields, args, scrut, env, stbl):
    adt_key, _bk, _m, tmod = xar_resolve_adt_var(hn, env, stbl)
    kw = xar_stbl_kw(stbl, "rust")
    hdr = ((lambda enum_raw: (lambda enum_key: (lambda vname: (lambda ename: (("matches!(" + scrut + ", " + ename + "::" + vname + ")") if (fields is None) else ("matches!(" + scrut + ", " + ename + "::" + vname + "(..))")))(xar_lookup_pascal_in(enum_key, env, stbl, kw, "rust")))(xar_lookup_pascal_in(hn, env, stbl, kw, "rust")))((enum_raw if (tmod is None) else (tmod + "/" + enum_raw))))(stbl.get(adt_key)) if (not (adt_key is None)) else (lambda sname: ("is_struct(" + scrut + ", " + xar_escape_str(sname) + ")"))(xar_lookup_pascal_in(hn, env, stbl, kw, "rust")))
    subs = xar_rust_pat_struct_fields_in(fields, args, scrut, env, stbl, None)
    if (subs is None):
        return hdr
    else:
        return ("(" + string_join(cons(hdr, subs), " && ") + ")")

# Emit local variable binding statements (`nm = expr` / `const nm = expr` / `let nm = expr`) for a
# matched branch's extracted fields.
def xar_emit_pat_binds(bnds, lvl, env, lang, acc):
    if (bnds is None):
        return (env, bytes_concat(reverse(acc)))
    else:
        sym_2 = head(head(bnds))
        aexpr = tail(head(bnds))
        pad = xar_lang_indent(lang, lvl)
        nm, env2 = xar_env_alloc(sym_2, env, lang, True)
        line = ((pad + nm + " = " + aexpr + "\n") if al_equal(lang, "py") else ((pad + "const " + nm + " = " + aexpr + ";\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "let " + nm + " = " + aexpr + ";\n")))
        return xar_emit_pat_binds(tail(bnds), lvl, env2, lang, cons(line, acc))

# Pair bound guard parameter names with their scrutinee access expressions for inline guard
# evaluation.
def xar_collect_guard_bind_parts(bnds, env2, lang, acc_p, acc_a):
    if (bnds is None):
        return (reverse(acc_p), reverse(acc_a))
    else:
        b = head(bnds)
        nm = xar_env_lookup(head(b), env2, lang)
        ax = tail(b)
        return xar_collect_guard_bind_parts(tail(bnds), env2, lang, cons(nm, acc_p), cons(ax, acc_a))

# Render a `:when` guard expression, wrapping it in an immediately invoked lambda/closure when the
# guard references pattern binders.
def xar_render_guard_with_binds(guard, bnds, env2, stbl, lang):
    gstr = xar_render_cond(guard, env2, stbl, lang)
    if (bnds is None):
        return gstr
    else:
        pnames, accs = xar_collect_guard_bind_parts(bnds, env2, lang, None, None)
        if al_equal(lang, "py"):
            return ("(lambda " + string_join(pnames, ", ") + ": " + gstr + ")(" + string_join(accs, ", ") + ")")
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return ("((" + string_join(pnames, ", ") + ") => " + gstr + ")(" + string_join(accs, ", ") + ")")
        else:
            return ("(|" + string_join(pnames, ", ") + "| " + gstr + ")(" + string_join(accs, ", ") + ")")

def xar_if_pat_cond(pat, scrut, env, stbl, lang, is_wild):
    if al_truthy(is_wild):
        if al_equal(lang, "py"):
            return "True"
        else:
            return "true"
    elif al_equal(lang, "py"):
        return xar_pat_expr_cond_in(pat, scrut, env, stbl)
    elif al_equal(lang, "rust"):
        return xar_rust_pat_cond_in(pat, scrut, env, stbl)
    else:
        return xar_js_pat_cond_in(pat, scrut, env, stbl, lang)

def xar_render_if_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, lang, first, is_adt, prev_conds, acc):
    if (alts is None):
        return xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, first, is_adt, acc)
    else:
        pat = head(alts)
        is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
        cond_base = xar_if_pat_cond(pat, scrut, env, stbl, lang, is_wild)
        base_true = xar_str_eq2(cond_base, "True", "true")
        pad = xar_lang_indent(lang, lvl)
        bnds = (None if al_truthy(is_wild) else reverse(xar_pat_collect_binds_in(pat, scrut, env, stbl, lang, None)))
        env2, bnd_s = xar_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, lang, None)
        gstr = xar_render_guard_with_binds(guard, bnds, env2, stbl, lang)
        c1 = (gstr if al_truthy(base_true) else ((cond_base + " and " + gstr) if al_equal(lang, "py") else (cond_base + " && " + gstr)))
        cond_s = xar_prepend_prev_negs(prev_conds, c1, lang)
        bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, lang, None)
        hdr = ((pad + ("if " if al_truthy(first) else "elif ") + cond_s + ":\n") if al_equal(lang, "py") else ((pad + ("if " if al_truthy(first) else "} else if ") + cond_s + " {\n") if al_equal(lang, "rust") else (pad + ("if (" if al_truthy(first) else "} else if (") + cond_s + ") {\n")))
        return xar_render_if_match_or_guarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, lang, None, is_adt, cons(cond_base, prev_conds), cons(bstr, cons(bnd_s, cons(hdr, acc))))

# Lower a `match` into an `if`/`elif`/`else` (or `if`/`else if`/`else`) statement chain across Python
# fallback, JS/TS, and Rust fallback.
def xar_render_if_match_clauses(scrut, clauses, mode, lvl, env, stbl, lang, first, is_adt, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_lang_indent(lang, lvl)
            ret_nil = ((xar_emit_ret_str("None", mode, lvl, lang) if al_truthy(first) else (pad + "else:\n" + xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), lang))) if al_equal(lang, "py") else (((pad + "return null;\n") if al_truthy(first) else (pad + "} else {\n" + xar_lang_indent(lang, al_wrap((lvl + 1))) + "return null;\n" + pad + "}\n")) if al_truthy(xar_str_eq2(lang, "js", "ts")) else ((pad + "None\n") if al_truthy(first) else (pad + "} else {\n" + xar_lang_indent(lang, al_wrap((lvl + 1))) + "None\n" + pad + "}\n"))))
            return bytes_concat(reverse(cons(ret_nil, acc)))
        else:
            cls = (cons((xar_lang_indent(lang, lvl) + "}\n"), acc) if ((not al_truthy(first)) and (not al_equal(lang, "py"))) else acc)
            return bytes_concat(reverse(cls))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, first, is_adt, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            body = ([None] if (raw_body is None) else raw_body)
            if al_truthy(xar_pat_has_or_binds_in_p(pat, env, stbl)):
                alts = xar_pat_expand_ors_in(pat, env, stbl)
                if al_truthy(has_g):
                    return xar_render_if_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, lang, first, is_adt, None, acc)
                else:
                    return xar_render_if_match_clauses(scrut, xar_or_plain_clauses(alts, body, rem), mode, lvl, env, stbl, lang, first, is_adt, acc)
            else:
                is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
                cond_base = xar_if_pat_cond(pat, scrut, env, stbl, lang, is_wild)
                base_true = xar_str_eq2(cond_base, "True", "true")
                is_else = (base_true if (not al_truthy(has_g)) else None)
                pad = xar_lang_indent(lang, lvl)
                bnds = (None if al_truthy(is_wild) else reverse(xar_pat_collect_binds_in(pat, scrut, env, stbl, lang, None)))
                env2, bnd_s = xar_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, lang, None)
                gstr = (xar_render_guard_with_binds(guard, bnds, env2, stbl, lang) if al_truthy(has_g) else None)
                cond_s = (cond_base if (not al_truthy(has_g)) else (gstr if al_truthy(base_true) else ((cond_base + " and " + gstr) if al_equal(lang, "py") else (cond_base + " && " + gstr))))
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, lang, None)
                if al_equal(lang, "py"):
                    hdr = (None if (al_truthy(first) and al_truthy(is_else)) else ((pad + "if " + cond_s + ":\n") if al_truthy(first) else ((pad + "else:\n") if al_truthy(is_else) else (pad + "elif " + cond_s + ":\n"))))
                    if (hdr is None):
                        b0 = xar_render_stmts(body, mode, lvl, env2, stbl, lang, None)
                        _e, bs0 = xar_emit_pat_binds(bnds, lvl, env, lang, None)
                        return bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                    elif al_truthy(is_else):
                        return bytes_concat(reverse(cons(bstr, cons(bnd_s, cons(hdr, acc)))))
                    else:
                        return xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, None, is_adt, cons(bstr, cons(bnd_s, cons(hdr, acc))))
                elif (al_truthy(first) and al_truthy(is_else)):
                    _e, bs0 = xar_emit_pat_binds(bnds, lvl, env, lang, None)
                    b0 = xar_render_stmts(body, mode, lvl, env2, stbl, lang, None)
                    return bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                else:
                    hdr = ((pad + ("if " if al_equal(lang, "rust") else "if (") + cond_s + (" {\n" if al_equal(lang, "rust") else ") {\n")) if al_truthy(first) else ((pad + "} else {\n") if al_truthy(is_else) else (pad + ("} else if " if al_equal(lang, "rust") else "} else if (") + cond_s + (" {\n" if al_equal(lang, "rust") else ") {\n"))))
                    if al_truthy(is_else):
                        endb = (pad + "}\n")
                        return bytes_concat(reverse(cons(endb, cons(bstr, cons(bnd_s, cons(hdr, acc))))))
                    else:
                        return xar_render_if_match_clauses(scrut, rem, mode, lvl, env, stbl, lang, None, is_adt, cons(bstr, cons(bnd_s, cons(hdr, acc))))

# Rust native `match` pattern check & compiler
# Check whether a pattern can be lowered to a native Rust `match` arm (literals, wildcards, `or`,
# structs/ADT variants).
def xar_rust_pat_ok_in_p(pat, env, stbl, is_last):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or al_truthy(xar_finite_f64_p(pat)) or stringp(pat)):
        return True
    elif symbolp(pat):
        nm = str(pat)
        return (True if al_equal(nm, "_") else (True if al_equal(nm, "nil") else (True if al_equal(nm, "t") else al_or(xar_adt_zero_field_in_p(pat, env, stbl), lambda: is_last))))
    elif (not pairp(pat)):
        return None
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
        return None
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return (xar_rust_pats_ok_in_p(args, env, stbl, is_last) if al_truthy(xar_or_same_vars_in_p(args, env, stbl)) else None)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return (xar_rust_pats_ok_in_p(args, env, stbl, True) if al_num_eq(xar_proper_list_len(args), xar_proper_list_len(xar_stbl_get_fields_in(hn, env, stbl))) else None)
        else:
            return None
    else:
        return None

# Verify that every sub-pattern in a list is eligible for native Rust `match` compilation.
def xar_rust_pats_ok_in_p(ps, env, stbl, is_last):
    if (ps is None):
        return True
    elif al_truthy(xar_rust_pat_ok_in_p(head(ps), env, stbl, is_last)):
        return xar_rust_pats_ok_in_p(tail(ps), env, stbl, is_last)
    else:
        return None

# Determine whether all clauses of a `match` can use native Rust `match` syntax rather than an
# `if`/`else if` fallback.
def xar_rust_match_all_ok_in_p(clauses, env, stbl):
    if (clauses is None):
        return True
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return None
        else:
            pat, has_g, _g, _b = xar_split_match_clause(cl)
            if al_truthy(xar_rust_pat_ok_in_p(pat, env, stbl, (True if (rem is None) else has_g))):
                return xar_rust_match_all_ok_in_p(rem, env, stbl)
            else:
                return None

# Compile a pattern into native Rust `match` pattern syntax, qualifying ADT variants with
# `Enum::Variant`.
def xar_rust_compile_pat_in(pat, env, stbl, shared):
    if (pat is None):
        return ("None", env)
    elif al_eq(pat, True):
        return ("true", env)
    elif (numberp(pat) or f64p(pat)):
        return (xar_num_lit(pat, "rust"), env)
    elif stringp(pat):
        return (xar_escape_str(pat), env)
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "_"):
            return ("_", env)
        elif al_equal(nm, "nil"):
            return ("None", env)
        elif al_equal(nm, "t"):
            return ("true", env)
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            ak, _bk, _m, tmod = xar_resolve_adt_var(nm, env, stbl)
            kw = xar_stbl_kw(stbl, "rust")
            sname = xar_lookup_pascal_in(nm, env, stbl, kw, "rust")
            enum_raw = stbl.get(ak)
            enum_key = (enum_raw if (tmod is None) else (tmod + "/" + enum_raw))
            return ((xar_lookup_pascal_in(enum_key, env, stbl, kw, "rust") + "::" + sname), env)
        elif ((not (shared is None)) and (nm in shared)):
            return (shared.get(nm), env)
        else:
            vn, env2 = xar_env_alloc(pat, env, "rust", True)
            return (vn, env2)
    elif (pairp(pat) and symbolp(head(pat))):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            if (args is None):
                return ("_", env)
            else:
                p0, env1 = xar_rust_compile_pat_in(head(args), env, stbl, shared)
                v0 = xar_pat_bind_vars_in(head(args), env, stbl, {})
                or_sh = xar_shared_add_vars(map_keys(v0), xar_env_rmap(env1), ({} if (shared is None) else shared))
                ps, env2 = xar_rust_compile_pat_list_in(tail(args), env1, stbl, or_sh, [p0])
                return (string_join(ps, " | "), env2)
        else:
            ak, _bk, _m, tmod = xar_resolve_adt_var(hn, env, stbl)
            kw = xar_stbl_kw(stbl, "rust")
            sname = xar_lookup_pascal_in(hn, env, stbl, kw, "rust")
            ctor = ((lambda enum_raw: (lambda enum_key: (xar_lookup_pascal_in(enum_key, env, stbl, kw, "rust") + "::" + sname))((enum_raw if (tmod is None) else (tmod + "/" + enum_raw))))(stbl.get(ak)) if (not (ak is None)) else sname)
            ps, env2 = xar_rust_compile_pat_list_in(args, env, stbl, shared, None)
            if ((not (ak is None)) and (ps is None)):
                return (ctor, env2)
            else:
                return ((ctor + "(" + string_join(ps, ", ") + ")"), env2)
    else:
        return ("_", env)

# Compile a list of sub-patterns for Rust `match`, threading lexical variable allocations.
def xar_rust_compile_pat_list_in(pats, env, stbl, shared, acc):
    if (pats is None):
        return (reverse(acc), env)
    else:
        ps, env2 = xar_rust_compile_pat_in(head(pats), env, stbl, shared)
        return xar_rust_compile_pat_list_in(tail(pats), env2, stbl, shared, cons(ps, acc))

def xar_rust_compile_pat(pat, env, stbl):
    return xar_rust_compile_pat_in(pat, env, stbl, None)

# Emit Rust `match` arms with optional `if` guards and an exhaustive `_ => ...` fallback when the
# last arm is guarded.
def xar_render_rust_match_clauses(clauses, mode, lvl, env, stbl, is_adt, last_guarded, acc):
    if (clauses is None):
        acc2 = (cons((xar_indent(lvl) + "_ => " + ("{}\n" if al_equal(mode, "void") else "None\n")), acc) if al_truthy(last_guarded) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_rust_match_clauses(rem, mode, lvl, env, stbl, is_adt, last_guarded, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
            pstr, env2 = (("_", env) if al_truthy(is_wild) else xar_rust_compile_pat(pat, env, stbl))
            pad = xar_indent(lvl)
            gpart = ((" if " + xar_render_cond(guard, env2, stbl, "rust")) if al_truthy(has_g) else "")
            hdr = (pad + pstr + gpart + " => {\n")
            b1 = ([None] if (raw_body is None) else raw_body)
            bstr = xar_render_stmts(b1, mode, al_wrap((lvl + 1)), env2, stbl, "rust", None)
            endb = (pad + "}\n")
            return xar_render_rust_match_clauses(rem, mode, lvl, env, stbl, is_adt, has_g, cons(endb, cons(bstr, cons(hdr, acc))))

# Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
# return expression.
def xar_emit_ret_str(s, mode, lvl, lang):
    pad = xar_lang_indent(lang, lvl)
    if al_equal(mode, "void"):
        if al_equal(lang, "py"):
            return (pad + s + "\n")
        else:
            return (pad + s + ";\n")
    elif al_equal(mode, "result"):
        if al_equal(lang, "py"):
            return (pad + "result = " + s + "\n")
        else:
            return (pad + "let result = " + s + ";\n")
    elif al_equal(lang, "py"):
        return (pad + "return " + s + "\n")
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return (pad + "return " + s + ";\n")
    else:
        return (pad + s + "\n")

# Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
# string in brace languages).
def xar_emit_pass(mode, lvl, lang):
    pad = xar_lang_indent(lang, lvl)
    if (not al_equal(mode, "void")):
        return xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
    elif al_equal(lang, "py"):
        return (pad + "pass\n")
    else:
        return ""

# Unwrap an Alien function type `(fn (P...) R)` (ignoring `!` or `(struct ...)` wrappers) into
# `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
def xar_unwrap_fn_type(ty):
    if (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        if (al_equal(hn, "struct") and pairp(args) and (tail(args) is None)):
            return xar_unwrap_fn_type(head(args))
        elif (al_truthy(xar_str_eq2(hn, "fn", "function")) and pairp(args) and al_truthy(xar_proper_list_p(head(args))) and pairp(tail(args)) and (tail(tail(args)) is None)):
            return (True, head(args), head(tail(args)))
        else:
            return (None, None, None)
    else:
        return (None, None, None)

# Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`).
def xar_fmt_rust_closure_params(ps, ptys, acc):
    if (ps is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_fmt_rust_closure_params(tail(ps), tail(ptys), cons((head(ps) + ": " + head(ptys)), acc))

# Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
# and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
def xar_render_rust_typed_lambda(params, body, fn_ptys, fn_rty, env, stbl):
    ps, has_rest, env2 = xar_bind_params(params, env, stbl, "rust")
    kw = xar_env_kw(env)
    stbl_dyn = xar_stbl_rust_dyn(stbl, "rust")
    rptys = xar_render_type_list_in(fn_ptys, "rust", kw, env, stbl_dyn, None)
    if ((not al_truthy(has_rest)) and al_num_eq(xar_proper_list_len(ps), xar_proper_list_len(rptys))):
        r_is_fn, _rp, _rr = xar_unwrap_fn_type(fn_rty)
        pstr = xar_fmt_rust_closure_params(ps, rptys, None)
        rstr = ("" if al_truthy(r_is_fn) else (" -> " + xar_render_type_in(fn_rty, "rust", kw, env, stbl_dyn)))
        b1 = ([None] if (body is None) else body)
        bstr = xar_render_stmts(b1, "ret", 1, env2, stbl, "rust", None)
        return ("(|" + pstr + "|" + rstr + " {\n" + bstr + "})")
    else:
        return xar_render_lambda_expr(params, body, env, stbl, "rust")

# Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
# direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided.
def xar_render_let_rhs(rhs, has_ty, ty, env, stbl, lang):
    if (al_truthy(has_ty) and al_equal(lang, "rust") and pairp(rhs) and symbolp(head(rhs)) and al_equal(str(head(rhs)), "lambda") and pairp(tail(rhs))):
        is_fn, ptys, rty = xar_unwrap_fn_type(ty)
        if al_truthy(is_fn):
            return xar_render_rust_typed_lambda(head(tail(rhs)), tail(tail(rhs)), ptys, rty, env, stbl)
        else:
            return xar_render_expr(rhs, env, stbl, lang)
    else:
        return xar_render_expr(rhs, env, stbl, lang)

# Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
# types that `rustc` rejects with E0562 while preserving concrete and container types.
def xar_render_let_type(ty, lang, kw, env, stbl):
    ts = xar_render_type_in(ty, lang, kw, env, stbl)
    if (al_equal(lang, "rust") and (al_len(ts) >= 5) and al_equal(al_sub(ts, 0, 5), "impl ")):
        return None
    else:
        return ts

# Flatten `let` bindings into statements (parallel evaluation on outer-env!)
def xar_let_prep_loop(bnds, outer_env, env, stbl, lang, dedup, acc_bnds):
    if (bnds is None):
        return (reverse(acc_bnds), env)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        rstr = xar_render_let_rhs(rhs, has_ty, ty, outer_env, stbl, lang)
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, dedup)
        ty_s = (xar_render_let_type(ty, lang, xar_env_kw(env), outer_env, stbl) if al_truthy(has_ty) else None)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        return xar_let_prep_loop(tail(bnds), outer_env, env2, stbl, lang, dedup, cons([nm, rstr, ty_s, is_u], acc_bnds))

# Format a single local binding line with optional gradual type annotation and `!unique` trailing
# comment.
def xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang):
    tann = ("" if (ty_s is None) else (": " + ty_s))
    ucmt = (("  # !unique" if al_equal(lang, "py") else " // !unique") if al_truthy(is_u) else "")
    if al_equal(lang, "py"):
        return (pad + nm + tann + " = " + rstr + ucmt + "\n")
    elif al_equal(lang, "js"):
        return (pad + "const " + nm + " = " + rstr + ";" + ucmt + "\n")
    elif al_equal(lang, "ts"):
        return (pad + "const " + nm + tann + " = " + rstr + ";" + ucmt + "\n")
    else:
        return (pad + "let " + nm + tann + " = " + rstr + ";" + ucmt + "\n")

# Render a prepared list of parallel `let` bindings into indented target-language declaration
# statements.
def xar_emit_let_bnds(pbnds, lvl, lang, acc):
    if (pbnds is None):
        return bytes_concat(reverse(acc))
    else:
        b = head(pbnds)
        nm = al_at(b, 0)
        rstr = al_at(b, 1)
        ty_s = al_at(b, 2)
        is_u = al_vec_get_or(b, 3, None)
        pad = xar_lang_indent(lang, lvl)
        line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang)
        return xar_emit_let_bnds(tail(pbnds), lvl, lang, cons(line, acc))

# Flatten `let*` bindings sequentially (tail-recursive!)
def xar_letstar_emit_loop(bnds, lvl, env, stbl, lang, acc):
    if (bnds is None):
        return (env, bytes_concat(reverse(acc)))
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        rstr = xar_render_let_rhs(rhs, has_ty, ty, env, stbl, lang)
        ty_s = (xar_render_let_type(ty, lang, xar_env_kw(env), env, stbl) if al_truthy(has_ty) else None)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        pad = xar_lang_indent(lang, lvl)
        line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang)
        return xar_letstar_emit_loop(tail(bnds), lvl, env2, stbl, lang, cons(line, acc))

# Allocate fresh lexical binder names for each target variable of an `mv-let`/`bind` destructuring.
def xar_mvlet_bind_loop(vars, env, lang, acc):
    if (vars is None):
        return (reverse(acc), env)
    else:
        sym_2, _ht, _ty = xar_split_let_lhs(head(vars))
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        return xar_mvlet_bind_loop(tail(vars), env2, lang, cons(nm, acc))

# Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
# destructuring, or Rust tuple destructuring.
def xar_emit_mvlet(vars, prod, lvl, env, stbl, lang):
    pstr = xar_render_expr(prod, env, stbl, lang)
    pad = xar_lang_indent(lang, lvl)
    if ((vars is None) or (not al_truthy(xar_proper_list_p(vars)))):
        return (env, xar_emit_ret_str(pstr, "void", lvl, lang))
    else:
        nms, env2 = xar_mvlet_bind_loop(vars, env, lang, None)
        line = (((pad + head(nms) + " = " + pstr + "\n") if (tail(nms) is None) else (pad + string_join(nms, ", ") + " = " + pstr + "\n")) if al_equal(lang, "py") else ((pad + "const [" + string_join(nms, ", ") + "] = " + pstr + ";\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "let (" + string_join(nms, ", ") + ") = " + pstr + ";\n")))
        return (env2, line)

# If / Cond statement renderer (with elif / else if flattening!)
# Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
# if`/`else`) chains.
def xar_render_if_chain(tst, thn, els, mode, lvl, env, stbl, lang, is_first, acc):
    pad = xar_lang_indent(lang, lvl)
    cstr = xar_render_cond(tst, env, stbl, lang)
    hdr = ((pad + ("if " if al_truthy(is_first) else "elif ") + cstr + ":\n") if al_equal(lang, "py") else ((pad + ("if (" if al_truthy(is_first) else "} else if (") + cstr + ") {\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + ("if " if al_truthy(is_first) else "} else if ") + cstr + " {\n")))
    thn_s = xar_render_stmts([thn], mode, al_wrap((lvl + 1)), env, stbl, lang, None)
    acc1 = cons(thn_s, cons(hdr, acc))
    if (pairp(els) and symbolp(head(els)) and al_eq(head(els), sym("if")) and (xar_proper_list_len(tail(els)) >= 2)):
        ea = tail(els)
        et = head(ea)
        eth = head(tail(ea))
        eel = (head(tail(tail(ea))) if pairp(tail(tail(ea))) else None)
        return xar_render_if_chain(et, eth, eel, mode, lvl, env, stbl, lang, None, acc1)
    elif ((els is None) and al_equal(mode, "void")):
        if al_equal(lang, "py"):
            return bytes_concat(reverse(acc1))
        else:
            return bytes_concat(reverse(cons((pad + "}\n"), acc1)))
    else:
        ehdr = ((pad + "else:\n") if al_equal(lang, "py") else (pad + "} else {\n"))
        els_s = xar_render_stmts([els], mode, al_wrap((lvl + 1)), env, stbl, lang, None)
        acc2 = cons(els_s, cons(ehdr, acc1))
        if al_equal(lang, "py"):
            return bytes_concat(reverse(acc2))
        else:
            return bytes_concat(reverse(cons((pad + "}\n"), acc2)))

# Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
# the final `else` branch.
def xar_render_cond_chain(clauses, mode, lvl, env, stbl, lang, is_first, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_lang_indent(lang, lvl)
            ret_s = xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang)
            tail_2 = ((xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang) if al_truthy(is_first) else (pad + "else:\n" + ret_s)) if al_equal(lang, "py") else (xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang) if al_truthy(is_first) else (pad + "} else {\n" + ret_s + pad + "}\n")))
            return bytes_concat(reverse(cons(tail_2, acc)))
        elif (al_truthy(is_first) or al_equal(lang, "py")):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_lang_indent(lang, lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, is_first, acc)
        else:
            tst = head(cl)
            body = ([tst] if (tail(cl) is None) else tail(cl))
            is_else = (al_eq(tst, True) or (pairp(tst) and (al_eq(head(tst), sym("quote")) and al_eq(head(tail(tst)), True))))
            pad = xar_lang_indent(lang, lvl)
            if al_truthy(is_else):
                if al_truthy(is_first):
                    b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None)
                    return bytes_concat(reverse(cons(b0, acc)))
                else:
                    hdr = ((pad + "else:\n") if al_equal(lang, "py") else (pad + "} else {\n"))
                    bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                    acc2 = cons(bstr, cons(hdr, acc))
                    if al_equal(lang, "py"):
                        return bytes_concat(reverse(acc2))
                    else:
                        return bytes_concat(reverse(cons((pad + "}\n"), acc2)))
            else:
                cstr = xar_render_cond(tst, env, stbl, lang)
                hdr = ((pad + ("if " if al_truthy(is_first) else "elif ") + cstr + ":\n") if al_equal(lang, "py") else ((pad + ("if (" if al_truthy(is_first) else "} else if (") + cstr + ") {\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + ("if " if al_truthy(is_first) else "} else if ") + cstr + " {\n")))
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                return xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))

# `case` statement helpers
# Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
# expressible in Python/Rust native `match`.
def xar_py_lit_key_p(k):
    return (True if (k is None) else (True if al_eq(k, True) else (True if numberp(k) else al_or(xar_finite_f64_p(k), lambda: stringp(k)))))

# Check whether every key in a multi-key `case` clause is a native-matchable literal.
def xar_py_lit_keys_p(ks):
    if (ks is None):
        return True
    elif (pairp(ks) and al_truthy(xar_py_lit_key_p(head(ks)))):
        return xar_py_lit_keys_p(tail(ks))
    else:
        return None

# Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
# lists, default only in last position).
def xar_py_case_match_ok_p(clauses):
    if (clauses is None):
        return True
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return None
        else:
            kpat = head(cl)
            if al_truthy(xar_case_default_p(kpat)):
                return al_bool((tail(clauses) is None))
            elif (kpat is None):
                return None
            elif pairp(kpat):
                return ((xar_py_case_match_ok_p(tail(clauses)) if al_truthy(xar_py_lit_keys_p(kpat)) else None) if (not (kpat is None)) else None)
            else:
                return (xar_py_case_match_ok_p(tail(clauses)) if al_truthy(xar_py_lit_key_p(kpat)) else None)

# Render a single literal `case` key into a Python `match` pattern token.
def xar_py_lit_pat_str(k):
    if (k is None):
        return "None"
    elif al_eq(k, True):
        return "True"
    elif (numberp(k) or f64p(k)):
        return xar_num_lit(k, "py")
    elif stringp(k):
        return xar_escape_str(k)
    else:
        return "_"

# Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern.
def xar_py_lit_pat_list(ks, acc):
    if (ks is None):
        return string_join(reverse(acc), " | ")
    else:
        return xar_py_lit_pat_list(tail(ks), cons(xar_py_lit_pat_str(head(ks)), acc))

# Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
# default in value modes.
def xar_render_py_case_match(clauses, mode, lvl, env, stbl, has_else, acc):
    if (clauses is None):
        acc2 = (cons((xar_indent(lvl) + "case _:\n" + xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), "py")), acc) if ((not al_truthy(has_else)) and (not al_equal(mode, "void"))) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_py_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pstr = ("_" if al_truthy(is_else) else xar_py_lit_pat_list(xar_case_keys(kpat), None))
            hdr = (xar_indent(lvl) + "case " + pstr + ":\n")
            bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "py", None)
            return xar_render_py_case_match(rem, mode, lvl, env, stbl, (has_else if al_truthy(has_else) else is_else), cons(bstr, cons(hdr, acc)))

# Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
# a non-final default clause.
def xar_render_case_if(kvar, clauses, mode, lvl, env, stbl, lang, first, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_lang_indent(lang, lvl)
            if al_equal(lang, "py"):
                tail_2 = (xar_emit_ret_str("None", mode, lvl, lang) if al_truthy(first) else (pad + "else:\n" + xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), lang)))
                return bytes_concat(reverse(cons(tail_2, acc)))
            else:
                tail_2 = (xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang) if al_truthy(first) else (pad + "} else {\n" + xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang) + pad + "}\n"))
                return bytes_concat(reverse(cons(tail_2, acc)))
        elif (al_truthy(first) or al_equal(lang, "py")):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_lang_indent(lang, lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, first, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_lang_indent(lang, lvl)
            if al_truthy(is_else):
                if al_truthy(first):
                    b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None)
                    return bytes_concat(reverse(cons(b0, acc)))
                else:
                    hdr = ((pad + "else:\n") if al_equal(lang, "py") else (pad + "} else {\n"))
                    bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                    acc2 = cons(bstr, cons(hdr, acc))
                    if al_equal(lang, "py"):
                        return bytes_concat(reverse(acc2))
                    else:
                        return bytes_concat(reverse(cons((pad + "}\n"), acc2)))
            else:
                keys = xar_case_keys(kpat)
                eq_op = (" === " if al_truthy(xar_str_eq2(lang, "js", "ts")) else " == ")
                or_op = (" or " if al_equal(lang, "py") else " || ")
                cond_s = (xar_lit_false(lang) if (keys is None) else xar_case_if_cond(kvar, keys, eq_op, or_op, lang, None))
                hdr = ((pad + ("if " if al_truthy(first) else "elif ") + cond_s + ":\n") if al_equal(lang, "py") else ((pad + ("if (" if al_truthy(first) else "} else if (") + cond_s + ") {\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + ("if " if al_truthy(first) else "} else if ") + cond_s + " {\n")))
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                return xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))

# Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause.
def xar_case_if_cond(kvar, keys, eq_op, or_op, lang, acc):
    if (keys is None):
        return string_join(reverse(acc), or_op)
    else:
        chk = (("al_equal(" + kvar + ", " + xar_render_quote(head(keys), lang) + ")") if al_equal(lang, "py") else (kvar + eq_op + xar_render_quote(head(keys), lang)))
        return xar_case_if_cond(kvar, tail(keys), eq_op, or_op, lang, cons(chk, acc))

# Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch.
def xar_js_switch_labels(keys, pad, lang, acc):
    if (keys is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_js_switch_labels(tail(keys), pad, lang, cons((pad + "case " + xar_render_quote(head(keys), lang) + ":\n"), acc))

# Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
# match Alien's ordered dispatch.
def xar_render_js_switch(clauses, mode, lvl, env, stbl, lang, has_def, acc):
    if (clauses is None):
        acc2 = (cons((xar_lang_indent(lang, lvl) + "default: {\n" + xar_lang_indent(lang, al_wrap((lvl + 1))) + "return null;\n" + xar_lang_indent(lang, lvl) + "}\n"), acc) if ((not al_truthy(has_def)) and al_equal(mode, "ret")) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_lang_indent(lang, lvl)
            keys = (None if al_truthy(is_else) else xar_case_keys(kpat))
            if ((not al_truthy(is_else)) and (keys is None)):
                return xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
            elif (al_truthy(is_else) and al_truthy(has_def)):
                return xar_render_js_switch(None, mode, lvl, env, stbl, lang, has_def, acc)
            else:
                lbls = ((pad + "default:\n") if al_truthy(is_else) else xar_js_switch_labels(keys, pad, lang, None))
                open = (pad + "{\n")
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                brk = ((xar_lang_indent(lang, al_wrap((lvl + 1))) + "break;\n") if (al_equal(mode, "void") and (not al_truthy(is_else))) else "")
                cls = (pad + "}\n")
                return xar_render_js_switch((None if al_truthy(is_else) else rem), mode, lvl, env, stbl, lang, (has_def if al_truthy(has_def) else is_else), cons(cls, cons(brk, cons(bstr, cons(open, cons(lbls, acc))))))

# Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
# so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
def xar_py_case_no_num_key_p(k):
    return (al_bool((k is None)) or (al_eq(k, True) or stringp(k)))

def xar_py_case_no_num_keys_p(ks):
    if (ks is None):
        return True
    elif (pairp(ks) and al_truthy(xar_py_case_no_num_key_p(head(ks)))):
        return xar_py_case_no_num_keys_p(tail(ks))
    else:
        return None

def xar_py_case_match_safe_p(clauses):
    if (clauses is None):
        return True
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return None
        else:
            kpat = head(cl)
            if al_truthy(xar_case_default_p(kpat)):
                return al_bool((tail(clauses) is None))
            elif (kpat is None):
                return None
            elif pairp(kpat):
                return (xar_py_case_match_safe_p(tail(clauses)) if al_truthy(xar_py_case_no_num_keys_p(kpat)) else None)
            else:
                return (xar_py_case_match_safe_p(tail(clauses)) if al_truthy(xar_py_case_no_num_key_p(kpat)) else None)

# Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
# `if`/`elif` fallback.
def xar_render_case_stmt(key, clauses, mode, lvl, env, stbl, lang):
    kstr = xar_render_expr(key, env, stbl, lang)
    pad = xar_lang_indent(lang, lvl)
    if al_equal(lang, "py"):
        if al_truthy(xar_py_case_match_safe_p(clauses)):
            return (pad + "match " + kstr + ":\n" + xar_render_py_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None))
        else:
            kv, env2 = xar_env_alloc(sym("__xar_case_k"), env, "py", True)
            return (pad + kv + " = " + kstr + "\n" + xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "py", True, None))
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return (pad + "switch (" + kstr + ") {\n" + xar_render_js_switch(clauses, mode, al_wrap((lvl + 1)), env, stbl, lang, None, None) + pad + "}\n")
    else:
        if al_truthy(xar_py_case_match_ok_p(clauses)):
            return (pad + "match " + kstr + " {\n" + xar_render_rust_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None) + pad + "}\n")
        else:
            kv, env2 = xar_env_alloc(sym("__xar_case_k"), env, "rust", True)
            return (pad + "let " + kv + " = " + kstr + ";\n" + xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "rust", True, None))

# Render a single literal `case` key into a Rust `match` pattern token.
def xar_rust_lit_pat_str(k):
    if (k is None):
        return "None"
    elif al_eq(k, True):
        return "true"
    elif (numberp(k) or f64p(k)):
        return xar_num_lit(k, "rust")
    elif stringp(k):
        return xar_escape_str(k)
    else:
        return "_"

# Join multiple literal `case` keys into a Rust `k1 | k2` pattern.
def xar_rust_lit_pat_list(ks, acc):
    if (ks is None):
        return string_join(reverse(acc), " | ")
    else:
        return xar_rust_lit_pat_list(tail(ks), cons(xar_rust_lit_pat_str(head(ks)), acc))

# Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
# default clause exists.
def xar_render_rust_case_match(clauses, mode, lvl, env, stbl, has_else, acc):
    if (clauses is None):
        acc2 = (cons((xar_indent(lvl) + "_ => " + ("None,\n" if al_equal(mode, "ret") else "{},\n")), acc) if (not al_truthy(has_else)) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_rust_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pstr = ("_" if al_truthy(is_else) else xar_rust_lit_pat_list(xar_case_keys(kpat), None))
            pad = xar_indent(lvl)
            hdr = (pad + pstr + " => {\n")
            bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "rust", None)
            cls = (pad + "}\n")
            return xar_render_rust_case_match(rem, mode, lvl, env, stbl, (has_else if al_truthy(has_else) else is_else), cons(cls, cons(bstr, cons(hdr, acc))))

# Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
# `if`-chain per target.
def xar_render_match_clauses_on_var(mv, clauses, mode, lvl, env2, stbl, lang, is_adt):
    if al_equal(lang, "py"):
        if al_truthy(xar_py_match_all_ok_in_p(clauses, env2, stbl)):
            return (xar_lang_indent(lang, lvl) + "match " + mv + ":\n" + xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None))
        else:
            return xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", True, is_adt, None)
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, True, is_adt, None)
    elif al_truthy(xar_rust_match_all_ok_in_p(clauses, env2, stbl)):
        return (xar_lang_indent(lang, lvl) + "match " + mv + " {\n" + xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None, None) + xar_lang_indent(lang, lvl) + "}\n")
    else:
        return xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "rust", True, is_adt, None)

# Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
# JS/TS/fallback `if`-chain.
def xar_render_match_stmt(scrut, clauses, mode, lvl, env, stbl, lang):
    sstr = xar_render_expr(scrut, env, stbl, lang)
    pad = xar_lang_indent(lang, lvl)
    is_adt = xar_match_adt_in_p(clauses, env, stbl)
    if al_equal(lang, "py"):
        if al_truthy(xar_py_match_all_ok_in_p(clauses, env, stbl)):
            return (pad + "match " + sstr + ":\n" + xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl, is_adt, None))
        else:
            mv, env2 = xar_env_alloc(sym("__xar_m"), env, "py", True)
            return (pad + mv + " = " + sstr + "\n" + xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", True, is_adt, None))
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        mv, env2 = xar_env_alloc(sym("__xar_m"), env, lang, True)
        return (pad + "const " + mv + " = " + sstr + ";\n" + xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, True, is_adt, None))
    elif al_truthy(xar_rust_match_all_ok_in_p(clauses, env, stbl)):
        return (pad + "match " + sstr + " {\n" + xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl, is_adt, None, None) + pad + "}\n")
    else:
        mv, env2 = xar_env_alloc(sym("__xar_m"), env, "rust", True)
        return (pad + "let " + mv + " = " + sstr + ";\n" + xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "rust", True, is_adt, None))

# Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
# `:after` timeout handling.
def xar_render_recv_match_stmt(clauses, mode, lvl, env, stbl, lang):
    pcls, has_after, to_e, abody = xar_split_recv_clauses(clauses, None)
    pad = xar_lang_indent(lang, lvl)
    is_adt = xar_match_adt_in_p(pcls, env, stbl)
    if (not al_truthy(has_after)):
        mv, env2 = xar_env_alloc(sym("__xar_msg"), env, lang, True)
        if al_equal(lang, "py"):
            return (pad + mv + " = recv()  # recv-match\n" + (xar_emit_pass(mode, lvl, lang) if (pcls is None) else xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)))
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return (pad + "const " + mv + " = recv(); // recv-match\n" + (xar_emit_pass(mode, lvl, lang) if (pcls is None) else xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)))
        else:
            return (pad + "let " + mv + " = recv(); // recv-match\n" + (xar_emit_pass(mode, lvl, lang) if (pcls is None) else xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)))
    else:
        msgv, env1 = xar_env_alloc(sym("__xar_msg"), env, lang, True)
        mv, env2 = xar_env_alloc(sym("__xar_m"), env1, lang, True)
        tstr = xar_render_expr(to_e, env, stbl, lang)
        pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)))
        astr = xar_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, lang, None)
        mstr = (xar_emit_pass(mode, al_wrap((lvl + 1)), lang) if (pcls is None) else xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, lang, is_adt))
        if al_equal(lang, "py"):
            return (pad + msgv + " = recv_timeout(" + tstr + ")  # recv-match\n" + pad + "if " + msgv + " is None:\n" + astr + pad + "else:\n" + ("" if (pcls is None) else (pad1 + mv + " = " + msgv + "[1]\n")) + mstr)
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return (pad + "const " + msgv + " = recvTimeout(" + tstr + "); // recv-match\n" + pad + "if (" + msgv + " === null) {\n" + astr + pad + "} else {\n" + ("" if (pcls is None) else (pad1 + "const " + mv + " = " + msgv + "[1];\n")) + mstr + pad + "}\n")
        else:
            astr2 = xar_render_stmts(abody, mode, al_wrap((lvl + 2)), env1, stbl, "rust", None)
            mstr2 = (xar_emit_pass(mode, al_wrap((lvl + 2)), lang) if (pcls is None) else xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 2)), env2, stbl, "rust", is_adt))
            pad2 = xar_lang_indent(lang, al_wrap((lvl + 2)))
            return (pad + "let " + msgv + " = recv_timeout(" + tstr + "); // recv-match\n" + pad + "match " + msgv + " {\n" + pad1 + "None => {\n" + astr2 + pad1 + "}\n" + pad1 + "Some(" + mv + ") => {\n" + (pad2 if (pcls is None) else "") + mstr2 + pad1 + "}\n" + pad + "}\n")

# Tail-recursive statement sequence renderer!
# Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
def xar_render_stmts(stmts, mode, lvl, env, stbl, lang, acc):
    if (stmts is None):
        return bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
    else:
        cur = head(stmts)
        rem = tail(stmts)
        if pairp(rem):
            s1 = xar_render_stmts([cur], "void", lvl, env, stbl, lang, None)
            return xar_render_stmts(rem, mode, lvl, env, stbl, lang, cons(s1, acc))
        elif (pairp(cur) and symbolp(head(cur))):
            hn = str(head(cur))
            args = tail(cur)
            if al_equal(hn, "progn"):
                if (args is None):
                    return bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                else:
                    return xar_render_stmts(args, mode, lvl, env, stbl, lang, acc)
            elif al_equal(hn, "with-arena"):
                pad = xar_lang_indent(lang, lvl)
                cbody = ([None] if (args is None) else args)
                if al_equal(lang, "py"):
                    return bytes_concat(reverse(cons((pad + "# with-arena\n" + xar_render_stmts(cbody, mode, lvl, env, stbl, "py", None)), acc)))
                elif (al_truthy(xar_str_eq2(lang, "js", "ts")) and (not al_equal(mode, "result"))):
                    pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)))
                    bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                    return bytes_concat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)))
                elif al_equal(lang, "rust"):
                    pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)))
                    bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, "rust", None)
                    return bytes_concat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)))
                else:
                    return bytes_concat(reverse(cons((pad + "// with-arena\n" + xar_render_stmts(cbody, mode, lvl, env, stbl, lang, None)), acc)))
            elif (al_truthy(xar_str_eq2(hn, "let", "par-let")) and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                is_par = al_equal(hn, "par-let")
                pad = xar_lang_indent(lang, lvl)
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                else:
                    dedup = True
                    pbnds, env2 = xar_let_prep_loop(bnds, env, env, stbl, lang, dedup, None)
                    cmt = ((pad + ("# par-let\n" if al_equal(lang, "py") else "// par-let\n")) if al_truthy(is_par) else "")
                    bstr = (cmt + xar_emit_let_bnds(pbnds, lvl, lang, None))
                    return xar_render_stmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc))
            elif (al_equal(hn, "let*") and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                else:
                    env2, bstr = xar_letstar_emit_loop(bnds, lvl, env, stbl, lang, None)
                    return xar_render_stmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc))
            elif (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) and pairp(args) and pairp(tail(args))):
                vars = head(args)
                prod = head(tail(args))
                body = ([None] if (tail(tail(args)) is None) else tail(tail(args)))
                env2, bstr = xar_emit_mvlet(vars, prod, lvl, env, stbl, lang)
                return xar_render_stmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc))
            elif al_equal(hn, "if"):
                n = xar_proper_list_len(args)
                if (n < 2):
                    return bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                else:
                    tst = head(args)
                    thn = head(tail(args))
                    els = (head(tail(tail(args))) if (n >= 3) else None)
                    s = xar_render_if_chain(tst, thn, els, mode, lvl, env, stbl, lang, True, None)
                    return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "cond"):
                s = xar_render_cond_chain(args, mode, lvl, env, stbl, lang, True, None)
                return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "->>"):
                return xar_render_stmts([xar_desugar_thread(args, env)], mode, lvl, env, stbl, lang, acc)
            elif (al_equal(hn, "case") and pairp(args)):
                s = xar_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, lang)
                return bytes_concat(reverse(cons(s, acc)))
            elif (al_equal(hn, "match") and pairp(args)):
                s = xar_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, lang)
                return bytes_concat(reverse(cons(s, acc)))
            elif (al_equal(hn, "recv-match") and pairp(args)):
                s = xar_render_recv_match_stmt(args, mode, lvl, env, stbl, lang)
                return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "error"):
                pad = xar_lang_indent(lang, lvl)
                vals = xar_render_expr_list(args, env, stbl, lang, None)
                arg_s = ("\"error\"" if (vals is None) else string_join(vals, ", "))
                line = ((pad + "raise RuntimeError(" + arg_s + ")\n") if al_equal(lang, "py") else ((pad + "throw new Error(" + arg_s + ");\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "panic!(\"{}\", " + al_list_head_or(vals, "\"error\"") + ");\n")))
                return bytes_concat(reverse(cons(line, acc)))
            elif al_equal(hn, "catch-return"):
                pad = xar_lang_indent(lang, lvl)
                cbody = ([None] if (args is None) else args)
                bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                s = ((pad + "try:\n" + bstr + pad + "except ReturnVal as _rv:\n" + xar_indent(al_wrap((lvl + 1))) + ("return _rv.value\n" if al_equal(mode, "ret") else ("result = _rv.value\n" if al_equal(mode, "result") else "_rv.value\n"))) if al_equal(lang, "py") else ((pad + "try {\n" + bstr + pad + "} catch (_rv) {\n" + xar_indent2(al_wrap((lvl + 1))) + ("return _rv;\n" if al_equal(mode, "ret") else "void _rv;\n") + pad + "}\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "catch_return(|| {\n" + bstr + pad + "})\n")))
                return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "return-val"):
                pad = xar_lang_indent(lang, lvl)
                vstr = (xar_lit_nil(lang) if (args is None) else xar_render_expr(head(args), env, stbl, lang))
                line = ((pad + "raise ReturnVal(" + vstr + ")\n") if al_equal(lang, "py") else ((pad + "throw " + vstr + ";\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "return " + vstr + ";\n")))
                return bytes_concat(reverse(cons(line, acc)))
            elif al_equal(hn, "values"):
                vals = xar_render_expr_list(args, env, stbl, lang, None)
                vstr = (("[" + string_join(vals, ", ") + "]") if al_truthy(xar_str_eq2(lang, "js", "ts")) else ("()" if al_num_eq(xar_proper_list_len(vals), 0) else (head(vals) if al_num_eq(xar_proper_list_len(vals), 1) else ("(" + string_join(vals, ", ") + ")"))))
                return bytes_concat(reverse(cons(xar_emit_ret_str(vstr, mode, lvl, lang), acc)))
            else:
                estr = xar_render_expr(cur, env, stbl, lang)
                return bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))
        else:
            estr = xar_render_expr(cur, env, stbl, lang)
            return bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))

# Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted variadic
# flags, parameter refinement predicates, and `!unique` notes.
def xar_bind_typed_params_rest(ps, env, stbl, lang, acc_n, acc_t, acc_p, acc_u):
    kw = xar_env_kw(env)
    if (ps is None):
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif (pairp(ps) and symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        if pairp(tail(ps)):
            sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(tail(ps)))
            nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
            stbl_r = (xar_stbl_rust_dyn(stbl, lang) if al_equal(lang, "rust") else stbl)
            tys = (xar_render_type_in(ty, lang, kw, env, stbl_r) if al_truthy(has_ty) else None)
            nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
            nacc_u = (cons((nm + ": " + str(ty)), acc_u) if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty))) else acc_u)
            return (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), True, reverse(nacc_p), reverse(nacc_u), env2)
        else:
            return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif pairp(ps):
        sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(ps))
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        tys = (xar_render_type_in(ty, lang, kw, env, stbl) if al_truthy(has_ty) else None)
        nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
        nacc_u = (cons((nm + ": " + str(ty)), acc_u) if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty))) else acc_u)
        return xar_bind_typed_params_rest(tail(ps), env2, stbl, lang, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    elif symbolp(ps):
        nm, env2 = xar_env_alloc_wild(ps, env, lang, True)
        return (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), True, reverse(acc_p), reverse(acc_u), env2)
    else:
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)

# Bind function parameters in lexical scope while collecting rendered types, parameter refinement
# predicates, and `!unique` notes (discarding the variadic rest flag).
def xar_bind_typed_params_ex(ps, env, stbl, lang, acc_n, acc_t, acc_p, acc_u):
    nms, tys, _hr, preqs, uniqs, env2 = xar_bind_typed_params_rest(ps, env, stbl, lang, acc_n, acc_t, acc_p, acc_u)
    return (nms, tys, preqs, uniqs, env2)

# Bind function parameters and return `(values param-names param-types has-rest new-env)` without
# refinement or uniqueness lists.
def xar_bind_typed_params_loop(ps, env, stbl, lang, acc_n, acc_t):
    nms, tys, has_rest, _ps, _us, env2 = xar_bind_typed_params_rest(ps, env, stbl, lang, acc_n, acc_t, None, None)
    return (nms, tys, has_rest, env2)

# Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
# untyped lambdas).
def xar_bind_params(ps, env, stbl, lang):
    nms, _tys, has_rest, env2 = xar_bind_typed_params_loop(ps, env, stbl, lang, None, None)
    return (nms, has_rest, env2)

# Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
# annotated.
def xar_fmt_py_params_ex(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        pfx = ("*" if (al_truthy(has_rest) and (tail(pnames) is None)) else "")
        entry = ((pfx + nm) if (ty is None) else (pfx + nm + ": " + ty))
        return xar_fmt_py_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))

# Format Python function parameters without a variadic rest parameter.
def xar_fmt_py_params(pnames, ptypes, acc):
    return xar_fmt_py_params_ex(pnames, ptypes, None, acc)

# Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter.
def xar_fmt_js_params(pnames, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        entry = (("..." + nm) if (al_truthy(has_rest) and (tail(pnames) is None)) else nm)
        return xar_fmt_js_params(tail(pnames), has_rest, cons(entry, acc))

# Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
# and defaulting untyped params to `unknown`.
def xar_fmt_ts_params_ex(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        et = ("unknown" if (ty is None) else ty)
        is_rest = (al_bool((tail(pnames) is None)) if al_truthy(has_rest) else None)
        entry = ((lambda arr: ("..." + nm + ": " + arr))((("readonly (" + et + ")[]") if (al_truthy(xar_str_contains_p(et, "=>")) or ((al_len(et) >= 9) and al_equal(al_sub(et, 0, 9), "readonly "))) else ("readonly " + et + "[]"))) if al_truthy(is_rest) else (nm + ": " + et))
        return xar_fmt_ts_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))

# Format TypeScript function parameters, defaulting untyped parameters to `unknown`.
def xar_fmt_ts_params(pnames, ptypes, acc):
    return xar_fmt_ts_params_ex(pnames, ptypes, None, acc)

# Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
# parameters to `Val`.
def xar_fmt_rust_params_ex(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        is_rest = (al_bool((tail(pnames) is None)) if al_truthy(has_rest) else None)
        rt = ("Val" if (ty is None) else (("Vec<" + ty + ">") if al_truthy(is_rest) else ty))
        return xar_fmt_rust_params_ex(tail(pnames), tail(ptypes), has_rest, cons((nm + ": " + rt), acc))

# Format Rust function parameters, defaulting untyped parameters to `Val`.
def xar_fmt_rust_params(pnames, ptypes, acc):
    return xar_fmt_rust_params_ex(pnames, ptypes, None, acc)

# Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
# reference the captured return value.
def xar_make_ens_env(env, lang):
    rmap = xar_env_rmap(env)
    used = xar_env_used(env)
    kw = xar_env_kw(env)
    return [map_put(rmap, "result", "result"), map_put(used, "result", True), kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]

# Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
# `__uq_`).
def xar_ctx_add_kv_loop(m, pfx, ks, acc):
    if (ks is None):
        return acc
    else:
        return xar_ctx_add_kv_loop(m, pfx, tail(ks), map_put(acc, (pfx + head(ks)), m.get(head(ks))))

# Project the module, alias, and unqualified-import fields of a render environment into the flat map
# format expected by type-context lookups.
def xar_env_to_mod_ctx(env):
    if (env is None):
        return {}
    else:
        cm = xar_env_curmod(env)
        al = xar_env_aliases(env)
        uq = xar_env_unqual(env)
        c0 = ({} if (cm is None) else map_put({}, "__curmod", cm))
        c1 = (c0 if (al is None) else xar_ctx_add_kv_loop(al, "__al_", map_keys(al), c0))
        if (uq is None):
            return c1
        else:
            return xar_ctx_add_kv_loop(uq, "__uq_", map_keys(uq), c1)

# Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
# map.
def xar_env_add_only(uq, tm, xs):
    if (xs is None):
        return uq
    elif pairp(xs):
        return xar_env_add_only((map_put(uq, string_downcase(str(head(xs))), tm) if symbolp(head(xs)) else uq), tm, tail(xs))
    else:
        return uq

# Tail-recursively map a list of lowercased member names to their defining inline module.
def xar_env_add_keys(uq, tm, ks):
    if (ks is None):
        return uq
    else:
        return xar_env_add_keys(map_put(uq, head(ks), tm), tm, tail(ks))

# Reserve sanitized imported identifier names in the `used` set so local variables do not collide
# with imported symbols.
def xar_add_used_idents(ks, lang, kw, used):
    if (ks is None):
        return used
    else:
        return xar_add_used_idents(tail(ks), lang, kw, map_put(used, xar_sanitize_ident(head(ks), lang, kw), True))

# Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
# imports, and reserved `used` names.
def xar_env_apply_import(env, f, stbl, lang):
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return env
    else:
        tm = string_downcase(str(head(tail(f))))
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
        apfx = (string_downcase(str(alias)) if al_truthy(has_al) else tm)
        al0 = xar_env_aliases(env)
        al1 = map_put(({} if (al0 is None) else al0), apfx, tm)
        uq0 = (lambda m: ({} if (m is None) else m))(xar_env_unqual(env))
        uq1 = (xar_env_add_only(uq0, tm, onlys) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else (uq0 if al_truthy(has_al) else (lambda exp_all: (lambda exps: (xar_env_add_keys(uq0, tm, map_keys(exps)) if ((not al_truthy(exp_all)) and (not (exps is None))) else (lambda defs: (uq0 if (defs is None) else xar_env_add_keys(uq0, tm, map_keys(defs))))((None if (stbl is None) else stbl.get(("__mod_defs_" + tm))))))((None if (stbl is None) else stbl.get(("__mod_exps_" + tm)))))((None if (stbl is None) else stbl.get(("__mod_exp_all_" + tm))))))
        kw = xar_env_kw(env)
        u1 = xar_add_used_idents(map_keys(uq1), lang, kw, xar_env_used(env))
        u2 = map_put(u1, xar_sanitize_ident(apfx, lang, kw), True)
        return xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)

# Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
# `debug_assert!` statements.
def xar_render_contract_asserts(exprs, kind, env, stbl, lang, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_render_cond(head(exprs), env, stbl, lang)
        line = (("    assert " + es + ", \"" + kind + "\"\n") if al_equal(lang, "py") else ("    debug_assert!(" + es + ");\n"))
        return xar_render_contract_asserts(tail(exprs), kind, env, stbl, lang, cons(line, acc))

# Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS.
def xar_jsdoc_contract_tags(exprs, tag, env, stbl, lang, acc):
    if (exprs is None):
        return reverse(acc)
    else:
        es = xar_sanitize_comment(xar_render_cond(head(exprs), env, stbl, lang), True)
        return xar_jsdoc_contract_tags(tail(exprs), tag, env, stbl, lang, cons(("@" + tag + " " + es), acc))

# Assemble a single-line JSDoc `/** ... */` block combining `@param`, `@returns`, `@caps`, `@unique`,
# and contract tags.
def xar_js_jsdoc_tags(pnames, ptypes, has_ret, ret_ty, extra_tags, acc):
    if (pnames is None):
        acc1 = xar_rev_append(extra_tags, acc)
        acc2 = (cons(("@returns {" + ret_ty + "}"), acc1) if al_truthy(has_ret) else acc1)
        if (acc2 is None):
            return ""
        else:
            return ("/** " + xar_sanitize_comment(string_join(reverse(acc2), " "), True) + " */\n")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        return xar_js_jsdoc_tags(tail(pnames), tail(ptypes), has_ret, ret_ty, extra_tags, (acc if (ty is None) else cons(("@param {" + ty + "} " + nm), acc)))

# Render `(decreases ...)` termination measures as indented comments at the top of a function body.
def xar_render_decreases_comments(decs, env, stbl, lang, acc):
    if (decs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_sanitize_comment(xar_render_expr(head(decs), env, stbl, lang), None)
        pad = xar_lang_indent(lang, 1)
        cmt = ("# decreases: " if al_equal(lang, "py") else "// decreases: ")
        line = (pad + cmt + es + "\n")
        return xar_render_decreases_comments(tail(decs), env, stbl, lang, cons(line, acc))

# Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
# Python and Rust.
def xar_render_cap_comment(cap_s, lang):
    if ((cap_s is None) or al_num_eq(al_len(cap_s), 0)):
        return ""
    else:
        cmt = ("# " if al_equal(lang, "py") else "// ")
        clean = xar_sanitize_comment(cap_s, None)
        return (cmt + "!caps: " + clean + "\n")

# Render `!unique` ownership annotations on parameters and return types as a preceding header comment
# for Python and Rust.
def xar_render_uniq_comment(uniq_notes, lang):
    if (uniq_notes is None):
        return ""
    else:
        cmt = ("# " if al_equal(lang, "py") else "// ")
        return (cmt + "!unique: " + xar_sanitize_comment(string_join(uniq_notes, ", "), None) + "\n")

# Allocate function parameters cleanly without colliding with top-level `used` names, then merge
# top-level `used` back for the body.
def xar_bind_defun_params_keep_used(params, env0, stbl, lang):
    top_used = xar_env_used(env0)
    param_env0 = xar_env_with_used(env0, {})
    pnames, ptypes, has_rest, param_reqs, uniq_ps, env1_raw = xar_bind_typed_params_rest(params, param_env0, stbl, lang, None, None, None, None)
    env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(pnames, top_used))
    return (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1)

# Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
# gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
def xar_render_defun_env_ex(form, is_local, is_macro, env0, stbl, lang):
    _fn_sym, fn_raw, tparams = xar_split_fn_hdr(head(tail(form)))
    params = head(tail(tail(form)))
    rest = tail(tail(tail(form)))
    kw = xar_env_kw(env0)
    cm = xar_env_curmod(env0)
    base_fn = xar_sanitize_ident(fn_raw, lang, kw)
    fn_name = (xar_fix_ident_head((xar_mod_flat_pfx(cm, lang, kw) + "__" + base_fn), kw) if ((not (cm is None)) and al_truthy(xar_str_eq2(lang, "py", "js"))) else base_fn)
    mod_ctx = xar_env_to_mod_ctx(env0)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    tgen_py = ("" if (tvars is None) else ("[" + string_join(tvars, ", ") + "]"))
    tgen_br = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    tmpl_acc = (None if (tvars is None) else [("@template " + string_join(tvars, ", "))])
    has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body = xar_split_defun_parts_ex(rest)
    ret_ty_expr, has_rpred, rpred = (xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx) if al_truthy(has_ret) else (None, None, None))
    pnames, ptypes, has_rest, param_reqs, uniq_ps, env1 = xar_bind_defun_params_keep_used(params, env0, stbl_tp, lang)
    reqs = xar_append_fast(param_reqs, reqs0)
    ens = (cons(rpred, ens0) if al_truthy(has_rpred) else ens0)
    ret_ty = (xar_render_type_in(ret_ty_expr, lang, kw, env1, stbl_tp) if al_truthy(has_ret) else None)
    uniq_all = (xar_append_fast(uniq_ps, [("-> " + str(ret_ty_expr))]) if (al_truthy(has_ret) and al_truthy(xar_ty_is_unique_p(ret_ty_expr))) else uniq_ps)
    cap_s = (xar_fmt_cap_spec(cap_spec) if al_truthy(has_cap) else None)
    cap_tag = (None if (cap_s is None) else [("@caps " + xar_sanitize_comment(cap_s, True))])
    uniq_tag = (None if (uniq_all is None) else [("@unique " + xar_sanitize_comment(string_join(uniq_all, ", "), True))])
    ens_env = xar_make_ens_env(env1, lang)
    dec_s = xar_render_decreases_comments(decs, env1, stbl_tp, lang, None)
    pstr = (xar_fmt_py_params_ex(pnames, ptypes, has_rest, None) if al_equal(lang, "py") else (xar_fmt_ts_params_ex(pnames, ptypes, has_rest, None) if al_equal(lang, "ts") else (xar_fmt_rust_params_ex(pnames, ptypes, has_rest, None) if al_equal(lang, "rust") else xar_fmt_js_params(pnames, has_rest, None))))
    loc_cmt = (("# macro\n" if al_equal(lang, "py") else "// macro\n") if al_truthy(is_macro) else (("# local\n" if al_equal(lang, "py") else "// local\n") if al_truthy(is_local) else ""))
    if al_equal(lang, "py"):
        cap_cmt = xar_render_cap_comment(cap_s, "py")
        uniq_cmt = xar_render_uniq_comment(uniq_all, "py")
        ret_ann = ((" -> " + ret_ty) if al_truthy(has_ret) else "")
        req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "py", None)
        bstr = (xar_render_stmts(body, "ret", 1, env1, stbl_tp, "py", None) if (ens is None) else (xar_render_stmts(body, "result", 1, env1, stbl_tp, "py", None) + xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "py", None) + "    return result\n"))
        return (loc_cmt + cap_cmt + uniq_cmt + "def " + fn_name + tgen_py + "(" + pstr + ")" + ret_ann + ":\n" + dec_s + req_s + bstr + "\n")
    elif al_equal(lang, "js"):
        ctags = xar_append_fast(cap_tag, xar_append_fast(uniq_tag, xar_append_fast(xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "js", None), xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "js", None))))
        jsdoc = xar_js_jsdoc_tags(pnames, ptypes, has_ret, ret_ty, ctags, tmpl_acc)
        bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None)
        return (loc_cmt + jsdoc + "function " + fn_name + "(" + pstr + ") {\n" + dec_s + bstr + "}\n\n")
    elif al_equal(lang, "ts"):
        exp = ("" if al_truthy(is_local) else "export ")
        ret_ann = (ret_ty if al_truthy(has_ret) else "unknown")
        ctags = xar_append_fast(cap_tag, xar_append_fast(uniq_tag, xar_append_fast(xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "ts", None), xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "ts", None))))
        jsdoc = ("" if (ctags is None) else ("/** " + xar_sanitize_comment(string_join(ctags, " "), True) + " */\n"))
        bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None)
        return (loc_cmt + jsdoc + exp + "function " + fn_name + tgen_br + "(" + pstr + "): " + ret_ann + " {\n" + dec_s + bstr + "}\n\n")
    else:
        cap_cmt = xar_render_cap_comment(cap_s, "rust")
        uniq_cmt = xar_render_uniq_comment(uniq_all, "rust")
        pub = ("" if al_truthy(is_local) else "pub ")
        ret_ann = (ret_ty if al_truthy(has_ret) else "Val")
        req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "rust", None)
        bstr = (xar_render_stmts(body, "ret", 1, env1, stbl_tp, "rust", None) if (ens is None) else (lambda res_bind: (res_bind + xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "rust", None) + "    result\n"))((("    let result = " + xar_render_expr(head(body), env1, stbl_tp, "rust") + ";\n") if (tail(body) is None) else ("    let result = {\n" + xar_render_stmts(body, "ret", 2, env1, stbl_tp, "rust", None) + "    };\n"))))
        return (loc_cmt + cap_cmt + uniq_cmt + pub + "fn " + fn_name + tgen_br + "(" + pstr + ") -> " + ret_ann + " {\n" + dec_s + req_s + bstr + "}\n\n")

# Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
# types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
def xar_render_defun_env(form, is_local, env0, stbl, lang):
    return xar_render_defun_env_ex(form, is_local, None, env0, stbl, lang)

# Render a top-level function definition using a fresh scope environment built from the symbol table.
def xar_render_defun(form, is_local, stbl, lang):
    return xar_render_defun_env(form, is_local, xar_env_empty_s(lang, stbl), stbl, lang)

# Sanitize struct/variant field names and render their optional gradual types within the active
# scope.
def xar_prep_struct_fields_in(fields, env, stbl, lang, kw, acc_n, acc_t):
    if (fields is None):
        return (reverse(acc_n), reverse(acc_t))
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fnm = xar_sanitize_ident(str(fsym), lang, kw)
        fty = (xar_render_type_in(ty, lang, kw, env, stbl) if al_truthy(has_ty) else None)
        return xar_prep_struct_fields_in(tail(fields), env, stbl, lang, kw, cons(fnm, acc_n), cons(fty, acc_t))

# Sanitize struct/variant field names and render their optional types without an enclosing module
# scope.
def xar_prep_struct_fields(fields, stbl, lang, kw, acc_n, acc_t):
    return xar_prep_struct_fields_in(fields, None, stbl, lang, kw, acc_n, acc_t)

# Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`).
def xar_pascal_tparams(tparams, kw, acc):
    if (tparams is None):
        return reverse(acc)
    else:
        return xar_pascal_tparams(tail(tparams), kw, cons(xar_pascal_ident(head(tparams), kw), acc))

# Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
# interface, or Rust struct.
def xar_render_defstruct_env(form, env, stbl, lang):
    _ssym, sname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cname = xar_lookup_pascal_in(sname_raw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_tpset(stbl, tpset), lang)
    tgen_py = ("" if (tvars is None) else ("(Generic[" + string_join(tvars, ", ") + "])"))
    tgen_br = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    fields = xar_struct_fields_ctx(form, stbl_tp, ({} if (tpset is None) else tpset), xar_env_to_mod_ctx(env))
    fnames, ftypes = xar_prep_struct_fields_in(fields, env, stbl_tp, lang, kw, None, None)
    if al_equal(lang, "py"):
        flines = ("    pass\n" if (fnames is None) else xar_py_struct_fields(fnames, ftypes, None))
        return ("@dataclass(frozen=True)\nclass " + cname + tgen_py + ":\n" + flines + "\n")
    elif al_equal(lang, "js"):
        tmpl = ("" if (tvars is None) else ("/** @template " + string_join(tvars, ", ") + " */\n"))
        args = string_join(fnames, ", ")
        assigns = xar_js_struct_assigns(fnames, None)
        return (tmpl + "class " + cname + " {\n  constructor(" + args + ") {\n" + assigns + "    Object.freeze(this);\n  }\n}\n\n")
    elif al_equal(lang, "ts"):
        flines = xar_ts_struct_fields(fnames, ftypes, None)
        return ("export interface " + cname + tgen_br + " {\n" + flines + "}\n\n")
    else:
        flines = xar_rust_struct_fields(fnames, ftypes, None)
        return ("pub struct " + cname + tgen_br + " {\n" + flines + "}\n\n")

# Render a top-level struct declaration using an empty scope environment backed by the symbol table.
def xar_render_defstruct(form, stbl, lang):
    return xar_render_defstruct_env(form, xar_env_empty_s(lang, stbl), stbl, lang)

# Format typed Python dataclass field lines, defaulting untyped fields to `object`.
def xar_py_struct_fields(fs, ts, acc):
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        ty = ("object" if (head(ts) is None) else head(ts))
        return xar_py_struct_fields(tail(fs), tail(ts), cons(("    " + head(fs) + ": " + ty + "\n"), acc))

# Emit `this.field = field;` constructor assignments for a frozen JS struct class.
def xar_js_struct_assigns(fs, acc):
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_js_struct_assigns(tail(fs), cons(("    this." + head(fs) + " = " + head(fs) + ";\n"), acc))

# Format `readonly field: Type;` interface members for TypeScript structs, defaulting untyped fields
# to `unknown`.
def xar_ts_struct_fields(fs, ts, acc):
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        ty = ("unknown" if (head(ts) is None) else head(ts))
        return xar_ts_struct_fields(tail(fs), tail(ts), cons(("  readonly " + head(fs) + ": " + ty + ";\n"), acc))

# Format `pub field: Type,` struct fields for Rust, defaulting untyped fields to `Val`.
def xar_rust_struct_fields(fs, ts, acc):
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        ty = ("Val" if (head(ts) is None) else head(ts))
        return xar_rust_struct_fields(tail(fs), tail(ts), cons(("    pub " + head(fs) + ": " + ty + ",\n"), acc))

# Render an `(export ...)` form as a sanitized target-language comment listing exported symbols.
def xar_render_export(args, lang):
    cmt = ("# export: " if al_equal(lang, "py") else "// export: ")
    names = xar_export_names(args, None)
    return (cmt + xar_sanitize_comment(string_join(names, ", "), None) + "\n\n")

# Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails.
def xar_export_names(args, acc: XarStrList) -> XarStrList:
    if pairp(args):
        a = head(args)
        s = (str(a) if symbolp(a) else format_sexp(a))
        return xar_export_names(tail(args), cons(s, acc))
    elif (args is None):
        return reverse(acc)
    else:
        s = (str(args) if symbolp(args) else format_sexp(args))
        return reverse(cons(s, acc))

# Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
# `Box<...>`.
def xar_prep_data_fields_in(fields, env, stbl, lang, kw, tlow, acc_n, acc_t, acc_rt):
    if (fields is None):
        return (reverse(acc_n), reverse(acc_t), reverse(acc_rt))
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fnm = xar_sanitize_ident(str(fsym), lang, kw)
        fty = (xar_render_type_in(ty, lang, kw, env, stbl) if al_truthy(has_ty) else None)
        is_self = (((symbolp(ty) and al_equal(string_downcase(str(ty)), tlow)) or (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), tlow)))) if al_truthy(has_ty) else None)
        base_r = ("Val" if (fty is None) else fty)
        rty = (("Box<" + base_r + ">") if al_truthy(is_self) else base_r)
        return xar_prep_data_fields_in(tail(fields), env, stbl, lang, kw, tlow, cons(fnm, acc_n), cons(fty, acc_t), cons(rty, acc_rt))

# Prepare ADT variant fields without an enclosing module scope.
def xar_prep_data_fields(fields, stbl, lang, kw, tlow, acc_n, acc_t, acc_rt):
    return xar_prep_data_fields_in(fields, None, stbl, lang, kw, tlow, acc_n, acc_t, acc_rt)

# Format TypeScript variant payload fields (`field: Type; ...`) inside a tagged-union object type.
def xar_ts_data_fields(fs, ts, acc):
    if (fs is None):
        return string_join(reverse(acc), "; ")
    else:
        ty = ("unknown" if (head(ts) is None) else head(ts))
        return xar_ts_data_fields(tail(fs), tail(ts), cons((head(fs) + ": " + ty), acc))

# Format JS JSDoc `@typedef` variant payload fields (`field: Type, ...`), defaulting untyped fields
# to `*`.
def xar_js_data_fields(fs, ts, acc):
    if (fs is None):
        return string_join(reverse(acc), ", ")
    else:
        ty = ("*" if (head(ts) is None) else head(ts))
        return xar_js_data_fields(tail(fs), tail(ts), cons((head(fs) + ": " + ty), acc))

# Emit a JSDoc `/** ... */` signature comment for a JS ADT variant constructor function.
def xar_js_data_jsdoc(fs, ts, ret_ty, tvars, acc):
    if (fs is None):
        acc1 = (acc if (tvars is None) else cons(("@template " + string_join(tvars, ", ")), acc))
        acc2 = cons(("@returns {" + ret_ty + "}"), acc1)
        return ("/** " + xar_sanitize_comment(string_join(reverse(acc2), " "), True) + " */\n")
    else:
        ty = ("*" if (head(ts) is None) else head(ts))
        return xar_js_data_jsdoc(tail(fs), tail(ts), ret_ty, tvars, cons(("@param {" + ty + "} " + head(fs)), acc))

# Render an ADT as frozen Python dataclasses for each variant followed by a union type alias.
def xar_render_data_py_in(variants, env, tname, tlow, tvars, stbl, kw, acc_cls, acc_nm):
    cls_gen = ("" if (tvars is None) else ("(Generic[" + string_join(tvars, ", ") + "])"))
    alias_gen = ("" if (tvars is None) else ("[" + string_join(tvars, ", ") + "]"))
    if (variants is None):
        alias = ((tname + " = object\n\n") if (acc_nm is None) else (tname + " = " + string_join(reverse(acc_nm), " | ") + "\n\n"))
        return (bytes_concat(reverse(acc_cls)) + alias)
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "py")
        fields = (tail(v) if pairp(v) else None)
        fnames, ftypes, _rtypes = xar_prep_data_fields_in(fields, env, stbl, "py", kw, tlow, None, None, None)
        flines = ("    pass\n" if (fnames is None) else xar_py_struct_fields(fnames, ftypes, None))
        cls = ("@dataclass(frozen=True)\nclass " + cname + cls_gen + ":\n" + flines + "\n")
        return xar_render_data_py_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(cls, acc_cls), cons((cname + alias_gen), acc_nm))

# Top-level wrapper rendering an ADT to Python dataclasses and union alias without a module scope.
def xar_render_data_py(variants, tname, tlow, tvars, stbl, kw, acc_cls, acc_nm):
    return xar_render_data_py_in(variants, None, tname, tlow, tvars, stbl, kw, acc_cls, acc_nm)

# Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields.
def xar_render_data_rust_in(variants, env, tname, tlow, tvars, stbl, kw, acc):
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    if (variants is None):
        return ("#[derive(Debug, Clone, PartialEq)]\npub enum " + tname + tgen + " {\n" + bytes_concat(reverse(acc)) + "}\n\n")
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "rust")
        fields = (tail(v) if pairp(v) else None)
        _fn, _ft, rtypes = xar_prep_data_fields_in(fields, env, stbl, "rust", kw, tlow, None, None, None)
        line = (("    " + cname + ",\n") if (rtypes is None) else ("    " + cname + "(" + string_join(rtypes, ", ") + "),\n"))
        return xar_render_data_rust_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(line, acc))

# Top-level wrapper rendering an ADT to a Rust enum without a module scope.
def xar_render_data_rust(variants, tname, tlow, tvars, stbl, kw, acc):
    return xar_render_data_rust_in(variants, None, tname, tlow, tvars, stbl, kw, acc)

# Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
# the collision-free tag.
def xar_render_data_ts_in(variants, env, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn):
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    if (variants is None):
        tline = ("export type " + tname + tgen + " = " + ("never" if (acc_ty is None) else string_join(reverse(acc_ty), " | ")) + ";\n")
        return (tline + bytes_concat(reverse(acc_fn)) + "\n")
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "ts")
        fields = (tail(v) if pairp(v) else None)
        fnames, ftypes, _rt = xar_prep_data_fields_in(fields, env, stbl, "ts", kw, tlow, None, None, None)
        vty = (("{ " + dtag + ": \"" + cname + "\" }") if (fnames is None) else ("{ " + dtag + ": \"" + cname + "\"; " + xar_ts_data_fields(fnames, ftypes, None) + " }"))
        fparams = xar_fmt_ts_params(fnames, ftypes, None)
        ret_obj = (("{ " + dtag + ": \"" + cname + "\" }") if (fnames is None) else ("{ " + dtag + ": \"" + cname + "\", " + string_join(fnames, ", ") + " }"))
        fn = ("export function " + cname + tgen + "(" + fparams + "): " + tname + tgen + " { return " + ret_obj + "; }\n")
        return xar_render_data_ts_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn, acc_fn))

# Top-level wrapper rendering an ADT to TypeScript without a module scope.
def xar_render_data_ts(variants, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn):
    return xar_render_data_ts_in(variants, None, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn)

# Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
# collision-free discriminant tag.
def xar_render_data_js_in(variants, env, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn):
    tmpl = ("" if (tvars is None) else ("@template " + string_join(tvars, ", ") + " "))
    ret_t = (tname if (tvars is None) else (tname + "<" + string_join(tvars, ", ") + ">"))
    if (variants is None):
        tdef = ("/** " + tmpl + "@typedef {" + xar_sanitize_comment(("Object" if (acc_ty is None) else string_join(reverse(acc_ty), " | ")), True) + "} " + xar_sanitize_comment(tname, True) + " */\n")
        return (tdef + bytes_concat(reverse(acc_fn)) + "\n")
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "js")
        fields = (tail(v) if pairp(v) else None)
        fnames, ftypes, _rt = xar_prep_data_fields_in(fields, env, stbl, "js", kw, tlow, None, None, None)
        vty = (("{ " + dtag + ": \"" + cname + "\" }") if (fnames is None) else ("{ " + dtag + ": \"" + cname + "\", " + xar_js_data_fields(fnames, ftypes, None) + " }"))
        jsdoc = xar_js_data_jsdoc(fnames, ftypes, ret_t, tvars, None)
        fparams = string_join(fnames, ", ")
        ret_obj = (("{ " + dtag + ": \"" + cname + "\" }") if (fnames is None) else ("{ " + dtag + ": \"" + cname + "\", " + string_join(fnames, ", ") + " }"))
        fn = (jsdoc + "function " + cname + "(" + fparams + ") { return " + ret_obj + "; }\n")
        return xar_render_data_js_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn, acc_fn))

# Top-level wrapper rendering an ADT to JavaScript without a module scope.
def xar_render_data_js(variants, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn):
    return xar_render_data_js_in(variants, None, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn)

# Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
# discriminant tag and type params.
def xar_render_data_env(form, env, stbl, lang):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    tlow = string_downcase(tname_raw)
    kw = xar_env_kw(env)
    tname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_tpset(stbl, tpset), lang)
    variants = tail(tail(form))
    cm = xar_env_curmod(env)
    dkey = (tlow if (cm is None) else (cm + "/" + tlow))
    dt = (None if (stbl is None) else stbl.get(("__adt_dtag_" + dkey)))
    dtag = ("tag" if (dt is None) else dt)
    if al_equal(lang, "py"):
        return xar_render_data_py_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None, None)
    elif al_equal(lang, "js"):
        return xar_render_data_js_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    elif al_equal(lang, "ts"):
        return xar_render_data_ts_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    else:
        return xar_render_data_rust_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None)

# Top-level wrapper rendering a `(data ...)` declaration using a fresh scope environment.
def xar_render_data(form, stbl, lang):
    return xar_render_data_env(form, xar_env_empty_s(lang, stbl), stbl, lang)

# Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
# Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
def xar_render_type_alias_env(form, env, stbl, lang):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    target_ty = head(tail(tail(form)))
    kw = xar_env_kw(env)
    cname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_tpset(stbl, tpset), lang)
    rhs = xar_render_type_in(target_ty, lang, kw, env, stbl_tp)
    if al_equal(lang, "py"):
        tgen = ("" if (tvars is None) else ("[" + string_join(tvars, ", ") + "]"))
        return ("type " + cname + tgen + " = " + rhs + "\n\n")
    elif al_equal(lang, "js"):
        tmpl = ("" if (tvars is None) else ("@template " + string_join(tvars, ", ") + " "))
        return ("/** " + tmpl + "@typedef {" + xar_sanitize_comment(rhs, True) + "} " + xar_sanitize_comment(cname, True) + " */\n\n")
    elif al_equal(lang, "ts"):
        tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
        return ("export type " + cname + tgen + " = " + rhs + ";\n\n")
    else:
        tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
        return ("pub type " + cname + tgen + " = " + rhs + ";\n\n")

# Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
# block.
def xar_indent_lines_loop(s, i, n, pad, start, acc):
    if (i >= n):
        if (start < n):
            return bytes_concat(reverse(cons(al_sub(s, start, n), cons(pad, acc))))
        else:
            return bytes_concat(reverse(acc))
    elif al_num_eq(al_at(s, i), 10):
        line = al_sub(s, start, al_wrap((i + 1)))
        if al_num_eq(i, start):
            return xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons("\n", acc))
        else:
            return xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons(line, cons(pad, acc)))
    else:
        return xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, start, acc)

# Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
# mod` blocks).
def xar_indent_block(s, pad):
    return xar_indent_lines_loop(s, 0, al_len(s), pad, 0, None)

# Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form.
def xar_parse_import_opts(opts, has_al, alias, has_on, onlys):
    if (opts is None):
        return (has_al, alias, has_on, onlys)
    else:
        kw = head(opts)
        if (symbolp(kw) and pairp(tail(opts))):
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                return xar_parse_import_opts(tail(tail(opts)), True, head(tail(opts)), has_on, onlys)
            elif al_equal(ks, ":only"):
                return xar_parse_import_opts(tail(tail(opts)), has_al, alias, True, head(tail(opts)))
            else:
                return (has_al, alias, has_on, onlys)
        else:
            return (has_al, alias, has_on, onlys)

# Sanitize a list of imported symbol names into target-language identifiers.
def xar_san_sym_list(xs, lang, kw, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_san_sym_list(tail(xs), lang, kw, cons(xar_sanitize_ident(str(head(xs)), lang, kw), acc))
    else:
        return reverse(acc)

# Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
# emitting `use crate::...` in Rust, etc.).
def xar_render_import_in(args, lang, stbl):
    if ((args is None) or (not symbolp(head(args)))):
        return ""
    else:
        mraw = str(head(args))
        mlow = string_downcase(mraw)
        if (al_truthy(xar_str_eq2(lang, "py", "js")) and al_truthy(xar_inline_mod_p(mlow, stbl))):
            return ""
        else:
            kw = xar_stbl_kw(stbl, lang)
            has_al, alias, has_on, onlys = xar_parse_import_opts(tail(args), None, None, None, None)
            only_l = (xar_san_sym_list(onlys, lang, kw, None) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else None)
            if al_equal(lang, "py"):
                mp = xar_fmt_mod_path(mraw, "py", kw)
                if (not (only_l is None)):
                    acmt = (("  # as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                    return ("from " + mp + " import " + string_join(only_l, ", ") + acmt + "\n\n")
                elif al_truthy(has_al):
                    return ("import " + mp + " as " + xar_sanitize_ident(str(alias), "py", kw) + "\n\n")
                else:
                    return ("import " + mp + "\n\n")
            elif al_equal(lang, "js"):
                ap = ((" as " + str(alias)) if al_truthy(has_al) else "")
                op = ((" (" + string_join(only_l, ", ") + ")") if (not (only_l is None)) else "")
                return ("// import " + xar_sanitize_comment((mraw + ap + op), None) + "\n\n")
            elif al_equal(lang, "ts"):
                if al_truthy(xar_inline_mod_p(mlow, stbl)):
                    mp = xar_fmt_mod_path(mraw, "ts", kw)
                    if (not (only_l is None)):
                        acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                        return ("const { " + string_join(only_l, ", ") + " } = " + mp + ";" + acmt + "\n\n")
                    elif al_truthy(has_al):
                        return ("import " + xar_sanitize_ident(str(alias), "ts", kw) + " = " + mp + ";\n\n")
                    else:
                        return ("// local namespace " + mp + "\n\n")
                else:
                    mpath = ("./" + string_join(xar_split_dot_loop(mraw, 0, al_len(mraw), 0, None), "/"))
                    msan = xar_sanitize_ident(mraw, "ts", kw)
                    if (not (only_l is None)):
                        acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                        return ("import { " + string_join(only_l, ", ") + " } from " + xar_escape_str(mpath) + ";" + acmt + "\n\n")
                    elif al_truthy(has_al):
                        return ("import * as " + xar_sanitize_ident(str(alias), "ts", kw) + " from " + xar_escape_str(mpath) + ";\n\n")
                    else:
                        return ("import * as " + msan + " from " + xar_escape_str(mpath) + ";\n\n")
            else:
                mp0 = xar_fmt_mod_path(mraw, "rust", kw)
                mp = (("crate::" + mp0) if al_truthy(xar_inline_mod_p(mlow, stbl)) else mp0)
                if (not (only_l is None)):
                    acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                    return ("use " + mp + "::{" + string_join(only_l, ", ") + "};" + acmt + "\n\n")
                elif al_truthy(has_al):
                    return ("use " + mp + " as " + xar_sanitize_ident(str(alias), "rust", kw) + ";\n\n")
                else:
                    return ("use " + mp + "::*;\n\n")

# Render an `(import ...)` form without an inline-module symbol table.
def xar_render_import(args, lang):
    return xar_render_import_in(args, lang, None)

# Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust.
def xar_wrap_rust_mods(segs, body, kw):
    if (segs is None):
        return body
    else:
        inner = xar_wrap_rust_mods(tail(segs), body, kw)
        nm = xar_sanitize_ident(head(segs), "rust", kw)
        return ("pub mod " + nm + " {\n" + xar_indent_block(inner, "    ") + "}\n")

# Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
# Py/JS.
def xar_collect_mod_flat_defs(forms, lang, kw, mlow, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f)) and (xar_proper_list_len(f) >= 3) and (((al_equal(str(head(f)), "defun") or al_equal(str(head(f)), "defun-local") or al_equal(str(head(f)), "def") or al_equal(str(head(f)), "def-")) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_equal(str(head(f)), "defmacro") and symbolp(head(tail(f)))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            base_fn = xar_sanitize_ident(fraw, lang, kw)
            flat_fn = xar_fix_ident_head((xar_mod_flat_pfx(mlow, lang, kw) + "__" + base_fn), kw)
            return xar_collect_mod_flat_defs(rem, lang, kw, mlow, map_put(used, flat_fn, True))
        else:
            return xar_collect_mod_flat_defs(rem, lang, kw, mlow, used)

# Seed the `used` set with all top-level and flattened inline-module function names to prevent local
# binder shadowing.
def xar_collect_top_defs_loop(forms, lang, kw, curmod, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_collect_top_defs_loop(rem, lang, kw, curmod, used)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if ((flen >= 3) and (((al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                base_fn = xar_sanitize_ident(fraw, lang, kw)
                u1 = map_put(used, base_fn, True)
                u2 = (map_put(u1, xar_fix_ident_head((xar_mod_flat_pfx(curmod, lang, kw) + "__" + base_fn), kw), True) if ((not (curmod is None)) and al_truthy(xar_str_eq2(lang, "py", "js"))) else u1)
                return xar_collect_top_defs_loop(rem, lang, kw, curmod, u2)
            elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f))) and al_truthy(xar_str_eq2(lang, "py", "js"))):
                mlow = string_downcase(str(head(tail(f))))
                u1 = xar_collect_mod_flat_defs(tail(tail(f)), lang, kw, mlow, used)
                return xar_collect_top_defs_loop(rem, lang, kw, curmod, u1)
            else:
                return xar_collect_top_defs_loop(rem, lang, kw, curmod, used)

# Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
# environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
def xar_seed_def_names_loop(forms, rmap, lang, kw, curmod):
    if (forms is None):
        return rmap
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and (xar_proper_list_len(f) >= 3) and (((al_eq(head(f), sym("def")) or al_eq(head(f), sym("defun")) or al_eq(head(f), sym("def-")) or al_eq(head(f), sym("defun-local"))) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f)))))):
            _fsym, raw, _tps = xar_split_fn_hdr(head(tail(f)))
            base = xar_sanitize_ident(raw, lang, kw)
            nm = (xar_fix_ident_head((xar_mod_flat_pfx(curmod, lang, kw) + "__" + base), kw) if ((not (curmod is None)) and (al_equal(lang, "py") or al_equal(lang, "js"))) else base)
            return xar_seed_def_names_loop(tail(forms), map_put(rmap, raw, nm), lang, kw, curmod)
        else:
            return xar_seed_def_names_loop(tail(forms), rmap, lang, kw, curmod)

# Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
# form list.
def xar_env_seed_top_defs(forms, env, lang):
    kw = xar_env_kw(env)
    u1 = xar_collect_top_defs_loop(forms, lang, kw, xar_env_curmod(env), xar_env_used(env))
    rm = xar_seed_def_names_loop(forms, xar_env_rmap(env), lang, kw, xar_env_curmod(env))
    return [rm, u1, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]

# Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`).
def xar_docblock_form_p(f):
    if (pairp(f) and symbolp(head(f))):
        hn = str(head(f))
        return (al_equal(hn, "def") or (al_equal(hn, "def-") or (al_equal(hn, "defun") or (al_equal(hn, "defun-local") or (al_equal(hn, "struct") or (al_equal(hn, "defstruct") or (al_equal(hn, "data") or (al_equal(hn, "type") or (al_equal(hn, "module") or al_equal(hn, "defmacro"))))))))))
    else:
        return None

# Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines.
def xar_render_doc_prefix_loop(lines, pfx, empty_line, acc):
    if (lines is None):
        return bytes_concat(reverse(acc))
    else:
        clean = xar_sanitize_comment(head(lines), None)
        ln = (empty_line if al_truthy(xar_doc_blank_line_p(clean)) else (pfx + clean + "\n"))
        return xar_render_doc_prefix_loop(tail(lines), pfx, empty_line, cons(ln, acc))

# Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `*/` sequences.
def xar_render_doc_jsdoc_body(lines, acc):
    if (lines is None):
        return bytes_concat(reverse(acc))
    else:
        clean = xar_sanitize_comment(head(lines), True)
        ln = (" *\n" if al_truthy(xar_doc_blank_line_p(clean)) else (" * " + clean + "\n"))
        return xar_render_doc_jsdoc_body(tail(lines), cons(ln, acc))

# Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... */`), Rust (`///`), Go (`//`), or Erlang (`%%`).
def xar_render_docblock_lines(lines, lang):
    if (lines is None):
        return ""
    elif al_equal(lang, "py"):
        return xar_render_doc_prefix_loop(lines, "# ", "#\n", None)
    elif (al_equal(lang, "js") or al_equal(lang, "ts")):
        if (tail(lines) is None):
            return ("/** " + xar_sanitize_comment(head(lines), True) + " */\n")
        else:
            return ("/**\n" + xar_render_doc_jsdoc_body(lines, None) + " */\n")
    elif al_equal(lang, "rust"):
        return xar_render_doc_prefix_loop(lines, "/// ", "///\n", None)
    elif al_equal(lang, "go"):
        return xar_render_doc_prefix_loop(lines, "// ", "//\n", None)
    elif al_equal(lang, "erl"):
        return xar_render_doc_prefix_loop(lines, "%% ", "%%\n", None)
    else:
        return ""

# Look up and render the scanned docblock for an indexed top-level or module-level declaration when present.
def xar_render_docblock_for(f, docmap, doc_pfx, idx, lang):
    if ((docmap is None) or al_num_eq(al_len(doc_pfx), 0) or (not al_truthy(xar_docblock_form_p(f)))):
        return ""
    else:
        lines = docmap.get((doc_pfx + str(idx)))
        if (lines is None):
            return ""
        else:
            return xar_render_docblock_lines(lines, lang)

# Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
# inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
def xar_ts_ext_import_p(f, stbl):
    return (pairp(f) and (symbolp(head(f)) and (al_equal(str(head(f)), "import") and (pairp(tail(f)) and (symbolp(head(tail(f))) and al_bool((not al_truthy(xar_inline_mod_p(string_downcase(str(head(tail(f)))), stbl)))))))))

# Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
# nested modules), deduplicating identical imports against `seen`.
def xar_ts_hoist_mod_imports(forms, stbl, annotate, seen, acc):
    if (forms is None):
        return (bytes_concat(reverse(acc)), seen)
    else:
        f = head(forms)
        rem = tail(forms)
        if al_truthy(xar_ts_ext_import_p(f, stbl)):
            code = xar_render_import_in(tail(f), "ts", stbl)
            if (al_num_eq(al_len(code), 0) or (code in seen)):
                return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen, acc)
            else:
                ann = (xar_annotate_line(f, "ts") if al_truthy(annotate) else "")
                return xar_ts_hoist_mod_imports(rem, stbl, annotate, map_put(seen, code, True), cons(code, cons(ann, acc)))
        elif (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "module") and (xar_proper_list_len(f) >= 2) and symbolp(head(tail(f)))):
            nested, seen2 = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None)
            return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, (acc if al_num_eq(al_len(nested), 0) else cons(nested, acc)))
        else:
            return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen, acc)

# Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
# nested `pub mod` in Rust.
def xar_render_module_env(form, env, stbl, lang, annotate, docmap, doc_pfx):
    mname = str(head(tail(form)))
    mlow = string_downcase(mname)
    body = tail(tail(form))
    menv0 = xar_env_with_mod(xar_env_with_used(xar_env_empty_s(lang, stbl), xar_env_used(env)), mlow, {}, {})
    menv = xar_env_seed_top_defs(body, menv0, lang)
    bstr = xar_render_top_loop_env(body, stbl, lang, annotate, menv, docmap, doc_pfx, 0, None)
    if al_equal(lang, "py"):
        return ("# module " + xar_sanitize_comment(mname, None) + "\n\n" + bstr)
    elif al_equal(lang, "js"):
        return ("// module " + xar_sanitize_comment(mname, None) + "\n\n" + bstr)
    elif al_equal(lang, "ts"):
        return ("export namespace " + xar_fmt_mod_path(mname, "ts", xar_stbl_kw(stbl, "ts")) + " {\n" + xar_indent_block(bstr, "  ") + "}\n\n")
    else:
        return (xar_wrap_rust_mods(xar_split_dot_loop(mname, 0, al_len(mname), 0, None), bstr, xar_stbl_kw(stbl, "rust")) + "\n")

# Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
# external TypeScript ES imports above `export namespace`).
def xar_render_module(form, stbl, lang, annotate):
    body = xar_render_module_env(form, xar_env_empty_s(lang, stbl), stbl, lang, annotate, {}, "")
    if al_equal(lang, "ts"):
        hoisted, _seen = xar_ts_hoist_mod_imports(tail(tail(form)), stbl, annotate, {}, None)
        return (hoisted + body)
    else:
        return body

# Dispatch a single top-level or module-level form
# (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
def xar_render_top_form_env(f, env, stbl, lang, annotate, docmap, doc_pfx, idx):
    if (pairp(f) and symbolp(head(f))):
        hn = str(head(f))
        flen = xar_proper_list_len(f)
        if ((al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")) and (flen >= 3) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
            return xar_render_defun_env(f, xar_str_eq2(hn, "defun-local", "def-"), env, stbl, lang)
        elif (al_equal(hn, "defmacro") and (flen >= 3) and symbolp(head(tail(f)))):
            return xar_render_defun_env_ex(f, None, True, env, stbl, lang)
        elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_render_defstruct_env(f, env, stbl, lang)
        elif (al_equal(hn, "data") and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_render_data_env(f, env, stbl, lang)
        elif (al_equal(hn, "type") and (flen >= 3) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_render_type_alias_env(f, env, stbl, lang)
        elif al_equal(hn, "export"):
            return xar_render_export(tail(f), lang)
        elif al_equal(hn, "import"):
            if (al_equal(lang, "ts") and (not (xar_env_curmod(env) is None)) and al_truthy(xar_ts_ext_import_p(f, stbl))):
                return ""
            else:
                return xar_render_import_in(tail(f), lang, stbl)
        elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
            cpfx = (("m:" + str(idx) + ":") if al_equal(doc_pfx, "t:") else "")
            return xar_render_module_env(f, env, stbl, lang, annotate, docmap, cpfx)
        else:
            return (xar_render_stmts([f], "void", 0, env, stbl, lang, None) + "\n")
    else:
        return (xar_render_stmts([f], "void", 0, env, stbl, lang, None) + "\n")

# Render a single top-level form using a fresh scope environment backed by the symbol table.
def xar_render_top_form(f, stbl, lang):
    return xar_render_top_form_env(f, xar_env_empty_s(lang, stbl), stbl, lang, None, {}, "", 0)

# Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
# TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
def xar_render_top_loop_env_seen(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, seen, acc):
    if (forms is None):
        return bytes_concat(reverse(acc))
    else:
        f = head(forms)
        is_imp = (pairp(f) and (symbolp(head(f)) and al_equal(str(head(f)), "import")))
        is_top_ts = (al_equal(lang, "ts") and al_bool((xar_env_curmod(env) is None)))
        is_top_ts_mod = ((pairp(f) and (symbolp(head(f)) and (al_equal(str(head(f)), "module") and (al_bool((xar_proper_list_len(f) >= 2)) and symbolp(head(tail(f))))))) if al_truthy(is_top_ts) else None)
        env2 = (xar_env_apply_import(env, f, stbl, lang) if al_truthy(is_imp) else env)
        code = xar_render_top_form_env(f, env, stbl, lang, annotate, docmap, doc_pfx, idx)
        if (al_truthy(is_imp) and al_num_eq(al_len(code), 0)):
            return xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, acc)
        elif (al_truthy(is_top_ts) and al_truthy(is_imp) and al_truthy(xar_ts_ext_import_p(f, stbl)) and (code in seen)):
            return xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, acc)
        elif al_truthy(is_top_ts_mod):
            hoisted, seen2 = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None)
            ann = (xar_annotate_line(f, lang) if al_truthy(annotate) else "")
            doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang)
            return xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, cons(code, cons(doc, cons(ann, (acc if al_num_eq(al_len(hoisted), 0) else cons(hoisted, acc))))))
        else:
            ann = (xar_annotate_line(f, lang) if al_truthy(annotate) else "")
            doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang)
            seen2 = (map_put(seen, code, True) if (al_truthy(is_top_ts) and al_truthy(is_imp) and al_truthy(xar_ts_ext_import_p(f, stbl))) else seen)
            return xar_render_top_loop_env_seen(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, cons(code, cons(doc, cons(ann, acc))))

# Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
# `--annotate` comments.
def xar_render_top_loop_env(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, acc):
    return xar_render_top_loop_env_seen(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, {}, acc)

# Render a program's top-level forms after seeding top-level definition names into the initial scope.
def xar_render_top_loop(forms, stbl, lang, annotate, acc):
    return xar_render_top_loop_env(forms, stbl, lang, annotate, xar_env_seed_top_defs(forms, xar_env_empty_s(lang, stbl), lang), {}, "", 0, acc)

# Only aliases whose behaviour is identical for EVERY input (including ill-typed ones and
# error messages) may be canonicalized: verified against the compiler.  The polymorphic
# 1-token forms len/at/put/str/sym/int are NOT equivalent to the typed builtins
# (string-length, vec-ref, vec-set, number-to-string, string-to-number, ...): the typed
# ones raise on wrong types or differ on valid input (f64->str 5 = "5.0"), the polymorphic
# ones silently accept, so rewriting one into the other would change behaviour.
def xar_compact_rename_builtin(hn):
    if al_equal(hn, "string-append"):
        return sym("cat")
    elif al_equal(hn, "substring"):
        return sym("sub")
    elif al_equal(hn, "map-get"):
        return sym("get")
    elif al_equal(hn, "map-get-or"):
        return sym("get-or")
    elif al_equal(hn, "map-has"):
        return sym("has")
    elif al_equal(hn, "map-del"):
        return sym("del")
    else:
        return None

# Record a non-wildcard bound symbol in the compact rewriter's lexical shadow set.
def xar_compact_bind_sym(sym_2, bound):
    if symbolp(sym_2):
        nm = str(sym_2)
        if al_equal(nm, "_"):
            return bound
        else:
            return map_put(bound, nm, True)
    else:
        return bound

# Extract the variable symbol from a possibly typed `let` binder and add it to the lexical shadow
# set.
def xar_compact_bind_lhs(lhs, bound):
    sym_2, _ht, _ty = xar_split_let_lhs(lhs)
    return xar_compact_bind_sym(sym_2, bound)

# Add all parameter symbols (including rest parameters) of a `def`/`lambda` to the compact rewriter's
# shadow set.
def xar_compact_bind_params(ps, bound):
    if (ps is None):
        return bound
    elif pairp(ps):
        sym_2, _ht, _ty = xar_split_typed_item(head(ps))
        return xar_compact_bind_params(tail(ps), xar_compact_bind_sym(sym_2, bound))
    elif symbolp(ps):
        return xar_compact_bind_sym(ps, bound)
    else:
        return bound

# Recursively compact refinement predicates inside typed parameter declarations while leaving plain
# parameters untouched.
def xar_compact_params_list_ctx(ps, bound, stbl, mod_ctx, acc):
    if (ps is None):
        return reverse(acc)
    elif pairp(ps):
        sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(ps))
        if al_truthy(has_pred):
            return xar_compact_params_list_ctx(tail(ps), bound, stbl, mod_ctx, cons([sym_2, ty, xar_compact_expr_ctx(pred, bound, stbl, mod_ctx)], acc))
        else:
            return xar_compact_params_list_ctx(tail(ps), bound, stbl, mod_ctx, cons(head(ps), acc))
    else:
        return reverse(xar_rev_append(acc, ps))

# Convenience wrapper compacting parameter refinement predicates without symbol-table or module
# context.
def xar_compact_params_list(ps, bound, acc):
    return xar_compact_params_list_ctx(ps, bound, None, None, acc)

# Add all destructured binder variables of an `mv-let`/`bind` form to the compact rewriter's shadow
# set.
def xar_compact_bind_var_list(vars, bound):
    if (vars is None):
        return bound
    elif pairp(vars):
        return xar_compact_bind_var_list(tail(vars), xar_compact_bind_lhs(head(vars), bound))
    elif symbolp(vars):
        return xar_compact_bind_sym(vars, bound)
    else:
        return bound

# Collect lexical binders introduced by a list of match sub-patterns for the compact rewriter.
def xar_compact_pat_bind_list(pats, bound):
    if (pats is None):
        return bound
    elif pairp(pats):
        return xar_compact_pat_bind_list(tail(pats), xar_compact_pat_bind(head(pats), bound))
    else:
        return xar_compact_pat_bind(pats, bound)

# Record variable symbols bound by a `match` pattern (skipping literals, quotes, `_`, `nil`, `t`) so
# body rewrites respect shadowing.
def xar_compact_pat_bind(pat, bound):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return bound
    elif symbolp(pat):
        nm = str(pat)
        if (al_equal(nm, "_") or al_equal(nm, "nil") or al_equal(nm, "t")):
            return bound
        else:
            return map_put(bound, nm, True)
    elif (not pairp(pat)):
        return bound
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
        return bound
    elif symbolp(head(pat)):
        return xar_compact_pat_bind_list(tail(pat), bound)
    else:
        return bound

# Apply semantics-preserving compact canonicalization to every expression in a list.
def xar_compact_expr_list_ctx(xs, bound, stbl, mod_ctx, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xar_compact_expr_list_ctx(tail(xs), bound, stbl, mod_ctx, cons(xar_compact_expr_ctx(head(xs), bound, stbl, mod_ctx), acc))

# Convenience wrapper compacting a list of expressions without symbol-table or module context.
def xar_compact_expr_list(xs, bound, acc):
    return xar_compact_expr_list_ctx(xs, bound, None, None, acc)

# Compact parallel `let`/`par-let` binding RHS expressions under the outer shadow set while
# accumulating newly bound names.
def xar_compact_let_bnds_ctx(bnds, outer_bound, cur_bound, stbl, mod_ctx, acc):
    if (bnds is None):
        return (reverse(acc), cur_bound)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            lhs = head(b)
            rhs2 = xar_compact_expr_ctx(head(tail(b)), outer_bound, stbl, mod_ctx)
            nb = cons(lhs, cons(rhs2, tail(tail(b))))
            nbound = xar_compact_bind_lhs(lhs, cur_bound)
            return xar_compact_let_bnds_ctx(tail(bnds), outer_bound, nbound, stbl, mod_ctx, cons(nb, acc))
        else:
            return xar_compact_let_bnds_ctx(tail(bnds), outer_bound, xar_compact_bind_lhs(b, cur_bound), stbl, mod_ctx, cons(b, acc))

# Compact sequential `let*` bindings, extending the lexical shadow set after each binding.
def xar_compact_letstar_bnds_ctx(bnds, bound, stbl, mod_ctx, acc):
    if (bnds is None):
        return (reverse(acc), bound)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            lhs = head(b)
            rhs2 = xar_compact_expr_ctx(head(tail(b)), bound, stbl, mod_ctx)
            nb = cons(lhs, cons(rhs2, tail(tail(b))))
            nbound = xar_compact_bind_lhs(lhs, bound)
            return xar_compact_letstar_bnds_ctx(tail(bnds), nbound, stbl, mod_ctx, cons(nb, acc))
        else:
            return xar_compact_letstar_bnds_ctx(tail(bnds), xar_compact_bind_lhs(b, bound), stbl, mod_ctx, cons(b, acc))

# Compact every test and body expression across all `(cond ...)` clauses.
def xar_compact_cond_clauses_ctx(clauses, bound, stbl, mod_ctx, acc):
    if (clauses is None):
        return reverse(acc)
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xar_proper_list_p(cl))):
            return xar_compact_cond_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(xar_compact_expr_list_ctx(cl, bound, stbl, mod_ctx, None), acc))
        else:
            return xar_compact_cond_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))

# Compact `case` clause bodies while leaving the literal key patterns in clause heads untouched.
def xar_compact_case_clauses_ctx(clauses, bound, stbl, mod_ctx, acc):
    if (clauses is None):
        return reverse(acc)
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xar_proper_list_p(cl))):
            ncl = cons(head(cl), xar_compact_expr_list_ctx(tail(cl), bound, stbl, mod_ctx, None))
            return xar_compact_case_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
        else:
            return xar_compact_case_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))

# Compact `match` clause `:when` guards and bodies under each clause's pattern-extended shadow set.
def xar_compact_match_clauses_ctx(clauses, bound, stbl, mod_ctx, acc):
    if (clauses is None):
        return reverse(acc)
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xar_proper_list_p(cl)) and pairp(tail(cl))):
            pat, has_g, guard, body = xar_split_match_clause(cl)
            cbound = xar_compact_pat_bind(pat, bound)
            body2 = xar_compact_expr_list_ctx(body, cbound, stbl, mod_ctx, None)
            ncl = (cons(pat, cons(head(tail(cl)), cons(xar_compact_expr_ctx(guard, cbound, stbl, mod_ctx), body2))) if al_truthy(has_g) else cons(pat, body2))
            return xar_compact_match_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
        else:
            return xar_compact_match_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))

# Compact `recv-match` `:after` timeout clauses and pattern-guarded message clauses.
def xar_compact_recv_clauses_ctx(clauses, bound, stbl, mod_ctx, acc):
    if (clauses is None):
        return reverse(acc)
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xar_proper_list_p(cl))):
            if (pairp(head(cl)) and symbolp(head(head(cl))) and al_equal(string_downcase(str(head(head(cl)))), ":after")):
                a0 = head(cl)
                na0 = (cons(head(a0), cons(xar_compact_expr_ctx(head(tail(a0)), bound, stbl, mod_ctx), tail(tail(a0)))) if pairp(tail(a0)) else a0)
                ncl = cons(na0, xar_compact_expr_list_ctx(tail(cl), bound, stbl, mod_ctx, None))
                return xar_compact_recv_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
            else:
                pat, has_g, guard, body = xar_split_match_clause(cl)
                cbound = xar_compact_pat_bind(pat, bound)
                body2 = xar_compact_expr_list_ctx(body, cbound, stbl, mod_ctx, None)
                ncl = (cons(pat, cons(head(tail(cl)), cons(xar_compact_expr_ctx(guard, cbound, stbl, mod_ctx), body2))) if al_truthy(has_g) else cons(pat, body2))
                return xar_compact_recv_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(ncl, acc))
        else:
            return xar_compact_recv_clauses_ctx(tail(clauses), bound, stbl, mod_ctx, cons(cl, acc))

# Compact a function/lambda's optional return refinement predicate (with `result` bound and local
# type parameters), capability header, and body forms.
def xar_compact_ret_rest_tp(rest, bound, stbl, tpset, mod_ctx):
    has_ret, raw_ret, has_cap, cap_spec, reqs, ens, decs, body = xar_split_defun_parts_ex(rest)
    after_ret_list = ((lambda r2: (tail(r2) if al_truthy(has_cap) else r2))(tail(tail(rest))) if al_truthy(has_ret) else (tail(rest) if al_truthy(has_cap) else rest))
    comp_rest = (xar_compact_expr_list_ctx(rest, bound, stbl, mod_ctx, None) if ((has_ret is None) and (has_cap is None) and (reqs is None) and (ens is None) and (decs is None)) else xar_compact_expr_list_ctx(after_ret_list, bound, stbl, mod_ctx, None))
    with_cap = (cons(cap_spec, comp_rest) if al_truthy(has_cap) else comp_rest)
    if (not al_truthy(has_ret)):
        return with_cap
    else:
        rbase, has_rp, rpred = xar_split_ret_refinement_tp(raw_ret, stbl, tpset, mod_ctx)
        nret = ([rbase, xar_compact_expr_ctx(rpred, map_put(bound, "result", True), stbl, mod_ctx)] if al_truthy(has_rp) else raw_ret)
        return cons(sym("->"), cons(nret, with_cap))

# Compact a function/lambda's optional return refinement predicate (with `result` bound), capability
# header, and body forms.
def xar_compact_ret_rest_ctx(rest, bound, stbl, mod_ctx):
    return xar_compact_ret_rest_tp(rest, bound, stbl, None, mod_ctx)

# Convenience wrapper compacting a function/lambda tail without symbol-table or module context.
def xar_compact_ret_rest(rest, bound):
    return xar_compact_ret_rest_ctx(rest, bound, None, None)

# Quasiquote depth-aware walker for AST compact rewriting (Sol-5):
# never rewrites heads or keywords inside quasiquoted data; only rewrites active unquoted code at depth 1.
def xar_compact_qq_ctx(expr, depth, bound, stbl, mod_ctx):
    if (not pairp(expr)):
        return expr
    elif (symbolp(head(expr)) and al_truthy(xar_proper_list_p(expr)) and al_num_eq(xar_proper_list_len(expr), 2)):
        hn = str(head(expr))
        if al_equal(hn, "quasiquote"):
            return [head(expr), xar_compact_qq_ctx(head(tail(expr)), al_wrap((depth + 1)), bound, stbl, mod_ctx)]
        elif (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")):
            if al_num_eq(depth, 1):
                return [head(expr), xar_compact_expr_ctx(head(tail(expr)), bound, stbl, mod_ctx)]
            else:
                return [head(expr), xar_compact_qq_ctx(head(tail(expr)), al_wrap((depth - 1)), bound, stbl, mod_ctx)]
        else:
            return cons(xar_compact_qq_ctx(head(expr), depth, bound, stbl, mod_ctx), xar_compact_qq_ctx(tail(expr), depth, bound, stbl, mod_ctx))
    else:
        return cons(xar_compact_qq_ctx(head(expr), depth, bound, stbl, mod_ctx), xar_compact_qq_ctx(tail(expr), depth, bound, stbl, mod_ctx))

# AST-level compact canonicalizer rewriting exact aliases (`mv-let`->`bind`, 0-arg `make-map`->`map`,
# `string-append`->`cat`, etc.) while respecting lexical shadowing.
def xar_compact_expr_ctx(expr, bound, stbl, mod_ctx):
    if ((not pairp(expr)) or (not al_truthy(xar_proper_list_p(expr)))):
        return expr
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return cons(xar_compact_expr_ctx(hd, bound, stbl, mod_ctx), xar_compact_expr_list_ctx(args, bound, stbl, mod_ctx, None))
        else:
            hn = str(hd)
            if al_truthy(xar_str_eq2(hn, "quote", "__xa_vec_lit")):
                return expr
            elif (al_equal(hn, "quasiquote") and al_num_eq(xar_proper_list_len(args), 1)):
                return [hd, xar_compact_qq_ctx(head(args), 1, bound, stbl, mod_ctx)]
            elif (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) and pairp(args) and pairp(tail(args))):
                vars = head(args)
                prod2 = xar_compact_expr_ctx(head(tail(args)), bound, stbl, mod_ctx)
                bound2 = xar_compact_bind_var_list(vars, bound)
                body2 = xar_compact_expr_list_ctx(tail(tail(args)), bound2, stbl, mod_ctx, None)
                return cons(sym("bind"), cons(vars, cons(prod2, body2)))
            elif (al_truthy(xar_str_eq2(hn, "let", "par-let")) and pairp(args) and al_truthy(xar_proper_list_p(head(args)))):
                bnds2, bound2 = xar_compact_let_bnds_ctx(head(args), bound, bound, stbl, mod_ctx, None)
                return cons((sym("par-let") if al_equal(hn, "par-let") else sym("let")), cons(bnds2, xar_compact_expr_list_ctx(tail(args), bound2, stbl, mod_ctx, None)))
            elif (al_equal(hn, "let*") and pairp(args) and al_truthy(xar_proper_list_p(head(args)))):
                bnds2, bound2 = xar_compact_letstar_bnds_ctx(head(args), bound, stbl, mod_ctx, None)
                return cons(sym("let*"), cons(bnds2, xar_compact_expr_list_ctx(tail(args), bound2, stbl, mod_ctx, None)))
            elif (al_equal(hn, "lambda") and pairp(args)):
                params = head(args)
                bound2 = xar_compact_bind_params(params, bound)
                params2 = xar_compact_params_list_ctx(params, bound2, stbl, mod_ctx, None)
                rest2 = xar_compact_ret_rest_ctx(tail(args), bound2, stbl, mod_ctx)
                return cons(sym("lambda"), cons(params2, rest2))
            elif al_equal(hn, "cond"):
                return cons(sym("cond"), xar_compact_cond_clauses_ctx(args, bound, stbl, mod_ctx, None))
            elif (al_equal(hn, "case") and pairp(args)):
                return cons(sym("case"), cons(xar_compact_expr_ctx(head(args), bound, stbl, mod_ctx), xar_compact_case_clauses_ctx(tail(args), bound, stbl, mod_ctx, None)))
            elif (al_equal(hn, "match") and pairp(args)):
                return cons(sym("match"), cons(xar_compact_expr_ctx(head(args), bound, stbl, mod_ctx), xar_compact_match_clauses_ctx(tail(args), bound, stbl, mod_ctx, None)))
            elif (al_equal(hn, "recv-match") and pairp(args)):
                return cons(sym("recv-match"), xar_compact_recv_clauses_ctx(args, bound, stbl, mod_ctx, None))
            elif al_truthy(xar_str_eq2(hn, "with-arena", "->>")):
                return cons(hd, xar_compact_expr_list_ctx(args, bound, stbl, mod_ctx, None))
            elif (al_equal(hn, "make-map") and (args is None)):
                if (("make-map" in bound) or ("map" in bound)):
                    return expr
                else:
                    return [sym("map")]
            else:
                ren = (None if (hn in bound) else xar_compact_rename_builtin(hn))
                nhd = (ren if ((not (ren is None)) and (not (str(ren) in bound))) else hd)
                return cons(nhd, xar_compact_expr_list_ctx(args, bound, stbl, mod_ctx, None))

# Convenience wrapper running AST-level compact canonicalization with no symbol-table or module
# context.
def xar_compact_expr(expr, bound):
    return xar_compact_expr_ctx(expr, bound, None, None)

# Canonicalize top-level declarations (`defun`->`def`, `defun-local`->`def-`, `defstruct`->`struct`)
# with top-level shadow bindings seeded in `top-bound`.
def xar_compact_top_form_ctx_b(f, top_bound, stbl, mod_ctx):
    if (not (pairp(f) and symbolp(head(f)) and al_truthy(xar_proper_list_p(f)))):
        return xar_compact_expr_ctx(f, top_bound, stbl, mod_ctx)
    else:
        hn = str(head(f))
        flen = xar_proper_list_len(f)
        if ((al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")) and (flen >= 3) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
            _fsym, _fraw, tps = xar_split_fn_hdr(head(tail(f)))
            nhd = (sym("def") if al_truthy(xar_str_eq2(hn, "defun", "def")) else sym("def-"))
            fname = head(tail(f))
            tpset = (None if (tps is None) else xar_tparam_strs_to_set(tps, {}))
            params = head(tail(tail(f)))
            rest = tail(tail(tail(f)))
            bound = xar_compact_bind_params(params, top_bound)
            params2 = xar_compact_params_list_ctx(params, bound, stbl, mod_ctx, None)
            rest2 = xar_compact_ret_rest_tp(rest, bound, stbl, tpset, mod_ctx)
            return cons(nhd, cons(fname, cons(params2, rest2)))
        elif (al_equal(hn, "defmacro") and (flen >= 4) and symbolp(head(tail(f)))):
            params = head(tail(tail(f)))
            body = tail(tail(tail(f)))
            bound = xar_compact_bind_params(params, top_bound)
            return cons(head(f), cons(head(tail(f)), cons(params, xar_compact_expr_list_ctx(body, bound, stbl, mod_ctx, None))))
        elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return cons(sym("struct"), tail(f))
        elif (al_equal(hn, "data") and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return f
        elif (al_equal(hn, "type") and (flen >= 3) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return f
        elif al_truthy(xar_str_eq2(hn, "export", "import")):
            return f
        elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
            mpfx = string_downcase(str(head(tail(f))))
            return cons(sym("module"), cons(head(tail(f)), xar_compact_forms_ctx_loop(tail(tail(f)), top_bound, stbl, xar_mod_ctx_empty(mpfx), None)))
        else:
            return xar_compact_expr_ctx(f, top_bound, stbl, mod_ctx)

# Canonicalize a top-level declaration without pre-seeded top-level shadow bindings.
def xar_compact_top_form_ctx(f, stbl, mod_ctx):
    return xar_compact_top_form_ctx_b(f, {}, stbl, mod_ctx)

# Convenience wrapper canonicalizing a single top-level form without symbol-table or module context.
def xar_compact_top_form(f):
    return xar_compact_top_form_ctx(f, None, None)

# Inner loop for `xar-compact-forms-ctx` carrying top-level shadow bindings across forms.
def xar_compact_forms_ctx_loop(forms, top_bound, stbl, mod_ctx, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        mctx2 = (xar_mod_ctx_apply_import(mod_ctx, f, stbl) if (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "import")) else mod_ctx)
        return xar_compact_forms_ctx_loop(tail(forms), top_bound, stbl, mctx2, cons(xar_compact_top_form_ctx_b(f, top_bound, stbl, mod_ctx), acc))

# Canonicalize a sequence of top-level forms while propagating `(import ...)` context and
# top-level user definitions (`def`/`defmacro`/`data`/`struct`) for shadow-safe renaming.
def xar_compact_forms_ctx(forms, stbl, mod_ctx, acc):
    return xar_compact_forms_ctx_loop(forms, xar_cs_collect_topfns(forms), stbl, mod_ctx, acc)

# Convenience wrapper canonicalizing a form list without symbol-table or module context.
def xar_compact_forms(forms, acc):
    return xar_compact_forms_ctx(forms, None, None, acc)

# Tail-recursive flat formatter (handles strings with escapes, 'quote, #(vec), dotted pairs)
# Split a cons chain into its reversed proper elements and dotted tail, stopping before
# `__xa_vec_lit` tails.
def xar_fmt_collect_list(cur, acc):
    if (pairp(cur) and (not (symbolp(head(cur)) and al_eq(head(cur), sym("__xa_vec_lit"))))):
        return xar_fmt_collect_list(tail(cur), cons(head(cur), acc))
    else:
        return cons(acc, cur)

# Push reversed list elements separated by spaces onto the flat formatter's explicit work stack.
def xar_fmt_push_rev_elems(relems, stk):
    if (relems is None):
        return stk
    else:
        nxt = tail(relems)
        s1 = cons(cons(1, head(relems)), stk)
        s2 = (s1 if (nxt is None) else cons(cons(0, " "), s1))
        return xar_fmt_push_rev_elems(nxt, s2)

# Tail-recursive stack machine serializing an S-expression onto a single line with escaped strings,
# `'quote`, `#(vec)`, and dotted pairs.
def xar_fmt_compact_flat_loop(stk, out):
    if (stk is None):
        return bytes_concat(reverse(out))
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        item = tail(top)
        if al_num_eq(tag, 0):
            return xar_fmt_compact_flat_loop(rem, cons(item, out))
        elif (item is None):
            return xar_fmt_compact_flat_loop(rem, cons("nil", out))
        elif al_eq(item, True):
            return xar_fmt_compact_flat_loop(rem, cons("t", out))
        elif symbolp(item):
            return xar_fmt_compact_flat_loop(rem, cons(str(item), out))
        elif numberp(item):
            return xar_fmt_compact_flat_loop(rem, cons(str(item), out))
        elif f64p(item):
            return xar_fmt_compact_flat_loop(rem, cons(str(item), out))
        elif stringp(item):
            return xar_fmt_compact_flat_loop(rem, cons(xar_escape_str(item), out))
        elif vecp(item):
            relems = reverse(xar_vec_to_list(item))
            s1 = cons(cons(0, ")"), rem)
            s2 = xar_fmt_push_rev_elems(relems, s1)
            return xar_fmt_compact_flat_loop(s2, cons("#(", out))
        elif pairp(item):
            if (symbolp(head(item)) and al_eq(head(item), sym("quote")) and pairp(tail(item)) and (tail(tail(item)) is None)):
                return xar_fmt_compact_flat_loop(cons(cons(1, head(tail(item))), rem), cons("'", out))
            elif (symbolp(head(item)) and al_eq(head(item), sym("__xa_vec_lit")) and al_truthy(xar_proper_list_p(tail(item)))):
                relems = reverse(tail(item))
                s1 = cons(cons(0, ")"), rem)
                s2 = xar_fmt_push_rev_elems(relems, s1)
                return xar_fmt_compact_flat_loop(s2, cons("#(", out))
            elif (symbolp(head(item)) and (al_eq(head(item), sym("fn")) or al_eq(head(item), sym("function"))) and pairp(tail(item)) and (head(tail(item)) is None) and pairp(tail(tail(item))) and (tail(tail(tail(item))) is None)):
                return xar_fmt_compact_flat_loop(cons(cons(0, ("(" + str(head(item)) + " () ")), cons(cons(1, head(tail(tail(item)))), cons(cons(0, ")"), rem))), out)
            else:
                col = xar_fmt_collect_list(item, None)
                relems = head(col)
                tail_2 = tail(col)
                s1 = cons(cons(0, ")"), rem)
                s2 = (s1 if (tail_2 is None) else cons(cons(0, " . "), cons(cons(1, tail_2), s1)))
                s3 = xar_fmt_push_rev_elems(relems, s2)
                return xar_fmt_compact_flat_loop(s3, cons("(", out))
        else:
            return xar_fmt_compact_flat_loop(rem, cons(format_sexp(item), out))

# Format an S-expression as a single flat canonical line.
def xar_fmt_compact_flat(val):
    return xar_fmt_compact_flat_loop([cons(1, val)], None)

# Prevent single-line collapsing when an empty parameter/binding list (`nil`) must print as `()` via
# multi-line formatting.
def xar_fmt_compact_has_empty_bindlist_p(node):
    if (pairp(node) and symbolp(head(node))):
        hn = str(head(node))
        if (al_equal(hn, "def") or al_equal(hn, "def-") or al_equal(hn, "defun") or al_equal(hn, "defun-local")):
            return (pairp(tail(node)) and (pairp(tail(tail(node))) and al_bool((head(tail(tail(node))) is None))))
        elif (al_equal(hn, "lambda") or al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*") or al_equal(hn, "bind") or al_equal(hn, "mv-let")):
            return (pairp(tail(node)) and al_bool((head(tail(node)) is None)))
        else:
            return None
    else:
        return None

# Format a parameter or binder list, printing empty `nil` as `()` instead of `nil`.
def xar_fmt_compact_params(ps):
    if (ps is None):
        return "()"
    else:
        return xar_fmt_compact_flat(ps)

# Format a sequence of indented child forms separated by a precomputed newline-and-padding string.
def xar_fmt_compact_items(items, col, sep, acc):
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        s = xar_fmt_compact_node(head(items), col)
        return xar_fmt_compact_items(tail(items), col, sep, cons(s, cons(sep, acc)))

# Pretty-print a `let`/`let*` binding pair on one line if it fits within column limits, or break
# before its RHS.
def xar_fmt_compact_binding(b, bcol):
    bflat = xar_fmt_compact_flat(b)
    if ((al_len(bflat) <= 72) and (al_wrap((bcol + al_len(bflat))) <= 96)):
        return bflat
    elif (pairp(b) and al_truthy(xar_proper_list_p(b)) and al_num_eq(xar_proper_list_len(b), 2)):
        lhs_s = xar_fmt_compact_flat(head(b))
        rhs = head(tail(b))
        rhs_col = al_wrap((bcol + al_wrap((al_len(lhs_s) + 2))))
        if (rhs_col <= 60):
            return ("(" + lhs_s + " " + xar_fmt_compact_node(rhs, rhs_col) + ")")
        else:
            return ("(" + lhs_s + "\n" + xar_spaces_loop(al_wrap((bcol + 2)), None) + xar_fmt_compact_node(rhs, al_wrap((bcol + 2))) + ")")
    else:
        return bflat

# Pretty-print a `let`/`let*` binding list with each binding aligned at the opening binding column.
def xar_fmt_compact_bindings(bnds, bcol, first, acc):
    if (bnds is None):
        return bytes_concat(reverse(acc))
    else:
        bs = xar_fmt_compact_binding(head(bnds), bcol)
        pfx = ("" if al_truthy(first) else ("\n" + xar_spaces_loop(bcol, None)))
        return xar_fmt_compact_bindings(tail(bnds), bcol, None, cons(bs, cons(pfx, acc)))

# Pretty-print a `cond`/`case`/`match` clause flat when short, or with indented body lines when long.
def xar_fmt_compact_clause(cl, col):
    cflat = xar_fmt_compact_flat(cl)
    if ((al_len(cflat) <= 72) and (al_wrap((col + al_len(cflat))) <= 96)):
        return cflat
    elif (pairp(cl) and al_truthy(xar_proper_list_p(cl))):
        head_s = xar_fmt_compact_node(head(cl), al_wrap((col + 1)))
        sep = ("\n" + xar_spaces_loop(al_wrap((col + 2)), None))
        body_s = xar_fmt_compact_items(tail(cl), al_wrap((col + 2)), sep, None)
        return ("(" + head_s + body_s + ")")
    else:
        return cflat

# Pretty-print a sequence of `cond`/`case`/`match` clauses separated by a newline and indentation.
def xar_fmt_compact_clauses(clauses, col, sep, acc):
    if (clauses is None):
        return bytes_concat(reverse(acc))
    else:
        cs = xar_fmt_compact_clause(head(clauses), col)
        return xar_fmt_compact_clauses(tail(clauses), col, sep, cons(cs, cons(sep, acc)))

# Pretty-print `def`/`def-`/`defun`/`lambda` keeping name, params, optional `-> RetType`, and
# capability spec on the header line.
def xar_fmt_compact_defun(hn, node, col):
    is_lam = al_equal(hn, "lambda")
    params = (head(tail(node)) if al_truthy(is_lam) else head(tail(tail(node))))
    pstr = xar_fmt_compact_params(params)
    hdr0 = (("(lambda " + pstr) if al_truthy(is_lam) else ("(" + hn + " " + xar_fmt_compact_flat(head(tail(node))) + " " + pstr))
    rest = (tail(tail(node)) if al_truthy(is_lam) else tail(tail(tail(node))))
    has_ret = (pairp(rest) and (symbolp(head(rest)) and (al_eq(head(rest), sym("->")) and (pairp(tail(rest)) and pairp(tail(tail(rest)))))))
    hdr1 = ((hdr0 + " -> " + xar_fmt_compact_flat(head(tail(rest)))) if al_truthy(has_ret) else hdr0)
    rest1 = (tail(tail(rest)) if al_truthy(has_ret) else rest)
    has_cap = ((pairp(tail(rest1)) if al_truthy(xar_cap_spec_valid_p(head(rest1))) else None) if pairp(rest1) else None)
    hdr = ((hdr1 + " " + xar_fmt_compact_flat(head(rest1))) if al_truthy(has_cap) else hdr1)
    body = (tail(rest1) if al_truthy(has_cap) else rest1)
    bcol = al_wrap((col + 2))
    sep = ("\n" + xar_spaces_loop(bcol, None))
    return (hdr + xar_fmt_compact_items(body, bcol, sep, None) + ")")

# Pretty-print `let`/`par-let`/`let*` with column-aligned bindings and 2-space indented body forms.
def xar_fmt_compact_let(hn, node, col):
    bnds = head(tail(node))
    body = tail(tail(node))
    bcol = al_wrap((col + (6 if al_equal(hn, "let") else (7 if al_equal(hn, "let*") else 10))))
    bnds_s = ("()" if (bnds is None) else ("(" + xar_fmt_compact_bindings(bnds, bcol, True, None) + ")"))
    body_col = al_wrap((col + 2))
    sep = ("\n" + xar_spaces_loop(body_col, None))
    return ("(" + hn + " " + bnds_s + xar_fmt_compact_items(body, body_col, sep, None) + ")")

# Pretty-print `bind`/`mv-let`, keeping short producer expressions on the header line and wrapping
# long ones.
def xar_fmt_compact_bind(hn, node, col):
    vars_s = xar_fmt_compact_params(head(tail(node)))
    prod = head(tail(tail(node)))
    body = tail(tail(tail(node)))
    pflat = xar_fmt_compact_flat(prod)
    bcol = al_wrap((col + 2))
    sep = ("\n" + xar_spaces_loop(bcol, None))
    pfx_len = al_wrap((al_len(hn) + al_wrap((al_len(vars_s) + 3))))
    prod_s = ((" " + pflat) if ((al_len(pflat) <= 64) and (al_wrap((col + al_wrap((pfx_len + al_len(pflat))))) <= 96)) else (sep + xar_fmt_compact_node(prod, bcol)))
    return ("(" + hn + " " + vars_s + prod_s + xar_fmt_compact_items(body, bcol, sep, None) + ")")

# Pretty-print `(if test then else)` with the test on the header line and branches indented by 2
# spaces.
def xar_fmt_compact_if(node, col):
    tst = head(tail(node))
    thn = head(tail(tail(node)))
    els_rest = tail(tail(tail(node)))
    tflat = xar_fmt_compact_flat(tst)
    tst_s = (tflat if (al_wrap((col + al_wrap((4 + al_len(tflat))))) <= 88) else xar_fmt_compact_node(tst, al_wrap((col + 4))))
    bcol = al_wrap((col + 2))
    sep = ("\n" + xar_spaces_loop(bcol, None))
    thn_s = (sep + xar_fmt_compact_node(thn, bcol))
    els_s = ("" if (els_rest is None) else (sep + xar_fmt_compact_node(head(els_rest), bcol)))
    return ("(if " + tst_s + thn_s + els_s + ")")

# Pretty-print any compact S-expression node, keeping forms under 72 chars (and column 96) flat and
# breaking special forms idiomatically.
def xar_fmt_compact_node(node, col):
    if ((not pairp(node)) or (not al_truthy(xar_proper_list_p(node)))):
        return xar_fmt_compact_flat(node)
    else:
        hd = head(node)
        if (symbolp(hd) and ((al_eq(hd, sym("quote")) and pairp(tail(node)) and (tail(tail(node)) is None)) or al_eq(hd, sym("__xa_vec_lit")))):
            return xar_fmt_compact_flat(node)
        else:
            flat = xar_fmt_compact_flat(node)
            flen = al_len(flat)
            short_ok = (al_bool((flen <= 72)) and (al_bool((al_wrap((col + flen)) <= 96)) and al_bool((not al_truthy(xar_fmt_compact_has_empty_bindlist_p(node))))))
            if al_truthy(short_ok):
                return flat
            elif symbolp(hd):
                hn = str(hd)
                len_2 = xar_proper_list_len(node)
                if ((al_equal(hn, "def") or al_equal(hn, "def-") or al_equal(hn, "defun") or al_equal(hn, "defun-local")) and (len_2 >= 3)):
                    return xar_fmt_compact_defun(hn, node, col)
                elif (al_equal(hn, "lambda") and (len_2 >= 2)):
                    return xar_fmt_compact_defun(hn, node, col)
                elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data") or al_equal(hn, "type")) and (len_2 >= 2)):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(" + hn + " " + xar_fmt_compact_flat(head(tail(node))) + xar_fmt_compact_items(tail(tail(node)), bcol, sep, None) + ")")
                elif (al_truthy(xar_str_eq2(hn, "fn", "function")) and al_num_eq(len_2, 3) and (head(tail(node)) is None)):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(" + hn + " ()" + xar_fmt_compact_items(tail(tail(node)), bcol, sep, None) + ")")
                elif ((al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")) and (len_2 >= 2) and al_truthy(xar_proper_list_p(head(tail(node))))):
                    return xar_fmt_compact_let(hn, node, col)
                elif (al_truthy(xar_str_eq2(hn, "bind", "mv-let")) and (len_2 >= 3)):
                    return xar_fmt_compact_bind(hn, node, col)
                elif (al_equal(hn, "if") and (al_num_eq(len_2, 3) or al_num_eq(len_2, 4))):
                    return xar_fmt_compact_if(node, col)
                elif al_equal(hn, "cond"):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(cond" + xar_fmt_compact_clauses(tail(node), bcol, sep, None) + ")")
                elif (al_truthy(xar_str_eq2(hn, "case", "match")) and (len_2 >= 2)):
                    scrut = head(tail(node))
                    sflat = xar_fmt_compact_flat(scrut)
                    scol = al_wrap((col + al_wrap((al_len(hn) + 2))))
                    scrut_s = (sflat if (al_wrap((scol + al_len(sflat))) <= 88) else xar_fmt_compact_node(scrut, scol))
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(" + hn + " " + scrut_s + xar_fmt_compact_clauses(tail(tail(node)), bcol, sep, None) + ")")
                elif al_equal(hn, "progn"):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(progn" + xar_fmt_compact_items(tail(node), bcol, sep, None) + ")")
                elif al_equal(hn, "with-arena"):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(with-arena" + xar_fmt_compact_items(tail(node), bcol, sep, None) + ")")
                elif (al_equal(hn, "recv-match") and (len_2 >= 1)):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(recv-match" + xar_fmt_compact_clauses(tail(node), bcol, sep, None) + ")")
                elif (al_equal(hn, "module") and (len_2 >= 2)):
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    return ("(module " + xar_fmt_compact_flat(head(tail(node))) + xar_fmt_compact_items(tail(tail(node)), bcol, sep, None) + ")")
                else:
                    args = tail(node)
                    bcol = al_wrap((col + 2))
                    sep = ("\n" + xar_spaces_loop(bcol, None))
                    if (args is None):
                        return ("(" + hn + ")")
                    else:
                        a0flat = xar_fmt_compact_flat(head(args))
                        if (pairp(tail(args)) and (al_len(a0flat) <= 44) and (al_wrap((col + al_wrap((al_len(hn) + al_wrap((2 + al_len(a0flat))))))) <= 76)):
                            return ("(" + hn + " " + a0flat + xar_fmt_compact_items(tail(args), bcol, sep, None) + ")")
                        else:
                            return ("(" + hn + xar_fmt_compact_items(args, bcol, sep, None) + ")")
            else:
                hd_s = xar_fmt_compact_node(hd, al_wrap((col + 1)))
                bcol = al_wrap((col + 2))
                sep = ("\n" + xar_spaces_loop(bcol, None))
                return ("(" + hd_s + xar_fmt_compact_items(tail(node), bcol, sep, None) + ")")

# Pretty-print all compacted top-level forms separated by blank lines with optional `; Alien:` source
# annotations.
def xar_fmt_compact_top_loop(raw_forms, cmp_forms, annotate, acc):
    if (cmp_forms is None):
        return bytes_concat(reverse(acc))
    else:
        rf = head(raw_forms)
        cf = head(cmp_forms)
        ann = (xar_annotate_line(rf, "compact") if al_truthy(annotate) else "")
        code = xar_fmt_compact_node(cf, 0)
        tail_2 = ("\n" if (tail(cmp_forms) is None) else "\n\n")
        return xar_fmt_compact_top_loop(tail(raw_forms), tail(cmp_forms), annotate, cons(tail_2, cons(code, cons(ann, acc))))

# Run AST-based compact canonicalization and pretty-printing (used when comments/layout do not need
# to be preserved).
def xar_render_compact(forms, _path, opts):
    stats = xar_prescan(forms)
    df = al_at(stats, 0)
    st = al_at(stats, 1)
    ef = al_at(stats, 2)
    annotate = (None if (opts is None) else opts.get("annotate"))
    cforms = xar_compact_forms_ctx(forms, al_at(stats, 7), {}, None)
    out = xar_fmt_compact_top_loop(forms, cforms, annotate, None)
    lines = xar_count_lines(out)
    return (out, df, st, ef, lines)

# Source-preserving, comment-preserving, indentation-preserving lexical-scope-aware rewriter
# Map exact 1:1 long builtin names to their short Alien aliases as strings for in-place source
# rewriting.
def xar_cs_rename_builtin(hn):
    if al_equal(hn, "string-append"):
        return "cat"
    elif al_equal(hn, "substring"):
        return "sub"
    elif al_equal(hn, "map-get"):
        return "get"
    elif al_equal(hn, "map-get-or"):
        return "get-or"
    elif al_equal(hn, "map-has"):
        return "has"
    elif al_equal(hn, "map-del"):
        return "del"
    else:
        return None

# Collect top-level and inline-module user function names so the source rewriter never renames
# shadowed builtins.
# Record generated struct accessor (`S-field`) and updater (`S-with-field`) names in the top-level shadow map.
def xar_cs_add_struct_fields(sn, fnames, acc):
    if (fnames is None):
        return acc
    else:
        fn = string_downcase(str(head(fnames)))
        return xar_cs_add_struct_fields(sn, tail(fnames), map_put(map_put(acc, (sn + "-" + fn), True), (sn + "-with-" + fn), True))

# Record generated data variant field accessor (`V-field`) names in the top-level shadow map.
def xar_cs_add_data_fields(vn, fnames, acc):
    if (fnames is None):
        return acc
    else:
        fn = string_downcase(str(head(fnames)))
        return xar_cs_add_data_fields(vn, tail(fnames), map_put(acc, (vn + "-" + fn), True))

# Record generated data constructor, predicate (`V-p`), and field accessor names in the top-level shadow map.
def xar_cs_add_data_variants(vs, acc):
    if (vs is None):
        return acc
    else:
        v = head(vs)
        if symbolp(v):
            vn = string_downcase(str(v))
            return xar_cs_add_data_variants(tail(vs), map_put(map_put(acc, vn, True), (vn + "-p"), True))
        elif (pairp(v) and symbolp(head(v))):
            vn = string_downcase(str(head(v)))
            __th_1 = True
            __th_2 = map_put(map_put(acc, vn, True), (vn + "-p"), __th_1)
            __th_3 = xar_cs_add_data_fields(vn, xar_field_names_loop(tail(v), None), __th_2)
            return xar_cs_add_data_variants(tail(vs), __th_3)
        else:
            return xar_cs_add_data_variants(tail(vs), acc)

# Record a list of imported symbol names in the top-level shadow map.
def xar_cs_add_sym_list(syms, acc):
    if (not pairp(syms)):
        return acc
    else:
        s = head(syms)
        return xar_cs_add_sym_list(tail(syms), (map_put(acc, string_downcase(str(s)), True) if symbolp(s) else acc))

# Collect all top-level and module-nested definition, macro, struct, data, and `:only`-imported names that shadow builtin aliases.
def xar_cs_collect_topfns_loop(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f))):
            if ((al_eq(head(f), sym("defun")) or al_eq(head(f), sym("def")) or al_eq(head(f), sym("defun-local")) or al_eq(head(f), sym("def-"))) and pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                return xar_cs_collect_topfns_loop(rem, map_put(acc, string_downcase(fraw), True))
            elif (al_eq(head(f), sym("defmacro")) and pairp(tail(f)) and symbolp(head(tail(f)))):
                return xar_cs_collect_topfns_loop(rem, map_put(acc, string_downcase(str(head(tail(f)))), True))
            elif ((al_eq(head(f), sym("struct")) or al_eq(head(f), sym("defstruct"))) and pairp(tail(f))):
                _ssym, sraw, _tps = xar_split_type_hdr(head(tail(f)))
                if al_num_eq(al_len(sraw), 0):
                    return xar_cs_collect_topfns_loop(rem, acc)
                else:
                    sn = string_downcase(sraw)
                    a1 = map_put(map_put(map_put(acc, ("make-" + sn), True), (sn + "-p"), True), (sn + "?"), True)
                    fnames = xar_field_names_loop(xar_struct_fields(f, None), None)
                    a2 = xar_cs_add_struct_fields(sn, fnames, a1)
                    return xar_cs_collect_topfns_loop(rem, a2)
            elif (al_eq(head(f), sym("data")) and pairp(tail(f))):
                _dsym, draw, _tps = xar_split_type_hdr(head(tail(f)))
                if al_num_eq(al_len(draw), 0):
                    return xar_cs_collect_topfns_loop(rem, acc)
                else:
                    dn = string_downcase(draw)
                    __th_1 = True
                    __th_2 = map_put(acc, (dn + "-p"), __th_1)
                    __th_3 = xar_cs_add_data_variants(tail(tail(f)), __th_2)
                    return xar_cs_collect_topfns_loop(rem, __th_3)
            elif (al_eq(head(f), sym("import")) and pairp(tail(f))):
                has_al, _alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
                a1 = (xar_cs_add_sym_list(onlys, acc) if ((not al_truthy(has_al)) and al_truthy(has_on) and pairp(onlys)) else acc)
                return xar_cs_collect_topfns_loop(rem, a1)
            elif (al_eq(head(f), sym("module")) and pairp(tail(f)) and pairp(tail(tail(f)))):
                return xar_cs_collect_topfns_loop(rem, xar_cs_collect_topfns_loop(tail(tail(f)), acc))
            else:
                return xar_cs_collect_topfns_loop(rem, acc)
        else:
            return xar_cs_collect_topfns_loop(rem, acc)

# Build the set of user-defined top-level function names for shadowing checks in the
# source-preserving compact rewriter.
def xar_cs_collect_topfns(forms):
    return xar_cs_collect_topfns_loop(forms, {})

# Advance past a backslash-escaped string literal during raw-source compact rewriting.
def xar_cs_skip_str_esc(s, idx, n):
    if (idx >= n):
        return n
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, 34):
            return al_wrap((idx + 1))
        elif (al_num_eq(cc, 92) and (al_wrap((idx + 1)) < n)):
            return xar_cs_skip_str_esc(s, al_wrap((idx + 2)), n)
        else:
            return xar_cs_skip_str_esc(s, al_wrap((idx + 1)), n)

# Skip over a string literal verbatim so comments and text inside strings are never rewritten.
def xar_cs_skip_str(s, start, n):
    q = bytes_find_byte(s, start, 34)
    if (q < 0):
        return n
    else:
        bs = xar_find_bs_before(s, start, q)
        if (bs < 0):
            return al_wrap((q + 1))
        else:
            return xar_cs_skip_str_esc(s, bs, n)

# Decode a |...| pipe-escaped symbol token using Alien's One Reader rules (\n, \t, \r, \x -> x)
def xar_cs_bar_name_loop(s, i, end, acc):
    if (i >= end):
        return bytes_concat(reverse(acc))
    elif (al_num_eq(al_at(s, i), 92) and (al_wrap((i + 1)) < end)):
        e = al_at(s, al_wrap((i + 1)))
        return xar_cs_bar_name_loop(s, al_wrap((i + 2)), end, cons(("\n" if al_num_eq(e, 110) else ("\t" if al_num_eq(e, 116) else ("\r" if al_num_eq(e, 114) else al_sub(s, al_wrap((i + 1)), al_wrap((i + 2)))))), acc))
    else:
        return xar_cs_bar_name_loop(s, al_wrap((i + 1)), end, cons(al_sub(s, i, al_wrap((i + 1))), acc))

def xar_cs_bar_tok_p(s, i, end):
    return (al_bool((al_wrap((end - i)) >= 2)) and (al_bool(al_num_eq(al_at(s, i), 124)) and al_bool(al_num_eq(al_at(s, al_wrap((end - 1))), 124))))

def xar_cs_decode_sym(s, i, end):
    if al_truthy(xar_cs_bar_tok_p(s, i, end)):
        return string_downcase(xar_cs_bar_name_loop(s, al_wrap((i + 1)), al_wrap((end - 1)), None))
    else:
        return string_downcase(al_sub(s, i, end))

# Return the lowercased identifier name if a raw token can introduce a lexical binding (rejecting
# numbers, `#`, `.`, `_`, `nil`, `t`).
def xar_cs_bindable_sym(s, i, end):
    len_2 = al_wrap((end - i))
    if (len_2 <= 0):
        return None
    elif al_truthy(xar_cs_bar_tok_p(s, i, end)):
        low = string_downcase(xar_cs_bar_name_loop(s, al_wrap((i + 1)), al_wrap((end - 1)), None))
        if al_equal(low, "_"):
            return None
        elif al_equal(low, "nil"):
            return "|nil"
        else:
            return low
    else:
        c0 = al_at(s, i)
        if ((c0 >= 48) and (c0 <= 57)):
            return None
        elif al_num_eq(c0, 35):
            return None
        elif (al_num_eq(c0, 45) and (len_2 > 1) and al_truthy((lambda c1: (al_bool((c1 >= 48)) and al_bool((c1 <= 57))))(al_at(s, al_wrap((i + 1)))))):
            return None
        elif (al_num_eq(len_2, 1) and (al_num_eq(c0, 46) or al_num_eq(c0, 95))):
            return None
        else:
            low = string_downcase(al_sub(s, i, end))
            if al_truthy(xar_str_eq2(low, "nil", "t")):
                return None
            else:
                return low

# Apply pending reader prefixes ('q, 'qq, 'uq) in source order to parent (fq, qq) -> (values nfq nqq)
def xar_cs_apply_pending_loop(ops, fq, qq):
    if (ops is None):
        return (fq, qq)
    else:
        op = head(ops)
        if (fq > 0):
            return (1, qq)
        elif al_eq(op, sym("q")):
            return (1, qq)
        elif al_eq(op, sym("qq")):
            return xar_cs_apply_pending_loop(tail(ops), 0, al_wrap((qq + 1)))
        elif al_eq(op, sym("uq")):
            return xar_cs_apply_pending_loop(tail(ops), 0, (al_wrap((qq - 1)) if (qq > 0) else 0))
        else:
            return xar_cs_apply_pending_loop(tail(ops), fq, qq)

def xar_cs_apply_pending(pending, fq, qq):
    if (pending is None):
        return (fq, qq)
    else:
        return xar_cs_apply_pending_loop(reverse(pending), fq, qq)

# Increment a parser-stack frame's element index and clear transient `ret-ty` state after consuming
# one form.
def xar_cs_bump(fr):
    ctx = al_at(fr, 5)
    return [al_at(fr, 0), al_wrap((al_at(fr, 1) + 1)), al_at(fr, 2), al_at(fr, 3), al_at(fr, 4), (None if al_eq(ctx, sym("ret-ty")) else ctx), al_at(fr, 6)]

# Pop a completed S-expression frame in the source rewriter and propagate bound variables (`params`,
# `bnds`, `pat`) into its parent.
def xar_cs_close_frame(stk):
    if (stk is None):
        return None
    else:
        fr = head(stk)
        rem = tail(stk)
        if (rem is None):
            return None
        else:
            fk = al_at(fr, 0)
            fextra = al_at(fr, 4)
            par = head(rem)
            pk = al_at(par, 0)
            pidx = al_wrap((al_at(par, 1) + 1))
            pq = al_at(par, 2)
            pbound = al_at(par, 3)
            pextra = al_at(par, 4)
            pctx = (None if al_eq(al_at(par, 5), sym("ret-ty")) else al_at(par, 5))
            pqq = al_at(par, 6)
            npar = (([pk, pidx, pq, pbound, fextra, pctx, pqq] if al_eq(pk, sym("bind")) else [pk, pidx, pq, fextra, pextra, pctx, pqq]) if al_eq(fk, sym("params")) else (([pk, pidx, pq, pbound, fextra, pctx, pqq] if (al_eq(pk, sym("params")) or al_eq(pk, sym("bnd"))) else [pk, pidx, pq, pbound, pextra, pctx, pqq]) if al_eq(fk, sym("param-pair")) else (([pk, pidx, pq, pbound, fextra, pctx, pqq] if al_eq(pk, sym("bnds")) else ([pk, pidx, pq, fextra, fextra, pctx, pqq] if al_eq(pk, sym("bnds-star")) else [pk, pidx, pq, pbound, pextra, pctx, pqq])) if al_eq(fk, sym("bnd")) else (([pk, pidx, pq, fextra, pextra, pctx, pqq] if (al_eq(pk, sym("let")) or al_eq(pk, sym("par-let")) or al_eq(pk, sym("let*"))) else [pk, pidx, pq, pbound, pextra, pctx, pqq]) if (al_eq(fk, sym("bnds")) or al_eq(fk, sym("bnds-star"))) else (([pk, pidx, pq, fextra, pextra, pctx, pqq] if al_eq(pk, sym("match-cl")) else ([pk, pidx, pq, pbound, fextra, pctx, pqq] if al_eq(pk, sym("pat")) else [pk, pidx, pq, pbound, pextra, pctx, pqq])) if al_eq(fk, sym("pat")) else [pk, pidx, pq, pbound, pextra, pctx, pqq])))))
            return cons(npar, tail(rem))

# Push a context-typed frame (`expr`, `params`, `bnds`, `pat`, `raw`, etc.) on `(` to track lexical
# scope and quote nesting.
def xar_cs_push_open(stk, pending):
    if (stk is None):
        nfq, nqq = xar_cs_apply_pending(pending, 0, 0)
        return cons([(sym("raw") if (nfq > 0) else sym("expr")), 0, nfq, {}, None, None, nqq], None)
    else:
        fr = head(stk)
        fk = al_at(fr, 0)
        fidx = al_at(fr, 1)
        fq = al_at(fr, 2)
        fbound = al_at(fr, 3)
        fextra = al_at(fr, 4)
        fctx = al_at(fr, 5)
        fqq = al_at(fr, 6)
        nfq, nqq = xar_cs_apply_pending(pending, fq, fqq)
        child = ([sym("raw"), 0, 1, fbound, None, None, 0] if ((not (pending is None)) and (nfq > 0)) else ([sym("param-pair"), 0, 1, fbound, fextra, None, 0] if ((pending is None) and al_eq(fk, sym("params"))) else ([sym("bnd"), 0, 0, fbound, fextra, None, 0] if ((pending is None) and (al_eq(fk, sym("bnds")) or al_eq(fk, sym("bnds-star")))) else ([sym("param-pair"), 0, 1, fbound, fextra, None, 0] if ((pending is None) and al_eq(fk, sym("bnd")) and al_num_eq(fidx, 0)) else ([sym("pat"), 0, 1, fbound, fextra, None, 0] if ((pending is None) and al_eq(fk, sym("pat")) and (not al_eq(fctx, sym("no-bind"))) and (fidx >= 1)) else ([sym("raw"), 0, 1, fbound, None, None, 0] if (nfq > 0) else ([sym("expr"), 0, 0, fbound, None, None, nqq] if (nqq > 0) else ([sym("raw"), 0, 1, fbound, None, None, 0] if (al_eq(fk, sym("defun")) and al_num_eq(fidx, 1)) else ([sym("params"), 0, 1, fbound, fbound, None, 0] if ((al_eq(fk, sym("defun")) and al_num_eq(fidx, 2)) or (al_eq(fk, sym("lambda")) and al_num_eq(fidx, 1)) or (al_eq(fk, sym("bind")) and al_num_eq(fidx, 1))) else ([sym("raw"), 0, 1, fbound, None, None, 0] if ((al_eq(fk, sym("defun")) or al_eq(fk, sym("lambda"))) and al_eq(fctx, sym("ret-ty"))) else ([sym("bnds"), 0, 1, fbound, fbound, None, 0] if ((al_eq(fk, sym("let")) or al_eq(fk, sym("par-let"))) and al_num_eq(fidx, 1)) else ([sym("bnds-star"), 0, 1, fbound, fbound, None, 0] if (al_eq(fk, sym("let*")) and al_num_eq(fidx, 1)) else ([sym("case-cl"), 0, 0, fbound, None, None, 0] if (al_eq(fk, sym("case")) and (fidx >= 2)) else ([sym("raw"), 0, 1, fbound, None, None, 0] if (al_eq(fk, sym("case-cl")) and al_num_eq(fidx, 0)) else ([sym("match-cl"), 0, 0, fbound, None, None, 0] if (al_eq(fk, sym("match")) and (fidx >= 2)) else ([sym("match-cl"), 0, 0, fbound, None, None, 0] if (al_eq(fk, sym("recv-match")) and (fidx >= 1)) else ([sym("pat"), 0, 1, fbound, fbound, None, 0] if (al_eq(fk, sym("match-cl")) and al_num_eq(fidx, 0)) else (lambda ebound: [sym("expr"), 0, 0, ebound, None, None, 0])((fextra if (al_eq(fk, sym("bind")) and (fidx >= 3)) else fbound)))))))))))))))))))
        return cons(child, stk)

# Flush the unmodified raw-source slice up to the current token and append its canonical replacement.
def xar_cs_emit(src, span_start, i, rep, out):
    out1 = (cons(al_sub(src, span_start, i), out) if (span_start < i) else out)
    return cons(rep, out1)

# Process one raw atom token: update binding frames, track `->` return types, and rewrite unshadowed
# aliases (`defun`, `mv-let`, `string-append`, etc.).
def xar_cs_handle_atom(src, i, end, n, topfns, stk, pending, span_start, out):
    if (stk is None):
        return (None, span_start, out)
    else:
        fr = head(stk)
        rem = tail(stk)
        fk = al_at(fr, 0)
        fidx = al_at(fr, 1)
        fq = al_at(fr, 2)
        fbound = al_at(fr, 3)
        fextra = al_at(fr, 4)
        fctx = al_at(fr, 5)
        fqq = al_at(fr, 6)
        afq, aqq = xar_cs_apply_pending(pending, fq, fqq)
        if (not (pending is None)):
            return (cons(xar_cs_bump(fr), rem), span_start, out)
        elif (afq > 0):
            if (al_eq(fk, sym("params")) or (al_eq(fk, sym("param-pair")) and al_num_eq(fidx, 0))):
                nm = xar_cs_bindable_sym(src, i, end)
                if (nm is None):
                    return (cons(xar_cs_bump(fr), rem), span_start, out)
                else:
                    return (cons([fk, al_wrap((fidx + 1)), fq, fbound, map_put(fextra, nm, True), fctx, fqq], rem), span_start, out)
            elif (al_eq(fk, sym("bnds")) or al_eq(fk, sym("bnds-star"))):
                nm = xar_cs_bindable_sym(src, i, end)
                if (nm is None):
                    return (cons(xar_cs_bump(fr), rem), span_start, out)
                else:
                    nextra = map_put(fextra, nm, True)
                    nbound = (nextra if al_eq(fk, sym("bnds-star")) else fbound)
                    return (cons([fk, al_wrap((fidx + 1)), fq, nbound, nextra, fctx, fqq], rem), span_start, out)
            elif al_eq(fk, sym("pat")):
                if al_num_eq(fidx, 0):
                    hn = xar_cs_decode_sym(src, i, end)
                    nctx = (sym("no-bind") if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, ":after")) else fctx)
                    return (cons([fk, 1, fq, fbound, fextra, nctx, fqq], rem), span_start, out)
                elif (not al_eq(fctx, sym("no-bind"))):
                    nm = xar_cs_bindable_sym(src, i, end)
                    if (nm is None):
                        return (cons(xar_cs_bump(fr), rem), span_start, out)
                    else:
                        return (cons([fk, al_wrap((fidx + 1)), fq, fbound, map_put(fextra, nm, True), fctx, fqq], rem), span_start, out)
                else:
                    return (cons(xar_cs_bump(fr), rem), span_start, out)
            else:
                return (cons(xar_cs_bump(fr), rem), span_start, out)
        elif (aqq > 0):
            if (al_eq(fk, sym("expr")) and al_num_eq(fidx, 0)):
                hn = xar_cs_decode_sym(src, i, end)
                if al_equal(hn, "quasiquote"):
                    return (cons([sym("qq"), 1, 0, fbound, fextra, None, al_wrap((fqq + 1))], rem), span_start, out)
                elif (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")):
                    return (cons([sym("uq"), 1, 0, fbound, fextra, None, al_wrap((fqq - 1))], rem), span_start, out)
                else:
                    return (cons(xar_cs_bump(fr), rem), span_start, out)
            else:
                return (cons(xar_cs_bump(fr), rem), span_start, out)
        elif (al_eq(fk, sym("bnd")) and al_num_eq(fidx, 0)):
            nm = xar_cs_bindable_sym(src, i, end)
            if (nm is None):
                return (cons(xar_cs_bump(fr), rem), span_start, out)
            else:
                return (cons([fk, 1, 0, fbound, map_put(fextra, nm, True), fctx, 0], rem), span_start, out)
        elif (al_eq(fk, sym("match-cl")) and al_num_eq(fidx, 0)):
            nm = xar_cs_bindable_sym(src, i, end)
            if (nm is None):
                return (cons(xar_cs_bump(fr), rem), span_start, out)
            else:
                return (cons([fk, 1, 0, map_put(fbound, nm, True), fextra, fctx, 0], rem), span_start, out)
        elif (al_eq(fk, sym("case-cl")) and al_num_eq(fidx, 0)):
            return (cons(xar_cs_bump(fr), rem), span_start, out)
        elif ((al_eq(fk, sym("defun")) or al_eq(fk, sym("lambda"))) and al_eq(fctx, sym("ret-ty"))):
            return (cons([fk, al_wrap((fidx + 1)), 0, fbound, fextra, None, 0], rem), span_start, out)
        elif ((al_eq(fk, sym("defun")) or al_eq(fk, sym("lambda"))) and al_num_eq(fidx, (3 if al_eq(fk, sym("defun")) else 2))):
            if (al_num_eq(al_wrap((end - i)), 2) and al_num_eq(al_at(src, i), 45) and al_num_eq(al_at(src, al_wrap((i + 1))), 62)):
                return (cons([fk, al_wrap((fidx + 1)), 0, fbound, fextra, sym("ret-ty"), 0], rem), span_start, out)
            else:
                return (cons(xar_cs_bump(fr), rem), span_start, out)
        elif (al_eq(fk, sym("expr")) and al_num_eq(fidx, 0)):
            hn = xar_cs_decode_sym(src, i, end)
            is_bar = xar_cs_bar_tok_p(src, i, end)
            if (al_equal(hn, "quote") or al_equal(hn, "export") or al_equal(hn, "import")):
                return (cons([fk, 1, 1, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "quasiquote"):
                return (cons([sym("qq"), 1, 0, fbound, fextra, None, 1], rem), span_start, out)
            elif al_truthy(xar_str_eq2(hn, "defun", "def")):
                nfr = [sym("defun"), 1, 0, fbound, fextra, None, 0]
                if ((not al_truthy(is_bar)) and al_equal(hn, "defun")):
                    return (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "def", out))
                else:
                    return (cons(nfr, rem), span_start, out)
            elif al_truthy(xar_str_eq2(hn, "defun-local", "def-")):
                nfr = [sym("defun"), 1, 0, fbound, fextra, None, 0]
                if ((not al_truthy(is_bar)) and al_equal(hn, "defun-local")):
                    return (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "def-", out))
                else:
                    return (cons(nfr, rem), span_start, out)
            elif al_equal(hn, "defmacro"):
                return (cons([sym("defun"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "lambda"):
                return (cons([sym("lambda"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "let"):
                return (cons([sym("let"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "par-let"):
                return (cons([sym("par-let"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "let*"):
                return (cons([sym("let*"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_truthy(xar_str_eq2(hn, "mv-let", "bind")):
                nfr = [sym("bind"), 1, 0, fbound, fbound, None, 0]
                if ((not al_truthy(is_bar)) and al_equal(hn, "mv-let")):
                    return (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "bind", out))
                else:
                    return (cons(nfr, rem), span_start, out)
            elif al_equal(hn, "case"):
                return (cons([sym("case"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "match"):
                return (cons([sym("match"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "recv-match"):
                return (cons([sym("recv-match"), 1, 0, fbound, fextra, None, 0], rem), span_start, out)
            elif al_truthy(xar_str_eq2(hn, "defstruct", "struct")):
                nfr = [sym("struct"), 1, 1, fbound, fextra, None, 0]
                if ((not al_truthy(is_bar)) and al_equal(hn, "defstruct")):
                    return (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "struct", out))
                else:
                    return (cons(nfr, rem), span_start, out)
            elif al_equal(hn, "data"):
                return (cons([sym("struct"), 1, 1, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "type"):
                return (cons([sym("struct"), 1, 1, fbound, fextra, None, 0], rem), span_start, out)
            elif al_equal(hn, "make-map"):
                nfr = [sym("expr"), 1, 0, fbound, fextra, None, 0]
                if ((not al_truthy(is_bar)) and (not ("make-map" in fbound)) and (not ("make-map" in topfns)) and (not ("map" in fbound)) and (not ("map" in topfns)) and al_truthy((lambda nxt: (al_bool((nxt < n)) and al_bool(al_num_eq(al_at(src, nxt), 41))))(xar_skip_ws(src, end, n)))):
                    return (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, "map", out))
                else:
                    return (cons(nfr, rem), span_start, out)
            else:
                nfr = [sym("expr"), 1, 0, fbound, fextra, None, 0]
                rep = (None if al_truthy(is_bar) else xar_cs_rename_builtin(hn))
                if ((not (rep is None)) and (not (hn in fbound)) and (not (hn in topfns)) and (not (rep in fbound)) and (not (rep in topfns))):
                    return (cons(nfr, rem), end, xar_cs_emit(src, span_start, i, rep, out))
                else:
                    return (cons(nfr, rem), span_start, out)
        else:
            return (cons(xar_cs_bump(fr), rem), span_start, out)

# Single-pass streaming source rewriter preserving comments, whitespace, and indentation while
# canonicalizing exact aliases.
def xar_cs_loop(src, idx, n, topfns, stk, pending, span_start, out):
    i = xar_skip_ws(src, idx, n)
    if (i >= n):
        final_out = (cons(al_sub(src, span_start, n), out) if (span_start < n) else out)
        return bytes_concat(reverse(final_out))
    else:
        cc = al_at(src, i)
        if al_num_eq(cc, 39):
            return xar_cs_loop(src, al_wrap((i + 1)), n, topfns, stk, cons(sym("q"), pending), span_start, out)
        elif al_num_eq(cc, 96):
            return xar_cs_loop(src, al_wrap((i + 1)), n, topfns, stk, cons(sym("qq"), pending), span_start, out)
        elif al_num_eq(cc, 44):
            nxt = (al_wrap((i + 2)) if ((al_wrap((i + 1)) < n) and al_num_eq(al_at(src, al_wrap((i + 1))), 64)) else al_wrap((i + 1)))
            return xar_cs_loop(src, nxt, n, topfns, stk, cons(sym("uq"), pending), span_start, out)
        elif al_num_eq(cc, 40):
            return xar_cs_loop(src, al_wrap((i + 1)), n, topfns, xar_cs_push_open(stk, pending), None, span_start, out)
        elif (al_num_eq(cc, 35) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(src, al_wrap((i + 1))), 40)):
            b = ({} if (stk is None) else al_at(head(stk), 3))
            return xar_cs_loop(src, al_wrap((i + 2)), n, topfns, cons([sym("raw"), 0, 1, b, None, None, 0], stk), None, span_start, out)
        elif al_num_eq(cc, 41):
            return xar_cs_loop(src, al_wrap((i + 1)), n, topfns, xar_cs_close_frame(stk), None, span_start, out)
        elif al_num_eq(cc, 34):
            nidx = xar_cs_skip_str(src, al_wrap((i + 1)), n)
            nstk = (None if (stk is None) else cons(xar_cs_bump(head(stk)), tail(stk)))
            return xar_cs_loop(src, nidx, n, topfns, nstk, None, span_start, out)
        else:
            end = xar_atom_end(src, i, n, al_wrap((i + 1)))
            nstk, nspan, nout = xar_cs_handle_atom(src, i, end, n, topfns, stk, pending, span_start, out)
            return xar_cs_loop(src, end, n, topfns, nstk, None, nspan, nout)

# Entry point rewriting raw Alien source text in place with lexical-scope-aware compact alias
# canonicalization.
def xar_compact_src_rewrite(src, forms):
    n = al_len(src)
    return xar_cs_loop(src, xar_skip_shebang(src, n), n, xar_cs_collect_topfns(forms), None, None, 0, None)

# Render compact Alien by preserving original layout/comments via `xar-compact-src-rewrite` inside a
# temporary arena.
def xar_render_compact_src(src, forms, _opts):
    r = (lambda stats: (lambda out: [out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)])(xar_compact_src_rewrite(src, forms)))(xar_prescan(forms))
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Collects every declared ADT variant name (lowercased), descending into module bodies.
def xar_mnorm_variants(forms, acc):
    if (not pairp(forms)):
        return acc
    elif (pairp(head(forms)) and symbolp(head(head(forms))) and al_truthy(xar_proper_list_p(head(forms)))):
        f = head(forms)
        hn = string_downcase(str(head(f)))
        return xar_mnorm_variants(tail(forms), (xar_mnorm_variant_names(tail(tail(f)), acc) if (al_equal(hn, "data") and pairp(tail(f))) else (xar_mnorm_variants(tail(tail(f)), acc) if (al_equal(hn, "module") and pairp(tail(f))) else acc)))
    else:
        return xar_mnorm_variants(tail(forms), acc)

# Adds the names of a `data` form's variant specs (bare symbols or `(Name fields...)`).
def xar_mnorm_variant_names(vs, acc):
    if (not pairp(vs)):
        return acc
    elif (symbolp(head(vs)) and (not (head(vs) is None))):
        return xar_mnorm_variant_names(tail(vs), map_put(acc, string_downcase(str(head(vs))), True))
    elif (pairp(head(vs)) and symbolp(head(head(vs))) and (not (head(head(vs)) is None))):
        return xar_mnorm_variant_names(tail(vs), map_put(acc, string_downcase(str(head(head(vs)))), True))
    else:
        return xar_mnorm_variant_names(tail(vs), acc)

# Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative).
def xar_mnorm_alt_vars(pat, vars, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        nm = string_downcase(str(pat))
        if (al_equal(nm, "_") or al_equal(nm, "nil") or al_equal(nm, "t") or (nm in vars) or (string_find(nm, "/", 0) >= 0)):
            return acc
        else:
            return map_put(acc, nm, True)
    elif (pairp(pat) and al_truthy(xar_proper_list_p(pat)) and symbolp(head(pat))):
        if (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
            return acc
        elif al_eq(head(pat), sym("or")):
            if pairp(tail(pat)):
                return xar_mnorm_alt_vars(head(tail(pat)), vars, acc)
            else:
                return acc
        else:
            return xar_mnorm_alt_vars_list(tail(pat), vars, acc)
    else:
        return acc

# Folds `xar-mnorm-alt-vars` over the sub-patterns of a compound pattern.
def xar_mnorm_alt_vars_list(pats, vars, acc):
    if pairp(pats):
        return xar_mnorm_alt_vars_list(tail(pats), vars, xar_mnorm_alt_vars(head(pats), vars, acc))
    else:
        return acc

# Raises the compiler's error for an empty `or` or for `or` alternatives binding different variables, at any depth.
def xar_mnorm_check_pat(pat, vars):
    if (not (pairp(pat) and al_truthy(xar_proper_list_p(pat)) and symbolp(head(pat)))):
        return True
    elif (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
        return True
    elif al_eq(head(pat), sym("or")):
        if (tail(pat) is None):
            raise RuntimeError("Match error: invalid or-pattern")
        else:
            ref = xar_mnorm_alt_vars(head(tail(pat)), vars, {})
            xar_mnorm_check_alts(tail(tail(pat)), vars, ref)
            return xar_mnorm_check_pats(tail(pat), vars)
    else:
        return xar_mnorm_check_pats(tail(pat), vars)

# Checks every sub-pattern of a compound pattern.
def xar_mnorm_check_pats(pats, vars):
    if pairp(pats):
        xar_mnorm_check_pat(head(pats), vars)
        return xar_mnorm_check_pats(tail(pats), vars)
    else:
        return True

# Compares each remaining `or` alternative's bound-variable set with the first alternative's.
def xar_mnorm_check_alts(alts, vars, ref):
    if (alts is None):
        return True
    else:
        vs = xar_mnorm_alt_vars(head(alts), vars, {})
        if (al_num_eq(al_len(vs), al_len(ref)) and al_truthy(xar_map_same_keys_loop(map_keys(vs), ref))):
            return xar_mnorm_check_alts(tail(alts), vars, ref)
        else:
            raise RuntimeError("Match error: or-pattern alternatives must bind identical variables")

# Returns the ADT constructor an alternative requires (a declared variant name), or nil.
def xar_mnorm_ctor(pat, vars):
    if (symbolp(pat) and (not (pat is None)) and (string_downcase(str(pat)) in vars)):
        return string_downcase(str(pat))
    elif (pairp(pat) and symbolp(head(pat)) and (not (head(pat) is None)) and (string_downcase(str(head(pat))) in vars)):
        return string_downcase(str(head(pat)))
    else:
        return None

# Proves two patterns can never match the same value (different constructors, literals or vector arities at some
# common position); nil means they may overlap.
def xar_mnorm_disjoint_p(p1, p2, vars):
    c1 = xar_mnorm_ctor(p1, vars)
    c2 = xar_mnorm_ctor(p2, vars)
    if ((not (c1 is None)) and (not (c2 is None))):
        if al_equal(c1, c2):
            return ((xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars) if pairp(p2) else None) if pairp(p1) else None)
        else:
            return True
    elif (numberp(p1) and numberp(p2)):
        return al_bool((not al_equal(p1, p2)))
    elif (stringp(p1) and stringp(p2)):
        return al_bool((not al_equal(p1, p2)))
    elif (((p1 is None) and al_eq(p2, True)) or (al_eq(p1, True) and (p2 is None))):
        return True
    elif (pairp(p1) and pairp(p2) and al_eq(head(p1), sym("cons")) and al_eq(head(p2), sym("cons")) and al_num_eq(xar_proper_list_len(p1), 3) and al_num_eq(xar_proper_list_len(p2), 3)):
        return xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars)
    elif (pairp(p1) and pairp(p2) and al_eq(head(p1), sym("vec")) and al_eq(head(p2), sym("vec")) and al_truthy(xar_proper_list_p(p1)) and al_truthy(xar_proper_list_p(p2))):
        if al_num_eq(xar_proper_list_len(p1), xar_proper_list_len(p2)):
            return xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars)
        else:
            return True
    elif (pairp(p1) and pairp(p2) and al_eq(head(p1), sym("list")) and al_eq(head(p2), sym("list")) and al_truthy(xar_proper_list_p(p1)) and al_truthy(xar_proper_list_p(p2))):
        if al_num_eq(xar_proper_list_len(p1), xar_proper_list_len(p2)):
            return xar_mnorm_disjoint_list_p(tail(p1), tail(p2), vars)
        else:
            return True
    elif ((al_truthy(xar_mnorm_seq_kind_p(p1, sym("list"))) and al_truthy(xar_mnorm_seq_kind_p(p2, sym("vec")))) or (al_truthy(xar_mnorm_seq_kind_p(p1, sym("vec"))) and al_truthy(xar_mnorm_seq_kind_p(p2, sym("list"))))):
        return True
    else:
        return None

# Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap.
def xar_mnorm_seq_kind_p(p, kind):
    return (((al_eq(head(p), sym("vec")) if al_eq(kind, sym("vec")) else (al_eq(head(p), sym("cons")) or al_eq(head(p), sym("list")))) if symbolp(head(p)) else None) if pairp(p) else None)

# Tests whether some pair of corresponding sub-patterns is disjoint.
def xar_mnorm_disjoint_list_p(ps1, ps2, vars):
    if ((not pairp(ps1)) or (not pairp(ps2))):
        return None
    elif al_truthy(xar_mnorm_disjoint_p(head(ps1), head(ps2), vars)):
        return True
    else:
        return xar_mnorm_disjoint_list_p(tail(ps1), tail(ps2), vars)

# Tests whether the alternatives of an `or` pattern are pairwise disjoint.
def xar_mnorm_alts_disjoint_p(alts, vars):
    if (alts is None):
        return True
    elif al_truthy(xar_mnorm_disjoint_all_p(head(alts), tail(alts), vars)):
        return xar_mnorm_alts_disjoint_p(tail(alts), vars)
    else:
        return None

# Tests whether an alternative is disjoint from every alternative in a list.
def xar_mnorm_disjoint_all_p(p, ps, vars):
    if (ps is None):
        return True
    elif al_truthy(xar_mnorm_disjoint_p(p, head(ps), vars)):
        return xar_mnorm_disjoint_all_p(p, tail(ps), vars)
    else:
        return None

# Finds a variable-binding `or` the target cannot render faithfully: any in Go (its if-chain drops `or` bindings), a
# guarded overlapping one in Rust/Erlang (they re-run the guard per alternative, Alien runs it on the first match).
def xar_mnorm_bad_or_p(pat, vars, lang, hasg):
    if (not (pairp(pat) and al_truthy(xar_proper_list_p(pat)) and symbolp(head(pat)))):
        return None
    elif (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
        return None
    elif (al_eq(head(pat), sym("or")) and (al_len(xar_mnorm_alt_vars(pat, vars, {})) > 0) and (al_equal(lang, "go") or (al_truthy(hasg) and (al_equal(lang, "rust") or al_equal(lang, "erl")) and (not al_truthy(xar_mnorm_alts_disjoint_p(tail(pat), vars)))))):
        return True
    else:
        return xar_mnorm_bad_or_list_p(tail(pat), vars, lang, hasg)

# Tests whether any sub-pattern contains an unsupported binding `or`.
def xar_mnorm_bad_or_list_p(pats, vars, lang, hasg):
    if (not pairp(pats)):
        return None
    elif al_truthy(xar_mnorm_bad_or_p(head(pats), vars, lang, hasg)):
        return True
    else:
        return xar_mnorm_bad_or_list_p(tail(pats), vars, lang, hasg)

# Normalizes and validates the clause patterns of a `match`/`recv-match` clause list (`:after` arms kept).
def xar_mnorm_clauses(cls, vars, lang, racc):
    if (cls is None):
        return reverse(racc)
    elif (not pairp(cls)):
        return xar_rev_append(racc, cls)
    elif (not pairp(head(cls))):
        return xar_mnorm_clauses(tail(cls), vars, lang, cons(head(cls), racc))
    else:
        cl = head(cls)
        pat = head(cl)
        hasg = (pairp(tail(cl)) and (symbolp(head(tail(cl))) and (al_bool((not (head(tail(cl)) is None))) and al_equal(string_downcase(str(head(tail(cl)))), ":when"))))
        if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), ":after")):
            return xar_mnorm_clauses(tail(cls), vars, lang, cons(cl, racc))
        elif (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
            return xar_mnorm_clauses(tail(cls), vars, lang, cons(cons(sym("_"), tail(cl)), racc))
        else:
            xar_mnorm_check_pat(pat, vars)
            if al_truthy(xar_mnorm_bad_or_p(pat, vars, lang, hasg)):
                raise RuntimeError(("Match error: go rendering does not support variable-binding or-patterns" if al_equal(lang, "go") else ("Match error: " + lang + " rendering does not support a guarded variable-binding or-pattern" + " with overlapping alternatives")))
            return xar_mnorm_clauses(tail(cls), vars, lang, cons(cl, racc))

# Normalizes the clause patterns of one `match`/`recv-match` form.
def xar_mnorm_match_form(e, vars, lang):
    if al_eq(head(e), sym("recv-match")):
        return cons(head(e), xar_mnorm_clauses(tail(e), vars, lang, None))
    elif pairp(tail(e)):
        return cons(head(e), cons(head(tail(e)), xar_mnorm_clauses(tail(tail(e)), vars, lang, None)))
    else:
        return e

# Explicit-stack rewriter applying `xar-mnorm-match-form` to every `match`/`recv-match`; quoted data untouched.
def xar_mnorm_eval(e, vars, lang, kstk):
    if ((not pairp(e)) or (not al_truthy(xar_proper_list_p(e))) or al_eq(head(e), sym("quote")) or al_eq(head(e), sym("__xa_vec_lit")) or al_eq(head(e), sym("quasiquote"))):
        return xar_mnorm_cont(e, vars, lang, kstk)
    else:
        e2 = (xar_mnorm_match_form(e, vars, lang) if (al_eq(head(e), sym("match")) or al_eq(head(e), sym("recv-match"))) else e)
        return xar_mnorm_eval(head(e2), vars, lang, cons([None, tail(e2)], kstk))

# Continuation step of `xar-mnorm-eval` rebuilding normalized lists bottom-up.
def xar_mnorm_cont(val, vars, lang, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        done = cons(val, al_at(fr, 0))
        todo = al_at(fr, 1)
        if (todo is None):
            return xar_mnorm_cont(reverse(done), vars, lang, tail(kstk))
        else:
            return xar_mnorm_eval(head(todo), vars, lang, cons([done, tail(todo)], tail(kstk)))

# Normalizes every match clause pattern of a program before rendering it in `lang`.
def xar_mnorm_forms(forms, lang):
    return xar_mnorm_eval(forms, xar_mnorm_variants(forms, {}), lang, None)

# Full rendering pipeline: pre-scan, injective mangling, PascalCase collision fix, banner, body,
# minimal `al_*` prelude, and UTF-8 byte escaping.
def xar_render_program_with_cases(forms0, lang, annotate, cases, docmap):
    forms = (forms0 if al_equal(lang, "compact") else xar_mnorm_forms(forms0, lang))
    return xar_render_program_dispatch(forms, lang, annotate, cases, docmap)

# Dispatches a (normalized) program to the compact, Go, Erlang or shared py/js/ts/rust renderer.
def xar_render_program_dispatch(forms, lang, annotate, cases, docmap):
    if al_equal(lang, "compact"):
        return xar_render_compact(forms, "", (map_put({}, "annotate", True) if al_truthy(annotate) else {}))
    elif al_equal(lang, "go"):
        return xar_render_go_program_full(forms, annotate, cases, docmap)
    elif al_equal(lang, "erl"):
        return xar_render_erl_program_docs(forms, annotate, cases, docmap)
    else:
        r = (lambda stats: (lambda stbl: (lambda banner0: (lambda body: (lambda banner: (lambda prelude: (lambda out: [out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)])(xar_fix_bytes((banner if al_num_eq(al_len(body), 0) else (banner + prelude + "\n" + body)), lang)))(xar_render_prelude(body, lang)))(((banner0 + "from __future__ import annotations\n") if (al_equal(lang, "py") and (not al_truthy(xar_str_contains_p(banner0, "from __future__ import annotations"))) and (("__has_type_alias" in stbl) or al_truthy(xar_str_contains_p(body, "Callable[")))) else banner0)))(xar_render_top_loop_env(forms, stbl, lang, annotate, xar_env_seed_top_defs(forms, xar_env_empty_s(lang, stbl), lang), docmap, "t:", 0, None)))(xar_render_banner(stats, lang)))(xar_fix_pascal_collisions(map_put(al_at(stats, 7), ("__kw_" + lang), xar_build_mangle(forms, lang)))))(xar_prescan_with_cases(forms, cases))
        return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Render a parsed program while scanning raw source text first to preserve original type/variant
# casing and positional docblocks across all rendered target languages.
def xar_render_program_src(src, forms, lang, annotate):
    docmap = ({} if al_equal(lang, "compact") else xar_scan_docblocks(src))
    return xar_render_program_with_cases(forms, lang, annotate, xar_scan_decl_cases(src), docmap)

# Render a parsed program without raw source casing metadata.
def xar_render_program(forms, lang, annotate):
    return xar_render_program_with_cases(forms, lang, annotate, {}, {})

# Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache.
def xar_go_tabs_loop(n, acc):
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 4):
        return xar_go_tabs_loop(al_wrap((n - 4)), cons("\t\t\t\t", acc))
    else:
        return xar_go_tabs_loop(al_wrap((n - 1)), cons("\t", acc))

# Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6.
def xar_go_indent(lvl):
    __xar_case_k = lvl
    if al_equal(__xar_case_k, 0):
        return ""
    elif al_equal(__xar_case_k, 1):
        return "\t"
    elif al_equal(__xar_case_k, 2):
        return "\t\t"
    elif al_equal(__xar_case_k, 3):
        return "\t\t\t"
    elif al_equal(__xar_case_k, 4):
        return "\t\t\t\t"
    elif al_equal(__xar_case_k, 5):
        return "\t\t\t\t\t"
    elif al_equal(__xar_case_k, 6):
        return "\t\t\t\t\t\t"
    else:
        return xar_go_tabs_loop(lvl, None)

# Format a byte as a two-digit Go `\xNN` escape for ASCII control bytes or invalid UTF-8 sequences.
def xar_go_hex_byte(cc):
    return ("\\x" + xar_hex_nibble(((cc >> 4) & 15)) + xar_hex_nibble((cc & 15)))

# Map ASCII control characters, quotes, and backslashes to canonical Go double-quoted string escapes.
def xar_go_esc_ascii(cc):
    __xar_case_k = cc
    if al_equal(__xar_case_k, 10):
        return "\\n"
    elif al_equal(__xar_case_k, 13):
        return "\\r"
    elif al_equal(__xar_case_k, 9):
        return "\\t"
    elif al_equal(__xar_case_k, 34):
        return "\\\""
    elif al_equal(__xar_case_k, 92):
        return "\\\\"
    else:
        return xar_go_hex_byte(cc)

# Go double-quoted string literal: valid UTF-8 passes verbatim, ASCII ctrl/quote/backslash
# and any non-UTF-8 raw byte are escaped as \n/\r/\t/\"/\\/\xNN (100% lossless in Go).
def xar_go_escape_str_loop(s, i, n, seg, acc):
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(cons("\"", reverse(cons("\"", acc2))))
    else:
        cc = al_at(s, i)
        if (cc < 128):
            if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32) or al_num_eq(cc, 127)):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_go_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_go_esc_ascii(cc), acc2))
            else:
                return xar_go_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc)
        else:
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_go_escape_str_loop(s, al_wrap((i + k)), n, seg, acc)
            else:
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_go_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_go_hex_byte(cc), acc2))

# Wrap a byte string in a lossless Go double-quoted literal, preserving valid UTF-8 and escaping raw bytes.
def xar_go_escape_str(s):
    return xar_go_escape_str_loop(s, 0, al_len(s), 0, None)

# Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
# (including comments/docblocks/annotations).
def xar_go_fix_utf8_loop(s, i, n, seg, acc):
    if (i >= n):
        return bytes_concat(reverse((cons(al_sub(s, seg, n), acc) if (n > seg) else acc)))
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 0):
            return xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))
        elif (cc < 128):
            return xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, seg, acc)
        else:
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_go_fix_utf8_loop(s, al_wrap((i + k)), n, seg, acc)
            else:
                return xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)))

# Replace NUL and invalid UTF-8 bytes in rendered Go output with `?` so `gofmt` accepts comments and annotations.
def xar_go_fix_utf8(s):
    return xar_go_fix_utf8_loop(s, 0, al_len(s), 0, None)

# Return the set of Go reserved keywords that mangled identifiers must avoid colliding with.
def xar_go_kw_map() -> dict[Any, Any]:
    return xar_list_to_set(["break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough", "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range", "return", "select", "struct", "switch", "type", "var"])

# List all `al*` runtime helper functions that the selective Go prelude can emit on demand.
def xar_go_helper_names() -> XarStrList:
    return ["alSym", "alTruthy", "alAnd", "alOr", "alEq", "alEqual", "alDiv", "alMod", "alWrap", "alAt", "alVecRef", "alVecGetOr", "alLen", "alSub", "alInt", "alStr", "alCat", "alCons", "alHead", "alListHeadOr", "alTail", "alIsPair", "alIsVec", "alList", "alGet", "alMapGetOr", "alPut", "alHas", "alDel", "alApply", "alAssert", "alBigInt", "alNaN", "alInf", "alCatchReturn", "alReturnVal", "alFuture", "alForce", "alRecv", "alRecvTimeout", "alQuasiquote", "alUnquote", "alUnquoteSplice", "alValues"]

# Return Go predeclared types, constants, builtins, and renderer helpers that user definitions must not shadow.
def xar_go_internal_names() -> XarStrSet:
    return xar_list_to_set(xar_append_fast(["AlSym", "AlPid", "AlPair", "any", "bool", "byte", "comparable", "complex64", "complex128", "error", "float32", "float64", "int", "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16", "uint32", "uint64", "uintptr", "true", "false", "iota", "nil", "append", "cap", "clear", "close", "complex", "copy", "delete", "imag", "len", "make", "max", "min", "new", "panic", "print", "println", "real", "recover"], xar_go_helper_names()))

# Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers.
def xar_go_san_special(cc):
    __xar_case_k = cc
    if al_equal(__xar_case_k, 63):
        return "P"
    elif al_equal(__xar_case_k, 33):
        return "Bang"
    elif al_equal(__xar_case_k, 35):
        return "Hash"
    elif al_equal(__xar_case_k, 43):
        return "Plus"
    elif al_equal(__xar_case_k, 42):
        return "Star"
    elif al_equal(__xar_case_k, 47):
        return "Div"
    elif al_equal(__xar_case_k, 60):
        return "Lt"
    elif al_equal(__xar_case_k, 62):
        return "Gt"
    elif al_equal(__xar_case_k, 61):
        return "Eq"
    elif al_equal(__xar_case_k, 46):
        return "Dot"
    elif al_equal(__xar_case_k, 58):
        return "_"
    else:
        return "_"

# Convert raw Alien symbol bytes into lowerCamelCase Go identifier chunks, translating `->` to `to`/`To`.
def xar_go_san_loop(s, i, n, cap_next, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            tok = ("to" if (acc is None) else "To")
            return xar_go_san_loop(s, al_wrap((i + 2)), n, True, cons(tok, acc))
        elif al_num_eq(cc, 45):
            return xar_go_san_loop(s, al_wrap((i + 1)), n, al_bool((not (acc is None))), (cons("_", acc) if (acc is None) else acc))
        elif al_truthy(xar_is_alnum_or_under(cc)):
            ch = (xar_cap_cc(cc) if (al_truthy(cap_next) and (cc >= 97) and (cc <= 122)) else bytes_byte(cc))
            return xar_go_san_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        else:
            return xar_go_san_loop(s, al_wrap((i + 1)), n, None, cons(xar_go_san_special(cc), acc))

# Check whether every byte of a Go identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
def xar_go_all_under_p(s, i, n):
    if (i >= n):
        return True
    elif al_num_eq(al_at(s, i), 95):
        return xar_go_all_under_p(s, al_wrap((i + 1)), n)
    else:
        return None

# Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions.
def xar_go_fix_head(s, kw):
    s1 = ("v_" if (al_num_eq(al_len(s), 0) or al_truthy(xar_go_all_under_p(s, 0, al_len(s)))) else s)
    c0 = al_at(s1, 0)
    s2 = (("_" + s1) if ((c0 >= 48) and (c0 <= 57)) else s1)
    if (s2 in kw):
        return (s2 + "_")
    else:
        return s2

# Sanitize each dot-separated segment of an Alien module path for Go selector formatting.
def xar_go_fmt_mod_segs(segs, kw, acc):
    if (segs is None):
        return reverse(acc)
    else:
        return xar_go_fmt_mod_segs(tail(segs), kw, cons(xar_go_sanitize_ident(head(segs), kw), acc))

# Format a dotted Alien module path as a dot-joined sequence of sanitized Go identifiers.
def xar_go_fmt_mod_path(modraw, kw):
    segs = xar_split_dot_loop(modraw, 0, al_len(modraw), 0, None)
    fsegs = xar_go_fmt_mod_segs(segs, kw, None)
    return string_join(fsegs, ".")

# Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid.
def xar_go_sanitize_ident_base(raw, kw):
    if al_equal(raw, "_"):
        return "_"
    else:
        n = al_len(raw)
        sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
        if ((sl > 0) and (al_wrap((sl + 1)) < n) and al_truthy(xar_qual_prefix_ok(al_sub(raw, 0, sl), kw))):
            pfx = al_sub(raw, 0, sl)
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            return (xar_go_fmt_mod_path(pfx, kw) + "." + xar_go_sanitize_ident(mem, kw))
        else:
            return xar_go_fix_head(xar_go_san_loop(raw, 0, n, None, None), kw)

# Look up the injective mangled Go identifier for a symbol, falling back to base sanitization when uncollided.
def xar_go_sanitize_ident(raw, kw):
    if al_equal(raw, "_"):
        return "_"
    elif (not (kw.get(("mg: " + raw)) is None)):
        return kw.get(("mg: " + raw))
    else:
        return xar_go_sanitize_ident_base(raw, kw)

# Convert a raw Alien name to a keyword-safe PascalCase Go identifier for types and generic parameters.
def xar_go_pascal_ident(raw, kw):
    base = xar_pascal_loop(raw, 0, al_len(raw), True, None)
    return xar_go_fix_head(base, kw)

# Uppercase an ASCII leading lowercase letter so Go struct fields are exported.
def xar_go_ucfirst(s):
    if al_num_eq(al_len(s), 0):
        return "_"
    else:
        c0 = al_at(s, 0)
        if ((c0 >= 97) and (c0 <= 122)):
            return (bytes_byte(al_wrap((c0 - 32))) + al_sub(s, 1, al_len(s)))
        else:
            return s

# Format an Alien struct or ADT variant field name as an exported PascalCase Go field identifier.
def xar_go_field_name(raw, kw):
    base = xar_go_sanitize_ident(raw, kw)
    if al_equal(base, "_"):
        return "_"
    else:
        return xar_go_fix_head(xar_go_ucfirst(base), kw)

# Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names.
def xar_go_user_defs_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        f = head(stk)
        rest = tail(stk)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_go_user_defs_loop(rest, acc)
        elif ((al_eq(head(f), sym("def")) or al_eq(head(f), sym("defun")) or al_eq(head(f), sym("def-")) or al_eq(head(f), sym("defun-local"))) and pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_go_user_defs_loop(rest, map_put(acc, fraw, True))
        elif (al_eq(head(f), sym("defmacro")) and pairp(tail(f)) and symbolp(head(tail(f)))):
            return xar_go_user_defs_loop(rest, map_put(acc, str(head(tail(f))), True))
        elif (al_eq(head(f), sym("module")) and pairp(tail(f))):
            return xar_go_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        else:
            return xar_go_user_defs_loop(rest, acc)

# Precompute the set of base Go identifiers in a program so collision suffixes never clash with existing symbols.
def xar_go_mangle_bases(names, kw, acc):
    if (names is None):
        return acc
    else:
        return xar_go_mangle_bases(tail(names), kw, map_put(acc, xar_go_sanitize_ident_base(head(names), kw), True))

# Assign unique Go identifiers across all symbols, suffixing collisions while allowing unshadowed internal references.
def xar_go_mangle_assign(names, kw, bases, taken, ov, udefs):
    if (names is None):
        return (taken, ov)
    else:
        raw = head(names)
        b = xar_go_sanitize_ident_base(raw, kw)
        owner_ok = (al_equal(taken.get(b), sym("internal")) and al_bool((udefs.get(raw) is None)))
        if (al_equal(raw, "_") or (not (b in taken)) or al_truthy(owner_ok)):
            return xar_go_mangle_assign(tail(names), kw, bases, map_put(taken, b, raw), ov, udefs)
        else:
            cand = xar_mangle_fresh(b, 2, taken, bases)
            return xar_go_mangle_assign(tail(names), kw, bases, map_put(taken, cand, raw), map_put(ov, ("mg: " + raw), cand), udefs)

# Build the per-program Go keyword and injective mangling map preventing symbol, builtin, and helper collisions.
def xar_go_build_mangle(forms):
    kw00 = map_put(xar_go_kw_map(), "qm-on", True)
    kw0 = xar_merge_map(kw00, xar_qual_mods_loop(forms, {}))
    names = xar_collect_syms_loop([forms], {}, None)
    bases = xar_go_mangle_bases(names, kw0, {})
    udefs = xar_go_user_defs_loop(forms, {})
    inames = xar_go_internal_names()
    res0 = map_put(xar_list_to_set(xar_go_helper_names()), "_", True)
    taken0 = xar_mark_internal(map_keys(inames), res0)
    kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0)
    taken, ov = xar_go_mangle_assign(names, kw0, bases, taken0, {}, udefs)
    return xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov))

# Fetch the prebuilt Go mangling/keyword table from the symbol table, falling back to the base keyword set.
def xar_go_stbl_kw(stbl):
    k = (None if (stbl is None) else stbl.get("__kw_go"))
    if (k is None):
        return xar_go_kw_map()
    else:
        return k

# Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause.
def xar_go_detect_sole_mod(forms):
    if (pairp(forms) and (tail(forms) is None) and pairp(head(forms)) and symbolp(head(head(forms))) and al_equal(str(head(head(forms))), "module") and pairp(tail(head(forms))) and symbolp(head(tail(head(forms))))):
        return string_downcase(str(head(tail(head(forms)))))
    else:
        return None

# Return the final segment of a dot-split module name list.
def xar_go_last_dot_seg(segs):
    if (tail(segs) is None):
        return head(segs)
    else:
        return xar_go_last_dot_seg(tail(segs))

# Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name.
def xar_go_pkg_clean_loop(s, i, n, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        cc = al_at(s, i)
        if ((cc >= 97) and (cc <= 122)):
            return xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        elif ((cc >= 65) and (cc <= 90)):
            return xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(al_wrap((cc + 32))), acc))
        elif ((cc >= 48) and (cc <= 57)):
            return xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        elif (al_num_eq(cc, 95) or al_num_eq(cc, 45)):
            return xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons("_", acc))
        else:
            return xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, acc)

# Derive a valid Go `package` identifier from a sole top-level module, defaulting to `alien` when absent or invalid.
def xar_go_pkg_name(sole_mod, kw):
    if (sole_mod is None):
        return "alien"
    else:
        segs = xar_split_dot_loop(sole_mod, 0, al_len(sole_mod), 0, None)
        last = xar_go_last_dot_seg(segs)
        clean = xar_go_pkg_clean_loop(last, 0, al_len(last), None)
        if (al_num_eq(al_len(clean), 0) or al_equal(clean, "_") or ((al_at(clean, 0) >= 48) and (al_at(clean, 0) <= 57)) or (clean in kw)):
            return "alien"
        else:
            return clean

# Check whether a module name is the file's sole top-level module so its declarations omit redundant prefixes.
def xar_go_sole_mod_p(mlow, stbl):
    return (al_bool((not (mlow is None))) and (al_bool((not (stbl is None))) and al_equal(mlow, stbl.get("__go_sole_mod"))))

# Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes.
def xar_go_mod_flat_segs(segs, kw, acc):
    if (segs is None):
        return string_join(reverse(acc), "_")
    else:
        return xar_go_mod_flat_segs(tail(segs), kw, cons(xar_go_sanitize_ident(head(segs), kw), acc))

# Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module.
def xar_go_mod_flat_pfx(mlow, kw):
    return xar_go_mod_flat_segs(xar_split_dot_loop(mlow, 0, al_len(mlow), 0, None), kw, None)

# Concatenate PascalCase segments of a module path for flattened Go type prefixes.
def xar_go_mod_pascal_segs(segs, kw, acc):
    if (segs is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_go_mod_pascal_segs(tail(segs), kw, cons(xar_go_pascal_ident(head(segs), kw), acc))

# Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module.
def xar_go_mod_pascal_pfx(mlow, kw):
    return xar_go_mod_pascal_segs(xar_split_dot_loop(mlow, 0, al_len(mlow), 0, None), kw, None)

# Create a fresh Go lexical scope environment backed by the symbol table's mangling map.
def xar_go_env_empty(stbl):
    return [{}, {}, xar_go_stbl_kw(stbl), None, {}, {}]

# Allocate a collision-free Go local variable name, appending numeric suffixes when shadowing an in-scope or internal name.
def xar_go_env_alloc(raw_sym, env):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_v")
    kw = xar_env_kw(env)
    base = xar_go_sanitize_ident(raw, kw)
    rmap = xar_env_rmap(env)
    used = xar_env_used(env)
    need_fresh = (al_bool((base in used)) or al_bool((("int: " + base) in kw)))
    chosen = (xar_env_fresh_loop(base, 2, used, kw) if al_truthy(need_fresh) else base)
    nrmap = map_put(rmap, raw, chosen)
    nused = map_put(used, chosen, True)
    return (chosen, [nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])

# Allocate a fresh Go local variable name while keeping `_` intact as Go's blank identifier.
def xar_go_env_alloc_wild(raw_sym, env):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_")
    if al_equal(raw, "_"):
        return ("_", env)
    else:
        return xar_go_env_alloc(raw_sym, env)

# Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing.
def xar_go_lookup_pascal(raw, env, stbl, kw):
    tmod, mem = xar_resolve_mod_sym(raw, True, env, stbl)
    if (not (tmod is None)):
        qlow = (tmod + "/" + string_downcase(mem))
        hit = (None if (stbl is None) else stbl.get(("__pascal_" + qlow)))
        mbase = (xar_pascal_loop(mem, 0, al_len(mem), True, None) if (hit is None) else hit)
        if al_truthy(xar_go_sole_mod_p(tmod, stbl)):
            return xar_go_fix_head(mbase, kw)
        else:
            return xar_go_fix_head((xar_go_mod_pascal_pfx(tmod, kw) + "__" + mbase), kw)
    else:
        n = al_len(raw)
        sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = al_sub(raw, 0, sl)
            mem_2 = al_sub(raw, al_wrap((sl + 1)), n)
            low = string_downcase(raw)
            hit = (None if (stbl is None) else stbl.get(("__pascal_" + low)))
            mbase = (xar_pascal_loop(mem_2, 0, al_len(mem_2), True, None) if (hit is None) else hit)
            return (xar_go_fmt_mod_path(pfx, kw) + "." + xar_go_fix_head(mbase, kw))
        else:
            low = string_downcase(raw)
            hit = (None if (stbl is None) else stbl.get(("__pascal_" + low)))
            base = (xar_pascal_loop(raw, 0, al_len(raw), True, None) if (hit is None) else hit)
            return xar_go_fix_head(base, kw)

# Resolve a symbol reference in Go by checking local bindings, module-qualified targets, and injective mangling in order.
def xar_go_env_lookup(raw, env, stbl):
    hit = xar_env_rmap(env).get(raw)
    if al_truthy(hit):
        return hit
    else:
        kw = xar_env_kw(env)
        tmod, mem = xar_resolve_mod_sym(raw, None, env, stbl)
        if (not (tmod is None)):
            if al_truthy(xar_go_sole_mod_p(tmod, stbl)):
                return xar_go_sanitize_ident(mem, kw)
            else:
                return xar_go_fix_head((xar_go_mod_flat_pfx(tmod, kw) + "__" + xar_go_sanitize_ident(mem, kw)), kw)
        else:
            return xar_go_sanitize_ident(raw, kw)

# Mark sanitized imported symbol names as used in the Go scope environment to prevent local shadowing collisions.
def xar_go_add_used_idents(ks, kw, used):
    if (ks is None):
        return used
    else:
        return xar_go_add_used_idents(tail(ks), kw, map_put(used, xar_go_sanitize_ident(head(ks), kw), True))

# Update Go scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
def xar_go_env_apply_import(env, f, stbl):
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return env
    else:
        tm = string_downcase(str(head(tail(f))))
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
        apfx = (string_downcase(str(alias)) if al_truthy(has_al) else tm)
        al0 = xar_env_aliases(env)
        al1 = map_put(({} if (al0 is None) else al0), apfx, tm)
        uq0 = (lambda m: ({} if (m is None) else m))(xar_env_unqual(env))
        uq1 = (xar_env_add_only(uq0, tm, onlys) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else (uq0 if al_truthy(has_al) else (lambda exp_all: (lambda exps: (xar_env_add_keys(uq0, tm, map_keys(exps)) if ((not al_truthy(exp_all)) and (not (exps is None))) else (lambda defs: (uq0 if (defs is None) else xar_env_add_keys(uq0, tm, map_keys(defs))))((None if (stbl is None) else stbl.get(("__mod_defs_" + tm))))))((None if (stbl is None) else stbl.get(("__mod_exps_" + tm)))))((None if (stbl is None) else stbl.get(("__mod_exp_all_" + tm))))))
        kw = xar_env_kw(env)
        u1 = xar_go_add_used_idents(map_keys(uq1), kw, xar_env_used(env))
        u2 = map_put(u1, xar_go_sanitize_ident(apfx, kw), True)
        return xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)

# Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them.
def xar_go_collect_mod_flat_defs(forms, kw, mlow, stbl, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f)) and (xar_proper_list_len(f) >= 3) and (((al_eq(head(f), sym("defun")) or al_eq(head(f), sym("defun-local")) or al_eq(head(f), sym("def")) or al_eq(head(f), sym("def-"))) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f)))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            base_fn = xar_go_sanitize_ident(fraw, kw)
            flat_fn = (base_fn if al_truthy(xar_go_sole_mod_p(mlow, stbl)) else xar_go_fix_head((xar_go_mod_flat_pfx(mlow, kw) + "__" + base_fn), kw))
            return xar_go_collect_mod_flat_defs(rem, kw, mlow, stbl, map_put(used, flat_fn, True))
        else:
            return xar_go_collect_mod_flat_defs(rem, kw, mlow, stbl, used)

# Pre-register top-level and nested module function names in the Go used-identifier set before rendering bodies.
def xar_go_collect_top_defs(forms, kw, curmod, stbl, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_go_collect_top_defs(rem, kw, curmod, stbl, used)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if ((flen >= 3) and (((al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                base_fn = xar_go_sanitize_ident(fraw, kw)
                u1 = map_put(used, base_fn, True)
                u2 = (map_put(u1, xar_go_fix_head((xar_go_mod_flat_pfx(curmod, kw) + "__" + base_fn), kw), True) if ((not (curmod is None)) and (not al_truthy(xar_go_sole_mod_p(curmod, stbl)))) else u1)
                return xar_go_collect_top_defs(rem, kw, curmod, stbl, u2)
            elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                mlow = string_downcase(str(head(tail(f))))
                u1 = xar_go_collect_mod_flat_defs(tail(tail(f)), kw, mlow, stbl, used)
                return xar_go_collect_top_defs(rem, kw, curmod, stbl, u1)
            else:
                return xar_go_collect_top_defs(rem, kw, curmod, stbl, used)

# Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope.
def xar_go_seed_def_names(forms, rmap, kw, curmod, stbl):
    if (forms is None):
        return rmap
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and (xar_proper_list_len(f) >= 3) and (((al_eq(head(f), sym("def")) or al_eq(head(f), sym("defun")) or al_eq(head(f), sym("def-")) or al_eq(head(f), sym("defun-local"))) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f)))))):
            _fsym, raw, _tps = xar_split_fn_hdr(head(tail(f)))
            base = xar_go_sanitize_ident(raw, kw)
            nm = (xar_go_fix_head((xar_go_mod_flat_pfx(curmod, kw) + "__" + base), kw) if ((not (curmod is None)) and (not al_truthy(xar_go_sole_mod_p(curmod, stbl)))) else base)
            return xar_go_seed_def_names(tail(forms), map_put(rmap, raw, nm), kw, curmod, stbl)
        else:
            return xar_go_seed_def_names(tail(forms), rmap, kw, curmod, stbl)

# Seed a Go scope environment with top-level definition names and used-identifier reservations before rendering.
def xar_go_env_seed_top_defs(forms, env, stbl):
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    u1 = xar_go_collect_top_defs(forms, kw, cm, stbl, xar_env_used(env))
    rm = xar_go_seed_def_names(forms, xar_env_rmap(env), kw, cm, stbl)
    return [rm, u1, kw, cm, xar_env_aliases(env), xar_env_unqual(env)]

# Translate a list of Alien type expressions into Go type strings while respecting generic type parameters in scope.
def xar_go_render_type_list(tys, kw, env, stbl, tpset, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xar_go_render_type_list(tail(tys), kw, env, stbl, tpset, cons(xar_go_render_type_tp(head(tys), kw, env, stbl, tpset), acc))

# Translate an Alien gradual type (primitives, slices, maps, pairs, funcs, generic ADTs) into Go type syntax.
def xar_go_render_type_tp(ty, kw, env, stbl, tpset):
    eff_tp = xar_eff_tpset(tpset, stbl)
    if symbolp(ty):
        isb, nm = xar_strip_bang(string_downcase(str(ty)))
        raw_sym = (al_sub(str(ty), 1, al_len(str(ty))) if al_truthy(isb) else str(ty))
        if ((not (eff_tp is None)) and (nm in eff_tp)):
            hit = eff_tp.get(nm)
            if stringp(hit):
                return hit
            else:
                return xar_go_pascal_ident(nm, kw)
        elif (al_equal(nm, "i64") or al_equal(nm, "int") or al_equal(nm, "fixnum")):
            return "int64"
        elif al_truthy(xar_str_eq2(nm, "f64", "float")):
            return "float64"
        elif al_truthy(xar_str_eq2(nm, "bool", "boolean")):
            return "bool"
        elif (al_equal(nm, "str") or al_equal(nm, "string") or al_equal(nm, "slice")):
            return "string"
        elif al_truthy(xar_str_eq2(nm, "sym", "symbol")):
            return "AlSym"
        elif al_equal(nm, "f64-vec"):
            return "[]float64"
        elif al_equal(nm, "i64-vec"):
            return "[]int64"
        elif al_equal(nm, "f32-vec"):
            return "[]float32"
        elif al_equal(nm, "i32-vec"):
            return "[]int32"
        elif al_equal(nm, "u8-vec"):
            return "[]uint8"
        elif al_equal(nm, "pid"):
            return "AlPid"
        elif (al_equal(nm, "any") or al_equal(nm, "val") or al_equal(nm, "t")):
            return "any"
        elif (al_equal(nm, "list") or al_equal(nm, "vec") or al_equal(nm, "vector") or al_equal(nm, "pvec")):
            return "[]any"
        elif al_equal(nm, "map"):
            return "map[any]any"
        elif al_equal(nm, "pair"):
            return "AlPair"
        else:
            return xar_go_lookup_pascal(raw_sym, env, stbl, kw)
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        if (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            elem = (xar_go_render_type_tp(head(args), kw, env, stbl, tpset) if pairp(args) else "any")
            return ("[]" + elem)
        elif al_equal(hn, "map"):
            kt = (xar_go_render_type_tp(head(args), kw, env, stbl, tpset) if pairp(args) else "any")
            vt = (xar_go_render_type_tp(head(tail(args)), kw, env, stbl, tpset) if (pairp(args) and pairp(tail(args))) else "any")
            return ("map[" + kt + "]" + vt)
        elif al_equal(hn, "pair"):
            at = (xar_go_render_type_tp(head(args), kw, env, stbl, tpset) if pairp(args) else "any")
            bt = (xar_go_render_type_tp(head(tail(args)), kw, env, stbl, tpset) if (pairp(args) and pairp(tail(args))) else "any")
            return ("struct{ Head " + at + "; Tail " + bt + " }")
        elif al_equal(hn, "values"):
            return "[]any"
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            ps = (xar_go_render_type_list(head(args), kw, env, stbl, tpset, None) if (pairp(args) and al_truthy(xar_proper_list_p(head(args)))) else None)
            rt = (xar_go_render_ret_type_tp(head(tail(args)), kw, env, stbl, tpset) if (pairp(args) and pairp(tail(args))) else "any")
            if al_num_eq(al_len(rt), 0):
                return ("func(" + string_join(ps, ", ") + ")")
            else:
                return ("func(" + string_join(ps, ", ") + ") " + rt)
        elif al_equal(hn, "struct"):
            if (pairp(args) and (tail(args) is None)):
                return xar_go_render_type_tp(head(args), kw, env, stbl, tpset)
            else:
                return "any"
        else:
            cname = xar_go_lookup_pascal(str(head(ty)), env, stbl, kw)
            ts = xar_go_render_type_list(args, kw, env, stbl, eff_tp, None)
            if (ts is None):
                return cname
            else:
                return (cname + "[" + string_join(ts, ", ") + "]")
    else:
        return "any"

# Translate an Alien type expression into Go syntax without active generic type parameters.
def xar_go_render_type(ty, kw, env, stbl):
    return xar_go_render_type_tp(ty, kw, env, stbl, None)

# Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax.
def xar_go_render_ret_type_tp(ty, kw, env, stbl, tpset):
    if (pairp(ty) and symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), "values")):
        ts = xar_go_render_type_list(tail(ty), kw, env, stbl, tpset, None)
        n = xar_proper_list_len(ts)
        if al_num_eq(n, 0):
            return ""
        elif al_num_eq(n, 1):
            return head(ts)
        else:
            return ("(" + string_join(ts, ", ") + ")")
    else:
        return xar_go_render_type_tp(ty, kw, env, stbl, tpset)

# Format a Go function return type without active generic type parameters.
def xar_go_render_ret_type(ty, kw, env, stbl):
    return xar_go_render_ret_type_tp(ty, kw, env, stbl, None)

# Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2 for native Go multi-return.
def xar_go_multi_ret_ty_p(ty):
    return (pairp(ty) and (symbolp(head(ty)) and (al_equal(string_downcase(str(head(ty))), "values") and al_bool((xar_proper_list_len(tail(ty)) >= 2)))))

# Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions.
def xar_go_any_tuple(n, acc):
    if (n <= 0):
        return ("(" + string_join(acc, ", ") + ")")
    else:
        return xar_go_any_tuple(al_wrap((n - 1)), cons("any", acc))

# Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return.
def xar_go_expr_values_arity(e):
    if (not (pairp(e) and symbolp(head(e)))):
        return 0
    else:
        hn = str(head(e))
        args = tail(e)
        if al_equal(hn, "values"):
            k = xar_proper_list_len(args)
            if (k >= 2):
                return k
            else:
                return 0
        elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
            if (pairp(args) and pairp(tail(args))):
                return xar_go_body_values_arity(tail(args))
            else:
                return 0
        elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
            if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                return xar_go_body_values_arity(tail(tail(args)))
            else:
                return 0
        elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
            return xar_go_body_values_arity(args)
        elif (al_equal(hn, "if") and (xar_proper_list_len(args) >= 2)):
            a1 = xar_go_expr_values_arity(head(tail(args)))
            if (a1 >= 2):
                return a1
            elif pairp(tail(tail(args))):
                return xar_go_expr_values_arity(head(tail(tail(args))))
            else:
                return 0
        else:
            return 0

# Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
def xar_go_body_values_arity(body):
    if (body is None):
        return 0
    elif (tail(body) is None):
        return xar_go_expr_values_arity(head(body))
    else:
        return xar_go_body_values_arity(tail(body))

# Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`.
def xar_go_int_lit(q):
    if ((q > 9223372036854775807) or (q < -9223372036854775808)):
        return ("alBigInt(\"" + str(q) + "\")")
    else:
        return str(q)

# Render an f64 literal for Go, mapping NaN and +/-Inf to zero-import `alNaN()` and `alInf` helpers.
def xar_go_f64_lit(x):
    t0 = str(x)
    if (not al_num_eq(x, x)):
        return "alNaN()"
    elif al_equal(t0, "inf"):
        return "alInf(1)"
    elif al_equal(t0, "-inf"):
        return "alInf(-1)"
    else:
        return t0

# Dispatch numeric literals to the Go integer or floating-point literal renderer.
def xar_go_num_lit(x):
    if f64p(x):
        return xar_go_f64_lit(x)
    else:
        return xar_go_int_lit(x)

# Fold reversed element expressions into nested `alCons(...)` calls to preserve dotted list tails in Go.
def xar_go_fold_cons(ritems, tail_str):
    if (ritems is None):
        return tail_str
    else:
        return xar_go_fold_cons(tail(ritems), ("alCons(" + head(ritems) + ", " + tail_str + ")"))

# Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails.
def xar_go_render_quote_list(xs, acc):
    if (xs is None):
        return ("[]any{" + string_join(reverse(acc), ", ") + "}")
    elif (pairp(xs) and (not (symbolp(head(xs)) and al_eq(head(xs), sym("__xa_vec_lit"))))):
        return xar_go_render_quote_list(tail(xs), cons(xar_go_render_quote(head(xs)), acc))
    else:
        return xar_go_fold_cons(acc, xar_go_render_quote(xs))

# Render quoted Alien data into Go literals (`nil`, `true`, `alSym`, slices, or dotted `alCons` pairs).
def xar_go_render_quote(q):
    if (q is None):
        return "nil"
    elif al_eq(q, True):
        return "true"
    elif numberp(q):
        return xar_go_int_lit(q)
    elif f64p(q):
        return xar_go_f64_lit(q)
    elif stringp(q):
        return xar_go_escape_str(q)
    elif symbolp(q):
        return ("alSym(" + xar_go_escape_str(str(q)) + ")")
    elif vecp(q):
        return xar_go_render_quote_list(xar_vec_to_list(q), None)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return xar_go_render_quote_list(tail(q), None)
        else:
            return xar_go_render_quote_list(q, None)
    else:
        return xar_go_escape_str(format_sexp(q))

# Render a quasiquoted list via `alList(...)` or `alCons` chains so embedded unquotes evaluate dynamically.
def xar_go_render_qq_list(xs, env, stbl, acc):
    if (xs is None):
        return ("alList(" + string_join(reverse(acc), ", ") + ")")
    elif pairp(xs):
        return xar_go_render_qq_list(tail(xs), env, stbl, cons(xar_go_render_qq(head(xs), env, stbl), acc))
    else:
        return xar_go_fold_cons(acc, xar_go_render_qq(xs, env, stbl))

# Render a quasiquoted template into Go expressions, translating unquote and splicing forms to `alUnquote*` helpers.
def xar_go_render_qq(q, env, stbl):
    if (q is None):
        return "nil"
    elif al_eq(q, True):
        return "true"
    elif numberp(q):
        return xar_go_int_lit(q)
    elif f64p(q):
        return xar_go_f64_lit(q)
    elif stringp(q):
        return xar_go_escape_str(q)
    elif symbolp(q):
        return ("alSym(" + xar_go_escape_str(str(q)) + ")")
    elif vecp(q):
        return xar_go_render_qq_list(xar_vec_to_list(q), env, stbl, None)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("unquote")) and pairp(tail(q))):
            return ("alUnquote(" + xar_go_render_expr(head(tail(q)), env, stbl) + ")")
        elif (symbolp(head(q)) and al_eq(head(q), sym("unquote-splicing")) and pairp(tail(q))):
            return ("alUnquoteSplice(" + xar_go_render_expr(head(tail(q)), env, stbl) + ")")
        elif (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return xar_go_render_qq_list(tail(q), env, stbl, None)
        else:
            return xar_go_render_qq_list(q, env, stbl, None)
    else:
        return xar_go_escape_str(format_sexp(q))

# Parenthesize a Go subexpression when needed so unary operators or calls bind safely.
def xar_go_wrap_recv(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return "nil"
    else:
        c0 = al_at(s, 0)
        c1 = al_at(s, -1)
        if (al_num_eq(c0, 45) or (al_truthy(xar_str_contains_p(s, " ")) and (not (al_num_eq(c0, 40) and al_num_eq(c1, 41))) and (not (al_num_eq(c0, 91) and al_num_eq(c1, 93))))):
            return ("(" + s + ")")
        else:
            return s

# Render each operand of a boolean `and`/`or` condition into Go boolean expressions.
def xar_go_render_cond_list(xs, env, stbl, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xar_go_render_cond_list(tail(xs), env, stbl, cons(xar_go_render_cond(head(xs), env, stbl), acc))

# Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`.
def xar_go_render_cond(expr, env, stbl):
    hn = (str(head(expr)) if (pairp(expr) and symbolp(head(expr))) else "")
    local = al_bool((not (xar_env_rmap(env).get(hn) is None)))
    args = (tail(expr) if pairp(expr) else None)
    n = xar_proper_list_len(args)
    if ((not al_truthy(local)) and al_equal(hn, "not") and al_num_eq(n, 1)):
        return ("(!" + xar_go_wrap_recv(xar_go_render_cond(head(args), env, stbl)) + ")")
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and (n >= 2)):
        return ("(" + string_join(xar_go_render_cond_list(args, env, stbl, None), (" && " if al_equal(hn, "and") else " || ")) + ")")
    else:
        s = xar_go_render_expr(expr, env, stbl)
        if al_truthy(xar_static_bool_p(expr, env)):
            return s
        else:
            return ("alTruthy(" + s + ")")

# Render value-producing `and`/`or` in Go, using native `&&`/`||` when statically boolean and lazy `alAnd`/`alOr` thunks otherwise.
def xar_go_render_andor(hn, args, env, stbl):
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        if al_equal(hn, "and"):
            return "true"
        else:
            return "nil"
    elif al_num_eq(n, 1):
        return xar_go_render_expr(head(args), env, stbl)
    elif al_truthy(xar_all_static_bool_p(args, env)):
        vals = xar_go_render_expr_list(args, env, stbl, None)
        return ("(" + string_join(vals, (" && " if al_equal(hn, "and") else " || ")) + ")")
    else:
        first_s = xar_go_render_expr(head(args), env, stbl)
        rest_s = xar_go_render_andor(hn, tail(args), env, stbl)
        return (("alAnd(" if al_equal(hn, "and") else "alOr(") + first_s + ", func() any { return " + rest_s + " })")

# Map Alien arithmetic, bitwise, and comparison primitives to their corresponding Go infix operator tokens.
def xar_go_infix_op(hn):
    if (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+")):
        return "+"
    elif (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
        return "-"
    elif (al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
        return "*"
    elif al_equal(hn, "f64/"):
        return "/"
    elif al_equal(hn, "fxand"):
        return "&"
    elif al_equal(hn, "fxor"):
        return "|"
    elif al_equal(hn, "fxxor"):
        return "^"
    elif al_equal(hn, "fxshl"):
        return "<<"
    elif al_equal(hn, "fxshr"):
        return ">>"
    elif (al_equal(hn, "<") or al_equal(hn, "fx<") or al_equal(hn, "f64<")):
        return "<"
    elif (al_equal(hn, "<=") or al_equal(hn, "fx<=") or al_equal(hn, "f64<=")):
        return "<="
    elif (al_equal(hn, ">") or al_equal(hn, "fx>") or al_equal(hn, "f64>")):
        return ">"
    elif (al_equal(hn, ">=") or al_equal(hn, "fx>=") or al_equal(hn, "f64>=")):
        return ">="
    elif (al_equal(hn, "=") or al_equal(hn, "fx=") or al_equal(hn, "f64=")):
        return "=="
    else:
        return None

# Check whether a Go infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
def xar_go_cmp_op_p(op):
    return (al_equal(op, "<") or (al_equal(op, "<=") or (al_equal(op, ">") or (al_equal(op, ">=") or al_equal(op, "==")))))

# Expand variadic Alien comparisons into pairwise Go `&&` conjunctions.
def xar_go_render_cmp_chain(op, vals, acc):
    if ((vals is None) or (tail(vals) is None)):
        return ("(" + string_join(reverse(acc), " && ") + ")")
    else:
        return xar_go_render_cmp_chain(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc))

# Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains.
def xar_go_render_infix_raw(hn, args, env, stbl):
    op = xar_go_infix_op(hn)
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        if (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+")):
            return "0"
        elif (al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
            return "1"
        else:
            return (xar_go_sanitize_ident(hn, xar_env_kw(env)) + "()")
    elif al_num_eq(n, 1):
        a0 = xar_go_render_expr(head(args), env, stbl)
        if (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
            return ("(-" + xar_go_wrap_recv(a0) + ")")
        elif (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+") or al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
            return a0
        else:
            return (xar_go_sanitize_ident(hn, xar_env_kw(env)) + "(" + a0 + ")")
    elif (al_truthy(xar_go_cmp_op_p(op)) and (n >= 3)):
        return xar_go_render_cmp_chain(op, xar_go_render_expr_list(args, env, stbl, None), None)
    else:
        vals = xar_go_render_expr_list(args, env, stbl, None)
        return ("(" + string_join(vals, (" " + op + " ")) + ")")

# Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics.
def xar_go_render_infix(hn, args, env, stbl):
    s = xar_go_render_infix_raw(hn, args, env, stbl)
    if (al_truthy(xar_fx_wrap_op_p(hn)) and (xar_proper_list_len(args) >= 1)):
        return ("alWrap(" + s + ")")
    else:
        return s

# Render a list of argument expressions into Go expression strings, tolerating improper tails.
def xar_go_render_expr_list(xs, env, stbl, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_go_render_expr_list(tail(xs), env, stbl, cons(xar_go_render_expr(head(xs), env, stbl), acc))
    else:
        return reverse(cons(xar_go_render_expr(xs, env, stbl), acc))

# Pair alternating key/value Go expressions into `k: v` entries for a Go map literal.
def xar_go_render_map_pairs(vals: XarStrList, acc: XarStrList) -> XarStrList:
    if (vals is None):
        return reverse(acc)
    else:
        k = head(vals)
        v = al_list_head_or(tail(vals), "nil")
        rem = (tail(tail(vals)) if pairp(tail(vals)) else None)
        return xar_go_render_map_pairs(rem, cons((k + ": " + v), acc))

# Render `(map k1 v1 ...)` as a Go `map[any]any{...}` composite literal.
def xar_go_render_map_expr(args, env, stbl):
    if (args is None):
        return "map[any]any{}"
    else:
        vals = xar_go_render_expr_list(args, env, stbl, None)
        pairs = xar_go_render_map_pairs(vals, None)
        return ("map[any]any{" + string_join(pairs, ", ") + "}")

# Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries.
def xar_go_struct_lit_fields(fnames, vals, kw, acc):
    if ((fnames is None) or (vals is None)):
        return string_join(reverse(acc), ", ")
    else:
        fnm = xar_go_field_name(str(head(fnames)), kw)
        return xar_go_struct_lit_fields(tail(fnames), tail(vals), kw, cons((fnm + ": " + head(vals)), acc))

# Render an ADT variant constructor call as a Go composite struct literal, naming fields when arity matches.
def xar_go_render_adt_lit(hn, args, env, stbl):
    _ak, bk, _m, _tm = xar_resolve_adt_var(hn, env, stbl)
    kw = xar_env_kw(env)
    vname = xar_go_lookup_pascal(hn, env, stbl, kw)
    fnames = (None if (bk is None) else stbl.get(bk))
    vals = xar_go_render_expr_list(args, env, stbl, None)
    vn = xar_proper_list_len(vals)
    fn = xar_proper_list_len(fnames)
    if al_num_eq(vn, 0):
        return (vname + "{}")
    elif al_num_eq(vn, fn):
        return (vname + "{" + xar_go_struct_lit_fields(fnames, vals, kw, None) + "}")
    else:
        return (vname + "{" + string_join(vals, ", ") + "}")

# Identify special form heads that local variables must not shadow as ordinary Go function calls.
def xar_go_special_head_p(hn):
    return al_or(xar_special_head_p(hn), lambda: (al_equal(hn, "quasiquote") or (al_equal(hn, "unquote") or (al_equal(hn, "unquote-splicing") or (al_equal(hn, "catch-return") or (al_equal(hn, "return-val") or al_equal(hn, "values")))))))

# Detect statement-like compound forms so postcondition wrappers know when to use an IIFE instead of a simple binding.
def xar_go_compound_form_p(e):
    return (((lambda hn: (al_equal(hn, "let") or (al_equal(hn, "par-let") or (al_equal(hn, "let*") or (al_equal(hn, "mv-let") or (al_equal(hn, "bind") or (al_equal(hn, "progn") or (al_equal(hn, "with-arena") or (al_equal(hn, "if") or (al_equal(hn, "cond") or (al_equal(hn, "case") or (al_equal(hn, "match") or (al_equal(hn, "recv-match") or (al_equal(hn, "error") or (al_equal(hn, "catch-return") or (al_equal(hn, "return-val") or (al_equal(hn, "setq") or (al_equal(hn, "while") or al_equal(hn, "->>")))))))))))))))))))(str(head(e))) if symbolp(head(e)) else None) if pairp(e) else None)

# Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression.
def xar_go_render_iife(expr, env, stbl):
    bstr = xar_go_render_stmts([expr], "ret", 1, env, stbl, None, None)
    return ("func() any {\n" + bstr + "}()")

# Render a `(lambda ...)` form as a Go anonymous `func(...) any { ... }` literal with freshly bound parameters.
def xar_go_render_lambda_expr(params, body, env, stbl):
    pnames, ptypes, has_rest, _preqs, _uniqs, env2 = xar_go_bind_params(params, env, stbl)
    pstr = xar_go_fmt_params(pnames, ptypes, has_rest, None)
    b1 = ([None] if (body is None) else body)
    bstr = xar_go_render_stmts(b1, "ret", 1, env2, stbl, None, None)
    return ("func(" + pstr + ") any {\n" + bstr + "}")

# Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls.
def xar_go_render_builtin_expr(expr, env, stbl):
    hd = head(expr)
    args = tail(expr)
    hn = str(hd)
    n = xar_proper_list_len(args)
    if ((not al_truthy(xar_go_special_head_p(hn))) and (not (xar_env_rmap(env).get(hn) is None))):
        return (xar_go_env_lookup(hn, env, stbl) + "(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif al_equal(hn, "quote"):
        if pairp(args):
            return xar_go_render_quote(head(args))
        else:
            return "nil"
    elif al_equal(hn, "quasiquote"):
        if pairp(args):
            return ("alQuasiquote(" + xar_go_render_qq(head(args), env, stbl) + ")")
        else:
            return "nil"
    elif (al_equal(hn, "unquote") and al_num_eq(n, 1)):
        return ("alUnquote(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "unquote-splicing") and al_num_eq(n, 1)):
        return ("alUnquoteSplice(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif al_equal(hn, "->>"):
        return xar_go_render_expr(xar_desugar_thread(args, env), env, stbl)
    elif al_equal(hn, "__xa_vec_lit"):
        return ("[]any{" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + "}")
    elif al_truthy(xar_str_eq2(hn, "and", "or")):
        return xar_go_render_andor(hn, args, env, stbl)
    elif (al_equal(hn, "eq") and al_num_eq(n, 2)):
        return ("alEq(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "equal") and al_num_eq(n, 2)):
        return ("alEqual(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "/", "fx/")) and (n >= 2)):
        vals = xar_go_render_expr_list(args, env, stbl, None)
        folded = xar_render_helper_fold("alDiv", tail(vals), head(vals))
        if al_equal(hn, "fx/"):
            return ("alWrap(" + folded + ")")
        else:
            return folded
    elif (al_truthy(xar_str_eq2(hn, "mod", "fxmod")) and (n >= 2)):
        vals = xar_go_render_expr_list(args, env, stbl, None)
        return xar_render_helper_fold("alMod", tail(vals), head(vals))
    elif al_truthy(xar_go_infix_op(hn)):
        return xar_go_render_infix(hn, args, env, stbl)
    elif (al_equal(hn, "not") and al_num_eq(n, 1)):
        return xar_go_render_cond(expr, env, stbl)
    elif (al_equal(hn, "null") and al_num_eq(n, 1)):
        return ("(" + xar_go_render_expr(head(args), env, stbl) + " == nil)")
    elif (al_equal(hn, "if") and (n >= 2)):
        c = xar_go_render_cond(head(args), env, stbl)
        th = xar_go_render_expr(head(tail(args)), env, stbl)
        el = (xar_go_render_expr(head(tail(tail(args))), env, stbl) if (n >= 3) else "nil")
        if (al_truthy(xar_str_contains_p(c, "\n")) or al_truthy(xar_str_contains_p(th, "\n")) or al_truthy(xar_str_contains_p(el, "\n"))):
            return xar_go_render_iife(expr, env, stbl)
        else:
            return ("func() any { if " + c + " { return " + th + " }; return " + el + " }()")
    elif ((al_equal(hn, "at") or al_equal(hn, "char-code-at") or al_equal(hn, "byte")) and al_num_eq(n, 2)):
        return ("alAt(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif ((al_equal(hn, "vec-ref") or al_equal(hn, "i64-vec-ref") or al_equal(hn, "f32-vec-ref") or al_equal(hn, "i32-vec-ref") or al_equal(hn, "u8-vec-ref")) and al_num_eq(n, 2)):
        return ("alVecRef(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-get", "get")) and al_num_eq(n, 2)):
        return ("alGet(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) and al_num_eq(n, 3)):
        return ("alMapGetOr(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) and al_num_eq(n, 3)):
        return ("alVecGetOr(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_equal(hn, "list-head-or") and al_num_eq(n, 2)):
        return ("alListHeadOr(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-has", "has")) and al_num_eq(n, 2)):
        return ("alHas(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-put", "put")) and al_num_eq(n, 3)):
        return ("alPut(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif (al_truthy(xar_str_eq2(hn, "map-del", "del")) and al_num_eq(n, 2)):
        return ("alDel(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "slice") or al_equal(hn, "substring") or al_equal(hn, "sub")) and al_num_eq(n, 3)):
        return ("alSub(" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + ")")
    elif ((al_equal(hn, "string-length") or al_equal(hn, "vec-len") or al_equal(hn, "map-len") or al_equal(hn, "length") or al_equal(hn, "slice-len") or al_equal(hn, "i64-vec-len") or al_equal(hn, "f32-vec-len") or al_equal(hn, "i32-vec-len") or al_equal(hn, "u8-vec-len") or al_equal(hn, "len")) and al_num_eq(n, 1)):
        return ("alLen(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif al_truthy(xar_str_eq2(hn, "string-append", "cat")):
        vals = xar_go_render_expr_list(args, env, stbl, None)
        if (vals is None):
            return "\"\""
        elif (tail(vals) is None):
            return head(vals)
        else:
            return ("alCat(" + string_join(vals, ", ") + ")")
    elif (al_equal(hn, "str") and al_num_eq(n, 1)):
        return ("alStr(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) and al_num_eq(n, 1)):
        return ("alSym(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "int") and al_num_eq(n, 1)):
        return ("alInt(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "cons") and al_num_eq(n, 2)):
        return ("alCons(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_equal(hn, "car") and al_num_eq(n, 1)):
        return ("alHead(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "cdr") and al_num_eq(n, 1)):
        return ("alTail(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif (al_equal(hn, "cadr") and al_num_eq(n, 1)):
        return ("alHead(alTail(" + xar_go_render_expr(head(args), env, stbl) + "))")
    elif (al_equal(hn, "cddr") and al_num_eq(n, 1)):
        return ("alTail(alTail(" + xar_go_render_expr(head(args), env, stbl) + "))")
    elif (al_equal(hn, "list") and al_num_eq(n, 0)):
        return "nil"
    elif al_truthy(xar_str_eq2(hn, "list", "vec")):
        return ("[]any{" + string_join(xar_go_render_expr_list(args, env, stbl, None), ", ") + "}")
    elif (al_equal(hn, "make-map") and al_num_eq(n, 0)):
        return "map[any]any{}"
    elif al_equal(hn, "map"):
        return xar_go_render_map_expr(args, env, stbl)
    elif (al_equal(hn, "funcall") and (n >= 1)):
        f = xar_go_wrap_recv(xar_go_render_expr(head(args), env, stbl))
        rest_vals = xar_go_render_expr_list(tail(args), env, stbl, None)
        return (f + "(" + string_join(rest_vals, ", ") + ")")
    elif (al_equal(hn, "apply") and al_num_eq(n, 2)):
        return ("alApply(" + xar_go_render_expr(head(args), env, stbl) + ", " + xar_go_render_expr(head(tail(args)), env, stbl) + ")")
    elif (al_equal(hn, "future") and (n >= 1)):
        bstr = xar_go_render_stmts(args, "ret", 1, env, stbl, None, None)
        return ("alFuture(func() any {\n" + bstr + "})")
    elif (al_equal(hn, "force") and al_num_eq(n, 1)):
        return ("alForce(" + xar_go_render_expr(head(args), env, stbl) + ")")
    elif al_equal(hn, "values"):
        vals = xar_go_render_expr_list(args, env, stbl, None)
        if (vals is None):
            return "nil"
        elif (tail(vals) is None):
            return head(vals)
        else:
            return ("alValues(" + string_join(vals, ", ") + ")")
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xar_go_render_lambda_expr(head(args), tail(args), env, stbl)
        else:
            return xar_go_render_lambda_expr(None, None, env, stbl)
    elif al_equal(hn, "catch-return"):
        bstr = xar_go_render_stmts(([None] if (args is None) else args), "ret", 1, env, stbl, None, None)
        return ("alCatchReturn(func() any {\n" + bstr + "})")
    elif al_equal(hn, "return-val"):
        return ("alReturnVal(" + ("nil" if (args is None) else xar_go_render_expr(head(args), env, stbl)) + ")")
    elif al_equal(hn, "error"):
        vals = xar_go_render_expr_list(args, env, stbl, None)
        return ("func() any { panic(" + al_list_head_or(vals, "\"error\"") + ") }()")
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*") or al_equal(hn, "mv-let") or al_equal(hn, "bind") or al_equal(hn, "progn") or al_equal(hn, "with-arena") or al_equal(hn, "cond") or al_equal(hn, "case") or al_equal(hn, "match") or al_equal(hn, "recv-match") or al_equal(hn, "setq") or al_equal(hn, "while")):
        return xar_go_render_iife(expr, env, stbl)
    elif al_truthy(xar_adt_ctor_head_p(hn, env, stbl)):
        return xar_go_render_adt_lit(hn, args, env, stbl)
    else:
        fn = xar_go_env_lookup(hn, env, stbl)
        vals = xar_go_render_expr_list(args, env, stbl, None)
        return (fn + "(" + string_join(vals, ", ") + ")")

# Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls.
def xar_go_render_expr(expr, env, stbl):
    if (expr is None):
        return "nil"
    elif al_eq(expr, True):
        return "true"
    elif numberp(expr):
        return xar_go_int_lit(expr)
    elif f64p(expr):
        return xar_go_f64_lit(expr)
    elif stringp(expr):
        return xar_go_escape_str(expr)
    elif symbolp(expr):
        if ((xar_env_rmap(env).get(str(expr)) is None) and al_truthy(xar_adt_zero_field_in_p(expr, env, stbl))):
            return (xar_go_lookup_pascal(str(expr), env, stbl, xar_env_kw(env)) + "{}")
        else:
            return xar_go_env_lookup(str(expr), env, stbl)
    elif vecp(expr):
        return ("[]any{" + string_join(xar_go_render_expr_list(xar_vec_to_list(expr), env, stbl, None), ", ") + "}")
    elif pairp(expr):
        hd = head(expr)
        if symbolp(hd):
            return xar_go_render_builtin_expr(expr, env, stbl)
        else:
            fn = xar_go_wrap_recv(xar_go_render_expr(hd, env, stbl))
            vals = xar_go_render_expr_list(tail(expr), env, stbl, None)
            return (fn + "(" + string_join(vals, ", ") + ")")
    else:
        return "nil"

# Compile an `(or p1 p2 ...)` match pattern into a parenthesized Go `||` disjunction of sub-pattern predicates.
def xar_go_pat_or(pats, scrut, env, stbl, acc):
    if (pats is None):
        if (acc is None):
            return "false"
        else:
            return ("(" + string_join(reverse(acc), " || ") + ")")
    else:
        return xar_go_pat_or(tail(pats), scrut, env, stbl, cons(xar_go_pat_cond(head(pats), scrut, env, stbl), acc))

# Compile a fixed-length `(list ...)` match pattern into nested Go `alIsPair`/`alHead`/`alTail` checks ending in `== nil`.
def xar_go_pat_list(pats, scrut, env, stbl):
    if (pats is None):
        return ("(" + scrut + " == nil)")
    else:
        return ("(alIsPair(" + scrut + ") && " + xar_go_pat_cond(head(pats), ("alHead(" + scrut + ")"), env, stbl) + " && " + xar_go_pat_list(tail(pats), ("alTail(" + scrut + ")"), env, stbl) + ")")

# Compile a `(vec ...)` match pattern into a Go `alIsVec` + length check conjoined with indexed element predicates.
def xar_go_pat_vec(pats, idx, n, scrut, env, stbl, acc):
    if (pats is None):
        hdr = ("alIsVec(" + scrut + ") && (alLen(" + scrut + ") == " + str(n) + ")")
        return ("(" + string_join(cons(hdr, reverse(acc)), " && ") + ")")
    else:
        return xar_go_pat_vec(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(xar_go_pat_cond(head(pats), ("alAt(" + scrut + ", " + str(idx) + ")"), env, stbl), acc))

# Compile struct or ADT pattern sub-patterns into type-asserted Go field predicates, eliding trivially true wildcards.
def xar_go_pat_struct_fields(sname, fields, args, scrut, env, stbl, acc):
    if ((fields is None) or (args is None)):
        return reverse(acc)
    else:
        f = xar_go_field_name(str(head(fields)), xar_go_stbl_kw(stbl))
        sub = xar_go_pat_cond(head(args), (scrut + ".(" + sname + ")." + f), env, stbl)
        return xar_go_pat_struct_fields(sname, tail(fields), tail(args), scrut, env, stbl, (acc if al_equal(sub, "true") else cons(sub, acc)))

# Compile a struct or ADT variant pattern into a zero-import Go type-assertion check conjoined with any non-trivial field predicates.
def xar_go_pat_struct(hn, fields, args, scrut, env, stbl):
    kw = xar_go_stbl_kw(stbl)
    sname = xar_go_lookup_pascal(hn, env, stbl, kw)
    hdr = ("func() bool { _, ok := " + scrut + ".(" + sname + "); return ok }()")
    subs = xar_go_pat_struct_fields(sname, fields, args, scrut, env, stbl, None)
    if (subs is None):
        return hdr
    else:
        return ("(" + string_join(cons(hdr, subs), " && ") + ")")

# Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values.
def xar_go_pat_quote_eq(q, scrut):
    if (q is None):
        return ("(" + scrut + " == nil)")
    elif al_eq(q, True):
        return ("(" + scrut + " == true)")
    elif (numberp(q) or al_truthy(xar_finite_f64_p(q)) or stringp(q) or symbolp(q)):
        return ("(" + scrut + " == " + xar_go_render_quote(q) + ")")
    else:
        return ("alEqual(" + scrut + ", " + xar_go_render_quote(q) + ")")

# Compile a single Alien `match` pattern into a Go boolean predicate expression over the scrutinee.
def xar_go_pat_cond(pat, scrut, env, stbl):
    if (pat is None):
        return ("(" + scrut + " == nil)")
    elif al_eq(pat, True):
        return ("(" + scrut + " == true)")
    elif numberp(pat):
        return ("(" + scrut + " == " + xar_go_int_lit(pat) + ")")
    elif f64p(pat):
        if al_truthy(xar_finite_f64_p(pat)):
            return ("(" + scrut + " == " + xar_go_f64_lit(pat) + ")")
        else:
            return ("alEqual(" + scrut + ", " + xar_go_f64_lit(pat) + ")")
    elif stringp(pat):
        return ("(" + scrut + " == " + xar_go_escape_str(pat) + ")")
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "nil"):
            return ("(" + scrut + " == nil)")
        elif al_equal(nm, "t"):
            return ("(" + scrut + " == true)")
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            return xar_go_pat_struct(nm, None, None, scrut, env, stbl)
        else:
            return "true"
    elif (not pairp(pat)):
        return "true"
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        return xar_go_pat_quote_eq(head(tail(pat)), scrut)
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        return ("alEqual(" + scrut + ", " + xar_go_render_quote(pat) + ")")
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return xar_go_pat_or(args, scrut, env, stbl, None)
        elif al_equal(hn, "cons"):
            if al_num_eq(xar_proper_list_len(args), 2):
                return ("(alIsPair(" + scrut + ") && " + xar_go_pat_cond(head(args), ("alHead(" + scrut + ")"), env, stbl) + " && " + xar_go_pat_cond(head(tail(args)), ("alTail(" + scrut + ")"), env, stbl) + ")")
            else:
                return "false"
        elif al_equal(hn, "list"):
            return xar_go_pat_list(args, scrut, env, stbl)
        elif al_equal(hn, "vec"):
            return xar_go_pat_vec(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            return xar_go_pat_struct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        else:
            return "false"
    else:
        return "false"

# Collect pattern variable bindings from a `(list ...)` pattern by walking nested `alHead`/`alTail` accessors.
def xar_go_pat_collect_list_binds(pats, access, env, stbl, acc):
    if (pats is None):
        return acc
    else:
        return xar_go_pat_collect_list_binds(tail(pats), ("alTail(" + access + ")"), env, stbl, xar_go_pat_collect_binds(head(pats), ("alHead(" + access + ")"), env, stbl, acc))

# Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors.
def xar_go_pat_collect_vec_binds(pats, idx, access, env, stbl, acc):
    if (pats is None):
        return acc
    else:
        return xar_go_pat_collect_vec_binds(tail(pats), al_wrap((idx + 1)), access, env, stbl, xar_go_pat_collect_binds(head(pats), ("alAt(" + access + ", " + str(idx) + ")"), env, stbl, acc))

# Collect pattern variable bindings from struct or ADT pattern fields via Go type-asserted field selectors.
def xar_go_pat_collect_struct_binds(sname, fields, args, access, env, stbl, acc):
    if ((fields is None) or (args is None)):
        return acc
    else:
        f = xar_go_field_name(str(head(fields)), xar_go_stbl_kw(stbl))
        facc = (access + ".(" + sname + ")." + f)
        return xar_go_pat_collect_struct_binds(sname, tail(fields), tail(args), access, env, stbl, xar_go_pat_collect_binds(head(args), facc, env, stbl, acc))

# Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable.
def xar_go_pat_collect_binds(pat, access, env, stbl, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        nm = str(pat)
        if (al_equal(nm, "_") or al_equal(nm, "nil") or al_equal(nm, "t") or al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))):
            return acc
        else:
            return cons(cons(pat, access), acc)
    elif (not pairp(pat)):
        return acc
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")) or al_eq(head(pat), sym("or")))):
        return acc
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if (al_equal(hn, "cons") and al_num_eq(xar_proper_list_len(args), 2)):
            return xar_go_pat_collect_binds(head(tail(args)), ("alTail(" + access + ")"), env, stbl, xar_go_pat_collect_binds(head(args), ("alHead(" + access + ")"), env, stbl, acc))
        elif al_equal(hn, "list"):
            return xar_go_pat_collect_list_binds(args, access, env, stbl, acc)
        elif al_equal(hn, "vec"):
            return xar_go_pat_collect_vec_binds(args, 0, access, env, stbl, acc)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            sname = xar_go_lookup_pascal(hn, env, stbl, xar_go_stbl_kw(stbl))
            return xar_go_pat_collect_struct_binds(sname, xar_stbl_get_fields_in(hn, env, stbl), args, access, env, stbl, acc)
        else:
            return acc
    else:
        return acc

# Emit Go `:=` (or `_ =`) binding statements for collected pattern variables and return the extended lexical scope.
def xar_go_emit_pat_binds(bnds, lvl, env, acc):
    if (bnds is None):
        return (env, bytes_concat(reverse(acc)))
    else:
        sym_2 = head(head(bnds))
        aexpr = tail(head(bnds))
        pad = xar_go_indent(lvl)
        nm, env2 = xar_go_env_alloc_wild(sym_2, env)
        line = ((pad + "_ = " + aexpr + "\n") if al_equal(nm, "_") else (pad + nm + " := " + aexpr + "\n"))
        return xar_go_emit_pat_binds(tail(bnds), lvl, env2, cons(line, acc))

# Pair bound pattern variable names with their accessor expressions to build a Go guard closure's parameter and argument lists.
def xar_go_guard_bind_parts(bnds, env2, acc_p, acc_a):
    if (bnds is None):
        return (reverse(acc_p), reverse(acc_a))
    else:
        b = head(bnds)
        nm = xar_go_env_lookup(str(head(b)), env2, None)
        ax = tail(b)
        return xar_go_guard_bind_parts(tail(bnds), env2, cons((nm + " any"), acc_p), cons(ax, acc_a))

# Render a `:when` match guard in Go, wrapping it in an inline `func(...) bool` closure when pattern variables are in scope.
def xar_go_render_guard_with_binds(guard, bnds, env2, stbl):
    gstr = xar_go_render_cond(guard, env2, stbl)
    if (bnds is None):
        return gstr
    else:
        ps, as_ = xar_go_guard_bind_parts(bnds, env2, None, None)
        return ("func(" + string_join(ps, ", ") + ") bool { return " + gstr + " }(" + string_join(as_, ", ") + ")")

# Emit an `if` / `else if` / `else` chain for Alien `match` clauses with pattern predicates, bindings, and `:when` guards.
def xar_go_render_match_clauses(scrut, clauses, mode, lvl, env, stbl, first, is_adt, multi_ret, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_go_indent(lvl)
            ret_nil = (xar_go_emit_ret_str("nil", mode, lvl, multi_ret) if al_truthy(first) else (pad + "} else {\n" + xar_go_emit_ret_str("nil", mode, al_wrap((lvl + 1)), multi_ret) + pad + "}\n"))
            return bytes_concat(reverse(cons(ret_nil, acc)))
        else:
            cls = (cons((xar_go_indent(lvl) + "}\n"), acc) if (not al_truthy(first)) else acc)
            return bytes_concat(reverse(cls))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, first, is_adt, multi_ret, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            body = ([None] if (raw_body is None) else raw_body)
            is_wild = (True if al_eq(pat, sym("_")) else (al_eq(pat, True) if al_truthy(is_adt) else None))
            cond_base = ("true" if al_truthy(is_wild) else xar_go_pat_cond(pat, scrut, env, stbl))
            base_true = al_equal(cond_base, "true")
            is_else = (base_true if (not al_truthy(has_g)) else None)
            pad = xar_go_indent(lvl)
            bnds = (None if al_truthy(is_wild) else reverse(xar_go_pat_collect_binds(pat, scrut, env, stbl, None)))
            env2, bnd_s = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None)
            gstr = (xar_go_render_guard_with_binds(guard, bnds, env2, stbl) if al_truthy(has_g) else None)
            cond_s = (cond_base if (not al_truthy(has_g)) else (gstr if al_truthy(base_true) else (cond_base + " && " + gstr)))
            bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret, None)
            if (al_truthy(first) and al_truthy(is_else)):
                _e, bs0 = xar_go_emit_pat_binds(bnds, lvl, env, None)
                b0 = xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, None)
                return bytes_concat(reverse(cons(b0, cons(bs0, acc))))
            else:
                hdr = ((pad + "if " + cond_s + " {\n") if al_truthy(first) else ((pad + "} else {\n") if al_truthy(is_else) else (pad + "} else if " + cond_s + " {\n")))
                if al_truthy(is_else):
                    return bytes_concat(reverse(cons((pad + "}\n"), cons(bstr, cons(bnd_s, cons(hdr, acc))))))
                else:
                    return xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, cons(bstr, cons(bnd_s, cons(hdr, acc))))

# True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops).
def xar_go_call_stmt_p(s):
    n = al_len(s)
    return ((((lambda p: (al_bool((p > 0)) and al_bool((not al_truthy(xar_str_contains_p(al_sub(s, 0, p), " "))))))(string_find(s, "(", 0)) if al_truthy((lambda c0: ((al_bool((c0 >= 97)) and al_bool((c0 <= 122))) or ((al_bool((c0 >= 65)) and al_bool((c0 <= 90))) or al_bool(al_num_eq(c0, 95)))))(al_at(s, 0))) else None) if al_num_eq(al_at(s, al_wrap((n - 1))), 41) else None) if (n >= 3) else None)

# Emit a rendered Go expression as a `return` statement in return mode or a bare call / `_ =` statement in void mode.
def xar_go_emit_ret_str(s, mode, lvl, _multi_ret):
    pad = xar_go_indent(lvl)
    if al_equal(mode, "void"):
        if al_truthy(xar_go_call_stmt_p(s)):
            return (pad + s + "\n")
        else:
            return (pad + "_ = " + s + "\n")
    else:
        return (pad + "return " + s + "\n")

# Emit a fallback `return nil` statement for empty return-mode blocks, or empty text in void mode.
def xar_go_emit_pass(mode, lvl, multi_ret):
    if al_equal(mode, "void"):
        return ""
    else:
        return xar_go_emit_ret_str("nil", mode, lvl, multi_ret)

# Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker.
def xar_go_emit_let_line(nm, rstr, ty_s, is_u, pad):
    ucmt = (" // !unique" if al_truthy(is_u) else "")
    if al_equal(nm, "_"):
        return (pad + "_ = " + rstr + ucmt + "\n")
    elif (not (ty_s is None)):
        return (pad + "var " + nm + " " + ty_s + " = " + rstr + ucmt + "\n")
    else:
        return (pad + nm + " := " + rstr + ucmt + "\n")

# Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh Go names for the LHS bindings.
def xar_go_let_prep_loop(bnds, outer_env, env, stbl, acc):
    if (bnds is None):
        return (reverse(acc), env)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        rstr = xar_go_render_expr(rhs, outer_env, stbl)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        nm, env2 = xar_go_env_alloc_wild(sym_2, env)
        ty_s = (xar_go_render_type(ty, xar_env_kw(env), outer_env, stbl) if al_truthy(has_ty) else None)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        return xar_go_let_prep_loop(tail(bnds), outer_env, env2, stbl, cons([nm, rstr, ty_s, is_u], acc))

# Emit prepared `let`/`par-let` variable declarations at the requested Go indentation level.
def xar_go_emit_let_bnds(pbnds, lvl, acc):
    if (pbnds is None):
        return bytes_concat(reverse(acc))
    else:
        b = head(pbnds)
        line = xar_go_emit_let_line(al_at(b, 0), al_at(b, 1), al_at(b, 2), al_at(b, 3), xar_go_indent(lvl))
        return xar_go_emit_let_bnds(tail(pbnds), lvl, cons(line, acc))

# Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names.
def xar_go_letstar_emit_loop(bnds, lvl, env, stbl, acc):
    if (bnds is None):
        return (env, bytes_concat(reverse(acc)))
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        rstr = xar_go_render_expr(rhs, env, stbl)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        ty_s = (xar_go_render_type(ty, xar_env_kw(env), env, stbl) if al_truthy(has_ty) else None)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        nm, env2 = xar_go_env_alloc_wild(sym_2, env)
        line = xar_go_emit_let_line(nm, rstr, ty_s, is_u, xar_go_indent(lvl))
        return xar_go_letstar_emit_loop(tail(bnds), lvl, env2, stbl, cons(line, acc))

# Allocate Go target variable names for `mv-let`/`bind` and track whether at least one non-blank variable requires `:=`.
def xar_go_mvlet_bind_loop(vars, env, acc, has_nonwild):
    if (vars is None):
        return (reverse(acc), env, has_nonwild)
    else:
        sym_2, _ht, _ty = xar_split_let_lhs(head(vars))
        nm, env2 = xar_go_env_alloc_wild(sym_2, env)
        return xar_go_mvlet_bind_loop(tail(vars), env2, cons(nm, acc), (has_nonwild if al_truthy(has_nonwild) else al_bool((not al_equal(nm, "_")))))

# Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly.
def xar_go_emit_mvlet(vars, prod, lvl, env, stbl):
    pad = xar_go_indent(lvl)
    if ((vars is None) or (not al_truthy(xar_proper_list_p(vars)))):
        return (env, xar_go_emit_ret_str(xar_go_render_expr(prod, env, stbl), "void", lvl, None))
    else:
        nms, env2, has_nw = xar_go_mvlet_bind_loop(vars, env, None, None)
        op = (" := " if al_truthy(has_nw) else " = ")
        rhs = (string_join(xar_go_render_expr_list(tail(prod), env, stbl, None), ", ") if (pairp(prod) and symbolp(head(prod)) and al_eq(head(prod), sym("values")) and al_num_eq(xar_proper_list_len(tail(prod)), xar_proper_list_len(nms))) else xar_go_render_expr(prod, env, stbl))
        return (env2, (pad + string_join(nms, ", ") + op + rhs + "\n"))

# Render nested `(if ...)` trees as flat Go `if` / `else if` / `else` chains, omitting empty `else` blocks in void mode.
def xar_go_render_if_chain(tst, thn, els, mode, lvl, env, stbl, is_first, multi_ret, acc):
    pad = xar_go_indent(lvl)
    cstr = xar_go_render_cond(tst, env, stbl)
    hdr = (pad + ("if " if al_truthy(is_first) else "} else if ") + cstr + " {\n")
    thn_s = xar_go_render_stmts([thn], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
    acc1 = cons(thn_s, cons(hdr, acc))
    if (pairp(els) and symbolp(head(els)) and al_eq(head(els), sym("if")) and (xar_proper_list_len(tail(els)) >= 2)):
        ea = tail(els)
        et = head(ea)
        eth = head(tail(ea))
        eel = (head(tail(tail(ea))) if pairp(tail(tail(ea))) else None)
        return xar_go_render_if_chain(et, eth, eel, mode, lvl, env, stbl, None, multi_ret, acc1)
    elif ((els is None) and al_equal(mode, "void")):
        return bytes_concat(reverse(cons((pad + "}\n"), acc1)))
    else:
        ehdr = (pad + "} else {\n")
        els_s = xar_go_render_stmts([els], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
        return bytes_concat(reverse(cons((pad + "}\n"), cons(els_s, cons(ehdr, acc1)))))

# Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses.
def xar_go_render_cond_chain(clauses, mode, lvl, env, stbl, is_first, multi_ret, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_go_indent(lvl)
            tail_2 = (xar_go_emit_ret_str("nil", mode, lvl, multi_ret) if al_truthy(is_first) else (pad + "} else {\n" + xar_go_emit_ret_str("nil", mode, al_wrap((lvl + 1)), multi_ret) + pad + "}\n"))
            return bytes_concat(reverse(cons(tail_2, acc)))
        elif al_truthy(is_first):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_go_indent(lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_go_render_cond_chain(rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        else:
            tst = head(cl)
            no_body = al_bool((tail(cl) is None))
            body = ([tst] if al_truthy(no_body) else tail(cl))
            is_else = (al_eq(tst, True) or (pairp(tst) and (al_eq(head(tst), sym("quote")) and al_eq(head(tail(tst)), True))))
            pad = xar_go_indent(lvl)
            if al_truthy(is_else):
                if al_truthy(is_first):
                    return bytes_concat(reverse(cons(xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                else:
                    hdr = (pad + "} else {\n")
                    bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                    return bytes_concat(reverse(cons((pad + "}\n"), cons(bstr, cons(hdr, acc)))))
            elif al_truthy(no_body):
                cv, env2 = xar_go_env_alloc(sym("__xar_cond"), env)
                tstr = xar_go_render_expr(tst, env, stbl)
                hdr = (pad + ("if " if al_truthy(is_first) else "} else if ") + cv + " := " + tstr + "; alTruthy(" + cv + ") {\n")
                bstr = xar_go_emit_ret_str(cv, mode, al_wrap((lvl + 1)), multi_ret)
                return xar_go_render_cond_chain(rem, mode, lvl, env2, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            else:
                cstr = xar_go_render_cond(tst, env, stbl)
                hdr = (pad + ("if " if al_truthy(is_first) else "} else if ") + cstr + " {\n")
                bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                return xar_go_render_cond_chain(rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))

# Render a list of `(case ...)` datum keys as comma-separated Go `case` literal expressions.
def xar_go_switch_keys_list(ks, acc):
    if (ks is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_go_switch_keys_list(tail(ks), cons(xar_go_render_quote(head(ks)), acc))

# Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns.
def xar_go_render_switch_clauses(clauses, mode, lvl, env, stbl, has_def, multi_ret, acc):
    if (clauses is None):
        acc2 = (cons((xar_go_indent(lvl) + "default:\n" + xar_go_emit_ret_str("nil", mode, al_wrap((lvl + 1)), multi_ret)), acc) if ((not al_truthy(has_def)) and (not al_equal(mode, "void"))) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_go_render_switch_clauses(rem, mode, lvl, env, stbl, has_def, multi_ret, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_go_indent(lvl)
            keys = (None if al_truthy(is_else) else xar_case_keys(kpat))
            if ((not al_truthy(is_else)) and (keys is None)):
                return xar_go_render_switch_clauses(rem, mode, lvl, env, stbl, has_def, multi_ret, acc)
            elif (al_truthy(is_else) and al_truthy(has_def)):
                return xar_go_render_switch_clauses(None, mode, lvl, env, stbl, has_def, multi_ret, acc)
            else:
                lbl = ((pad + "default:\n") if al_truthy(is_else) else (pad + "case " + xar_go_switch_keys_list(keys, None) + ":\n"))
                bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None)
                return xar_go_render_switch_clauses((None if al_truthy(is_else) else rem), mode, lvl, env, stbl, (has_def if al_truthy(has_def) else is_else), multi_ret, cons(bstr, cons(lbl, acc)))

# Render `(case ...)` as a Go `switch`, binding the key to a local variable first so composite literals cannot collide with `{`.
def xar_go_render_case_stmt(key, clauses, mode, lvl, env, stbl, multi_ret):
    kstr = xar_go_render_expr(key, env, stbl)
    pad = xar_go_indent(lvl)
    kv, env2 = xar_go_env_alloc(sym("__xar_case_k"), env)
    return (pad + kv + " := " + kstr + "\n" + pad + "switch " + kv + " {\n" + xar_go_render_switch_clauses(clauses, mode, lvl, env2, stbl, None, multi_ret, None) + pad + "}\n")

# Render `(match ...)` in Go by binding the scrutinee once and emitting the clause `if`/`else if` chain.
def xar_go_render_match_stmt(scrut, clauses, mode, lvl, env, stbl, multi_ret):
    sstr = xar_go_render_expr(scrut, env, stbl)
    pad = xar_go_indent(lvl)
    is_adt = xar_match_adt_in_p(clauses, env, stbl)
    mv, env2 = xar_go_env_alloc(sym("__xar_m"), env)
    return (pad + mv + " := " + sstr + "\n" + xar_go_render_match_clauses(mv, clauses, mode, lvl, env2, stbl, True, is_adt, multi_ret, None))

# Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches.
def xar_go_render_recv_match_stmt(clauses, mode, lvl, env, stbl, multi_ret):
    pcls, has_after, to_e, abody = xar_split_recv_clauses(clauses, None)
    pad = xar_go_indent(lvl)
    is_adt = xar_match_adt_in_p(pcls, env, stbl)
    if (not al_truthy(has_after)):
        mv, env2 = xar_go_env_alloc(sym("__xar_msg"), env)
        return (pad + mv + " := alRecv() // recv-match\n" + (xar_go_emit_pass(mode, lvl, multi_ret) if (pcls is None) else xar_go_render_match_clauses(mv, pcls, mode, lvl, env2, stbl, True, is_adt, multi_ret, None)))
    else:
        msgv, env1 = xar_go_env_alloc(sym("__xar_msg"), env)
        mv, env2 = xar_go_env_alloc(sym("__xar_m"), env1)
        tstr = xar_go_render_expr(to_e, env, stbl)
        pad1 = xar_go_indent(al_wrap((lvl + 1)))
        astr = xar_go_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, multi_ret, None)
        mstr = (xar_go_emit_pass(mode, al_wrap((lvl + 1)), multi_ret) if (pcls is None) else xar_go_render_match_clauses(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, True, is_adt, multi_ret, None))
        return (pad + msgv + " := alRecvTimeout(" + tstr + ") // recv-match\n" + pad + "if " + msgv + " == nil {\n" + astr + pad + "} else {\n" + ("" if (pcls is None) else (pad1 + mv + " := alAt(" + msgv + ", 1)\n")) + mstr + pad + "}\n")

# Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, handling all control and binding forms.
def xar_go_render_stmts(stmts, mode, lvl, env, stbl, multi_ret, acc):
    if (stmts is None):
        return bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
    else:
        cur = head(stmts)
        rem = tail(stmts)
        if pairp(rem):
            s1 = xar_go_render_stmts([cur], "void", lvl, env, stbl, None, None)
            return xar_go_render_stmts(rem, mode, lvl, env, stbl, multi_ret, cons(s1, acc))
        elif (pairp(cur) and symbolp(head(cur))):
            hn = str(head(cur))
            args = tail(cur)
            if al_equal(hn, "progn"):
                if (args is None):
                    return bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
                else:
                    return xar_go_render_stmts(args, mode, lvl, env, stbl, multi_ret, acc)
            elif al_equal(hn, "with-arena"):
                pad = xar_go_indent(lvl)
                cbody = ([None] if (args is None) else args)
                return bytes_concat(reverse(cons((pad + "// with-arena\n" + xar_go_render_stmts(cbody, mode, lvl, env, stbl, multi_ret, None)), acc)))
            elif (al_truthy(xar_str_eq2(hn, "let", "par-let")) and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                is_par = al_equal(hn, "par-let")
                pad = xar_go_indent(lvl)
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                else:
                    pbnds, env2 = xar_go_let_prep_loop(bnds, env, env, stbl, None)
                    cmt = ((pad + "// par-let\n") if al_truthy(is_par) else "")
                    bstr = (cmt + xar_go_emit_let_bnds(pbnds, lvl, None))
                    return xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
            elif (al_equal(hn, "let*") and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                else:
                    env2, bstr = xar_go_letstar_emit_loop(bnds, lvl, env, stbl, None)
                    return xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
            elif (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) and pairp(args) and pairp(tail(args))):
                vars = head(args)
                prod = head(tail(args))
                body = ([None] if (tail(tail(args)) is None) else tail(tail(args)))
                env2, bstr = xar_go_emit_mvlet(vars, prod, lvl, env, stbl)
                return xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
            elif al_equal(hn, "if"):
                n = xar_proper_list_len(args)
                if (n < 2):
                    return bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
                else:
                    tst = head(args)
                    thn = head(tail(args))
                    els = (head(tail(tail(args))) if (n >= 3) else None)
                    s = xar_go_render_if_chain(tst, thn, els, mode, lvl, env, stbl, True, multi_ret, None)
                    return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "cond"):
                return bytes_concat(reverse(cons(xar_go_render_cond_chain(args, mode, lvl, env, stbl, True, multi_ret, None), acc)))
            elif al_equal(hn, "->>"):
                return xar_go_render_stmts([xar_desugar_thread(args, env)], mode, lvl, env, stbl, multi_ret, acc)
            elif (al_equal(hn, "case") and pairp(args)):
                return bytes_concat(reverse(cons(xar_go_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            elif (al_equal(hn, "match") and pairp(args)):
                return bytes_concat(reverse(cons(xar_go_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            elif (al_equal(hn, "recv-match") and pairp(args)):
                return bytes_concat(reverse(cons(xar_go_render_recv_match_stmt(args, mode, lvl, env, stbl, multi_ret), acc)))
            elif al_equal(hn, "error"):
                pad = xar_go_indent(lvl)
                vals = xar_go_render_expr_list(args, env, stbl, None)
                arg_s = al_list_head_or(vals, "\"error\"")
                return bytes_concat(reverse(cons((pad + "panic(" + arg_s + ")\n"), acc)))
            elif (al_equal(hn, "setq") and al_num_eq(xar_proper_list_len(args), 2) and symbolp(head(args))):
                pad = xar_go_indent(lvl)
                vnm = xar_go_env_lookup(str(head(args)), env, stbl)
                val = xar_go_render_expr(head(tail(args)), env, stbl)
                asgn = (pad + vnm + " = " + val + "\n")
                tail_2 = ("" if al_equal(mode, "void") else (pad + "return " + vnm + "\n"))
                return bytes_concat(reverse(cons((asgn + tail_2), acc)))
            elif (al_equal(hn, "while") and pairp(args)):
                pad = xar_go_indent(lvl)
                cstr = xar_go_render_cond(head(args), env, stbl)
                bstr = xar_go_render_stmts(tail(args), "void", al_wrap((lvl + 1)), env, stbl, None, None)
                loop_s = (pad + "for " + cstr + " {\n" + bstr + pad + "}\n")
                tail_2 = ("" if al_equal(mode, "void") else xar_go_emit_ret_str("nil", mode, lvl, multi_ret))
                return bytes_concat(reverse(cons((loop_s + tail_2), acc)))
            elif al_equal(hn, "catch-return"):
                pad = xar_go_indent(lvl)
                cbody = ([None] if (args is None) else args)
                bstr = xar_go_render_stmts(cbody, "ret", al_wrap((lvl + 1)), env, stbl, None, None)
                call = ("alCatchReturn(func() any {\n" + bstr + pad + "})")
                return bytes_concat(reverse(cons(xar_go_emit_ret_str(call, mode, lvl, multi_ret), acc)))
            elif al_equal(hn, "return-val"):
                vstr = ("nil" if (args is None) else xar_go_render_expr(head(args), env, stbl))
                pad = xar_go_indent(lvl)
                return bytes_concat(reverse(cons((pad + "alReturnVal(" + vstr + ")\n"), acc)))
            elif al_equal(hn, "values"):
                vals = xar_go_render_expr_list(args, env, stbl, None)
                n = xar_proper_list_len(vals)
                pad = xar_go_indent(lvl)
                if al_equal(mode, "void"):
                    return bytes_concat(reverse(cons((pad + "_ = alValues(" + string_join(vals, ", ") + ")\n"), acc)))
                elif al_num_eq(n, 0):
                    return bytes_concat(reverse(cons((pad + "return nil\n"), acc)))
                elif al_num_eq(n, 1):
                    return bytes_concat(reverse(cons((pad + "return " + head(vals) + "\n"), acc)))
                elif al_truthy(multi_ret):
                    return bytes_concat(reverse(cons((pad + "return " + string_join(vals, ", ") + "\n"), acc)))
                else:
                    return bytes_concat(reverse(cons((pad + "return alValues(" + string_join(vals, ", ") + ")\n"), acc)))
            else:
                estr = xar_go_render_expr(cur, env, stbl)
                return bytes_concat(reverse(cons(xar_go_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
        else:
            estr = xar_go_render_expr(cur, env, stbl)
            return bytes_concat(reverse(cons(xar_go_emit_ret_str(estr, mode, lvl, multi_ret), acc)))

# Bind function or lambda parameters into Go scope, collecting Go types, `&rest`/dotted variadic flags, refinements, and `!unique` notes.
def xar_go_bind_params_loop(ps, env, stbl, acc_n, acc_t, acc_p, acc_u):
    kw = xar_env_kw(env)
    if (ps is None):
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif (pairp(ps) and symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        if pairp(tail(ps)):
            sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(tail(ps)))
            nm, env2 = xar_go_env_alloc_wild(sym_2, env)
            tys = (xar_go_render_type(ty, kw, env, stbl) if al_truthy(has_ty) else "any")
            nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
            return (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), True, reverse(nacc_p), reverse(acc_u), env2)
        else:
            return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif pairp(ps):
        sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(ps))
        nm, env2 = xar_go_env_alloc_wild(sym_2, env)
        tys = (xar_go_render_type(ty, kw, env, stbl) if al_truthy(has_ty) else "any")
        nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
        nacc_u = (cons((nm + ": " + str(ty)), acc_u) if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty))) else acc_u)
        return xar_go_bind_params_loop(tail(ps), env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    elif symbolp(ps):
        nm, env2 = xar_go_env_alloc_wild(ps, env)
        return (reverse(cons(nm, acc_n)), reverse(cons("any", acc_t)), True, reverse(acc_p), reverse(acc_u), env2)
    else:
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)

# Bind a parameter list in a fresh local used-set before merging top-level reservations so parameters shadow globals cleanly.
def xar_go_bind_params(params, env0, stbl):
    top_used = xar_env_used(env0)
    param_env0 = xar_env_with_used(env0, {})
    pnames, ptypes, has_rest, preqs, uniq_ps, env1_raw = xar_go_bind_params_loop(params, param_env0, stbl, None, None, None, None)
    env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(map_keys(top_used), xar_env_used(env1_raw)))
    return (pnames, ptypes, has_rest, preqs, uniq_ps, env1)

# Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters.
def xar_go_fmt_params(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        is_last = al_bool((tail(pnames) is None))
        entry = ((nm + " ..." + ty) if (al_truthy(has_rest) and al_truthy(is_last)) else (nm + " " + ty))
        return xar_go_fmt_params(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))

# Emit `alAssert(..., kind)` statements for function `requires` preconditions or `ensures` postconditions in Go.
def xar_go_render_contract_asserts(exprs, kind, env, stbl, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_go_render_cond(head(exprs), env, stbl)
        line = ("\talAssert(" + es + ", \"" + kind + "\")\n")
        return xar_go_render_contract_asserts(tail(exprs), kind, env, stbl, cons(line, acc))

# Emit Go `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
def xar_go_render_contract_comments(exprs, kind, env, stbl, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_sanitize_comment(xar_go_render_expr(head(exprs), env, stbl), None)
        line = ("\t// " + kind + ": " + es + "\n")
        return xar_go_render_contract_comments(tail(exprs), kind, env, stbl, cons(line, acc))

# Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant.
def xar_go_render_defun_env(form, kind_tag, env0, stbl):
    _fn_sym, fn_raw, tparams = xar_split_fn_hdr(head(tail(form)))
    params = head(tail(tail(form)))
    rest = tail(tail(tail(form)))
    kw = xar_env_kw(env0)
    cm = xar_env_curmod(env0)
    base_fn = xar_go_sanitize_ident(fn_raw, kw)
    fn_name = (xar_go_fix_head((xar_go_mod_flat_pfx(cm, kw) + "__" + base_fn), kw) if ((not (cm is None)) and (not al_truthy(xar_go_sole_mod_p(cm, stbl)))) else base_fn)
    mod_ctx = xar_env_to_mod_ctx(env0)
    tvars, tpset = xar_disambig_tparams(tparams, kw, True)
    tdecl = xar_go_fmt_tparams_decl(tvars, None)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    if (not ((params is None) or pairp(params) or symbolp(params))):
        return ("var " + fn_name + " = " + xar_go_render_expr(params, env0, stbl) + "\n\n")
    else:
        has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body = xar_split_defun_parts_ex(rest)
        ret_ty_expr, has_rpred, rpred = (xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx) if al_truthy(has_ret) else (None, None, None))
        pnames, ptypes, has_rest, param_reqs, uniq_ps, env1 = xar_go_bind_params(params, env0, stbl_tp)
        reqs = xar_append_fast(param_reqs, reqs0)
        ens = (cons(rpred, ens0) if al_truthy(has_rpred) else ens0)
        inferred_mv = (0 if al_truthy(has_ret) else xar_go_body_values_arity(body))
        multi_ret = al_or((xar_go_multi_ret_ty_p(ret_ty_expr) if al_truthy(has_ret) else None), lambda: al_bool((inferred_mv >= 2)))
        ret_ann = (xar_go_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_tp, tpset) if al_truthy(has_ret) else (xar_go_any_tuple(inferred_mv, None) if (inferred_mv >= 2) else "any"))
        ret_sp = ("" if al_num_eq(al_len(ret_ann), 0) else (" " + ret_ann))
        uniq_all = (xar_append_fast(uniq_ps, [("-> " + str(ret_ty_expr))]) if (al_truthy(has_ret) and al_truthy(xar_ty_is_unique_p(ret_ty_expr))) else uniq_ps)
        cap_s = (xar_fmt_cap_spec(cap_spec) if al_truthy(has_cap) else None)
        kind_cmt = ("// local\n" if al_equal(kind_tag, "local") else ("// macro\n" if al_equal(kind_tag, "macro") else ""))
        cap_cmt = ("" if (cap_s is None) else ("// !caps: " + xar_sanitize_comment(cap_s, None) + "\n"))
        uniq_cmt = ("" if (uniq_all is None) else ("// !unique: " + xar_sanitize_comment(string_join(uniq_all, ", "), None) + "\n"))
        dec_s = xar_go_render_contract_comments(decs, "decreases", env1, stbl_tp, None)
        req_s = xar_go_render_contract_asserts(reqs, "requires", env1, stbl_tp, None)
        pstr = xar_go_fmt_params(pnames, ptypes, has_rest, None)
        bstr = (xar_go_render_stmts(body, "ret", 1, env1, stbl_tp, multi_ret, None) if (ens is None) else ((xar_go_render_contract_comments(ens, "ensures", env1, stbl_tp, None) + xar_go_render_stmts(body, "ret", 1, env1, stbl_tp, multi_ret, None)) if al_truthy(multi_ret) else (lambda res_nm, env_ens: (lambda res_bind: (res_bind + xar_go_render_contract_asserts(ens, "ensures", env_ens, stbl_tp, None) + "\treturn " + res_nm + "\n"))((("\t" + res_nm + " := " + xar_go_render_expr(head(body), env1, stbl_tp) + "\n") if ((tail(body) is None) and (not al_truthy(xar_go_compound_form_p(head(body))))) else ("\t" + res_nm + " := func()" + ret_sp + " {\n" + xar_go_render_stmts(body, "ret", 2, env1, stbl_tp, None, None) + "\t}()\n"))))(*(xar_go_env_alloc(sym("result"), env1)))))
        return (kind_cmt + cap_cmt + uniq_cmt + "func " + fn_name + tdecl + "(" + pstr + ")" + ret_sp + " {\n" + dec_s + req_s + bstr + "}\n\n")

# Convert generic type parameter names to PascalCase Go type parameter identifiers.
def xar_go_pascal_tparams(tparams, kw, acc):
    if (tparams is None):
        return reverse(acc)
    else:
        return xar_go_pascal_tparams(tail(tparams), kw, cons(xar_go_pascal_ident(head(tparams), kw), acc))

# Format Go generic type parameter declarations as `[T any, U any]` when non-empty.
def xar_go_fmt_tparams_decl(tvars, acc):
    if (tvars is None):
        if (acc is None):
            return ""
        else:
            return ("[" + string_join(reverse(acc), ", ") + "]")
    else:
        return xar_go_fmt_tparams_decl(tail(tvars), cons((head(tvars) + " any"), acc))

# Format Go generic type argument applications as `[T, U]` when non-empty.
def xar_go_fmt_tparams_use(tvars):
    if (tvars is None):
        return ""
    else:
        return ("[" + string_join(tvars, ", ") + "]")

# Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields.
def xar_go_prep_struct_fields(fields, env, stbl, kw, slow, tpset, acc_fn, acc_pn, acc_t, seen_f):
    if (fields is None):
        return (reverse(acc_fn), reverse(acc_pn), reverse(acc_t))
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fbase = xar_go_field_name(str(fsym), kw)
        fnm = (xar_mangle_fresh(fbase, 2, seen_f, seen_f) if (fbase in seen_f) else fbase)
        pnm = xar_go_sanitize_ident(str(fsym), kw)
        fty0 = (xar_go_render_type_tp(ty, kw, env, stbl, tpset) if al_truthy(has_ty) else "any")
        is_self = ((al_bool((not (slow is None))) and ((symbolp(ty) and al_equal(string_downcase(str(ty)), slow)) or (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), slow))))) if al_truthy(has_ty) else None)
        fty = (("*" + fty0) if al_truthy(is_self) else fty0)
        return xar_go_prep_struct_fields(tail(fields), env, stbl, kw, slow, tpset, cons(fnm, acc_fn), cons(pnm, acc_pn), cons(fty, acc_t), map_put(seen_f, fnm, True))

# Format Go struct field declarations as tab-indented `Field Type` lines.
def xar_go_struct_field_lines(fnames, ftypes, acc):
    if (fnames is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_go_struct_field_lines(tail(fnames), tail(ftypes), cons(("\t" + head(fnames) + " " + head(ftypes) + "\n"), acc))

# Format constructor parameter declarations as comma-separated `name Type` pairs for Go `make<Struct>` helpers.
def xar_go_ctor_params(pnames, ftypes, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_go_ctor_params(tail(pnames), tail(ftypes), cons((head(pnames) + " " + head(ftypes)), acc))

# Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors.
def xar_go_ctor_inits(fnames, pnames, acc):
    if (fnames is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_go_ctor_inits(tail(fnames), tail(pnames), cons((head(fnames) + ": " + head(pnames)), acc))

# Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined.
def xar_go_render_defstruct_env(form, env, stbl):
    _ssym, sname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    slow = string_downcase(sname_raw)
    cname = xar_go_lookup_pascal(sname_raw, env, stbl, kw)
    tvars, tpset = xar_disambig_tparams(tparams, kw, True)
    tdecl = xar_go_fmt_tparams_decl(tvars, None)
    tuse = xar_go_fmt_tparams_use(tvars)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    fields = xar_struct_fields_ctx(form, stbl_tp, ({} if (tpset is None) else tpset), xar_env_to_mod_ctx(env))
    fnames, pnames, ftypes = xar_go_prep_struct_fields(fields, env, stbl_tp, kw, slow, tpset, None, None, None, {})
    tdef = (("type " + cname + tdecl + " struct{}\n\n") if (fnames is None) else ("type " + cname + tdecl + " struct {\n" + xar_go_struct_field_lines(fnames, ftypes, None) + "}\n\n"))
    make_raw = ("make-" + sname_raw)
    user_has_make = al_bool((not (xar_env_rmap(env).get(make_raw) is None)))
    make_base = xar_go_sanitize_ident(make_raw, kw)
    make_fn = (xar_go_fix_head((xar_go_mod_flat_pfx(cm, kw) + "__" + make_base), kw) if ((not (cm is None)) and (not al_truthy(xar_go_sole_mod_p(cm, stbl)))) else make_base)
    ctor = ("" if al_truthy(user_has_make) else ("func " + make_fn + tdecl + "(" + xar_go_ctor_params(pnames, ftypes, None) + ") " + cname + tuse + " {\n" + "\treturn " + cname + tuse + "{" + xar_go_ctor_inits(fnames, pnames, None) + "}\n" + "}\n\n"))
    return (tdef + ctor)

# Render each `(data ...)` ADT variant as a Go struct type implementing the parent sum type's unexported marker method.
def xar_go_render_data_variants(variants, env, tname, tvars, tpset, stbl, kw, acc):
    if (variants is None):
        return bytes_concat(reverse(acc))
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        vname = xar_go_lookup_pascal(vraw, env, stbl, kw)
        fields = (tail(v) if pairp(v) else None)
        tdecl = xar_go_fmt_tparams_decl(tvars, None)
        tuse = xar_go_fmt_tparams_use(tvars)
        marker = ("is" + tname + "()")
        fnames, _pnames, ftypes = xar_go_prep_struct_fields(fields, env, stbl, kw, None, tpset, None, None, None, {})
        vdef = (("type " + vname + tdecl + " struct{}\n\n" + "func (" + vname + tuse + ") " + marker + " {}\n\n") if (fnames is None) else ("type " + vname + tdecl + " struct {\n" + xar_go_struct_field_lines(fnames, ftypes, None) + "}\n\n" + "func (" + vname + tuse + ") " + marker + " {}\n\n"))
        return xar_go_render_data_variants(tail(variants), env, tname, tvars, tpset, stbl, kw, cons(vdef, acc))

# Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant struct types.
def xar_go_render_data_env(form, env, stbl):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    tname = xar_go_lookup_pascal(tname_raw, env, stbl, kw)
    tvars, tpset = xar_disambig_tparams(tparams, kw, True)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    tdecl = xar_go_fmt_tparams_decl(tvars, None)
    iface = ("type " + tname + tdecl + " interface {\n\tis" + tname + "()\n}\n\n")
    vdefs = xar_go_render_data_variants(tail(tail(form)), env, tname, tvars, tpset, stbl_tp, kw, None)
    return (iface + vdefs)

# Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias.
def xar_go_render_type_alias_env(form, env, stbl):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cname = xar_go_lookup_pascal(tname_raw, env, stbl, kw)
    tvars, tpset = xar_disambig_tparams(tparams, kw, True)
    tdecl = xar_go_fmt_tparams_decl(tvars, None)
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    rhs = xar_go_render_type_tp(head(tail(tail(form))), kw, env, stbl_tp, tpset)
    return ("type " + cname + tdecl + " = " + rhs + "\n\n")

# Render external `(import ...)` forms as Go comments while eliding imports of inline modules defined in the same file.
def xar_go_render_import(args, stbl):
    if ((args is None) or (not symbolp(head(args)))):
        return ""
    else:
        mraw = str(head(args))
        mlow = string_downcase(mraw)
        if al_truthy(xar_inline_mod_p(mlow, stbl)):
            return ""
        else:
            has_al, alias, has_on, onlys = xar_parse_import_opts(tail(args), None, None, None, None)
            ap = ((" as " + str(alias)) if al_truthy(has_al) else "")
            op = ((" (" + string_join(xar_export_names(onlys, None), ", ") + ")") if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else "")
            return ("// import " + xar_sanitize_comment((mraw + ap + op), None) + "\n\n")

# Render a `(module ...)` block in Go by seeding a module-scoped environment and emitting its comment header and flattened body.
def xar_go_render_module_env(form, env, stbl, annotate, docmap, doc_pfx):
    mname = str(head(tail(form)))
    mlow = string_downcase(mname)
    body = tail(tail(form))
    menv0 = xar_env_with_mod(xar_env_with_used(xar_go_env_empty(stbl), xar_env_used(env)), mlow, {}, {})
    menv = xar_go_env_seed_top_defs(body, menv0, stbl)
    bstr = xar_go_render_top_loop(body, stbl, annotate, menv, docmap, doc_pfx, 0, None)
    return ("// module " + xar_sanitize_comment(mname, None) + "\n\n" + bstr)

# Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks.
def xar_go_render_top_form(f, env, stbl, annotate, docmap, doc_pfx, idx):
    if (pairp(f) and symbolp(head(f))):
        hn = str(head(f))
        flen = xar_proper_list_len(f)
        if ((flen >= 3) and (((al_equal(hn, "defun") or al_equal(hn, "defun-local") or al_equal(hn, "def") or al_equal(hn, "def-")) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
            ktag = ("local" if al_truthy(xar_str_eq2(hn, "defun-local", "def-")) else ("macro" if al_equal(hn, "defmacro") else "pub"))
            return xar_go_render_defun_env(f, ktag, env, stbl)
        elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_go_render_defstruct_env(f, env, stbl)
        elif (al_equal(hn, "data") and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_go_render_data_env(f, env, stbl)
        elif (al_equal(hn, "type") and (flen >= 3) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_go_render_type_alias_env(f, env, stbl)
        elif (al_equal(hn, "defvar") and (flen >= 2) and symbolp(head(tail(f)))):
            vnm = xar_go_sanitize_ident(str(head(tail(f))), xar_env_kw(env))
            vval = (xar_go_render_expr(head(tail(tail(f))), env, stbl) if (flen >= 3) else "nil")
            return ("var " + vnm + " = " + vval + "\n\n")
        elif al_equal(hn, "export"):
            return ("// export: " + xar_sanitize_comment(string_join(xar_export_names(tail(f), None), ", "), None) + "\n\n")
        elif al_equal(hn, "import"):
            return xar_go_render_import(tail(f), stbl)
        elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
            cpfx = (("m:" + str(idx) + ":") if al_equal(doc_pfx, "t:") else "")
            return xar_go_render_module_env(f, env, stbl, annotate, docmap, cpfx)
        else:
            return ("func init() {\n" + xar_go_render_stmts([f], "void", 1, env, stbl, None, None) + "}\n\n")
    else:
        return ("func init() {\n" + xar_go_render_stmts([f], "void", 1, env, stbl, None, None) + "}\n\n")

# Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines.
def xar_go_render_top_loop(forms, stbl, annotate, env, docmap, doc_pfx, idx, acc):
    if (forms is None):
        return bytes_concat(reverse(acc))
    else:
        f = head(forms)
        is_imp = (pairp(f) and (symbolp(head(f)) and al_equal(str(head(f)), "import")))
        env2 = (xar_go_env_apply_import(env, f, stbl) if al_truthy(is_imp) else env)
        code = xar_go_render_top_form(f, env, stbl, annotate, docmap, doc_pfx, idx)
        if (al_truthy(is_imp) and al_num_eq(al_len(code), 0)):
            return xar_go_render_top_loop(tail(forms), stbl, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), acc)
        else:
            ann = (xar_annotate_line(f, "go") if al_truthy(annotate) else "")
            doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, "go")
            return xar_go_render_top_loop(tail(forms), stbl, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), cons(code, cons(doc, cons(ann, acc))))

# Emit Go source definitions for only the `Al*` types and `al*` runtime helper functions present in the used set.
def xar_go_prelude_code(used):
    return (("type AlSym string\n\n" if (("AlSym" in used) or ("alSym" in used)) else "") + ("type AlPid any\n\n" if ("AlPid" in used) else "") + ("type AlPair struct {\n\tHead any\n\tTail any\n}\n\n" if (("AlPair" in used) or ("alCons" in used) or ("alHead" in used) or ("alTail" in used) or ("alIsPair" in used)) else "") + ("func alSym(s string) AlSym { return AlSym(s) }\n" if ("alSym" in used) else "") + ("func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, \"\", [] are true)\n" if ("alTruthy" in used) else "") + ("func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }\n" if ("alAnd" in used) else "") + ("func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }\n" if ("alOr" in used) else "") + (("func alEq(a, b any) (eq bool) {\n" + "\tswitch a.(type) {\n" + "\tcase []any, map[any]any:\n" + "\t\treturn false\n" + "\t}\n" + "\tdefer func() {\n" + "\t\tif recover() != nil {\n" + "\t\t\teq = false\n" + "\t\t}\n" + "\t}()\n" + "\treturn a == b\n" + "}\n") if ("alEq" in used) else "") + (("func alEqual(a, b any) bool { // structural equality\n" + "\tswitch x := a.(type) {\n" + "\tcase []any:\n" + "\t\ty, ok := b.([]any)\n" + "\t\tif !ok || len(x) != len(y) {\n" + "\t\t\treturn false\n" + "\t\t}\n" + "\t\tfor i := range x {\n" + "\t\t\tif !alEqual(x[i], y[i]) {\n" + "\t\t\t\treturn false\n" + "\t\t\t}\n" + "\t\t}\n" + "\t\treturn true\n" + "\tcase map[any]any:\n" + "\t\ty, ok := b.(map[any]any)\n" + "\t\tif !ok || len(x) != len(y) {\n" + "\t\t\treturn false\n" + "\t\t}\n" + "\t\tfor k, v := range x {\n" + "\t\t\tyv, exists := y[k]\n" + "\t\t\tif !exists || !alEqual(v, yv) {\n" + "\t\t\t\treturn false\n" + "\t\t\t}\n" + "\t\t}\n" + "\t\treturn true\n" + "\tdefault:\n" + "\t\treturn alEq(a, b)\n" + "\t}\n" + "}\n") if ("alEqual" in used) else "") + ("func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored\n" if ("alDiv" in used) else "") + ("func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored\n" if ("alMod" in used) else "") + ("func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap\n" if ("alWrap" in used) else "") + (("func alAt(v any, i int64) any {\n" + "\tswitch x := v.(type) {\n" + "\tcase string:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn int64(x[i])\n" + "\tcase []any:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn x[i]\n" + "\tdefault:\n" + "\t\treturn nil\n" + "\t}\n" + "}\n") if ("alAt" in used) else "") + ("func alVecRef(v any, i int64) any { return alAt(v, i) }\n" if ("alVecRef" in used) else "") + (("func alVecGetOr(v any, i any, d any) any {\n" + "\txs, ok := v.([]any)\n" + "\tif !ok {\n" + "\t\tpanic(\"vec-get-or: expected vec\")\n" + "\t}\n" + "\tvar idx int64\n" + "\tswitch iv := i.(type) {\n" + "\tcase int64:\n" + "\t\tidx = iv\n" + "\tcase int:\n" + "\t\tidx = int64(iv)\n" + "\tdefault:\n" + "\t\tpanic(\"vec-get-or: expected integer index\")\n" + "\t}\n" + "\tif idx < 0 {\n" + "\t\tidx += int64(len(xs))\n" + "\t}\n" + "\tif idx < 0 || idx >= int64(len(xs)) {\n" + "\t\treturn d\n" + "\t}\n" + "\treturn xs[idx]\n" + "}\n") if ("alVecGetOr" in used) else "") + (("func alLen(v any) int64 {\n" + "\tswitch x := v.(type) {\n" + "\tcase string:\n" + "\t\treturn int64(len(x))\n" + "\tcase []any:\n" + "\t\treturn int64(len(x))\n" + "\tcase map[any]any:\n" + "\t\treturn int64(len(x))\n" + "\tdefault:\n" + "\t\treturn 0\n" + "\t}\n" + "}\n") if ("alLen" in used) else "") + (("func alSub(s any, i, j int64) any {\n" + "\tswitch x := s.(type) {\n" + "\tcase string:\n" + "\t\treturn x[i:j]\n" + "\tcase []any:\n" + "\t\treturn x[i:j]\n" + "\tdefault:\n" + "\t\treturn nil\n" + "\t}\n" + "}\n") if ("alSub" in used) else "") + (("func alInt(x any) int64 {\n" + "\tswitch v := x.(type) {\n" + "\tcase int64:\n" + "\t\treturn v\n" + "\tcase float64:\n" + "\t\treturn int64(v)\n" + "\tdefault:\n" + "\t\treturn 0\n" + "\t}\n" + "}\n") if ("alInt" in used) else "") + ("func alStr(x any) string { if s, ok := x.(string); ok { return s }; return \"\" }\n" if ("alStr" in used) else "") + ("func alCat(parts ...any) string { out := \"\"; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }\n" if ("alCat" in used) else "") + ("func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }\n" if ("alCons" in used) else "") + ("func alHead(x any) any { return x.(AlPair).Head }\n" if ("alHead" in used) else "") + (("func alListHeadOr(xs any, d any) any {\n" + "\tif xs == nil {\n" + "\t\treturn d\n" + "\t}\n" + "\tswitch v := xs.(type) {\n" + "\tcase AlPair:\n" + "\t\treturn v.Head\n" + "\tcase []any:\n" + "\t\tif len(v) == 0 {\n" + "\t\t\treturn d\n" + "\t\t}\n" + "\t\treturn v[0]\n" + "\tdefault:\n" + "\t\tpanic(\"list-head-or: expected list\")\n" + "\t}\n" + "}\n") if ("alListHeadOr" in used) else "") + ("func alTail(x any) any { return x.(AlPair).Tail }\n" if ("alTail" in used) else "") + ("func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }\n" if ("alIsPair" in used) else "") + ("func alIsVec(x any) bool { _, ok := x.([]any); return ok }\n" if ("alIsVec" in used) else "") + ("func alList(xs ...any) []any { return xs }\n" if ("alList" in used) else "") + ("func alGet(m map[any]any, k any) any { return m[k] }\n" if ("alGet" in used) else "") + (("func alMapGetOr(m any, k any, d any) any {\n" + "\tmp, ok := m.(map[any]any)\n" + "\tif !ok {\n" + "\t\tpanic(\"map-get-or: expected map\")\n" + "\t}\n" + "\tif v, found := mp[k]; found {\n" + "\t\treturn v\n" + "\t}\n" + "\treturn d\n" + "}\n") if ("alMapGetOr" in used) else "") + (("func alPut(m any, k, v any) any {\n" + "\tif mp, ok := m.(map[any]any); ok {\n" + "\t\tout := make(map[any]any, len(mp)+1)\n" + "\t\tfor mk, mv := range mp { out[mk] = mv }\n" + "\t\tout[k] = v\n" + "\t\treturn out\n" + "\t}\n" + "\treturn m\n" + "}\n") if ("alPut" in used) else "") + ("func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }\n" if ("alHas" in used) else "") + (("func alDel(m map[any]any, k any) map[any]any {\n" + "\tout := make(map[any]any, len(m))\n" + "\tfor mk, mv := range m { if mk != k { out[mk] = mv } }\n" + "\treturn out\n" + "}\n") if ("alDel" in used) else "") + ("func alApply(fn any, args any) any { _ = args; return fn }\n" if ("alApply" in used) else "") + ("func alAssert(ok bool, kind string) { if !ok { panic(kind + \" contract failed\") } }\n" if ("alAssert" in used) else "") + ("func alBigInt(s string) any { return s } // arbitrary-precision Alien integer\n" if ("alBigInt" in used) else "") + ("func alNaN() float64 { var z float64; return z / z }\n" if ("alNaN" in used) else "") + ("func alInf(sign float64) float64 { var z float64; return sign / z }\n" if ("alInf" in used) else "") + (("func alCatchReturn(fn func() any) (res any) {\n" + "\tdefer func() {\n" + "\t\tif r := recover(); r != nil {\n" + "\t\t\tres = r\n" + "\t\t}\n" + "\t}()\n" + "\treturn fn()\n" + "}\n") if ("alCatchReturn" in used) else "") + ("func alReturnVal(v any) any { panic(v) }\n" if ("alReturnVal" in used) else "") + ("func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }\n" if ("alFuture" in used) else "") + ("func alForce(ch chan any) any { return <-ch }\n" if ("alForce" in used) else "") + ("func alRecv() any { return nil }\n" if ("alRecv" in used) else "") + ("func alRecvTimeout(ms int64) any { _ = ms; return nil }\n" if ("alRecvTimeout" in used) else "") + ("func alQuasiquote(x any) any { return x }\n" if ("alQuasiquote" in used) else "") + ("func alUnquote(x any) any { return x }\n" if ("alUnquote" in used) else "") + ("func alUnquoteSplice(x any) any { return x }\n" if ("alUnquoteSplice" in used) else "") + ("func alValues(xs ...any) []any { return xs }\n" if ("alValues" in used) else ""))

# Scan rendered Go body text for referenced helpers and types, closing transitive dependencies before emitting the zero-import prelude.
def xar_go_render_prelude(body):
    names = xar_helpers_used_loop(xar_go_helper_names(), body, None)
    u0 = xar_list_to_set(names)
    u1 = (map_put(u0, "alTruthy", True) if (("alAnd" in u0) or ("alOr" in u0)) else u0)
    u2 = (map_put(u1, "alAt", True) if ("alVecRef" in u1) else u1)
    u2b = (map_put(u2, "alEq", True) if ("alEqual" in u2) else u2)
    u3 = (map_put(u2b, "AlSym", True) if al_truthy(xar_str_contains_p(body, "AlSym")) else u2b)
    u4 = (map_put(u3, "AlPid", True) if al_truthy(xar_str_contains_p(body, "AlPid")) else u3)
    u5 = (map_put(u4, "AlPair", True) if (al_truthy(xar_str_contains_p(body, "AlPair")) or ("alListHeadOr" in u4)) else u4)
    if al_num_eq(al_len(map_keys(u5)), 0):
        return ""
    else:
        return ("// Alien semantics helpers used below\n" + xar_go_prelude_code(u5) + "\n")

# Emit the Go view summary header comment, optional effect list, and `package <name>` declaration.
def xar_go_render_banner(stats, pkg_name):
    df = al_at(stats, 0)
    st = al_at(stats, 1)
    ef = al_at(stats, 2)
    head_2 = ("// [Alien pure view (go) | " + str(df) + " fns, " + str(st) + " structs | " + str(ef) + " effectful]\n")
    eff = xar_format_effects(stats)
    eff_line = ("" if (eff is None) else ("// effects: " + eff + "\n"))
    return (head_2 + eff_line + "package " + pkg_name + "\n\n")

# Full Go rendering pipeline combining prescan, injective mangling, sole-module package detection, selective prelude, and UTF-8 sanitization.
def xar_render_go_program_full(forms, annotate, cases, docs):
    r = (lambda stats: (lambda kw: (lambda sole_mod: (lambda pkg_name: (lambda stbl0: (lambda stbl: (lambda banner: (lambda env0: (lambda body: (lambda prelude: (lambda out: [out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)])(xar_go_fix_utf8((banner if al_num_eq(al_len(body), 0) else (banner + prelude + body)))))(xar_go_render_prelude(body)))(xar_go_render_top_loop(forms, stbl, annotate, env0, docs, "t:", 0, None)))(xar_go_env_seed_top_defs(forms, xar_go_env_empty(stbl), stbl)))(xar_go_render_banner(stats, pkg_name)))((stbl0 if (sole_mod is None) else map_put(stbl0, "__go_sole_mod", sole_mod))))(xar_fix_pascal_collisions(map_put(al_at(stats, 7), "__kw_go", kw))))(xar_go_pkg_name(sole_mod, kw)))(xar_go_detect_sole_mod(forms)))(xar_go_build_mangle(forms)))(xar_prescan_with_cases(forms, cases))
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Render parsed Alien forms to Go without raw-source docblocks.
def xar_render_go_program(forms, annotate, cases):
    return xar_render_go_program_full(forms, annotate, cases, {})

# Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks.
def xar_render_go_program_src(src, forms, annotate):
    return xar_render_go_program_full(forms, annotate, xar_scan_decl_cases(src), xar_scan_docblocks(src))

# Erlang reserved keywords (OTP 27+, including maybe/else)
def xar_erl_kw() -> dict[Any, Any]:
    return xar_list_to_set(["after", "and", "andalso", "band", "begin", "bnot", "bor", "bsl", "bsr", "bxor", "case", "catch", "cond", "div", "end", "fun", "if", "let", "not", "of", "or", "orelse", "receive", "rem", "try", "when", "xor", "maybe", "else"])

# Auto-imported Erlang BIFs that user-defined top-level functions must not shadow
def xar_erl_bifs():
    return xar_list_to_set(["abs", "apply", "atom_to_binary", "atom_to_list", "binary_part", "binary_to_atom", "binary_to_existing_atom", "binary_to_float", "binary_to_integer", "binary_to_list", "binary_to_term", "bit_size", "bitstring_to_list", "byte_size", "ceil", "date", "demonitor", "element", "erase", "error", "exit", "float", "float_to_binary", "float_to_list", "floor", "garbage_collect", "get", "get_keys", "group_leader", "halt", "hd", "integer_to_binary", "integer_to_list", "iolist_size", "iolist_to_binary", "is_alive", "is_atom", "is_binary", "is_bitstring", "is_boolean", "is_float", "is_function", "is_integer", "is_list", "is_map", "is_map_key", "is_number", "is_pid", "is_port", "is_process_alive", "is_record", "is_reference", "is_tuple", "length", "link", "list_to_atom", "list_to_binary", "list_to_bitstring", "list_to_existing_atom", "list_to_float", "list_to_integer", "list_to_pid", "list_to_port", "list_to_ref", "list_to_tuple", "make_ref", "map_get", "map_size", "max", "min", "monitor", "monitor_node", "node", "nodes", "now", "open_port", "pid_to_list", "port_close", "port_command", "port_connect", "port_control", "pre_loaded", "process_flag", "process_info", "processes", "purge_module", "put", "register", "registered", "round", "self", "setelement", "size", "spawn", "spawn_link", "spawn_monitor", "spawn_opt", "split_binary", "statistics", "term_to_binary", "throw", "time", "tl", "trunc", "tuple_size", "tuple_to_list", "unlink", "unregister", "whereis"])

# Reserved helper names emitted by this renderer
def xar_erl_helper_names():
    return ["al_truthy", "al_assert", "al_div", "al_mod", "al_wrap", "al_equal", "al_eq", "al_vec", "al_at", "al_map_get_or", "al_vec_get_or", "al_list_head_or", "al_try_parse_lisp", "al_put", "al_len", "al_sub", "al_nth", "al_car", "al_cdr", "al_str", "al_int", "al_f64", "al_sym", "al_vec_sum", "al_apply", "al_future", "al_force", "al_try", "al_while", "al_pairp", "al_null", "al_vecp", "al_futurep", "al_toplevel"]

# Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification.
def xar_erl_is_lower(cc):
    return (al_bool((cc >= 97)) and al_bool((cc <= 122)))

# Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification.
def xar_erl_is_upper(cc):
    return (al_bool((cc >= 65)) and al_bool((cc <= 90)))

# Check whether an ASCII byte is an ASCII digit `0`..`9`.
def xar_erl_is_digit(cc):
    return (al_bool((cc >= 48)) and al_bool((cc <= 57)))

# Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization.
def xar_erl_low_cc(cc):
    if al_truthy(xar_erl_is_upper(cc)):
        return bytes_byte(al_wrap((cc + 32)))
    else:
        return bytes_byte(cc)

# Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes.
def xar_erl_hex_esc(cc):
    return ("\\x{" + xar_hex_nibble(((cc >> 4) & 15)) + xar_hex_nibble((cc & 15)) + "}")

# Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes)
def xar_erl_escape_quoted_loop(s, i, n, qcc, seg, acc):
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        qstr = bytes_byte(qcc)
        return bytes_concat(cons(qstr, reverse(cons(qstr, acc2))))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, qcc) or al_num_eq(cc, 92) or (cc < 32) or al_num_eq(cc, 127)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            rep = ("\\n" if al_num_eq(cc, 10) else ("\\r" if al_num_eq(cc, 13) else ("\\t" if al_num_eq(cc, 9) else ("\\\\" if al_num_eq(cc, 92) else ("\\\"" if al_num_eq(cc, 34) else ("\\'" if al_num_eq(cc, 39) else xar_erl_hex_esc(cc)))))))
            return xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, al_wrap((i + 1)), cons(rep, acc2))
        elif (cc >= 128):
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_erl_escape_quoted_loop(s, al_wrap((i + k)), n, qcc, seg, acc)
            else:
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, al_wrap((i + 1)), cons(xar_erl_hex_esc(cc), acc2))
        else:
            return xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, seg, acc)

# Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping.
def xar_erl_escape_str(s):
    return xar_erl_escape_quoted_loop(s, 0, al_len(s), 34, 0, None)

# Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping.
def xar_erl_escape_atom_q(s):
    return xar_erl_escape_quoted_loop(s, 0, al_len(s), 39, 0, None)

# Check if raw string is a valid bare unquoted Erlang atom
def xar_erl_bare_atom_chars_p(s, i, n):
    if (i >= n):
        return True
    else:
        cc = al_at(s, i)
        if (al_truthy(xar_erl_is_lower(cc)) or al_truthy(xar_erl_is_digit(cc)) or al_num_eq(cc, 95)):
            return xar_erl_bare_atom_chars_p(s, al_wrap((i + 1)), n)
        else:
            return None

# Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords.
def xar_erl_bare_atom_p(s, kw):
    n = al_len(s)
    return (((al_bool((not (s in kw))) if al_truthy(xar_erl_bare_atom_chars_p(s, 1, n)) else None) if al_truthy(xar_erl_is_lower(al_at(s, 0))) else None) if (n > 0) else None)

# Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise.
def xar_erl_atom_lit(raw, kw):
    if al_truthy(xar_erl_bare_atom_p(raw, kw)):
        return raw
    else:
        return xar_erl_escape_atom_q(raw)

# Sanitize raw Alien identifier to lowercase unquoted Erlang atom base
def xar_erl_san_atom_loop(s, i, n, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            return xar_erl_san_atom_loop(s, al_wrap((i + 2)), n, cons("_to_", acc))
        elif al_num_eq(cc, 45):
            return xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons("_", acc))
        elif (al_truthy(xar_erl_is_lower(cc)) or al_truthy(xar_erl_is_digit(cc)) or al_num_eq(cc, 95)):
            return xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        elif al_truthy(xar_erl_is_upper(cc)):
            return xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(xar_erl_low_cc(cc), acc))
        else:
            tok = xar_san_special(cc, None, al_bool((not (acc is None))))
            return xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(tok, acc))

# Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`) and avoids Erlang keywords by appending `_`.
def xar_erl_fix_atom_head(s, kw):
    s1 = ("a_sym" if al_num_eq(al_len(s), 0) else s)
    c0 = al_at(s1, 0)
    s2 = (s1 if al_truthy(xar_erl_is_lower(c0)) else ("a_" + s1))
    if (s2 in kw):
        return (s2 + "_")
    else:
        return s2

# Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`.
def xar_erl_san_atom_base(raw, kw):
    if al_equal(raw, "_"):
        return "a_wild"
    else:
        return xar_erl_fix_atom_head(xar_erl_san_atom_loop(raw, 0, al_len(raw), None), kw)

# Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom.
def xar_erl_mod_segs_loop(segs, kw, acc):
    if (segs is None):
        return xar_erl_fix_atom_head(string_join(reverse(acc), "_"), kw)
    else:
        return xar_erl_mod_segs_loop(tail(segs), kw, cons(xar_erl_san_atom_base(head(segs), kw), acc))

# Convert a dotted Alien module name into a valid unquoted Erlang module atom.
def xar_erl_mod_atom(mraw, kw):
    segs = xar_split_dot_loop(mraw, 0, al_len(mraw), 0, None)
    return xar_erl_mod_segs_loop(segs, kw, None)

# Injective Erlang identifier mangling: never collapses distinct symbols (foo-bar vs foo_bar)
def xar_erl_mangle_bases(names, kw, acc):
    if (names is None):
        return acc
    else:
        return xar_erl_mangle_bases(tail(names), kw, map_put(acc, xar_erl_san_atom_base(head(names), kw), True))

# Assign unique Erlang atom identifiers across all program symbols, suffixing collisions while leaving unshadowed BIFs intact.
def xar_erl_mangle_assign(names, kw, bases, taken, ov, udefs):
    if (names is None):
        return (taken, ov)
    else:
        raw = head(names)
        b = xar_erl_san_atom_base(raw, kw)
        hit = taken.get(b)
        bif_ok = (al_equal(hit, sym("bif")) and al_bool((udefs.get(raw) is None)))
        if (al_equal(raw, "_") or (hit is None) or al_truthy(bif_ok)):
            return xar_erl_mangle_assign(tail(names), kw, bases, map_put(taken, b, raw), ov, udefs)
        else:
            cand = xar_mangle_fresh(b, 2, taken, bases)
            return xar_erl_mangle_assign(tail(names), kw, bases, map_put(taken, cand, raw), map_put(ov, ("mg: " + raw), cand), udefs)

# Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed.
def xar_erl_mark_bifs(ks, taken):
    if (ks is None):
        return taken
    else:
        return xar_erl_mark_bifs(tail(ks), map_put(taken, head(ks), sym("bif")))

# Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers.
def xar_erl_collect_all_udefs(stk, acc):
    if (stk is None):
        return acc
    else:
        f = head(stk)
        rest = tail(stk)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_erl_collect_all_udefs(rest, acc)
        elif ((al_eq(head(f), sym("def")) or al_eq(head(f), sym("defun")) or al_eq(head(f), sym("def-")) or al_eq(head(f), sym("defun-local"))) and pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            return xar_erl_collect_all_udefs(rest, map_put(acc, fraw, True))
        elif ((al_eq(head(f), sym("defmacro")) or al_eq(head(f), sym("defvar"))) and pairp(tail(f)) and symbolp(head(tail(f)))):
            return xar_erl_collect_all_udefs(rest, map_put(acc, str(head(tail(f))), True))
        elif (al_eq(head(f), sym("module")) and pairp(tail(f))):
            return xar_erl_collect_all_udefs(xar_append_fast(tail(tail(f)), rest), acc)
        else:
            return xar_erl_collect_all_udefs(rest, acc)

# Build the per-program Erlang keyword and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions.
def xar_erl_build_mangle(forms):
    kw00 = map_put(xar_erl_kw(), "qm-on", True)
    kw0 = xar_merge_map(kw00, xar_qual_mods_loop(forms, {}))
    names = xar_collect_syms_loop([forms], {}, None)
    bases = xar_erl_mangle_bases(names, kw0, {})
    udefs = xar_erl_collect_all_udefs(forms, {})
    bifs = xar_erl_bifs()
    taken0 = xar_erl_mark_bifs(map_keys(bifs), xar_list_to_set(xar_erl_helper_names()))
    taken, ov = xar_erl_mangle_assign(names, kw0, bases, taken0, {}, udefs)
    return xar_mangle_marks(map_keys(taken), xar_merge_map(kw0, ov))

# Look up the injective mangled Erlang atom for a symbol, falling back to base atom sanitization when uncollided.
def xar_erl_atom_ident(raw, kw):
    hit = kw.get(("mg: " + raw))
    if (not (hit is None)):
        return hit
    else:
        return xar_erl_san_atom_base(raw, kw)

# Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*)
def xar_erl_var_loop(s, i, n, cap_next, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            return xar_erl_var_loop(s, al_wrap((i + 2)), n, True, cons("To", acc))
        elif (al_num_eq(cc, 45) or al_num_eq(cc, 95)):
            return xar_erl_var_loop(s, al_wrap((i + 1)), n, True, acc)
        elif (al_truthy(xar_erl_is_lower(cc)) or al_truthy(xar_erl_is_upper(cc)) or al_truthy(xar_erl_is_digit(cc))):
            ch = (xar_cap_cc(cc) if (al_truthy(cap_next) and al_truthy(xar_erl_is_lower(cc))) else bytes_byte(cc))
            return xar_erl_var_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        else:
            tok = xar_san_special(cc, True, al_bool((not (acc is None))))
            return xar_erl_var_loop(s, al_wrap((i + 1)), n, True, cons(tok, acc))

# Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`.
def xar_erl_var_base(raw):
    if al_equal(raw, "_"):
        return "_"
    elif al_num_eq(al_len(raw), 0):
        return "V"
    elif al_num_eq(al_at(raw, 0), 95):
        rest = xar_erl_var_loop(raw, 1, al_len(raw), True, None)
        if al_num_eq(al_len(rest), 0):
            return "_V"
        else:
            return ("_" + rest)
    else:
        b = xar_erl_var_loop(raw, 0, al_len(raw), True, None)
        if al_num_eq(al_len(b), 0):
            return "V"
        elif al_truthy(xar_erl_is_upper(al_at(b, 0))):
            return b
        elif al_truthy(xar_erl_is_lower(al_at(b, 0))):
            return (xar_cap_cc(al_at(b, 0)) + al_sub(b, 1, al_len(b)))
        else:
            return ("V" + b)

# Erlang env: (vec rmap used kw curmod aliases unqual funs vars)
def xar_erl_env_make(rmap, used, kw, curmod, aliases, unqual, funs, vars):
    return [rmap, used, kw, curmod, aliases, unqual, funs, vars]

# Read the local variable rename map slot from an Erlang renderer environment vector.
def xar_erl_env_rmap(e):
    return al_at(e, 0)

# Read the set of already-allocated Erlang variable names from an Erlang environment vector.
def xar_erl_env_used(e):
    return al_at(e, 1)

# Read the keyword and injective mangling map slot from an Erlang environment vector.
def xar_erl_env_kw(e):
    return al_at(e, 2)

# Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector.
def xar_erl_env_curmod(e):
    return al_at(e, 3)

# Read the imported module alias map slot from an Erlang environment vector.
def xar_erl_env_aliases(e):
    return al_at(e, 4)

# Read the unqualified-import lookup map slot from an Erlang environment vector.
def xar_erl_env_unqual(e):
    return al_at(e, 5)

# Read the prescanned function name/arity table slot from an Erlang environment vector.
def xar_erl_env_funs(e):
    return al_at(e, 6)

# Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector.
def xar_erl_env_vars(e):
    return al_at(e, 7)

# Return a copy of an Erlang environment with an updated set of allocated variable names.
def xar_erl_env_with_used(e, used):
    return xar_erl_env_make(xar_erl_env_rmap(e), used, xar_erl_env_kw(e), xar_erl_env_curmod(e), xar_erl_env_aliases(e), xar_erl_env_unqual(e), xar_erl_env_funs(e), xar_erl_env_vars(e))

# Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports.
def xar_erl_env_with_mod(e, curmod, aliases, unqual):
    return xar_erl_env_make(xar_erl_env_rmap(e), xar_erl_env_used(e), xar_erl_env_kw(e), curmod, aliases, unqual, xar_erl_env_funs(e), xar_erl_env_vars(e))

# Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics.
def xar_erl_fresh_var_loop(base, k, used):
    cand = (base + "_" + str(k))
    if (cand in used):
        return xar_erl_fresh_var_loop(base, al_wrap((k + 1)), used)
    else:
        return cand

# Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope.
def xar_erl_alloc_var(raw_sym, env):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_v")
    if al_equal(raw, "_"):
        return ("_", env)
    else:
        base = xar_erl_var_base(raw)
        used = xar_erl_env_used(env)
        chosen = (xar_erl_fresh_var_loop(base, 1, used) if (base in used) else base)
        nrmap = map_put(xar_erl_env_rmap(env), raw, chosen)
        nused = map_put(used, chosen, True)
        return (chosen, xar_erl_env_make(nrmap, nused, xar_erl_env_kw(env), xar_erl_env_curmod(env), xar_erl_env_aliases(env), xar_erl_env_unqual(env), xar_erl_env_funs(env), xar_erl_env_vars(env)))

# Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used.
def xar_erl_fresh_tmp(pfx, env):
    used = xar_erl_env_used(env)
    chosen = xar_erl_fresh_var_loop(pfx, 1, used)
    return (chosen, xar_erl_env_with_used(env, map_put(used, chosen, True)))

# Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals)
def xar_erl_find_char_loop(s, i, n, cc):
    if (i >= n):
        return -1
    elif al_num_eq(al_at(s, i), cc):
        return i
    else:
        return xar_erl_find_char_loop(s, al_wrap((i + 1)), n, cc)

# Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`.
def xar_erl_fix_float_str(s):
    n = al_len(s)
    dot = xar_erl_find_char_loop(s, 0, n, 46)
    el = xar_erl_find_char_loop(s, 0, n, 101)
    eu = xar_erl_find_char_loop(s, 0, n, 69)
    epos = (el if (el >= 0) else eu)
    if ((dot < 0) and (epos >= 0)):
        return (al_sub(s, 0, epos) + ".0" + al_sub(s, epos, n))
    elif (dot < 0):
        return (s + ".0")
    elif al_num_eq(dot, 0):
        return ("0" + s)
    elif (al_num_eq(dot, 1) and al_num_eq(al_at(s, 0), 45)):
        return ("-0" + al_sub(s, 1, n))
    elif al_num_eq(al_wrap((dot + 1)), n):
        return (s + "0")
    elif ((epos >= 0) and al_num_eq(al_wrap((dot + 1)), epos)):
        return (al_sub(s, 0, al_wrap((dot + 1))) + "0" + al_sub(s, epos, n))
    else:
        return s

# Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats.
def xar_erl_f64_lit(x):
    t0 = str(x)
    if (not al_num_eq(x, x)):
        return "al_nan"
    elif al_equal(t0, "inf"):
        return "al_inf"
    elif al_equal(t0, "-inf"):
        return "al_neg_inf"
    else:
        return xar_erl_fix_float_str(t0)

# Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing.
def xar_erl_num_lit(x):
    if f64p(x):
        return xar_erl_f64_lit(x)
    else:
        return str(x)

# Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode.
def xar_erl_annotate_line(form):
    raw = format_sexp(form)
    cmp = xar_compact_str_loop(raw, 0, al_len(raw), 0, None, None)
    return ("% Alien: " + cmp + "\n")

# Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms.
def xar_erl_detect_single_mod_loop(forms, found):
    if (forms is None):
        return found
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_eq(head(f), sym("module")) and pairp(tail(f)) and symbolp(head(tail(f))) and (found is None)):
            return xar_erl_detect_single_mod_loop(tail(forms), string_downcase(str(head(tail(f)))))
        else:
            return None

# Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms.
def xar_erl_single_mod(forms):
    return xar_erl_detect_single_mod_loop(forms, None)

# Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes.
def xar_erl_is_single_mod_p(mlow, stbl):
    return (al_bool((not (mlow is None))) and (al_bool((not (stbl is None))) and al_equal(stbl.get("__erl_single_mod"), mlow)))

# Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module.
def xar_erl_flat_fn_name(raw, curmod, kw, stbl):
    base = xar_erl_atom_ident(raw, kw)
    if ((curmod is None) or al_truthy(xar_erl_is_single_mod_p(curmod, stbl))):
        return base
    else:
        return xar_erl_fix_atom_head((xar_erl_mod_atom(curmod, kw) + "__" + base), kw)

# Compute a function's Erlang arity from its parameter list, ignoring the `&rest` marker while counting rest/dotted params.
def xar_erl_count_params_loop(ps, acc):
    if (ps is None):
        return acc
    elif pairp(ps):
        if (symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
            return xar_erl_count_params_loop(tail(ps), acc)
        else:
            return xar_erl_count_params_loop(tail(ps), al_wrap((acc + 1)))
    elif symbolp(ps):
        return al_wrap((acc + 1))
    else:
        return acc

# Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types, refinement predicates, and `!unique` notes.
def xar_erl_bind_params_ex(ps, env, stbl, acc_n, acc_t, acc_p, acc_u):
    if (ps is None):
        return (reverse(acc_n), reverse(acc_t), reverse(acc_p), reverse(acc_u), env)
    elif pairp(ps):
        if (symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
            return xar_erl_bind_params_ex(tail(ps), env, stbl, acc_n, acc_t, acc_p, acc_u)
        else:
            sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(ps))
            nm, env2 = xar_erl_alloc_var(sym_2, env)
            tys = (xar_erl_render_type(ty, env, stbl, None) if al_truthy(has_ty) else None)
            nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
            nacc_u = (cons((nm + ": " + str(ty)), acc_u) if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty))) else acc_u)
            return xar_erl_bind_params_ex(tail(ps), env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    elif symbolp(ps):
        nm, env2 = xar_erl_alloc_var(ps, env)
        return (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), reverse(acc_p), reverse(acc_u), env2)
    else:
        return (reverse(acc_n), reverse(acc_t), reverse(acc_p), reverse(acc_u), env)

# Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings.
def xar_erl_render_type_list(tys, env, stbl, tpset, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xar_erl_render_type_list(tail(tys), env, stbl, tpset, cons(xar_erl_render_type(head(tys), env, stbl, tpset), acc))

# Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
# returning `(values rendered-name is-remote)`.
def xar_erl_resolve_type_atom(raw, env, stbl):
    kw = xar_erl_env_kw(env)
    n = al_len(raw)
    sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
    if ((sl > 0) and (al_wrap((sl + 1)) < n) and al_truthy(xar_qual_prefix_ok(al_sub(raw, 0, sl), kw))):
        pfx = string_downcase(al_sub(raw, 0, sl))
        mem = al_sub(raw, al_wrap((sl + 1)), n)
        al = xar_erl_env_aliases(env)
        tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
        if al_truthy(xar_inline_mod_p(tm, stbl)):
            return (xar_erl_flat_fn_name(mem, tm, kw, stbl), None)
        else:
            return ((xar_erl_mod_atom(tm, kw) + ":" + xar_erl_atom_ident(mem, kw)), True)
    else:
        low = string_downcase(raw)
        cm = xar_erl_env_curmod(env)
        if ((not (cm is None)) and al_truthy(xar_mod_has_type_p(cm, low, stbl))):
            return (xar_erl_flat_fn_name(raw, cm, kw, stbl), None)
        elif al_truthy((lambda uq: (lambda tm: ((xar_mod_has_type_p(tm, low, stbl) if al_truthy(xar_inline_mod_p(tm, stbl)) else None) if (not (tm is None)) else None))((None if (uq is None) else uq.get(low))))(xar_erl_env_unqual(env))):
            return (xar_erl_flat_fn_name(raw, xar_erl_env_unqual(env).get(low), kw, stbl), None)
        else:
            return (xar_erl_atom_ident(low, kw), None)

# Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`.
def xar_erl_tvar_name(tp):
    v = xar_erl_var_base(tp)
    if al_equal(v, "_"):
        return "_V"
    else:
        return v

# Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.).
def xar_erl_render_type(ty, env, stbl, tpset):
    eff_tp = xar_eff_tpset(tpset, stbl)
    if symbolp(ty):
        isb, nm = xar_strip_bang(string_downcase(str(ty)))
        raw_sym = (al_sub(str(ty), 1, al_len(str(ty))) if al_truthy(isb) else str(ty))
        if ((not (eff_tp is None)) and (nm in eff_tp)):
            return xar_erl_tvar_name(nm)
        elif (al_equal(nm, "i64") or al_equal(nm, "int") or al_equal(nm, "fixnum")):
            return "integer()"
        elif al_truthy(xar_str_eq2(nm, "f64", "float")):
            return "float()"
        elif al_truthy(xar_str_eq2(nm, "bool", "boolean")):
            return "boolean()"
        elif (al_equal(nm, "str") or al_equal(nm, "string") or al_equal(nm, "slice")):
            return "string()"
        elif al_truthy(xar_str_eq2(nm, "sym", "symbol")):
            return "atom()"
        elif al_equal(nm, "pid"):
            return "pid()"
        elif (al_equal(nm, "any") or al_equal(nm, "val") or al_equal(nm, "t")):
            return "any()"
        elif (al_equal(nm, "f64-vec") or al_equal(nm, "f32-vec")):
            return "list(float())"
        elif (al_equal(nm, "i64-vec") or al_equal(nm, "i32-vec") or al_equal(nm, "u8-vec")):
            return "list(integer())"
        elif (al_equal(nm, "list") or al_equal(nm, "vec") or al_equal(nm, "vector") or al_equal(nm, "pvec")):
            return "list()"
        elif al_equal(nm, "map"):
            return "map()"
        elif al_equal(nm, "pair"):
            return "{any(), any()}"
        else:
            tatom, _rem = xar_erl_resolve_type_atom(raw_sym, env, stbl)
            return (tatom + "()")
    elif (pairp(ty) and symbolp(head(ty))):
        isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        raw_hd = (al_sub(str(head(ty)), 1, al_len(str(head(ty)))) if al_truthy(isb) else str(head(ty)))
        if (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            el = (xar_erl_render_type(head(args), env, stbl, eff_tp) if pairp(args) else "any()")
            return ("list(" + el + ")")
        elif al_equal(hn, "map"):
            kt = (xar_erl_render_type(head(args), env, stbl, eff_tp) if pairp(args) else "any()")
            vt = (xar_erl_render_type(head(tail(args)), env, stbl, eff_tp) if (pairp(args) and pairp(tail(args))) else "any()")
            return ("#{" + kt + " => " + vt + "}")
        elif al_equal(hn, "pair"):
            at = (xar_erl_render_type(head(args), env, stbl, eff_tp) if pairp(args) else "any()")
            bt = (xar_erl_render_type(head(tail(args)), env, stbl, eff_tp) if (pairp(args) and pairp(tail(args))) else "any()")
            return ("{" + at + ", " + bt + "}")
        elif al_equal(hn, "values"):
            ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None)
            if (ts is None):
                return "{values}"
            else:
                return ("{values, " + string_join(ts, ", ") + "}")
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            ps = (xar_erl_render_type_list(head(args), env, stbl, eff_tp, None) if (pairp(args) and al_truthy(xar_proper_list_p(head(args)))) else None)
            rt = (xar_erl_render_type(head(tail(args)), env, stbl, eff_tp) if (pairp(args) and pairp(tail(args))) else "any()")
            return ("fun((" + string_join(ps, ", ") + ") -> " + rt + ")")
        elif al_equal(hn, "struct"):
            if (pairp(args) and (tail(args) is None)):
                return xar_erl_render_type(head(args), env, stbl, eff_tp)
            else:
                return "any()"
        else:
            tatom, _rem = xar_erl_resolve_type_atom(raw_hd, env, stbl)
            ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None)
            return (tatom + "(" + string_join(ts, ", ") + ")")
    else:
        return "any()"

# Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list.
def xar_erl_collect_funs_loop(forms, curmod, kw, stbl, funs, vars, exps, exp_seen):
    if (forms is None):
        return (funs, vars, reverse(exps))
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs, vars, exps, exp_seen)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                mlow = string_downcase(str(head(tail(f))))
                f1, v1, e1 = xar_erl_collect_funs_loop(tail(tail(f)), mlow, kw, stbl, funs, vars, None, exp_seen)
                exps2 = xar_rev_append(e1, exps)
                seen2 = xar_erl_add_seen_list(e1, exp_seen)
                return xar_erl_collect_funs_loop(rem, curmod, kw, stbl, f1, v1, exps2, seen2)
            elif ((flen >= 3) and (((al_equal(hn, "def") or al_equal(hn, "defun") or al_equal(hn, "def-") or al_equal(hn, "defun-local")) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
                _fsym, raw, _tps = xar_split_fn_hdr(head(tail(f)))
                low = string_downcase(raw)
                arity = xar_erl_count_params_loop(head(tail(tail(f))), 0)
                ename = xar_erl_flat_fn_name(raw, curmod, kw, stbl)
                key = (low if (curmod is None) else (curmod + "/" + low))
                ea_key = (ename + "/" + str(arity))
                funs1 = map_put(map_put(funs, key, cons(ename, arity)), ("__def_" + ea_key), True)
                is_pub = xar_str_eq2(hn, "def", "defun")
                add_exp = (al_bool((not (ea_key in exp_seen))) if al_truthy(is_pub) else None)
                return xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs1, vars, (cons(ea_key, exps) if al_truthy(add_exp) else exps), (map_put(exp_seen, ea_key, True) if al_truthy(add_exp) else exp_seen))
            elif (al_equal(hn, "defvar") and (flen >= 2) and symbolp(head(tail(f)))):
                raw = str(head(tail(f)))
                low = string_downcase(raw)
                ename = xar_erl_flat_fn_name(raw, curmod, kw, stbl)
                key = (low if (curmod is None) else (curmod + "/" + low))
                ea_key = (ename + "/0")
                funs1 = map_put(funs, ("__def_" + ea_key), True)
                vars1 = map_put(vars, key, ename)
                return xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs1, vars1, exps, exp_seen)
            else:
                return xar_erl_collect_funs_loop(rem, curmod, kw, stbl, funs, vars, exps, exp_seen)

# Insert a list of exported `name/arity` keys into the export deduplication map.
def xar_erl_add_seen_list(xs, m):
    if (xs is None):
        return m
    else:
        return xar_erl_add_seen_list(tail(xs), map_put(m, head(xs), True))

# Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call.
def xar_erl_resolve_call_target(raw, env, stbl):
    kw = xar_erl_env_kw(env)
    n = al_len(raw)
    sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
    if ((sl > 0) and (al_wrap((sl + 1)) < n) and al_truthy(xar_qual_prefix_ok(al_sub(raw, 0, sl), kw))):
        pfx = string_downcase(al_sub(raw, 0, sl))
        mem = al_sub(raw, al_wrap((sl + 1)), n)
        al = xar_erl_env_aliases(env)
        tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
        if al_truthy(xar_inline_mod_p(tm, stbl)):
            return xar_erl_flat_fn_name(mem, tm, kw, stbl)
        else:
            return (xar_erl_mod_atom(tm, kw) + ":" + xar_erl_atom_ident(mem, kw))
    else:
        low = string_downcase(raw)
        cm = xar_erl_env_curmod(env)
        if ((not (cm is None)) and al_truthy(xar_mod_has_def_p(cm, low, stbl))):
            return xar_erl_flat_fn_name(raw, cm, kw, stbl)
        elif al_truthy((lambda uq: ((xar_inline_mod_p(uq.get(low), stbl) if (not (uq.get(low) is None)) else None) if (not (uq is None)) else None))(xar_erl_env_unqual(env))):
            return xar_erl_flat_fn_name(raw, xar_erl_env_unqual(env).get(low), kw, stbl)
        else:
            return xar_erl_atom_ident(raw, kw)

# Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`.
def xar_erl_lookup_fun_entry(raw, env, stbl):
    funs = xar_erl_env_funs(env)
    kw = xar_erl_env_kw(env)
    n = al_len(raw)
    sl = (-1 if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/")) else xar_last_slash_loop(raw, 0, n, -1))
    if ((sl > 0) and (al_wrap((sl + 1)) < n) and al_truthy(xar_qual_prefix_ok(al_sub(raw, 0, sl), kw))):
        pfx = string_downcase(al_sub(raw, 0, sl))
        meml = string_downcase(al_sub(raw, al_wrap((sl + 1)), n))
        al = xar_erl_env_aliases(env)
        tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
        return funs.get((tm + "/" + meml))
    else:
        low = string_downcase(raw)
        cm = xar_erl_env_curmod(env)
        hit_cm = (None if (cm is None) else funs.get((cm + "/" + low)))
        if (not (hit_cm is None)):
            return hit_cm
        else:
            uq = xar_erl_env_unqual(env)
            tm = (None if (uq is None) else uq.get(low))
            hit_uq = (None if (tm is None) else funs.get((tm + "/" + low)))
            if (not (hit_uq is None)):
                return hit_uq
            else:
                return funs.get(low)

# Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`.
def xar_erl_lookup_var_def(raw, env):
    vars = xar_erl_env_vars(env)
    low = string_downcase(raw)
    cm = xar_erl_env_curmod(env)
    hit_cm = (None if (cm is None) else vars.get((cm + "/" + low)))
    if (not (hit_cm is None)):
        return hit_cm
    else:
        return vars.get(low)

# Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result)
def xar_erl_adt_tag(vmem, kw):
    return xar_erl_atom_ident(vmem, kw)

# Resolve struct record name atom
def xar_erl_struct_rec_name(raw, env, stbl):
    kw = xar_erl_env_kw(env)
    key = xar_stbl_resolve_key(raw, env, stbl)
    if (key is None):
        return xar_erl_atom_ident(raw, kw)
    else:
        sl = xar_last_slash_loop(key, 0, al_len(key), -1)
        if ((sl > 0) and (al_wrap((sl + 1)) < al_len(key))):
            tm = al_sub(key, 0, sl)
            mem = al_sub(key, al_wrap((sl + 1)), al_len(key))
            return xar_erl_flat_fn_name(mem, tm, kw, stbl)
        else:
            return xar_erl_atom_ident(key, kw)

# Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails.
def xar_erl_quote_list(xs, kw, acc):
    if (xs is None):
        return ("[" + string_join(reverse(acc), ", ") + "]")
    elif (pairp(xs) and (not (symbolp(head(xs)) and al_eq(head(xs), sym("__xa_vec_lit"))))):
        return xar_erl_quote_list(tail(xs), kw, cons(xar_erl_render_quote(head(xs), kw), acc))
    else:
        tail_s = xar_erl_render_quote(xs, kw)
        return ("[" + string_join(reverse(acc), ", ") + " | " + tail_s + "]")

# Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists).
def xar_erl_render_quote(q, kw):
    if (q is None):
        return "nil"
    elif al_eq(q, True):
        return "true"
    elif numberp(q):
        return str(q)
    elif f64p(q):
        return xar_erl_f64_lit(q)
    elif stringp(q):
        return xar_erl_escape_str(q)
    elif symbolp(q):
        return xar_erl_atom_lit(str(q), kw)
    elif vecp(q):
        return ("{al_vec, " + xar_erl_quote_list(xar_vec_to_list(q), kw, None) + "}")
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            return ("{al_vec, " + xar_erl_quote_list(tail(q), kw, None) + "}")
        else:
            return xar_erl_quote_list(q, kw, None)
    else:
        return xar_erl_escape_str(format_sexp(q))

# Quasiquote renderer: handles (unquote x) and (unquote-splicing xs)
def xar_erl_qq_list_has_splice_p(xs):
    if (not pairp(xs)):
        return None
    elif (pairp(head(xs)) and symbolp(head(head(xs))) and al_eq(head(head(xs)), sym("unquote-splicing"))):
        return True
    else:
        return xar_erl_qq_list_has_splice_p(tail(xs))

# Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression.
def xar_erl_qq_plain_list(xs, env, stbl, acc):
    if (xs is None):
        return (("[" + string_join(reverse(acc), ", ") + "]"), xar_erl_env_used(env))
    elif pairp(xs):
        s, u1 = xar_erl_render_qq(head(xs), env, stbl)
        return xar_erl_qq_plain_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    else:
        ts, u1 = xar_erl_render_qq(xs, env, stbl)
        return (("[" + string_join(reverse(acc), ", ") + " | " + ts + "]"), u1)

# Render a quasiquoted list containing `unquote-splicing` by concatenating singleton lists and spliced subexpressions with `++`.
def xar_erl_qq_splice_parts(xs, env, stbl, acc):
    if (xs is None):
        return (("(" + string_join(reverse(acc), " ++ ") + ")"), xar_erl_env_used(env))
    elif pairp(xs):
        it = head(xs)
        if (pairp(it) and symbolp(head(it)) and al_eq(head(it), sym("unquote-splicing")) and pairp(tail(it))):
            s, u1 = xar_erl_expr(head(tail(it)), env, stbl, None, 0)
            return xar_erl_qq_splice_parts(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
        else:
            s, u1 = xar_erl_render_qq(it, env, stbl)
            return xar_erl_qq_splice_parts(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(("[" + s + "]"), acc))
    else:
        ts, u1 = xar_erl_render_qq(xs, env, stbl)
        return (("(" + string_join(reverse(cons(ts, acc)), " ++ ") + ")"), u1)

# Render a quasiquoted template into Erlang expressions, evaluating unquoted forms directly and splicing with `++`.
def xar_erl_render_qq(q, env, stbl):
    kw = xar_erl_env_kw(env)
    u = xar_erl_env_used(env)
    if (q is None):
        return ("nil", u)
    elif al_eq(q, True):
        return ("true", u)
    elif numberp(q):
        return (str(q), u)
    elif f64p(q):
        return (xar_erl_f64_lit(q), u)
    elif stringp(q):
        return (xar_erl_escape_str(q), u)
    elif symbolp(q):
        return (xar_erl_atom_lit(str(q), kw), u)
    elif pairp(q):
        if (symbolp(head(q)) and al_eq(head(q), sym("unquote")) and pairp(tail(q))):
            return xar_erl_expr(head(tail(q)), env, stbl, None, 0)
        elif (symbolp(head(q)) and al_eq(head(q), sym("unquote-splicing")) and pairp(tail(q))):
            return xar_erl_expr(head(tail(q)), env, stbl, None, 0)
        elif (symbolp(head(q)) and al_eq(head(q), sym("__xa_vec_lit"))):
            ls, u1 = xar_erl_qq_plain_list(tail(q), env, stbl, None)
            return (("al_vec(" + ls + ")"), u1)
        elif al_truthy(xar_erl_qq_list_has_splice_p(q)):
            return xar_erl_qq_splice_parts(q, env, stbl, None)
        else:
            return xar_erl_qq_plain_list(q, env, stbl, None)
    else:
        return (xar_erl_escape_str(format_sexp(q)), u)

# Return the set of Alien comparison and type-predicate heads guaranteed to evaluate to Erlang `true`/`false`.
def xar_erl_bool_heads():
    return xar_list_to_set(["<", "<=", ">", ">=", "=", "fx<", "fx<=", "fx>", "fx>=", "fx=", "f64<", "f64>", "f64<=", "f64>=", "f64=", "eq", "equal", "null", "not", "pairp", "symbolp", "numberp", "stringp", "vecp", "f64p", "mapp", "pidp", "has", "map-has", "futurep", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"])

# Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted.
def xar_erl_static_bool_p(expr, env):
    if al_eq(expr, True):
        return True
    elif (not pairp(expr)):
        return None
    elif (not symbolp(head(expr))):
        return None
    else:
        hn = str(head(expr))
        if (not (xar_erl_env_rmap(env).get(hn) is None)):
            return None
        elif al_truthy(xar_str_eq2(hn, "and", "or")):
            return (xar_erl_all_static_bool_p(tail(expr), env) if al_truthy(xar_proper_list_p(tail(expr))) else None)
        else:
            return al_bool((hn in xar_erl_bool_heads()))

# Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices.
def xar_erl_all_static_bool_p(xs, env):
    if (xs is None):
        return True
    elif al_truthy(xar_erl_static_bool_p(head(xs), env)):
        return xar_erl_all_static_bool_p(tail(xs), env)
    else:
        return None

# Return the set of Alien operators and predicates that translate to legal Erlang `when` guard expressions.
def xar_erl_guard_ops():
    return xar_list_to_set(["<", "<=", ">", ">=", "=", "fx<", "fx<=", "fx>", "fx>=", "fx=", "f64<", "f64>", "f64<=", "f64>=", "f64=", "eq", "equal", "+", "-", "*", "f64+", "f64-", "f64*", "not", "and", "or", "null", "numberp", "f64p", "pairp", "symbolp", "mapp", "pidp", "vecp", "stringp"])

# Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe.
def xar_erl_guard_args_safe_p(xs, env):
    if (xs is None):
        return True
    elif pairp(xs):
        return (xar_erl_guard_args_safe_p(tail(xs), env) if al_truthy(xar_erl_guard_safe_p(head(xs), env)) else None)
    else:
        return None

# Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without violating BEAM guard restrictions.
def xar_erl_guard_safe_p(expr, env):
    if ((expr is None) or al_eq(expr, True) or numberp(expr) or f64p(expr) or stringp(expr)):
        return True
    elif symbolp(expr):
        return al_bool((not (xar_erl_env_rmap(env).get(str(expr)) is None)))
    elif (pairp(expr) and symbolp(head(expr))):
        hn = str(head(expr))
        args = tail(expr)
        if al_equal(hn, "quote"):
            return True
        elif (not (xar_erl_env_rmap(env).get(hn) is None)):
            return None
        elif (al_equal(hn, "null") or al_equal(hn, "pairp") or al_equal(hn, "vecp")):
            return ((xar_erl_guard_safe_p(head(args), env) if al_truthy(xar_atom_expr_p(head(args))) else None) if al_num_eq(xar_proper_list_len(args), 1) else None)
        elif ((hn in xar_erl_guard_ops()) and al_truthy(xar_proper_list_p(args))):
            return xar_erl_guard_args_safe_p(args, env)
        else:
            return None
    else:
        return None

# Render a boolean condition expression (always evaluates to true/false)
def xar_erl_cond_list(xs, env, stbl, acc):
    if (xs is None):
        return (reverse(acc), xar_erl_env_used(env))
    else:
        s, u1 = xar_erl_cond(head(xs), env, stbl)
        return xar_erl_cond_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))

# Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`.
def xar_erl_cond(expr, env, stbl):
    hn = (str(head(expr)) if (pairp(expr) and symbolp(head(expr))) else "")
    local = al_bool((not (xar_erl_env_rmap(env).get(hn) is None)))
    args = (tail(expr) if pairp(expr) else None)
    n = xar_proper_list_len(args)
    if ((not al_truthy(local)) and al_equal(hn, "not") and al_num_eq(n, 1)):
        s, u1 = xar_erl_cond(head(args), env, stbl)
        return (("(not " + s + ")"), u1)
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and (n >= 2)):
        parts, u1 = xar_erl_cond_list(args, env, stbl, None)
        op = (" andalso " if al_equal(hn, "and") else " orelse ")
        return (("(" + string_join(parts, op) + ")"), u1)
    else:
        s, u1 = xar_erl_expr(expr, env, stbl, None, 0)
        if al_truthy(xar_erl_static_bool_p(expr, env)):
            return (s, u1)
        else:
            return (("al_truthy(" + s + ")"), u1)

# Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context.
def xar_erl_guard_expr_list(xs, env, stbl, acc):
    if (xs is None):
        return (reverse(acc), xar_erl_env_used(env))
    else:
        s, u1 = xar_erl_guard_expr(head(xs), env, stbl)
        return xar_erl_guard_expr_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))

# Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
# using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
def xar_erl_guard_expr(expr, env, stbl):
    hn = (str(head(expr)) if (pairp(expr) and symbolp(head(expr))) else "")
    local = al_bool((not (xar_erl_env_rmap(env).get(hn) is None)))
    args = (tail(expr) if pairp(expr) else None)
    n = xar_proper_list_len(args)
    if ((not al_truthy(local)) and al_equal(hn, "not") and al_num_eq(n, 1)):
        s, u1 = xar_erl_guard_expr(head(args), env, stbl)
        return (("(not " + s + ")"), u1)
    elif ((not al_truthy(local)) and al_equal(hn, "and") and al_num_eq(n, 0)):
        return ("true", xar_erl_env_used(env))
    elif ((not al_truthy(local)) and al_equal(hn, "or") and al_num_eq(n, 0)):
        return ("false", xar_erl_env_used(env))
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and al_num_eq(n, 1)):
        return xar_erl_guard_expr(head(args), env, stbl)
    elif ((not al_truthy(local)) and al_truthy(xar_str_eq2(hn, "and", "or")) and (n >= 2)):
        parts, u1 = xar_erl_guard_expr_list(args, env, stbl, None)
        op = (" andalso " if al_equal(hn, "and") else " orelse ")
        return (("(" + string_join(parts, op) + ")"), u1)
    else:
        s, u1 = xar_erl_expr(expr, env, stbl, None, 0)
        if al_truthy(xar_erl_static_bool_p(expr, env)):
            return (s, u1)
        else:
            return (("((" + s + " =/= nil) andalso (" + s + " =/= false))"), u1)

# Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses.
def xar_erl_pat_expand_list(pats, acc):
    if (pats is None):
        return [reverse(acc)]
    else:
        alts = xar_erl_expand_or_pat(head(pats))
        return xar_erl_pat_expand_list_alts(alts, tail(pats), acc, None)

# Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments.
def xar_erl_pat_expand_list_alts(alts, rem, acc, out):
    if (alts is None):
        return out
    else:
        sub = xar_erl_pat_expand_list(rem, cons(head(alts), acc))
        return xar_erl_pat_expand_list_alts(tail(alts), rem, acc, xar_append_fast(out, sub))

# Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns.
def xar_erl_expand_or_list(xs, acc):
    if (xs is None):
        return acc
    else:
        return xar_erl_expand_or_list(tail(xs), xar_append_fast(acc, xar_erl_expand_or_pat(head(xs))))

# Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts.
def xar_erl_expand_or_pat(pat):
    if (not pairp(pat)):
        return [pat]
    elif (symbolp(head(pat)) and (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
        return [pat]
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("or")) and al_truthy(xar_proper_list_p(tail(pat)))):
        if (tail(pat) is None):
            return [sym("_")]
        else:
            return xar_erl_expand_or_list(tail(pat), None)
    elif (symbolp(head(pat)) and al_truthy(xar_proper_list_p(tail(pat)))):
        arg_lists = xar_erl_pat_expand_list(tail(pat), None)
        return xar_erl_prepend_head(head(pat), arg_lists, None)
    else:
        return [pat]

# Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion.
def xar_erl_prepend_head(hd, arg_lists, acc):
    if (arg_lists is None):
        return reverse(acc)
    else:
        return xar_erl_prepend_head(hd, tail(arg_lists), cons(cons(hd, head(arg_lists)), acc))

# Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks.
def xar_erl_pat_list(pats, env, stbl, is_adt, pvars, acc):
    if (pats is None):
        return (reverse(acc), env, pvars)
    else:
        ps, env1, pv1 = xar_erl_render_pat(head(pats), env, stbl, is_adt, pvars)
        return xar_erl_pat_list(tail(pats), env1, stbl, is_adt, pv1, cons(ps, acc))

# Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots.
def xar_erl_pat_struct_fields(fields, args, env, stbl, is_adt, pvars, kw, acc):
    if ((fields is None) or (args is None)):
        return (reverse(acc), env, pvars)
    else:
        fname = xar_erl_atom_ident(str(head(fields)), kw)
        apat = head(args)
        if (symbolp(apat) and al_equal(str(apat), "_")):
            return xar_erl_pat_struct_fields(tail(fields), tail(args), env, stbl, is_adt, pvars, kw, acc)
        else:
            ps, env1, pv1 = xar_erl_render_pat(apat, env, stbl, is_adt, pvars)
            return xar_erl_pat_struct_fields(tail(fields), tail(args), env1, stbl, is_adt, pv1, kw, cons((fname + " = " + ps), acc))

# Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax.
def xar_erl_render_pat(pat, env, stbl, is_adt, pvars):
    kw = xar_erl_env_kw(env)
    if (pat is None):
        return ("nil", env, pvars)
    elif al_eq(pat, True):
        return (("_" if al_truthy(is_adt) else "true"), env, pvars)
    elif numberp(pat):
        return (str(pat), env, pvars)
    elif f64p(pat):
        return (xar_erl_f64_lit(pat), env, pvars)
    elif stringp(pat):
        return (xar_erl_escape_str(pat), env, pvars)
    elif symbolp(pat):
        nm = str(pat)
        if al_equal(nm, "_"):
            return ("_", env, pvars)
        elif al_equal(nm, "nil"):
            return ("nil", env, pvars)
        elif al_equal(nm, "t"):
            return (("_" if al_truthy(is_adt) else "true"), env, pvars)
        elif al_truthy(xar_adt_zero_field_in_p(pat, env, stbl)):
            _ak, _bk, vmem, _tm = xar_resolve_adt_var(nm, env, stbl)
            return (("{" + xar_erl_adt_tag(vmem, kw) + "}"), env, pvars)
        elif (not (pvars.get(nm) is None)):
            return (pvars.get(nm), env, pvars)
        else:
            vnm, env1 = xar_erl_alloc_var(pat, env)
            return (vnm, env1, map_put(pvars, nm, vnm))
    elif (not pairp(pat)):
        return ("_", env, pvars)
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("quote"))):
        return (xar_erl_render_quote((head(tail(pat)) if pairp(tail(pat)) else None), kw), env, pvars)
    elif (symbolp(head(pat)) and al_eq(head(pat), sym("__xa_vec_lit"))):
        els, env1, pv1 = xar_erl_pat_list(tail(pat), env, stbl, is_adt, pvars, None)
        return (("{al_vec, [" + string_join(els, ", ") + "]}"), env1, pv1)
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if (al_equal(hn, "cons") and al_num_eq(xar_proper_list_len(args), 2)):
            hs, env1, pv1 = xar_erl_render_pat(head(args), env, stbl, is_adt, pvars)
            ts, env2, pv2 = xar_erl_render_pat(head(tail(args)), env1, stbl, is_adt, pv1)
            return (("[" + hs + " | " + ts + "]"), env2, pv2)
        elif al_equal(hn, "list"):
            els, env1, pv1 = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None)
            return (("[" + string_join(els, ", ") + "]"), env1, pv1)
        elif al_equal(hn, "vec"):
            els, env1, pv1 = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None)
            return (("{al_vec, [" + string_join(els, ", ") + "]}"), env1, pv1)
        elif al_truthy(xar_adt_ctor_head_p(hn, env, stbl)):
            _ak, _bk, vmem, _tm = xar_resolve_adt_var(hn, env, stbl)
            els, env1, pv1 = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None)
            tag = xar_erl_adt_tag(vmem, kw)
            if (els is None):
                return (("{" + tag + "}"), env1, pv1)
            else:
                return (("{" + tag + ", " + string_join(els, ", ") + "}"), env1, pv1)
        elif al_truthy(xar_stbl_has_in_p(hn, env, stbl)):
            rname = xar_erl_struct_rec_name(hn, env, stbl)
            fields = xar_stbl_get_fields_in(hn, env, stbl)
            fls, env1, pv1 = xar_erl_pat_struct_fields(fields, args, env, stbl, is_adt, pvars, kw, None)
            return (("#" + rname + "{" + string_join(fls, ", ") + "}"), env1, pv1)
        else:
            return ("_", env, pvars)
    else:
        return ("_", env, pvars)

# Render a list of argument expressions into Erlang expression strings while threading the used-variable set.
def xar_erl_expr_list(xs, env, stbl, acc):
    if (xs is None):
        return (reverse(acc), xar_erl_env_used(env))
    elif pairp(xs):
        s, u1 = xar_erl_expr(head(xs), env, stbl, None, 0)
        return xar_erl_expr_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    else:
        s, u1 = xar_erl_expr(xs, env, stbl, None, 0)
        return (reverse(cons(s, acc)), u1)

# Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence.
def xar_erl_fold_bin(op, vals, acc):
    if (vals is None):
        return acc
    else:
        return xar_erl_fold_bin(op, tail(vals), ("(" + acc + " " + op + " " + head(vals) + ")"))

# Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons.
def xar_erl_fold_cmp(op, vals, acc):
    if ((vals is None) or (tail(vals) is None)):
        if (acc is None):
            return "true"
        elif (tail(acc) is None):
            return head(acc)
        else:
            return ("(" + string_join(reverse(acc), " andalso ") + ")")
    else:
        return xar_erl_fold_cmp(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc))

# Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`).
def xar_erl_infix_op(hn):
    if (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+")):
        return "+"
    elif (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
        return "-"
    elif (al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
        return "*"
    elif al_equal(hn, "f64/"):
        return "/"
    elif al_equal(hn, "fxand"):
        return "band"
    elif al_equal(hn, "fxor"):
        return "bor"
    elif al_equal(hn, "fxxor"):
        return "bxor"
    elif al_equal(hn, "fxshl"):
        return "bsl"
    elif al_equal(hn, "fxshr"):
        return "bsr"
    else:
        return None

# Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`).
def xar_erl_cmp_op(hn):
    if (al_equal(hn, "<") or al_equal(hn, "fx<") or al_equal(hn, "f64<")):
        return "<"
    elif (al_equal(hn, "<=") or al_equal(hn, "fx<=") or al_equal(hn, "f64<=")):
        return "=<"
    elif (al_equal(hn, ">") or al_equal(hn, "fx>") or al_equal(hn, "f64>")):
        return ">"
    elif (al_equal(hn, ">=") or al_equal(hn, "fx>=") or al_equal(hn, "f64>=")):
        return ">="
    elif (al_equal(hn, "=") or al_equal(hn, "f64=")):
        return "=="
    elif (al_equal(hn, "fx=") or al_equal(hn, "eq") or al_equal(hn, "equal")):
        return "=:="
    else:
        return None

# Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end.
def xar_erl_render_seq_items(exprs, env, stbl, lvl, acc):
    if (exprs is None):
        return (reverse(acc), xar_erl_env_used(env))
    else:
        is_last = al_bool((tail(exprs) is None))
        s, u1 = xar_erl_expr(head(exprs), env, stbl, is_last, lvl)
        return xar_erl_render_seq_items(tail(exprs), xar_erl_env_with_used(env, u1), stbl, lvl, cons(s, acc))

# Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed.
def xar_erl_render_body(exprs, env, stbl, in_seq, lvl):
    pad = xar_indent(lvl)
    if (exprs is None):
        return ("nil", xar_erl_env_used(env))
    elif (tail(exprs) is None):
        return xar_erl_expr(head(exprs), env, stbl, in_seq, lvl)
    else:
        items, u1 = xar_erl_render_seq_items(exprs, env, stbl, (lvl if al_truthy(in_seq) else al_wrap((lvl + 1))), None)
        sep = (",\n" + xar_indent((lvl if al_truthy(in_seq) else al_wrap((lvl + 1)))))
        if al_truthy(in_seq):
            return (string_join(items, sep), u1)
        else:
            return (("begin\n" + xar_indent(al_wrap((lvl + 1))) + string_join(items, sep) + "\n" + pad + "end"), u1)

# let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars)
def xar_erl_let_prep(bnds, outer_env, bind_env, stbl, lvl, acc):
    if (bnds is None):
        return (reverse(acc), bind_env)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        rstr, u1 = xar_erl_expr(rhs, xar_erl_env_with_used(outer_env, xar_erl_env_used(bind_env)), stbl, None, lvl)
        benv1 = xar_erl_env_with_used(bind_env, u1)
        sym_2, _ht, _ty = xar_split_let_lhs(lhs)
        nm, benv2 = xar_erl_alloc_var(sym_2, benv1)
        return xar_erl_let_prep(tail(bnds), outer_env, benv2, stbl, lvl, cons((nm + " = " + rstr), acc))

# Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables.
def xar_erl_render_let(bnds, body, is_par, env, stbl, in_seq, lvl):
    if ((bnds is None) or (not al_truthy(xar_proper_list_p(bnds)))):
        return xar_erl_render_body(body, env, stbl, in_seq, lvl)
    else:
        ilvl = (lvl if al_truthy(in_seq) else al_wrap((lvl + 1)))
        assigns, env2 = xar_erl_let_prep(bnds, env, env, stbl, ilvl, None)
        bstr, u2 = xar_erl_render_body(body, env2, stbl, True, ilvl)
        pad = xar_indent(ilvl)
        sep = (",\n" + pad)
        cmt = (("% par-let\n" + pad) if al_truthy(is_par) else "")
        seq = (cmt + string_join(assigns, sep) + sep + bstr)
        if al_truthy(in_seq):
            return (seq, u2)
        else:
            return (("begin\n" + pad + seq + "\n" + xar_indent(lvl) + "end"), u2)

# let* (sequential bindings)
def xar_erl_letstar_loop(bnds, env, stbl, lvl, acc):
    if (bnds is None):
        return (reverse(acc), env)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        rstr, u1 = xar_erl_expr(rhs, env, stbl, None, lvl)
        env1 = xar_erl_env_with_used(env, u1)
        sym_2, _ht, _ty = xar_split_let_lhs(lhs)
        nm, env2 = xar_erl_alloc_var(sym_2, env1)
        return xar_erl_letstar_loop(tail(bnds), env2, stbl, lvl, cons((nm + " = " + rstr), acc))

# Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence.
def xar_erl_render_letstar(bnds, body, env, stbl, in_seq, lvl):
    if ((bnds is None) or (not al_truthy(xar_proper_list_p(bnds)))):
        return xar_erl_render_body(body, env, stbl, in_seq, lvl)
    else:
        ilvl = (lvl if al_truthy(in_seq) else al_wrap((lvl + 1)))
        assigns, env2 = xar_erl_letstar_loop(bnds, env, stbl, ilvl, None)
        bstr, u2 = xar_erl_render_body(body, env2, stbl, True, ilvl)
        pad = xar_indent(ilvl)
        sep = (",\n" + pad)
        seq = (string_join(assigns, sep) + sep + bstr)
        if al_truthy(in_seq):
            return (seq, u2)
        else:
            return (("begin\n" + pad + seq + "\n" + xar_indent(lvl) + "end"), u2)

# bind / mv-let (multiple values via {values, A, B, ...})
def xar_erl_bind_vars_loop(vars, env, acc):
    if (vars is None):
        return (reverse(acc), env)
    else:
        sym_2, _ht, _ty = xar_split_let_lhs(head(vars))
        nm, env1 = xar_erl_alloc_var(sym_2, env)
        return xar_erl_bind_vars_loop(tail(vars), env1, cons(nm, acc))

# Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples.
def xar_erl_render_mvlet(vars, prod, body, env, stbl, in_seq, lvl):
    ilvl = (lvl if al_truthy(in_seq) else al_wrap((lvl + 1)))
    pstr, u1 = xar_erl_expr(prod, env, stbl, None, ilvl)
    env1 = xar_erl_env_with_used(env, u1)
    if ((vars is None) or (not al_truthy(xar_proper_list_p(vars)))):
        bstr, u2 = xar_erl_render_body(body, env1, stbl, True, ilvl)
        pad = xar_indent(ilvl)
        seq = ("_ = " + pstr + ",\n" + pad + bstr)
        if al_truthy(in_seq):
            return (seq, u2)
        else:
            return (("begin\n" + pad + seq + "\n" + xar_indent(lvl) + "end"), u2)
    else:
        vnames, env2 = xar_erl_bind_vars_loop(vars, env1, None)
        bstr, u2 = xar_erl_render_body(body, env2, stbl, True, ilvl)
        pad = xar_indent(ilvl)
        lhs = (head(vnames) if (tail(vnames) is None) else ("{values, " + string_join(vnames, ", ") + "}"))
        seq = (lhs + " = " + pstr + ",\n" + pad + bstr)
        if al_truthy(in_seq):
            return (seq, u2)
        else:
            return (("begin\n" + pad + seq + "\n" + xar_indent(lvl) + "end"), u2)

# if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!)
def xar_erl_fmt_branch(cpad, head_2, bstr, blvl):
    if al_truthy(xar_str_contains_p(bstr, "\n")):
        return (cpad + head_2 + " ->\n" + xar_indent(blvl) + bstr)
    else:
        return (cpad + head_2 + " -> " + bstr)

# Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position.
def xar_erl_render_if(tst, thn, els, env, stbl, lvl):
    cstr, u1 = xar_erl_cond(tst, env, stbl)
    env1 = xar_erl_env_with_used(env, u1)
    clvl = al_wrap((lvl + 1))
    blvl = al_wrap((lvl + 2))
    pad = xar_indent(lvl)
    cpad = xar_indent(al_wrap((lvl + 1)))
    tstr, u2 = xar_erl_expr(thn, env1, stbl, True, blvl)
    estr, u3 = xar_erl_expr(els, xar_erl_env_with_used(env1, u2), stbl, True, blvl)
    return (("case " + cstr + " of\n" + xar_erl_fmt_branch(cpad, "true", tstr, blvl) + ";\n" + xar_erl_fmt_branch(cpad, "false", estr, blvl) + "\n" + pad + "end"), u3)

# Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults.
def xar_erl_render_cond_loop(clauses, env, stbl, lvl):
    if (clauses is None):
        return ("nil", xar_erl_env_used(env))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_erl_render_cond_loop(rem, env, stbl, lvl)
        else:
            test = head(cl)
            body = tail(cl)
            if (al_eq(test, True) or al_eq(test, sym("else")) or (pairp(test) and al_eq(head(test), sym("quote")) and al_eq(head(tail(test)), True))):
                if (body is None):
                    return ("true", xar_erl_env_used(env))
                else:
                    return xar_erl_render_body(body, env, stbl, True, lvl)
            elif (body is None):
                ts, u1 = xar_erl_expr(test, env, stbl, None, 0)
                vnm, env1 = xar_erl_fresh_tmp("AlCond", xar_erl_env_with_used(env, u1))
                rest_s, u2 = xar_erl_render_cond_loop(rem, env1, stbl, al_wrap((lvl + 1)))
                pad = xar_indent(lvl)
                cpad = xar_indent(al_wrap((lvl + 1)))
                return (("case " + ts + " of\n" + cpad + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + ";\n" + cpad + "_ -> " + rest_s + "\n" + pad + "end"), u2)
            else:
                cstr, u1 = xar_erl_cond(test, env, stbl)
                env1 = xar_erl_env_with_used(env, u1)
                clvl = al_wrap((lvl + 1))
                pad = xar_indent(lvl)
                cpad = xar_indent(al_wrap((lvl + 1)))
                bstr, u2 = xar_erl_render_body(body, env1, stbl, True, clvl)
                rest_s, u3 = xar_erl_render_cond_loop(rem, xar_erl_env_with_used(env1, u2), stbl, clvl)
                return (("case " + cstr + " of\n" + cpad + "true -> " + bstr + ";\n" + cpad + "false -> " + rest_s + "\n" + pad + "end"), u3)

# and / or in value position (preserves Alien deciding-operand semantics)
def xar_erl_render_andor(hn, args, env, stbl, lvl):
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        return (("true" if al_equal(hn, "and") else "nil"), xar_erl_env_used(env))
    elif al_num_eq(n, 1):
        return xar_erl_expr(head(args), env, stbl, None, lvl)
    elif al_truthy(xar_erl_all_static_bool_p(args, env)):
        parts, u1 = xar_erl_expr_list(args, env, stbl, None)
        op = (" andalso " if al_equal(hn, "and") else " orelse ")
        return (("(" + string_join(parts, op) + ")"), u1)
    elif al_equal(hn, "and"):
        cstr, u1 = xar_erl_cond(head(args), env, stbl)
        rstr, u2 = xar_erl_render_andor(hn, tail(args), xar_erl_env_with_used(env, u1), stbl, lvl)
        return (("case " + cstr + " of true -> " + rstr + "; false -> nil end"), u2)
    else:
        fstr, u1 = xar_erl_expr(head(args), env, stbl, None, lvl)
        vnm, env1 = xar_erl_fresh_tmp("AlOr", xar_erl_env_with_used(env, u1))
        rstr, u2 = xar_erl_render_andor(hn, tail(args), env1, stbl, lvl)
        return (("case " + fstr + " of " + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + "; _ -> " + rstr + " end"), u2)

# case (Alien multi-key equality dispatch)
def xar_erl_case_guard_list(vnm, keys, kw, acc):
    if (keys is None):
        return string_join(reverse(acc), "; ")
    else:
        return xar_erl_case_guard_list(vnm, tail(keys), kw, cons((vnm + " =:= " + xar_erl_render_quote(head(keys), kw)), acc))

# Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults.
def xar_erl_render_case_clauses(clauses, env, stbl, lvl, has_def, acc):
    if ((clauses is None) or al_truthy(has_def)):
        cpad = xar_indent(al_wrap((lvl + 1)))
        final_acc = (acc if al_truthy(has_def) else cons((cpad + "_ -> nil"), acc))
        return (reverse(final_acc), xar_erl_env_used(env))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_erl_render_case_clauses(rem, env, stbl, lvl, has_def, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            cpad = xar_indent(al_wrap((lvl + 1)))
            kw = xar_erl_env_kw(env)
            if al_truthy(xar_case_default_p(kpat)):
                bstr, u1 = xar_erl_render_body(body, env, stbl, True, al_wrap((lvl + 1)))
                return xar_erl_render_case_clauses(None, xar_erl_env_with_used(env, u1), stbl, lvl, True, cons((cpad + "_ -> " + bstr), acc))
            elif (xar_case_keys(kpat) is None):
                return xar_erl_render_case_clauses(rem, env, stbl, lvl, None, acc)
            else:
                keys = xar_case_keys(kpat)
                if (tail(keys) is None):
                    klit = xar_erl_render_quote(head(keys), kw)
                    bstr, u1 = xar_erl_render_body(body, env, stbl, True, al_wrap((lvl + 1)))
                    return xar_erl_render_case_clauses(rem, xar_erl_env_with_used(env, u1), stbl, lvl, None, cons((cpad + klit + " -> " + bstr), acc))
                else:
                    vnm, env1 = xar_erl_fresh_tmp("AlCase", env)
                    grd = xar_erl_case_guard_list(vnm, keys, kw, None)
                    bstr, u1 = xar_erl_render_body(body, env1, stbl, True, al_wrap((lvl + 1)))
                    return xar_erl_render_case_clauses(rem, xar_erl_env_with_used(env1, u1), stbl, lvl, None, cons((cpad + vnm + " when " + grd + " -> " + bstr), acc))

# Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty.
def xar_erl_render_case(scrut, clauses, env, stbl, lvl):
    sstr, u1 = xar_erl_expr(scrut, env, stbl, None, 0)
    env1 = xar_erl_env_with_used(env, u1)
    pad = xar_indent(lvl)
    if (clauses is None):
        return (("begin _ = " + sstr + ", nil end"), u1)
    else:
        cls, u2 = xar_erl_render_case_clauses(clauses, env1, stbl, lvl, None, None)
        return (("case " + sstr + " of\n" + string_join(cls, ";\n") + "\n" + pad + "end"), u2)

# match (Alien structural/ADT pattern matching with :when guards and or-patterns)
def xar_erl_pat_is_wild_p(pat, env, stbl, is_adt):
    if al_eq(pat, sym("_")):
        return True
    elif al_eq(pat, sym("else")):
        return True
    elif (al_truthy(is_adt) and al_eq(pat, True)):
        return True
    elif symbolp(pat):
        nm = str(pat)
        return (al_bool((not al_equal(nm, "nil"))) and (al_bool((not al_equal(nm, "t"))) and al_bool((not al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))))))
    else:
        return None

# Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks.
def xar_erl_render_match_alts(alts, has_g, guard, body, rem_clauses, env, stbl, is_adt, lvl, acc):
    if (alts is None):
        return (acc, xar_erl_env_used(env))
    else:
        pat = head(alts)
        cpad = xar_indent(al_wrap((lvl + 1)))
        pstr, env1, _pv = xar_erl_render_pat(pat, env, stbl, is_adt, {})
        if (not al_truthy(has_g)):
            bstr, u2 = xar_erl_render_body(body, env1, stbl, True, al_wrap((lvl + 1)))
            return xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u2), stbl, is_adt, lvl, cons((cpad + pstr + " -> " + bstr), acc))
        elif al_truthy(xar_erl_guard_safe_p(guard, env1)):
            gstr, u2 = xar_erl_guard_expr(guard, env1, stbl)
            bstr, u3 = xar_erl_render_body(body, xar_erl_env_with_used(env1, u2), stbl, True, al_wrap((lvl + 1)))
            return xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u3), stbl, is_adt, lvl, cons((cpad + pstr + " when " + gstr + " -> " + bstr), acc))
        else:
            gstr, u2 = xar_erl_cond(guard, env1, stbl)
            env2 = xar_erl_env_with_used(env1, u2)
            bstr, u3 = xar_erl_render_body(body, env2, stbl, True, al_wrap((lvl + 2)))
            vnm, env3 = xar_erl_fresh_tmp("AlVal", xar_erl_env_with_used(env, u3))
            fstr, u4 = (("nil", xar_erl_env_used(env3)) if (rem_clauses is None) else xar_erl_render_match_on_var(vnm, rem_clauses, env3, stbl, is_adt, al_wrap((lvl + 2))))
            pbind = (vnm if al_equal(pstr, "_") else (pstr + " = " + vnm))
            bpad = xar_indent(al_wrap((lvl + 2)))
            cl_s = (cpad + pbind + " ->\n" + bpad + "case " + gstr + " of\n" + bpad + "    true -> " + bstr + ";\n" + bpad + "    false -> " + fstr + "\n" + bpad + "end")
            return xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u4), stbl, is_adt, lvl, cons(cl_s, acc))

# Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive.
def xar_erl_render_match_clauses(clauses, env, stbl, is_adt, lvl, has_wild, acc):
    if ((clauses is None) or al_truthy(has_wild)):
        cpad = xar_indent(al_wrap((lvl + 1)))
        final_acc = (acc if al_truthy(has_wild) else cons((cpad + "_ -> nil"), acc))
        return (reverse(final_acc), xar_erl_env_used(env))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_erl_render_match_clauses(rem, env, stbl, is_adt, lvl, has_wild, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            body = ([None] if (raw_body is None) else raw_body)
            alts = xar_erl_expand_or_pat(pat)
            wild_now = (xar_erl_pat_is_wild_p(pat, env, stbl, is_adt) if (not al_truthy(has_g)) else None)
            acc1, u1 = xar_erl_render_match_alts(alts, has_g, guard, body, rem, env, stbl, is_adt, lvl, acc)
            return xar_erl_render_match_clauses((None if al_truthy(wild_now) else rem), xar_erl_env_with_used(env, u1), stbl, is_adt, lvl, wild_now, acc1)

# Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false.
def xar_erl_render_match_on_var(vnm, clauses, env, stbl, is_adt, lvl):
    pad = xar_indent(lvl)
    cls, u1 = xar_erl_render_match_clauses(clauses, env, stbl, is_adt, lvl, None, None)
    return (("case " + vnm + " of\n" + string_join(cls, ";\n") + "\n" + pad + "end"), u1)

# Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards.
def xar_erl_render_match(scrut, clauses, env, stbl, lvl):
    sstr, u1 = xar_erl_expr(scrut, env, stbl, None, 0)
    env1 = xar_erl_env_with_used(env, u1)
    pad = xar_indent(lvl)
    if (clauses is None):
        return (("begin _ = " + sstr + ", nil end"), u1)
    else:
        is_adt = xar_match_adt_in_p(clauses, env1, stbl)
        cls, u2 = xar_erl_render_match_clauses(clauses, env1, stbl, is_adt, lvl, None, None)
        return (("case " + sstr + " of\n" + string_join(cls, ";\n") + "\n" + pad + "end"), u2)

# recv-match -> native Erlang `receive ... after ... end`!
def xar_erl_find_wild_clause(clauses, env, stbl, is_adt):
    if (clauses is None):
        return None
    else:
        cl = head(clauses)
        if pairp(cl):
            pat, has_g, _g, raw_body = xar_split_match_clause(cl)
            if ((not al_truthy(has_g)) and al_truthy(xar_erl_pat_is_wild_p(pat, env, stbl, is_adt))):
                if (raw_body is None):
                    return [None]
                else:
                    return raw_body
            else:
                return xar_erl_find_wild_clause(tail(clauses), env, stbl, is_adt)
        else:
            return xar_erl_find_wild_clause(tail(clauses), env, stbl, is_adt)

# Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions.
def xar_erl_render_recv_alts(alts, has_g, guard, body, wild_body, env, stbl, is_adt, lvl, acc):
    if (alts is None):
        return (acc, xar_erl_env_used(env))
    else:
        pat = head(alts)
        cpad = xar_indent(al_wrap((lvl + 1)))
        pstr, env1, _pv = xar_erl_render_pat(pat, env, stbl, is_adt, {})
        if (not al_truthy(has_g)):
            bstr, u2 = xar_erl_render_body(body, env1, stbl, True, al_wrap((lvl + 1)))
            return xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u2), stbl, is_adt, lvl, cons((cpad + pstr + " -> " + bstr), acc))
        elif al_truthy(xar_erl_guard_safe_p(guard, env1)):
            gstr, u2 = xar_erl_guard_expr(guard, env1, stbl)
            bstr, u3 = xar_erl_render_body(body, xar_erl_env_with_used(env1, u2), stbl, True, al_wrap((lvl + 1)))
            return xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u3), stbl, is_adt, lvl, cons((cpad + pstr + " when " + gstr + " -> " + bstr), acc))
        else:
            gstr, u2 = xar_erl_cond(guard, env1, stbl)
            env2 = xar_erl_env_with_used(env1, u2)
            bstr, u3 = xar_erl_render_body(body, env2, stbl, True, al_wrap((lvl + 2)))
            fstr, u4 = (xar_erl_render_body(wild_body, xar_erl_env_with_used(env, u3), stbl, True, al_wrap((lvl + 2))) if (not (wild_body is None)) else ("error(invalid_message)", u3))
            bpad = xar_indent(al_wrap((lvl + 2)))
            cl_s = (cpad + pstr + " ->\n" + bpad + "case " + gstr + " of\n" + bpad + "    true -> " + bstr + ";\n" + bpad + "    false -> " + fstr + "\n" + bpad + "end")
            return xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u4), stbl, is_adt, lvl, cons(cl_s, acc))

# Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms.
def xar_erl_render_recv_clauses(clauses, wild_body, env, stbl, is_adt, lvl, acc):
    if (clauses is None):
        return (reverse(acc), xar_erl_env_used(env))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_erl_render_recv_clauses(rem, wild_body, env, stbl, is_adt, lvl, acc)
        else:
            pat, has_g, guard, raw_body = xar_split_match_clause(cl)
            body = ([None] if (raw_body is None) else raw_body)
            alts = xar_erl_expand_or_pat(pat)
            acc1, u1 = xar_erl_render_recv_alts(alts, has_g, guard, body, wild_body, env, stbl, is_adt, lvl, acc)
            return xar_erl_render_recv_clauses(rem, wild_body, xar_erl_env_with_used(env, u1), stbl, is_adt, lvl, acc1)

# Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block.
def xar_erl_render_recv_match(args, env, stbl, lvl):
    pcls, has_after, to_e, abody = xar_split_recv_clauses(args, None)
    if ((pcls is None) and (not al_truthy(has_after))):
        return ("nil", xar_erl_env_used(env))
    else:
        is_adt = xar_match_adt_in_p(pcls, env, stbl)
        wild_body = xar_erl_find_wild_clause(pcls, env, stbl, is_adt)
        pad = xar_indent(lvl)
        cpad = xar_indent(al_wrap((lvl + 1)))
        cls, u1 = xar_erl_render_recv_clauses(pcls, wild_body, env, stbl, is_adt, lvl, None)
        env1 = xar_erl_env_with_used(env, u1)
        pstr = ("" if (cls is None) else ("\n" + string_join(cls, ";\n")))
        if (not al_truthy(has_after)):
            return (("receive" + pstr + "\n" + pad + "end"), u1)
        else:
            tstr, u2 = xar_erl_expr(to_e, env1, stbl, None, 0)
            astr, u3 = xar_erl_render_body(abody, xar_erl_env_with_used(env1, u2), stbl, True, al_wrap((lvl + 1)))
            return (("receive" + pstr + "\n" + pad + "after " + tstr + " ->\n" + cpad + astr + "\n" + pad + "end"), u3)

# Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal.
def xar_erl_map_pairs(vals: XarStrList, acc: XarStrList) -> XarStrList:
    if (vals is None):
        return reverse(acc)
    else:
        k = head(vals)
        v = al_list_head_or(tail(vals), "nil")
        rem = (tail(tail(vals)) if pairp(tail(vals)) else None)
        return xar_erl_map_pairs(rem, cons((k + " => " + v), acc))

# Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly.
def xar_erl_render_spawn(args, env, stbl):
    n = xar_proper_list_len(args)
    if al_num_eq(n, 0):
        return ("spawn(fun() -> nil end)", xar_erl_env_used(env))
    elif al_num_eq(n, 1):
        fn_e = head(args)
        if (symbolp(fn_e) and (xar_erl_env_rmap(env).get(str(fn_e)) is None)):
            return (("spawn(fun() -> " + xar_erl_resolve_call_target(str(fn_e), env, stbl) + "() end)"), xar_erl_env_used(env))
        else:
            fs, u1 = xar_erl_expr(fn_e, env, stbl, None, 0)
            return (("spawn(fun() -> (" + fs + ")() end)"), u1)
    else:
        fn_e = head(args)
        alst = head(tail(args))
        if (pairp(alst) and symbolp(head(alst)) and al_eq(head(alst), sym("list")) and al_truthy(xar_proper_list_p(tail(alst)))):
            avals, u1 = xar_erl_expr_list(tail(alst), env, stbl, None)
            if (symbolp(fn_e) and (xar_erl_env_rmap(env).get(str(fn_e)) is None)):
                return (("spawn(fun() -> " + xar_erl_resolve_call_target(str(fn_e), env, stbl) + "(" + string_join(avals, ", ") + ") end)"), u1)
            else:
                fs, u2 = xar_erl_expr(fn_e, xar_erl_env_with_used(env, u1), stbl, None, 0)
                return (("spawn(fun() -> (" + fs + ")(" + string_join(avals, ", ") + ") end)"), u2)
        else:
            fs, u1 = xar_erl_expr(fn_e, env, stbl, None, 0)
            as_, u2 = xar_erl_expr(alst, xar_erl_env_with_used(env, u1), stbl, None, 0)
            return (("spawn(fun() -> al_apply(" + fs + ", " + as_ + ") end)"), u2)

# Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars.
def xar_erl_expr(expr, env, stbl, in_seq, lvl):
    kw = xar_erl_env_kw(env)
    u = xar_erl_env_used(env)
    if (expr is None):
        return ("nil", u)
    elif al_eq(expr, True):
        return ("true", u)
    elif numberp(expr):
        return (str(expr), u)
    elif f64p(expr):
        return (xar_erl_f64_lit(expr), u)
    elif stringp(expr):
        return (xar_erl_escape_str(expr), u)
    elif symbolp(expr):
        raw = str(expr)
        lhit = xar_erl_env_rmap(env).get(raw)
        if (not (lhit is None)):
            return (lhit, u)
        elif al_equal(raw, "nil"):
            return ("nil", u)
        elif al_equal(raw, "t"):
            return ("true", u)
        elif al_truthy(xar_adt_zero_field_in_p(expr, env, stbl)):
            _ak, _bk, vmem, _tm = xar_resolve_adt_var(raw, env, stbl)
            return (("{" + xar_erl_adt_tag(vmem, kw) + "}"), u)
        elif (not (xar_erl_lookup_var_def(raw, env) is None)):
            return ((xar_erl_lookup_var_def(raw, env) + "()"), u)
        elif (not (xar_erl_lookup_fun_entry(raw, env, stbl) is None)):
            fe = xar_erl_lookup_fun_entry(raw, env, stbl)
            return (("fun " + head(fe) + "/" + str(tail(fe))), u)
        else:
            return (xar_erl_atom_lit(raw, kw), u)
    elif (not pairp(expr)):
        return (xar_erl_escape_str(format_sexp(expr)), u)
    elif (not symbolp(head(expr))):
        fs, u1 = xar_erl_expr(head(expr), env, stbl, None, 0)
        avals, u2 = xar_erl_expr_list(tail(expr), xar_erl_env_with_used(env, u1), stbl, None)
        return (("(" + fs + ")(" + string_join(avals, ", ") + ")"), u2)
    else:
        return xar_erl_call_expr(expr, env, stbl, in_seq, lvl)

# Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls.
def xar_erl_call_expr(expr, env, stbl, in_seq, lvl):
    hd = head(expr)
    args = tail(expr)
    hn = str(hd)
    n = xar_proper_list_len(args)
    kw = xar_erl_env_kw(env)
    u = xar_erl_env_used(env)
    lhit = xar_erl_env_rmap(env).get(hn)
    if ((not al_truthy(xar_special_head_p(hn))) and (not (lhit is None))):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return ((lhit + "(" + string_join(avals, ", ") + ")"), u1)
    elif al_equal(hn, "quote"):
        return ((xar_erl_render_quote(head(args), kw) if pairp(args) else "nil"), u)
    elif al_equal(hn, "quasiquote"):
        if pairp(args):
            return xar_erl_render_qq(head(args), env, stbl)
        else:
            return ("nil", u)
    elif al_equal(hn, "__xa_vec_lit"):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_vec([" + string_join(avals, ", ") + "])"), u1)
    elif al_equal(hn, "->>"):
        return xar_erl_expr(xar_desugar_thread(args, env), env, stbl, in_seq, lvl)
    elif al_equal(hn, "if"):
        if (n < 2):
            return ("nil", u)
        else:
            return xar_erl_render_if(head(args), head(tail(args)), (head(tail(tail(args))) if (n >= 3) else None), env, stbl, lvl)
    elif al_equal(hn, "cond"):
        return xar_erl_render_cond_loop(args, env, stbl, lvl)
    elif al_truthy(xar_str_eq2(hn, "and", "or")):
        return xar_erl_render_andor(hn, args, env, stbl, lvl)
    elif (al_equal(hn, "not") and al_num_eq(n, 1)):
        s, u1 = xar_erl_cond(head(args), env, stbl)
        return (("(not " + s + ")"), u1)
    elif al_truthy(xar_str_eq2(hn, "let", "par-let")):
        if (not pairp(args)):
            return ("nil", u)
        else:
            return xar_erl_render_let(head(args), ([None] if (tail(args) is None) else tail(args)), al_equal(hn, "par-let"), env, stbl, in_seq, lvl)
    elif al_equal(hn, "let*"):
        if (not pairp(args)):
            return ("nil", u)
        else:
            return xar_erl_render_letstar(head(args), ([None] if (tail(args) is None) else tail(args)), env, stbl, in_seq, lvl)
    elif al_truthy(xar_str_eq2(hn, "bind", "mv-let")):
        if (n < 2):
            return ("nil", u)
        else:
            return xar_erl_render_mvlet(head(args), head(tail(args)), ([None] if (tail(tail(args)) is None) else tail(tail(args))), env, stbl, in_seq, lvl)
    elif al_equal(hn, "progn"):
        return xar_erl_render_body(args, env, stbl, in_seq, lvl)
    elif al_equal(hn, "with-arena"):
        ilvl = (lvl if al_truthy(in_seq) else al_wrap((lvl + 1)))
        bstr, u1 = xar_erl_render_body(args, env, stbl, True, ilvl)
        if al_truthy(in_seq):
            return (("% with-arena\n" + xar_indent(ilvl) + bstr), u1)
        else:
            return (("begin\n" + xar_indent(ilvl) + "% with-arena\n" + xar_indent(ilvl) + bstr + "\n" + xar_indent(lvl) + "end"), u1)
    elif al_equal(hn, "case"):
        if (not pairp(args)):
            return ("nil", u)
        else:
            return xar_erl_render_case(head(args), tail(args), env, stbl, lvl)
    elif al_equal(hn, "match"):
        if (not pairp(args)):
            return ("nil", u)
        else:
            return xar_erl_render_match(head(args), tail(args), env, stbl, lvl)
    elif (al_equal(hn, "self") and al_num_eq(n, 0)):
        return ("self()", u)
    elif al_equal(hn, "spawn"):
        return xar_erl_render_spawn(args, env, stbl)
    elif (al_equal(hn, "send") and al_num_eq(n, 2)):
        p, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        m, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("(" + p + " ! " + m + ")"), u2)
    elif (al_equal(hn, "recv") and al_num_eq(n, 0)):
        mv, env1 = xar_erl_fresh_tmp("AlMsg", env)
        return (("receive " + mv + " -> " + mv + " end"), xar_erl_env_used(env1))
    elif (al_equal(hn, "recv-timeout") and al_num_eq(n, 1)):
        ms, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        mv, env1 = xar_erl_fresh_tmp("AlMsg", xar_erl_env_with_used(env, u1))
        return (("receive " + mv + " -> " + mv + " after " + ms + " -> nil end"), xar_erl_env_used(env1))
    elif al_equal(hn, "recv-match"):
        return xar_erl_render_recv_match(args, env, stbl, lvl)
    elif al_equal(hn, "lambda"):
        params = (head(args) if pairp(args) else None)
        body = (tail(args) if (pairp(args) and pairp(tail(args))) else [None])
        pnames, _pt, _pr, _pu, env1 = xar_erl_bind_params_ex(params, env, stbl, None, None, None, None)
        bstr, u1 = xar_erl_render_body(body, env1, stbl, True, al_wrap((lvl + 1)))
        return (("fun(" + string_join(pnames, ", ") + ") -> " + bstr + " end"), u1)
    elif (al_equal(hn, "funcall") and (n >= 1)):
        fs, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        avals, u2 = xar_erl_expr_list(tail(args), xar_erl_env_with_used(env, u1), stbl, None)
        fcall = (fs if (symbolp(head(args)) and (not (xar_erl_env_rmap(env).get(str(head(args))) is None))) else ("(" + fs + ")"))
        return ((fcall + "(" + string_join(avals, ", ") + ")"), u2)
    elif (al_equal(hn, "apply") and al_num_eq(n, 2)):
        fs, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        as_, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("al_apply(" + fs + ", " + as_ + ")"), u2)
    elif al_equal(hn, "values"):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        if (avals is None):
            return ("{values}", u1)
        elif (tail(avals) is None):
            return (head(avals), u1)
        else:
            return (("{values, " + string_join(avals, ", ") + "}"), u1)
    elif al_equal(hn, "error"):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        if (avals is None):
            return ("error(alien_error)", u1)
        elif (tail(avals) is None):
            return (("error(" + head(avals) + ")"), u1)
        else:
            return (("error({" + string_join(avals, ", ") + "})"), u1)
    elif al_equal(hn, "catch-return"):
        cbody = ([None] if (args is None) else args)
        bstr, u1 = xar_erl_render_body(cbody, env, stbl, True, al_wrap((lvl + 1)))
        rv, env1 = xar_erl_fresh_tmp("AlRv", xar_erl_env_with_used(env, u1))
        pad = xar_indent(lvl)
        cpad = xar_indent(al_wrap((lvl + 1)))
        return (("try\n" + cpad + bstr + "\n" + pad + "catch\n" + cpad + "throw:{al_return, " + rv + "} -> " + rv + "\n" + pad + "end"), xar_erl_env_used(env1))
    elif al_equal(hn, "return-val"):
        vstr, u1 = (("nil", u) if (args is None) else xar_erl_expr(head(args), env, stbl, None, 0))
        return (("throw({al_return, " + vstr + "})"), u1)
    elif (al_equal(hn, "future") and (n >= 1)):
        bstr, u1 = xar_erl_render_body(args, env, stbl, True, al_wrap((lvl + 1)))
        return (("al_future(fun() -> " + bstr + " end)"), u1)
    elif (al_equal(hn, "force") and al_num_eq(n, 1)):
        fs, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_force(" + fs + ")"), u1)
    elif (al_equal(hn, "futurep") and al_num_eq(n, 1)):
        xs, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        if al_truthy(xar_atom_expr_p(head(args))):
            return (("(is_tuple(" + xs + ") andalso element(1, " + xs + ") =:= al_future)"), u1)
        else:
            return (("al_futurep(" + xs + ")"), u1)
    elif (al_equal(hn, "xa-try") and al_num_eq(n, 1)):
        ts, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_try(" + ts + ")"), u1)
    elif (al_equal(hn, "setq") and al_num_eq(n, 2) and symbolp(head(args))):
        katom = xar_erl_atom_lit(str(head(args)), kw)
        vs, u1 = xar_erl_expr(head(tail(args)), env, stbl, None, 0)
        tv, env1 = xar_erl_fresh_tmp("AlSet", xar_erl_env_with_used(env, u1))
        return (("begin " + tv + " = " + vs + ", _ = put(" + katom + ", " + tv + "), " + tv + " end"), xar_erl_env_used(env1))
    elif (al_equal(hn, "while") and (n >= 1)):
        cs, u1 = xar_erl_cond(head(args), env, stbl)
        bs, u2 = xar_erl_render_body(([None] if (tail(args) is None) else tail(args)), xar_erl_env_with_used(env, u1), stbl, True, al_wrap((lvl + 1)))
        return (("al_while(fun() -> " + cs + " end, fun() -> " + bs + " end)"), u2)
    elif (al_truthy(xar_str_eq2(hn, "/", "fx/")) and (n >= 2)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        res = xar_render_helper_fold("al_div", tail(avals), head(avals))
        return ((("al_wrap(" + res + ")") if al_equal(hn, "fx/") else res), u1)
    elif (al_truthy(xar_str_eq2(hn, "mod", "fxmod")) and (n >= 2)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (xar_render_helper_fold("al_mod", tail(avals), head(avals)), u1)
    elif (not (xar_erl_infix_op(hn) is None)):
        op = xar_erl_infix_op(hn)
        wrap = xar_fx_wrap_op_p(hn)
        if al_num_eq(n, 0):
            if (al_equal(hn, "+") or al_equal(hn, "fx+") or al_equal(hn, "f64+")):
                return ("0", u)
            elif (al_equal(hn, "*") or al_equal(hn, "fx*") or al_equal(hn, "f64*")):
                return ("1", u)
            else:
                return ("0", u)
        elif al_num_eq(n, 1):
            a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
            if (al_equal(hn, "-") or al_equal(hn, "fx-") or al_equal(hn, "f64-")):
                r = ("(-" + xar_wrap_recv(a0) + ")")
                return ((("al_wrap(" + r + ")") if al_truthy(wrap) else r), u1)
            else:
                return (a0, u1)
        else:
            avals, u1 = xar_erl_expr_list(args, env, stbl, None)
            r = xar_erl_fold_bin(op, tail(avals), head(avals))
            return ((("al_wrap(" + r + ")") if al_truthy(wrap) else r), u1)
    elif (not (xar_erl_cmp_op(hn) is None)):
        op = xar_erl_cmp_op(hn)
        if (n < 2):
            return ("true", u)
        else:
            avals, u1 = xar_erl_expr_list(args, env, stbl, None)
            return (xar_erl_fold_cmp(op, avals, None), u1)
    elif (al_equal(hn, "null") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        if al_truthy(xar_atom_expr_p(head(args))):
            return (("(" + a0 + " =:= nil orelse " + a0 + " =:= [])"), u1)
        else:
            return (("al_null(" + a0 + ")"), u1)
    elif (al_equal(hn, "pairp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        if al_truthy(xar_atom_expr_p(head(args))):
            return (("(is_list(" + a0 + ") andalso " + a0 + " =/= [])"), u1)
        else:
            return (("al_pairp(" + a0 + ")"), u1)
    elif (al_equal(hn, "numberp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("is_number(" + a0 + ")"), u1)
    elif (al_equal(hn, "f64p") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("is_float(" + a0 + ")"), u1)
    elif (al_equal(hn, "symbolp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("is_atom(" + a0 + ")"), u1)
    elif (al_equal(hn, "stringp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("is_list(" + a0 + ")"), u1)
    elif (al_equal(hn, "mapp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("is_map(" + a0 + ")"), u1)
    elif (al_equal(hn, "pidp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("is_pid(" + a0 + ")"), u1)
    elif (al_equal(hn, "pvecp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_vecp(" + a0 + ")"), u1)
    elif ((al_equal(hn, "vecp") or al_equal(hn, "i64-vecp") or al_equal(hn, "f64-vecp") or al_equal(hn, "f32-vecp") or al_equal(hn, "i32-vecp") or al_equal(hn, "u8-vecp")) and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        if al_truthy(xar_atom_expr_p(head(args))):
            return (("(is_tuple(" + a0 + ") andalso element(1, " + a0 + ") =:= al_vec)"), u1)
        else:
            return (("al_vecp(" + a0 + ")"), u1)
    elif (al_equal(hn, "cons") and al_num_eq(n, 2)):
        h, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        if (head(tail(args)) is None):
            return (("[" + h + "]"), u1)
        else:
            tl, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
            return (("[" + h + " | " + tl + "]"), u2)
    elif (al_equal(hn, "car") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_car(" + a0 + ")"), u1)
    elif (al_equal(hn, "cdr") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_cdr(" + a0 + ")"), u1)
    elif (al_equal(hn, "cadr") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_car(al_cdr(" + a0 + "))"), u1)
    elif (al_equal(hn, "cddr") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_cdr(al_cdr(" + a0 + "))"), u1)
    elif al_equal(hn, "list"):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("[" + string_join(avals, ", ") + "]"), u1)
    elif al_equal(hn, "vec"):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_vec([" + string_join(avals, ", ") + "])"), u1)
    elif (al_equal(hn, "nth") and al_num_eq(n, 2)):
        i, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        xs, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("al_nth(" + i + ", " + xs + ")"), u2)
    elif (al_equal(hn, "reverse") and al_num_eq(n, 1)):
        xs, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("lists:reverse(" + xs + ")"), u1)
    elif (al_equal(hn, "append") and al_num_eq(n, 2)):
        a, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        b, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("(" + a + " ++ " + b + ")"), u2)
    elif (al_equal(hn, "make-map") and al_num_eq(n, 0)):
        return ("#{}", u)
    elif al_equal(hn, "map"):
        if (args is None):
            return ("#{}", u)
        else:
            avals, u1 = xar_erl_expr_list(args, env, stbl, None)
            return (("#{" + string_join(xar_erl_map_pairs(avals, None), ", ") + "}"), u1)
    elif (al_truthy(xar_str_eq2(hn, "map-get", "get")) and al_num_eq(n, 2)):
        m, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        k, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("maps:get(" + k + ", " + m + ", nil)"), u2)
    elif (al_truthy(xar_str_eq2(hn, "map-get-or", "get-or")) and al_num_eq(n, 3)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_map_get_or(" + string_join(avals, ", ") + ")"), u1)
    elif (al_truthy(xar_str_eq2(hn, "vec-get-or", "pvec-get-or")) and al_num_eq(n, 3)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_vec_get_or(" + string_join(avals, ", ") + ")"), u1)
    elif (al_equal(hn, "list-head-or") and al_num_eq(n, 2)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_list_head_or(" + string_join(avals, ", ") + ")"), u1)
    elif (al_equal(hn, "try-parse-lisp") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_try_parse_lisp(" + a0 + ")"), u1)
    elif (al_truthy(xar_str_eq2(hn, "map-has", "has")) and al_num_eq(n, 2)):
        m, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        k, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("maps:is_key(" + k + ", " + m + ")"), u2)
    elif (al_equal(hn, "map-put") and al_num_eq(n, 3)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("maps:put(" + head(tail(avals)) + ", " + head(tail(tail(avals))) + ", " + head(avals) + ")"), u1)
    elif (al_equal(hn, "put") and al_num_eq(n, 3)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_put(" + string_join(avals, ", ") + ")"), u1)
    elif (al_truthy(xar_str_eq2(hn, "map-del", "del")) and al_num_eq(n, 2)):
        m, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        k, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("maps:remove(" + k + ", " + m + ")"), u2)
    elif (al_equal(hn, "map-keys") and al_num_eq(n, 1)):
        m, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("maps:keys(" + m + ")"), u1)
    elif al_truthy(xar_str_eq2(hn, "string-append", "cat")):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        if (avals is None):
            return ("\"\"", u1)
        elif (tail(avals) is None):
            return (head(avals), u1)
        else:
            return (("(" + string_join(avals, " ++ ") + ")"), u1)
    elif (al_equal(hn, "str") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_str(" + a0 + ")"), u1)
    elif (al_equal(hn, "int") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_int(" + a0 + ")"), u1)
    elif (al_equal(hn, "f64") and al_num_eq(n, 1)):
        if numberp(head(args)):
            return ((str(head(args)) + ".0"), u)
        else:
            a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
            return (("al_f64(" + a0 + ")"), u1)
    elif (al_equal(hn, "f64->int") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("trunc(" + a0 + ")"), u1)
    elif (al_truthy(xar_str_eq2(hn, "string-to-symbol", "sym")) and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_sym(" + a0 + ")"), u1)
    elif (al_equal(hn, "string-downcase") and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("string:lowercase(" + a0 + ")"), u1)
    elif ((al_equal(hn, "string-length") or al_equal(hn, "vec-len") or al_equal(hn, "pvec-len") or al_equal(hn, "map-len") or al_equal(hn, "length") or al_equal(hn, "slice-len") or al_equal(hn, "i64-vec-len") or al_equal(hn, "f32-vec-len") or al_equal(hn, "i32-vec-len") or al_equal(hn, "u8-vec-len") or al_equal(hn, "len")) and al_num_eq(n, 1)):
        a0, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_len(" + a0 + ")"), u1)
    elif ((al_equal(hn, "at") or al_equal(hn, "vec-ref") or al_equal(hn, "pvec-ref") or al_equal(hn, "char-code-at") or al_equal(hn, "byte") or al_equal(hn, "i64-vec-ref") or al_equal(hn, "f32-vec-ref") or al_equal(hn, "i32-vec-ref") or al_equal(hn, "u8-vec-ref")) and al_num_eq(n, 2)):
        v, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        i, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("al_at(" + v + ", " + i + ")"), u2)
    elif ((al_equal(hn, "sub") or al_equal(hn, "slice") or al_equal(hn, "substring")) and al_num_eq(n, 3)):
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return (("al_sub(" + string_join(avals, ", ") + ")"), u1)
    elif ((al_equal(hn, "i64-vec-from-list") or al_equal(hn, "f32-vec-from-list") or al_equal(hn, "i32-vec-from-list") or al_equal(hn, "u8-vec-from-list")) and al_num_eq(n, 1)):
        xs, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_vec(" + xs + ")"), u1)
    elif ((al_equal(hn, "i64-vec-make") or al_equal(hn, "f32-vec-make") or al_equal(hn, "i32-vec-make") or al_equal(hn, "u8-vec-make")) and al_num_eq(n, 2)):
        cnt, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        fill, u2 = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0)
        return (("al_vec(lists:duplicate(" + cnt + ", " + fill + "))"), u2)
    elif ((al_equal(hn, "i64-vec-sum") or al_equal(hn, "f64-vec-sum") or al_equal(hn, "f32-vec-sum") or al_equal(hn, "i32-vec-sum") or al_equal(hn, "u8-vec-sum")) and al_num_eq(n, 1)):
        v, u1 = xar_erl_expr(head(args), env, stbl, None, 0)
        return (("al_vec_sum(" + v + ")"), u1)
    elif al_truthy(xar_adt_ctor_head_p(hn, env, stbl)):
        _ak, _bk, vmem, _tm = xar_resolve_adt_var(hn, env, stbl)
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        tag = xar_erl_adt_tag(vmem, kw)
        if (avals is None):
            return (("{" + tag + "}"), u1)
        else:
            return (("{" + tag + ", " + string_join(avals, ", ") + "}"), u1)
    else:
        target = xar_erl_resolve_call_target(hn, env, stbl)
        avals, u1 = xar_erl_expr_list(args, env, stbl, None)
        return ((target + "(" + string_join(avals, ", ") + ")"), u1)

# Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions.
def xar_erl_render_asserts(exprs, kind, env, stbl, acc):
    if (exprs is None):
        return (reverse(acc), xar_erl_env_used(env))
    else:
        cs, u1 = xar_erl_cond(head(exprs), env, stbl)
        return xar_erl_render_asserts(tail(exprs), kind, xar_erl_env_with_used(env, u1), stbl, cons(("    al_assert(" + cs + ", \"" + kind + "\")"), acc))

# Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies.
def xar_erl_render_decreases(decs, env, stbl, acc):
    if (decs is None):
        return bytes_concat(reverse(acc))
    else:
        es, _u = xar_erl_expr(head(decs), env, stbl, None, 0)
        return xar_erl_render_decreases(tail(decs), env, stbl, cons(("    % decreases: " + xar_sanitize_comment(es, None) + "\n"), acc))

# Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`.
def xar_erl_fmt_spec_params(ptypes, acc):
    if (ptypes is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_erl_fmt_spec_params(tail(ptypes), cons(("any()" if (head(ptypes) is None) else head(ptypes)), acc))

# Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed.
def xar_erl_has_any_type_p(ptypes):
    if (ptypes is None):
        return None
    elif (not (head(ptypes) is None)):
        return True
    else:
        return xar_erl_has_any_type_p(tail(ptypes))

# Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks.
def xar_erl_render_defun(form, is_local, is_macro, env0, stbl, doc, annotate):
    _fn_sym, raw_fn, tparams = xar_split_fn_hdr(head(tail(form)))
    params = head(tail(tail(form)))
    rest = tail(tail(tail(form)))
    kw = xar_erl_env_kw(env0)
    cm = xar_erl_env_curmod(env0)
    fn_name = xar_erl_flat_fn_name(raw_fn, cm, kw, stbl)
    mod_ctx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0)))
    tpset = (None if (tparams is None) else xar_tparam_strs_to_set(tparams, {}))
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    ann = (xar_erl_annotate_line(form) if al_truthy(annotate) else "")
    has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body = xar_split_defun_parts_ex(rest)
    ret_ty_expr, has_rpred, rpred = (xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx) if al_truthy(has_ret) else (None, None, None))
    fn_env0 = xar_erl_env_make({}, {}, kw, cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0), xar_erl_env_funs(env0), xar_erl_env_vars(env0))
    pnames, ptypes, param_reqs, uniq_ps, env1 = xar_erl_bind_params_ex(params, fn_env0, stbl_tp, None, None, None, None)
    reqs = xar_append_fast(param_reqs, reqs0)
    ens = (cons(rpred, ens0) if al_truthy(has_rpred) else ens0)
    ret_ty = (xar_erl_render_type(ret_ty_expr, env1, stbl_tp, tpset) if al_truthy(has_ret) else None)
    uniq_all = (xar_append_fast(uniq_ps, [("-> " + str(ret_ty_expr))]) if (al_truthy(has_ret) and al_truthy(xar_ty_is_unique_p(ret_ty_expr))) else uniq_ps)
    spec_cmt = (("% -spec " + fn_name + "(" + xar_erl_fmt_spec_params(ptypes, None) + ") -> " + (ret_ty if al_truthy(has_ret) else "any()") + ".\n") if (al_truthy(has_ret) or al_truthy(xar_erl_has_any_type_p(ptypes))) else "")
    loc_cmt = ("% @macro\n" if al_truthy(is_macro) else ("% local\n" if al_truthy(is_local) else ""))
    cap_cmt = (("% !caps: " + xar_sanitize_comment(xar_fmt_cap_spec(cap_spec), None) + "\n") if al_truthy(has_cap) else "")
    uniq_cmt = ("" if (uniq_all is None) else ("% !unique: " + xar_sanitize_comment(string_join(uniq_all, ", "), None) + "\n"))
    dec_s = xar_erl_render_decreases(decs, env1, stbl_tp, None)
    req_lines, u1 = xar_erl_render_asserts(reqs, "requires", env1, stbl_tp, None)
    env2 = xar_erl_env_with_used(env1, u1)
    req_pfx = ("" if (req_lines is None) else (string_join(req_lines, ",\n") + ",\n"))
    if (ens is None):
        bstr, _u2 = xar_erl_render_body(body, env2, stbl_tp, True, 1)
        return (ann + doc + loc_cmt + cap_cmt + uniq_cmt + spec_cmt + fn_name + "(" + string_join(pnames, ", ") + ") ->\n" + dec_s + req_pfx + "    " + bstr + ".\n\n")
    else:
        rvar, env3 = xar_erl_fresh_tmp("Result", env2)
        bstr, u2 = xar_erl_render_body(body, env3, stbl_tp, None, 1)
        ens_env = xar_erl_env_make(map_put(xar_erl_env_rmap(env3), "result", rvar), u2, kw, cm, xar_erl_env_aliases(env3), xar_erl_env_unqual(env3), xar_erl_env_funs(env3), xar_erl_env_vars(env3))
        ens_lines, _u3 = xar_erl_render_asserts(ens, "ensures", ens_env, stbl_tp, None)
        return (ann + doc + loc_cmt + cap_cmt + uniq_cmt + spec_cmt + fn_name + "(" + string_join(pnames, ", ") + ") ->\n" + dec_s + req_pfx + "    " + rvar + " = " + bstr + ",\n" + string_join(ens_lines, ",\n") + ",\n" + "    " + rvar + ".\n\n")

# Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
def xar_erl_struct_field_atoms(fields, kw, acc):
    if (fields is None):
        return reverse(acc)
    else:
        fsym, _ht, _ty = xar_split_typed_item(head(fields))
        return xar_erl_struct_field_atoms(tail(fields), kw, cons(xar_erl_atom_ident(str(fsym), kw), acc))

# Build Erlang constructor variable names and `field = Var` record initializer pairs from a struct's field atoms.
def xar_erl_struct_ctor_args(fatoms, acc_v, acc_p):
    if (fatoms is None):
        return (reverse(acc_v), reverse(acc_p))
    else:
        fa = head(fatoms)
        vn = xar_erl_var_base(fa)
        return xar_erl_struct_ctor_args(tail(fatoms), cons(vn, acc_v), cons((fa + " = " + vn), acc_p))

# Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an Erlang `-record`.
def xar_erl_struct_field_helpers(rname, sraw, curmod, fatoms, kw, stbl, funs, acc):
    if (fatoms is None):
        return bytes_concat(reverse(acc))
    else:
        fa = head(fatoms)
        gfn = xar_erl_flat_fn_name((sraw + "-" + fa), curmod, kw, stbl)
        wfn = xar_erl_flat_fn_name((sraw + "-with-" + fa), curmod, kw, stbl)
        gline = ("" if (("__def_" + gfn + "/1") in funs) else (gfn + "(#" + rname + "{" + fa + " = Val}) -> Val.\n"))
        wline = ("" if (("__def_" + wfn + "/2") in funs) else (wfn + "(Rec, Val) -> Rec#" + rname + "{" + fa + " = Val}.\n"))
        return xar_erl_struct_field_helpers(rname, sraw, curmod, tail(fatoms), kw, stbl, funs, cons((gline + wline), acc))

# Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding `make_*`, `*_p`, getter, and updater helpers.
def xar_erl_render_struct(form, env, stbl, doc, annotate):
    _ssym, sname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_erl_env_kw(env)
    cm = xar_erl_env_curmod(env)
    rname = xar_erl_flat_fn_name(sname_raw, cm, kw, stbl)
    mod_ctx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), cm, xar_erl_env_aliases(env), xar_erl_env_unqual(env)))
    fields = xar_struct_fields_ctx(form, stbl, xar_tparam_strs_to_set(tparams, {}), mod_ctx)
    fatoms = xar_erl_struct_field_atoms(fields, kw, None)
    ann = (xar_erl_annotate_line(form) if al_truthy(annotate) else "")
    rec_decl = (ann + doc + "-record(" + rname + ", {" + string_join(fatoms, ", ") + "}).\n\n")
    funs = xar_erl_env_funs(env)
    nfields = xar_proper_list_len(fatoms)
    mk_fn = xar_erl_flat_fn_name(("make-" + sname_raw), cm, kw, stbl)
    p_fn = xar_erl_flat_fn_name((sname_raw + "-p"), cm, kw, stbl)
    vargs, fpairs = xar_erl_struct_ctor_args(fatoms, None, None)
    mk_line = ("" if (("__def_" + mk_fn + "/" + str(nfields)) in funs) else (mk_fn + "(" + string_join(vargs, ", ") + ") -> #" + rname + "{" + string_join(fpairs, ", ") + "}.\n"))
    p_line = ("" if (("__def_" + p_fn + "/1") in funs) else (p_fn + "(X) -> is_record(X, " + rname + ").\n"))
    flines = xar_erl_struct_field_helpers(rname, sname_raw, cm, fatoms, kw, stbl, funs, None)
    hblock = (mk_line + p_line + flines)
    return (rec_decl, ("" if al_num_eq(al_len(hblock), 0) else (hblock + "\n")))

# Data ADT -> tagged tuple -type comment/spec
def xar_erl_data_var_type(v, env, stbl, tpset):
    kw = xar_erl_env_kw(env)
    if symbolp(v):
        return ("{" + xar_erl_adt_tag(str(v), kw) + "}")
    else:
        vraw = str(head(v))
        tag = xar_erl_adt_tag(vraw, kw)
        ftys = xar_erl_data_field_types(tail(v), env, stbl, tpset, None)
        if (ftys is None):
            return ("{" + tag + "}")
        else:
            return ("{" + tag + ", " + string_join(ftys, ", ") + "}")

# Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`.
def xar_erl_data_field_types(fields, env, stbl, tpset, acc):
    if (fields is None):
        return reverse(acc)
    else:
        _fsym, has_ty, ty = xar_split_typed_item(head(fields))
        return xar_erl_data_field_types(tail(fields), env, stbl, tpset, cons((xar_erl_render_type(ty, env, stbl, tpset) if al_truthy(has_ty) else "any()"), acc))

# Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions.
def xar_erl_data_variants_types(vs, env, stbl, tpset, acc):
    if (vs is None):
        return reverse(acc)
    else:
        return xar_erl_data_variants_types(tail(vs), env, stbl, tpset, cons(xar_erl_data_var_type(head(vs), env, stbl, tpset), acc))

# Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments.
def xar_erl_tparams_vars(tps, acc):
    if (tps is None):
        return reverse(acc)
    else:
        return xar_erl_tparams_vars(tail(tps), cons(xar_erl_tvar_name(head(tps)), acc))

# Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment.
def xar_erl_render_data(form, env, stbl, doc, annotate):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_erl_env_kw(env)
    cm = xar_erl_env_curmod(env)
    tatom = xar_erl_flat_fn_name(tname_raw, cm, kw, stbl)
    tpset = xar_tparam_strs_to_set(tparams, {})
    tvars = xar_erl_tparams_vars(tparams, None)
    vstrs = xar_erl_data_variants_types(tail(tail(form)), env, stbl, tpset, None)
    ann = (xar_erl_annotate_line(form) if al_truthy(annotate) else "")
    rhs = ("none()" if (vstrs is None) else string_join(vstrs, " | "))
    return (ann + doc + "%% -type " + tatom + "(" + string_join(tvars, ", ") + ") :: " + rhs + ".\n\n")

# Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types.
def xar_erl_prim_type_p(nm):
    return (al_equal(nm, "i64") or (al_equal(nm, "int") or (al_equal(nm, "fixnum") or (al_equal(nm, "f64") or (al_equal(nm, "float") or (al_equal(nm, "bool") or (al_equal(nm, "boolean") or (al_equal(nm, "str") or (al_equal(nm, "string") or (al_equal(nm, "slice") or (al_equal(nm, "sym") or (al_equal(nm, "symbol") or (al_equal(nm, "pid") or (al_equal(nm, "any") or (al_equal(nm, "val") or (al_equal(nm, "t") or (al_equal(nm, "f64-vec") or (al_equal(nm, "f32-vec") or (al_equal(nm, "i64-vec") or (al_equal(nm, "i32-vec") or (al_equal(nm, "u8-vec") or (al_equal(nm, "list") or (al_equal(nm, "vec") or (al_equal(nm, "vector") or (al_equal(nm, "pvec") or (al_equal(nm, "map") or al_equal(nm, "pair")))))))))))))))))))))))))))

# Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes.
def xar_erl_builtin_type_set():
    return xar_list_to_set(["integer/0", "string/0", "list/0", "list/1", "map/0", "boolean/0", "term/0", "number/0", "node/0", "timeout/0", "byte/0", "char/0", "any/0", "none/0", "tuple/0", "atom/0", "float/0", "binary/0", "bitstring/0", "pid/0", "port/0", "reference/0", "function/0", "fun/0", "iolist/0", "iodata/0", "module/0", "mfa/0", "arity/0", "identifier/0", "no_return/0", "pos_integer/0", "neg_integer/0", "non_neg_integer/0", "nonempty_list/0", "nonempty_list/1", "maybe_improper_list/0", "maybe_improper_list/2", "nonempty_improper_list/2", "nonempty_maybe_improper_list/0", "nonempty_maybe_improper_list/2", "nonempty_string/0", "nonempty_binary/0", "nonempty_bitstring/0", "nil/0", "dynamic/0"])

# Check whether a list of type parameter names contains duplicate Erlang variable spellings.
def xar_erl_tparams_dup_p(tps, seen):
    if (tps is None):
        return None
    else:
        v = xar_erl_tvar_name(head(tps))
        if (v in seen):
            return True
        else:
            return xar_erl_tparams_dup_p(tail(tps), map_put(seen, v, True))

# Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions.
def xar_erl_tvar_used_list_p(tp, xs):
    if (xs is None):
        return None
    elif pairp(xs):
        if al_truthy(xar_erl_tvar_used_p(tp, head(xs))):
            return True
        else:
            return xar_erl_tvar_used_list_p(tp, tail(xs))
    else:
        return None

# Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed.
def xar_erl_tvar_used_p(tp, ty):
    if symbolp(ty):
        _isb, nm = xar_strip_bang(string_downcase(str(ty)))
        return al_equal(nm, tp)
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        if (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            return (xar_erl_tvar_used_p(tp, head(args)) if pairp(args) else None)
        elif al_truthy(xar_str_eq2(hn, "map", "pair")):
            return al_or((xar_erl_tvar_used_p(tp, head(args)) if pairp(args) else None), lambda: ((xar_erl_tvar_used_p(tp, head(tail(args))) if pairp(tail(args)) else None) if pairp(args) else None))
        elif al_equal(hn, "values"):
            return (xar_erl_tvar_used_list_p(tp, args) if al_truthy(xar_proper_list_p(args)) else None)
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            return al_or(((xar_erl_tvar_used_list_p(tp, head(args)) if al_truthy(xar_proper_list_p(head(args))) else None) if pairp(args) else None), lambda: ((xar_erl_tvar_used_p(tp, head(tail(args))) if pairp(tail(args)) else None) if pairp(args) else None))
        elif al_equal(hn, "struct"):
            return ((xar_erl_tvar_used_p(tp, head(args)) if (tail(args) is None) else None) if pairp(args) else None)
        else:
            return (xar_erl_tvar_used_list_p(tp, args) if al_truthy(xar_proper_list_p(args)) else None)
    else:
        return None

# Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them.
def xar_erl_alias_tparams_vars(tps, ty, acc):
    if (tps is None):
        return reverse(acc)
    else:
        tp = head(tps)
        v0 = xar_erl_tvar_name(tp)
        v = (v0 if (al_truthy(xar_erl_tvar_used_p(tp, ty)) or ((al_len(v0) > 0) and al_num_eq(al_at(v0, 0), 95))) else ("_" + v0))
        return xar_erl_alias_tparams_vars(tail(tps), ty, cons(v, acc))

# Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute.
def xar_erl_type_safe_list_p(xs, env, stbl, tpset, safe_set):
    if (xs is None):
        return True
    elif pairp(xs):
        if al_truthy(xar_erl_type_safe_p(head(xs), env, stbl, tpset, safe_set)):
            return xar_erl_type_safe_list_p(tail(xs), env, stbl, tpset, safe_set)
        else:
            return None
    else:
        return None

# Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases.
def xar_erl_type_safe_p(ty, env, stbl, tpset, safe_set):
    if symbolp(ty):
        isb, nm = xar_strip_bang(string_downcase(str(ty)))
        raw_sym = (al_sub(str(ty), 1, al_len(str(ty))) if al_truthy(isb) else str(ty))
        if ((not (tpset is None)) and (nm in tpset)):
            return True
        elif al_truthy(xar_erl_prim_type_p(nm)):
            return True
        else:
            tatom, is_rem = xar_erl_resolve_type_atom(raw_sym, env, stbl)
            return (al_bool((not al_truthy(is_rem))) and al_bool(((tatom + "/0") in safe_set)))
    elif (pairp(ty) and symbolp(head(ty))):
        isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        raw_hd = (al_sub(str(head(ty)), 1, al_len(str(head(ty)))) if al_truthy(isb) else str(head(ty)))
        if (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            if pairp(args):
                return xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set)
            else:
                return True
        elif al_truthy(xar_str_eq2(hn, "map", "pair")):
            return ((xar_erl_type_safe_p(head(tail(args)), env, stbl, tpset, safe_set) if (pairp(args) and pairp(tail(args))) else True) if al_truthy((xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set) if pairp(args) else True)) else None)
        elif al_equal(hn, "values"):
            return (xar_erl_type_safe_list_p(args, env, stbl, tpset, safe_set) if al_truthy(xar_proper_list_p(args)) else None)
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            return ((xar_erl_type_safe_p(head(tail(args)), env, stbl, tpset, safe_set) if (pairp(args) and pairp(tail(args))) else True) if al_truthy((xar_erl_type_safe_list_p(head(args), env, stbl, tpset, safe_set) if (pairp(args) and al_truthy(xar_proper_list_p(head(args)))) else True)) else None)
        elif al_equal(hn, "struct"):
            if (pairp(args) and (tail(args) is None)):
                return xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set)
            else:
                return True
        else:
            tatom, is_rem = xar_erl_resolve_type_atom(raw_hd, env, stbl)
            n = xar_proper_list_len(args)
            return (((xar_erl_type_safe_list_p(args, env, stbl, tpset, safe_set) if ((tatom + "/" + str(n)) in safe_set) else None) if (n >= 0) else None) if (not al_truthy(is_rem)) else None)
    else:
        return True

# Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys.
def xar_erl_collect_type_aliases_loop(forms, env, stbl, pos_pfx, idx, builtins, seen, acc):
    if (forms is None):
        return (reverse(acc), seen)
    else:
        f = head(forms)
        rem = tail(forms)
        nidx = al_wrap((idx + 1))
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if al_equal(hn, "import"):
                return xar_erl_collect_type_aliases_loop(rem, xar_erl_env_apply_import(env, f, stbl), stbl, pos_pfx, nidx, builtins, seen, acc)
            elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                mlow = string_downcase(str(head(tail(f))))
                cpfx = (("m:" + str(idx) + ":") if al_equal(pos_pfx, "t:") else (pos_pfx + str(idx) + ":"))
                menv = xar_erl_env_with_mod(env, mlow, {}, {})
                sub_entries, seen1 = xar_erl_collect_type_aliases_loop(tail(tail(f)), menv, stbl, cpfx, 0, builtins, seen, None)
                return xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen1, xar_rev_append(sub_entries, acc))
            elif (al_equal(hn, "type") and (flen >= 3) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _tsym, traw, tparams = xar_split_type_hdr(head(tail(f)))
                kw = xar_erl_env_kw(env)
                cm = xar_erl_env_curmod(env)
                tatom = xar_erl_flat_fn_name(traw, cm, kw, stbl)
                arity = xar_proper_list_len(tparams)
                ta_key = (tatom + "/" + str(arity))
                pos_key = (pos_pfx + str(idx))
                dup_tp = xar_erl_tparams_dup_p(tparams, {})
                if (al_truthy(dup_tp) or (ta_key in seen) or (ta_key in builtins)):
                    return xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
                else:
                    return xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, map_put(seen, ta_key, True), cons([ta_key, pos_key, tparams, head(tail(tail(f))), env], acc))
            else:
                return xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)

# Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`.
def xar_erl_filter_safe_once(entries, stbl, safe_set, next_set, dropped):
    if (entries is None):
        return (next_set, dropped)
    else:
        e = head(entries)
        ta_key = al_at(e, 0)
        tparams = al_at(e, 2)
        target = al_at(e, 3)
        eenv = al_at(e, 4)
        if (not (ta_key in safe_set)):
            return xar_erl_filter_safe_once(tail(entries), stbl, safe_set, next_set, dropped)
        else:
            tpset = (None if (tparams is None) else xar_tparam_strs_to_set(tparams, {}))
            if al_truthy(xar_erl_type_safe_p(target, eenv, stbl, tpset, safe_set)):
                return xar_erl_filter_safe_once(tail(entries), stbl, safe_set, map_put(next_set, ta_key, True), dropped)
            else:
                return xar_erl_filter_safe_once(tail(entries), stbl, safe_set, next_set, True)

# Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases.
def xar_erl_compute_safe_types(entries, stbl, safe_set):
    next_set, dropped = xar_erl_filter_safe_once(entries, stbl, safe_set, {}, None)
    if al_truthy(dropped):
        return xar_erl_compute_safe_types(entries, stbl, next_set)
    else:
        return next_set

# Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases.
def xar_erl_finalize_safe_types(entries, safe_set, safe_pos, exp_acc):
    if (entries is None):
        return (safe_pos, reverse(exp_acc))
    else:
        e = head(entries)
        ta_key = al_at(e, 0)
        pos_key = al_at(e, 1)
        if (ta_key in safe_set):
            return xar_erl_finalize_safe_types(tail(entries), safe_set, map_put(safe_pos, pos_key, True), cons(ta_key, exp_acc))
        else:
            return xar_erl_finalize_safe_types(tail(entries), safe_set, safe_pos, exp_acc)

# Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise.
def xar_erl_render_type_alias(form, env, stbl, doc, annotate, pos_key):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    target_ty = head(tail(tail(form)))
    kw = xar_erl_env_kw(env)
    cm = xar_erl_env_curmod(env)
    tatom = xar_erl_flat_fn_name(tname_raw, cm, kw, stbl)
    tpset = (None if (tparams is None) else xar_tparam_strs_to_set(tparams, {}))
    stbl_tp = xar_stbl_with_tpset(stbl, tpset)
    tvars = xar_erl_alias_tparams_vars(tparams, target_ty, None)
    rhs = xar_erl_render_type(target_ty, env, stbl_tp, tpset)
    ann = (xar_erl_annotate_line(form) if al_truthy(annotate) else "")
    spos = (None if (stbl is None) else stbl.get("__erl_safe_pos"))
    pfx = ("-type " if ((not (spos is None)) and (pos_key in spos)) else "%% -type ")
    return (ann + doc + pfx + tatom + "(" + string_join(tvars, ", ") + ") :: " + rhs + ".\n\n")

# Apply (import ...) to Erlang env
def xar_erl_env_apply_import(env, f, stbl):
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return env
    else:
        tm = string_downcase(str(head(tail(f))))
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
        apfx = (string_downcase(str(alias)) if al_truthy(has_al) else tm)
        al1 = map_put(xar_erl_env_aliases(env), apfx, tm)
        uq0 = xar_erl_env_unqual(env)
        uq1 = (xar_env_add_only(uq0, tm, onlys) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else (uq0 if al_truthy(has_al) else (lambda exp_all: (lambda exps: (xar_env_add_keys(uq0, tm, map_keys(exps)) if ((not al_truthy(exp_all)) and (not (exps is None))) else (lambda defs: (uq0 if (defs is None) else xar_env_add_keys(uq0, tm, map_keys(defs))))((None if (stbl is None) else stbl.get(("__mod_defs_" + tm))))))((None if (stbl is None) else stbl.get(("__mod_exps_" + tm)))))((None if (stbl is None) else stbl.get(("__mod_exp_all_" + tm))))))
        return xar_erl_env_with_mod(env, xar_erl_env_curmod(env), al1, uq1)

# Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys.
def xar_erl_render_forms_loop(forms, env, stbl, docs, doc_pfx, pos_pfx, idx, annotate, rec_acc, type_acc, fn_acc, top_acc):
    if (forms is None):
        return (rec_acc, type_acc, fn_acc, top_acc)
    else:
        f = head(forms)
        rem = tail(forms)
        nidx = al_wrap((idx + 1))
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, cons(f, top_acc))
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            doc = xar_render_docblock_for(f, docs, doc_pfx, idx, "erl")
            if ((flen >= 3) and (((al_equal(hn, "def") or al_equal(hn, "defun") or al_equal(hn, "def-") or al_equal(hn, "defun-local")) and al_truthy(xar_fn_hdr_p(head(tail(f))))) or (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
                code = xar_erl_render_defun(f, xar_str_eq2(hn, "def-", "defun-local"), al_equal(hn, "defmacro"), env, stbl, doc, annotate)
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            elif (al_truthy(xar_str_eq2(hn, "struct", "defstruct")) and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                rdecl, hcode = xar_erl_render_struct(f, env, stbl, doc, annotate)
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, cons(rdecl, rec_acc), type_acc, (fn_acc if al_num_eq(al_len(hcode), 0) else cons(hcode, fn_acc)), top_acc)
            elif (al_equal(hn, "data") and (flen >= 2) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                tdecl = xar_erl_render_data(f, env, stbl, doc, annotate)
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            elif (al_equal(hn, "type") and (flen >= 3) and (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                tdecl = xar_erl_render_type_alias(f, env, stbl, doc, annotate, (pos_pfx + str(idx)))
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            elif (al_equal(hn, "defvar") and (flen >= 2) and symbolp(head(tail(f)))):
                raw = str(head(tail(f)))
                kw = xar_erl_env_kw(env)
                cm = xar_erl_env_curmod(env)
                vfn = xar_erl_flat_fn_name(raw, cm, kw, stbl)
                init = (head(tail(tail(f))) if (flen >= 3) else None)
                ann = (xar_erl_annotate_line(f) if al_truthy(annotate) else "")
                istr, _u = xar_erl_expr(init, env, stbl, True, 1)
                code = (ann + vfn + "() ->\n    " + istr + ".\n\n")
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            elif al_equal(hn, "export"):
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, top_acc)
            elif al_equal(hn, "import"):
                env2 = xar_erl_env_apply_import(env, f, stbl)
                return xar_erl_render_forms_loop(rem, env2, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, top_acc)
            elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                mraw = str(head(tail(f)))
                mlow = string_downcase(mraw)
                cpfx = (("m:" + str(idx) + ":") if al_equal(doc_pfx, "t:") else "")
                pcpfx = (("m:" + str(idx) + ":") if al_equal(pos_pfx, "t:") else (pos_pfx + str(idx) + ":"))
                mhdr = (doc + "% module " + xar_sanitize_comment(mraw, None) + "\n\n")
                menv = xar_erl_env_with_mod(env, mlow, {}, {})
                r1, t1, f1, top1 = xar_erl_render_forms_loop(tail(tail(f)), menv, stbl, docs, cpfx, pcpfx, 0, annotate, rec_acc, type_acc, cons(mhdr, fn_acc), top_acc)
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, r1, t1, f1, top1)
            else:
                return xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, cons(f, top_acc))

# Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`).
def xar_erl_helpers_used(body):
    u0 = xar_list_to_set(xar_helpers_used_loop(xar_erl_helper_names(), body, None))
    u1 = (map_put(u0, "al_truthy", True) if ("al_assert" in u0) else u0)
    u2 = (map_put(u1, "al_int", True) if ("al_f64" in u1) else u1)
    return u2

# Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module.
def xar_erl_render_helpers(body):
    used = xar_erl_helpers_used(body)
    if (map_keys(used) is None):
        return ""
    else:
        return ("%% Alien semantics helpers\n\n" + (("al_truthy(nil) -> false;\n" + "al_truthy(false) -> false;\n" + "al_truthy(_) -> true.\n\n") if ("al_truthy" in used) else "") + (("al_assert(Cond, Kind) ->\n" + "    case al_truthy(Cond) of\n" + "        true -> ok;\n" + "        false -> erlang:error({contract_failed, Kind})\n" + "    end.\n\n") if ("al_assert" in used) else "") + (("al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n" + "    Q = A div B,\n" + "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n" + "        true -> Q - 1;\n" + "        false -> Q\n" + "    end;\n" + "al_div(A, B) when is_float(A), is_float(B) ->\n" + "    A / B.\n\n") if ("al_div" in used) else "") + (("al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n" + "    M = A rem B,\n" + "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n" + "        true -> M + B;\n" + "        false -> M\n" + "    end.\n\n") if ("al_mod" in used) else "") + (("al_wrap(X) when is_integer(X) ->\n" + "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n") if ("al_wrap" in used) else "") + ("al_equal(A, B) -> A =:= B.\n\n" if ("al_equal" in used) else "") + ("al_eq(A, B) -> A =:= B.\n\n" if ("al_eq" in used) else "") + ("al_vec(Xs) -> {al_vec, Xs}.\n\n" if ("al_vec" in used) else "") + (("al_at(nil, _) -> nil;\n" + "al_at({al_vec, L}, I) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    lists:nth(K + 1, L);\n" + "al_at(L, I) when is_list(L) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    lists:nth(K + 1, L).\n\n") if ("al_at" in used) else "") + (("al_map_get_or(M, K, D) when is_map(M) ->\n" + "    case maps:find(K, M) of\n" + "        {ok, V} -> V;\n" + "        error -> D\n" + "    end;\n" + "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n") if ("al_map_get_or" in used) else "") + (("al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    case K >= 0 andalso K < Len of\n" + "        true -> lists:nth(K + 1, L);\n" + "        false -> D\n" + "    end;\n" + "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n") if ("al_vec_get_or" in used) else "") + (("al_list_head_or(nil, D) -> D;\n" + "al_list_head_or([], D) -> D;\n" + "al_list_head_or([H | _], _) -> H;\n" + "al_list_head_or(_, _) -> erlang:error(badarg).\n\n") if ("al_list_head_or" in used) else "") + (("al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n" + "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n") if ("al_try_parse_lisp" in used) else "") + (("al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n" + "al_put({al_vec, L}, I, V) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n" + "    {al_vec, Prefix ++ [V | Suffix]}.\n\n") if ("al_put" in used) else "") + (("al_len(nil) -> 0;\n" + "al_len({al_vec, L}) -> length(L);\n" + "al_len(M) when is_map(M) -> map_size(M);\n" + "al_len(L) when is_list(L) -> length(L);\n" + "al_len(B) when is_binary(B) -> byte_size(B).\n\n") if ("al_len" in used) else "") + (("al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n" + "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n") if ("al_sub" in used) else "") + (("al_nth(I, L) when is_list(L), I >= 0 ->\n" + "    case I < length(L) of\n" + "        true -> lists:nth(I + 1, L);\n" + "        false -> nil\n" + "    end;\n" + "al_nth(_, _) -> nil.\n\n") if ("al_nth" in used) else "") + (("al_car([H | _]) -> H;\n" + "al_car(_) -> nil.\n\n") if ("al_car" in used) else "") + (("al_cdr([_ | T]) -> T;\n" + "al_cdr(_) -> nil.\n\n") if ("al_cdr" in used) else "") + (("al_str(X) when is_integer(X) -> integer_to_list(X);\n" + "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n" + "al_str(X) when is_atom(X) -> atom_to_list(X);\n" + "al_str(X) when is_list(X) -> X;\n" + "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n") if ("al_str" in used) else "") + (("al_int(X) when is_integer(X) -> X;\n" + "al_int(X) when is_float(X) -> trunc(X);\n" + "al_int(S) when is_list(S) ->\n" + "    case string:to_integer(string:trim(S, leading)) of\n" + "        {N, _} when is_integer(N) -> N;\n" + "        _ -> 0\n" + "    end.\n\n") if ("al_int" in used) else "") + (("al_f64(X) when is_float(X) -> X;\n" + "al_f64(X) when is_integer(X) -> float(X);\n" + "al_f64(S) when is_list(S) ->\n" + "    case string:to_float(S) of\n" + "        {F, _} when is_float(F) -> F;\n" + "        _ -> float(al_int(S))\n" + "    end.\n\n") if ("al_f64" in used) else "") + (("al_sym(S) when is_list(S) -> list_to_atom(S);\n" + "al_sym(A) when is_atom(A) -> A.\n\n") if ("al_sym" in used) else "") + (("al_vec_sum({al_vec, L}) -> lists:sum(L);\n" + "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n") if ("al_vec_sum" in used) else "") + ("al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n" if ("al_apply" in used) else "") + (("al_future(Thunk) ->\n" + "    Ref = make_ref(),\n" + "    Parent = self(),\n" + "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n" + "    {al_future, Ref}.\n\n") if ("al_future" in used) else "") + (("al_force({al_future, Ref}) ->\n" + "    receive {Ref, Val} -> Val end.\n\n") if ("al_force" in used) else "") + (("al_try(Thunk) ->\n" + "    try {al_vec, [ok, Thunk()]}\n" + "    catch _:Reason -> {al_vec, [err, Reason]}\n" + "    end.\n\n") if ("al_try" in used) else "") + (("al_while(Cond, Body) ->\n" + "    case Cond() of\n" + "        true -> Body(), al_while(Cond, Body);\n" + "        false -> nil\n" + "    end.\n\n") if ("al_while" in used) else "") + (("al_pairp([_ | _]) -> true;\n" + "al_pairp(_) -> false.\n\n") if ("al_pairp" in used) else "") + (("al_null(nil) -> true;\n" + "al_null([]) -> true;\n" + "al_null(_) -> false.\n\n") if ("al_null" in used) else "") + (("al_vecp({al_vec, _}) -> true;\n" + "al_vecp(_) -> false.\n\n") if ("al_vecp" in used) else "") + (("al_futurep({al_future, _}) -> true;\n" + "al_futurep(_) -> false.\n\n") if ("al_futurep" in used) else ""))

# Full Erlang rendering pipeline combining prescan, injective mangling, single-module naming, records, functions, `al_toplevel/0`, and selective helpers.
def xar_render_erl_program_docs(forms, annotate, cases, docs):
    r = (lambda stats: (lambda df: (lambda st: (lambda ef: (lambda kw: (lambda smod: (lambda stbl0: (lambda stbl: (lambda mod_name: (lambda eff: (lambda banner: (lambda funs, vars, exps: (lambda env0: (lambda ta_entries, ta_seen: (lambda safe_keys: (lambda safe_pos, exp_types: (lambda stbl2: (lambda rec_acc, type_acc, fn_acc, top_acc: (lambda top_exprs: (lambda top_fn: (lambda exps_all: (lambda exp_type_line: (lambda mod_hdr: (lambda rec_str: (lambda type_str: (lambda fn_str: (lambda helper_str: (lambda out: [out, df, st, ef, xar_count_lines(out)])((banner + mod_hdr + rec_str + type_str + fn_str + helper_str)))(xar_erl_render_helpers(fn_str)))((bytes_concat(reverse(fn_acc)) + top_fn)))(bytes_concat(reverse(type_acc))))(bytes_concat(reverse(rec_acc))))(("-module(" + mod_name + ").\n" + ("-export([]).\n" if (exps_all is None) else ("-export([" + string_join(exps_all, ", ") + "]).\n")) + exp_type_line + "\n")))(("" if (exp_types is None) else ("-export_type([" + string_join(exp_types, ", ") + "]).\n"))))((exps if (top_exprs is None) else xar_append_fast(exps, ["al_toplevel/0"]))))(("" if (top_exprs is None) else (lambda tb, _u: ("al_toplevel() ->\n    " + tb + ".\n\n"))(*(xar_erl_render_body(top_exprs, env0, stbl2, True, 1))))))(reverse(top_acc)))(*(xar_erl_render_forms_loop(forms, env0, stbl2, docs, "t:", "t:", 0, annotate, None, None, None, None))))(map_put(stbl, "__erl_safe_pos", safe_pos)))(*(xar_erl_finalize_safe_types(ta_entries, safe_keys, {}, None))))(xar_erl_compute_safe_types(ta_entries, stbl, ta_seen)))(*(xar_erl_collect_type_aliases_loop(forms, env0, stbl, "t:", 0, xar_erl_builtin_type_set(), {}, None))))(xar_erl_env_make({}, {}, kw, None, {}, {}, funs, vars)))(*(xar_erl_collect_funs_loop(forms, None, kw, stbl, {}, {}, None, {}))))(("% [Alien pure view (erlang) | " + str(df) + " fns, " + str(st) + " structs | " + str(ef) + " effectful]\n" + ("" if (eff is None) else ("% effects: " + eff + "\n")))))(xar_format_effects(stats)))(("alien_mod" if (smod is None) else xar_erl_mod_atom(smod, kw))))((stbl0 if (smod is None) else map_put(stbl0, "__erl_single_mod", smod))))(map_put(al_at(stats, 7), "__kw_erl", kw)))(xar_erl_single_mod(forms)))(xar_erl_build_mangle(forms)))(al_at(stats, 2)))(al_at(stats, 1)))(al_at(stats, 0)))(xar_prescan_with_cases(forms, cases))
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Render parsed Alien forms to Erlang without raw-source docblocks.
def xar_render_erl_program(forms, annotate, cases):
    return xar_render_erl_program_docs(forms, annotate, cases, {})

# Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
# outcome.
# !caps: !io
def xar_st_report(name, ok, detail):
    print((("[PASS] " if al_truthy(ok) else "[FAIL] ") + name + ("" if al_num_eq(al_len(detail), 0) else (" -- " + detail))))
    return ok

# ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
# sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
# exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
# $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
# !caps: !fs-ro
def xar_exec_file_p(p):
    st = sys_stat(p)
    return (al_bool((not (st is None))) and (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0)))))

# Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
# (if group-writable) is owned by root or current user's group.
# !caps: !exec
def xar_trusted_sys_path_p(p):
    sh_cmd = "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\""
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", p], "")
    return al_bool(al_num_eq(head(ex), 0))

# Probe a list of standard binary directories for an executable regular file matching the requested
# tool name.
# !caps: !fs-ro
def xar_which_loop(name, dirs):
    if (dirs is None):
        return ""
    else:
        p = (head(dirs) + "/" + name)
        if al_truthy(xar_exec_file_p(p)):
            return p
        else:
            return xar_which_loop(name, tail(dirs))

# Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
# and non-world-writable checks.
# !caps: !exec
def xar_which_local(name):
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
    if al_num_eq(head(ex), 0):
        return head(tail(ex))
    else:
        return ""

# Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code.
# !caps: !exec
def xar_py310_ok_p(p):
    ex = sys_exec([p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"], "")
    return al_bool(al_num_eq(head(ex), 0))

# Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback.
# !caps: (!fs-ro !exec)
def xar_which_py_loop(cands, first_any, check_trust):
    if (cands is None):
        return (None, first_any)
    else:
        p = head(cands)
        if ((al_len(p) > 0) and al_truthy(xar_exec_file_p(p)) and ((not al_truthy(check_trust)) or (not al_truthy(string_eq_at(p, 0, "/usr/local/"))) or al_truthy(xar_trusted_sys_path_p(p)))):
            if al_truthy(xar_py310_ok_p(p)):
                return (True, p)
            else:
                return xar_which_py_loop(tail(cands), (p if al_equal(first_any, "") else first_any), check_trust)
        else:
            return xar_which_py_loop(tail(cands), first_any, check_trust)

# Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates.
# !caps: (!fs-ro !exec)
def xar_which_py():
    ok0, p0 = xar_which_py_loop(["/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"], "", True)
    if al_truthy(ok0):
        return p0
    else:
        loc_cands = [xar_which_local("python3"), xar_which_local("python3.12"), xar_which_local("python3.11"), xar_which_local("python3.10")]
        _ok1, p1 = xar_which_py_loop(loc_cands, p0, None)
        return p1

# Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
# validated `$HOME/.local/bin`.
# !caps: (!fs-ro !exec)
def xar_which(name):
    if al_equal(name, "python3"):
        return xar_which_py()
    else:
        p = xar_which_loop(name, ["/usr/bin", "/bin", "/usr/local/bin"])
        if al_equal(p, ""):
            return xar_which_local(name)
        else:
            return p

# Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable.
# !caps: (!fs-ro !exec)
def xar_trusted_cached_tool_p(name, p):
    if al_equal(p, ""):
        return True
    elif (al_equal(p, ("/usr/bin/" + name)) or al_equal(p, ("/bin/" + name))):
        return xar_exec_file_p(p)
    elif al_equal(p, ("/usr/local/bin/" + name)):
        return (xar_trusted_sys_path_p(p) if al_truthy(xar_exec_file_p(p)) else None)
    elif al_equal(name, "python3"):
        return (al_equal(p, xar_which_local("python3")) or (al_equal(p, xar_which_local("python3.12")) or (al_equal(p, xar_which_local("python3.11")) or al_equal(p, xar_which_local("python3.10")))))
    else:
        return al_equal(p, xar_which_local(name))

# Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it.
# !caps: !exec
def xar_cache_dir_safe_p(td):
    sh_cmd = "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", td], "")
    return al_bool(al_num_eq(head(ex), 0))

# Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery.
# !caps: !exec
def xar_write_tool_cache(td, name, p):
    sh_cmd = "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }"
    return sys_exec(["/bin/sh", "-c", sh_cmd, "_", td, name, p], "")

# Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
# spawning workers). Strictly validates both td ownership/mode and the cached executable against
# the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
# !caps: (!fs !exec)
def xar_which_cached(name, ref_path):
    td = xar_td_of(ref_path)
    cf = ("" if al_equal(td, "") else (td + "/tool_" + name + ".path"))
    if ((al_len(cf) > 0) and (not (sys_stat(cf) is None)) and al_truthy(xar_cache_dir_safe_p(td))):
        p = read_file(cf)
        if al_truthy(xar_trusted_cached_tool_p(name, p)):
            return p
        else:
            return xar_which(name)
    else:
        return xar_which(name)

# Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
# logging.
def xar_td_of(path):
    pos = string_find(path, "xa_render_st_", 0)
    if (pos < 0):
        return ""
    else:
        sl = string_find(path, "/", pos)
        if (sl < 0):
            return path
        else:
            return al_sub(path, 0, sl)

# Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`.
def xar_skip_td_of(path):
    pos = string_find(path, "xa_render_st_", 0)
    if (pos < 0):
        return ""
    else:
        sl = string_find(path, "/", pos)
        if (sl < 0):
            return path
        else:
            nxt = al_wrap((sl + 1))
            if al_truthy(string_eq_at(path, nxt, "c_")):
                sl2 = string_find(path, "/", nxt)
                if (sl2 < 0):
                    return path
                else:
                    return al_sub(path, 0, sl2)
            else:
                return al_sub(path, 0, sl)

# Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
# `skips.log`.
# !caps: (!io !fs)
def xar_skip(tool, label, ref_path):
    td = xar_skip_td_of(ref_path)
    print(("[SKIP] " + label + ": " + tool + " not found"))
    if al_equal(td, ""):
        None
    else:
        lp = (td + "/skips.log")
        old = ("" if (sys_stat(lp) is None) else read_file(lp))
        write_file(lp, (old + tool + "|" + label + "\n"))
    return None

# Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`).
def xar_count_nl(s, idx, acc):
    if (idx >= al_len(s)):
        return acc
    else:
        return xar_count_nl(s, al_wrap((idx + 1)), (al_wrap((acc + 1)) if al_num_eq(al_at(s, idx), 10) else acc))

# Read `skips.log` from the self-test temp directory and return the total number of skipped
# optional-tool checks.
# !caps: !fs
def xar_skip_count(td):
    lp = (td + "/skips.log")
    if (sys_stat(lp) is None):
        return 0
    else:
        return xar_count_nl(read_file(lp), 0, 0)

# "t" / "nil" / "skip" for report details
def xar_okstr(ok, err):
    if al_equal(err, "SKIPPED"):
        return "skip"
    elif al_truthy(ok):
        return "t"
    else:
        return "nil"

# Run dependency preflight for optional `python3`/`node` tools, print availability, and cache resolved paths in `td` for parallel workers.
# !caps: (!io !fs !exec)
def xar_preflight_td(td):
    print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---")
    py = xar_which("python3")
    nd = xar_which("node")
    gf = xar_which("gofmt")
    el = xar_which("erlc")
    rs = xar_which("rustc")
    xar_write_tool_cache(td, "python3", py)
    xar_write_tool_cache(td, "node", nd)
    xar_write_tool_cache(td, "gofmt", gf)
    xar_write_tool_cache(td, "erlc", el)
    xar_write_tool_cache(td, "rustc", rs)
    print(("  python3: " + ("MISSING" if al_equal(py, "") else py)))
    print(("  node: " + ("MISSING" if al_equal(nd, "") else nd)))
    print(("  gofmt: " + ("MISSING" if al_equal(gf, "") else gf)))
    print(("  erlc: " + ("MISSING" if al_equal(el, "") else el)))
    print(("  rustc: " + ("MISSING" if al_equal(rs, "") else rs)))
    return print("--- end preflight ---")

# Print the startup dependency preflight banner reporting whether optional `python3` and `node` tools
# were found.
# !caps: (!io !fs-ro !exec)
def xar_preflight():
    print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---")
    py = xar_which("python3")
    nd = xar_which("node")
    gf = xar_which("gofmt")
    el = xar_which("erlc")
    print(("  python3: " + ("MISSING" if al_equal(py, "") else py)))
    print(("  node: " + ("MISSING" if al_equal(nd, "") else nd)))
    print(("  gofmt: " + ("MISSING" if al_equal(gf, "") else gf)))
    print(("  erlc: " + ("MISSING" if al_equal(el, "") else el)))
    return print("--- end preflight ---")

# Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
# "SKIPPED")` if `python3` is absent.
# !caps: (!io !fs !exec)
def xar_validate_py(path):
    py = xar_which_cached("python3", path)
    if al_equal(py, ""):
        xar_skip("python3", ("python syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
# absent.
# !caps: (!io !fs !exec)
def xar_validate_js(path):
    node = xar_which_cached("node", path)
    if al_equal(node, ""):
        xar_skip("node", ("javascript syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([node, "--check", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
# `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
# !caps: (!io !fs !exec)
def xar_validate_ts(path):
    node = xar_which_cached("node", path)
    if al_equal(node, ""):
        xar_skip("node", ("typescript syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        js_cmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" + "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" + "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" + "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});" + "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}")
        res = sys_exec([node, "-e", js_cmd, path], "")
        if (al_num_eq(head(res), 0) and al_equal(nth(1, res), "NO_STRIP_TS")):
            xar_skip("node(stripTypeScriptTypes)", ("typescript syntax check " + path), path)
            return (True, "SKIPPED")
        else:
            return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
# returning `(values t "SKIPPED")` if `rustc` is absent.
# !caps: (!io !fs !exec)
def xar_validate_rust(path, td):
    rs = xar_which_cached("rustc", path)
    if al_equal(rs, ""):
        xar_skip("rustc", ("rust syntax check " + path), path)
        return (True, "SKIPPED")
    else:
        rmeta = xar_path_join(td, "check.rmeta")
        res = sys_exec([rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path], "")
        xar_safe_unlink(rmeta)
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent.
# !caps: (!io !fs !exec)
def xar_validate_go(path):
    gf = xar_which_cached("gofmt", path)
    if al_equal(gf, ""):
        xar_skip("gofmt", "go syntax check", path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([gf, "-e", path], "")
        return (al_bool(al_num_eq(head(res), 0)), nth(2, res))

# Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent.
# !caps: (!io !fs !exec)
def xar_validate_erl(path, td):
    erlc = xar_which_cached("erlc", path)
    if al_equal(erlc, ""):
        xar_skip("erlc", "erlang erlc check", path)
        return (True, "SKIPPED")
    else:
        res = sys_exec([erlc, "-o", td, path], "")
        return (al_bool(al_num_eq(head(res), 0)), (nth(1, res) + nth(2, res)))

# Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
# `match`, f64, vectors, and quotes.
def xar_st_synthetic_src():
    return ("(export calc-pt)\n" + "(defstruct pt x y)\n" + "(defstruct box tag inner)\n" + "(defun-local helper-inc (x)\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + "(defun match-stmt-demo (bx)\n" + "  (match bx\n" + "    ((box 'ok (pt px py)) (fx+ px py))\n" + "    (_ 0)))\n" + "(defun calc-pt (a b s m v)\n" + "  (let ((pt1 (make-pt a b))\n" + "        (a (fx+ a 10)))\n" + "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n" + "      (let* ((fn (lambda (k) (fx+ k q)))\n" + "             (sub (slice s 0 2))\n" + "             (ch (char-code-at sub 0))\n" + "             (mv1 (map-put (make-map) 'k r))\n" + "             (has (map-has mv1 'k))\n" + "             (got (map-get mv1 'k))\n" + "             (v0 (vec-ref v 0))\n" + "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n" + "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n" + "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n" + "             (m1 (match (make-box 'ok pt1)\n" + "                   ((box 'ok (pt px py)) (fx+ px py))\n" + "                   (_ (error \"bad box\")))))\n" + "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n" + "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n")

# Strip trailing ASCII whitespace and newlines from a string.
def xar_trim_ws_end(s, i):
    if (i <= 0):
        return ""
    else:
        cc = al_at(s, al_wrap((i - 1)))
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13) or al_num_eq(cc, 32) or al_num_eq(cc, 9)):
            return xar_trim_ws_end(s, al_wrap((i - 1)))
        else:
            return al_sub(s, 0, i)

# Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout).
def xar_trim(s):
    return xar_trim_ws_end(s, al_len(s))

# Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
# execution checks.
# !caps: !exec
def xar_make_temp_dir():
    res = sys_exec(["mktemp", "-d", "/tmp/xa_render_st_XXXXXX"], "")
    if al_num_eq(head(res), 0):
        raw = nth(1, res)
        td = xar_trim_ws_end(raw, al_len(raw))
        if (al_len(td) > 0):
            return td
        else:
            return None
    else:
        return None

# Remove `skips.log` and the self-test temporary directory once all checks complete.
# !caps: (!fs-rw !exec)
def xar_rm_temp_dir(td):
    if (not (td is None)):
        return sys_exec(["/bin/rm", "-rf", "--", td], "")
    else:
        return None

# Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
# syntax and idioms.
# !caps: (!io !fs !exec)
def xar_st_synthetic(td):
    return xar_with_parsed("synthetic-all-features", forms, xar_st_synthetic_src(), (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: xar_with_py_js_check(td, "syn", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda has_pure: (lambda has_idioms: (lambda ok: xar_st_report("synthetic-all-features", ok, ("py ast.parse=0, js node--check=0, ts/rust idioms ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " pure=" + ("t" if al_truthy(has_pure) else "nil") + " idioms=" + ("t" if al_truthy(has_idioms) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))((((has_idioms if al_truthy(has_pure) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))((((xar_str_contains_p(rs_out, "pub struct ") if al_truthy(xar_str_contains_p(ts_out, "export interface ")) else None) if al_truthy(xar_str_contains_p(js_out, "function ")) else None) if al_truthy(xar_has_all(py_out, "@dataclass(frozen=True)", "match ")) else None)))((xar_has_all(js_out, "pure view (js)", "0 effectful") if al_truthy(xar_has_all(py_out, "pure view (python)", "0 effectful")) else None))))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "ts", None))))(*(xar_render_program(forms, "js", True))))(*(xar_render_program(forms, "py", True))))

# Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
# `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
# !caps: (!io !fs !exec)
def xar_st_effects_pure_by_default(td):
    src = ("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n" + "(def log-msg ((s str)) -> i64 !io (print s) 0)\n" + "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n" + "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n" + "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n")
    return xar_with_parsed("effects-pure-by-default", forms, src, (lambda py_out, _d1, _s1, ef1, _l1: (lambda js_out, _d2, _s2, _e2, _l2: (lambda ts_out, _d3, _s3, _e3, _l3: (lambda rs_out, _d4, _s4, _e4, _l4: (lambda cmp_out, _d5, _s5, ef5, _l5: xar_with_py_js_check(td, "eff", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda re_cmp: (lambda no_legacy: (lambda has_banner: (lambda has_caps: (lambda ok: xar_st_report("effects-pure-by-default", ok, ("py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " leg=" + ("t" if al_truthy(no_legacy) else "nil") + " bnr=" + ("t" if al_truthy(has_banner) else "nil") + " caps=" + ("t" if al_truthy(has_caps) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))(((((has_caps if al_truthy(has_banner) else None) if al_truthy(no_legacy) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))((((((xar_has_all(cmp_out, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn") if (not (head(re_cmp) is None)) else None) if al_truthy(xar_has_all(rs_out, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n")) else None) if al_truthy(xar_str_contains_p(ts_out, "@caps !dyn")) else None) if al_truthy(xar_has_all(js_out, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn")) else None) if al_truthy(xar_has_all(py_out, "# !caps: !io\n", "# !caps: (!io !fs-ro)\n", "# !caps: !dyn\n", "# !caps: !exec\n")) else None)))((((xar_str_contains_p(js_out, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]") if al_truthy(xar_has_all(py_out, "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]", "effects: sys-exec=1")) else None) if al_num_eq(ef5, 4) else None) if al_num_eq(ef1, 4) else None)))((al_bool((not al_truthy(xar_str_contains_p(py_out, "!IMPURE")))) and (al_bool((not al_truthy(xar_str_contains_p(js_out, "!IMPURE")))) and (al_bool((not al_truthy(xar_str_contains_p(py_out, "!pure")))) and al_bool((not al_truthy(xar_str_contains_p(js_out, "@pure")))))))))(xar_parse_lisp(cmp_out))))(*(xar_render_program(forms, "compact", None))))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "ts", None))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
# syntax-checking both.
# !caps: (!io !fs !exec)
def xar_st_mini_alien(td):
    if (not al_truthy(xar_regular_file_p("bench/mini_alien.aln"))):
        return xar_st_report("stress-mini-alien", True, "skipped (bench/mini_alien.aln not in cwd)")
    else:
        t0 = sys_time_ns()
        return xar_with_parsed("stress-mini-alien", forms, read_file("bench/mini_alien.aln"), (lambda py_out, df, _st, _imp, pyl: (lambda js_out, _df2, _st2, _imp2, jsl: (lambda dt_ms: xar_with_py_js_check(td, "mini", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda ok: xar_st_report("stress-mini-alien", ok, (("defuns=" + str(df) + " py_lines=" + str(pyl) + " js_lines=" + str(jsl) + " render_ms=" + dt_ms) if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_err=" + py_err + " js_err=" + js_err))))((js_ok if al_truthy(py_ok) else None))))(xar_format_ms((sys_time_ns() - t0))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
# and short alias ops across all 4 target languages.
# !caps: (!io !fs !exec)
def xar_st_typed_hints(td):
    src = ("(defstruct point (x i64) (y i64))\n" + "(defstruct box (val f64))\n" + "(defstruct legacy-pt (x y))\n" + "(defstruct node (tag sym) val (next any))\n" + "(struct pair-box (a i64) (b str))\n" + "(defun add-pts ((a point) (b point)) -> point\n" + "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n" + "        ((y i64) (fx+ (point-y a) (point-y b))))\n" + "    (make-point x y)))\n" + "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n" + "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n" + "         (v (f64-vec-ref fv 0)))\n" + "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n" + "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n" + "  (bind (k c) (values (len xs) (byte s 0))\n" + "    (let* ((m0 (map))\n" + "           (m1 (map \"a\" k \"b\" c))\n" + "           (m2 (put m1 \"c\" (int v)))\n" + "           (m3 (del m2 \"b\"))\n" + "           (ok (has m3 \"a\"))\n" + "           (g (get m3 \"a\"))\n" + "           (s1 (cat (sub s 0 1) (str g)))\n" + "           (x0 (at xs 0))\n" + "           (sy (sym s1)))\n" + "      (values (if ok (+ x0 g) 0) (str sy)))))\n" + "(def- local-inc ((x i64)) -> i64 (+ x 1))\n")
    return xar_with_parsed("typed-hints-all-langs", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: xar_with_py_js_check(td, "ty", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda ok: xar_st_report("typed-hints-all-langs", ok, ("py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))((((((rs_chk if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(xar_has_all(rs_out, "pub fn add_pts(a: Point, b: Point) -> Point", "pub x: i64,", "pub val: f64,", "HashMap<String, i64>", "Vec<f64>", "pub struct PairBox", "pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)", "HashMap::new()", "HashMap::from([(\"a\", k), (\"b\", c)])", "al_at(s, 0)", "(v as i64)", "g.to_string()")))(xar_has_all(ts_out, "export function addPts(a: Point, b: Point): Point", "readonly x: bigint;", "readonly val: number;", "ReadonlyMap<string, bigint>", "Float64Array", "export interface PairBox", "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]", "new Map()", "al_len(xs)")))(xar_has_all(js_out, "@param {Point}", "@returns {Point}", "new Map([[\"a\", k], [\"b\", c]])", "al_at(s, 0n)", "al_int(v)")))(xar_has_all(py_out, "def add_pts(a: Point, b: Point) -> Point:", "x: int", "val: float", "list[int]", "dict[str, int]", "list[float]", "tuple[int, str]", "y: object", "class PairBox:", "def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:", "al_at(s, 0)", "al_int(v)", "map_del(m2, \"b\")", "def local_inc(x: int) -> int:"))))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "ts", None))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Self-test verifying source-preserving compact rewriting: canonical renames, preserved
# comments/quotes, shadowing safety, size shrink, and re-parse parity.
# !caps: !io
def xar_st_compact():
    src = ("; keep-this-comment!\n" + "(defstruct pt (x i64) (y i64))\n" + "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n" + "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n" + "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n" + "    (let* ((m0 (make-map))\n" + "           (m1 (map-put m0 \"k\" (number-to-string a)))\n" + "           (g (map-get m1 \"k\"))\n" + "           (c (char-code-at s i))\n" + "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n" + "           (q '(defun string-append map-get))\n" + "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n" + "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n" + "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n" + "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n" + "                  (fx+ (string-length sub) (len msg)))))\n" + "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n")
    return xar_with_parsed("compact-rerender-roundtrip", forms, src, (lambda cmp_out, _df, _st, _imp, _ln: (lambda has_renames: (lambda has_comment: (lambda has_quote: (lambda has_f64vec: (lambda has_shadow: (lambda has_types: (lambda shrank_ok: (lambda reparsed_std: (lambda reparsed_fast: (lambda parse_ok: (lambda ok: xar_st_report("compact-rerender-roundtrip", ok, ("renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok" if al_truthy(ok) else ("renames=" + ("t" if al_truthy(has_renames) else "nil") + " comment=" + ("t" if al_truthy(has_comment) else "nil") + " quote=" + ("t" if al_truthy(has_quote) else "nil") + " f64vec=" + ("t" if al_truthy(has_f64vec) else "nil") + " shadow=" + ("t" if al_truthy(has_shadow) else "nil") + " types=" + ("t" if al_truthy(has_types) else "nil") + " shrink=" + ("t" if al_truthy(shrank_ok) else "nil") + " parse=" + ("t" if al_truthy(parse_ok) else "nil")))))((((((((parse_ok if al_truthy(shrank_ok) else None) if al_truthy(has_types) else None) if al_truthy(has_shadow) else None) if al_truthy(has_f64vec) else None) if al_truthy(has_quote) else None) if al_truthy(has_comment) else None) if al_truthy(has_renames) else None)))((al_bool((not (head(reparsed_fast) is None))) and (al_bool(al_num_eq(xar_proper_list_len(reparsed_std), 3)) and al_bool(al_num_eq(xar_proper_list_len(tail(reparsed_fast)), 3))))))(xar_parse_lisp(cmp_out)))(xa_std_parse_lisp(cmp_out)))((al_bool((al_len(cmp_out) < al_len(src))) and al_bool(al_num_eq(xar_count_lines(cmp_out), xar_count_lines(src))))))(xar_str_contains_p(cmp_out, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64")))(xar_has_all(cmp_out, "(number-to-string 5)", "(sub 1)", "(string-length sub)")))(xar_has_all(cmp_out, "(f64-vec-len fv)", "(f64-vec-ref fv 0)")))(xar_str_contains_p(cmp_out, "'(defun string-append map-get)")))(xar_str_contains_p(cmp_out, "; keep-this-comment!")))(xar_has_all(cmp_out, "(def ", "(def- ", "(struct ", "(bind ", "(map)", "(cat ", "(get ", "(number-to-string a)", "(vec-ref v 0)", "(char-code-at s i)")))(*(xar_render_compact_src(src, forms, {}))))

# Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
# and `xa-jit-sandbox` rendering across all 5 targets.
# !caps: (!io !fs !exec)
def xar_st_contracts(td):
    src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n" + "  (requires (> (vec-len xs) 0))\n" + "  (ensures (>= result 0))\n" + "  (let* ((v1 (i64-vec-make 3 1))\n" + "         (v2 (i64-vec-from-list '(1 2 3)))\n" + "         (v3 (i64-vec-set v1 0 9))\n" + "         (s1 (i64-vec-sum v3))\n" + "         (fv2 (f64-vec-set fv 0 (f64 1)))\n" + "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n" + "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n" + "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n")
    return xar_with_parsed("contracts-and-wave1", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: (lambda cmp_out, _dc, _sc, _ic, _lc: xar_with_py_js_check(td, "ctr", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda cmp_chk: (lambda ok: xar_st_report("contracts-and-wave1", ok, ("py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " cmp_chk=" + ("t" if al_truthy(cmp_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))(((((((cmp_chk if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(xar_has_all(cmp_out, "(requires (<= lo hi))", "(requires (> (vec-len xs) 0))", "(f64-vec-set ", "(f64-vecp fv)", "(ensures (>= result 0))")))(xar_has_all(rs_out, "debug_assert!((lo <= hi));", "debug_assert!(((result >= lo) && (result <= hi)));", "xs: Vec<i64>", "f64_vec_set(", "let result =")))(xar_has_all(ts_out, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "xs: bigint[]")))(xar_has_all(js_out, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "(fv instanceof Float64Array)", "@param {bigint[]} xs")))(xar_has_all(py_out, "assert (lo <= hi), \"requires\"", "assert ((result >= lo) and (result <= hi)), \"ensures\"", "return result", "xs: list[int]", "f64_vec_set(", "isinstance(fv, list)", "sum("))))(*(xar_render_compact_src(src, forms, {}))))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "ts", None))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
# `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
# !caps: (!io !fs !exec)
def xar_st_adt_and_decreases(td):
    src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit n) n)\n" + "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" + "(def sample-expr () -> Expr\n" + "  (Add (Lit 2) (Lit 3)))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    (t 0)))\n" + "(def is-lit-expr ((e Expr)) -> i64\n" + "  (+ 0 (match e\n" + "         ((Lit _) 1)\n" + "         (t 0))))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Add _ _) 1)\n" + "    (else 0)))\n" + "(def bool-t ((b bool)) -> i64\n" + "  (match b\n" + "    (t 1)\n" + "    (else 0)))\n" + "(def sum-to ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n" + "  (let* ((raw (mmap-file p))\n" + "         (ax (f64-vec-axpy a x y))\n" + "         (st (xa-jit-sandbox-stats))\n" + "         (srv (unix-listen \"/tmp/s\"))\n" + "         (cli (unix-connect \"/tmp/s\"))\n" + "         (acc (unix-accept srv))\n" + "         (ln (unix-read-line acc))\n" + "         (wr (unix-write cli \"ok\")))\n" + "    (unix-close acc)\n" + "    (unix-close cli)\n" + "    (unix-close srv)\n" + "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n")
    return xar_with_parsed("adt-and-decreases", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: (lambda cmp_out, _dc, _sc, _ic, _lc: xar_with_py_js_check(td, "adt", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda cmp_fast: (lambda cmp_chk: (lambda ok: xar_st_report("adt-and-decreases", ok, ("py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " cmp_chk=" + ("t" if al_truthy(cmp_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))(((((((cmp_chk if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))((xar_has_all(cmp_out, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)") if (not (head(cmp_fast) is None)) else None)))(xar_parse_lisp(cmp_out)))(xar_has_all(rs_out, "#[derive(Debug, Clone, PartialEq)]", "pub enum Expr", "Lit(i64),", "Add(Box<Expr>, Box<Expr>),", "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))", "_ => {", "true => {", "// decreases: n")))(xar_has_all(ts_out, "export type Expr = ", "export function Lit(", "export function Add(", "} else {", "(__xar_m === true)", "// decreases: n")))(xar_has_all(js_out, "@typedef", "function Lit(n)", "function Add(a, b)", "} else {", "(__xar_m === true)", "// decreases: n", "mmapFile(", "f64VecAxpy(")))(xar_has_all(py_out, "@dataclass(frozen=True)", "class Lit:", "class Add:", "Expr = Lit | Add", "case _:", "case True:", "(1 if isinstance(", "# decreases: n", "assert (n >= 0), \"requires\"", "assert (result >= 0), \"ensures\"", "mmap_file(", "f64_vec_axpy(", "xa_jit_sandbox_stats(", "unix_listen(", "effects: xa-jit-call=1, io=9"))))(*(xar_render_compact_src(src, forms, {}))))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "ts", None))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
# JS/TS `_tag`, comment `*/`/newline sanitization, and `_xa_m0` hygiene.
# !caps: (!io !fs !exec)
def xar_st_security_fixes(td):
    src = ("(data Opt (None) (Some (val i64)))\n" + "(data TagNode (Leaf (tag sym)) (EmptyVal))\n" + "(def opt-or ((o Opt) (d i64)) -> i64\n" + "  (match o (None d) ((Some v) v)))\n" + "(def mk-none () -> Opt None)\n" + "(def mk-empty-tag () -> TagNode EmptyVal)\n" + "(def match-tag ((n TagNode)) -> sym\n" + "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n" + "(def cmt-safe ((s str) (n i64)) -> i64\n" + "  (requires (equal s \"*/ alert(1) /*\"))\n" + "  (decreases \"a\\nb\")\n" + "  n)\n" + "(def py-sym-match ((_g0 i64) (x any)) -> i64\n" + "  (match x ('ok _g0) (_ 0)))\n")
    return xar_with_parsed("security-fixes", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: xar_with_py_js_check(td, "sec", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda san_nl: (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda ok: xar_st_report("security-fixes", ok, ("0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))((((((rs_chk if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(xar_has_all(rs_out, "Opt::None", "pub enum TagNode", "TagNode::EmptyVal =>", "// decreases: \"a\\nb\"")))((al_bool((not al_truthy(xar_str_contains_p(ts_out, "*/ alert(1)")))) if al_truthy(xar_has_all(ts_out, "return None();", "export type TagNode =", "return EmptyVal();", "{ _tag: \"Leaf\"; tag:", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)")) else None)))((al_bool((not al_truthy(xar_str_contains_p(js_out, "*/ alert(1)")))) if al_truthy(xar_has_all(js_out, "return None();", "=== \"None\"", "_tag: \"Leaf\", tag", "return EmptyVal();", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)")) else None)))((xar_has_all(py_out, "return None_()", "case None_():", "class EmptyVal:", "TagNode = Leaf | EmptyVal", "return EmptyVal()", "case EmptyVal():", "_xa_m0", "# decreases: \"a\\nb\"") if al_truthy(san_nl) else None)))(al_equal(xar_sanitize_comment("a\nb*/c", True), "a b* /c"))))(*(xar_render_program_src(src, forms, "rust", None))))(*(xar_render_program_src(src, forms, "ts", None))))(*(xar_render_program_src(src, forms, "js", None))))(*(xar_render_program_src(src, forms, "py", None))))

# Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
# `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
# !caps: (!io !fs !exec)
def xar_st_sprint234(td):
    src = ("(data (Option a) (None) (Some (val a)))\n" + "(data (Result a e) (Ok (val a)) (Err (err e)))\n" + "(struct (Box a) (val a))\n" + "(data Msg (Ping (n i64)))\n" + "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n" + "  (Some x))\n" + "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (match o\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some v) 0)\n" + "    (None 0)))\n" + "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" + "  (funcall f x))\n" + "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n" + "  (with-arena\n" + "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n" + "      (let ((d (f32-vec-dot a tmp))\n" + "            (s1 (i32-vec-sum b))\n" + "            (idx (u8-vec-find c 65 0)))\n" + "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n" + "(def check-res ((r (Result i64 str))) -> i64\n" + "  (match r\n" + "    ((Ok v) :when (> v 10) v)\n" + "    ((Ok v) (unwrap-pos (Some v)))\n" + "    ((Err _) -1)))\n" + "(def guard-fall ((x i64)) -> i64\n" + "  (match x\n" + "    (n :when (> n 5) n)\n" + "    (_ 0)))\n" + "(def wait-msg () -> i64\n" + "  (recv-match\n" + "    ((Ping v) :when (> v 0) v)\n" + "    ((:after 50) 0)))\n" + "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n" + "  (par-let (((a i64) (force (future 10)))\n" + "            (b (if (futurep (future 1)) 1 0)))\n" + "    (let ((ys (pmap-vec f xs)))\n" + "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n" + "(module Geo\n" + "  (export norm2)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (+ (ex/helper x) 1)))\n")
    return xar_with_parsed("sprint234", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: (lambda cmp_src, _d5, _s5, _i5, _l5: (lambda cmp_ast, _d6, _s6, _i6, _l6: xar_with_py_js_check(td, "sp234", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda re_src: (lambda re_ast: (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda cmp_chk: (lambda ok: xar_st_report("sprint234", ok, ("py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " cmp_chk=" + ("t" if al_truthy(cmp_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))(((((((cmp_chk if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))((((xar_has_all(cmp_ast, "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", ":when", "(with-arena", "(par-let", "(pmap-vec", "(pfold", "(recv-match", "(module geo") if al_truthy(xar_has_all(cmp_src, "(Option a)", "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", "(x i64 (> x 0))", "-> (i64 (>= result 0))", ":when", "(with-arena", "(par-let", "(recv-match", "(module Geo")) else None) if (not (head(re_ast) is None)) else None) if (not (head(re_src) is None)) else None)))(xar_has_all(rs_out, "pub enum Option<A>", "pub struct Box<A>", "Option<i64>", "Result<i64, String>", "// !caps: !dyn", "if (v > 0) =>", "pub mod geo", "ex::helper", "// par-let", "pmap_vec", "Vec<f32>")))(xar_has_all(ts_out, "type Option<A> =", "type Result<A, E> =", "interface Box<A>", "Option<bigint>", "Result<bigint, string>", "@caps !dyn", "namespace geo", "ex.helper", "// par-let", "pmapVec", "Float32Array")))((al_bool((not al_truthy(xar_str_contains_p(js_out, "@pure")))) if al_truthy(xar_has_all(js_out, "f32VecDot", "@caps (!io !fs-ro)", "@caps !dyn", "with-arena", "// par-let", "pmapVec", "pfold", "recv-match", "ex.helper", "&&")) else None)))((al_bool((not al_truthy(xar_str_contains_p(py_out, "!pure")))) if al_truthy(xar_has_all(py_out, "Generic[A]", "Option[int]", "Result[int, str]", "f32_vec_dot", "if (v > 0):", "if (n > 5):", "# with-arena", "# par-let", "pmap_vec", "pfold", "futurep", "force(future(10))", "# recv-match", "pure view (python)", "2 effectful", "# !caps: (!io !fs-ro)", "# !caps: !dyn", "ex.helper", "!unique")) else None)))(xar_parse_lisp(cmp_ast)))(xar_parse_lisp(cmp_src))))(*(xar_render_program(forms, "compact", None))))(*(xar_render_compact_src(src, forms, None))))(*(xar_render_program_src(src, forms, "rust", None))))(*(xar_render_program_src(src, forms, "ts", None))))(*(xar_render_program_src(src, forms, "js", None))))(*(xar_render_program_src(src, forms, "py", None))))

# Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
# truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
def xar_st_fid_src():
    return ("(def foo-bar (x) (+ x 1))\n" + "(def foo_bar (x) (+ x 1000))\n" + "(def a? (x) x)\n" + "(def a-p (x) x)\n" + "(def class (x) x)\n" + "(def class_ (x) x)\n" + "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n" + "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n" + "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n" + "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n" + "(def truthy (x) (if x 'yes 'no))\n" + "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n" + "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n" + "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n" + "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n" + "(def big () 100000000000000000000)\n")

# Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
# parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
# !caps: (!io !fs !exec)
def xar_st_fidelity(td):
    return xar_with_parsed("render-fidelity", forms, xar_st_fid_src(), (lambda py, _d1, _s1, _i1, _l1: (lambda js, _d2, _s2, _i2, _l2: (lambda ts, _d3, _s3, _i3, _l3: (lambda rs, _d4, _s4, _i4, _l4: xar_with_py_js_check(td, "fid", py, js, py_ok, py_err, js_ok, js_err, (lambda m_py: (lambda m_js: (lambda m_rs: (lambda d_py: (lambda d_js: (lambda d_ts: (lambda d_rs: (lambda l_rs: (lambda l_py: (lambda t_py: (lambda t_js: (lambda t_ts: (lambda e_js: (lambda e_py: (lambda i_all: (lambda w_all: (lambda b_all: (lambda ok: xar_st_report("render-fidelity", ok, ("injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " mangle=" + ("t" if al_truthy(m_py) else "nil") + ("t" if al_truthy(m_js) else "nil") + ("t" if al_truthy(m_rs) else "nil") + " div=" + ("t" if al_truthy(d_py) else "nil") + ("t" if al_truthy(d_js) else "nil") + ("t" if al_truthy(d_ts) else "nil") + ("t" if al_truthy(d_rs) else "nil") + " let=" + ("t" if al_truthy(l_rs) else "nil") + ("t" if al_truthy(l_py) else "nil") + " truthy=" + ("t" if al_truthy(t_py) else "nil") + ("t" if al_truthy(t_js) else "nil") + ("t" if al_truthy(t_ts) else "nil") + " eq=" + ("t" if al_truthy(e_js) else "nil") + ("t" if al_truthy(e_py) else "nil") + " at=" + ("t" if al_truthy(i_all) else "nil") + " wrap=" + ("t" if al_truthy(w_all) else "nil") + " big=" + ("t" if al_truthy(b_all) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))(((((((((((((((((((b_all if al_truthy(w_all) else None) if al_truthy(i_all) else None) if al_truthy(e_py) else None) if al_truthy(e_js) else None) if al_truthy(t_ts) else None) if al_truthy(t_js) else None) if al_truthy(t_py) else None) if al_truthy(l_py) else None) if al_truthy(l_rs) else None) if al_truthy(d_rs) else None) if al_truthy(d_ts) else None) if al_truthy(d_js) else None) if al_truthy(d_py) else None) if al_truthy(m_rs) else None) if al_truthy(m_js) else None) if al_truthy(m_py) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(((xar_str_contains_p(rs, "bigint(\"100000000000000000000\")") if al_truthy(xar_str_contains_p(py, "return 100000000000000000000")) else None) if al_truthy(xar_str_contains_p(js, "100000000000000000000n")) else None)))((((xar_str_contains_p(ts, "al_wrap((-a))") if al_truthy(xar_str_contains_p(rs, "al_wrap((a << 3))")) else None) if al_truthy(xar_str_contains_p(js, "al_wrap((a * a))")) else None) if al_truthy(xar_has_all(py, "al_wrap((a + 1))", "def al_wrap(x)")) else None)))(((((xar_str_contains_p(py, "v[1]") if al_truthy(xar_str_contains_p(js, "al_vec_ref(v, 1n)")) else None) if al_truthy(xar_str_contains_p(rs, "al_vec_ref(v, -2)")) else None) if al_truthy(xar_str_contains_p(js, "al_at(v, -1n)")) else None) if al_truthy(xar_str_contains_p(py, "al_at(v, -1)")) else None)))(xar_has_all(py, "al_eq(a, b)", "def al_eq(a, b)")))(xar_has_all(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)")))(xar_str_contains_p(ts, "al_truthy(x)")))((al_bool((not al_truthy(xar_str_contains_p(js, "if (x)")))) if al_truthy(xar_has_all(js, "if (al_truthy(x))", "const al_truthy =")) else None)))((al_bool((not al_truthy(xar_str_contains_p(py, "if x:")))) if al_truthy(xar_has_all(py, "if al_truthy(x):", "def al_truthy(x)", "al_truthy(a)", "al_or(", "((a < 1) and al_truthy(g(b)))")) else None)))(xar_has_all(py, "x_2 = y", "y_2 = x", "x_2 = 2")))(xar_has_all(rs, "let x_2 = y;", "let y_2 = x;")))((al_bool((not al_truthy(xar_str_contains_p(rs, "(a / b)")))) if al_truthy(xar_has_all(rs, "al_div(a, b)", "al_mod(a, b)", "fn al_div(a: i64, b: i64)", "(if (a == 1) { 42 } else { None })")) else None)))(xar_has_all(ts, "al_div(a, b)", "function al_mod(a: any, b: any)")))(((al_bool((not al_truthy(xar_str_contains_p(js, "(a / b)")))) and al_bool((not al_truthy(xar_str_contains_p(js, "(a % b)"))))) if al_truthy(xar_has_all(js, "al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)")) else None)))(xar_has_all(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))")))(xar_has_all(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x")))(xar_has_all(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)")))(xar_has_all(py, "def foo_bar(x)", "def foo_bar_2(x)", "foo_bar_2(1)", "def a_p_2(x)", "def class__2(x)"))))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "ts", None))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
# rewritten to non-equivalent polymorphic aliases.
def xar_st_cf_kept(o):
    return xar_has_all(o, "(number-to-string a)", "(symbol-to-string a)", "(string-length s)", "(vec-ref a 0)", "(char-code-at s 0)", "(map-put a b 1)", "(vec-set a 0 1)", "(string-to-number s)", "(f64->str a)", "(f64->int a)", "(string-to-symbol s)", "(map-len a)", "(vec-len a)")

# Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
# `map-get`/`has`/`del`) still canonicalize.
def xar_st_cf_safe(o):
    return xar_has_all(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)")

# Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
# exact aliases, and respect pattern-bound shadowing.
# !caps: !io
def xar_st_compact_fidelity():
    src = ("(def f (a b s)\n" + "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n" + "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n" + "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n" + "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n" + "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n")
    return xar_with_parsed("compact-fidelity", forms, src, (lambda out, _d, _s, _i, _l: (lambda out2, _d2, _s2, _i2, _l2: (lambda ok: xar_st_report("compact-fidelity", ok, ("typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize" if al_truthy(ok) else ("src-rewriter=" + out + " ast-rewriter=" + out2))))((((((xar_str_contains_p(out2, "(substring \"ab\" 0 1)") if al_truthy(xar_str_contains_p(out, "(substring \"ab\" 0 1)")) else None) if al_truthy(xar_st_cf_safe(out2)) else None) if al_truthy(xar_st_cf_safe(out)) else None) if al_truthy(xar_st_cf_kept(out2)) else None) if al_truthy(xar_st_cf_kept(out)) else None)))(*(xar_render_compact(forms, "", {}))))(*(xar_render_compact_src(src, forms, {}))))

# Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
# generic-arity vs refinement return-type disambiguation.
# !caps: (!io !fs !exec)
def xar_st_mod_scope_and_refinements(td):
    src = ("(struct Point (x i64) (y i64))\n" + "(struct (Box a) (val a))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n" + "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n" + "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n" + "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n" + "(module Alpha\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 1))\n" + "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n" + "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n" + "(module Beta\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 10))\n" + "  (def use-beta ((x i64)) -> i64 (helper x)))\n" + "(module foo-bar (export k) (def k () -> i64 1))\n" + "(module foo_bar (export k) (def k () -> i64 2))\n" + "(import Alpha :as al)\n" + "(import Beta :only (helper))\n" + "(import ExtMod :only (extfn))\n" + "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n")
    return xar_with_parsed("mod-scope-and-refinements", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: (lambda cmp_ast, _d5, _s5, _i5, _l5: xar_with_py_js_check(td, "r3m2h1", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda py_chk: (lambda js_chk: (lambda ts_rs_cmp_chk: (lambda ok: xar_st_report("mod-scope-and-refinements", ok, ("inline module scoping (py/js) & generic-arity refinements ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " trc=" + ("t" if al_truthy(ts_rs_cmp_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))(((((ts_rs_cmp_chk if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(((xar_has_all(cmp_ast, "-> (box (option i64))", "-> (point (> (point-x result) 0))", "-> (list (not (null result)))") if al_truthy(xar_has_all(rs_out, "Box<Option<i64>>", "pub mod foo_bar", "pub mod foo_bar_2", "use crate::alpha as al;", "debug_assert!((point_x(result) > 0));")) else None) if al_truthy(xar_has_all(ts_out, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;")) else None)))(((al_bool((not al_truthy(xar_str_contains_p(js_out, "// import alpha")))) and al_bool((not al_truthy(xar_str_contains_p(js_out, "// import beta"))))) if al_truthy(xar_has_all(js_out, "@returns {Box<Option<bigint>>}", "@ensures (pointX(result) > 0n)", "@ensures (!(result === null))", "function alpha__helper(", "function beta__helper(", "class Alpha__Tag", "class Beta__Tag", "alpha__helper(5n)", "beta__helper(5n)", "// import extmod (extfn)")) else None)))(((al_bool((not al_truthy(xar_str_contains_p(py_out, "import alpha")))) and al_bool((not al_truthy(xar_str_contains_p(py_out, "from beta import"))))) if al_truthy(xar_has_all(py_out, "def use_box_opt(x: int) -> Box[Option[int]]:", "def use_box_ref(x: int) -> Box[int]:", "def use_point_ref(x: int) -> Point:", "assert (point_x(result) > 0), \"ensures\"", "assert (not (result is None)), \"ensures\"", "assert (box_val(result) > 0), \"ensures\"", "def alpha__helper(", "def beta__helper(", "class Alpha__Tag:", "class Beta__Tag:", "class Alpha__MakeTag:", "class Beta__MakeTag:", "alpha__helper(5)", "beta__helper(5)", "return beta__helper(x)", "from extmod import extfn")) else None))))(*(xar_render_program(forms, "compact", None))))(*(xar_render_program_src(src, forms, "rust", None))))(*(xar_render_program_src(src, forms, "ts", None))))(*(xar_render_program_src(src, forms, "js", None))))(*(xar_render_program_src(src, forms, "py", None))))

# Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
# Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
# match patterns, and non-literal symbol tokens.
def xar_st_float_src():
    return ("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n" + "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n" + "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n" + "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n" + "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n")

# f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
# literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
# !caps: (!io !fs !exec)
def xar_st_float_literals(td):
    pres = xar_parse_lisp(xar_st_float_src())
    if (head(pres) is None):
        return xar_st_report("float-literals", None, tail(pres))
    else:
        forms = tail(pres)
        py, _d1, _s1, _i1, _l1 = xar_render_program(forms, "py", None)
        js, _d2, _s2, _i2, _l2 = xar_render_program(forms, "js", None)
        ts, _d3, _s3, _i3, _l3 = xar_render_program(forms, "ts", None)
        rs, _d4, _s4, _i4, _l4 = xar_render_program(forms, "rust", None)
        return xar_st_float_check(td, py, js, ts, rs)

# Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
# literal rendering and non-literal symbol preservation.
# !caps: (!io !fs !exec)
def xar_st_float_check(td, py, js, ts, rs):
    pyp = xar_path_join(td, "fl.py")
    jsp = xar_path_join(td, "fl.js")
    write_file(pyp, py)
    write_file(jsp, js)
    py_ok, py_err = xar_validate_py(pyp)
    js_ok, js_err = xar_validate_js(jsp)
    pyb = xar_which_cached("python3", td)
    nodeb = xar_which_cached("node", td)
    pr = ((xar_skip("python3", "float-literals python execution", pyp), [0, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(plain())\n")))
    jr = ((xar_skip("node", "float-literals node execution", jsp), [0, "1.5,1e+22,5e-324,0.1,100000,0.25", ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log(plain().join(\",\"));\n")))
    txt_ok = (((((((((((xar_str_contains_p(rs, "1.5 =>") if al_truthy(xar_str_contains_p(rs, "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,")) else None) if al_truthy(xar_str_contains_p(rs, "(3.14159 * (r * r))")) else None) if al_truthy(xar_str_contains_p(ts, "-0.0")) else None) if al_truthy(xar_str_contains_p(ts, "(3.14159 * (r * r))")) else None) if al_truthy(xar_str_contains_p(js, "(__xar_m === 1.5)")) else None) if al_truthy(xar_str_contains_p(js, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,")) else None) if al_truthy(xar_str_contains_p(js, "(3.14159 * (r * r))")) else None) if al_truthy(xar_str_contains_p(py, "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")")) else None) if al_truthy(xar_str_contains_p(py, "al_equal(__xar_m, 1.5)")) else None) if al_truthy(xar_str_contains_p(py, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]")) else None) if al_truthy(xar_str_contains_p(py, "(3.14159 * (r * r))")) else None)
    run_ok = (al_bool(al_num_eq(head(pr), 0)) and (al_equal(xar_trim(head(tail(pr))), "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") and (al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), "1.5,1e+22,5e-324,0.1,100000,0.25"))))
    ok = (((run_ok if al_truthy(txt_ok) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)
    xar_safe_unlink(pyp)
    xar_safe_unlink(jsp)
    return xar_st_report("float-literals", ok, ("f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols" if al_truthy(ok) else ("txt=" + ("t" if al_truthy(txt_ok) else "nil") + " run=" + ("t" if al_truthy(run_ok) else "nil") + " py_err=" + py_err + " js_err=" + js_err + " py=" + xar_trim(head(tail(pr))) + " js=" + xar_trim(head(tail(jr))) + "\n" + py)))

# JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
# and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
# !caps: (!io !fs !exec)
def xar_st_js_ints(td):
    src = ("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n" + "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)" + " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)" + " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)" + " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))" + " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")" + " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n" + "(def bad () (+ 1 1.5))\n" + "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("js-integers", None, tail(pres))
    else:
        forms = tail(pres)
        js, _a, _b, _c, _d = xar_render_program(forms, "js", None)
        ts, _a2, _b2, _c2, _d2 = xar_render_program(forms, "ts", None)
        nodeb = xar_which_cached("node", td)
        want = "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30"
        jr = ((xar_skip("node", "js-integers execution", (td + "/x")), [0, want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n" + "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n")))
        ok = ((((xar_str_contains_p(ts, "bigint") if al_truthy(xar_str_contains_p(js, "integer model: every Alien integer is a BigInt")) else None) if al_truthy(xar_str_contains_p(js, "9007199254740993n")) else None) if al_equal(xar_trim(head(tail(jr))), want) else None) if al_num_eq(head(jr), 0) else None)
        return xar_st_report("js-integers", ok, ("js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws" if al_truthy(ok) else ("js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)))))

# Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
# confirming a `nil` `case` key never matches.
# !caps: (!io !fs !exec)
def xar_st_bytes_case(td):
    src = ("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n" + "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n" + "(def cm (x) (case x (nil 0) (else 3)))\n")
    return xar_with_parsed("bytes-and-nil-case", forms, src, (lambda py, _a, _b, _c, _d: (lambda js, _a2, _b2, _c2, _d2: (lambda rs, _a3, _b3, _c3, _d3: (lambda pyb: (lambda nodeb: (lambda pr: (lambda jr: (lambda ok: xar_st_report("bytes-and-nil-case", ok, ("py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches" if al_truthy(ok) else ("py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr))))))((((((((xar_str_contains_p(rs, "approximate: byte-string sub") if (not al_truthy(xar_str_contains_p(rs, "None =>"))) else None) if (not al_truthy(xar_str_contains_p(js, "case null"))) else None) if (not al_truthy(xar_str_contains_p(py, "case None"))) else None) if al_equal(xar_trim(head(tail(jr))), "6,195,195,3 9 3 1 1 9") else None) if al_num_eq(head(jr), 0) else None) if al_equal(xar_trim(head(tail(pr))), "[6, 195, 195, 3] 9 3 1 1 9") else None) if al_num_eq(head(pr), 0) else None)))(((xar_skip("node", "bytes-and-nil-case javascript execution", (td + "/x")), [0, "6,195,195,3 9 3 1 1 9", ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n")))))(((xar_skip("python3", "bytes-and-nil-case python execution", (td + "/x")), [0, "[6, 195, 195, 3] 9 3 1 1 9", ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n")))))(xar_which_cached("node", td)))(xar_which_cached("python3", td)))(*(xar_render_program(forms, "rust", None))))(*(xar_render_program(forms, "js", None))))(*(xar_render_program(forms, "py", None))))

# Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
# defs and deduplicate across all 4 targets.
# !caps: (!io !fs !exec)
def xar_st_shadowing(td):
    src = ("(def g () 10)\n" + "(def- h () 5)\n" + "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n" + "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n" + "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n" + "(def f3 (g) (+ g 1))\n" + "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n" + "(module ShMod\n" + "  (export mg mf)\n" + "  (def mg () 10)\n" + "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n" + "(import ShMod)\n" + "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n")
    return xar_with_parsed("shadowing-dedup", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: xar_with_py_js_check(td, "shad", py_out, js_out, py_ok, py_err, js_ok, js_err, (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda ok: xar_st_report("shadowing-dedup", ok, ("top-level/module def shadowing & Rust let dedup ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))((((((rs_chk if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(((al_bool((not al_truthy(xar_str_contains_p(rs_out, "par_let(x(")))) and al_bool((not al_truthy(xar_str_contains_p(rs_out, "let mg = 20;"))))) if al_truthy(xar_has_all(rs_out, "let g_2 = 20;", "let y = (g() + 1);", "(g_2 + y)", "let h_2 = 20;", "let x_2 = 20;", "let y = (x + 1);", "pub fn f3(g: Val)", "let mg_2 = 20;")) else None)))(((al_bool((not al_truthy(xar_str_contains_p(ts_out, "parLet(x(")))) and al_bool((not al_truthy(xar_str_contains_p(ts_out, "const mg = 20n;"))))) if al_truthy(xar_has_all(ts_out, "const g_2 = 20n;", "const y = (g() + 1n);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g: unknown)", "const mg_2 = 20n;")) else None)))((al_bool((not al_truthy(xar_str_contains_p(js_out, "parLet(x(")))) if al_truthy(xar_has_all(js_out, "const g_2 = 20n;", "const y = (g() + 1n);", "return (g_2 + y);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g)", "const mg_2 = 20n;")) else None)))((al_bool((not al_truthy(xar_str_contains_p(py_out, "par_let(x(")))) if al_truthy(xar_has_all(py_out, "g_2 = 20", "y = (g() + 1)", "return (g_2 + y)", "h_2 = 20", "x_2 = 20", "def f3(g):", "def mf_imp():", "mg_2 = 20")) else None))))(*(xar_render_program_src(src, forms, "rust", None))))(*(xar_render_program_src(src, forms, "ts", None))))(*(xar_render_program_src(src, forms, "js", None))))(*(xar_render_program_src(src, forms, "py", None))))

# Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
# in JS/Rust, compact preservation, and bad-step rejection.
# !caps: (!io !fs !exec)
def xar_st_thread_last(td):
    src = ("(def inc (x) (+ x 1))\n" + "(def g (a b) (+ a b))\n" + "(def h (a b) (- a b))\n" + "(def demo () (->> 5 inc (- 20) inc))\n" + "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n" + "(print (demo))\n" + "(print (ord))\n")
    return xar_with_parsed("thread-last-render", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda rs_out, _d3, _s3, _i3, _l3: (lambda cmp_out: (lambda py_p: (lambda _w: (lambda pyb: (lambda pr: (lambda _u: (lambda py_ok: (lambda js_chk: (lambda rs_chk: (lambda cmp_chk: (lambda bad_chk: (lambda ok: xar_st_report("thread-last-render", ok, ("py=15,1,2,3,85 js/rs/compact/bad-step ok" if al_truthy(ok) else ("py=" + xar_trim(nth(1, pr)) + " js=" + ("t" if al_truthy(js_chk) else "nil") + " rs=" + ("t" if al_truthy(rs_chk) else "nil") + " cmp=" + ("t" if al_truthy(cmp_chk) else "nil") + " bad=" + ("t" if al_truthy(bad_chk) else "nil")))))(((((bad_chk if al_truthy(cmp_chk) else None) if al_truthy(rs_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_ok) else None)))((al_bool((not al_truthy(xar_thread_step_ok_p(42)))) and (al_bool((not al_truthy(xar_thread_step_ok_p(True)))) and (al_bool((not al_truthy(xar_thread_step_ok_p([True, 1])))) and (al_bool((not al_truthy(xar_thread_step_ok_p([None, 2])))) and (al_bool((not al_truthy(xar_thread_step_ok_p([42, 2])))) and al_bool((not al_truthy(xar_thread_step_ok_p([sym("let"), [[sym("x"), 1]], sym("x")])))))))))))(xar_str_contains_p(cmp_out, "(->> 5 inc (- 20) inc)")))(xar_has_all(rs_out, "__th_1", "inc(")))(xar_has_all(js_out, "__th_1", "inc(")))((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(nth(1, pr)), "15\n1\n2\n3\n85"))))(xar_safe_unlink(py_p)))(((xar_skip("python3", "thread-last-render python execution", (td + "/x")), [0, "15\n1\n2\n3\n85", ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, py_p], ""))))(xar_which_cached("python3", td)))(write_file(py_p, py_out)))(xar_path_join(td, "th.py")))(xar_compact_src_rewrite(src, forms)))(*(xar_render_program_src(src, forms, "rust", None))))(*(xar_render_program_src(src, forms, "js", None))))(*(xar_render_program_src(src, forms, "py", None))))

# ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
# renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
# with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
# Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
# comments, and malformed inputs) for reader-parity testing.
def xar_rc_snippets():
    return ["(def f (x) (+ x 1) '|;| (+ x 1000))", "(def zz () '|nil)|) (def y () 1)", "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5", "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q", "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)", "(a", "\"abc", "(a |b)", ")", "#(a . b)", "'", "(a '(", "|"]

# Check that two parsed ASTs are structurally equal and format identically via `format-program`.
def xar_rc_same(a, b):
    return (al_equal(a, b) and al_equal(format_program(a), format_program(b)))

# Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
# yields the exact adapted AST.
# !caps: !try
def xar_rc_check(txt):
    b = xa_try((lambda : parse_lisp(txt)))
    m = xar_parse_lisp(txt)
    if al_eq(al_at(b, 0), sym("ok")):
        if (head(m) is None):
            return "tool rejects input the compiler accepts"
        elif al_truthy(xar_rc_same(xar_vl(al_at(b, 1)), tail(m))):
            return None
        else:
            return "AST differs from the compiler's reader"
    elif al_truthy(head(m)):
        return "tool accepts input the compiler rejects"
    else:
        return None

# Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
# mismatch or nil.
# !caps: !try
def xar_rc_check_all(items, i):
    if (items is None):
        return None
    else:
        e = xar_rc_check(head(items))
        if (e is None):
            return xar_rc_check_all(tail(items), al_wrap((i + 1)))
        else:
            return ("snippet " + str(i) + ": " + e)

# Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory.
# !caps: !fs-ro
def xar_rc_corpus_path():
    if (not (sys_stat("tests/reader_corpus.aln") is None)):
        return "tests/reader_corpus.aln"
    elif (not (sys_stat("../tests/reader_corpus.aln") is None)):
        return "../tests/reader_corpus.aln"
    else:
        return None

# names defined by "def NAME(" lines of a python rendering
def xar_rc_py_def_names(py: str, i: int, n: int, acc: XarStrList) -> XarStrList:
    p = string_find(py, "\ndef ", i)
    if (p < 0):
        return reverse(acc)
    else:
        q = string_find(py, "(", al_wrap((p + 5)))
        if (q < 0):
            return reverse(acc)
        else:
            return xar_rc_py_def_names(py, q, n, cons(al_sub(py, al_wrap((p + 5)), q), acc))

# Return true when all rendered Python `def` names in a list are pairwise distinct.
def xar_rc_distinct_p(names: XarStrList, seen: XarStrSet) -> bool:
    if (names is None):
        return True
    elif (head(names) in seen):
        return None
    else:
        return xar_rc_distinct_p(tail(names), map_put(seen, head(names), True))

# Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
# `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
# !caps: (!io !fs !exec !try)
def xar_st_reader_parity(td):
    e1 = xar_rc_check_all(xar_rc_snippets(), 0)
    cp = xar_rc_corpus_path()
    src = (None if (cp is None) else read_file(cp))
    e2 = (None if (src is None) else xar_rc_check(src))
    pres = (cons(True, None) if (src is None) else xar_parse_lisp(src))
    forms = tail(pres)
    clash_src = "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n"
    cres = xar_parse_lisp(clash_src)
    if (cp is None):
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
    else:
        print((("[PASS] " if (e2 is None) else "[FAIL] ") + "reader-corpus " + cp + ("" if (e2 is None) else (": " + e2))))
    ok1 = al_bool((e1 is None))
    ok2 = al_bool((e2 is None))
    print((("[PASS] " if al_truthy(ok1) else "[FAIL] ") + "reader-snippets" + ("" if al_truthy(ok1) else (": " + e1))))
    cpy, _a, _b, _c, _d = xar_render_program(tail(cres), "py", None)
    names = xar_rc_py_def_names(("\n" + cpy), 0, al_len(cpy), None)
    ok3 = (xar_rc_distinct_p(names, {}) if al_num_eq(al_len(names), 5) else None)
    print((("[PASS] " if al_truthy(ok3) else "[FAIL] ") + "mangled-names-distinct (|a b| a_b |a-b| |a;b|): " + format_sexp(names)))
    if (src is None):
        return (ok3 if al_truthy(ok1) else None)
    else:
        py, _a1, _b1, _c1, _d1 = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program(forms, "ts", None)
        rs, _a4, _b4, _c4, _d4 = xar_render_program(forms, "rust", None)
        cmp = xar_compact_src_rewrite(src, forms)
        cmp_ast = xar_parse_lisp(cmp)
        ok4 = (xar_rc_same(tail(cmp_ast), forms) if al_truthy(head(cmp_ast)) else None)
        pyp = xar_path_join(td, "rc.py")
        jsp = xar_path_join(td, "rc.js")
        write_file(pyp, py)
        write_file(jsp, js)
        py_ok, py_err = xar_validate_py(pyp)
        js_ok, js_err = xar_validate_js(jsp)
        all = (((((((((((xar_str_contains_p(ts, "(x + 1000n)") if al_truthy(xar_str_contains_p(rs, "(x + 1000)")) else None) if al_truthy(xar_str_contains_p(js, "(x + 1000n)")) else None) if al_truthy(xar_str_contains_p(py, "(x + 1000)")) else None) if al_truthy(xar_str_contains_p(py, "sym(\"a b\")")) else None) if al_truthy(xar_str_contains_p(py, "sym(\";\")")) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None) if al_truthy(ok4) else None) if al_truthy(ok3) else None) if al_truthy(ok2) else None) if al_truthy(ok1) else None)
        xar_safe_unlink(pyp)
        xar_safe_unlink(jsp)
        return xar_st_report("reader-render-corpus", all, ("corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept" if al_truthy(all) else ("compact=" + ("t" if al_truthy(ok4) else "nil") + " py_err=" + py_err + " js_err=" + js_err + "\n" + py)))

# Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
# Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
# !caps: !io
def xar_st_render_py(src: str):
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return cons(None, tail(pres))
    else:
        py, _a, _b, _c, _d = xar_render_program(tail(pres), "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(tail(pres), "js", None)
        rs, _a3, _b3, _c3, _d3 = xar_render_program(tail(pres), "rust", None)
        return cons(True, [py, js, rs])

# Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
# compare stdout against expected output.
# !caps: (!io !fs !exec)
def xar_st_run_py(td, label, py, tail_2, want):
    pyb = xar_which_cached("python3", td)
    if al_equal(pyb, ""):
        xar_skip("python3", label, (td + "/x"))
        return True
    else:
        r = sys_exec([pyb, "-"], (py + "\n" + tail_2 + "\n"))
        return (al_bool(al_num_eq(head(r), 0)) and al_equal(xar_trim(head(tail(r))), want))

# Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
# literals, and non-UTF-8 byte escaping across Py/JS/Rust.
# !caps: (!io !fs !exec)
def xar_st_fix3(td):
    r1 = xar_st_render_py(("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n" + "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"))
    r2 = xar_st_render_py(("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n" + "(def q () 'a)\n" + "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"))
    r3 = xar_st_render_py("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n")
    r4 = xar_st_render_py(("(def main () (len \"a" + bytes_byte(255) + "b" + bytes_byte(128) + "\"))\n(def u () \"caf" + bytes_byte(195) + bytes_byte(169) + "\")\n"))
    ok1 = (((((xar_st_run_py(td, "slash-binders python execution", head(tail(r1)), "print(main())", "[6, 3, 100]") if (not al_truthy(xar_str_contains_p(nth(3, r1), "a::b"))) else None) if (not al_truthy(xar_str_contains_p(nth(2, r1), "a.b"))) else None) if (not al_truthy(xar_str_contains_p(head(tail(r1)), "c.d"))) else None) if (not al_truthy(xar_str_contains_p(head(tail(r1)), "a.b"))) else None) if al_truthy(head(r1)) else None)
    ok2 = (((((((xar_st_run_py(td, "shadowed-builtins python execution", head(tail(r2)), "sym = lambda s: s\nprint(main())", "73") if (not al_truthy(xar_str_contains_p(head(tail(r2)), "al_len"))) else None) if al_truthy(xar_str_contains_p(nth(3, r2), "len_2(2)")) else None) if al_truthy(xar_str_contains_p(nth(2, r2), "len_2(2n)")) else None) if al_truthy(xar_str_contains_p(head(tail(r2)), "return sym(\"a\")")) else None) if (not al_truthy(xar_str_contains_p(head(tail(r2)), "string_to_symbol"))) else None) if al_truthy(xar_str_contains_p(head(tail(r2)), "sym_2(1)")) else None) if al_truthy(head(r2)) else None)
    ok3 = (((((((xar_st_run_py(td, "inf-literals python execution", head(tail(r3)), "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])", "[inf, -inf, [inf, 2.5]] [1, -1, 0]") if (not al_truthy(xar_str_contains_p(nth(3, r3), "inf =>"))) else None) if (not al_truthy(xar_str_contains_p(head(tail(r3)), "case inf:"))) else None) if al_truthy(xar_str_contains_p(nth(3, r3), "f64::NEG_INFINITY")) else None) if al_truthy(xar_str_contains_p(nth(3, r3), "f64::INFINITY")) else None) if al_truthy(xar_str_contains_p(nth(2, r3), "Infinity")) else None) if al_truthy(xar_str_contains_p(head(tail(r3)), "float('inf')")) else None) if al_truthy(head(r3)) else None)
    ok4 = ((((((xar_st_run_py(td, "non-utf8-bytes python execution", head(tail(r4)), "print(main())", "4") if al_truthy(xar_str_contains_p(nth(3, r4), "\\u{FFFD}")) else None) if al_truthy(xar_str_contains_p(nth(2, r4), "\\udcff")) else None) if al_truthy(xar_str_contains_p(head(tail(r4)), ("caf" + bytes_byte(195) + bytes_byte(169)))) else None) if al_truthy(xar_str_contains_p(head(tail(r4)), "\\udc80")) else None) if al_truthy(xar_str_contains_p(head(tail(r4)), "\\udcff")) else None) if al_truthy(head(r4)) else None)
    ok = (((ok4 if al_truthy(ok3) else None) if al_truthy(ok2) else None) if al_truthy(ok1) else None)
    return xar_st_report("fix3-slash-shadow-inf-bytes", ok, ("slash binders, builtin shadowing, inf literals, non-UTF-8 bytes" if al_truthy(ok) else ("slash=" + ("t" if al_truthy(ok1) else "nil") + " shadow=" + ("t" if al_truthy(ok2) else "nil") + " inf=" + ("t" if al_truthy(ok3) else "nil") + " bytes=" + ("t" if al_truthy(ok4) else "nil"))))

# Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
# The rendered code is executed under python3 / node and compared with what Alien itself returns.
# !caps: (!io !fs !exec)
def xar_st_sym_case(td):
    src = ("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n" + "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n" + "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n" + "(def cs (x) (case x (a 1) (b 2) (else 3)))\n" + "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n" + "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n" + "(def ints () (list (int \"" + bytes_byte(11) + "12\") (int \"" + bytes_byte(12) + "12\") (int \"" + bytes_byte(0) + "12\") " + "(int \"12" + bytes_byte(0) + "5\") (int \" " + bytes_byte(11) + "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n")
    want = "all,all,all,one,dflt,2,3,1,2,4,3,1,1"
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("symbol-case-keys", None, tail(pres))
    else:
        forms = tail(pres)
        py, _a, _b, _c, _d = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program(forms, "ts", None)
        rs, _a4, _b4, _c4, _d4 = xar_render_program(forms, "rust", None)
        pyb = xar_which_cached("python3", td)
        nodeb = xar_which_cached("node", td)
        pr = ((xar_skip("python3", "symbol-case-keys python execution", (td + "/x")), [0, want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(\",\".join(map(str, main())))\n")))
        jr = ((xar_skip("node", "symbol-case-keys javascript execution", (td + "/x")), [0, (want + " 0,0,0,12,0,-7,5,0"), ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n")))
        ok = (((((((al_bool((not al_truthy(xar_str_contains_p(rs, "const sym")))) if al_truthy(xar_str_contains_p(rs, "== sym(\"a\")")) else None) if al_truthy(xar_str_contains_p(ts, "case sym(\"a\"):")) else None) if al_truthy(xar_str_contains_p(ts, "const sym = (s: string): symbol => Symbol.for(s)")) else None) if al_equal(xar_trim(head(tail(jr))), (want + " 0,0,0,12,0,-7,5,0")) else None) if al_num_eq(head(jr), 0) else None) if al_equal(xar_trim(head(tail(pr))), want) else None) if al_num_eq(head(pr), 0) else None)
        return xar_st_report("symbol-case-keys", ok, ("symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)" if al_truthy(ok) else ("py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)))))

# Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust.
# !caps: (!io !fs !exec)
def xar_st_docblocks(td):
    src = (";;; FILE-HEADER-MUST-NOT-ATTACH\n" + ";;; Second file header line\n" + "\n" + ";;; ========\n" + ";; --------\n" + ";; Core math module.\r\n" + "(module doc.math\n" + "  (export Box make-box Val ok-p add-safe)\n" + "  ;; Tagged value ADT.\n" + "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n" + "  (struct Box (x i64))\n" + "\n" + "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n" + "  ;;\n" + "  ;;   - preserves extra leading space\n" + "  (def add-safe ((x i64) (y i64)) -> i64\n" + "    (+ x y)))\n" + "\n" + "(import doc.math :as dm)\n" + "\n" + ";; Private helper after elided inline import.\n" + "(def- helper-double ((n i64)) -> i64\n" + "  (dm/add-safe n n))\n" + "\n" + ";;; ========\n" + ";;; SECTION-BANNER-MUST-NOT-ATTACH\n" + ";;; ========\n" + "(def no-doc-after-divider ((n i64)) -> i64 n)\n" + "\n" + ";; Pipe-escaped function docblock.\n" + "(def |pipe-fn| ((x i64)) -> i64 x)\n" + "\n" + ";; Macro docblock.\n" + "(defmacro id-mac (x) x)\n")
    return xar_with_parsed("docblocks", forms, src, (lambda py_out, _d1, _s1, _i1, _l1: (lambda js_out, _d2, _s2, _i2, _l2: (lambda ts_out, _d3, _s3, _i3, _l3: (lambda rs_out, _d4, _s4, _i4, _l4: (lambda go_out, _dg, _sg, _ig, _lg: (lambda erl_out, _de, _se, _ie, _le: (lambda py_ann, _d5, _s5, _i5, _l5: (lambda js_ann, _d6, _s6, _i6, _l6: (lambda rs_ann, _d7, _s7, _i7, _l7: xar_with_py_js_check(td, "doc", py_out, js_out, py_ok, py_err, js_ok, js_err, xar_with_py_js_check(td, "docann", py_ann, js_ann, pya_ok, pya_err, jsa_ok, jsa_err, (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda go_chk: (lambda erl_chk: (lambda ok: xar_st_report("docblocks", ok, ("docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " pya_ok=" + xar_okstr(pya_ok, pya_err) + " jsa_ok=" + xar_okstr(jsa_ok, jsa_err) + " py_chk=" + ("t" if al_truthy(py_chk) else "nil") + " js_chk=" + ("t" if al_truthy(js_chk) else "nil") + " ts_chk=" + ("t" if al_truthy(ts_chk) else "nil") + " rs_chk=" + ("t" if al_truthy(rs_chk) else "nil") + " go_chk=" + ("t" if al_truthy(go_chk) else "nil") + " erl_chk=" + ("t" if al_truthy(erl_chk) else "nil") + " py_err=" + py_err + " js_err=" + js_err))))((((((((((erl_chk if al_truthy(go_chk) else None) if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(jsa_ok) else None) if al_truthy(pya_ok) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(((al_bool((not al_truthy(xar_str_contains_p(erl_out, "FILE-HEADER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(erl_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) and al_bool((not al_truthy(xar_str_contains_p(erl_out, "TRAILING-MUST-NOT-ATTACH")))))) if al_truthy(xar_has_all(erl_out, "%% Core math module.\n% module doc.math", "%% Pipe-escaped function docblock.\n% -spec pipe_fn(", "%% Private helper after elided inline import.\n% local\n")) else None)))(((al_bool((not al_truthy(xar_str_contains_p(go_out, "FILE-HEADER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(go_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) and al_bool((not al_truthy(xar_str_contains_p(go_out, "TRAILING-MUST-NOT-ATTACH")))))) if al_truthy(xar_has_all(go_out, "// Core math module.\n// module doc.math", "// Pipe-escaped function docblock.\nfunc pipeFn", "// Private helper after elided inline import.\n// local\nfunc helperDouble")) else None)))((((al_bool((not al_truthy(xar_str_contains_p(rs_out, "FILE-HEADER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(rs_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(rs_out, "TRAILING-MUST-NOT-ATTACH")))) and al_bool((not al_truthy(xar_str_contains_p(rs_out, "========"))))))) if al_truthy(xar_has_all(rs_ann, "// Alien: ", "/// Private helper after elided inline import.")) else None) if al_truthy(xar_has_all(rs_out, "/// Core math module.\npub mod doc {", "        /// Tagged value ADT.\n", "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe", "/// Private helper after elided inline import.\n// local\nfn helper_double", "/// Macro docblock.\n")) else None)))(((al_bool((not al_truthy(xar_str_contains_p(ts_out, "*/ alert(1)")))) and (al_bool((not al_truthy(xar_str_contains_p(ts_out, "FILE-HEADER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(ts_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) and al_bool((not al_truthy(xar_str_contains_p(ts_out, "TRAILING-MUST-NOT-ATTACH"))))))) if al_truthy(xar_has_all(ts_out, "/** Core math module. */\nexport namespace doc.math", "  /** Tagged value ADT. */\n", "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n", "/** Private helper after elided inline import. */\n")) else None)))((((al_bool((not al_truthy(xar_str_contains_p(js_out, "*/ alert(1)")))) and (al_bool((not al_truthy(xar_str_contains_p(js_out, "FILE-HEADER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(js_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(js_out, "TRAILING-MUST-NOT-ATTACH")))) and al_bool((not al_truthy(xar_str_contains_p(js_out, "========")))))))) if al_truthy(xar_has_all(js_ann, "// Alien: ", "/** Private helper after elided inline import. */")) else None) if al_truthy(xar_has_all(js_out, "/** Core math module. */\n// module doc.math", "/** Tagged value ADT. */\n", "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n", "/** Private helper after elided inline import. */\n// local\n", "/** Macro docblock. */\n")) else None)))((((al_bool((not al_truthy(xar_str_contains_p(py_out, "FILE-HEADER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(py_out, "SECTION-BANNER-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(py_out, "TRAILING-MUST-NOT-ATTACH")))) and (al_bool((not al_truthy(xar_str_contains_p(py_out, "========")))) and (al_bool((not al_truthy(xar_str_contains_p(py_out, "--------")))) and al_bool((not al_truthy(xar_str_contains_p(py_out, "\r"))))))))) if al_truthy(xar_has_all(py_ann, "# Alien: ", "# Private helper after elided inline import.")) else None) if al_truthy(xar_has_all(py_out, "# Core math module.\n# module doc.math", "# Tagged value ADT.\n", "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n", "# Private helper after elided inline import.\n# local\ndef helper_double", "# Pipe-escaped function docblock.\n", "# Macro docblock.\n")) else None)))))(*(xar_render_program_src(src, forms, "rust", True))))(*(xar_render_program_src(src, forms, "js", True))))(*(xar_render_program_src(src, forms, "py", True))))(*(xar_render_program_src(src, forms, "erl", None))))(*(xar_render_program_src(src, forms, "go", None))))(*(xar_render_program_src(src, forms, "rust", None))))(*(xar_render_program_src(src, forms, "ts", None))))(*(xar_render_program_src(src, forms, "js", None))))(*(xar_render_program_src(src, forms, "py", None))))

# Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it.
# !caps: (!io !fs !exec)
def xar_st_go_check_one(td, stem, src_go):
    gp = xar_path_join(td, (stem + ".go"))
    write_file(gp, src_go)
    ok, err = xar_validate_go(gp)
    xar_safe_unlink(gp)
    return (ok, err)

# Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`.
# !caps: (!io !fs !exec)
def xar_st_go(td):
    norm_ok = (al_equal(xar_norm_lang("go"), "go") and (al_equal(xar_norm_lang("golang"), "go") and al_equal(xar_norm_lang("GoLang"), "go")))
    rich_src = (";;; ============================================================================\n" + ";;; Section 1: Should NOT attach as docblock\n" + ";;; ============================================================================\n" + "(def no-banner-doc ((x i64)) -> i64 x)\n\n" + ";; Detached comment before blank line.\n\n" + "(def detached-doc ((x i64)) -> i64 x)\n\n" + ";; Core ADT module.\n" + "(module adt.core\n" + "  ;; Generic option sum type.\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n" + "  ;; Boxed value struct.\n" + "  (struct (Box a) (val a))\n" + "  ;; Unwraps positive option values.\n" + "  ;; Falls back when None or non-positive.\n" + "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" + "    (decreases fb)\n" + "    (match opt\n" + "      (None fb)\n" + "      ((Some v) :when (> v 0) v)\n" + "      ((Some _) fb)))\n" + "  ;; Pure macro inside module.\n" + "  (defmacro when-ok (c &rest body)\n" + "    `(if ,c (progn ,@body) nil)))\n\n" + "(import adt.core :as adt)\n\n" + ";; Injective mangling + Go keywords + literals + actors.\n" + "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n" + "  (+ type func range select))\n" + "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n" + "  (let* ((big 1000000000000000000000000000000)\n" + "         (inf 1e999)\n" + "         (ninf -1e999)\n" + "         (nan (f64/ (f64 0) (f64 0)))\n" + "         (raw \"a\\nb\\t\\\"" + bytes_byte(255) + bytes_byte(128) + "caf" + bytes_byte(195) + bytes_byte(169) + "\")\n" + "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n" + "         (res (adt/unwrap-pos opt 0))\n" + "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n" + "         (rm (recv-match\n" + "               ((or 'ping 'pong) 1)\n" + "               ((:after 100) 0))))\n" + "    (with-arena\n" + "      (catch-return\n" + "        (if (> res 0)\n" + "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n" + "          (foo-bar 1 2 3 4))))))\n" + "(def punct-arg (|-|) (+ |-| 1))\n")
    pres1 = xar_parse_lisp(xar_st_synthetic_src())
    pres2 = xar_parse_lisp(rich_src)
    if ((head(pres1) is None) or (head(pres2) is None)):
        return xar_st_report("go-renderer", None, "failed to parse go self-test sources")
    else:
        go_syn, _d1, _s1, _e1, _l1 = xar_render_program(tail(pres1), "go", True)
        go_rich, _d2, _s2, _e2, _l2 = xar_render_program_src(rich_src, tail(pres2), "go", None)
        go_rich_ann, _d3, _s3, _e3, _l3 = xar_render_program_src(rich_src, tail(pres2), "go", True)
        ok1, err1 = xar_st_go_check_one(td, "go_syn", go_syn)
        ok2, err2 = xar_st_go_check_one(td, "go_rich", go_rich)
        ok3, err3 = xar_st_go_check_one(td, "go_rich_ann", go_rich_ann)
        syn_chk = xar_has_all(go_syn, "// [Alien pure view (go)", "package alien", "// Alien: ", "type Pt struct", "func makePt(", "switch ", "alSym(", "alWrap(")
        rich_chk = ((al_bool((not al_truthy(xar_str_contains_p(go_rich, "alIsStruct")))) and (al_bool((not al_truthy(xar_str_contains_p(go_rich, "func punctArg(_ ")))) and al_bool((not al_truthy(xar_str_contains_p(go_rich, "import \"")))))) if al_truthy(xar_has_all(go_rich, "type AdtCore__Option[A any] interface", "type AdtCore__None[A any] struct{}", "type AdtCore__Some[A any] struct", "type AdtCore__Result[Ok any, Err any] interface", "\tVal Ok\n", "\tMsg Err\n", "type AdtCore__Box[A any] struct", "func adt_core__whenOk(c any, body ...any)", "func fooBar(", "func foo_bar(", "type_ int64", "func_ int64", "range_ int64", "select_ int64", "alBigInt(\"1000000000000000000000000000000\")", "alInf(1)", "alInf(-1)", "\\xff\\x80", "alAssert(", "// decreases: ", "// !caps: !actors", "alFuture(", "alRecvTimeout(", "alCatchReturn(", "alQuasiquote(", "_, ok := __xar_m.(AdtCore__None)", "_, ok := __xar_m.(AdtCore__Some)", "if r := recover(); r != nil")) else None)
        doc_chk = (((xar_has_all(go_rich_ann, "// Alien: ", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar") if (not al_truthy(xar_str_contains_p(go_rich, "Detached comment"))) else None) if (not al_truthy(xar_str_contains_p(go_rich, "Should NOT attach"))) else None) if al_truthy(xar_has_all(go_rich, "// Core ADT module.\n// module adt.core\n", "// Generic option sum type.\ntype AdtCore__Option", "// Boxed value struct.\ntype AdtCore__Box", "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos", "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar")) else None)
        ok = ((((((doc_chk if al_truthy(rich_chk) else None) if al_truthy(syn_chk) else None) if al_truthy(ok3) else None) if al_truthy(ok2) else None) if al_truthy(ok1) else None) if al_truthy(norm_ok) else None)
        return xar_st_report("go-renderer", ok, (("gofmt=" + xar_okstr(ok1, err1) + "/" + xar_okstr(ok2, err2) + "/" + xar_okstr(ok3, err3) + ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok") if al_truthy(ok) else ("norm=" + ("t" if al_truthy(norm_ok) else "nil") + " ok1=" + xar_okstr(ok1, err1) + " ok2=" + xar_okstr(ok2, err2) + " ok3=" + xar_okstr(ok3, err3) + " syn=" + ("t" if al_truthy(syn_chk) else "nil") + " rich=" + ("t" if al_truthy(rich_chk) else "nil") + " doc=" + ("t" if al_truthy(doc_chk) else "nil") + " e1=" + err1 + " e2=" + err2 + " e3=" + err3)))

# Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`.
# !caps: (!io !fs !exec)
def xar_st_erl(td):
    src = (";;; ============================================================================\n" + ";;; Section 1: Erlang self-test\n" + ";;; ============================================================================\n" + "\n" + ";; Detached comment followed by blank line must NOT attach.\n" + "\n" + ";; Option ADT for testing tagged tuples.\n" + "(data (Option a) (None) (Some (val a)))\n" + ";; Point record.\n" + "(defstruct pt x y)\n" + ";; Helper with shadowed let* bindings.\n" + "(def- helper-inc ((x i64))\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + ";; Actor demo with spawn, send, recv-match, and timeout.\n" + "(def actor-demo ((opt (Option i64))) !actors\n" + "  (let* ((me (self))\n" + "         (_p (spawn helper-inc (list 5)))\n" + "         (_s (send me (Some 42)))\n" + "         (v (match opt\n" + "              (None 0)\n" + "              ((Some n) :when (> n 0) n)\n" + "              ((Some _) 0)))\n" + "         (r (recv-match\n" + "              ((Some m) :when (> m 0) m)\n" + "              ((:after 100) nil))))\n" + "    (if (and r (> v 0))\n" + "      (+ r v 1000000000000000000000000000000)\n" + "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n" + "(def foo-bar (x) x)\n" + "(def foo_bar (x) (+ x 1))\n" + "(def case (after) (if after 1 2))\n" + "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n" + "(def under-arg (__) (+ __ 1))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("erlang-renderer", None, tail(pres))
    else:
        forms = tail(pres)
        out, df, st, ef, _lines = xar_render_program_src(src, forms, "erl", None)
        out_ann, _df2, _st2, _ef2, _l2 = xar_render_program_src(src, forms, "erl", True)
        out_nodoc, _df3, _st3, _ef3, _l3 = xar_render_program(forms, "erl", None)
        ep = xar_path_join(td, "alien_mod.erl")
        write_file(ep, out)
        erlc_ok, erlc_err = xar_validate_erl(ep, td)
        xar_safe_unlink(ep)
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"))
        ok_hdr = xar_has_all(out, "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]", "-module(alien_mod).", "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1]).")
        ok_no_priv = al_bool((not al_truthy(xar_str_contains_p(out, "helper_inc/1"))))
        ok_structs = xar_has_all(out, "-record(pt, {x, y}).", "%% -type option(A) :: {none} | {some, A}.", "make_pt(X, Y) -> #pt{x = X, y = Y}.")
        ok_shadow = xar_has_all(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))")
        ok_actors = xar_has_all(out, "self()", "spawn(fun() -> helper_inc(5) end)", "(Me ! {some, 42})", "receive", "{some, M} when (M > 0) -> M", "after 100 ->")
        ok_exprs = ((al_bool((not al_truthy(xar_str_contains_p(out, "when al_truthy(")))) and (al_bool((not al_truthy(xar_str_contains_p(out, "when (al_truthy(")))) and al_bool((not al_truthy(xar_str_contains_p(out, "under_arg(_)")))))) if al_truthy(xar_has_all(out, "case ", "true -> ", "false -> ", "1000000000000000000000000000000", "al_vec([1, 2])", "#{k => 1}", "al_wrap(", "al_truthy(", "case_(After) ->", "when ((X =/= nil) andalso (X =/= false)) -> 1", "when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2", "under_arg(_V) ->")) else None)
        ok_no_unused_helpers = al_bool((not al_truthy(xar_str_contains_p(out, "al_div("))))
        ok_docs = (((((xar_str_contains_p(out_nodoc, "-module(alien_mod).") if (not al_truthy(xar_str_contains_p(out_nodoc, "%% Actor demo with spawn"))) else None) if al_truthy(xar_has_all(out_ann, "% Alien: (def actor-demo", "%% Actor demo with spawn")) else None) if (not al_truthy(xar_str_contains_p(out, "Section 1: Erlang self-test"))) else None) if (not al_truthy(xar_str_contains_p(out, "Detached comment"))) else None) if al_truthy(xar_has_all(out, "%% Option ADT for testing tagged tuples.\n%% -type option(A)", "%% Point record.\n-record(pt, {x, y}).", "%% Helper with shadowed let* bindings.\n% local\n", "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors")) else None)
        ok_counts = (al_bool(al_num_eq(df, 7)) and (al_bool(al_num_eq(st, 2)) and al_bool(al_num_eq(ef, 1))))
        ok = (((((((((ok_counts if al_truthy(ok_docs) else None) if al_truthy(ok_no_unused_helpers) else None) if al_truthy(ok_exprs) else None) if al_truthy(ok_actors) else None) if al_truthy(ok_shadow) else None) if al_truthy(ok_structs) else None) if al_truthy(ok_no_priv) else None) if al_truthy(ok_hdr) else None) if al_truthy(erlc_ok) else None)
        return xar_st_report("erlang-renderer", ok, (("erlc=" + xar_okstr(erlc_ok, erlc_err) + " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok") if al_truthy(ok) else ("erlc=" + xar_okstr(erlc_ok, erlc_err) + " err=" + xar_trim(erlc_err) + " hdr=" + str(ok_hdr) + " nopriv=" + str(ok_no_priv) + " structs=" + str(ok_structs) + " shadow=" + str(ok_shadow) + " actors=" + str(ok_actors) + " exprs=" + str(ok_exprs) + " unused=" + str(ok_no_unused_helpers) + " docs=" + str(ok_docs) + " counts=" + str(ok_counts))))

# Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed.
def xar_st_compact_shadow_kept_p(src: str) -> bool:
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return None
    else:
        forms = tail(pres)
        cmp, _a, _b, _c, _d = xar_render_compact(forms, "", None)
        cs, _e, _f, _g, _h = xar_render_compact_src(src, forms, None)
        return (xar_str_contains_p(cs, "(map-get-or m") if al_truthy(xar_str_contains_p(cmp, "(map-get-or m")) else None)

# Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
# container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
# and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
# !caps: (!io !fs !exec)
def xar_st_containers_and_helpers(td):
    src = ("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n" + "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n" + "  (let* (((u (!vec i64)) v)\n" + "         (a (map-get-or m \"a\" 99))\n" + "         (b (get-or m \"nilk\" 99))\n" + "         (c (map-get-or m \"missing\" 7))\n" + "         (d (vec-get-or u -1 -1))\n" + "         (e (vec-get-or u 9 -5))\n" + "         (f (pvec-get-or p 0 -2))\n" + "         (g (pvec-get-or p -9 -3))\n" + "         (h (list-head-or xs 11))\n" + "         (k (list-head-or nil 13)))\n" + "    (list a b c d e f g h k)))\n" + "(def parse-demo ((s str)) (try-parse-lisp s))\n" + "(def run-demo ()\n" + "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("containers-and-helpers", None, tail(pres))
    else:
        forms = tail(pres)
        py, _a1, _b1, _c1, _d1 = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program(forms, "ts", None)
        rs, _a4, _b4, _c4, _d4 = xar_render_program(forms, "rust", None)
        go_out, _a5, _b5, _c5, _d5 = xar_render_program(forms, "go", None)
        erl_out, _a6, _b6, _c6, _d6 = xar_render_program(forms, "erl", None)
        cmp, _a7, _b7, _c7, _d7 = xar_render_compact(forms, "", None)
        gp = xar_path_join(td, "ct_helpers.go")
        ep = xar_path_join(td, "alien_mod.erl")
        write_file(gp, go_out)
        write_file(ep, erl_out)
        go_fmt_ok, go_fmt_err = xar_validate_go(gp)
        erlc_ok, erlc_err = xar_validate_erl(ep, td)
        xar_safe_unlink(gp)
        xar_safe_unlink(ep)
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"))
        pyb = xar_which_cached("python3", td)
        nodeb = xar_which_cached("node", td)
        py_want = "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok"
        js_want = "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok"
        py_drv = (py + "\ndef _chk(fn):\n" + "    try:\n" + "        fn()\n" + "        return 'bad'\n" + "    except TypeError:\n" + "        return 'ok'\n" + "print(\",\".join(map(str, run_demo()))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))" + " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))" + " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))" + " + '|' + _chk(lambda: al_list_head_or('abc', -1))" + " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n")
        js_drv = (js + "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n" + "console.log(runDemo().map(String).join(',')" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))" + " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))" + " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))" + " + '|' + _chk(() => al_list_head_or('abc', -1n))" + " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n")
        pr = ((xar_skip("python3", "containers-and-helpers python", (td + "/x")), [0, py_want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], py_drv))
        jr = ((xar_skip("node", "containers-and-helpers node", (td + "/x")), [0, js_want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], js_drv))
        py_ok = ((xar_has_all(py, "pv: list[int]", "uv: list[str]", "um: dict[str, int]", "pr: tuple[str, int]", "u: list[int] = v  # !unique", "try_parse_lisp(s)") if al_equal(xar_trim(head(tail(pr))), py_want) else None) if al_num_eq(head(pr), 0) else None)
        js_ok = ((xar_str_contains_p(js, "tryParseLisp(s)") if al_equal(xar_trim(head(tail(jr))), js_want) else None) if al_num_eq(head(jr), 0) else None)
        ts_ok = xar_has_all(ts, "pv: readonly bigint[]", "uv: readonly string[]", "um: ReadonlyMap<string, bigint>", "pr: [string, bigint]", "nested: readonly (readonly bigint[])[]", "const u: readonly bigint[] = v; // !unique", "al_map_get_or", "al_vec_get_or", "al_list_head_or")
        rs_ok = xar_has_all(rs, "pv: Vec<i64>", "uv: Vec<String>", "um: HashMap<String, i64>", "pr: (String, i64)", "let u: Vec<i64> = v; // !unique", "try_parse_lisp(s)")
        go_ok = (xar_has_all(go_out, "Pv []int64", "Uv []string", "Um map[string]int64", "Nested [][]int64", "alMapGetOr(", "alVecGetOr(", "alListHeadOr(", "tryParseLisp(s)") if al_truthy(go_fmt_ok) else None)
        erl_ok = (xar_has_all(erl_out, "list(integer())", "#{string() => integer()}", "al_map_get_or(", "al_vec_get_or(", "al_list_head_or(", "al_try_parse_lisp(S)") if al_truthy(erlc_ok) else None)
        cmp_re = xar_parse_lisp(cmp)
        sh_ok = (((xar_st_compact_shadow_kept_p("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n") if al_truthy(xar_st_compact_shadow_kept_p("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n")) else None) if al_truthy(xar_st_compact_shadow_kept_p("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n")) else None) if al_truthy(xar_st_compact_shadow_kept_p("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n")) else None)
        cmp_ok = ((sh_ok if al_truthy(xar_has_all(cmp, "(pvec i64)", "(!vec i64)", "(!map str i64)", "(get-or m", "(vec-get-or u", "(pvec-get-or p", "(list-head-or xs", "(try-parse-lisp s)")) else None) if (not (head(cmp_re) is None)) else None)
        ok = ((((((cmp_ok if al_truthy(erl_ok) else None) if al_truthy(go_ok) else None) if al_truthy(rs_ok) else None) if al_truthy(ts_ok) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)
        return xar_st_report("containers-and-helpers", ok, ("pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok" if al_truthy(ok) else ("py=" + str(py_ok) + ":" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + str(js_ok) + ":" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " ts=" + str(ts_ok) + " rs=" + str(rs_ok) + " go=" + str(go_ok) + ":" + go_fmt_err + " erl=" + str(erl_ok) + ":" + erlc_err + " cmp=" + str(cmp_ok) + " sh=" + str(sh_ok))))

# R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback.
# !caps: (!io !fs !exec)
def xar_st_r4_10_match(td):
    src = ("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n" + "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n" + "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n" + "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n" + "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n" + "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("r4-10-match-or-cons-rust", None, tail(pres))
    else:
        forms = tail(pres)
        py, _a, _b, _c, _d = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program(forms, "ts", None)
        rs, _a4, _b4, _c4, _d4 = xar_render_program(forms, "rust", None)
        return xar_with_py_js_check(td, "r410", py, js, py_ok, py_err, js_ok, js_err, (lambda pyb: (lambda nodeb: (lambda py_want: (lambda pr: (lambda js_want: (lambda jr: (lambda py_run: (lambda js_run: (lambda rs_ok: (lambda ts_ok: (lambda py_txt: (lambda ok: xar_st_report("r4-10-match-or-cons-rust", ok, ("or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_run=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js_run=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " rs=" + ("t" if al_truthy(rs_ok) else "nil") + " ts=" + ("t" if al_truthy(ts_ok) else "nil") + " py_txt=" + ("t" if al_truthy(py_txt) else "nil")))))(((((((py_txt if al_truthy(ts_ok) else None) if al_truthy(rs_ok) else None) if al_truthy(js_run) else None) if al_truthy(py_run) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))((al_bool((not al_truthy(xar_str_contains_p(py, "*[")))) if al_truthy(xar_has_all(py, "case A(x, y) | B(y, x):", "case [a, b, *rest]:")) else None)))(xar_has_all(ts, "const x = __xar_m.x;", "const y = __xar_m.y;")))(((al_bool((not al_truthy(xar_str_contains_p(rs, "y_2")))) and (al_bool((not al_truthy(xar_str_contains_p(rs, "x_2")))) and (al_bool((not al_truthy(xar_str_contains_p(rs, "===")))) and al_bool((not al_truthy(xar_str_contains_p(rs, "null"))))))) if al_truthy(xar_has_all(rs, "E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()")) else None)))((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want))))((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want))))(((xar_skip("node", "r4-10 node execution", (td + "/x")), [0, js_want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), " + "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n")))))("7,7,7,0,8,8"))(((xar_skip("python3", "r4-10 python execution", (td + "/x")), [0, py_want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), " + "fexpr(A(10, 3)), fexpr(B(3, 10)), " + "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n")))))("7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope"))(xar_which_cached("node", td)))(xar_which_cached("python3", td)))

# Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output.
# !caps: !try
def xar_st_render_raises_p(forms, lang):
    r = xa_try((lambda : (lambda out, _d, _s, _e, _l: out)(*(xar_render_program(forms, lang, None)))))
    return al_bool((not al_eq(al_at(r, 0), sym("ok"))))

# Tests whether rendering fails closed for every language in a list.
# !caps: !try
def xar_st_render_raises_all_p(forms, langs):
    if (langs is None):
        return True
    elif al_truthy(xar_st_render_raises_p(forms, head(langs))):
        return xar_st_render_raises_all_p(forms, tail(langs))
    else:
        return None

# Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
# compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
# !caps: (!io !fs !exec !try)
def xar_st_else_or_patterns(td):
    src = ("(data Wrapper (WrapElse (item any)))\n" + "(data Pair2 (P2 (a any) (b any)))\n" + "(def f ()\n" + "  (let ((else 1))\n" + "    (list (match (WrapElse 99) ((WrapElse else) else))\n" + "          (match (P2 3 4) ((P2 _ else) else))\n" + "          (match 7 (else else))\n" + "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n" + "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n" + "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n")
    nogo_src = ("(data Wrapper (WrapElse (item any)))\n" + "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n")
    asym_src = "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n"
    pres = xar_parse_lisp(src)
    gres = xar_parse_lisp(nogo_src)
    ares = xar_parse_lisp(asym_src)
    if ((head(pres) is None) or (head(gres) is None) or (head(ares) is None)):
        return xar_st_report("else-or-pattern-semantics", None, "self-test source parse error")
    else:
        forms = tail(pres)
        gforms = tail(gres)
        aforms = tail(ares)
        py, _a, _b, _c, _d = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        rs, _a3, _b3, _c3, _d3 = xar_render_program(gforms, "rust", None)
        er, _a4, _b4, _c4, _d4 = xar_render_program(gforms, "erl", None)
        go, _a5, _b5, _c5, _d5 = xar_render_program(gforms, "go", None)
        return xar_with_py_js_check(td, "elsepat", py, js, py_ok, py_err, js_ok, js_err, (lambda pyb: (lambda nodeb: (lambda py_want: (lambda pr: (lambda js_want: (lambda jr: (lambda py_run: (lambda js_run: (lambda rs_ok: (lambda er_ok: (lambda go_ok: (lambda rej_asym: (lambda rej_guard: (lambda ok: xar_st_report("else-or-pattern-semantics", ok, ("nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded/go binding ors fail closed" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py_run=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js_run=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " rs=" + ("t" if al_truthy(rs_ok) else "nil") + " erl=" + ("t" if al_truthy(er_ok) else "nil") + " go=" + ("t" if al_truthy(go_ok) else "nil") + " rej_asym=" + ("t" if al_truthy(rej_asym) else "nil") + " rej_guard=" + ("t" if al_truthy(rej_guard) else "nil")))))(((((((((rej_guard if al_truthy(rej_asym) else None) if al_truthy(go_ok) else None) if al_truthy(er_ok) else None) if al_truthy(rs_ok) else None) if al_truthy(js_run) else None) if al_truthy(py_run) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(xar_st_render_raises_all_p(forms, ["rust", "erl", "go"])))(xar_st_render_raises_all_p(aforms, ["py", "js", "ts", "rust", "go", "erl"])))(xar_has_all(go, "else__2 := __xar_m.", ".Item", "return else__2")))(al_bool((not al_truthy(xar_str_contains_p(er, "{wrapelse, _} -> Else"))))))(al_bool((not al_truthy(xar_str_contains_p(rs, "WrapElse(_)"))))))((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want))))((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want))))(((xar_skip("node", "else-pattern node execution", (td + "/x")), [0, js_want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n")))))("99,4,1,5,8 0 3 0"))(((xar_skip("python3", "else-pattern python execution", (td + "/x")), [0, py_want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n")))))("[99, 4, 1, 5, 8] 0 3 0"))(xar_which_cached("node", td)))(xar_which_cached("python3", td)))

# R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63.
# !caps: (!io !fs !exec)
def xar_st_r4_11_sem(td):
    src = ("(def f ()\n" + "  (list (eq t 1) (equal 1 1.0)\n" + "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n" + "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n" + "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n" + "        (+ (+) 1) (* (*) 5)\n" + "        (not t) (not nil)\n" + "        (int \"12abc\") (int \"abc\") (int -3.7)\n" + "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n" + "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n" + "        (case (= 1 1) (1 10) (else 20))\n" + "        (case 1.0 (1 10) (else 30))))\n" + "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("r4-11-sem-parity", None, tail(pres))
    else:
        forms = tail(pres)
        py, _a, _b, _c, _d = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program(forms, "ts", None)
        return xar_with_py_js_check(td, "r411", py, js, py_ok, py_err, js_ok, js_err, (lambda pyb: (lambda nodeb: (lambda py_want: (lambda pr: (lambda js_want: (lambda jr: (lambda py_run: (lambda js_run: (lambda ts_ok: (lambda ok: xar_st_report("r4-11-sem-parity", ok, ("py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " ts=" + ("t" if al_truthy(ts_ok) else "nil")))))(((((ts_ok if al_truthy(js_run) else None) if al_truthy(py_run) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(xar_has_all(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n")))((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want))))((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want))))(((xar_skip("node", "r4-11 node execution", (td + "/x")), [0, js_want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n")))))("null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9"))(((xar_skip("python3", "r4-11 python execution", (td + "/x")), [0, py_want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n")))))("[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]"))(xar_which_cached("node", td)))(xar_which_cached("python3", td)))

# Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
# dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
# !caps: (!io !fs !exec)
def xar_st_rev_parity(td):
    src = ("(data E (A (x any) (y any)) (B (y any) (x any)))\n" + "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n" + "(def mcons (xs)\n" + "  (match xs\n" + "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n" + "    ((cons a (cons b rest)) (list a b rest))\n" + "    (nil 'empty)\n" + "    (_ 'other)))\n" + "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n" + "(def mguard-shadow (e)\n" + "  (+ 10 (match e\n" + "          ((or (A not _) (B _ not)) :when (not 1) 5)\n" + "          (_ 0))))\n" + "(def sem-extra ()\n" + "  (list\n" + "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n" + "    (equal (map 1 10) (map t 10))\n" + "    (equal (map 1 10) (map 1.0 10))\n" + "    (equal (map 1 10) (map 1 10))\n" + "    (mguard-shadow (A (lambda (z) 0) 99))\n" + "    (mguard-shadow (B 99 (lambda (z) 0)))\n" + "    (mguard-shadow (A (lambda (z) nil) 99))\n" + "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n" + "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n" + "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("rev-h5-m1-m3-m4-l1-l2", None, tail(pres))
    else:
        forms = tail(pres)
        py, _a, _b, _c, _d = xar_render_program(forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program(forms, "js", None)
        return xar_with_py_js_check(td, "revp", py, js, py_ok, py_err, js_ok, js_err, (lambda pyb: (lambda nodeb: (lambda py_want: (lambda pr: (lambda js_want: (lambda jr: (lambda py_run: (lambda js_run: (lambda py_txt: (lambda ok: xar_st_report("rev-h5-m1-m3-m4-l1-l2", ok, ("H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok" if al_truthy(ok) else ("py_ok=" + xar_okstr(py_ok, py_err) + " js_ok=" + xar_okstr(js_ok, js_err) + " py=" + xar_trim(head(tail(pr))) + " " + xar_trim(nth(2, pr)) + " js=" + xar_trim(head(tail(jr))) + " " + xar_trim(nth(2, jr)) + " txt=" + ("t" if al_truthy(py_txt) else "nil")))))(((((py_txt if al_truthy(js_run) else None) if al_truthy(py_run) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))((xar_has_all(py, "al_num_eq(", "rest = rest or None") if (not al_truthy(xar_str_contains_p(py, "case 1:"))) else None)))((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want))))((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want))))(((xar_skip("node", "rev-parity node execution", (td + "/x")), [0, js_want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log(semExtra().map(String).join(\",\"));\n")))))("Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null"))(((xar_skip("python3", "rev-parity python execution", (td + "/x")), [0, py_want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n")))))("[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]"))(xar_which_cached("node", td)))(xar_which_cached("python3", td)))

# Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|.
# !caps: !io
def xar_st_sol_5_compact():
    src = ("(def q () `(defun foo () (string-append \"a\" \"b\")))\n" + "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n" + "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n" + "(def s (|cat|) (string-append \"a\" \"b\"))\n" + "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def ok-act () (string-append \"a\" \"b\"))\n")
    return xar_with_parsed("sol-5-compact-qq-bar", forms, src, (lambda out_src, _d, _s, _i, _l: (lambda out_ast, _d2, _s2, _i2, _l2: (lambda src_ok: (lambda ast_ok: (lambda ok: xar_st_report("sol-5-compact-qq-bar", ok, ("compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders" if al_truthy(ok) else ("src_ok=" + ("t" if al_truthy(src_ok) else "nil") + " ast_ok=" + ("t" if al_truthy(ast_ok) else "nil") + "\nSRC:\n" + out_src + "\nAST:\n" + out_ast))))((ast_ok if al_truthy(src_ok) else None)))((al_bool((not al_truthy(xar_str_contains_p(out_ast, "(quasiquote (def foo")))) if al_truthy(xar_has_all(out_ast, "(quasiquote (defun foo nil (string-append \"a\" \"b\")))", "(unquote (cat x \"b\"))", "(unquote (string-append \"c\" \"d\"))", "(unquote (cat x \"e\"))", "(def s (cat) (string-append \"a\" \"b\"))", "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act ()\n  (cat \"a\" \"b\"))")) else None)))((al_bool((not al_truthy(xar_str_contains_p(out_src, "`(def foo")))) if al_truthy(xar_has_all(out_src, "`(defun foo () (string-append \"a\" \"b\"))", ",(cat x \"b\")", "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))", "(quasiquote (defun bar () (string-append \"x\" \"y\")))", "(def s (|cat|) (string-append \"a\" \"b\"))", "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act () (cat \"a\" \"b\"))")) else None)))(*(xar_render_compact(forms, "", {}))))(*(xar_render_compact_src(src, forms, {}))))

# Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
# colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
# !caps: (!io !fs !exec)
def xar_st_wave2_edge_checks(td):
    src = ("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n" + "(type (ColAlias a-b a_b) (pair a-b a_b))\n" + "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n" + "(def (take-uniq a) ((x !a)) -> !a x)\n" + "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n" + "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n" + "(module Outer (module Inner (type DeepAlias i64)))\n" + "(type (UnderTp _) i64)\n" + "(type (UnderUse _) _)\n" + "(type (ExtraList a b) (list a b))\n" + "(type (ExtraPair a b c) (pair a b c))\n" + "(type (ExtraStruct a b) (struct a b))\n" + "(type (BadHead a) ((i64 a) i64))\n" + "(type (ImpFn a b) (fn (a . b) i64))\n" + "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n" + "(import ValOnly)\n" + "(type foo i64)\n" + "(type bar foo)\n" + "(type node i64)\n" + "(type (list a) a)\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return (None, tail(pres))
    else:
        forms = tail(pres)
        py, _a1, _b1, _c1, _d1 = xar_render_program_src(src, forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program_src(src, forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program_src(src, forms, "ts", None)
        rs, _a4, _b4, _c4, _d4 = xar_render_program_src(src, forms, "rust", None)
        go_out, _a5, _b5, _c5, _d5 = xar_render_go_program_src(src, forms, None)
        erl_out, _a6, _b6, _c6, _d6 = xar_render_program_src(src, forms, "erl", None)
        cmp_ast, _a7, _b7, _c7, _d7 = xar_render_compact(forms, "", {})
        pyp = xar_path_join(td, "w2_edge.py")
        jsp = xar_path_join(td, "w2_edge.js")
        gp = xar_path_join(td, "w2_edge.go")
        ep = xar_path_join(td, "alien_mod.erl")
        write_file(pyp, py)
        write_file(jsp, js)
        write_file(gp, go_out)
        write_file(ep, erl_out)
        js_ok, js_err = xar_validate_js(jsp)
        go_ok, go_err = xar_validate_go(gp)
        erlc_ok, erlc_err = xar_validate_erl(ep, td)
        pyb = xar_which_cached("python3", td)
        pyc_res = ((xar_skip("python3", "wave2-edge python compile", (td + "/x")), [0, "", ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp], ""))
        py_ok = al_bool(al_num_eq(head(pyc_res), 0))
        py_err = nth(2, pyc_res)
        xar_safe_unlink(pyp)
        xar_safe_unlink(jsp)
        xar_safe_unlink(gp)
        xar_safe_unlink(ep)
        xar_safe_unlink(xar_path_join(td, "alien_mod.beam"))
        h2_ok = (((xar_has_all(go_out, "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }", "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }") if al_truthy(xar_has_all(rs, "pub type ColAlias<AB, AB2> = (AB, AB2);", "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)")) else None) if al_truthy(xar_has_all(ts, "export type ColAlias<AB, AB2> = [AB, AB2];", "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]")) else None) if al_truthy(xar_has_all(py, "AB = TypeVar(\"AB\")", "AB2 = TypeVar(\"AB2\")", "class ColBox(Generic[AB, AB2]):", "type ColAlias[AB, AB2] = tuple[AB, AB2]", "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:")) else None)
        m4_ok = (((((xar_str_contains_p(erl_out, "-spec take_uniq(A) -> A.") if al_truthy(xar_str_contains_p(go_out, "func takeUniq[A any](x A) A")) else None) if al_truthy(xar_str_contains_p(rs, "pub fn take_uniq<A>(x: A) -> A")) else None) if al_truthy(xar_str_contains_p(ts, "export function takeUniq<A>(x: A): A")) else None) if al_truthy(xar_str_contains_p(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}")) else None) if al_truthy(xar_str_contains_p(py, "def take_uniq[A](x: A) -> A:")) else None)
        m6_ok = (al_bool((not al_truthy(xar_str_contains_p(cmp_ast, "(fn nil")))) if al_truthy(xar_str_contains_p(cmp_ast, "(fn ()")) else None)
        m8_ok = xar_str_contains_p(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64")
        erl_ok = ((((al_bool((not al_truthy(xar_str_contains_p(erl_out, "valonly__foo()")))) and (al_bool((not al_truthy(xar_str_contains_p(erl_out, "node/0")))) and al_bool((not al_truthy(xar_str_contains_p(erl_out, "list/1")))))) if al_truthy(xar_has_all(erl_out, "inner__deepalias/0", "-type inner__deepalias() :: integer().", "-type undertp(_V) :: integer().", "-type underuse(_V) :: _V.", "-type extralist(A, _B) :: list(A).", "-type extrapair(A, B, _C) :: {A, B}.", "-type extrastruct(_A, _B) :: any().", "-type badhead(_A) :: any().", "-type impfn(_A, _B) :: fun(() -> integer()).", "-type foo() :: integer().", "-type bar() :: foo().", "%% -type node() :: integer().", "%% -type list(A) :: A.")) else None) if (not al_truthy(xar_str_contains_p(erlc_err, "local redefinition of built-in type"))) else None) if al_truthy(erlc_ok) else None)
        ok = (((((((m8_ok if al_truthy(m6_ok) else None) if al_truthy(m4_ok) else None) if al_truthy(h2_ok) else None) if al_truthy(erl_ok) else None) if al_truthy(go_ok) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)
        return (ok, ("" if al_truthy(ok) else ("edge[py=" + xar_okstr(py_ok, py_err) + " js=" + xar_okstr(js_ok, js_err) + " go=" + xar_okstr(go_ok, go_err) + " erlc=" + xar_okstr(erlc_ok, erlc_err) + " h2=" + ("t" if al_truthy(h2_ok) else "nil") + " m4=" + ("t" if al_truthy(m4_ok) else "nil") + " m6=" + ("t" if al_truthy(m6_ok) else "nil") + " m8=" + ("t" if al_truthy(m8_ok) else "nil") + " erl=" + ("t" if al_truthy(erl_ok) else "nil") + "]")))

# Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
# and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
# !caps: (!io !fs !exec)
def xar_st_wave2_typing(td):
    src = (";; Integer score alias.\n" + "(type Score i64)\n" + ";; String-to-i64 environment map.\n" + "(type Env (map str i64))\n" + "(type (Table v) (map str v))\n" + "(type Thunk (fn () i64))\n" + "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n" + "(type (Phantom v) i64)\n" + ";; Swap the two elements of a pair.\n" + "(def (swap a b) ((p (pair a b))) -> (pair b a)\n" + "  (cons (cdr p) (car p)))\n" + "(def- (id t) ((x t)) -> t\n" + "  (let (((y t) x)) y))\n" + "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n" + "  (f x))\n" + "(defun-local (const-fn a b) ((x a) (y b)) -> a\n" + "  x)\n" + "(def run-thunk ((f (fn () i64))) -> Score\n" + "  (f))\n" + "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n" + "  (f n s))\n" + "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n" + "  (list (f (car xs))))\n" + "(def lookup-score ((e Env) (k str)) -> Score\n" + "  (map-get-or e k 0))\n" + "(def pvec-erl-ops ((p (pvec i64))) -> i64\n" + "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n" + "(module PolyMod\n" + "  (export mswap mid BoxTable)\n" + "  (type (BoxTable v) (map str v))\n" + "  ;; Module-scoped generic swap.\n" + "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" + "    (cons (cdr p) (car p)))\n" + "  (def (mid a) ((x a)) -> a x))\n" + "(def use-mod ()\n" + "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n" + "        (const-fn 7 \"ok\")\n" + "        (run-thunk (lambda () 99))\n" + "        (id 5)\n" + "        (PolyMod/mid 20)))\n")
    pres = xar_parse_lisp(src)
    if (head(pres) is None):
        return xar_st_report("wave2-typing-all-langs", None, tail(pres))
    else:
        forms = tail(pres)
        py, _a1, _b1, _c1, _d1 = xar_render_program_src(src, forms, "py", None)
        js, _a2, _b2, _c2, _d2 = xar_render_program_src(src, forms, "js", None)
        ts, _a3, _b3, _c3, _d3 = xar_render_program_src(src, forms, "ts", None)
        rs, _a4, _b4, _c4, _d4 = xar_render_program_src(src, forms, "rust", None)
        go_out, _a5, _b5, _c5, _d5 = xar_render_go_program_src(src, forms, None)
        erl_out, _a6, _b6, _c6, _d6 = xar_render_program_src(src, forms, "erl", None)
        cmp_src, _a7, _b7, _c7, _d7 = xar_render_compact_src(src, forms, {})
        cmp_ast, _a8, _b8, _c8, _d8 = xar_render_compact(forms, "", {})
        return xar_with_py_js_check(td, "w2ty", py, js, py_syn_ok, py_syn_err, js_syn_ok, js_syn_err, (lambda gp: (lambda ep: (write_file(gp, go_out), write_file(ep, erl_out), (lambda go_fmt_ok, go_fmt_err: (lambda erlc_ok, erlc_err: (xar_safe_unlink(gp), xar_safe_unlink(ep), xar_safe_unlink(xar_path_join(td, "alien_mod.beam")), (lambda pyb: (lambda nodeb: (lambda py_want: (lambda js_want: (lambda pr: (lambda jr: (lambda py_run: (lambda js_run: (lambda py_chk: (lambda js_chk: (lambda ts_chk: (lambda rs_chk: (lambda go_chk: (lambda erl_chk: (lambda cmp_src_ok: (lambda cmp_ast_ok: (lambda ok: (lambda edge_ok, edge_err: (lambda all_ok: xar_st_report("wave2-typing-all-langs", all_ok, ("fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok" if al_truthy(all_ok) else ("py_syn=" + xar_okstr(py_syn_ok, py_syn_err) + " js_syn=" + xar_okstr(js_syn_ok, js_syn_err) + " gofmt=" + xar_okstr(go_fmt_ok, go_fmt_err) + " erlc=" + xar_okstr(erlc_ok, erlc_err) + " py_run=" + ("t" if al_truthy(py_run) else ("nil:" + xar_trim(head(tail(pr))) + "|" + xar_trim(nth(2, pr)))) + " js_run=" + ("t" if al_truthy(js_run) else ("nil:" + xar_trim(head(tail(jr))) + "|" + xar_trim(nth(2, jr)))) + " py=" + ("t" if al_truthy(py_chk) else "nil") + " js=" + ("t" if al_truthy(js_chk) else "nil") + " ts=" + ("t" if al_truthy(ts_chk) else "nil") + " rs=" + ("t" if al_truthy(rs_chk) else "nil") + " go=" + ("t" if al_truthy(go_chk) else "nil") + " erl=" + ("t" if al_truthy(erl_chk) else "nil") + " cmp_src=" + ("t" if al_truthy(cmp_src_ok) else "nil") + " cmp_ast=" + ("t" if al_truthy(cmp_ast_ok) else "nil") + " " + edge_err))))((edge_ok if al_truthy(ok) else None)))(*(xar_st_wave2_edge_checks(td))))((((((((((((((cmp_ast_ok if al_truthy(cmp_src_ok) else None) if al_truthy(erl_chk) else None) if al_truthy(go_chk) else None) if al_truthy(rs_chk) else None) if al_truthy(ts_chk) else None) if al_truthy(js_chk) else None) if al_truthy(py_chk) else None) if al_truthy(js_run) else None) if al_truthy(py_run) else None) if al_truthy(erlc_ok) else None) if al_truthy(go_fmt_ok) else None) if al_truthy(js_syn_ok) else None) if al_truthy(py_syn_ok) else None)))((((al_bool((not al_truthy(xar_str_contains_p(cmp_ast, "(fn nil ")))) and (al_bool((not al_truthy(xar_str_contains_p(cmp_ast, "(defun ")))) and al_bool((not al_truthy(xar_str_contains_p(cmp_ast, "(defun-local ")))))) if al_truthy(xar_has_all(cmp_ast, "(type score i64)", "(type env (map str i64))", "(type (table v) (map str v))", "(type thunk (fn () i64))", "(def (swap a b)", "(def- (id t)", "(def (apply-fn a b)", "(def- (const-fn a b)")) else None) if (not (head(xar_parse_lisp(cmp_ast)) is None)) else None)))((((al_bool((not al_truthy(xar_str_contains_p(cmp_src, "(defun ")))) and al_bool((not al_truthy(xar_str_contains_p(cmp_src, "(defun-local "))))) if al_truthy(xar_has_all(cmp_src, "(type Score i64)", "(type Env (map str i64))", "(type (Table v) (map str v))", "(type Thunk (fn () i64))", "(def (swap a b) ((p (pair a b))) -> (pair b a)", "(def- (id t) ((x t)) -> t", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b", "(def- (const-fn a b) ((x a) (y b)) -> a")) else None) if (not (head(xar_parse_lisp(cmp_src)) is None)) else None)))(xar_has_all(erl_out, "-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).", "-type score() :: integer().", "-type env() :: #{string() => integer()}.", "-type table(V) :: #{string() => V}.", "-type thunk() :: fun(() -> integer()).", "-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).", "-type phantom(_V) :: integer().", "-type polymod__boxtable(V) :: #{string() => V}.", "-spec swap({A, B}) -> {B, A}.", "-spec id(T) -> T.", "-spec run_thunk(fun(() -> integer())) -> score().", "-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().", "polymod__mswap/1", "-spec polymod__mswap({A, B}) -> {B, A}.", "al_vecp(P)", "al_len(P)", "al_at(P, 0)")))(xar_has_all(go_out, "type Score = int64", "type Env = map[string]int64", "type Table[V any] = map[string]V", "type Thunk = func() int64", "type Mapper[A any, B any] = func([]A, func(A) B) []B", "func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }", "func id[T any](x T) T", "func runThunk(f func() int64) Score", "func combine2(f func(int64, string) bool, n int64, s string) bool", "type Polymod__BoxTable[V any] = map[string]V", "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }")))(xar_has_all(rs, "pub type Score = i64;", "pub type Env = HashMap<String, i64>;", "pub type Table<V> = HashMap<String, V>;", "pub type Thunk = Box<dyn Fn() -> i64>;", "pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;", "pub fn swap<A, B>(p: (A, B)) -> (B, A)", "fn id<T>(x: T) -> T", "let y: T = x;", "pub fn run_thunk(f: impl Fn() -> i64) -> Score", "pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool", "pub mod polymod", "pub type BoxTable<V> = HashMap<String, V>;", "pub fn mswap<A, B>(p: (A, B)) -> (B, A)")))(xar_has_all(ts, "export type Score = bigint;", "export type Env = ReadonlyMap<string, bigint>;", "export type Table<V> = ReadonlyMap<string, V>;", "export type Thunk = (() => bigint);", "export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);", "export function swap<A, B>(p: [A, B]): [B, A]", "function id<T>(x: T): T", "const y: T = x;", "export function runThunk(f: (() => bigint)): Score", "export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean", "export namespace polymod", "export type BoxTable<V> = ReadonlyMap<string, V>;", "export function mswap<A, B>(p: [A, B]): [B, A]")))(xar_has_all(js, "/** @typedef {bigint} Score */", "/** @typedef {ReadonlyMap<string, bigint>} Env */", "/** @template V @typedef {ReadonlyMap<string, V>} Table */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)", "/** @template T @param {T} x @returns {T} */\nfunction id(x)", "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)")))(xar_has_all(py, "# Integer score alias.\ntype Score = int", "# String-to-i64 environment map.\ntype Env = dict[str, int]", "type Table[V] = dict[str, V]", "type Thunk = Callable[[], int]", "type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]", "# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "def id[T](x: T) -> T:", "y: T = x", "def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:", "def run_thunk(f: Callable[[], int]) -> Score:", "def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:", "type Polymod__BoxTable[V] = dict[str, V]", "def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "polymod__mid(")))((al_bool(al_num_eq(head(jr), 0)) and al_equal(xar_trim(head(tail(jr))), js_want))))((al_bool(al_num_eq(head(pr), 0)) and al_equal(xar_trim(head(tail(pr))), py_want))))(((xar_skip("node", "wave2-typing node", (td + "/x")), [0, js_want, ""])[-1] if al_equal(nodeb, "") else sys_exec([nodeb, "-"], (js + "\nconsole.log(useMod().map(String).join(','));\n")))))(((xar_skip("python3", "wave2-typing python", (td + "/x")), [0, py_want, ""])[-1] if al_equal(pyb, "") else sys_exec([pyb, "-"], (py + "\nprint(use_mod())\n")))))("42,7,99,5,20"))("[42, 7, 99, 5, 20]"))(xar_which_cached("node", td)))(xar_which_cached("python3", td)))[-1])(*(xar_validate_erl(ep, td))))(*(xar_validate_go(gp))))[-1])(xar_path_join(td, "alien_mod.erl")))(xar_path_join(td, "w2_typing.go")))

# Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair.
# !caps: (!io !fs !exec !try)
def xar_st_sol_1_shebang_eof(td):
    self_r = xa_try((lambda : sys_readlink("/proc/self/exe")))
    self_exe = (al_at(self_r, 1) if (al_eq(al_at(self_r, 0), sym("ok")) and stringp(al_at(self_r, 1)) and (al_len(al_at(self_r, 1)) > 0)) else head(sys_argv()))
    f_sb = xar_path_join(td, "shebang.aln")
    f_out = xar_path_join(td, "out.bin")
    f_cmp = xar_path_join(td, "cmp.bin")
    u_dir = xar_path_join(td, "u")
    _w = write_file(f_sb, "#!")
    _mu = sys_mkdir(u_dir)
    r_pipe = sys_exec([self_exe, "--lang", "compact", "--file", f_sb], "")
    r_file = sys_exec(["/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", self_exe, f_sb, f_out], "")
    file_bytes = (read_file(f_out) if al_num_eq(head(r_file), 0) else "")
    r_cmp = sys_exec(["/bin/sh", "-c", "(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", self_exe, f_sb, f_cmp], "")
    cmp_bytes = (read_file(f_cmp) if al_num_eq(head(r_cmp), 0) else "")
    r_unlk = sys_exec(["/bin/sh", "-c", "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-", "_", self_exe, f_sb, u_dir], "")
    u_entries = sys_readdir(u_dir)
    r_sock = sys_exec(["/bin/sh", "-c", "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi", "_", self_exe, f_sb], "")
    ok = (al_bool(al_num_eq(head(r_pipe), 0)) and (al_equal(head(tail(r_pipe)), "#!") and (al_bool(al_num_eq(head(r_file), 0)) and (al_equal(file_bytes, "#!") and (al_bool(al_num_eq(head(r_cmp), 0)) and (al_equal(cmp_bytes, "#!AFTER\n") and (al_bool(al_num_eq(head(r_unlk), 0)) and (al_equal(head(tail(r_unlk)), "#!") and (al_bool((u_entries is None)) and al_bool(al_num_eq(head(r_sock), 0)))))))))))
    return xar_st_report("sol-1-shebang-eof-stdout", ok, ("compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair" if al_truthy(ok) else ("pipe=" + format_sexp(head(tail(r_pipe))) + " file=" + format_sexp(file_bytes) + " cmp=" + format_sexp(cmp_bytes) + " unlk=" + format_sexp(head(tail(r_unlk))) + " u-ent=" + format_sexp(u_entries) + " sock-rc=" + str(head(r_sock)))))

# Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
# `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
# !caps: (!io !fs !exec !try)
def xar_st_neon_n23_n24_n25(td):
    src_mac = (";; Top-level addition macro.\n" + "(defmacro add-mac (a b) `(+ ,a ,b))\n" + ";; Module with macros.\n" + "(module m_mac\n" + "  (import result)\n" + "  (export try-it when-mac)\n" + "  ;; Captures thunk error.\n" + "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n" + "  ;; Conditional sequence macro.\n" + "  (defmacro when-mac (c &rest body)\n" + "    (cond\n" + "      ((null body) `(if ,c nil nil))\n" + "      (t `(if ,c (progn ,@body) nil)))))\n")
    src_mac_rs = (";; Typed top-level macro.\n" + "(defmacro id-num ((x i64)) -> i64 x)\n" + "(module m_typed\n" + "  ;; Typed module macro.\n" + "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n")
    src_ts = (";; First module doc.\n" + "(module mod_a\n" + "  (import result)\n" + "  (import exp.str :as s)\n" + "  (import exp.path :only (join))\n" + "  ;; Child doc after imports.\n" + "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n" + ";; Second module doc.\n" + "(module mod_b\n" + "  (import exp.str :as s)\n" + "  (module inner_b\n" + "    (import exp.json :as j)\n" + "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n")
    src_rs_let = ("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let (((h (fn (i64) i64)) g)) h))\n" + "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n" + "(def fc () -> i64\n" + "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n" + "(def fc-ret () -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n" + "(def fc-cap ((a i64)) -> i64\n" + "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n" + "(type F1 (fn (i64) i64))\n" + "(def fc-ho ((cb F1)) -> i64\n" + "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n" + "    (funcall h cb 41)))\n" + "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n" + "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n" + "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n" + "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n" + "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n" + "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n")
    p_mac = xar_parse_lisp(src_mac)
    p_mrs = xar_parse_lisp(src_mac_rs)
    p_ts = xar_parse_lisp(src_ts)
    p_let = xar_parse_lisp(src_rs_let)
    if ((head(p_mac) is None) or (head(p_mrs) is None) or (head(p_ts) is None) or (head(p_let) is None)):
        return xar_st_report("neon-n23-n24-n25", None, "parse failure in regression test sources")
    else:
        m_py, _a1, _b1, _c1, _d1 = xar_render_program_src(src_mac, tail(p_mac), "py", None)
        m_js, _a2, _b2, _c2, _d2 = xar_render_program_src(src_mac, tail(p_mac), "js", None)
        m_ts, _a3, _b3, _c3, _d3 = xar_render_program_src(src_mac, tail(p_mac), "ts", None)
        m_rs, _a4, _b4, _c4, _d4 = xar_render_program_src(src_mac, tail(p_mac), "rust", None)
        mrs_out, _a5, _b5, _c5, _d5 = xar_render_program_src(src_mac_rs, tail(p_mrs), "rust", None)
        ts_out, _a6, _b6, _c6, _d6 = xar_render_program_src(src_ts, tail(p_ts), "ts", None)
        let_rs, _a7, _b7, _c7, _d7 = xar_render_program_src(src_rs_let, tail(p_let), "rust", None)
        return xar_with_py_js_check(td, "n23m", m_py, m_js, py_ok, py_err, js_ok, js_err, (lambda mts_p: (lambda ts_p: (lambda mrs_p: (lambda lrs_p: (write_file(mts_p, m_ts), write_file(ts_p, ts_out), write_file(mrs_p, mrs_out), write_file(lrs_p, let_rs), (lambda mts_ok, mts_err: (lambda ts_ok, ts_err: (lambda mrs_ok, mrs_err: (lambda lrs_ok, lrs_err: (xar_safe_unlink(mts_p), xar_safe_unlink(ts_p), xar_safe_unlink(mrs_p), xar_safe_unlink(lrs_p), (lambda n23_chk: (lambda imp_s_pos: (lambda imp_s_dup: (lambda ns_a_pos: (lambda imp_j_pos: (lambda ns_b_pos: (lambda n24_chk: (lambda n25_chk: (lambda ok: xar_st_report("neon-n23-n24-n25", ok, ("N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings" if al_truthy(ok) else ("py=" + xar_okstr(py_ok, py_err) + " js=" + xar_okstr(js_ok, js_err) + " mts=" + xar_okstr(mts_ok, mts_err) + " ts=" + xar_okstr(ts_ok, ts_err) + " mrs=" + xar_okstr(mrs_ok, mrs_err) + " lrs=" + xar_okstr(lrs_ok, lrs_err) + " n23=" + ("t" if al_truthy(n23_chk) else "nil") + " n24=" + ("t" if al_truthy(n24_chk) else "nil") + " n25=" + ("t" if al_truthy(n25_chk) else "nil") + " errs=" + py_err + "|" + js_err + "|" + mts_err + "|" + ts_err + "|" + mrs_err + "|" + lrs_err))))(((((((((n25_chk if al_truthy(n24_chk) else None) if al_truthy(n23_chk) else None) if al_truthy(lrs_ok) else None) if al_truthy(mrs_ok) else None) if al_truthy(ts_ok) else None) if al_truthy(mts_ok) else None) if al_truthy(js_ok) else None) if al_truthy(py_ok) else None)))(((xar_has_all(let_rs, "let h = g;", "let k = h;", "let h = (|x: i64| -> i64 {", "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;", "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;") if (not al_truthy(xar_str_contains_p(let_rs, "let k: impl Fn"))) else None) if (not al_truthy(xar_str_contains_p(let_rs, "let h: impl Fn"))) else None)))(((((((((xar_has_all(ts_out, "import * as result from \"./result\";", "import { join } from \"./exp/path\";", "  /** Child doc after imports. */\n  export function fa(") if (not al_truthy(xar_str_contains_p(ts_out, "  import "))) else None) if (imp_j_pos < ns_b_pos) else None) if (ns_b_pos >= 0) else None) if (imp_j_pos >= 0) else None) if (imp_s_pos < ns_a_pos) else None) if (ns_a_pos >= 0) else None) if (imp_s_dup < 0) else None) if (imp_s_pos >= 0) else None)))(string_find(ts_out, "/** Second module doc. */\nexport namespace mod_b", 0)))(string_find(ts_out, "import * as j from \"./exp/json\";", 0)))(string_find(ts_out, "/** First module doc. */\nexport namespace mod_a", 0)))((-1 if (imp_s_pos < 0) else string_find(ts_out, "import * as s from \"./exp/str\";", al_wrap((imp_s_pos + 1))))))(string_find(ts_out, "import * as s from \"./exp/str\";", 0)))((((((((xar_has_all(m_rs, "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val", "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val", "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val") if al_truthy(xar_has_all(m_ts, "import * as result from \"./result\";", "// macro\nexport function addMac(a: unknown, b: unknown): unknown", "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown")) else None) if al_truthy(xar_has_all(m_js, "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)", "// macro\nfunction m_mac__whenMac(c, ...body)")) else None) if al_truthy(xar_has_all(m_py, "# Top-level addition macro.\n# macro\ndef add_mac(a, b):", "# macro\ndef m_mac__try_it(thunk):", "# macro\ndef m_mac__when_mac(c, *body):")) else None) if (not al_truthy(xar_str_contains_p(m_rs, "defmacro("))) else None) if (not al_truthy(xar_str_contains_p(m_ts, "defmacro("))) else None) if (not al_truthy(xar_str_contains_p(m_js, "defmacro("))) else None) if (not al_truthy(xar_str_contains_p(m_py, "defmacro("))) else None)))[-1])(*(xar_validate_rust(lrs_p, td))))(*(xar_validate_rust(mrs_p, td))))(*(xar_validate_ts(ts_p))))(*(xar_validate_ts(mts_p))))[-1])(xar_path_join(td, "n25_let_fn.rs")))(xar_path_join(td, "n23_typed_mac.rs")))(xar_path_join(td, "n24_hoist.ts")))(xar_path_join(td, "n23_mac.ts")))

# Dispatch one numbered self-test case (1..32) in an isolated temp directory for `--st-case` worker subprocesses.
# !caps: (!io !fs !exec !try)
def xar_st_run_one(idx, td):
    __xar_case_k = idx
    if al_equal(__xar_case_k, 1):
        return xar_st_synthetic(td)
    elif al_equal(__xar_case_k, 2):
        return xar_st_effects_pure_by_default(td)
    elif al_equal(__xar_case_k, 3):
        return xar_st_mini_alien(td)
    elif al_equal(__xar_case_k, 4):
        return xar_st_typed_hints(td)
    elif al_equal(__xar_case_k, 5):
        return xar_st_compact()
    elif al_equal(__xar_case_k, 6):
        return xar_st_contracts(td)
    elif al_equal(__xar_case_k, 7):
        return xar_st_adt_and_decreases(td)
    elif al_equal(__xar_case_k, 8):
        return xar_st_security_fixes(td)
    elif al_equal(__xar_case_k, 9):
        return xar_st_sprint234(td)
    elif al_equal(__xar_case_k, 10):
        return xar_st_fidelity(td)
    elif al_equal(__xar_case_k, 11):
        return xar_st_compact_fidelity()
    elif al_equal(__xar_case_k, 12):
        return xar_st_mod_scope_and_refinements(td)
    elif al_equal(__xar_case_k, 13):
        return xar_st_bytes_case(td)
    elif al_equal(__xar_case_k, 14):
        return xar_st_shadowing(td)
    elif al_equal(__xar_case_k, 15):
        return xar_st_float_literals(td)
    elif al_equal(__xar_case_k, 16):
        return xar_st_reader_parity(td)
    elif al_equal(__xar_case_k, 17):
        return xar_st_fix3(td)
    elif al_equal(__xar_case_k, 18):
        return xar_st_thread_last(td)
    elif al_equal(__xar_case_k, 19):
        return xar_st_js_ints(td)
    elif al_equal(__xar_case_k, 20):
        return xar_st_sym_case(td)
    elif al_equal(__xar_case_k, 21):
        return xar_st_docblocks(td)
    elif al_equal(__xar_case_k, 22):
        return xar_st_go(td)
    elif al_equal(__xar_case_k, 23):
        return xar_st_erl(td)
    elif al_equal(__xar_case_k, 24):
        return xar_st_r4_10_match(td)
    elif al_equal(__xar_case_k, 25):
        return xar_st_r4_11_sem(td)
    elif al_equal(__xar_case_k, 26):
        return xar_st_rev_parity(td)
    elif al_equal(__xar_case_k, 27):
        return xar_st_sol_5_compact()
    elif al_equal(__xar_case_k, 28):
        return xar_st_containers_and_helpers(td)
    elif al_equal(__xar_case_k, 29):
        return xar_st_wave2_typing(td)
    elif al_equal(__xar_case_k, 30):
        return xar_st_sol_1_shebang_eof(td)
    elif al_equal(__xar_case_k, 31):
        return xar_st_neon_n23_n24_n25(td)
    elif al_equal(__xar_case_k, 32):
        return xar_st_else_or_patterns(td)
    else:
        return None

# Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
# !caps: (!actors !fs !exec !try)
def xar_st_worker(parent, self_exe, td):
    idx = recv()
    if (idx is None):
        return None
    else:
        subd = (td + "/c_" + str(idx))
        _mk = sys_mkdir(subd)
        tr = xa_try((lambda : sys_exec([self_exe, "--st-case", str(idx), subd], "")))
        res = (al_at(tr, 1) if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok"))) else [-1, "", ("self-test worker exception: " + str(al_at(tr, 1)))])
        send(parent, [sym("ok"), self(), idx, head(res), head(tail(res)), nth(2, res)])
        return xar_st_worker(parent, self_exe, td)

# Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
# !caps: (!actors !fs !exec !try)
def xar_st_spawn_workers(parent, self_exe, td, n, acc):
    if (n <= 0):
        return acc
    else:
        pid = spawn(xar_st_worker, [parent, self_exe, td])
        monitor(pid)
        return xar_st_spawn_workers(parent, self_exe, td, al_wrap((n - 1)), cons(pid, acc))

# Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
# !caps: !actors
def xar_st_dispatch_init(pids, jobs, pend, active):
    if (pids is None):
        return (jobs, pend, active)
    elif (jobs is None):
        send(head(pids), None)
        return xar_st_dispatch_init(tail(pids), None, pend, active)
    else:
        send(head(pids), head(jobs))
        return xar_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, head(pids), head(jobs)))

# Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
# !caps: !actors
def xar_st_pool_loop(rem, pend, alive, rmap, active):
    if ((pend <= 0) and (alive <= 0)):
        return rmap
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("down"))):
            wpid = nth(1, msg)
            cur = active.get(wpid)
            nalive = al_wrap((alive - 1))
            if (cur is None):
                return xar_st_pool_loop(rem, pend, nalive, rmap, active)
            else:
                return xar_st_pool_loop(rem, al_wrap((pend - 1)), nalive, map_put(rmap, cur, [sym("ok"), None, cur, -1, "", ("[FAIL] self-test case " + str(cur) + " crashed")]), map_del(active, wpid))
        elif (vecp(msg) and al_num_eq(al_len(msg), 6) and al_eq(al_at(msg, 0), sym("ok"))):
            wpid = al_at(msg, 1)
            idx = al_at(msg, 2)
            nmap = map_put(rmap, idx, msg)
            nact = (map_del(active, wpid) if (wpid in active) else active)
            if (rem is None):
                send(wpid, None)
                return xar_st_pool_loop(None, al_wrap((pend - 1)), alive, nmap, nact)
            else:
                send(wpid, head(rem))
                return xar_st_pool_loop(tail(rem), pend, alive, nmap, map_put(nact, wpid, head(rem)))
        else:
            return xar_st_pool_loop(rem, pend, alive, rmap, active)

# Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
def xar_strip_nl1(s: str) -> str:
    n = al_len(s)
    if ((n > 0) and al_num_eq(al_at(s, al_wrap((n - 1))), 10)):
        return al_sub(s, 0, al_wrap((n - 1)))
    else:
        return s

# Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
# !caps: (!io !fs)
def xar_st_collect(i, n, td, rmap, all_ok, nskip):
    if (i > n):
        return (all_ok, nskip)
    else:
        m = rmap.get(i)
        subd = (td + "/c_" + str(i))
        skp = xar_skip_count(subd)
        if (m is None):
            print(("[FAIL] self-test case " + str(i) + " missing result"))
            return xar_st_collect(al_wrap((i + 1)), n, td, rmap, None, al_wrap((nskip + skp)))
        else:
            rc = al_at(m, 3)
            out = al_at(m, 4)
            err = al_at(m, 5)
            if (al_len(out) > 0):
                print(xar_strip_nl1(out))
            if (al_len(err) > 0):
                print(xar_strip_nl1(err))
            if ((not al_num_eq(rc, 0)) and al_num_eq(al_len(out), 0) and al_num_eq(al_len(err), 0)):
                print(("[FAIL] self-test case " + str(i) + " exited rc=" + str(rc)))
            return xar_st_collect(al_wrap((i + 1)), n, td, rmap, (al_bool(al_num_eq(rc, 0)) if al_truthy(all_ok) else None), al_wrap((nskip + skp)))

# Orchestrate all 20 built-in `--self-test` checks, report optional-tool skip counts and elapsed
# time, clean up the temp dir, and return exit code 0 or 1.
# !caps: (!io !fs !exec !actors !try)
def xar_run_self_test():
    td = xar_make_temp_dir()
    if (td is None):
        xar_preflight()
        xar_st_report("mktemp-dir", None, "failed to create private temp dir")
        return 1
    else:
        _pf = xar_preflight_td(td)
        t0 = sys_time_ns()
        argv0 = head(sys_argv())
        self_exe = (argv0 if (stringp(argv0) and (string_find(argv0, "/", 0) >= 0)) else "/proc/self/exe")
        order = [15, 6, 10, 12, 16, 21, 22, 28, 29, 30, 31, 32, 3, 2, 20, 14, 8, 9, 4, 19, 1, 7, 13, 17, 18, 23, 24, 25, 26, 27, 5, 11]
        pids = xar_st_spawn_workers(self(), self_exe, td, 6, None)
        rem, pend, active = xar_st_dispatch_init(pids, order, 0, {})
        rmap = xar_st_pool_loop(rem, pend, 6, {}, active)
        all_ok, nskip = xar_st_collect(1, 32, td, rmap, True, 0)
        ms = xar_format_ms((sys_time_ns() - t0))
        print(("SUMMARY: " + ("all checks PASS" if al_truthy(all_ok) else "FAIL present") + "; SKIP=" + str(nskip) + " optional-tool checks skipped (not counted as PASS)"))
        xar_rm_temp_dir(td)
        print(("SELF-TEST " + ("ALL PASSED" if al_truthy(all_ok) else "FAILED") + " in " + ms + " ms"))
        if al_truthy(all_ok):
            return 0
        else:
            return 1

# Print CLI usage and flag documentation for `alien-render --help` and return exit code 0.
# !caps: !io
def xar_print_help():
    print("Alien -> Python / JS / TS / Rust / Go / Erlang / Compact Alien Pure Code-Review Renderer")
    print("")
    print("Usage: alien-render [options] [<in.aln>]")
    print("  --file <in.aln>     Input Alien source file (or pass positional <in.aln>)")
    print("  --lang <L>           Target: py|python|js|javascript|ts|typescript|rust|rs|go|golang|erl|erlang|compact|alien (default: py)")
    print("  --out <out-file>     Output file path (default: stdout)")
    print("  --annotate           Emit # Alien: / // Alien: / % Alien: / ; Alien: comments above top-level defs")
    print("  --stats              Emit RENDER stats line (stderr if stdout, stdout if --out)")
    print("  --self-test          Run built-in Python ast.parse, Node --check, gofmt -e, Erlang & compact self-test suite")
    print("  --help, -h           Show this help message")
    return 0

# Normalize CLI `--lang` target aliases (`python`->`py`, `javascript`->`js`, `typescript`->`ts`,
# `rs`->`rust`, `alien`->`compact`).
def xar_norm_lang(raw):
    low = string_downcase(raw)
    if al_truthy(xar_str_eq2(low, "py", "python")):
        return "py"
    elif al_truthy(xar_str_eq2(low, "js", "javascript")):
        return "js"
    elif al_truthy(xar_str_eq2(low, "ts", "typescript")):
        return "ts"
    elif al_truthy(xar_str_eq2(low, "rust", "rs")):
        return "rust"
    elif al_truthy(xar_str_eq2(low, "go", "golang")):
        return "go"
    elif al_truthy(xar_str_eq2(low, "erl", "erlang")):
        return "erl"
    elif al_truthy(xar_str_eq2(low, "compact", "alien")):
        return "compact"
    else:
        return None

# Return the default CLI options map (`--lang py`).
def xar_default_opts():
    return map_put({}, "lang", "py")

# Consume a required string argument following a CLI flag or return a missing-value error.
def xar_take_str(flag: str, rest: XarStrList, opts: dict[Any, Any], key: str) -> XarParseRes:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Tail-recursive CLI argument parser supporting flags, `--` end-of-options, and a single positional
# input path.
def xar_parse_args_loop(args: XarStrList, opts: dict[Any, Any]) -> XarParseRes:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if al_truthy(xar_str_eq2(a, "--help", "-h")):
            return xar_parse_args_loop(rest, map_put(opts, "help", True))
        elif al_equal(a, "--file"):
            return xar_take_str(a, rest, opts, "file")
        elif al_equal(a, "--lang"):
            if (rest is None):
                return cons(None, "missing value for --lang")
            else:
                nl = xar_norm_lang(head(rest))
                if (nl is None):
                    return cons(None, ("unsupported --lang: " + head(rest)))
                else:
                    return xar_parse_args_loop(tail(rest), map_put(opts, "lang", nl))
        elif al_equal(a, "--out"):
            return xar_take_str(a, rest, opts, "out")
        elif al_equal(a, "--annotate"):
            return xar_parse_args_loop(rest, map_put(opts, "annotate", True))
        elif al_equal(a, "--stats"):
            return xar_parse_args_loop(rest, map_put(opts, "stats", True))
        elif al_equal(a, "--self-test"):
            return xar_parse_args_loop(rest, map_put(opts, "self-test", True))
        elif al_equal(a, "--"):
            if (rest is None):
                return cons(True, opts)
            elif ((tail(rest) is None) and (opts.get("file") is None)):
                return cons(True, map_put(opts, "file", head(rest)))
            else:
                return cons(None, "unexpected extra positional arguments after --")
        elif ((al_len(a) > 0) and al_num_eq(al_at(a, 0), 45)):
            return cons(None, ("unknown option: " + a))
        else:
            if (opts.get("file") is None):
                return xar_parse_args_loop(rest, map_put(opts, "file", a))
            else:
                return cons(None, ("unexpected positional argument: " + a))

# Format the single-line `RENDER lang=... defuns=... structs=... effectful=... lines=... ms=...`
# summary for `--stats`.
def xar_format_stats(lang: str, df: int, st: int, ef: int, lines: int, ms: int) -> str:
    return ("RENDER lang=" + lang + " defuns=" + str(df) + " structs=" + str(st) + " effectful=" + str(ef) + " lines=" + str(lines) + " ms=" + str(ms))

# Read, parse, and render the input `.aln` file to stdout or `--out`, emitting optional `--stats` and
# returning CLI exit code 0 or 1.
# !caps: (!io !fs)
def xar_run_render_file(opts: dict[Any, Any]) -> int:
    in_path = opts.get("file")
    if (in_path is None):
        return xar_err("missing --file <in.aln> or <in.aln> (use --help for usage)")
    elif (not al_truthy(xar_regular_file_p(in_path))):
        return xar_err(("input file not found: " + in_path))
    else:
        t0 = sys_time_ns()
        src = read_file(in_path)
        pres = xar_parse_lisp(src)
        if (head(pres) is None):
            return xar_err(("parse error in " + in_path + ": " + tail(pres)))
        else:
            lang = al_map_get_or(opts, "lang", "py")
            out_path = opts.get("out")
            want_ann = opts.get("annotate")
            want_stats = opts.get("stats")
            out, df, st, ef, lines = (xar_render_compact_src(src, tail(pres), opts) if al_equal(lang, "compact") else xar_render_program_src(src, tail(pres), lang, want_ann))
            ms = xar_ms_since(t0)
            st_line = xar_format_stats(lang, df, st, ef, lines, ms)
            if (not (out_path is None)):
                write_file(out_path, out)
                if al_truthy(want_stats):
                    print(st_line)
            else:
                xar_write_stdout(out)
                if al_truthy(want_stats):
                    xar_write_stderr((st_line + "\n"))
            return 0

# Check that a non-empty CLI argument contains only ASCII digits before converting it as a `--st-case` index.
def xar_digits_only_p(s: str, i: int, n: int) -> bool:
    if al_num_eq(n, 0):
        return None
    elif (i >= n):
        return True
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xar_digits_only_p(s, al_wrap((i + 1)), n)
    else:
        return None

# Exported CLI entrypoint for `alien-render`: parse `sys-argv` and dispatch to `--help`,
# `--self-test`, or single-file rendering.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main():
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xar_err("no arguments given (use --help for usage)")
    elif (al_equal(head(args), "--st-case") and pairp(tail(args)) and pairp(tail(tail(args)))):
        sidx = head(tail(args))
        if (not al_truthy(xar_digits_only_p(sidx, 0, al_len(sidx)))):
            return xar_err(("invalid --st-case index: " + sidx))
        else:
            idx = al_int(sidx)
            if ((idx < 1) or (idx > 32)):
                return xar_err(("invalid --st-case index (expected 1..32): " + sidx))
            elif al_truthy(xar_st_run_one(idx, nth(2, args))):
                return 0
            else:
                return 1
    else:
        pres = xar_parse_args_loop(args, xar_default_opts())
        if (head(pres) is None):
            return xar_err(tail(pres))
        else:
            opts = tail(pres)
            if al_truthy(opts.get("help")):
                return xar_print_help()
            elif al_truthy(opts.get("self-test")):
                return xar_run_self_test()
            else:
                return xar_run_render_file(opts)

