# [Alien pure view (python) | 531 fns, 0 structs | 6 effectful]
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

# Flush the pending source span [seg, i) of a byte-slicing scanner onto its reversed output list.
# macro
def xar_core_m_flush(s, seg, i, acc):
    return [sym("if"), [sym("fx>"), i, seg], [sym("cons"), [sym("sub"), s, seg, i], acc], acc]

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

# Tail-recursive accumulator keeping only the list elements a pure predicate accepts.
def xar_filter_loop[A](xs: list[A], pred: XarPred[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_filter_loop(tail(xs), pred, (cons(head(xs), acc) if al_truthy(pred(head(xs))) else acc))
    else:
        return reverse(acc)

# Keep the elements of a list a pure predicate accepts, preserving order and tolerating a dotted tail.
def xar_filter[A](xs: list[A], pred: XarPred[A]) -> list[A]:
    return xar_filter_loop(xs, pred, None)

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

# Return one indentation step string for any supported human target language.
def xar_lang_unit(lang: str) -> str:
    if al_truthy(xar_str_eq2(lang, "js", "ts")):
        return "  "
    elif al_equal(lang, "go"):
        return "\t"
    else:
        return "    "

# Tail-recursively prepend PAD after every non-trailing newline that is not followed by another newline.
def xar_indent_cont_loop(s: str, i: int, n: int, pad: str, seg: int, acc: XarStrList) -> str:
    pos = string_find(s, "\n", i)
    if (pos < 0):
        return bytes_concat(reverse(xar_core_m_flush(s, seg, n, acc)))
    else:
        nxt = al_wrap((pos + 1))
        if ((nxt >= n) or al_num_eq(al_at(s, nxt), 10)):
            return xar_indent_cont_loop(s, nxt, n, pad, nxt, cons(al_sub(s, seg, nxt), acc))
        else:
            return xar_indent_cont_loop(s, nxt, n, pad, nxt, cons(pad, cons(al_sub(s, seg, nxt), acc)))

# Align continuation lines (lines 2..N) of a multi-line expression string S to indent prefix PAD.
def xar_indent_cont(s: str, pad: str) -> str:
    if (al_num_eq(al_len(pad), 0) or (string_find(s, "\n", 0) < 0)):
        return s
    else:
        return xar_indent_cont_loop(s, 0, al_len(s), pad, 0, None)

# Check whether a sequence of rendered items contains any newline or exceeds LIMIT columns on one line.
def xar_list_needs_wrap_p(items: XarStrList, total: int, limit: int) -> bool:
    if (items is None):
        return al_bool((total > limit))
    else:
        it = head(items)
        if (string_find(it, "\n", 0) >= 0):
            return True
        else:
            next_tot = al_wrap((total + al_wrap((al_len(it) + (0 if (tail(items) is None) else 2)))))
            if (next_tot > limit):
                return True
            else:
                return xar_list_needs_wrap_p(tail(items), next_tot, limit)

# Render wrapped delimited items one per indented line, optionally omitting the trailing comma on the last item.
def xar_fmt_delim_items_loop(items: XarStrList, unit: str, trail: bool, acc: XarStrList) -> str:
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        it = xar_indent_cont(head(items), unit)
        rem = tail(items)
        end_s = (",\n" if ((not (rem is None)) or al_truthy(trail)) else "\n")
        return xar_fmt_delim_items_loop(rem, unit, trail, cons((unit + it + end_s), acc))

# Format OPEN + ITEMS + CLOSE inline when short and single-line, or wrapped across indented lines when long.
def xar_fmt_delim(open: str, close: str, items: XarStrList, unit: str, trail: bool, limit: int) -> str:
    if (items is None):
        return (open + close)
    elif ((tail(items) is None) and (string_find(head(items), "\n", 0) < 0)):
        return (open + head(items) + close)
    elif al_truthy(xar_list_needs_wrap_p(items, al_wrap((al_len(open) + al_len(close))), limit)):
        return (open + "\n" + xar_fmt_delim_items_loop(items, unit, trail, None) + close)
    else:
        return (open + string_join(items, ", ") + close)

# Render wrapped binary-operator operands with trailing OP and no newline before `)` so Go ASI, JS/TS, Rust, Python, and Erlang all parse cleanly.
def xar_fmt_bin_chain_loop(parts: XarStrList, op: str, unit: str, first: bool, acc: XarStrList) -> str:
    if (parts is None):
        return bytes_concat(reverse(acc))
    else:
        it = xar_indent_cont(head(parts), unit)
        rem = tail(parts)
        pfx = ("(" if al_truthy(first) else unit)
        end_s = (")" if (rem is None) else (" " + op + "\n"))
        return xar_fmt_bin_chain_loop(rem, op, unit, None, cons((pfx + it + end_s), acc))

# Format an n-ary logical operator chain inline when short, or wrapped inside parens with trailing operators when long.
def xar_fmt_bin_chain(parts: XarStrList, op: str, unit: str, limit: int) -> str:
    sep = (" " + op + " ")
    np = xar_proper_list_len(parts)
    gaps = (al_wrap((np - 1)) if (np > 1) else 0)
    if (not al_truthy(xar_list_needs_wrap_p(parts, al_wrap((2 + al_wrap((al_len(op) * gaps)))), limit))):
        return ("(" + string_join(parts, sep) + ")")
    else:
        return xar_fmt_bin_chain_loop(parts, op, unit, True, None)

# Scan string S for any newline occurring at delimiter depth 0 outside quoted string literals.
def xar_has_depth0_nl_loop(s: str, i: int, n: int, depth: int, in_str: int, esc: bool) -> bool:
    if (i >= n):
        return None
    else:
        cc = al_at(s, i)
        if (not al_num_eq(in_str, 0)):
            if al_truthy(esc):
                return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, in_str, None)
            elif al_num_eq(cc, 92):
                return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, in_str, True)
            elif al_num_eq(cc, in_str):
                return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, 0, None)
            else:
                return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, in_str, None)
        elif (al_num_eq(cc, 34) or al_num_eq(cc, 39)):
            return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, cc, None)
        elif (al_num_eq(cc, 40) or al_num_eq(cc, 91) or al_num_eq(cc, 123)):
            return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, al_wrap((depth + 1)), 0, None)
        elif (al_num_eq(cc, 41) or al_num_eq(cc, 93) or al_num_eq(cc, 125)):
            return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, (al_wrap((depth - 1)) if (depth > 0) else 0), 0, None)
        elif (al_num_eq(cc, 10) and al_num_eq(depth, 0)):
            return True
        else:
            return xar_has_depth0_nl_loop(s, al_wrap((i + 1)), n, depth, 0, None)

# Parenthesize a multi-line Python condition whenever a newline occurs at delimiter depth 0 so `if`/`elif`/`case` headers stay syntax-valid.
def xar_wrap_py_cond(c: str) -> str:
    if (string_find(c, "\n", 0) < 0):
        return c
    elif al_truthy(xar_has_depth0_nl_loop(c, 0, al_len(c), 0, 0, None)):
        return ("(\n    " + xar_indent_cont(c, "    ") + "\n)")
    else:
        return c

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
        acc2 = xar_core_m_flush(s, seg, i, acc)
        return bytes_concat(cons("\"", reverse(cons("\"", acc2))))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32) or al_num_eq(cc, 127)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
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
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 160, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 237):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 159)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif ((c >= 225) and (c <= 239)):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 240):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 144, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif ((c >= 241) and (c <= 243)):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif al_num_eq(c, 244):
        if (al_truthy(xar_cont_p(s, al_wrap((i + 1)), n, 128, 143)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xar_cont_p(s, al_wrap((i + 3)), n, 128, 191))):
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

# Find the next NUL once per span; n is the sentinel when no more remain.
# local
def xar_find_nul(s: str, i: int, n: int) -> int:
    p = bytes_find_byte(s, i, 0)
    if (p < 0):
        return n
    else:
        return p

# Preserve valid UTF-8, escaping malformed bytes and replacing raw NULs without rescanning the suffix.
# local
def xar_fix_bytes_loop(s: str, i: int, n: int, seg: int, nul: int, lang: str, acc: XarStrList) -> str:
    if (i >= n):
        if ((acc is None) and al_num_eq(seg, 0)):
            return s
        else:
            return bytes_concat(reverse(xar_core_m_flush(s, seg, n, acc)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 0):
            next = al_wrap((i + 1))
            return xar_fix_bytes_loop(s, next, n, next, xar_find_nul(s, next, n), lang, cons("?", xar_core_m_flush(s, seg, i, acc)))
        elif (c < 128):
            return xar_fix_bytes_loop(s, xar_find_non_ascii(s, al_wrap((i + 1)), nul), n, seg, nul, lang, acc)
        else:
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_fix_bytes_loop(s, al_wrap((i + k)), n, seg, nul, lang, acc)
            else:
                return xar_fix_bytes_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), nul, lang, cons(xar_bad_byte_esc(c, lang), xar_core_m_flush(s, seg, i, acc)))

# Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence and
# zero raw NUL bytes remain.
def xar_fix_bytes(s: str, lang: str) -> str:
    n = al_len(s)
    nul = xar_find_nul(s, 0, n)
    p = xar_find_non_ascii(s, 0, nul)
    if (p >= n):
        return s
    else:
        return xar_fix_bytes_loop(s, p, n, 0, nul, lang, None)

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

# Detect the 3-byte UTF-8 U+2028/U+2029 line/paragraph separators (E2 80 A8/A9) that start at byte I.
# local
def xar_core_m_ls_ps_p(s, i, n, cc) -> bool:
    return (
        al_bool(al_num_eq(cc, 226)) and
        (
            al_bool((al_wrap((i + 2)) < n)) and
            (
                al_bool(al_num_eq(al_at(s, al_wrap((i + 1))), 128)) and
                (
                    al_bool(al_num_eq(al_at(s, al_wrap((i + 2))), 168)) or
                    al_bool(al_num_eq(al_at(s, al_wrap((i + 2))), 169))
                )
            )
        )
    )

# Collapse whitespace (including UTF-8 U+2028/U+2029), replace NUL and ill-formed UTF-8 bytes, and
# truncate to 120 bytes for `--annotate` comments.
def xar_compact_str_loop(s, i, n, seg, acc, last_ws):
    if ((i >= n) or (i >= 120)):
        acc2 = xar_core_m_flush(s, seg, i, acc)
        out = (s if ((acc is None) and al_num_eq(seg, 0) and (i >= n)) else bytes_concat(reverse(acc2)))
        if (i < n):
            return (out + "...")
        else:
            return out
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 0):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", acc2), None)
        elif al_truthy(xar_core_m_ls_ps_p(s, i, n, cc)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_compact_str_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), (acc2 if al_truthy(last_ws) else cons(" ", acc2)), True)
        elif (al_num_eq(cc, 10) or al_num_eq(cc, 13) or al_num_eq(cc, 9) or al_num_eq(cc, 32)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), (acc2 if al_truthy(last_ws) else cons(" ", acc2)), True)
        elif (cc >= 128):
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_compact_str_loop(s, al_wrap((i + k)), n, seg, acc, None)
            else:
                acc2 = xar_core_m_flush(s, seg, i, acc)
                return xar_compact_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", acc2), None)
        else:
            return xar_compact_str_loop(s, al_wrap((i + 1)), n, seg, acc, None)

# Strip line breaks (including U+2028/U+2029), NUL bytes, and ill-formed UTF-8 bytes, and break `*/`
# inside block comments so rendered comments stay syntactically safe across all targets.
def xar_sanitize_comment_loop(s, i, n, seg, is_block, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(seg, 0)):
            return s
        else:
            return bytes_concat(reverse(xar_core_m_flush(s, seg, i, acc)))
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 0):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
        elif (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons(" ", acc2))
        elif al_truthy(xar_core_m_ls_ps_p(s, i, n, cc)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 3)), n, al_wrap((i + 3)), is_block, cons(" ", acc2))
        elif (al_truthy(is_block) and
            al_num_eq(cc, 42) and
            (al_wrap((i + 1)) < n) and
            al_num_eq(al_at(s, al_wrap((i + 1))), 47)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            return xar_sanitize_comment_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), is_block, cons("* /", acc2))
        elif (cc >= 128):
            k = xar_utf8_seq_len(s, i, n)
            if (k > 0):
                return xar_sanitize_comment_loop(s, al_wrap((i + k)), n, seg, is_block, acc)
            else:
                acc2 = xar_core_m_flush(s, seg, i, acc)
                return xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), is_block, cons("?", acc2))
        else:
            return xar_sanitize_comment_loop(s, al_wrap((i + 1)), n, seg, is_block, acc)

# Make arbitrary text safe to embed inside a single-line or block comment in any target language.
def xar_sanitize_comment(s, is_block):
    return xar_sanitize_comment_loop(s, 0, al_len(s), 0, is_block, None)

# Format a single-line source annotation comment showing the original Alien S-expression for
# `--annotate`.
def xar_annotate_line(form, lang):
    if al_truthy(xar_t11_synth_def_p(form)):
        return ""
    else:
        pfx = ("# Alien: " if al_equal(lang, "py") else ("% Alien: " if al_equal(lang, "erl") else ("; Alien: " if al_equal(lang, "compact") else "// Alien: ")))
        raw = format_sexp(xar_t11_src_view(form))
        cmp = xar_compact_str_loop(raw, 0, al_len(raw), 0, None, None)
        return (pfx + cmp + "\n")

# True for a shared default function the Wave-T11 desugaring synthesized (a `def-` whose name has the
# `-default-` stem), which `--annotate` must never present as user source.
def xar_t11_synth_def_p(form) -> bool:
    return (
        (
            (
                (
                    (
                        lambda h:
                            al_bool((string_find(string_downcase(str((head(h) if pairp(h) else h))), "-default-", 0) >= 0))
                    )(head(tail(form)))
                    if pairp(tail(form))
                    else None
                )
                if al_equal(str(head(form)), "def-")
                else None
            )
            if symbolp(head(form))
            else None
        )
        if pairp(form)
        else None
    )

# Source view of a prepared form for `--annotate`: drop internal markers and synthesized default
# stubs, and spell checked numeric helper calls back as the arithmetic they stand for.
def xar_t11_src_view(form):
    if (not pairp(form)):
        return form
    elif (al_truthy(xar_impl_form_p(form)) and (not (xar_impl_default_stub_lows(form) is None))):
        return xar_t11_src_view_list(xar_filter(form, (lambda d: al_bool((not (al_truthy(xar_t11_marker_p(d)) or
            (pairp(d) and al_truthy(xar_np_def_p(d)) and al_truthy(xar_impl_member_stub_p(form, d)))))))), None)
    elif (symbolp(head(form)) and al_truthy(xar_t11_helper_op(str(head(form))))):
        op = xar_t11_helper_op(str(head(form)))
        args = xar_t11_src_view_list(tail(form), None)
        if al_equal(op, "from"):
            return head(args)
        elif (pairp(args) and
            pairp(head(args)) and
            symbolp(head(head(args))) and
            al_equal(str(head(head(args))), op) and
            al_truthy(xar_str_in_list_p(op, ["+", "-", "*"]))):
            return cons(head(head(args)), xar_append_fast(tail(head(args)), tail(args)))
        else:
            return cons(string_to_symbol(op), args)
    else:
        return xar_t11_src_view_list(xar_filter(form, (lambda d: al_bool((not al_truthy(xar_t11_marker_p(d)))))), None)

# Map `xar-t11-src-view` over a proper list.
# local
def xar_t11_src_view_list(xs, acc):
    if (not pairp(xs)):
        return xar_rev_append(acc, xs)
    else:
        return xar_t11_src_view_list(tail(xs), cons(xar_t11_src_view(head(xs)), acc))

# Source operator of a checked numeric helper name (`al-int-add` -> `+`), or `nil`.
# local
def xar_t11_helper_op(nm: str):
    if al_truthy(xar_str_eq2(nm, "al-int-add", "al-num-add")):
        return "+"
    elif al_truthy(xar_str_eq2(nm, "al-int-sub", "al-num-sub")):
        return "-"
    elif al_truthy(xar_str_eq2(nm, "al-int-mul", "al-num-mul")):
        return "*"
    elif al_equal(nm, "al-num-from"):
        return "from"
    elif al_equal(nm, "al-num-lt"):
        return "<"
    elif al_equal(nm, "al-num-gt"):
        return ">"
    elif al_equal(nm, "al-num-le"):
        return "<="
    elif al_equal(nm, "al-num-ge"):
        return ">="
    else:
        return None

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

# Locate the first backslash before a closing quote, or return -1 when the string needs no
# unescaping.
def xar_find_bs_before(s, idx, end):
    if (idx >= end):
        return -1
    elif al_num_eq(al_at(s, idx), 92):
        return idx
    else:
        return xar_find_bs_before(s, al_wrap((idx + 1)), end)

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

# Skip a balanced S-expression body (starting with `depth >= 1` inside `(`) using native scanners.
# local
def xar_fast_skip_sexpr(src: str, idx: int, n: int, depth: int) -> int:
    p = bytes_skip_ws(src, idx)
    if (p >= n):
        return n
    else:
        cc = al_at(src, p)
        if al_num_eq(cc, 41):
            if (depth <= 1):
                return al_wrap((p + 1))
            else:
                return xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, al_wrap((depth - 1)))
        elif al_num_eq(cc, 40):
            return xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, al_wrap((depth + 1)))
        elif al_num_eq(cc, 59):
            nl = bytes_find_byte(src, al_wrap((p + 1)), 10)
            if (nl < 0):
                return n
            else:
                return xar_fast_skip_sexpr(src, al_wrap((nl + 1)), n, depth)
        elif al_num_eq(cc, 34):
            return xar_fast_skip_sexpr(src, xar_cs_skip_str(src, al_wrap((p + 1)), n), n, depth)
        elif al_num_eq(cc, 124):
            return xar_fast_skip_sexpr(src, xar_bar_end(src, al_wrap((p + 1)), n), n, depth)
        elif (al_num_eq(cc, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            return xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, al_wrap((depth + 1)))
        elif (al_num_eq(cc, 39) or al_num_eq(cc, 96)):
            return xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, depth)
        elif al_num_eq(cc, 44):
            step = (2 if ((al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64)) else 1)
            return xar_fast_skip_sexpr(src, al_wrap((p + step)), n, depth)
        else:
            end = bytes_scan_atom(src, al_wrap((p + 1)))
            return xar_fast_skip_sexpr(src, (al_wrap((p + 1)) if (end <= p) else end), n, depth)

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
def xar_has_vec_loop(x):
    if pairp(x):
        a = head(x)
        if (vecp(a) or (pairp(a) and al_truthy(xar_has_vec_loop(a)))):
            return True
        else:
            return xar_has_vec_loop(tail(x))
    elif vecp(x):
        return True
    else:
        return None

# Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
# lower-casing error text.
def xar_parse_lisp(src: str) -> XarParseRes:
    r = try_parse_lisp(src)
    if al_eq(al_at(r, 0), sym("ok")):
        ast = al_at(r, 1)
        return cons(
            True,
            (
                ast
                if ((string_find(src, "#(", 0) < 0) or (not al_truthy(xar_has_vec_loop(ast))))
                else xar_vl(ast)
            )
        )
    else:
        return cons(None, xar_lc_first(al_at(r, 1)))

# Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
# as bare identifiers.
def xar_kw_py() -> dict[Any, Any]:
    return xar_list_to_set([
        "False",
        "None",
        "True",
        "and",
        "as",
        "assert",
        "async",
        "await",
        "break",
        "class",
        "continue",
        "def",
        "del",
        "elif",
        "else",
        "except",
        "finally",
        "for",
        "from",
        "global",
        "if",
        "import",
        "in",
        "is",
        "lambda",
        "nonlocal",
        "not",
        "or",
        "pass",
        "raise",
        "return",
        "try",
        "while",
        "with",
        "yield",
        "match",
        "case",
        "type"
    ])

# Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers.
def xar_kw_js() -> dict[Any, Any]:
    return xar_list_to_set([
        "var",
        "let",
        "const",
        "function",
        "return",
        "class",
        "new",
        "delete",
        "in",
        "of",
        "default",
        "switch",
        "case",
        "break",
        "continue",
        "try",
        "catch",
        "finally",
        "throw",
        "typeof",
        "void",
        "this",
        "super",
        "import",
        "export",
        "null",
        "true",
        "false",
        "do",
        "while",
        "for",
        "if",
        "else",
        "with",
        "yield",
        "await",
        "async",
        "enum",
        "interface",
        "package",
        "private",
        "protected",
        "public",
        "static",
        "implements",
        "debugger",
        "arguments",
        "eval",
        "extends",
        "instanceof"
    ])

# Reserved Rust keywords (including strict and reserved-for-future keywords).
def xar_kw_rust() -> dict[Any, Any]:
    return xar_list_to_set([
        "fn",
        "let",
        "mut",
        "match",
        "if",
        "else",
        "loop",
        "while",
        "for",
        "in",
        "return",
        "struct",
        "enum",
        "impl",
        "trait",
        "pub",
        "use",
        "mod",
        "type",
        "const",
        "static",
        "ref",
        "move",
        "self",
        "Self",
        "super",
        "crate",
        "where",
        "as",
        "break",
        "continue",
        "true",
        "false",
        "async",
        "await",
        "dyn",
        "box",
        "extern",
        "unsafe",
        "abstract",
        "become",
        "do",
        "final",
        "macro",
        "override",
        "priv",
        "try",
        "typeof",
        "unsized",
        "virtual",
        "yield"
    ])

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
    return (
        (al_bool((cc >= 97)) and al_bool((cc <= 122))) or
        (
            (al_bool((cc >= 65)) and al_bool((cc <= 90))) or
            ((al_bool((cc >= 48)) and al_bool((cc <= 57))) or al_bool(al_num_eq(cc, 95)))
        )
    )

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
            return bytes_concat(reverse(xar_core_m_flush(s, seg, i, acc)))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 62)):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            tok = (("to" if (acc2 is None) else "To") if al_truthy(camel) else "_to_")
            return xar_san_loop(s, al_wrap((i + 2)), n, al_wrap((i + 2)), camel, camel, cons(tok, acc2))
        elif al_num_eq(cc, 45):
            acc2 = xar_core_m_flush(s, seg, i, acc)
            if al_truthy(camel):
                return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, al_bool((not (acc2 is None))), (cons("_", acc2) if (acc2 is None) else acc2))
            else:
                return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons("_", acc2))
        elif al_truthy(xar_is_alnum_or_under(cc)):
            if (al_truthy(cap_next) and (cc >= 97) and (cc <= 122)):
                acc2 = xar_core_m_flush(s, seg, i, acc)
                return xar_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), camel, None, cons(xar_cap_cc(cc), acc2))
            else:
                return xar_san_loop(s, al_wrap((i + 1)), n, seg, camel, None, acc)
        else:
            acc2 = xar_core_m_flush(s, seg, i, acc)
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

# Return the `mod/member` split index of a symbol name (its last `/`), or -1 for slash-free names and
# the division operators `/`, `fx/` and `f64/`.
# local
def xar_core_m_sym_slash(raw, n):
    if (al_equal(raw, "/") or
        al_equal(raw, "fx/") or
        al_equal(raw, "f64/") or
        (bytes_find_byte(raw, 0, 47) < 0)):
        return -1
    else:
        return xar_last_slash_loop(raw, 0, n, -1)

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
# (the keyword map built by xar-build-mangle carries "qm: <lowercase name>") and the whole symbol is not itself
# a top-level declaration or one of its helpers ("tl: <lowercase name>", e.g. accessor `|m/s-x|` of struct `|m/s|`).
# Any other name containing `/` (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized
# like every other special char, never turned into `a.b` / `a::b`. Without a mangling table the legacy rule applies.
def xar_qual_prefix_ok(raw, pfx, kw):
    return (
        al_bool((not al_truthy(xar_top_slash_sym_p(raw, kw)))) and
        (al_bool((not ("qm-on" in kw))) or al_bool((("qm: " + string_downcase(pfx)) in kw)))
    )

# Test whether a whole symbol was marked as a top-level slash-bearing declaration (or a derived
# helper of one), so splitting it at the slash would resolve it to the wrong entity.
def xar_top_slash_sym_p(raw, kw):
    return (al_bool((not (kw is None))) and al_bool((("tl: " + string_downcase(raw)) in kw)))

# Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
# Lisp names.
def xar_sanitize_ident_base(raw, lang, kw):
    if al_equal(raw, "_"):
        return "_"
    else:
        n = al_len(raw)
        sl = xar_core_m_sym_slash(raw, n)
        if ((sl > 0) and
            (al_wrap((sl + 1)) < n) and
            al_truthy(xar_qual_prefix_ok(raw, al_sub(raw, 0, sl), kw))):
            pfx = al_sub(raw, 0, sl)
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            sep = ("::" if al_equal(lang, "rust") else ".")
            return (xar_fmt_mod_path(pfx, lang, kw) + sep + xar_sanitize_ident(mem, lang, kw))
        else:
            camel = xar_is_camel(lang)
            base = xar_san_loop(raw, 0, n, 0, camel, None, None)
            fixed = xar_fix_ident_head(base, kw)
            if (al_equal(lang, "rust") and al_equal(fixed, "_")):
                return "_wild"
            else:
                return fixed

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
    return (
        al_bool((not (stbl is None))) and
        (al_bool((not (mlow is None))) and al_bool((("__inline_mod_" + mlow) in stbl)))
    )

# Check whether a lowercased alias name collides with the root namespace segment of any inline module.
def xar_inline_mod_root_p(alow, stbl):
    return (
        al_bool((not (stbl is None))) and
        (al_bool((not (alow is None))) and al_bool((("__inline_mod_root_" + alow) in stbl)))
    )

# Resolve a TypeScript qualified `alias/member` reference to its effective prefix (`alias` rename for
# disambiguated external ES imports, or full `a.b` namespace path when an inline alias collides with
# an inline module root).
def xar_ts_resolve_alias_pfx(raw, env, stbl):
    if ((env is None) or (stbl is None)):
        return (None, None)
    else:
        n = al_len(raw)
        sl = xar_core_m_sym_slash(raw, n)
        if ((sl > 0) and
            (al_wrap((sl + 1)) < n) and
            (not al_truthy(xar_top_slash_sym_p(raw, xar_env_kw(env))))):
            pfx = string_downcase(al_sub(raw, 0, sl))
            mem = al_sub(raw, al_wrap((sl + 1)), n)
            al = xar_env_aliases(env)
            ts_al = (None if (al is None) else al.get(("__ts_alias_" + pfx)))
            if (not (ts_al is None)):
                return (ts_al, mem)
            else:
                tm = (None if (al is None) else al.get(pfx))
                if ((not (tm is None)) and
                    al_truthy(xar_inline_mod_p(tm, stbl)) and
                    al_truthy(xar_inline_mod_root_p(pfx, stbl))):
                    return (xar_fmt_mod_path(tm, "ts", xar_env_kw(env)), mem)
                else:
                    return (None, None)
        else:
            return (None, None)

# Check whether an inline module defines a given value/function/accessor symbol.
def xar_mod_has_def_p(mlow, syml, stbl):
    return (
        (
            (
                lambda md:
                    (al_bool((not (md is None))) and al_bool((syml in md)))
            )(stbl.get(("__mod_defs_" + mlow)))
            if (not (mlow is None))
            else None
        )
        if (not (stbl is None))
        else None
    )

# Check whether an inline module declares a given struct, type alias, or algebraic data type/variant.
def xar_mod_has_type_p(mlow, syml, stbl):
    return (
        al_bool((not (stbl is None))) and
        (al_bool((not (mlow is None))) and al_bool((("__mod_type_" + mlow + "/" + syml) in stbl)))
    )

# Return true when a raw type/variant name was declared directly at top level (never a module member).
def xar_top_type_p(raw, stbl):
    return (al_bool((not (stbl is None))) and al_bool((("__top_type_" + string_downcase(raw)) in stbl)))

# Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
# bare member name.
def xar_resolve_mod_sym(raw, is_type, env, stbl):
    if (stbl is None):
        return (None, None)
    else:
        low = string_downcase(raw)
        cm = xar_env_curmod(env)
        if (al_truthy(is_type) and al_truthy(xar_mod_has_type_p(cm, low, stbl))):
            return (cm, raw)
        else:
            n = al_len(raw)
            sl = xar_core_m_sym_slash(raw, n)
            if ((sl > 0) and (al_wrap((sl + 1)) < n)):
                pfx = string_downcase(al_sub(raw, 0, sl))
                mem = al_sub(raw, al_wrap((sl + 1)), n)
                al = xar_env_aliases(env)
                tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
                if (al_truthy(xar_inline_mod_p(tm, stbl)) and
                    (not al_truthy(xar_top_slash_sym_p(raw, xar_env_kw(env)))) and
                    (not (al_truthy(is_type) and
                        (not al_truthy(xar_mod_has_type_p(tm, string_downcase(mem), stbl))) and
                        al_truthy(xar_top_type_p(raw, stbl))))):
                    return (tm, mem)
                else:
                    return (None, None)
            else:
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

# Return the collision-resolved `__pascal_<key>` base recorded by the pre-scan, or NAME's plain
# PascalCase spelling when the symbol table has no entry.
# local
def xar_core_m_pascal_base(stbl, key, name):
    hit = (None if (stbl is None) else stbl.get(("__pascal_" + key)))
    if (hit is None):
        return xar_pascal_loop(name, 0, al_len(name), True, None)
    else:
        return hit

# Look up the PascalCase base the enclosing inline module declared for a type name, or nil outside a
# module or when the module declares no such type.
# local
def xar_core_m_curmod_pascal(raw, env, stbl):
    cm = (None if (env is None) else xar_env_curmod(env))
    if ((not (cm is None)) and (not (stbl is None))):
        return stbl.get(("__pascal_" + cm + "/" + string_downcase(raw)))
    else:
        return None

# Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
# types in Py/JS and honoring module-local declaration casing and colliding TS namespace aliases.
def xar_lookup_pascal_in(raw, env, stbl, kw, lang):
    if al_truthy(xar_str_eq2(lang, "py", "js")):
        tmod, mem = xar_resolve_mod_sym(raw, True, env, stbl)
        if (not (tmod is None)):
            mbase = xar_core_m_pascal_base(stbl, (tmod + "/" + string_downcase(mem)), mem)
            return xar_fix_ident_head((xar_mod_pascal_pfx(tmod, kw) + "__" + mbase), kw)
        else:
            return xar_lookup_pascal(raw, stbl, kw)
    elif al_equal(lang, "ts"):
        hit_cm = xar_core_m_curmod_pascal(raw, env, stbl)
        if (not (hit_cm is None)):
            return xar_fix_ident_head(hit_cm, kw)
        elif al_truthy(xar_top_type_p(raw, stbl)):
            return xar_lookup_pascal(raw, stbl, kw)
        else:
            tpfx, mem = xar_ts_resolve_alias_pfx(raw, env, stbl)
            if (not (tpfx is None)):
                al = xar_env_aliases(env)
                sl = xar_last_slash_loop(raw, 0, al_len(raw), -1)
                pfx_low = string_downcase(al_sub(raw, 0, sl))
                tm = (None if (al is None) else al.get(pfx_low))
                qlow = (string_downcase(mem) if (tm is None) else (tm + "/" + string_downcase(mem)))
                mbase = xar_core_m_pascal_base(stbl, qlow, mem)
                return (tpfx + "." + xar_fix_ident_head(mbase, kw))
            else:
                return xar_lookup_pascal(raw, stbl, kw)
    else:
        hit_cm = xar_core_m_curmod_pascal(raw, env, stbl)
        if (not (hit_cm is None)):
            return xar_fix_ident_head(hit_cm, kw)
        else:
            return xar_lookup_pascal(raw, stbl, kw)

# Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
# `mod/Type` paths only when the prefix is a declared module/alias and the name is not a top-level bare type.
def xar_lookup_pascal(raw, stbl, kw):
    n = al_len(raw)
    sl = xar_core_m_sym_slash(raw, n)
    if ((sl > 0) and
        (al_wrap((sl + 1)) < n) and
        al_truthy(xar_qual_prefix_ok(raw, al_sub(raw, 0, sl), kw)) and
        (not al_truthy(xar_top_type_p(raw, stbl)))):
        pfx = al_sub(raw, 0, sl)
        mem = al_sub(raw, al_wrap((sl + 1)), n)
        lang = xar_kw_lang_from_map(kw)
        sep = ("::" if al_equal(lang, "rust") else ".")
        mbase = xar_core_m_pascal_base(stbl, string_downcase(raw), mem)
        return (xar_fmt_mod_path(pfx, lang, kw) + sep + xar_fix_ident_head(mbase, kw))
    else:
        return xar_fix_ident_head(xar_core_m_pascal_base(stbl, string_downcase(raw), raw), kw)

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
    return [
        xar_env_rmap(env),
        used,
        xar_env_kw(env),
        xar_env_curmod(env),
        xar_env_aliases(env),
        xar_env_unqual(env)
    ]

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
    need_fresh = al_or(
        (
            al_bool((base in used))
            if al_truthy(al_or(xar_is_camel(lang), lambda: dedup_always))
            else None
        ),
        lambda: al_or(
            (al_bool((base in used)) if al_truthy(dedup_always) else None),
            lambda: al_bool((("int: " + base) in kw))
        )
    )
    chosen = (xar_env_fresh_loop(base, 2, used, kw) if al_truthy(need_fresh) else base)
    nrmap = map_put(rmap, raw, chosen)
    nused = map_put(map_put(used, chosen, True), ("__xar_loc_" + raw), True)
    return (chosen, [nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])

# Collect the `__xar_loc_*` shadow markers from a `used` map so a rebuilt body scope keeps knowing
# which raw names a binder masks.
def xar_env_loc_marks_loop(ks, acc):
    if (ks is None):
        return acc
    elif ((al_len(head(ks)) >= 10) and al_equal(al_sub(head(ks), 0, 10), "__xar_loc_")):
        return xar_env_loc_marks_loop(tail(ks), cons(head(ks), acc))
    else:
        return xar_env_loc_marks_loop(tail(ks), acc)

# Return the `__xar_loc_*` marker keys of a `used` map.
def xar_env_loc_marks(used):
    if (used is None):
        return None
    else:
        return xar_env_loc_marks_loop(map_keys(used), None)

# Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
# forced.
def xar_env_alloc_wild(raw_sym, env, lang, dedup_always):
    raw = (str(raw_sym) if symbolp(raw_sym) else "_")
    if (al_equal(raw, "_") and (not al_truthy(dedup_always))):
        return ("_", env)
    else:
        return xar_env_alloc(raw_sym, env, lang, dedup_always)

# Resolve a symbol reference through lexical renames and module scoping, optionally qualifying a
# bare Rust trait method with an unambiguous bound in scope.
def xar_env_lookup_in_opt(raw, env, stbl, lang, qual_bound: bool):
    hit = xar_env_rmap(env).get(raw)
    if (al_truthy(hit) and (not (al_equal(lang, "rust") and al_equal(hit, "_")))):
        return hit
    elif al_truthy(xar_str_eq2(lang, "py", "js")):
        tmod, mem = xar_resolve_mod_sym(raw, None, env, stbl)
        if (not (tmod is None)):
            kw = xar_env_kw(env)
            return xar_fix_ident_head((xar_mod_flat_pfx(tmod, lang, kw) + "__" + xar_sanitize_ident(mem, lang, kw)), kw)
        else:
            return xar_sanitize_ident(raw, lang, xar_env_kw(env))
    elif al_equal(lang, "ts"):
        tpfx, mem = xar_ts_resolve_alias_pfx(raw, env, stbl)
        if (not (tpfx is None)):
            kw = xar_env_kw(env)
            return (tpfx + "." + xar_sanitize_ident(mem, "ts", kw))
        else:
            kw = xar_env_kw(env)
            low = string_downcase(raw)
            cm = xar_env_curmod(env)
            uq = xar_env_unqual(env)
            has_tr = (al_bool((not (stbl is None))) and al_bool(("__has_traits" in stbl)))
            tm = (None if ((uq is None) or (not al_truthy(has_tr))) else uq.get(low))
            cm_tkey = (
                xar_method_trait((cm + "/" + low), stbl)
                if (al_truthy(has_tr) and (not (cm is None)))
                else None
            )
            cm_ext_fwd = (
                (
                    lambda recs:
                        (
                            al_bool((not (recs is None))) and
                            al_bool((not al_equal(xar_impl_rec_mod(xar_list_last(recs)), cm)))
                        )
                )(xar_trait_impl_recs(cm_tkey, stbl))
                if (not (cm_tkey is None))
                else None
            )
            if ((not (tm is None)) and al_truthy(xar_inline_mod_p(tm, stbl))):
                return (xar_fmt_mod_path(tm, "ts", kw) + "." + xar_sanitize_ident(raw, "ts", kw))
            elif al_truthy(cm_ext_fwd):
                return (xar_fmt_mod_path(cm, "ts", kw) + "." + xar_sanitize_ident(raw, "ts", kw))
            else:
                return xar_sanitize_ident(raw, lang, kw)
    elif al_equal(lang, "rust"):
        kw = xar_env_kw(env)
        id = xar_sanitize_ident(raw, lang, kw)
        tv = (xar_cur_bound_tv_in(raw, env, stbl) if al_truthy(qual_bound) else None)
        cm = xar_env_curmod(env)
        if (not (tv is None)):
            return (tv + "::" + xar_sanitize_ident(xar_key_base(raw), lang, kw))
        elif al_equal(id, "_"):
            return "_wild"
        elif ((not (cm is None)) and
            (not (stbl is None)) and
            ("__has_traits" in stbl) and
            (bytes_find_byte(raw, 0, 47) < 0) and
            (not al_truthy(xar_mod_has_def_p(cm, string_downcase(raw), stbl))) and
            al_truthy((
                lambda tl, mlow:
                    (
                        (xar_trait_owns_method_p(tl, mlow, stbl) if (xar_key_mod(tl) is None) else None)
                        if (not (tl is None))
                        else None
                    )
            )(*(xar_method_trait_in(raw, env, stbl))))):
            return ("crate::" + id)
        else:
            return id
    else:
        return xar_sanitize_ident(raw, lang, xar_env_kw(env))

# Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS) or
# colliding TS namespace alias expansion, then base sanitization.
def xar_env_lookup_in(raw, env, stbl, lang):
    return xar_env_lookup_in_opt(raw, env, stbl, lang, True)

# Look up a symbol's rendered identifier in the current lexical environment without inline-module
# resolution.
def xar_env_lookup(sym_2, env, lang):
    return xar_env_lookup_in(str(sym_2), env, None, lang)

# Look up a raw symbol string's rendered identifier in the current lexical environment.
def xar_env_lookup_str(raw, env, lang):
    return xar_env_lookup_in(raw, env, None, lang)

# Exclude the reader's two distinguished constants from identifier mangling.
# local
def xar_mangle_symbol_p(x) -> bool:
    return (symbolp(x) and (al_bool((not (x is None))) and al_bool((not al_eq(x, True)))))

# Walk list spines directly, saving a continuation only for a compound child with remaining siblings.
# local
# !unique: seen: (!map any bool)
def xar_collect_syms(x, stk: list[Any], seen: dict[Any, bool], acc: XarStrList) -> XarStrList:
    if pairp(x):
        head_2 = head(x)
        tail_2 = tail(x)
        if (pairp(head_2) or vecp(head_2)):
            return xar_collect_syms(head_2, (stk if (tail_2 is None) else cons(tail_2, stk)), seen, acc)
        elif (al_truthy(xar_mangle_symbol_p(head_2)) and (not (head_2 in seen))):
            return xar_collect_syms(tail_2, stk, map_put(seen, head_2, True), cons(str(head_2), acc))
        else:
            return xar_collect_syms(tail_2, stk, seen, acc)
    elif vecp(x):
        return xar_collect_syms(xar_vec_to_list(x), stk, seen, acc)
    else:
        found = (al_bool((not (x in seen))) if al_truthy(xar_mangle_symbol_p(x)) else None)
        if (stk is None):
            return reverse((cons(str(x), acc) if al_truthy(found) else acc))
        elif al_truthy(found):
            return xar_collect_syms(head(stk), tail(stk), map_put(seen, x, True), cons(str(x), acc))
        else:
            return xar_collect_syms(head(stk), tail(stk), seen, acc)

# Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
# form.
def xar_mangle_fresh(base: str, k: int, taken: dict[Any, Any], bases: XarStrSet) -> str:
    cand = (base + "_" + str(k))
    if ((cand in taken) or (cand in bases)):
        return xar_mangle_fresh(base, al_wrap((k + 1)), taken, bases)
    else:
        return cand

# Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
# emitted helpers.
def xar_mangle_reserved(lang: str) -> dict[Any, Any]:
    return xar_list_to_set(xar_helper_names())

# Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
# name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
# the builtin that legitimately owns the name (not defined by the program) keeps it.
def xar_internal_names() -> XarStrSet:
    return xar_list_to_set([
        "sym",
        "cons",
        "head",
        "tail",
        "concat",
        "apply",
        "isStruct",
        "raise_err",
        "catch_return",
        "return_val",
        "string_to_symbol",
        "map_put",
        "map_del",
        "force",
        "par_let",
        "parLet",
        "print",
        "str",
        "int",
        "list",
        "sum",
        "max",
        "min",
        "abs",
        "len",
        "isinstance",
        "float",
        "bool",
        "range",
        "dict",
        "set",
        "tuple",
        "String",
        "Number",
        "BigInt",
        "Math",
        "Array",
        "Map",
        "Error",
        "Object",
        "TextEncoder",
        "TextDecoder",
        "Float32Array",
        "Float64Array",
        "Int32Array",
        "Uint8Array",
        "Infinity",
        "NaN",
        "undefined",
        "vec",
        "Vec",
        "Some",
        "None",
        "Ok",
        "Err",
        "Box",
        "Val",
        "Option",
        "Result",
        "String",
        "f64",
        "i64",
        "AlienTruthy",
        "is_alien_truthy",
        "alien_truthy_always"
    ])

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
        elif ((al_eq(head(f), sym("def")) or
                al_eq(head(f), sym("defun")) or
                al_eq(head(f), sym("def-")) or
                al_eq(head(f), sym("defun-local"))) and
            pairp(tail(f)) and
            al_truthy(xar_fn_hdr_p(head(tail(f))))):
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
            return xar_qual_mods_loop(rest, (
                map_put(a1, ("qm: " + string_downcase(str(alias))), True)
                if (al_truthy(has_al) and symbolp(alias))
                else a1
            ))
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

# Record one `tl:` mark for a slash-bearing top-level name, unless the module its prefix names
# defines that exact member itself, so genuine `module/member` references keep splitting.
def xar_top_slash_mark_one(nm, stbl, kw):
    low = string_downcase(nm)
    n = al_len(low)
    sl = xar_last_slash_loop(low, 0, n, -1)
    if ((sl > 0) and
        (al_wrap((sl + 1)) < n) and
        (not al_truthy(xar_mod_has_def_p(al_sub(low, 0, sl), al_sub(low, al_wrap((sl + 1)), n), stbl))) and
        (not al_truthy(xar_mod_has_type_p(al_sub(low, 0, sl), al_sub(low, al_wrap((sl + 1)), n), stbl)))):
        return map_put(kw, ("tl: " + low), True)
    else:
        return kw

# Mark a top-level struct's field accessors and updaters (`X-field`, `X-with-field`) so they stay
# whole names when the struct's own name contains a slash.
def xar_top_slash_field_marks(base, fields, stbl, kw):
    if (fields is None):
        return kw
    else:
        f = string_downcase(str(head(fields)))
        return xar_top_slash_field_marks(base, tail(fields), stbl, xar_top_slash_mark_one((base + "-with-" + f), stbl, xar_top_slash_mark_one((base + "-" + f), stbl, kw)))

# Walk the symbol table and mark every slash-bearing top-level declaration plus its derived
# `make-`/`-p`/field helpers, so `|m/s-x|` reads as an accessor of top-level `|m/s|`, not module `m`.
def xar_top_slash_marks_loop(ks, stbl, kw):
    if (ks is None):
        return kw
    else:
        k = head(ks)
        if ((al_len(k) > 11) and
            al_equal(al_sub(k, 0, 11), "__top_type_") and
            (xar_last_slash_loop(k, 11, al_len(k), -1) > 0)):
            base = al_sub(k, 11, al_len(k))
            kw1 = xar_top_slash_mark_one(base, stbl, kw)
            kw2 = xar_top_slash_mark_one(("make-" + base), stbl, kw1)
            kw3 = xar_top_slash_mark_one((base + "-p"), stbl, kw2)
            return xar_top_slash_marks_loop(tail(ks), stbl, xar_top_slash_field_marks(base, stbl.get(base), stbl, kw3))
        else:
            return xar_top_slash_marks_loop(tail(ks), stbl, kw)

# Seed a keyword table with the program's top-level slash-name marks before any identifier is
# sanitized, so mangling and rendering agree on which names are module-qualified.
def xar_top_slash_marks(stbl, kw):
    if (stbl is None):
        return kw
    else:
        return xar_top_slash_marks_loop(map_keys(stbl), stbl, kw)

# Collect the raw `make-<struct>` constructor names the Rust backend synthesizes. They never appear as symbols in
# the source, so without them the mangling table is not injective over the names actually emitted: `(struct a-b ...)`
# beside `(struct a_b ...)`, or `(struct point ...)` beside a user `make_point` def, would collide on one `pub fn`.
def xar_synth_ctor_names(stk, seen, acc):
    if (stk is None):
        return reverse(acc)
    else:
        f = head(stk)
        rest = tail(stk)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_synth_ctor_names(rest, seen, acc)
        elif (al_eq(head(f), sym("module")) and pairp(tail(f))):
            return xar_synth_ctor_names(xar_append_fast(tail(tail(f)), rest), seen, acc)
        elif ((al_eq(head(f), sym("struct")) or al_eq(head(f), sym("defstruct"))) and pairp(tail(f))):
            _ssym, sraw, _tps = xar_split_type_hdr(head(tail(f)))
            nm = ("make-" + sraw)
            if (al_num_eq(al_len(sraw), 0) or (nm in seen)):
                return xar_synth_ctor_names(rest, seen, acc)
            else:
                return xar_synth_ctor_names(rest, map_put(seen, nm, True), cons(nm, acc))
        else:
            return xar_synth_ctor_names(rest, seen, acc)

# Build the seen-set of already-collected program symbols so a synthesized constructor name is never mangled twice.
def xar_name_set(names: XarStrList, acc: XarStrSet) -> XarStrSet:
    if (names is None):
        return acc
    else:
        return xar_name_set(tail(names), map_put(acc, head(names), True))

# Build the per-target keyword + injective-mangling table (`qm:`, `tl:`, `int:`, `mg:`, `out:`) for
# an entire parsed program.
def xar_build_mangle(forms, lang: str, stbl) -> dict[Any, Any]:
    kw00 = map_put(xar_kw_map(lang), "qm-on", True)
    kw0 = xar_top_slash_marks(stbl, xar_merge_map(kw00, xar_qual_mods_loop(forms, {})))
    names0 = xar_collect_syms(forms, None, {}, None)
    names = (
        xar_append_fast(names0, xar_synth_ctor_names(forms, xar_name_set(names0, {}), None))
        if al_equal(lang, "rust")
        else names0
    )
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

# Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key,
# preserving slashes inside top-level bare symbols while stripping inline module prefixes.
def xar_pascal_ulow(k: str, stbl: dict[Any, Any]) -> str:
    low = al_sub(k, 9, al_len(k))
    if (("__top_type_" + low) in stbl):
        return low
    else:
        sl = bytes_find_byte(low, 0, 47)
        if ((sl > 0) and
            (al_wrap((sl + 1)) < al_len(low)) and
            al_truthy(xar_inline_mod_p(al_sub(low, 0, sl), stbl))):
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
        if (al_truthy(xar_pascal_key_p(k)) and (not (("low: " + xar_pascal_ulow(k, stbl)) in bases))):
            ul = xar_pascal_ulow(k, stbl)
            return xar_pascal_collect(tail(ks), stbl, map_put(map_put(bases, ("low: " + ul), stbl.get(k)), ("all: " + stbl.get(k)), True), cons(ul, order))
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
        hit = (final.get(xar_pascal_ulow(k, stbl)) if al_truthy(xar_pascal_key_p(k)) else None)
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

# Lowercased parameter name of one generic header element: a bare type parameter, or the head of a
# Wave-T9C constrained group `(a Ord Show)`.
def xar_tparam_elt_name(x) -> str:
    if (pairp(x) and symbolp(head(x))):
        return string_downcase(str(head(x)))
    else:
        return string_downcase(str(x))

# Collect the raw (case-preserving) names of a proper symbol list, used for Wave-T9C constraint
# names so targets can render `A: Ord` with the declaration's own spelling.
def xar_sym_raw_strs(xs, acc: XarStrList) -> XarStrList:
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_sym_raw_strs(tail(xs), cons(str(head(xs)), acc))
    else:
        return reverse(acc)

# Constraint names declared on one generic header element, in source order, empty for an
# unconstrained parameter.
def xar_tparam_elt_constraints(x) -> XarStrList:
    if (pairp(x) and al_truthy(xar_proper_list_p(x)) and symbolp(head(x))):
        return xar_sym_raw_strs(tail(x), None)
    else:
        return None

# Extract lowercased generic type parameter names from a parameterized type header, accepting the
# Wave-T9C constrained form `(a Ord)` beside a bare `a`.
def xar_tparam_strs(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_tparam_strs(tail(xs), cons(xar_tparam_elt_name(head(xs)), acc))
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

# Recognize a Wave-T9C constrained generic header element `(a Ord Show)`: a type-parameter symbol
# followed by at least one trait-constraint name.
def xar_tparam_constrained_p(x) -> bool:
    return (
        (
            (
                (
                    ((xar_all_syms_p(tail(x)) if pairp(tail(x)) else None) if (not al_eq(head(x), True)) else None)
                    if (not (head(x) is None))
                    else None
                )
                if symbolp(head(x))
                else None
            )
            if al_truthy(xar_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)`
# list whose parameters are bare symbols or Wave-T9C constrained groups.
def xar_fn_hdr_p(hdr):
    return (
        True
        if symbolp(hdr)
        else (
            (
                (
                    (
                        (
                            xar_all_p(tail(hdr), (lambda x: (True if symbolp(x) else xar_tparam_constrained_p(x))))
                            if (not al_eq(head(hdr), True))
                            else None
                        )
                        if (not (head(hdr) is None))
                        else None
                    )
                    if symbolp(head(hdr))
                    else None
                )
                if al_truthy(xar_proper_list_p(hdr))
                else None
            )
            if pairp(hdr)
            else None
        )
    )

# Build the `lowercased parameter -> constraint names` map of a generic header tail, the single
# source every target renderer reads Wave-T9C bounds from.
def xar_hdr_constraints_loop(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        cs = xar_tparam_elt_constraints(head(xs))
        return xar_hdr_constraints_loop(tail(xs), (acc if (cs is None) else map_put(acc, xar_tparam_elt_name(head(xs)), cs)))
    else:
        return acc

# Constraint map of a `def` header (empty when the declaration constrains nothing).
def xar_hdr_constraints(hdr):
    if (pairp(hdr) and symbolp(head(hdr))):
        return xar_hdr_constraints_loop(tail(hdr), {})
    else:
        return {}

# Constraint-name lists aligned with a declaration's value type parameters, so bound rendering
# walks parameters and bounds in lockstep.
def xar_tparam_bounds(tps, cmap, acc):
    if (tps is None):
        return reverse(acc)
    else:
        return xar_tparam_bounds(tail(tps), cmap, cons(al_map_get_or(cmap, head(tps), None), acc))

# True when at least one of a declaration's type parameters carries a Wave-T9C constraint.
def xar_any_bounds_p(bounds) -> bool:
    if (bounds is None):
        return None
    elif (not (head(bounds) is None)):
        return True
    else:
        return xar_any_bounds_p(tail(bounds))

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

# Check whether a string already appears in a string list.
def xar_str_in_list_p(s: str, xs: XarStrList) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), s):
        return True
    else:
        return xar_str_in_list_p(s, tail(xs))

# Index one parameter's constraints by canonical trait key, preserving every parameter that carries
# the same trait in declaration order so multi-parameter Rust call sites can pick the matching bound.
def xar_bounds_add_traits(cs, tvname: str, env, stbl, acc):
    if (cs is None):
        return acc
    else:
        return xar_bounds_add_traits(tail(cs), tvname, env, stbl, (
            lambda k:
                (
                    lambda prev:
                        (
                            acc
                            if al_truthy(xar_str_in_list_p(tvname, prev))
                            else map_put(acc, k, xar_append_fast(prev, [tvname]))
                        )
                )(al_map_get_or(acc, k, None))
        )(xar_resolve_trait_key_env(head(cs), env, stbl)))

# Walk a declaration's parameters and constraint lists in lockstep, building `trait-key -> rendered
# parameter list`.
def xar_stbl_bounds_map(tps, bounds, tpset, env, stbl, acc):
    if (tps is None):
        return acc
    else:
        tv = al_map_get_or(tpset, head(tps), head(tps))
        cs = (None if (bounds is None) else head(bounds))
        return xar_stbl_bounds_map(tail(tps), (None if (bounds is None) else tail(bounds)), tpset, env, stbl, (acc if (cs is None) else xar_bounds_add_traits(cs, tv, env, stbl, acc)))

# Attach the enclosing declaration's Wave-T9C bounds to a symbol-table copy, resolving each trait
# name in `env` so Rust call sites qualify module-scoped trait methods as `A::m(..)` too.
def xar_stbl_with_bounds_in(stbl, env, tps, bounds, tpset):
    m = xar_stbl_bounds_map(tps, bounds, tpset, env, stbl, {})
    if al_num_eq(al_len(map_keys(m)), 0):
        return stbl
    else:
        return map_put(({} if (stbl is None) else stbl), "__cur_bounds", m)

# Attach top-level Wave-T9C bounds to a symbol-table copy when no module scope is active.
def xar_stbl_with_bounds(stbl, tps, bounds, tpset):
    return xar_stbl_with_bounds_in(stbl, None, tps, bounds, tpset)

# All rendered type parameters in scope whose bound declares a trait method resolved in `env`, in declaration order.
def xar_cur_bound_tvs_in(raw: str, env, stbl):
    if (stbl is None):
        return None
    else:
        bm = stbl.get("__cur_bounds")
        if (bm is None):
            return None
        else:
            tl, _mlow = xar_method_trait_in(raw, env, stbl)
            if (tl is None):
                return None
            else:
                return bm.get(tl)

# All rendered type parameters in scope whose bound declares a bare trait method, in declaration order.
def xar_cur_bound_tvs(mlow: str, stbl):
    return xar_cur_bound_tvs_in(mlow, None, stbl)

# Unambiguous rendered type parameter whose bound declares a trait method resolved in `env`, or `nil`.
def xar_cur_bound_tv_in(raw: str, env, stbl):
    tvs = xar_cur_bound_tvs_in(raw, env, stbl)
    if (pairp(tvs) and (tail(tvs) is None)):
        return head(tvs)
    else:
        return None

# Unambiguous rendered type parameter whose bound declares a bare trait method, or `nil`.
def xar_cur_bound_tv(mlow: str, stbl):
    return xar_cur_bound_tv_in(mlow, None, stbl)

# Record typed parameter raw type expressions into `acc`, clearing untyped names so shadowing stays
# accurate when Rust resolves trait dispatch arguments.
def xar_stbl_put_param_tys_loop(params, acc):
    if (not pairp(params)):
        return acc
    elif (symbolp(head(params)) and al_equal(string_downcase(str(head(params))), "&rest")):
        return xar_stbl_put_param_tys_loop(tail(params), acc)
    else:
        psym, has_ty, ty, _hp, _pr = xar_split_typed_param(head(params))
        k = string_downcase(str(psym))
        return xar_stbl_put_param_tys_loop(tail(params), (map_put(acc, k, ty) if al_truthy(has_ty) else map_put(acc, k, None)))

# Attach the enclosing function's parameter type expressions to `stbl` for Rust trait-call dispatch
# and non-Clone function-argument handling.
def xar_stbl_with_param_tys(stbl, params):
    prev = ({} if (stbl is None) else al_map_get_or(stbl, "__cur_var_tys", {}))
    return map_put(({} if (stbl is None) else stbl), "__cur_var_tys", xar_stbl_put_param_tys_loop(params, prev))

# Check whether a raw Alien type expression is a `(fn ...)` / `(function ...)` type (ignoring `!`).
def xar_ty_is_fn_p(ty) -> bool:
    return (
        (
            (
                lambda _isb, hn:
                    xar_str_eq2(hn, "fn", "function")
            )(*(xar_strip_bang(string_downcase(str(head(ty))))))
            if symbolp(head(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Extract the compile-time length of a sized vector type (`(f64-vec N)`, `(vec T N)`, `(pvec T N)`),
# or `-1` when the type is not length-indexed.
def xar_ty_sized_len(ty) -> int:
    if (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        if al_truthy(xar_prim_vec_head_p(hn)):
            return xar_prim_vec_len(tail(ty))
        elif (al_equal(hn, "vec") or al_equal(hn, "pvec")):
            return xar_vec_tail_len(tail(ty))
        else:
            return -1
    else:
        return -1

# Last element of a non-empty proper list, used to inspect the tail value of a `progn` expression.
def xar_list_last(xs):
    if (not pairp(xs)):
        return None
    elif (not pairp(tail(xs))):
        return head(xs)
    else:
        return xar_list_last(tail(xs))

# Best-effort inference of a call argument's raw Alien type expression from literals, tracked
# parameter/local types, container indexing, primitive ops, and simple conditionals.
def xar_infer_arg_ty(arg, stbl):
    if (stbl is None):
        return None
    elif f64p(arg):
        return sym("f64")
    elif numberp(arg):
        return sym("i64")
    elif stringp(arg):
        return sym("str")
    elif al_eq(arg, True):
        return sym("bool")
    elif (symbolp(arg) and (not (arg is None))):
        vt = stbl.get("__cur_var_tys")
        if (vt is None):
            return None
        else:
            return vt.get(string_downcase(str(arg)))
    elif (pairp(arg) and symbolp(head(arg))):
        hn = string_downcase(str(head(arg)))
        args = tail(arg)
        if ((al_equal(hn, "at") or
                al_equal(hn, "vec-ref") or
                al_equal(hn, "pvec-ref") or
                al_equal(hn, "vec-get-or") or
                al_equal(hn, "pvec-get-or") or
                al_equal(hn, "car") or
                al_equal(hn, "list-head-or")) and
            pairp(args)):
            cty = xar_infer_arg_ty(head(args), stbl)
            if (pairp(cty) and symbolp(head(cty)) and pairp(tail(cty))):
                _isb, chn = xar_strip_bang(string_downcase(str(head(cty))))
                if (al_equal(chn, "vec") or al_equal(chn, "pvec") or al_equal(chn, "list")):
                    return head(tail(cty))
                else:
                    return None
            else:
                return None
        elif (al_equal(hn, "if") and pairp(args) and pairp(tail(args))):
            t1 = xar_infer_arg_ty(head(tail(args)), stbl)
            if (not (t1 is None)):
                return t1
            elif pairp(tail(tail(args))):
                return xar_infer_arg_ty(head(tail(tail(args))), stbl)
            else:
                return None
        elif (al_equal(hn, "progn") and pairp(args)):
            return xar_infer_arg_ty(xar_list_last(args), stbl)
        elif (al_equal(hn, "fx+") or
            al_equal(hn, "fx-") or
            al_equal(hn, "fx*") or
            al_equal(hn, "fx/") or
            al_equal(hn, "fxmod") or
            al_equal(hn, "fxand") or
            al_equal(hn, "fxor") or
            al_equal(hn, "fxxor") or
            al_equal(hn, "fxshl") or
            al_equal(hn, "fxshr") or
            al_equal(hn, "+") or
            al_equal(hn, "-") or
            al_equal(hn, "*") or
            al_equal(hn, "/") or
            al_equal(hn, "mod") or
            al_equal(hn, "len") or
            al_equal(hn, "str-len") or
            al_equal(hn, "vec-len") or
            al_equal(hn, "pvec-len") or
            al_equal(hn, "int")):
            return sym("i64")
        elif (al_equal(hn, "f64+") or
            al_equal(hn, "f64-") or
            al_equal(hn, "f64*") or
            al_equal(hn, "f64/") or
            al_equal(hn, "f64-sqrt") or
            al_equal(hn, "f64")):
            return sym("f64")
        elif (al_equal(hn, "cat") or
            al_equal(hn, "str") or
            al_equal(hn, "sub") or
            al_equal(hn, "string-append") or
            al_equal(hn, "substring")):
            return sym("str")
        elif (al_equal(hn, "not") or
            al_equal(hn, "=") or
            al_equal(hn, "<") or
            al_equal(hn, ">") or
            al_equal(hn, "<=") or
            al_equal(hn, ">=") or
            al_equal(hn, "fx=") or
            al_equal(hn, "fx<") or
            al_equal(hn, "fx>") or
            al_equal(hn, "fx<=") or
            al_equal(hn, "fx>=") or
            al_equal(hn, "f64=") or
            al_equal(hn, "f64<") or
            al_equal(hn, "f64>") or
            al_equal(hn, "equal") or
            al_equal(hn, "eq") or
            al_equal(hn, "null")):
            return sym("bool")
        else:
            return None
    else:
        return None

# Update `__cur_var_tys` for parallel `let`/`par-let` bindings so local aliases propagate type
# parameters and shadowed names never leak outer types.
def xar_stbl_let_tys_loop(bnds, outer_stbl, acc):
    if (not pairp(bnds)):
        return acc
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        ity = (ty if al_truthy(has_ty) else xar_infer_arg_ty(rhs, outer_stbl))
        return xar_stbl_let_tys_loop(tail(bnds), outer_stbl, map_put(acc, string_downcase(str(sym_2)), ity))

# Update `__cur_var_tys` sequentially for `let*` bindings.
def xar_stbl_letstar_tys_loop(bnds, stbl):
    if (not pairp(bnds)):
        return stbl
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        ity = (ty if al_truthy(has_ty) else xar_infer_arg_ty(rhs, stbl))
        vt = al_map_get_or(stbl, "__cur_var_tys", {})
        st2 = map_put(stbl, "__cur_var_tys", map_put(vt, string_downcase(str(sym_2)), ity))
        return xar_stbl_letstar_tys_loop(tail(bnds), st2)

# Return an updated `stbl` carrying `let`/`par-let`/`let*` binding types when Rust trait bounds or
# trait declarations are active, leaving `stbl` untouched otherwise.
def xar_stbl_let_tys(stbl, bnds, is_star: bool, lang: str):
    if (al_equal(lang, "rust") and
        (not (stbl is None)) and
        (("__cur_bounds" in stbl) or ("__has_traits" in stbl))):
        if al_truthy(is_star):
            return xar_stbl_letstar_tys_loop(bnds, stbl)
        else:
            vt = al_map_get_or(stbl, "__cur_var_tys", {})
            return map_put(stbl, "__cur_var_tys", xar_stbl_let_tys_loop(bnds, stbl, vt))
    else:
        return stbl

# Return an updated `stbl` recording lambda parameter types when Rust trait bounds or traits are active.
def xar_stbl_lambda_tys(stbl, params, lang: str):
    if (al_equal(lang, "rust") and
        (not (stbl is None)) and
        (("__cur_bounds" in stbl) or ("__has_traits" in stbl))):
        return xar_stbl_with_param_tys(stbl, params)
    else:
        return stbl

# Update `__cur_var_tys` for `mv-let`/`bind` binders: declared binder types win, then element types
# inferred from a direct `(values ...)` (or single-value) producer, else `nil` to clear shadowed outer types.
def xar_stbl_mvlet_tys_loop(vars, vals, outer_stbl, acc):
    if (not pairp(vars)):
        return acc
    else:
        sym_2, has_ty, ty = xar_split_let_lhs(head(vars))
        has_v = pairp(vals)
        ity = (ty if al_truthy(has_ty) else (xar_infer_arg_ty(head(vals), outer_stbl) if al_truthy(has_v) else None))
        acc2 = (
            map_put(acc, string_downcase(str(sym_2)), ity)
            if (symbolp(sym_2) and (not al_equal(str(sym_2), "_")))
            else acc
        )
        return xar_stbl_mvlet_tys_loop(tail(vars), (tail(vals) if al_truthy(has_v) else None), outer_stbl, acc2)

# Return an updated `stbl` recording `mv-let`/`bind` binder types when Rust trait bounds or traits are active.
def xar_stbl_mvlet_tys(stbl, vars, prod, lang: str):
    if (al_equal(lang, "rust") and
        (not (stbl is None)) and
        (("__cur_bounds" in stbl) or ("__has_traits" in stbl)) and
        al_truthy(xar_proper_list_p(vars))):
        vals = (tail(prod) if (pairp(prod) and symbolp(head(prod)) and al_equal(string_downcase(str(head(prod))), "values")) else ([prod] if (pairp(vars) and (tail(vars) is None)) else None))
        vt = al_map_get_or(stbl, "__cur_var_tys", {})
        return map_put(stbl, "__cur_var_tys", xar_stbl_mvlet_tys_loop(vars, vals, stbl, vt))
    else:
        return stbl

# Propagate struct/ADT field types into constructor sub-patterns and clear/retype shadowed match binders.
def xar_stbl_pat_tys_fields(args, ftys, env, stbl, vt):
    if (not pairp(args)):
        return vt
    else:
        ft = (head(ftys) if pairp(ftys) else None)
        frem = (tail(ftys) if pairp(ftys) else None)
        return xar_stbl_pat_tys_fields(tail(args), frem, env, stbl, xar_stbl_pat_tys_loop(head(args), ft, env, stbl, vt))

# Apply `xar-stbl-pat-tys-loop` across every branch of an `(or ...)` pattern.
def xar_stbl_pat_tys_or(alts, hint, env, stbl, vt):
    if (not pairp(alts)):
        return vt
    else:
        return xar_stbl_pat_tys_or(tail(alts), hint, env, stbl, xar_stbl_pat_tys_loop(head(alts), hint, env, stbl, vt))

# Record every symbol bound by `pat` in `vt`, using `hint` or resolved struct/ADT field types so shadowed
# names never retain an outer type-parameter binding inside match guards or bodies.
def xar_stbl_pat_tys_loop(pat, hint, env, stbl, vt):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or f64p(pat) or stringp(pat)):
        return vt
    elif symbolp(pat):
        nm = str(pat)
        if (al_equal(nm, "_") or
            al_equal(nm, "nil") or
            al_equal(nm, "t") or
            al_truthy(xar_adt_zero_field_in_p(pat, env, stbl))):
            return vt
        else:
            return map_put(vt, string_downcase(nm), hint)
    elif (not pairp(pat)):
        return vt
    elif (symbolp(head(pat)) and
        (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
        return vt
    elif symbolp(head(pat)):
        hn = str(head(pat))
        args = tail(pat)
        if al_equal(hn, "or"):
            return xar_stbl_pat_tys_or(args, hint, env, stbl, vt)
        else:
            ftys = xar_stbl_get_field_tys_in(hn, env, stbl)
            return xar_stbl_pat_tys_fields(args, ftys, env, stbl, vt)
    else:
        return vt

# Clear the transient match-scrutinee type hint on `stbl` before descending into an inner arm or `recv-match`.
def xar_stbl_clear_match_scrut(stbl):
    if ((not (stbl is None)) and ("__cur_match_scrut_ty" in stbl)):
        return map_put(stbl, "__cur_match_scrut_ty", None)
    else:
        return stbl

# Return an updated `stbl` carrying pattern binder types for a `match`/`recv-match` arm when Rust trait
# bounds or traits are active.
def xar_stbl_pat_tys(stbl, pat, env, lang: str):
    if (al_equal(lang, "rust") and
        (not (stbl is None)) and
        (("__cur_bounds" in stbl) or ("__has_traits" in stbl))):
        hint = stbl.get("__cur_match_scrut_ty")
        vt = al_map_get_or(stbl, "__cur_var_tys", {})
        st2 = map_put(stbl, "__cur_var_tys", xar_stbl_pat_tys_loop(pat, hint, env, stbl, vt))
        return xar_stbl_clear_match_scrut(st2)
    else:
        return stbl

# Collect all parameter indices of a trait method whose declared type is the trait's type variable.
def xar_trait_dispatch_idxs_loop(params, tyvar: str, i: int, acc):
    if (not pairp(params)):
        return reverse(acc)
    else:
        _ps, has_ty, ty = xar_split_typed_item(head(params))
        return xar_trait_dispatch_idxs_loop(tail(params), tyvar, al_wrap((i + 1)), (
            cons(i, acc)
            if (al_truthy(has_ty) and symbolp(ty) and al_equal(string_downcase(str(ty)), tyvar))
            else acc
        ))

# All parameter indices of trait method `mlow` declared with the trait's implementing type variable.
def xar_trait_dispatch_idxs(mlow: str, tf):
    if (tf is None):
        return [0]
    else:
        _tr, tyvar = xar_trait_hdr(tf)
        decls = xar_filter(xar_trait_methods(tf), (lambda d: al_equal(string_downcase(str(head(d))), mlow)))
        if ((decls is None) or al_equal(tyvar, "")):
            return None
        else:
            return xar_trait_dispatch_idxs_loop(head(tail(head(decls))), tyvar, 0, None)

# Resolve an inferred raw type expression to a matching rendered type parameter in `tvs`, or `nil`.
def xar_ty_match_bound_tv(aty, tpset, tvs: XarStrList):
    if (symbolp(aty) and (not (tpset is None))):
        _isb, nm = xar_strip_bang(string_downcase(str(aty)))
        tv = tpset.get(nm)
        if (stringp(tv) and al_truthy(xar_str_in_list_p(tv, tvs))):
            return tv
        else:
            return None
    else:
        return None

# Pick the qualifying Rust type parameter by checking the trait method's dispatch argument indices.
def xar_rust_pick_tv_from_idxs(idxs, args, nargs: int, tpset, tvs: XarStrList, stbl):
    if (idxs is None):
        return None
    else:
        idx = head(idxs)
        if ((idx >= 0) and (idx < nargs)):
            hit = xar_ty_match_bound_tv(xar_infer_arg_ty(nth(idx, args), stbl), tpset, tvs)
            if (not (hit is None)):
                return hit
            else:
                return xar_rust_pick_tv_from_idxs(tail(idxs), args, nargs, tpset, tvs, stbl)
        else:
            return xar_rust_pick_tv_from_idxs(tail(idxs), args, nargs, tpset, tvs, stbl)

# Fallback scan across all call arguments when no trait dispatch index matched.
def xar_rust_pick_tv_from_args(args, tpset, tvs: XarStrList, stbl):
    if (not pairp(args)):
        return None
    else:
        hit = xar_ty_match_bound_tv(xar_infer_arg_ty(head(args), stbl), tpset, tvs)
        if (not (hit is None)):
            return hit
        else:
            return xar_rust_pick_tv_from_args(tail(args), tpset, tvs, stbl)

# True when a call argument is a concrete literal or carries a known non-type-parameter type.
def xar_rust_arg_is_concrete_p(arg, tpset, stbl) -> bool:
    if (numberp(arg) or f64p(arg) or stringp(arg) or (arg is None) or al_eq(arg, True)):
        return True
    else:
        aty = xar_infer_arg_ty(arg, stbl)
        if (aty is None):
            return None
        elif symbolp(aty):
            _isb, nm = xar_strip_bang(string_downcase(str(aty)))
            return (al_bool((tpset is None)) or al_bool((not (nm in tpset))))
        else:
            return True

# True when any trait-dispatch argument at indices `idxs` is concrete rather than a type parameter.
def xar_rust_any_idx_concrete_p(idxs, args, nargs: int, tpset, stbl) -> bool:
    if (idxs is None):
        return None
    else:
        idx = head(idxs)
        if ((idx >= 0) and
            (idx < nargs) and
            al_truthy(xar_rust_arg_is_concrete_p(nth(idx, args), tpset, stbl))):
            return True
        else:
            return xar_rust_any_idx_concrete_p(tail(idxs), args, nargs, tpset, stbl)

# Pick the Rust type parameter (`A`, `B`, ...) that qualifies a trait-method call site resolved in `env`
# from its actual dispatch arguments, or `nil` when the call should stay unqualified.
def xar_rust_call_bound_tv_in(raw: str, args, env, stbl):
    tvs = xar_cur_bound_tvs_in(raw, env, stbl)
    if (tvs is None):
        return None
    else:
        tl, mlow = xar_method_trait_in(raw, env, stbl)
        tpset = xar_eff_tpset(None, stbl)
        tf = (None if (tl is None) else xar_trait_form_of(tl, stbl))
        idxs = xar_trait_dispatch_idxs(mlow, tf)
        nargs = xar_proper_list_len(args)
        hit = xar_rust_pick_tv_from_idxs(idxs, args, nargs, tpset, tvs, stbl)
        if (not (hit is None)):
            return hit
        elif (tail(tvs) is None):
            if al_truthy(xar_rust_any_idx_concrete_p(idxs, args, nargs, tpset, stbl)):
                return None
            else:
                return head(tvs)
        else:
            return xar_rust_pick_tv_from_args(args, tpset, tvs, stbl)

# Pick the Rust type parameter qualifying a bare trait-method call site without module context.
def xar_rust_call_bound_tv(raw: str, args, stbl):
    return xar_rust_call_bound_tv_in(raw, args, None, stbl)

# Prepare arguments for a Rust bound-qualified trait call: borrow `(fn ...)`-typed identifiers with
# `&` (since `impl Fn` is not `Clone` and `&F` implements `Fn`), and `.clone()` other identifiers.
def xar_rust_clone_bound_args_typed(raw_args, vals, stbl, acc: XarStrList) -> XarStrList:
    if (vals is None):
        return reverse(acc)
    else:
        v = head(vals)
        has_raw = pairp(raw_args)
        r = (head(raw_args) if al_truthy(has_raw) else None)
        rrem = (tail(raw_args) if al_truthy(has_raw) else None)
        out = (
            (
                ("&" + v)
                if (al_truthy(has_raw) and al_truthy(xar_ty_is_fn_p(xar_infer_arg_ty(r, stbl))))
                else (v + ".clone()")
            )
            if al_truthy(xar_ident_like_p(v))
            else v
        )
        return xar_rust_clone_bound_args_typed(rrem, tail(vals), stbl, cons(out, acc))

# Convert concrete `str` arguments to owned `String` (`.to_string()`) on unqualified Rust trait-method
# forwarder calls, matching `impl Trait for String` when Alien string literals or locals render as `&str`.
def xar_rust_coerce_trait_str_args(raw_args, vals, stbl, acc: XarStrList) -> XarStrList:
    if (vals is None):
        return reverse(acc)
    else:
        v = head(vals)
        has_raw = pairp(raw_args)
        r = (head(raw_args) if al_truthy(has_raw) else None)
        rrem = (tail(raw_args) if al_truthy(has_raw) else None)
        out = (
            (xar_wrap_recv(v) + ".to_string()")
            if (al_truthy(has_raw) and al_eq(xar_infer_arg_ty(r, stbl), sym("str")))
            else v
        )
        return xar_rust_coerce_trait_str_args(rrem, tail(vals), stbl, cons(out, acc))

# Attach the enclosing function's declared `!e` effect-variable set to an immutable symbol table copy, so a type
# application on an imported or otherwise unresolved constructor (`(ExtRouter !e)`) still erases its effect
# argument instead of leaking an undeclared target type parameter.
def xar_stbl_with_evset(stbl, evset):
    if (evset is None):
        return stbl
    else:
        return map_put(({} if (stbl is None) else stbl), "__cur_evset", evset)

# Attach the enclosing declaration's value type-parameter set and `!e` effect-variable set to `stbl`.
def xar_stbl_with_hdr_params(stbl, tpset, tparams):
    _vtps, evars = xar_partition_tparams(tparams)
    evset = (None if (evars is None) else xar_tparam_strs_to_set(evars, {}))
    return xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset)

# Resolve the enclosing function's effect-variable set from the symbol table's scoped slot.
def xar_cur_evset(stbl):
    if (stbl is None):
        return None
    else:
        return stbl.get("__cur_evset")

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

# Return true if a lowercased generic header parameter is a `!`-prefixed effect variable (e.g. `!e`).
def xar_eff_var_str_p(s: str) -> bool:
    return (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33)))

# Tail-recursively partition generic header parameters into value type parameters and `!`-prefixed effect variables.
def xar_partition_tparams_loop(tps, acc_t, acc_e):
    if (tps is None):
        return (reverse(acc_t), reverse(acc_e))
    else:
        tp = head(tps)
        if al_truthy(xar_eff_var_str_p(tp)):
            return xar_partition_tparams_loop(tail(tps), acc_t, cons(tp, acc_e))
        else:
            return xar_partition_tparams_loop(tail(tps), cons(tp, acc_t), acc_e)

# Split a generic header parameter list into `(values value-tparams effect-vars)` preserving declaration order.
def xar_partition_tparams(tps):
    return xar_partition_tparams_loop(tps, None, None)

# Value (non-effect) parameters of a declared type header, the arity a target type application carries.
def xar_value_tparams(tps):
    vtps, _evs = xar_partition_tparams(tps)
    return vtps

# Recognize a `(trait (Ord a) (m (params) -> R) ...)` declaration, the Wave-T9C trait form whose
# header names the trait and its single implementing type variable.
def xar_trait_form_p(f) -> bool:
    return (
        (
            (
                (
                    (
                        True
                        if symbolp(head(tail(f)))
                        else (
                            (symbolp(head(head(tail(f)))) if al_truthy(xar_proper_list_p(head(tail(f)))) else None)
                            if pairp(head(tail(f)))
                            else None
                        )
                    )
                    if (xar_proper_list_len(f) >= 2)
                    else None
                )
                if al_equal(str(head(f)), "trait")
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Split a trait header into `(values raw-name tyvar-low)`, where the type variable is `""` for the
# bare `(trait Name ...)` spelling.
def xar_trait_hdr(f):
    h = head(tail(f))
    if symbolp(h):
        return (str(h), "")
    else:
        return (str(head(h)), (string_downcase(str(head(tail(h)))) if pairp(tail(h)) else ""))

# Recognize a Wave-T11 default method `(def m (params) [-> R] body...)` inside a trait body (also
# spelled `def-`, `defun` or `defun-local`), the shape whose body every impl omitting `m` reaches;
# a header with no body after its `-> R` marker is a declaration, not a default.
def xar_trait_default_def_p(d) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    lambda rest:
                                        (
                                            al_bool((xar_proper_list_len(rest) >= 3))
                                            if (symbolp(head(rest)) and al_truthy(xar_str_eq2(str(head(rest)), "->", "|->|")))
                                            else True
                                        )
                                )(tail(tail(tail(d))))
                                if al_truthy(xar_proper_list_p(head(tail(tail(d)))))
                                else None
                            )
                            if symbolp(head(tail(d)))
                            else None
                        )
                        if (xar_proper_list_len(d) >= 4)
                        else None
                    )
                    if al_truthy(xar_proper_list_p(d))
                    else None
                )
                if al_truthy(al_or(
                    xar_str_eq2(str(head(d)), "def", "def-"),
                    lambda: xar_str_eq2(str(head(d)), "defun", "defun-local")
                ))
                else None
            )
            if symbolp(head(d))
            else None
        )
        if pairp(d)
        else None
    )

# Recognize a bodyless `(def m (params) -> R)` inside a trait: a required method declaration spelled
# with a definition head, never a default.
def xar_trait_bodyless_def_p(d) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xar_trait_default_def_p(d))))
                                if al_truthy(xar_proper_list_p(head(tail(tail(d)))))
                                else None
                            )
                            if symbolp(head(tail(d)))
                            else None
                        )
                        if (xar_proper_list_len(d) >= 3)
                        else None
                    )
                    if al_truthy(xar_proper_list_p(d))
                    else None
                )
                if al_truthy(al_or(
                    xar_str_eq2(str(head(d)), "def", "def-"),
                    lambda: xar_str_eq2(str(head(d)), "defun", "defun-local")
                ))
                else None
            )
            if symbolp(head(d))
            else None
        )
        if pairp(d)
        else None
    )

# Recognize the `:super` keyword that introduces a trait's supertrait header or header list.
# local
def xar_super_kw_p(x) -> bool:
    return (symbolp(x) and al_equal(string_downcase(str(x)), ":super"))

# Recognize a renderer-internal `(:alien-... ...)` marker entry, which is never a trait method.
def xar_t11_marker_p(d) -> bool:
    return (
        (
            (lambda s: (al_bool((al_len(s) > 7)) and al_equal(al_sub(s, 0, 7), ":alien-")))(str(head(d)))
            if symbolp(head(d))
            else None
        )
        if pairp(d)
        else None
    )

# Declaration-shaped view `(m (params) -> R)` of a default method, so signature consumers treat
# defaulted and required methods alike.
def xar_default_as_decl(d):
    rest = tail(tail(tail(d)))
    if (pairp(rest) and
        symbolp(head(rest)) and
        al_truthy(xar_str_eq2(str(head(rest)), "->", "|->|")) and
        pairp(tail(rest))):
        return [head(tail(d)), head(tail(tail(d))), head(rest), head(tail(rest))]
    else:
        return [head(tail(d)), head(tail(tail(d)))]

# Walk a trait body collecting method headers: skip `:super` and its operand and internal markers,
# turn default definitions into declaration headers, and drop malformed entries.
# local
def xar_trait_items_loop(xs, acc):
    if (not pairp(xs)):
        return reverse(acc)
    elif al_truthy(xar_super_kw_p(head(xs))):
        return xar_trait_items_loop((tail(tail(xs)) if pairp(tail(xs)) else None), acc)
    elif al_truthy(xar_trait_default_def_p(head(xs))):
        return xar_trait_items_loop(tail(xs), cons(xar_default_as_decl(head(xs)), acc))
    elif al_truthy(xar_t11_marker_p(head(xs))):
        return xar_trait_items_loop(tail(xs), acc)
    elif al_truthy(xar_trait_bodyless_def_p(head(xs))):
        return xar_trait_items_loop(tail(xs), cons(xar_default_as_decl(head(xs)), acc))
    else:
        d = head(xs)
        return xar_trait_items_loop(tail(xs), (
            cons(d, acc)
            if (pairp(d) and
                symbolp(head(d)) and
                al_truthy(xar_proper_list_p(d)) and
                (xar_proper_list_len(d) >= 2) and
                (not al_truthy(xar_str_eq2(str(head(d)), "def", "def-"))) and
                (not al_truthy(xar_str_eq2(str(head(d)), "defun", "defun-local"))))
            else acc
        ))

# Method declaration headers of a trait (required and defaulted alike), in source order.
def xar_trait_methods(f):
    return xar_trait_items_loop(tail(tail(f)), None)

# Default method definitions of a trait (`(def m ...)` entries with real bodies), in source order.
def xar_trait_defaults(f):
    return xar_filter(tail(tail(f)), (lambda d: xar_trait_default_def_p(d)))

# Lowercased names of a trait's default methods.
def xar_trait_default_lows(f):
    return xar_map_list(xar_trait_defaults(f), (lambda d: string_downcase(str(head(tail(d))))))

# Find the operand following `:super` in a trait body, or `nil` when the trait has no supertraits.
# local
def xar_trait_super_arg(xs):
    if (not pairp(xs)):
        return None
    elif (al_truthy(xar_super_kw_p(head(xs))) and pairp(tail(xs))):
        return head(tail(xs))
    else:
        return xar_trait_super_arg(tail(xs))

# Supertrait headers of a trait: `:super (Eq a)` yields one header and `:super ((Eq a) (Show a))`
# a list of them; anything else yields none.
def xar_trait_supers(f):
    x = xar_trait_super_arg(tail(tail(f)))
    if (pairp(x) and symbolp(head(x))):
        return [x]
    elif (pairp(x) and
        al_truthy(xar_proper_list_p(x)) and
        al_truthy(xar_all_p(x, (lambda h: (pairp(h) and symbolp(head(h))))))):
        return x
    else:
        return None

# Raw supertrait names of a trait (`Eq`, `Show`), the spellings bounds and extends clauses use.
def xar_trait_super_raws(f):
    return xar_map_list(xar_trait_supers(f), (lambda h: str(head(h))))

# Transitive supertrait closure of a trait, breadth first and deduplicated, resolving each
# supertrait through `lookup` (a `tlow -> trait-form` function); a cycle cannot loop.
def xar_trait_super_closure(f, lookup):
    return xar_super_closure_loop(xar_trait_super_raws(f), lookup, {}, None)

# Worklist step of `xar-trait-super-closure`.
# local
def xar_super_closure_loop(todo, lookup, seen, acc):
    if (todo is None):
        return reverse(acc)
    elif (string_downcase(head(todo)) in seen):
        return xar_super_closure_loop(tail(todo), lookup, seen, acc)
    else:
        r = head(todo)
        tf = lookup(string_downcase(r))
        more = (None if (tf is None) else xar_trait_super_raws(tf))
        return xar_super_closure_loop(xar_append_fast(tail(todo), more), lookup, map_put(seen, string_downcase(r), True), cons(r, acc))

# Drop the `&rest` marker from a parameter list, keeping the typed tail parameter itself, so trait
# signatures and generated forwarders never declare a phantom parameter for the marker.
def xar_strip_rest_marker(params, acc):
    if (not pairp(params)):
        return reverse(acc)
    elif (symbolp(head(params)) and al_equal(string_downcase(str(head(params))), "&rest")):
        return xar_strip_rest_marker(tail(params), acc)
    else:
        return xar_strip_rest_marker(tail(params), cons(head(params), acc))

# Split a trait method header into `(values raw-name params has-ret ret-expr)`, reading the `-> R`
# marker the declaration shares with `def`.
def xar_trait_method_parts(d):
    raw = str(head(d))
    params = xar_strip_rest_marker(head(tail(d)), None)
    rest = tail(tail(d))
    has_ret = (
        (
            (pairp(tail(rest)) if al_truthy(xar_str_eq2(str(head(rest)), "->", "|->|")) else None)
            if symbolp(head(rest))
            else None
        )
        if pairp(rest)
        else None
    )
    return (raw, params, has_ret, (head(tail(rest)) if al_truthy(has_ret) else None))

# Recognize an `(impl (Ord i64) (def m ...) ...)` declaration (Wave-T9C) or its parameterized
# Wave-T11 form `(impl ((a Ord)) (Ord (list a)) ...)` binding one trait to a generic type.
def xar_impl_form_p(f) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                pairp(tail(head(tail(f))))
                                if symbolp(head(head(tail(f))))
                                else (
                                    (
                                        (
                                            (
                                                (symbolp(head(head(tail(tail(f))))) and pairp(tail(head(tail(tail(f))))))
                                                if al_truthy(xar_proper_list_p(head(tail(tail(f)))))
                                                else None
                                            )
                                            if pairp(head(tail(tail(f))))
                                            else None
                                        )
                                        if pairp(tail(tail(f)))
                                        else None
                                    )
                                    if al_truthy(xar_impl_cons_shape_p(head(tail(f))))
                                    else None
                                )
                            )
                            if al_truthy(xar_proper_list_p(head(tail(f))))
                            else None
                        )
                        if pairp(head(tail(f)))
                        else None
                    )
                    if (xar_proper_list_len(f) >= 2)
                    else None
                )
                if al_equal(str(head(f)), "impl")
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Recognize the Wave-T11 constraint list `((a Ord) (b))` that opens a parameterized impl.
def xar_impl_cons_shape_p(x) -> bool:
    return (
        (
            xar_all_p(x, (lambda c: (
                (
                    (xar_all_p(tail(c), (lambda s: symbolp(s))) if al_truthy(xar_proper_list_p(c)) else None)
                    if symbolp(head(c))
                    else None
                )
                if pairp(c)
                else None
            )))
            if al_truthy(xar_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# True for a parameterized impl `(impl ((a Ord)) (Ord (list a)) ...)`.
def xar_impl_param_p(f) -> bool:
    return pairp(head(head(tail(f))))

# Header `(Trait Type)` of an impl, skipping the constraint list of a parameterized impl.
# local
def xar_impl_hdr_form(f):
    if al_truthy(xar_impl_param_p(f)):
        return head(tail(tail(f)))
    else:
        return head(tail(f))

# Constraint list `((a Ord) ...)` of a parameterized impl, or `nil` for a concrete one.
def xar_impl_cons(f):
    if al_truthy(xar_impl_param_p(f)):
        return head(tail(f))
    else:
        return None

# Split an impl header into `(values trait-raw type-expr)`.
def xar_impl_hdr(f):
    h = xar_impl_hdr_form(f)
    return (str(head(h)), head(tail(h)))

# Member `def` forms of an impl, ignoring anything that is not a well-formed definition.
def xar_impl_members(f):
    return xar_filter((tail(tail(tail(f))) if al_truthy(xar_impl_param_p(f)) else tail(tail(f))), (lambda d: (
        (
            (
                (xar_fn_hdr_p(head(tail(d))) if (xar_proper_list_len(d) >= 3) else None)
                if al_truthy(al_or(
                    xar_str_eq2(str(head(d)), "def", "def-"),
                    lambda: xar_str_eq2(str(head(d)), "defun", "defun-local")
                ))
                else None
            )
            if symbolp(head(d))
            else None
        )
        if pairp(d)
        else None
    )))

# Flatten a type expression into a lowercase dashed label resolved in `env`/`stbl`, qualifying
# any inline-module type with its owning module (`Pt` inside `module m` -> `"m-pt"`, `geo/Color`
# -> `"geo-color"`) so impl-record labels never collide across modules defining same-named types.
def xar_ty_expr_label_in(ty, env, stbl) -> str:
    if symbolp(ty):
        raw = str(ty)
        if ((env is None) or (stbl is None)):
            return string_downcase(raw)
        else:
            tmod, mem = xar_resolve_mod_sym(raw, True, env, stbl)
            if (tmod is None):
                return string_downcase(raw)
            else:
                return (xar_slash_to_dash(tmod) + "-" + string_downcase(mem))
    elif (ty is None):
        return "nil"
    elif pairp(ty):
        return string_join(xar_map_list(ty, (lambda x: xar_ty_expr_label_in(x, env, stbl))), "-")
    else:
        return string_downcase(str(ty))

# Flatten a type expression into a lowercase dashed label (`i64`, `point`, `list-i64`) used to build
# per-impl function and type names that stay injective across impls of one trait.
def xar_ty_expr_label(ty) -> str:
    if symbolp(ty):
        return string_downcase(str(ty))
    elif (ty is None):
        return "nil"
    elif pairp(ty):
        return string_join(xar_map_list(ty, (lambda x: xar_ty_expr_label(x))), "-")
    else:
        return string_downcase(str(ty))

# Map a label's bytes to identifier-safe characters, turning separators into `_` so impl labels are
# legal names in every target.
def xar_label_ident_loop(s: str, i: int, n: int, acc: XarStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        return xar_label_ident_loop(s, al_wrap((i + 1)), n, cons(
            (
                al_sub(s, i, al_wrap((i + 1)))
                if (((c >= 48) and (c <= 57)) or ((c >= 65) and (c <= 90)) or ((c >= 97) and (c <= 122)))
                else "_"
            ),
            acc
        ))

# Identifier-safe spelling of a label built from a type expression.
def xar_label_ident(s: str) -> str:
    return xar_label_ident_loop(s, 0, al_len(s), None)

# Module prefix of a canonical slash-qualified key (`"m/ord"` -> `"m"`), or `nil` for a bare key.
def xar_key_mod(k: str):
    n = al_len(k)
    sl = xar_last_slash_loop(k, 0, n, -1)
    if ((sl > 0) and (al_wrap((sl + 1)) < n)):
        return al_sub(k, 0, sl)
    else:
        return None

# Unqualified base segment of a canonical key (`"m/ord"` -> `"ord"`, `"ord"` -> `"ord"`).
def xar_key_base(k: str) -> str:
    n = al_len(k)
    sl = xar_last_slash_loop(k, 0, n, -1)
    if ((sl > 0) and (al_wrap((sl + 1)) < n)):
        return al_sub(k, al_wrap((sl + 1)), n)
    else:
        return k

# Replace `/` bytes with `-` in a canonical trait key so cross-module impl helper names stay bare identifiers.
def xar_slash_to_dash_loop(s: str, i: int, n: int, acc: XarStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        return xar_slash_to_dash_loop(s, al_wrap((i + 1)), n, cons(("-" if al_num_eq(al_at(s, i), 47) else al_sub(s, i, al_wrap((i + 1)))), acc))

# Dash-separated spelling of a canonical trait key (`"m/ord"` -> `"m-ord"`).
def xar_slash_to_dash(s: str) -> str:
    return xar_slash_to_dash_loop(s, 0, al_len(s), None)

# Dashed base name of one impl (`ord-i64` in its declaring module, `m-ord-box` for cross-module impls),
# the stem every target derives its impl function names from.
def xar_impl_base_raw_in(tkey: str, impl_mod, ty) -> str:
    tmod = xar_key_mod(tkey)
    tbase = xar_key_base(tkey)
    tstem = (tbase if ((tmod is None) or al_equal(tmod, impl_mod)) else xar_slash_to_dash(tkey))
    return (tstem + "-" + xar_ty_expr_label(ty))

# Dashed base name of one impl without module context (`ord-i64`).
def xar_impl_base_raw(trait_raw, ty) -> str:
    return (string_downcase(trait_raw) + "-" + xar_ty_expr_label(ty))

# Rewrite one impl member into a uniquely named top-level `def` (`cmp` -> `ord-i64-cmp`) so the
# ordinary function renderers emit its body and targets without overloading keep distinct names.
# A parameterized impl's constraints become the member's constrained generic header.
def xar_impl_member_rename(base, d, cs):
    hdr = head(tail(d))
    mraw = (str(hdr) if symbolp(hdr) else str(head(hdr)))
    nsym = string_to_symbol((base + "-" + string_downcase(mraw)))
    own = (None if symbolp(hdr) else tail(hdr))
    tps = xar_append_fast(cs, own)
    nhdr = (nsym if (tps is None) else cons(nsym, tps))
    return cons(head(d), cons(nhdr, tail(tail(d))))

# Give an impl member the impl's constrained generic header while keeping its source name, the shape
# overloading targets (C++20) and Rust impl items render a parameterized impl member from.
def xar_impl_member_generic(d, cs):
    if (cs is None):
        return d
    else:
        hdr = head(tail(d))
        own = (None if symbolp(hdr) else tail(hdr))
        nm = (hdr if symbolp(hdr) else head(hdr))
        return cons(head(d), cons(cons(nm, xar_append_fast(cs, own)), tail(tail(d))))

# Method name of an impl member as written in the source.
def xar_impl_member_name(d) -> str:
    hdr = head(tail(d))
    if symbolp(hdr):
        return str(hdr)
    else:
        return str(head(hdr))

# All renamed member definitions of an impl using canonical trait key `tkey` and enclosing module `impl-mod`.
def xar_impl_renamed_members_in(f, tkey: str, impl_mod):
    _traw, ty = xar_impl_hdr(f)
    base = xar_impl_base_raw_in(tkey, impl_mod, ty)
    cs = xar_impl_cons(f)
    return xar_map_list(xar_impl_members(f), (lambda d: xar_impl_member_rename(base, d, cs)))

# All renamed member definitions of an impl without module context.
def xar_impl_renamed_members(f):
    traw, ty = xar_impl_hdr(f)
    base = xar_impl_base_raw(traw, ty)
    return xar_map_list(xar_impl_members(f), (lambda d: xar_impl_member_rename(base, d, xar_impl_cons(f))))

# Parameter symbols of a definition's parameter list, the argument names a synthesized forwarder
# passes straight through.
def xar_param_syms(params, acc):
    if (not pairp(params)):
        return reverse(acc)
    else:
        psym, _ht, _ty = xar_split_typed_item(head(params))
        return xar_param_syms(tail(params), cons(psym, acc))

# Build the synthesized `(def cmp (params) -> R (ord-i64-cmp x y))` forwarder for one trait method
# with a single impl record, qualifying the callee with the impl's module when it differs from the trait's module.
def xar_make_forwarder_def_in(mlow: str, tkey: str, rec):
    impl = xar_impl_rec_form(rec)
    imod = xar_impl_rec_mod(rec)
    tmod = xar_key_mod(tkey)
    _traw, ty = xar_impl_hdr(impl)
    d = head(xar_filter(xar_impl_members(impl), (lambda m: al_equal(string_downcase(xar_impl_member_name(m)), mlow))))
    fn_base = (xar_impl_base_raw_in(tkey, imod, ty) + "-" + mlow)
    fn = string_to_symbol(((imod + "/" + fn_base) if ((not (imod is None)) and (not al_equal(imod, tmod))) else fn_base))
    params, has_ret, ret = xar_def_sig_parts(d)
    call = cons(fn, xar_param_syms(params, None))
    if al_truthy(has_ret):
        return [sym("def"), string_to_symbol(mlow), params, string_to_symbol("->"), ret, call]
    else:
        return [sym("def"), string_to_symbol(mlow), params, call]

# Build a synthesized forwarder definition for a bare impl form without module context.
def xar_make_forwarder_def(mlow: str, impl):
    return xar_make_forwarder_def_in(mlow, (lambda traw, _ty: string_downcase(traw))(*(xar_impl_hdr(impl))), [impl, None, {}, {}])

# Collect one synthesized forwarder per trait method that exactly one impl provides and that the
# trait owns in its module.
def xar_trait_fwd_defs_loop(mlows, tkey, recs, stbl, acc):
    if (mlows is None):
        return reverse(acc)
    else:
        mlow = head(mlows)
        defs = xar_filter(recs, (lambda r: xar_impl_has_member_p(xar_impl_rec_form(r), mlow)))
        return xar_trait_fwd_defs_loop(tail(mlows), tkey, recs, stbl, (
            acc
            if ((defs is None) or
                (not (tail(defs) is None)) or
                (not al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl))))
            else cons(xar_make_forwarder_def_in(mlow, tkey, head(defs)), acc)
        ))

# Synthesized monomorphic forwarder definitions of a trait.
def xar_trait_forwarder_defs(tkey: str, stbl):
    tf = xar_trait_form_of(tkey, stbl)
    recs = xar_trait_impl_recs(tkey, stbl)
    return xar_trait_fwd_defs_loop(xar_trait_method_lows(tf, xar_trait_impls(tkey, stbl)), tkey, recs, stbl, None)

# Collect one synthesized definition per trait method that several impls provide, so the name and
# arity of a dispatching forwarder are registered even where its clauses are emitted by hand.
def xar_trait_disp_defs_loop(mlows, tkey, recs, stbl, acc):
    if (mlows is None):
        return reverse(acc)
    else:
        mlow = head(mlows)
        defs = xar_filter(recs, (lambda r: xar_impl_has_member_p(xar_impl_rec_form(r), mlow)))
        return xar_trait_disp_defs_loop(tail(mlows), tkey, recs, stbl, (
            acc
            if ((defs is None) or
                (tail(defs) is None) or
                (not al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl))))
            else cons(xar_make_forwarder_def_in(mlow, tkey, head(defs)), acc)
        ))

# Synthesized definitions standing in for a trait's multi-impl dispatchers.
def xar_trait_dispatch_defs(tkey: str, stbl):
    tf = xar_trait_form_of(tkey, stbl)
    recs = xar_trait_impl_recs(tkey, stbl)
    return xar_trait_disp_defs_loop(xar_trait_method_lows(tf, xar_trait_impls(tkey, stbl)), tkey, recs, stbl, None)

# Return `(values impl-member-defs forwarder-defs)` for an impl resolved under canonical trait key `tkey`
# and enclosing module `impl-mod`, so callers register impl helpers in `impl-mod` and forwarders in `tmod`.
def xar_impl_expansion_parts_in(f, tkey: str, impl_mod, stbl):
    mems = xar_impl_renamed_members_in(f, tkey, impl_mod)
    recs = xar_trait_impl_recs(tkey, stbl)
    fwds = (
        xar_append_fast(xar_trait_forwarder_defs(tkey, stbl), xar_trait_dispatch_defs(tkey, stbl))
        if al_truthy(xar_impl_is_last_rec_p(f, impl_mod, recs))
        else None
    )
    return (mems, fwds)

# Definitions one impl contributes to a target without module context.
def xar_impl_expansion_defs(f, stbl):
    traw, _ty = xar_impl_hdr(f)
    mems, fwds = xar_impl_expansion_parts_in(f, string_downcase(traw), None, stbl)
    return xar_append_fast(mems, fwds)

# Replace every `impl` block by its canonical per-impl member definitions in `mod-ctx`/`stbl`,
# tracking `(import ...)` forms in source order so aliased or unqualified trait impls resolve cleanly.
def xar_expand_impl_forms_ctx(forms, mod_ctx, stbl, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "import") and (not (stbl is None))):
            return xar_expand_impl_forms_ctx(tail(forms), xar_mod_ctx_apply_import(mod_ctx, f, stbl), stbl, cons(f, acc))
        elif al_truthy(xar_impl_form_p(f)):
            traw, _ty = xar_impl_hdr(f)
            cm = (None if (mod_ctx is None) else mod_ctx.get("__curmod"))
            tkey = (string_downcase(traw) if (stbl is None) else xar_resolve_trait_key_ctx(traw, mod_ctx, stbl))
            return xar_expand_impl_forms_ctx(tail(forms), mod_ctx, stbl, xar_rev_append(xar_impl_renamed_members_in(f, tkey, cm), acc))
        else:
            return xar_expand_impl_forms_ctx(tail(forms), mod_ctx, stbl, cons(f, acc))

# Replace every `impl` block by its canonical per-impl member definitions in scope `env`/`stbl` for name collection.
def xar_expand_impl_forms_in(forms, env, stbl, acc):
    mctx = (xar_mod_ctx_empty(None) if (env is None) else xar_env_to_mod_ctx(env))
    return xar_expand_impl_forms_ctx(forms, mctx, stbl, acc)

# Replace every `impl` block by the per-impl definitions it expands to without module context.
def xar_expand_impl_forms(forms, acc):
    return xar_expand_impl_forms_in(forms, None, None, acc)

# Replace the trait's type variable by `ty` throughout a type expression, so a default method's
# signature can be restated for one impl's concrete (or parameterized) type.
def xar_subst_tyvar(x, tv: str, ty):
    if (symbolp(x) and al_equal(string_downcase(str(x)), tv)):
        return ty
    elif pairp(x):
        return cons(xar_subst_tyvar(head(x), tv, ty), xar_subst_tyvar(tail(x), tv, ty))
    else:
        return x

# Restate a parameter list with the trait's type variable replaced by `ty` in every annotation.
# local
def xar_subst_params(params, tv: str, ty, acc):
    if (not pairp(params)):
        return reverse(acc)
    else:
        p = head(params)
        return xar_subst_params(tail(params), tv, ty, cons(
            (
                cons(head(p), xar_subst_tyvar(tail(p), tv, ty))
                if (pairp(p) and symbolp(head(p)) and pairp(tail(p)))
                else p
            ),
            acc
        ))

# Normalized spelling of a name for cross-target collision checks: lowercase with `-` and `_`
# removed, so `Ord_list_a`, `ord-list-a` and `OrdListA` all compare equal.
def xar_name_norm(s: str) -> str:
    return xar_name_norm_loop(string_downcase(s), 0, None)

# Byte loop of `xar-name-norm`.
# local
def xar_name_norm_loop(s: str, i: int, acc: XarStrList) -> str:
    if (i >= al_len(s)):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        return xar_name_norm_loop(s, al_wrap((i + 1)), (acc if (al_num_eq(c, 45) or al_num_eq(c, 95)) else cons(al_sub(s, i, al_wrap((i + 1))), acc)))

# Add the normalized names a declaration introduces (definition, struct, type, ADT and variant,
# trait, module members) to `acc`, the set synthesized names must never collide with.
# local
def xar_user_norms_loop(forms, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        return xar_user_norms_loop(tail(forms), (
            acc
            if (not (pairp(f) and symbolp(head(f)) and pairp(tail(f))))
            else (
                lambda hn, h:
                    (xar_user_norms_loop(tail(tail(f)), acc) if al_equal(hn, "module") else (xar_user_norms_variants(tail(tail(f)), map_put(acc, xar_name_norm(str((head(h) if pairp(h) else h))), True)) if al_equal(hn, "data") else (map_put(acc, xar_name_norm(str((head(h) if pairp(h) else h))), True) if (symbolp(h) or (pairp(h) and symbolp(head(h)))) else (acc if (symbolp(head(f)) and (tail(f) is None)) else acc))))
            )(str(head(f)), head(tail(f)))
        ))

# Add the normalized name of every ADT variant (bare symbol or `(Variant fields...)`).
# local
def xar_user_norms_variants(vs, acc):
    if (not pairp(vs)):
        return acc
    elif symbolp(head(vs)):
        return xar_user_norms_variants(tail(vs), map_put(acc, xar_name_norm(str(head(vs))), True))
    elif (pairp(head(vs)) and symbolp(head(head(vs)))):
        return xar_user_norms_variants(tail(vs), map_put(acc, xar_name_norm(str(head(head(vs)))), True))
    else:
        return xar_user_norms_variants(tail(vs), acc)

# Normalized names a program declares, including bare ADT variant symbols.
def xar_user_norms(forms):
    return xar_user_norms_loop(forms, {})

# First of `base`, `base2`, `base3`, ... whose normalized spelling is not in `taken`.
def xar_fresh_name(base: str, taken) -> str:
    if ((taken is None) or (not (xar_name_norm(base) in taken))):
        return base
    else:
        return xar_fresh_name_loop(base, 2, taken)

# Suffix search of `xar-fresh-name`.
# local
def xar_fresh_name_loop(base: str, k: int, taken) -> str:
    cand = (base + str(k))
    if (xar_name_norm(cand) in taken):
        return xar_fresh_name_loop(base, al_wrap((k + 1)), taken)
    else:
        return cand

# Name of the shared function holding a trait default's real body: the `(:alien-default-fn m name)`
# marker the desugaring left in the trait, else the canonical `ord-default-le` spelling.
def xar_trait_default_fn_sym(tf, mlow: str):
    hit = head(xar_filter(tail(tail(tf)), (lambda x: (
        (
            al_equal(str(head(x)), ":alien-default-fn") and
            (pairp(tail(x)) and al_equal(string_downcase(str(head(tail(x)))), mlow))
        )
        if al_truthy(xar_t11_marker_p(x))
        else None
    ))))
    if (pairp(hit) and pairp(tail(tail(hit)))):
        return head(tail(tail(hit)))
    else:
        traw, _tv = xar_trait_hdr(tf)
        return string_to_symbol((string_downcase(traw) + "-default-" + mlow))

# Symbol the trait's own scope names a default's shared function by: the `(:alien-default-ref m sym)`
# marker (module-qualified when the function lives beside impls in another module), else its name.
def xar_trait_default_ref(tf, mlow: str):
    hit = head(xar_filter(tail(tail(tf)), (lambda x: (
        (
            al_equal(str(head(x)), ":alien-default-ref") and
            (pairp(tail(x)) and al_equal(string_downcase(str(head(tail(x)))), mlow))
        )
        if al_truthy(xar_t11_marker_p(x))
        else None
    ))))
    if (pairp(hit) and pairp(tail(tail(hit)))):
        return head(tail(tail(hit)))
    else:
        return xar_trait_default_fn_sym(tf, mlow)

# Reference to a shared default function homed in scope `home` from code in scope `from`: the bare
# name within the same scope or towards the top level, else `module/name`.
# local
def xar_t11_scoped_ref(nm, home: str, from_: str):
    if (al_equal(home, from_) or al_equal(home, "")):
        return nm
    else:
        return string_to_symbol((al_sub(home, 1, al_len(home)) + "/" + str(nm)))

# Pieces of a default method `(def m params [-> R] body...)` as `(values params has-ret ret body)`.
def xar_default_parts(d):
    params = head(tail(tail(d)))
    rest = tail(tail(tail(d)))
    has_ret = (
        (
            (pairp(tail(rest)) if al_truthy(xar_str_eq2(str(head(rest)), "->", "|->|")) else None)
            if symbolp(head(rest))
            else None
        )
        if pairp(rest)
        else None
    )
    return (params, has_ret, (head(tail(rest)) if al_truthy(has_ret) else None), (tail(tail(rest)) if al_truthy(has_ret) else rest))

# Constraint entry `(a Ord Eq Base ...)` naming the trait and its transitive supertraits, the bound a
# Rust default body needs so every inherited method resolves through `Self::`.
def xar_trait_self_bound(f, tvsym, lookup):
    return cons(
        tvsym,
        cons(
            head(head(tail(f))),
            xar_map_list(xar_trait_super_closure(f, lookup), (lambda r: string_to_symbol(r)))
        )
    )

# True when a default method's signature mentions the trait's type variable (a parameter or the
# return type), the case its shared function must be generic over.
# local
def xar_default_mentions_tyvar_p(params, has_ret, ret, tyvar: str) -> bool:
    return (
        (
            True
            if (not al_equal(xar_subst_params(params, tyvar, sym("xar-no-tyvar"), None), xar_strip_nonlist(params)))
            else (
                al_bool((not al_equal(xar_subst_tyvar(ret, tyvar, sym("xar-no-tyvar")), ret)))
                if al_truthy(has_ret)
                else None
            )
        )
        if (not al_equal(tyvar, ""))
        else None
    )

# Normalize a parameter list to a proper list for comparisons (a dotted or atom tail is dropped).
# local
def xar_strip_nonlist(xs):
    if pairp(xs):
        return cons(head(xs), xar_strip_nonlist(tail(xs)))
    else:
        return None

# Shared module-private function carrying one default's real body: `(def- (ord-default-le (a Ord)) ...)`
# (the trait bound implies its supertraits). Go leaves the parameter unconstrained because its trait
# dictionaries live on impl structs, never on the type itself; a default whose signature never
# mentions the type variable stays a plain function, since no call could infer it.
def xar_trait_default_fn_def(f, d, lang: str):
    _traw, tyvar = xar_trait_hdr(f)
    params, has_ret, ret, body = xar_default_parts(d)
    nm = xar_trait_default_fn_sym(f, string_downcase(str(head(tail(d)))))
    generic = xar_default_mentions_tyvar_p(params, has_ret, ret, tyvar)
    tp = (
        head(tail(head(tail(f))))
        if al_equal(lang, "go")
        else [head(tail(head(tail(f)))), head(head(tail(f)))]
    )
    hdr = ([nm, tp] if al_truthy(generic) else nm)
    if al_truthy(has_ret):
        return cons(sym("def-"), cons(hdr, cons(params, cons(string_to_symbol("->"), cons(ret, body)))))
    else:
        return cons(sym("def-"), cons(hdr, cons(params, body)))

# True for a default whose type variable appears in its return type but in no parameter: no call can
# infer a shared generic function's type parameter, so each impl gets the body monomorphized instead.
def xar_default_mono_p(f, d) -> bool:
    _traw, tyvar = xar_trait_hdr(f)
    params, has_ret, ret, _body = xar_default_parts(d)
    return (
        (
            (
                al_bool((not al_equal(xar_subst_tyvar(ret, tyvar, sym("xar-no-tyvar")), ret)))
                if al_truthy(has_ret)
                else None
            )
            if al_equal(xar_subst_params(params, tyvar, sym("xar-no-tyvar"), None), xar_strip_nonlist(params))
            else None
        )
        if (not al_equal(tyvar, ""))
        else None
    )

# Per-impl stub for an omitted default method: the default's signature restated for the impl type,
# forwarding to the shared default function (or, for a return-only type variable, carrying the
# monomorphized body itself), so every target's impl machinery sees a full method set.
def xar_trait_default_stub(f, d, ty, scope: str):
    _traw, tyvar = xar_trait_hdr(f)
    params, has_ret, ret, body = xar_default_parts(d)
    fn = xar_t11_scoped_ref(xar_trait_default_fn_sym(f, string_downcase(str(head(tail(d))))), xar_trait_default_home(f), scope)
    ps = (params if al_equal(tyvar, "") else xar_subst_params(params, tyvar, ty, None))
    tail_2 = (
        body
        if al_truthy(xar_default_mono_p(f, d))
        else [cons(fn, xar_param_syms(xar_strip_rest_marker(params, None), None))]
    )
    if al_truthy(has_ret):
        return cons(
            sym("def"),
            cons(
                head(tail(d)),
                cons(
                    ps,
                    cons(
                        string_to_symbol("->"),
                        cons((ret if al_equal(tyvar, "") else xar_subst_tyvar(ret, tyvar, ty)), tail_2)
                    )
                )
            )
        )
    else:
        return cons(sym("def"), cons(head(tail(d)), cons(ps, tail_2)))

# Lowercased names of the monomorphized (return-only type variable) defaults an impl inherits.
def xar_impl_mono_stub_lows(f):
    hit = head(xar_filter(tail(tail(f)), (lambda x: (pairp(x) and (symbolp(head(x)) and al_equal(str(head(x)), ":alien-default-mono"))))))
    if (hit is None):
        return None
    else:
        return tail(hit)

# Marker an impl carries naming the default methods it inherits, so targets with native defaults
# (Rust trait defaults, Go embedding) skip the stub and reach the trait's own default instead.
def xar_impl_default_stub_lows(f):
    hit = head(xar_filter(tail(tail(f)), (lambda x: (pairp(x) and (symbolp(head(x)) and al_equal(str(head(x)), ":alien-default-stubs"))))))
    if (hit is None):
        return None
    else:
        return tail(hit)

# True when an impl member is a synthesized default stub rather than a user override.
def xar_impl_member_stub_p(f, d) -> bool:
    return xar_str_in_list_p(string_downcase(xar_impl_member_name(d)), xar_impl_default_stub_lows(f))

# True when a top-level form is a shared default function the desugaring synthesized (its name is
# registered under `__synth_defs`), which annotations must never present as user source.
def xar_synth_def_p(f, stbl) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            lambda h:
                                al_bool((string_downcase(str((head(h) if pairp(h) else h))) in stbl.get("__synth_defs")))
                        )(head(tail(f)))
                        if ("__synth_defs" in stbl)
                        else None
                    )
                    if (not (stbl is None))
                    else None
                )
                if pairp(tail(f))
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Lowercased shared default-function names a marked trait records.
def xar_trait_synth_names(tf):
    return xar_map_list(xar_filter(tail(tail(tf)), (lambda x: (
        (al_equal(str(head(x)), ":alien-default-fn") and pairp(tail(tail(x))))
        if al_truthy(xar_t11_marker_p(x))
        else None
    ))), (lambda x: string_downcase(str(head(tail(tail(x)))))))

# Canonical Wave-T11 key of a trait declared in `scope`: the scope path and the lowercased trait
# name (`Ord` at the top level is `"/ord"`, `Ord` inside `ma` is `"/ma/ord"`), so two modules
# declaring same-name traits never share one table entry, home scope or default-function name.
# local
def xar_t11_decl_key(raw: str, scope: str) -> str:
    return (scope + "/" + string_downcase(raw))

# Enclosing scope of a Wave-T11 scope path (`"/ma/mb"` -> `"/ma"`, `"/ma"` and `""` -> `""`).
# local
def xar_t11_scope_up(scope: str) -> str:
    sl = xar_last_slash_loop(scope, 0, al_len(scope), -1)
    if (sl > 0):
        return al_sub(scope, 0, sl)
    else:
        return ""

# Nearest key of `keys` naming `low` as seen from `scope`: that scope first, then each enclosing
# scope out to the top level, `nil` when no enclosing scope declares it.
# local
def xar_t11_key_up(low: str, scope: str, keys):
    k = (scope + "/" + low)
    if (k in keys):
        return k
    elif al_equal(scope, ""):
        return None
    else:
        return xar_t11_key_up(low, xar_t11_scope_up(scope), keys)

# The one key of `ks` whose base segment is `base`, or `nil` when none or several match: the
# last-resort fallback that keeps an aliased or re-exported trait spelling resolving while a
# genuinely ambiguous same-name pair stays scope-resolved.
# local
def xar_t11_key_by_base(ks, base: str, hit):
    if (ks is None):
        return hit
    elif (not al_equal(xar_key_base(head(ks)), base)):
        return xar_t11_key_by_base(tail(ks), base, hit)
    elif (hit is None):
        return xar_t11_key_by_base(tail(ks), base, head(ks))
    else:
        return None

# Canonical key the trait reference `traw` names from `scope`: a module-qualified spelling as an
# absolute path first, then the nearest enclosing scope, then the sole trait of that base name.
# local
def xar_t11_resolve_key(traw: str, scope: str, keys):
    low = string_downcase(traw)
    abs_2 = (("/" + low) if (bytes_find_byte(low, 0, 47) >= 0) else "")
    hit = (abs_2 if ((al_len(abs_2) > 0) and (abs_2 in keys)) else xar_t11_key_up(low, scope, keys))
    if (hit is None):
        return xar_t11_key_by_base(map_keys(keys), xar_key_base(low), None)
    else:
        return hit

# True when a shared default-function name is already claimed: by user source anywhere, or by
# another defaulting trait whose shared functions are homed in the same scope.
# local
def xar_t11_name_claimed_p(nm: str, home: str, taken, claims) -> bool:
    norm = xar_name_norm(nm)
    return (al_bool((norm in taken)) or al_bool(((home + "|" + norm) in claims)))

# Suffix search of `xar-t11-fresh-in-home`.
# local
def xar_t11_fresh_in_home_loop(base: str, k: int, home: str, taken, claims) -> str:
    cand = (base + str(k))
    if al_truthy(xar_t11_name_claimed_p(cand, home, taken, claims)):
        return xar_t11_fresh_in_home_loop(base, al_wrap((k + 1)), home, taken, claims)
    else:
        return cand

# `base`, or the first numbered variant of it that no user definition and no trait homed in `home`
# has claimed.
# local
def xar_t11_fresh_in_home(base: str, home: str, taken, claims) -> str:
    if al_truthy(xar_t11_name_claimed_p(base, home, taken, claims)):
        return xar_t11_fresh_in_home_loop(base, 2, home, taken, claims)
    else:
        return base

# Fresh shared-function names for a trait's defaults, threading the per-home claim set so two
# same-name traits whose functions land in one scope never claim the same name.
# local
def xar_t11_fresh_names(base: str, home: str, ms, taken, claims, acc):
    if (ms is None):
        return (reverse(acc), claims)
    else:
        nm = xar_t11_fresh_in_home((base + "-default-" + head(ms)), home, taken, claims)
        return xar_t11_fresh_names(base, home, tail(ms), taken, map_put(claims, (home + "|" + xar_name_norm(nm)), True), cons(string_to_symbol(nm), acc))

# Give each default of a trait a collision-free shared function name, recorded as
# `(:alien-default-fn m name)` markers appended to the trait form; returns the marked trait and the
# per-home claim set extended with the names it minted.
# local
def xar_t11_name_defaults(f, taken, claims, scope: str, tkey: str, homes):
    traw, _tv = xar_trait_hdr(f)
    ms = xar_trait_default_lows(f)
    home = al_map_get_or(homes, tkey, scope)
    names, claims2 = xar_t11_fresh_names(string_downcase(traw), home, ms, taken, claims, None)
    return (xar_append_fast(f, xar_append_fast(xar_map_list(xar_zip_pairs(ms, names, None), (lambda p: [string_to_symbol(":alien-default-fn"), string_to_symbol(head(p)), tail(p)])), cons(
        [string_to_symbol(":alien-default-home"), home],
        xar_map_list(xar_zip_pairs(ms, names, None), (lambda p: [
            string_to_symbol(":alien-default-ref"),
            string_to_symbol(head(p)),
            xar_t11_scoped_ref(tail(p), home, scope)
        ]))
    ))), claims2)

# Pair two lists element-wise into `(a . b)` conses.
# local
def xar_zip_pairs(xs, ys, acc):
    if ((not pairp(xs)) or (not pairp(ys))):
        return reverse(acc)
    else:
        return xar_zip_pairs(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), acc))

# Home scope a marked trait recorded for its shared default functions.
# local
def xar_trait_default_home(tf) -> str:
    hit = head(xar_filter(tail(tail(tf)), (lambda x: (al_equal(str(head(x)), ":alien-default-home") if al_truthy(xar_t11_marker_p(x)) else None))))
    if (pairp(hit) and pairp(tail(hit))):
        return head(tail(hit))
    else:
        return ""

# Rewrite every defaulting trait (top level and inside inline modules) with its default-name
# markers, and collect the rewritten traits into a `canonical-key -> trait-form` table; the claimed
# name set is threaded so names minted in one scope stay distinct from those minted in another.
# local
def xar_t11_mark_traits(forms, taken, scope: str, homes, tbl, claims, acc):
    if (not pairp(forms)):
        return (reverse(acc), tbl, claims)
    else:
        f = head(forms)
        if (al_truthy(xar_trait_form_p(f)) and (not (xar_trait_defaults(f) is None))):
            traw, _tv = xar_trait_hdr(f)
            tkey = xar_t11_decl_key(traw, scope)
            nf, claims2 = xar_t11_name_defaults(f, taken, claims, scope, tkey, homes)
            return xar_t11_mark_traits(tail(forms), taken, scope, homes, map_put(tbl, tkey, nf), claims2, cons(nf, acc))
        elif (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "module") and pairp(tail(f))):
            body, tbl2, claims2 = xar_t11_mark_traits(tail(tail(f)), taken, (scope + "/" + string_downcase(str(head(tail(f))))), homes, tbl, claims, None)
            return xar_t11_mark_traits(tail(forms), taken, scope, homes, tbl2, claims2, cons(cons(head(f), cons(head(tail(f)), body)), acc))
        else:
            return xar_t11_mark_traits(tail(forms), taken, scope, homes, tbl, claims, cons(f, acc))

# Set of the canonical keys of every defaulting trait (top level and in modules).
# local
def xar_t11_dflt_keys(forms, scope: str, acc):
    if (not pairp(forms)):
        return acc
    elif (al_truthy(xar_trait_form_p(head(forms))) and (not (xar_trait_defaults(head(forms)) is None))):
        return xar_t11_dflt_keys(tail(forms), scope, (
            lambda traw, _tv:
                map_put(acc, xar_t11_decl_key(traw, scope), True)
        )(*(xar_trait_hdr(head(forms)))))
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        al_equal(str(head(head(forms))), "module") and
        pairp(tail(head(forms)))):
        return xar_t11_dflt_keys(tail(forms), scope, xar_t11_dflt_keys(tail(tail(head(forms))), (scope + "/" + string_downcase(str(head(tail(head(forms)))))), acc))
    else:
        return xar_t11_dflt_keys(tail(forms), scope, acc)

# Complete one impl with stubs for the defaults it omits plus the marker naming them.
# local
def xar_t11_fill_impl(f, tbl, scope: str):
    traw, ty = xar_impl_hdr(f)
    tkey = xar_t11_resolve_key(traw, scope, tbl)
    tf = (None if (tkey is None) else tbl.get(tkey))
    if (tf is None):
        return f
    else:
        have = xar_map_list(xar_impl_members(f), (lambda d: string_downcase(xar_impl_member_name(d))))
        miss = xar_filter(xar_trait_defaults(tf), (lambda d: al_bool((not al_truthy(xar_str_in_list_p(string_downcase(str(head(tail(d)))), have))))))
        if (miss is None):
            return f
        else:
            return xar_append_fast(f, cons(
                cons(
                    string_to_symbol(":alien-default-stubs"),
                    xar_map_list(miss, (lambda d: string_downcase(str(head(tail(d))))))
                ),
                cons(
                    cons(
                        string_to_symbol(":alien-default-mono"),
                        xar_map_list(xar_filter(miss, (lambda d: xar_default_mono_p(tf, d))), (lambda d: string_downcase(str(head(tail(d))))))
                    ),
                    xar_map_list(miss, (lambda d: xar_trait_default_stub(tf, d, ty, scope)))
                )
            ))

# Shared default functions of the defaulting traits homed in one scope (a return-only type variable
# default has no callable shared generic in C++20 or Go, whose impls carry its body instead).
# local
def xar_t11_scope_default_fns(tlows, tbl, lang: str, acc):
    if (tlows is None):
        return reverse(acc)
    else:
        tf = tbl.get(head(tlows))
        return xar_t11_scope_default_fns(tail(tlows), tbl, lang, xar_rev_append(xar_map_list(xar_filter(xar_trait_defaults(tf), (lambda d: al_bool((not (al_truthy(xar_str_eq2(lang, "cpp", "go")) and al_truthy(xar_default_mono_p(tf, d))))))), (lambda d: xar_trait_default_fn_def(tf, d, lang))), acc))

# Scope (`""` for the top level, else the module path) where each defaulting trait's shared functions
# live: beside its last impl, where its forwarders are emitted, else beside the trait itself.
# local
def xar_t11_home_scopes(forms, scope: str, tbl, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        return xar_t11_home_scopes(tail(forms), scope, tbl, ((
            lambda traw, _tv:
                (
                    lambda k:
                        (acc if (("i:" + k) in acc) else map_put(acc, k, scope))
                )(xar_t11_decl_key(traw, scope))
        )(*(xar_trait_hdr(f))) if (al_truthy(xar_trait_form_p(f)) and (not (xar_trait_defaults(f) is None))) else ((
            lambda traw, _ty:
                (
                    lambda k:
                        (acc if (k is None) else map_put(map_put(acc, k, scope), ("i:" + k), True))
                )(xar_t11_resolve_key(traw, scope, tbl))
        )(*(xar_impl_hdr(f))) if al_truthy(xar_impl_form_p(f)) else (xar_t11_home_scopes(tail(tail(f)), (scope + "/" + string_downcase(str(head(tail(f))))), tbl, acc) if (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "module") and pairp(tail(f))) else acc))))

# Traits whose shared default functions are homed in `scope`.
# local
def xar_t11_scope_traits(homes, scope: str, tbl):
    return xar_filter(map_keys(tbl), (lambda k: al_equal(al_map_get_or(homes, k, ""), scope)))

# Fill impls and append each scope's shared default functions at the end of that scope (the top
# level or an inline module body), keeping positional docblock indices aligned. Rust renders
# defaults inside the trait and gets stubs only.
# local
def xar_t11_fill_scope(forms, tbl, lang: str, scope: str, homes):
    filled = xar_map_list(forms, (lambda f: (xar_t11_fill_impl(f, tbl, scope) if al_truthy(xar_impl_form_p(f)) else (cons(
        head(f),
        cons(
            head(tail(f)),
            xar_t11_fill_scope(tail(tail(f)), tbl, lang, (scope + "/" + string_downcase(str(head(tail(f))))), homes)
        )
    ) if (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "module") and pairp(tail(f))) else f))))
    if al_equal(lang, "rust"):
        return filled
    else:
        return xar_append_fast(filled, xar_t11_scope_default_fns(xar_t11_scope_traits(homes, scope, tbl), tbl, lang, None))

# Wave-T11 pre-pass: name each default's shared function collision-free, stub omitted default
# methods into every impl (descending into inline modules) and home the shared functions.
def xar_t11_desugar(forms, lang: str):
    taken = xar_user_norms(forms)
    homes = xar_t11_home_scopes(forms, "", xar_t11_dflt_keys(forms, "", {}), {})
    marked, tbl, _claims = xar_t11_mark_traits(forms, taken, "", homes, {}, {}, None)
    if al_num_eq(al_len(map_keys(tbl)), 0):
        return forms
    else:
        return xar_t11_fill_scope(marked, tbl, lang, "", homes)

# Numeric kind of a type annotation: `int` for the exact integer, `num` for any number (`number` is
# its alias), else `nil`.
def xar_num_kind_of_type(ty):
    if symbolp(ty):
        s = string_downcase(str(ty))
        if al_equal(s, "int"):
            return sym("int")
        elif al_truthy(xar_str_eq2(s, "num", "number")):
            return sym("num")
        else:
            return None
    else:
        return None

# Walk every form for an `int`, `num` or `number` symbol outside call-head and quoted positions,
# returning `(values uses-int uses-num)` straight from the AST (comments and strings never count).
def xar_num_type_uses(forms):
    return xar_num_uses_loop(forms, None, None)

# Worklist walk of `xar-num-type-uses`.
# local
def xar_num_uses_loop(todo, ui, un):
    if (todo is None):
        return (ui, un)
    elif (not pairp(todo)):
        return (ui, un)
    else:
        x = head(todo)
        if symbolp(x):
            k = xar_num_kind_of_type(x)
            return xar_num_uses_loop(tail(todo), (ui if al_truthy(ui) else al_eq(k, sym("int"))), (un if al_truthy(un) else al_eq(k, sym("num"))))
        elif (pairp(x) and symbolp(head(x)) and al_truthy(xar_str_eq2(str(head(x)), "quote", "quasiquote"))):
            return xar_num_uses_loop(tail(todo), ui, un)
        elif (pairp(x) and symbolp(head(x))):
            return xar_num_uses_loop(xar_append_fast(xar_strip_nonlist0(tail(x)), tail(todo)), ui, un)
        elif pairp(x):
            return xar_num_uses_loop(xar_append_fast(xar_strip_nonlist0(x), tail(todo)), ui, un)
        else:
            return xar_num_uses_loop(tail(todo), ui, un)

# Proper-list prefix of a possibly dotted list.
# local
def xar_strip_nonlist0(xs):
    if pairp(xs):
        return cons(head(xs), xar_strip_nonlist0(tail(xs)))
    else:
        return None

# Header name of a definition form, lowercased, or `""`.
# local
def xar_np_def_name(f) -> str:
    h = head(tail(f))
    if symbolp(h):
        return string_downcase(str(h))
    elif (pairp(h) and symbolp(head(h))):
        return string_downcase(str(head(h)))
    else:
        return ""

# True for a `def`/`def-`/`defun`/`defun-local` form with a parameter list.
# local
def xar_np_def_p(f) -> bool:
    return (
        (
            (
                (pairp(tail(f)) and pairp(tail(tail(f))))
                if al_truthy(al_or(
                    xar_str_eq2(str(head(f)), "def", "def-"),
                    lambda: xar_str_eq2(str(head(f)), "defun", "defun-local")
                ))
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Return kind and per-parameter kinds of a definition, the call-site facts the pass needs.
# local
def xar_np_sig(f):
    params = head(tail(tail(f)))
    rest = tail(tail(tail(f)))
    rk = (
        xar_num_kind_of_type(head(tail(rest)))
        if (pairp(rest) and
            symbolp(head(rest)) and
            al_truthy(xar_str_eq2(str(head(rest)), "->", "|->|")) and
            pairp(tail(rest)))
        else None
    )
    return [rk, xar_np_param_kinds(params, None)]

# Kinds of a parameter list (stopping at `&rest`, whose collected list is never numeric).
# local
def xar_np_param_kinds(params, acc):
    if (not pairp(params)):
        return reverse(acc)
    elif (symbolp(head(params)) and al_equal(string_downcase(str(head(params))), "&rest")):
        return reverse(acc)
    elif (pairp(head(params)) and pairp(tail(head(params)))):
        return xar_np_param_kinds(tail(params), cons(xar_num_kind_of_type(head(tail(head(params)))), acc))
    else:
        return xar_np_param_kinds(tail(params), cons(None, acc))

# Collect `fn-low -> #(ret-kind param-kinds)` for every definition (top level and in modules).
# local
def xar_np_ftbl(forms, tbl):
    if (not pairp(forms)):
        return tbl
    elif al_truthy(xar_np_def_p(head(forms))):
        return xar_np_ftbl(tail(forms), map_put(tbl, xar_np_def_name(head(forms)), xar_np_sig(head(forms))))
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        al_equal(str(head(head(forms))), "module")):
        return xar_np_ftbl(tail(forms), xar_np_ftbl(tail(tail(head(forms))), tbl))
    else:
        return xar_np_ftbl(tail(forms), tbl)

# Bind typed parameters to their numeric kinds and shadow untyped ones.
# local
def xar_np_bind_params(params, env):
    if (not pairp(params)):
        return env
    elif symbolp(head(params)):
        return xar_np_bind_params(tail(params), map_del(env, string_downcase(str(head(params)))))
    elif (pairp(head(params)) and symbolp(head(head(params))) and pairp(tail(head(params)))):
        k = xar_num_kind_of_type(head(tail(head(params))))
        nm = string_downcase(str(head(head(params))))
        return xar_np_bind_params(tail(params), (map_del(env, nm) if (k is None) else map_put(env, nm, k)))
    else:
        return xar_np_bind_params(tail(params), env)

# Helper symbol for one checked operation (`al-int-add`, `al-num-mul`, ...).
# local
def xar_np_op_sym(kind: str, op: str):
    return string_to_symbol(("al-" + kind + "-" + xar_np_op_name(op)))

# Name of an arithmetic operator inside a helper symbol.
# local
def xar_np_op_name(op: str) -> str:
    if al_equal(op, "+"):
        return "add"
    elif al_equal(op, "-"):
        return "sub"
    else:
        return "mul"

# Fold operands left-associatively into nested binary helper calls.
# local
def xar_np_fold(hs, args):
    if (tail(args) is None):
        return head(args)
    else:
        return xar_np_fold(hs, cons([hs, head(args), head(tail(args))], tail(tail(args))))

# Wrap a Rust value bound for a `num` slot in `al-num-from` unless it is already a `num`.
# local
def xar_np_num_arg(e, k, lang: str):
    if (al_equal(lang, "rust") and (not al_eq(k, sym("num")))):
        return [string_to_symbol("al-num-from"), e]
    else:
        return e

# Rewrite a list of expressions, returning `(values exprs kinds)`.
# local
def xar_np_list(xs, env, ftbl, lang: str, acc_e, acc_k):
    if (not pairp(xs)):
        return (reverse(acc_e), reverse(acc_k))
    else:
        e, k = xar_np_expr(head(xs), env, ftbl, lang)
        return xar_np_list(tail(xs), env, ftbl, lang, cons(e, acc_e), cons(k, acc_k))

# Rewrite call arguments for a callee whose parameters have numeric kinds (Rust `num` slots).
# local
def xar_np_call_args(es, ks, pks, lang: str, acc):
    if (es is None):
        return reverse(acc)
    else:
        return xar_np_call_args(tail(es), tail(ks), (tail(pks) if pairp(pks) else None), lang, cons(
            (
                xar_np_num_arg(head(es), head(ks), lang)
                if (pairp(pks) and al_eq(head(pks), sym("num")))
                else head(es)
            ),
            acc
        ))

# Rewrite `let`/`let*`/`par-let` bindings, threading numeric kinds into the body environment.
# local
def xar_np_bindings(bs, env0, env, ftbl, lang: str, seq: bool, acc):
    if (not pairp(bs)):
        return (reverse(acc), env)
    else:
        b = head(bs)
        if (not (pairp(b) and pairp(tail(b)))):
            return xar_np_bindings(tail(bs), env0, env, ftbl, lang, seq, cons(b, acc))
        else:
            lhs = head(b)
            typed = (pairp(lhs) and (symbolp(head(lhs)) and pairp(tail(lhs))))
            nm = (string_downcase(str(head(lhs))) if al_truthy(typed) else (string_downcase(str(lhs)) if symbolp(lhs) else ""))
            dk = (xar_num_kind_of_type(head(tail(lhs))) if al_truthy(typed) else None)
            ie, ik = xar_np_expr(head(tail(b)), (env if al_truthy(seq) else env0), ftbl, lang)
            k = (dk if al_truthy(typed) else ik)
            ie2 = (xar_np_num_arg(ie, ik, lang) if al_eq(dk, sym("num")) else ie)
            env2 = (env if al_equal(nm, "") else (map_del(env, nm) if (k is None) else map_put(env, nm, k)))
            return xar_np_bindings(tail(bs), env0, env2, ftbl, lang, seq, cons(cons(lhs, cons(ie2, tail(tail(b)))), acc))

# Rewrite one expression, returning `(values expr kind)`: arithmetic touching a `num` operand calls
# the checked `al-num-*` helpers in every non-JS target, arithmetic touching an `int` operand calls the
# checked `al-int-*` helpers in the fixed-width targets (Rust, Go, C++20), and Rust `num` slots get
# explicit conversions. JavaScript and TypeScript need none: BigInt and Number already behave so.
def xar_np_expr(e, env, ftbl, lang: str):
    if (symbolp(e) and (not (e is None)) and (not al_eq(e, True))):
        return (e, al_map_get_or(env, string_downcase(str(e)), None))
    elif (not pairp(e)):
        return (e, None)
    elif (not symbolp(head(e))):
        es, _ks = xar_np_list(e, env, ftbl, lang, None, None)
        return (es, None)
    else:
        hn = string_downcase(str(head(e)))
        if al_truthy(xar_str_eq2(hn, "quote", "quasiquote")):
            return (e, None)
        elif ((al_equal(hn, "+") or al_equal(hn, "-") or al_equal(hn, "*")) and
            pairp(tail(e)) and
            al_truthy(xar_proper_list_p(e))):
            es, ks = xar_np_list(tail(e), env, ftbl, lang, None, None)
            has_num = xar_str_in_list_p("num", xar_map_list(ks, (lambda k: ("" if (k is None) else str(k)))))
            has_int = xar_str_in_list_p("int", xar_map_list(ks, (lambda k: ("" if (k is None) else str(k)))))
            fixed = xar_str_eq2(lang, "rust", "go")
            int_ok = (fixed if al_truthy(fixed) else al_equal(lang, "cpp"))
            args = (cons(0, es) if (al_equal(hn, "-") and (tail(es) is None)) else es)
            if al_truthy(has_num):
                return (xar_np_fold(xar_np_op_sym("num", hn), args), sym("num"))
            elif (al_truthy(has_int) and al_truthy(int_ok)):
                return (xar_np_fold(xar_np_op_sym("int", hn), args), sym("int"))
            elif al_truthy(has_int):
                return (cons(head(e), es), sym("int"))
            else:
                return (cons(head(e), es), None)
        elif (al_equal(lang, "go") and
            (al_truthy(xar_str_eq2(hn, "<", ">")) or al_truthy(xar_str_eq2(hn, "<=", ">="))) and
            pairp(tail(e)) and
            pairp(tail(tail(e))) and
            (tail(tail(tail(e))) is None)):
            es, ks = xar_np_list(tail(e), env, ftbl, lang, None, None)
            if (al_eq(head(ks), sym("num")) or al_eq(head(tail(ks)), sym("num"))):
                return (cons(
                    string_to_symbol(("al-num-" + ("lt" if al_equal(hn, "<") else ("gt" if al_equal(hn, ">") else ("le" if al_equal(hn, "<=") else "ge"))))),
                    es
                ), None)
            else:
                return (cons(head(e), es), None)
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
            pairp(tail(e)) and
            al_truthy(xar_proper_list_p(head(tail(e))))):
            bs, env2 = xar_np_bindings(head(tail(e)), env, env, ftbl, lang, al_equal(hn, "let*"), None)
            body, ks = xar_np_list(tail(tail(e)), env2, ftbl, lang, None, None)
            return (cons(head(e), cons(bs, body)), (None if (ks is None) else xar_list_last(ks)))
        elif (al_equal(hn, "lambda") and pairp(tail(e))):
            body, _ks = xar_np_list(tail(tail(e)), xar_np_bind_params(head(tail(e)), env), ftbl, lang, None, None)
            return (cons(head(e), cons(head(tail(e)), body)), None)
        elif al_truthy(xar_np_def_p(e)):
            return (xar_np_def(e, env, ftbl, lang), None)
        elif (al_equal(hn, "if") and pairp(tail(e))):
            es, ks = xar_np_list(tail(e), env, ftbl, lang, None, None)
            return (cons(head(e), es), (
                al_or(head(tail(ks)), lambda: (head(tail(tail(ks))) if pairp(tail(tail(ks))) else None))
                if pairp(tail(ks))
                else None
            ))
        elif al_equal(hn, "progn"):
            es, ks = xar_np_list(tail(e), env, ftbl, lang, None, None)
            return (cons(head(e), es), (None if (ks is None) else xar_list_last(ks)))
        elif (hn in ftbl):
            es, ks = xar_np_list(tail(e), env, ftbl, lang, None, None)
            sig = ftbl.get(hn)
            return (cons(head(e), xar_np_call_args(es, ks, al_at(sig, 1), lang, None)), al_at(sig, 0))
        elif al_truthy(xar_proper_list_p(e)):
            es, _ks = xar_np_list(tail(e), env, ftbl, lang, None, None)
            return (cons(head(e), es), None)
        else:
            return (e, None)

# Rewrite one definition's body under its typed parameters, converting a Rust `num` function's
# non-`num` tail value with `al-num-from`.
def xar_np_def(f, env, ftbl, lang: str):
    params = head(tail(tail(f)))
    rest = tail(tail(tail(f)))
    has_ret = (
        (
            (pairp(tail(rest)) if al_truthy(xar_str_eq2(str(head(rest)), "->", "|->|")) else None)
            if symbolp(head(rest))
            else None
        )
        if pairp(rest)
        else None
    )
    rk = (xar_num_kind_of_type(head(tail(rest))) if al_truthy(has_ret) else None)
    pre = ([head(rest), head(tail(rest))] if al_truthy(has_ret) else None)
    tail_2 = (tail(tail(rest)) if al_truthy(has_ret) else rest)
    env2 = xar_np_bind_params(params, env)
    es, ks = xar_np_list(tail_2, env2, ftbl, lang, None, None)
    es2 = (
        xar_append_fast(xar_np_butlast(es, None), [[string_to_symbol("al-num-from"), xar_list_last(es)]])
        if (al_eq(rk, sym("num")) and
            al_equal(lang, "rust") and
            pairp(es) and
            (not al_eq(xar_list_last(ks), sym("num"))))
        else es
    )
    return cons(head(f), cons(head(tail(f)), cons(params, xar_append_fast(pre, es2))))

# All elements of a proper list except its last.
# local
def xar_np_butlast(xs, acc):
    if ((xs is None) or (tail(xs) is None)):
        return reverse(acc)
    else:
        return xar_np_butlast(tail(xs), cons(head(xs), acc))

# Rewrite the definitions of one scope: top-level and module definitions, impl members and trait
# default bodies.
# local
def xar_np_forms(forms, ftbl, lang: str):
    return xar_map_list(forms, (lambda f: (xar_np_def(f, {}, ftbl, lang) if al_truthy(xar_np_def_p(f)) else (cons(
        head(f),
        cons(
            head(tail(f)),
            xar_map_list(tail(tail(f)), (lambda d: (xar_np_def(d, {}, ftbl, lang) if al_truthy(xar_np_def_p(d)) else d)))
        )
    ) if (pairp(f) and
        symbolp(head(f)) and
        al_truthy(xar_str_eq2(str(head(f)), "impl", "trait")) and
        pairp(tail(f))) else (cons(head(f), cons(head(tail(f)), xar_np_forms(tail(tail(f)), ftbl, lang))) if (pairp(f) and symbolp(head(f)) and al_equal(str(head(f)), "module") and pairp(tail(f))) else f)))))

# Wave-T11 numeric pass: route arithmetic on `int` / `num` values through checked helpers so no
# target silently wraps or mixes an exact integer with an f64 (only when the program uses them).
def xar_t11_num_pass(forms, lang: str):
    if al_truthy(xar_str_eq2(lang, "js", "ts")):
        return forms
    else:
        ui, un = xar_num_type_uses(forms)
        if (not (al_truthy(ui) or al_truthy(un))):
            return forms
        else:
            return xar_np_forms(forms, xar_np_ftbl(forms, {}), lang)

# Stable reorder moving dispatch entries whose head label (read by `label-of`) is `num`/`number`
# after all others, so the any-number impl never shadows an `int`, `i64` or `f64` impl.
def xar_num_impls_last(xs, label_of):
    return xar_append_fast(xar_filter(xs, (lambda x: al_bool((not al_truthy(xar_str_eq2(label_of(x), "num", "number")))))), xar_filter(xs, (lambda x: xar_str_eq2(label_of(x), "num", "number"))))

# Prepare a program for one target: desugar default methods, route `int`/`num` arithmetic through
# checked helpers, and return `(values forms info)`, where `info` maps `norms` (user names), `ui` /
# `un` (whether `int` / `num` types appear) and `helpers` (checked helpers called) read off the AST.
def xar_t11_prepare(forms, lang: str):
    norms = xar_user_norms(forms)
    ui, un = xar_num_type_uses(forms)
    out = xar_t11_num_pass(xar_t11_desugar(forms, lang), lang)
    return (out, map_put(map_put(map_put(map_put({}, "norms", norms), "ui", ui), "un", un), "helpers", xar_t11_helper_uses(out, {})))

# Set of checked-helper stems (`int_add`, `num_from`, ...) called anywhere in the prepared forms,
# read from call heads only, so a string or comment naming a helper never emits it.
# local
def xar_t11_helper_uses(todo, acc):
    if (not pairp(todo)):
        return acc
    elif (not pairp(head(todo))):
        return xar_t11_helper_uses(tail(todo), acc)
    else:
        x = head(todo)
        hd = head(x)
        acc2 = (
            map_put(acc, xar_t11_helper_stem(str(hd)), True)
            if (symbolp(hd) and (not (xar_t11_helper_op(str(hd)) is None)))
            else acc
        )
        if (symbolp(hd) and al_truthy(xar_str_eq2(str(hd), "quote", "quasiquote"))):
            return xar_t11_helper_uses(tail(todo), acc2)
        else:
            return xar_t11_helper_uses(xar_append_fast(xar_strip_nonlist0(x), tail(todo)), acc2)

# Helper stem of a checked helper symbol (`al-int-add` -> `int_add`).
# local
def xar_t11_helper_stem(nm: str) -> str:
    rest = al_sub(nm, 3, al_len(nm))
    d = string_find(rest, "-", 0)
    return (al_sub(rest, 0, d) + "_" + al_sub(rest, al_wrap((d + 1)), al_len(rest)))

# Record the user-name set, the AST facts and the collision-free numeric type names of one target.
def xar_t11_stbl(stbl, info, lang: str):
    norms = info.get("norms")
    s0 = map_put(map_put(map_put(map_put(({} if (stbl is None) else stbl), "__user_norms", norms), "__t11_uses_int", info.get("ui")), "__t11_uses_num", info.get("un")), "__t11_helpers", info.get("helpers"))
    int_base = ("AlienInt" if al_equal(lang, "rust") else "AlInt")
    return map_put(map_put(s0, "__t11_int_name", xar_fresh_name(int_base, norms)), "__t11_num_name", xar_fresh_name("AlienNum", norms))

# Collision-free spelling of a synthesized top-level name in the target (`OrdDefaults`, `Ord_i64`).
def xar_t11_fresh(base: str, stbl) -> str:
    return xar_fresh_name(base, (None if (stbl is None) else stbl.get("__user_norms")))

# Rendered name of the exact-integer type alias in Rust, Go and C++20.
def xar_t11_int_name(stbl, lang: str) -> str:
    return al_map_get_or(({} if (stbl is None) else stbl), "__t11_int_name", ("AlienInt" if al_equal(lang, "rust") else "AlInt"))

# Rendered name of the Rust any-number type.
def xar_t11_num_name(stbl) -> str:
    return al_map_get_or(({} if (stbl is None) else stbl), "__t11_num_name", "AlienNum")

# Exact-numeric preamble of one target: the `int`/`num` type aliases the program's types use and the
# checked helpers the prepared AST calls, each stating the target's limit so no answer is silently wrong.
def xar_t11_num_prelude(lang: str, stbl) -> str:
    used = al_map_get_or(({} if (stbl is None) else stbl), "__t11_helpers", {})
    any_num = (
        al_bool(("num_add" in used)) or
        (
            al_bool(("num_sub" in used)) or
            (
                al_bool(("num_mul" in used)) or
                (
                    al_bool(("num_from" in used)) or
                    (
                        al_bool(("num_lt" in used)) or
                        (al_bool(("num_gt" in used)) or (al_bool(("num_le" in used)) or al_bool(("num_ge" in used))))
                    )
                )
            )
        )
    )
    any_int = (al_bool(("int_add" in used)) or (al_bool(("int_sub" in used)) or al_bool(("int_mul" in used))))
    ui = (
        any_int
        if al_truthy(any_int)
        else (
            any_num
            if al_truthy(any_num)
            else (stbl.get("__t11_uses_int") if (not (stbl is None)) else None)
        )
    )
    un = (
        any_num
        if al_truthy(any_num)
        else (stbl.get("__t11_uses_num") if (not (stbl is None)) else None)
    )
    if al_equal(lang, "rust"):
        return xar_t11_rust_prelude(stbl, ui, un, any_int, any_num)
    elif al_equal(lang, "cpp"):
        return xar_t11_cpp_prelude(stbl, ui, any_int, any_num)
    elif al_equal(lang, "go"):
        return xar_t11_go_prelude(stbl, ui, any_int, any_num, used)
    elif al_equal(lang, "py"):
        if al_truthy(any_num):
            return xar_t11_py_num_helpers()
        else:
            return ""
    else:
        return ""

# Rust `int`/`num` aliases and checked helpers: `int` is `i128`, `num` an enum of exact integer or f64.
# local
def xar_t11_rust_prelude(stbl, ui, un, any_int, any_num) -> str:
    iname = xar_t11_int_name(stbl, "rust")
    nname = xar_t11_num_name(stbl)
    return ((
        ("// Alien `int` is an exact integer; this Rust view spells it i128 (" + iname + "): int arithmetic is checked and\n" + "// panics past the i128 range, and an integer literal outside it is a compile error.\n" + "pub type " + iname + " = i128;\n")
        if (al_truthy(ui) or al_truthy(un))
        else ""
    ) + (
        (xar_t11_rust_int_fn("add", "checked_add", iname) + xar_t11_rust_int_fn("sub", "checked_sub", iname) + xar_t11_rust_int_fn("mul", "checked_mul", iname))
        if (al_truthy(any_int) or al_truthy(any_num) or al_truthy(un))
        else ""
    ) + (
        ("// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,\n" + "// as Alien raises a type error.\n" + "#[derive(Debug, Clone, Copy, PartialEq)]\n" + "pub enum " + nname + " {\n    Int(" + iname + "),\n    F64(f64),\n}\n" + xar_t11_rust_from(nname, "i32", ("Int(x as " + iname + ")")) + xar_t11_rust_from(nname, "i64", ("Int(x as " + iname + ")")) + xar_t11_rust_from(nname, "i128", "Int(x)") + xar_t11_rust_from(nname, "f64", "F64(x)") + "impl PartialOrd for " + nname + " {\n" + "    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {\n" + "        match (self, o) {\n" + "            (" + nname + "::Int(a), " + nname + "::Int(b)) => a.partial_cmp(b),\n" + "            (" + nname + "::F64(a), " + nname + "::F64(b)) => a.partial_cmp(b),\n" + "            _ => panic!(\"Alien num comparison: cannot mix int and f64\"),\n" + "        }\n    }\n}\n" + "impl std::fmt::Display for " + nname + " {\n" + "    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {\n" + "        match self {\n            " + nname + "::Int(v) => write!(f, \"{}\", v),\n            " + nname + "::F64(v) => write!(f, \"{:?}\", v),\n        }\n    }\n}\n" + "pub fn al_num_from<T: Into<" + nname + ">>(x: T) -> " + nname + " {\n    x.into()\n}\n" + "pub fn al_num_arith(a: " + nname + ", b: " + nname + ", op: char) -> " + nname + " {\n" + "    match (a, b) {\n" + "        (" + nname + "::Int(x), " + nname + "::Int(y)) => " + nname + "::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),\n" + "        (" + nname + "::F64(x), " + nname + "::F64(y)) => " + nname + "::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),\n" + "        _ => panic!(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\"),\n" + "    }\n}\n" + xar_t11_rust_num_fn("add", "+", "Add", nname) + xar_t11_rust_num_fn("sub", "-", "Sub", nname) + xar_t11_rust_num_fn("mul", "*", "Mul", nname))
        if al_truthy(un)
        else ""
    ) + ("\n" if (al_truthy(ui) or al_truthy(un)) else ""))

# One checked Rust `int` helper.
# local
def xar_t11_rust_int_fn(op: str, chk: str, iname: str) -> str:
    return ("pub fn al_int_" + op + "(a: impl Into<" + iname + ">, b: impl Into<" + iname + ">) -> " + iname + " {\n" + "    a.into()." + chk + "(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")\n}\n")

# One `From` conversion into the Rust `num` enum.
# local
def xar_t11_rust_from(nname: str, src: str, a: str) -> str:
    return ("impl From<" + src + "> for " + nname + " {\n    fn from(x: " + src + ") -> Self {\n        " + nname + "::" + a + "\n    }\n}\n")

# One Rust `num` helper plus its operator impl.
# local
def xar_t11_rust_num_fn(op: str, sym_op: str, tr: str, nname: str) -> str:
    return ("pub fn al_num_" + op + "(a: impl Into<" + nname + ">, b: impl Into<" + nname + ">) -> " + nname + " {\n" + "    al_num_arith(a.into(), b.into(), '" + sym_op + "')\n}\n" + "impl std::ops::" + tr + " for " + nname + " {\n    type Output = " + nname + ";\n" + "    fn " + op + "(self, o: " + nname + ") -> " + nname + " {\n        al_num_arith(self, o, '" + sym_op + "')\n    }\n}\n")

# C++20 `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `AlVal`.
# local
def xar_t11_cpp_prelude(stbl, ui, any_int, any_num) -> str:
    iname = xar_t11_int_name(stbl, "cpp")
    return ((
        ("// Alien `int` is an exact integer; this C++20 view spells it as 64-bit " + iname + ": int arithmetic is checked and\n" + "// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.\n" + "using " + iname + " = int64_t;\n")
        if al_truthy(ui)
        else ""
    ) + (
        (xar_t11_cpp_int_fn("add", iname) + xar_t11_cpp_int_fn("sub", iname) + xar_t11_cpp_int_fn("mul", iname))
        if (al_truthy(any_int) or al_truthy(any_num))
        else ""
    ) + (
        ("// Alien `num` (any number) is an AlVal holding an int64_t or a double; mixing the two in arithmetic\n" + "// throws std::domain_error, as Alien raises a type error.\n" + "[[nodiscard]] inline AlVal al_num_arith(const AlVal& a, const AlVal& b, char op) {\n" + "  if (a.is_int() && b.is_int()) return AlVal(op == '+' ? al_int_add(a.iv, b.iv) : op == '-' ? al_int_sub(a.iv, b.iv) : al_int_mul(a.iv, b.iv));\n" + "  if (a.is_f64() && b.is_f64()) return AlVal(op == '+' ? a.fv + b.fv : op == '-' ? a.fv - b.fv : a.fv * b.fv);\n" + "  throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");\n" + "}\n" + "[[nodiscard]] inline AlVal al_num_add(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '+'); }\n" + "[[nodiscard]] inline AlVal al_num_sub(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '-'); }\n" + "[[nodiscard]] inline AlVal al_num_mul(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '*'); }\n")
        if al_truthy(any_num)
        else ""
    ) + ("\n" if al_truthy(ui) else ""))

# One checked C++20 `int` helper.
# local
def xar_t11_cpp_int_fn(op: str, iname: str) -> str:
    return ("[[nodiscard]] inline " + iname + " al_int_" + op + "(" + iname + " a, " + iname + " b) {\n" + "  " + iname + " r;\n" + "  if (__builtin_" + op + "_overflow(a, b, &r)) throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");\n" + "  return r;\n}\n")

# Go `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `any`.
# local
def xar_t11_go_prelude(stbl, ui, any_int, any_num, used) -> str:
    iname = xar_t11_int_name(stbl, "go")
    return ((
        ("// Alien `int` is an exact integer; this Go view spells it as 64-bit " + iname + ": int arithmetic is checked and\n" + "// panics past the int64 range, and an integer literal beyond it is a compile error.\n" + "type " + iname + " = int64\n\n")
        if al_truthy(ui)
        else ""
    ) + (
        ("func alIntAdd(a, b " + iname + ") " + iname + " {\n\tr := a + b\n\tif (b > 0 && r < a) || (b < 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n" + "func alIntSub(a, b " + iname + ") " + iname + " {\n\tr := a - b\n\tif (b < 0 && r < a) || (b > 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n" + "func alIntMul(a, b " + iname + ") " + iname + " {\n\tif a == 0 || b == 0 {\n\t\treturn 0\n\t}\n\tr := a * b\n" + "\tif r/b != a || (a == -1 && b == -1<<63) || (b == -1 && a == -1<<63) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n")
        if (al_truthy(any_int) or al_truthy(any_num))
        else ""
    ) + (
        ("// Alien `num` (any number) is an any holding an int64 or a float64; mixing the two panics, as Alien raises a type error.\n" + "func alNumInt(x any) (" + iname + ", bool) {\n\tswitch v := x.(type) {\n\tcase int64:\n\t\treturn v, true\n\tcase int:\n\t\treturn " + iname + "(v), true\n\t}\n\treturn 0, false\n}\n\n" + "func alNumArith(a, b any, op byte) any {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn alIntAdd(ai, bi)\n\t\tcase '-':\n\t\t\treturn alIntSub(ai, bi)\n\t\t}\n\t\treturn alIntMul(ai, bi)\n\t}\n" + "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn af + bf\n\t\tcase '-':\n\t\t\treturn af - bf\n\t\t}\n\t\treturn af * bf\n\t}\n" + "\tpanic(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\")\n}\n\n" + "func alNumAdd(a, b any) any { return alNumArith(a, b, '+') }\n\n" + "func alNumSub(a, b any) any { return alNumArith(a, b, '-') }\n\n" + "func alNumMul(a, b any) any { return alNumArith(a, b, '*') }\n\n")
        if al_truthy(any_num)
        else ""
    ) + (
        ("func alNumCmp(a, b any) int {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tif ai < bi {\n\t\t\treturn -1\n\t\t} else if ai > bi {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n" + "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tif af < bf {\n\t\t\treturn -1\n\t\t} else if af > bf {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n" + "\tpanic(\"Alien num comparison: cannot mix int and f64\")\n}\n\n" + "func alNumLt(a, b any) bool { return alNumCmp(a, b) < 0 }\n\n" + "func alNumGt(a, b any) bool { return alNumCmp(a, b) > 0 }\n\n" + "func alNumLe(a, b any) bool { return alNumCmp(a, b) <= 0 }\n\n" + "func alNumGe(a, b any) bool { return alNumCmp(a, b) >= 0 }\n\n")
        if (("num_lt" in used) or ("num_gt" in used) or ("num_le" in used) or ("num_ge" in used))
        else ""
    ))

# Python checked `num` helpers: mixing an int with a float raises TypeError, as Alien does.
# local
def xar_t11_py_num_helpers() -> str:
    return ("def _al_num_chk(a, b):  # Alien `num`: an exact int or a float; mixing the two is a type error as in Alien\n" + "    if isinstance(a, bool) or isinstance(b, bool) or (type(a) is float) != (type(b) is float):\n" + "        raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")\n" + "def al_num_add(a, b): _al_num_chk(a, b); return a + b\n" + "def al_num_sub(a, b): _al_num_chk(a, b); return a - b\n" + "def al_num_mul(a, b): _al_num_chk(a, b); return a * b\n")

# Erlang checked `num` helpers appended after the module's functions when the prepared AST calls them.
def xar_t11_erl_num_helpers(info) -> str:
    if (not al_truthy((
        lambda h:
            (al_bool(("num_add" in h)) or (al_bool(("num_sub" in h)) or al_bool(("num_mul" in h))))
    )(info.get("helpers")))):
        return ""
    else:
        return ("%% Alien `num`: an exact integer or a float; mixing the two is a type error as in Alien\n" + "al_num_add(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A + B;\n" + "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n" + "al_num_sub(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A - B;\n" + "al_num_sub(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n" + "al_num_mul(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A * B;\n" + "al_num_mul(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n")

# Parameter list, return marker and return type of a definition, the pieces a generated forwarder or
# interface method reuses verbatim.
def xar_def_sig_parts(d):
    params = xar_strip_rest_marker(head(tail(tail(d))), None)
    rest = tail(tail(tail(d)))
    has_ret, raw_ret, _hc, _cs, _rq, _en, _dc, _body = xar_split_defun_parts_ev(rest, None)
    return (params, has_ret, raw_ret)

# Recognize a `!`-prefixed symbol in a type-argument position (a static capability `!io`, a declared
# `!e` effect variable, or a `!Type` uniqueness sigil), which is the only shape an effect argument takes.
def xar_bang_sym_p(x) -> bool:
    return (
        (lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Lowercased name of a `!`-prefixed symbol with the sigil removed (`!fs-ro` -> `fs-ro`).
def xar_bang_sym_name(x) -> str:
    s = str(x)
    return string_downcase(al_sub(s, 1, al_len(s)))

# Recognize a static capability argument (`!io`, `!fs-ro`, ...) applied to an effect-parameterized type.
def xar_cap_type_arg_p(x) -> bool:
    return (xar_cap_name_valid_p(xar_bang_sym_name(x)) if al_truthy(xar_bang_sym_p(x)) else None)

# Recognize an effect argument filling a slot the applied header does not resolve: when the type constructor is
# imported or otherwise unknown, a `!`-symbol naming one of the enclosing function's declared effect variables is
# an effect argument, never a value type (a `!Node` uniqueness sigil names no effect variable and stays a value).
def xar_evset_eff_arg_p(a, tp, evset) -> bool:
    return (
        (
            (al_bool((string_downcase(str(a)) in evset)) if al_truthy(xar_bang_sym_p(a)) else None)
            if (not (evset is None))
            else None
        )
        if al_equal(tp, "")
        else None
    )

# Recognize built-in Alien type constructors whose arguments must never be stripped as user effect arguments.
def xar_builtin_type_ctor_p(hn: str) -> bool:
    return (
        True
        if al_equal(hn, "?")
        else (
            True
            if al_equal(hn, "or")
            else (
                True
                if al_equal(hn, "tuple")
                else (
                    True
                    if al_equal(hn, "values")
                    else (
                        True
                        if al_equal(hn, "future")
                        else (
                            True
                            if al_equal(hn, "pid")
                            else (
                                True
                                if al_equal(hn, "list")
                                else (
                                    True
                                    if al_equal(hn, "vec")
                                    else (
                                        True
                                        if al_equal(hn, "pvec")
                                        else (
                                            True
                                            if al_equal(hn, "map")
                                            else (
                                                True
                                                if al_equal(hn, "pair")
                                                else (
                                                    True
                                                    if al_equal(hn, "fn")
                                                    else (
                                                        True
                                                        if al_equal(hn, "function")
                                                        else (True if al_equal(hn, "struct") else xar_prim_vec_head_p(hn))
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Recognize one erased effect argument of a type application: a capability (`!io`), a capability set
# (`(!io !fs)`), the pure spec `()` (on declared effect slots or unresolved constructors), any `!`-symbol
# filling a declared `!e` slot of the applied header, or a declared effect variable applied to an unresolved constructor.
def xar_eff_type_arg_p(a, tp, evset) -> bool:
    tp_eff = (xar_eff_var_str_p(tp) if stringp(tp) else None)
    if al_truthy(xar_bang_sym_p(a)):
        return al_or(
            xar_cap_type_arg_p(a),
            lambda: (tp_eff if al_truthy(tp_eff) else xar_evset_eff_arg_p(a, tp, evset))
        )
    elif (a is None):
        return (tp_eff if al_truthy(tp_eff) else al_equal(tp, ""))
    elif (pairp(a) and al_truthy(xar_proper_list_p(a)) and al_truthy(xar_all_p(a, xar_eff_sym_valid_p))):
        return True
    else:
        return None

# Walk a type application's arguments against the applied declaration's header parameters in
# lockstep, dropping every argument that fills an `!e` effect slot (or names a capability directly).
def xar_strip_eff_args_loop(args, tps, evset, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        tp = (head(tps) if pairp(tps) else "")
        rem_tps = (tail(tps) if pairp(tps) else None)
        if al_truthy(xar_eff_type_arg_p(a, tp, evset)):
            return xar_strip_eff_args_loop(tail(args), rem_tps, evset, acc)
        else:
            return xar_strip_eff_args_loop(tail(args), rem_tps, evset, cons(a, acc))

# Cheap guard: could any argument be an effect spec at all (so the applied header is resolved only
# for the rare effect-parameterized application)?
def xar_any_eff_shaped_arg_p(args) -> bool:
    if (not pairp(args)):
        return None
    elif ((head(args) is None) or
        al_truthy(xar_bang_sym_p(head(args))) or
        (pairp(head(args)) and
            al_truthy(xar_proper_list_p(head(args))) and
            al_truthy(xar_all_p(head(args), xar_eff_sym_valid_p)))):
        return True
    else:
        return xar_any_eff_shaped_arg_p(tail(args))

# Erase effect arguments from `(Router !io)` / `(Route str i64 !io)` / `(Router ())` so every target's
# type parameter list carries value types only; built-in constructors, uniqueness sigils (`!vec`, `!Node`),
# and the `compact` view are untouched.
def xar_strip_eff_type_args(args, hn, stbl, mod_ctx):
    if (al_truthy(xar_builtin_type_ctor_p(hn)) or (not al_truthy(xar_any_eff_shaped_arg_p(args)))):
        return args
    else:
        return xar_strip_eff_args_loop(args, xar_resolve_type_tparams(hn, stbl, mod_ctx), xar_cur_evset(stbl), None)

# Literal natural-number length of a length-indexed vector annotation, or -1 when the argument is
# missing, is not an integer literal, is negative, or exceeds i64 (`(vec T n)` with a symbolic `n`
# stays unindexed).
def xar_vec_len_lit(x) -> int:
    if (numberp(x) and (not f64p(x)) and (x >= 0) and (x <= 9223372036854775807)):
        return x
    else:
        return -1

# Declared length of `(vec T N)` / `(pvec T N)`, or -1 for a plain one-argument vector annotation.
def xar_vec_tail_len(args) -> int:
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        return xar_vec_len_lit(head(tail(args)))
    else:
        return -1

# Declared length of a primitive `(f64-vec N)`-style annotation, or -1 when it carries no literal length.
def xar_prim_vec_len(args) -> int:
    if (pairp(args) and (tail(args) is None)):
        return xar_vec_len_lit(head(args))
    else:
        return -1

# Recognize the five length-indexable primitive vector heads (`f64-vec`, `i64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
def xar_prim_vec_head_p(nm: str) -> bool:
    return (
        al_equal(nm, "f64-vec") or
        (
            al_equal(nm, "i64-vec") or
            (al_equal(nm, "f32-vec") or (al_equal(nm, "i32-vec") or al_equal(nm, "u8-vec")))
        )
    )

# `/* len=N */` provenance comment appended to targets whose type system cannot carry the length itself.
def xar_len_cmt(n: int) -> str:
    return (" /* len=" + str(n) + " */")

# Element type of a primitive length-indexed vector in Python, JS/TS, or Rust (Rust uses it to build `[T; N]`).
def xar_prim_vec_elem(nm: str, lang: str) -> str:
    if al_equal(nm, "f64-vec"):
        return xar_lang_case(lang, "float", "number", "f64")
    elif al_equal(nm, "f32-vec"):
        return xar_lang_case(lang, "float", "number", "f32")
    elif al_equal(nm, "i64-vec"):
        return xar_lang_case(lang, "int", "bigint", "i64")
    elif al_equal(nm, "i32-vec"):
        return xar_lang_case(lang, "int", "number", "i32")
    else:
        return xar_lang_case(lang, "int", "number", "u8")

# Go element type of a primitive length-indexed vector, used to build `[]T /* len=N */`.
def xar_go_prim_vec_elem(nm: str) -> str:
    if al_equal(nm, "f64-vec"):
        return "float64"
    elif al_equal(nm, "f32-vec"):
        return "float32"
    elif al_equal(nm, "i64-vec"):
        return "int64"
    elif al_equal(nm, "i32-vec"):
        return "int32"
    else:
        return "uint8"

# C++20 element type of a primitive length-indexed vector, used to build `std::vector<T> /* len=N */`.
def xar_cpp_prim_vec_elem(nm: str) -> str:
    if al_equal(nm, "f64-vec"):
        return "double"
    elif al_equal(nm, "f32-vec"):
        return "float"
    elif al_equal(nm, "i64-vec"):
        return "int64_t"
    elif al_equal(nm, "i32-vec"):
        return "int32_t"
    else:
        return "uint8_t"

# Erlang element type of a primitive length-indexed vector: Erlang lists carry no length, so
# `(f64-vec N)` is the same `list(float())` its unindexed spelling renders as.
def xar_erl_prim_vec_elem(nm: str) -> str:
    if (al_equal(nm, "f64-vec") or al_equal(nm, "f32-vec")):
        return "float()"
    else:
        return "integer()"

# Convert a declaration's generic type parameters (excluding `!`-prefixed effect variables) into collision-free target identifiers and a scoped lookup map.
def xar_disambig_tparams(tps, kw, is_go):
    vtps, _evs = xar_partition_tparams(tps)
    if (vtps is None):
        return (None, None)
    else:
        return xar_disambig_tparams_loop(vtps, kw, is_go, {}, None, {})

# Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
# sigil).
def xar_known_prim_type_p(nm0):
    _ub, nm = xar_strip_bang(nm0)
    return (
        al_equal(nm, "i64") or
        (
            al_equal(nm, "int") or
            (
                al_equal(nm, "fixnum") or
                (
                    al_equal(nm, "num") or
                    (
                        al_equal(nm, "number") or
                        (
                            al_equal(nm, "f64") or
                            (
                                al_equal(nm, "float") or
                                (
                                    al_equal(nm, "bool") or
                                    (
                                        al_equal(nm, "boolean") or
                                        (
                                            al_equal(nm, "str") or
                                            (
                                                al_equal(nm, "string") or
                                                (
                                                    al_equal(nm, "sym") or
                                                    (
                                                        al_equal(nm, "symbol") or
                                                        (
                                                            al_equal(nm, "slice") or
                                                            (
                                                                al_equal(nm, "f64-vec") or
                                                                (
                                                                    al_equal(nm, "i64-vec") or
                                                                    (
                                                                        al_equal(nm, "f32-vec") or
                                                                        (
                                                                            al_equal(nm, "i32-vec") or
                                                                            (
                                                                                al_equal(nm, "u8-vec") or
                                                                                (
                                                                                    al_equal(nm, "vec") or
                                                                                    (
                                                                                        al_equal(nm, "vector") or
                                                                                        (
                                                                                            al_equal(nm, "pvec") or
                                                                                            (
                                                                                                al_equal(nm, "map") or
                                                                                                (
                                                                                                    al_equal(nm, "pid") or
                                                                                                    (
                                                                                                        al_equal(nm, "any") or
                                                                                                        (
                                                                                                            al_equal(nm, "val") or
                                                                                                            (
                                                                                                                al_equal(nm, "list") or
                                                                                                                (
                                                                                                                    al_equal(nm, "pair") or
                                                                                                                    (
                                                                                                                        al_equal(nm, "tuple") or
                                                                                                                        (
                                                                                                                            al_equal(nm, "future") or
                                                                                                                            (
                                                                                                                                al_equal(nm, "fn") or
                                                                                                                                (al_equal(nm, "function") or (al_equal(nm, "values") or al_equal(nm, "struct")))
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file.
def xar_all_tparams_has_p(nm, stbl):
    return (
        (lambda atp: (al_bool((not (atp is None))) and al_bool((nm in atp))))(stbl.get("__all_tparams"))
        if (not (stbl is None))
        else None
    )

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
            hit_cm = (
                None
                if (mod_ctx is None)
                else (
                    lambda cm:
                        (None if (cm is None) else stbl.get(("__type_tparams_" + cm + "/" + hn)))
                )(mod_ctx.get("__curmod"))
            )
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
            return (
                al_bool((("__type_" + tm + "/" + mem) in stbl)) and
                al_bool((stbl.get(("__type_tparams_" + tm + "/" + mem)) is None))
            )
        else:
            hit_cm = (
                None
                if (mod_ctx is None)
                else (
                    lambda cm:
                        (
                            al_bool((not (cm is None))) and
                            (
                                al_bool((("__type_" + cm + "/" + nm) in stbl)) and
                                al_bool((stbl.get(("__type_tparams_" + cm + "/" + nm)) is None))
                            )
                        )
                )(mod_ctx.get("__curmod"))
            )
            if al_truthy(hit_cm):
                return True
            else:
                uq = (None if (mod_ctx is None) else mod_ctx.get(("__uq_" + nm)))
                if ((not (uq is None)) and
                    (("__type_" + uq + "/" + nm) in stbl) and
                    (stbl.get(("__type_tparams_" + uq + "/" + nm)) is None)):
                    return True
                else:
                    return (
                        (al_bool((nm in stbl)) or al_bool((("__type_" + nm) in stbl))) and
                        al_bool((stbl.get(("__type_tparams_" + nm)) is None))
                    )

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
            return al_or(
                xar_known_prim_type_p(nm),
                lambda: (True if ((not (tpset is None)) and (nm in tpset)) else xar_all_tparams_has_p(nm, stbl))
            )
        else:
            return al_or(
                xar_known_prim_type_p(nm),
                lambda: (
                    True
                    if ((not (tpset is None)) and (nm in tpset))
                    else al_or(xar_all_tparams_has_p(nm, stbl), lambda: xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx))
                )
            )
    elif (pairp(ty) and
        al_truthy(xar_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        (not al_eq(head(ty), True))):
        isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        n = xar_proper_list_len(args)
        if (al_truthy(isb) and al_equal(hn, "vec")):
            return (
                xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx)
                if (al_num_eq(n, 1) or (al_num_eq(n, 2) and (xar_vec_tail_len(args) >= 0)))
                else None
            )
        elif (al_truthy(isb) and al_equal(hn, "map")):
            return (xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) if al_num_eq(n, 2) else None)
        elif al_truthy(xar_prim_vec_head_p(hn)):
            return (al_bool(al_num_eq(n, 1)) and al_bool((xar_prim_vec_len(args) >= 0)))
        elif al_truthy(isb):
            return None
        elif (al_equal(hn, "vec") or al_equal(hn, "pvec")):
            return (
                xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx)
                if (al_num_eq(n, 1) or (al_num_eq(n, 2) and (xar_vec_tail_len(args) >= 0)))
                else None
            )
        elif (al_equal(hn, "list") or al_equal(hn, "?") or al_equal(hn, "future")):
            return (xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) if al_num_eq(n, 1) else None)
        elif al_truthy(xar_str_eq2(hn, "map", "pair")):
            return (xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) if al_num_eq(n, 2) else None)
        elif al_truthy(xar_str_eq2(hn, "values", "tuple")):
            return xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx)
        elif al_equal(hn, "struct"):
            return (xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) if al_num_eq(n, 1) else None)
        elif al_equal(hn, "or"):
            return (xar_is_type_expr_list_ctx_p(args, stbl, tpset, mod_ctx) if (n >= 2) else None)
        elif al_equal(hn, "pid"):
            return (xar_is_type_expr_ctx_p(head(args), stbl, tpset, mod_ctx) if al_num_eq(n, 1) else None)
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            return (
                (
                    (
                        xar_is_type_expr_ctx_p(head(tail(args)), stbl, tpset, mod_ctx)
                        if al_truthy(xar_is_type_expr_list_ctx_p(head(args), stbl, tpset, mod_ctx))
                        else None
                    )
                    if al_truthy(xar_proper_list_p(head(args)))
                    else None
                )
                if al_truthy((
                    True
                    if al_num_eq(n, 2)
                    else (xar_eff_spec_valid_p(head(tail(tail(args)))) if al_num_eq(n, 3) else None)
                ))
                else None
            )
        else:
            lowhd = string_downcase(str(head(ty)))
            tps = xar_resolve_type_tparams(lowhd, stbl, mod_ctx)
            vargs = xar_strip_eff_type_args(args, lowhd, stbl, mod_ctx)
            return (
                (
                    xar_is_type_expr_list_ctx_p(vargs, stbl, tpset, mod_ctx)
                    if al_num_eq(xar_proper_list_len(vargs), xar_proper_list_len(xar_value_tparams(tps)))
                    else None
                )
                if (not (tps is None))
                else None
            )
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

# Find the index closing the parenthesis opened at index 0, or -1 when it is never closed.
def xar_paren_close_idx(s, i, n, depth):
    if (i >= n):
        return -1
    elif al_num_eq(al_at(s, i), 40):
        return xar_paren_close_idx(s, al_wrap((i + 1)), n, al_wrap((depth + 1)))
    elif al_num_eq(al_at(s, i), 41):
        if (depth <= 1):
            return i
        else:
            return xar_paren_close_idx(s, al_wrap((i + 1)), n, al_wrap((depth - 1)))
    else:
        return xar_paren_close_idx(s, al_wrap((i + 1)), n, depth)

# True only when a rendered type string is wrapped in ONE outer parenthesis pair, so a union of two
# parenthesized function types is still parenthesized before `[]` or `| null` is appended.
def xar_paren_wrapped_p(s):
    n = al_len(s)
    return (
        al_bool((n >= 2)) and
        (
            al_bool(al_num_eq(al_at(s, 0), 40)) and
            al_bool(al_num_eq(xar_paren_close_idx(s, 0, n, 0), al_wrap((n - 1))))
        )
    )

# Splice a nested closed union's members into its parent so `(or i64 (or str bool))` renders as one
# flat set of alternatives on every target (unions are associative, and Go block comments cannot
# nest).
def xar_flatten_or_args_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(head(xs)) and
        symbolp(head(head(xs))) and
        al_truthy(xar_proper_list_p(head(xs))) and
        al_equal(string_downcase(str(head(head(xs)))), "or")):
        return xar_flatten_or_args_loop(tail(xs), xar_rev_append(xar_flatten_or_args(tail(head(xs))), acc))
    else:
        return xar_flatten_or_args_loop(tail(xs), cons(head(xs), acc))

# Flatten the member list of a closed union, recursively splicing nested `(or ...)` members.
def xar_flatten_or_args(xs):
    if al_truthy(xar_proper_list_p(xs)):
        return xar_flatten_or_args_loop(xs, None)
    else:
        return xs

# Recognize the `nil` member of a closed union, written either as the empty list or as the bare
# symbol `nil`, so `(or T nil)` can be hoisted into the nullable wrapper every target spells itself.
def xar_ty_nil_member_p(x):
    return (al_bool((x is None)) or (symbolp(x) and al_equal(string_downcase(str(x)), "nil")))

# Partition a flattened union member list into "saw a nil member" plus the surviving members.
def xar_or_split_nil_loop(xs, has, acc):
    if (not pairp(xs)):
        return (has, reverse(acc))
    elif al_truthy(xar_ty_nil_member_p(head(xs))):
        return xar_or_split_nil_loop(tail(xs), True, acc)
    else:
        return xar_or_split_nil_loop(tail(xs), has, cons(head(xs), acc))

# Recognize the nullable wrapper `(? T)` so a canonicalized union never nests two of them.
def xar_ty_opt_p(ty):
    return (
        pairp(ty) and
        (
            symbolp(head(ty)) and
            (al_bool((not (head(ty) is None))) and (al_equal(str(head(ty)), "?") and pairp(tail(ty))))
        )
    )

# Canonicalize a closed union that lists `nil` among its members into the nullable wrapper `(? T)`,
# so every target emits its own idiomatic nullable spelling instead of falling back to the dynamic
# `Any`/`unknown`/`AlienVal`/`any` type that a literal `nil` alternative would otherwise force.
def xar_canon_or_nil_ty(ty):
    if (not (pairp(ty) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        al_truthy(xar_proper_list_p(ty)))):
        return ty
    else:
        hn = string_downcase(str(head(ty)))
        if al_equal(hn, "or"):
            has_nil, mems = xar_or_split_nil_loop(xar_flatten_or_args(tail(ty)), None, None)
            if (not al_truthy(has_nil)):
                return ty
            else:
                base = (None if (mems is None) else (head(mems) if (tail(mems) is None) else cons(sym("or"), mems)))
                if (base is None):
                    return None
                else:
                    return [sym("?"), xar_canon_or_nil_ty(base)]
        elif (al_equal(hn, "?") and pairp(tail(ty))):
            inner = xar_canon_or_nil_ty(head(tail(ty)))
            if al_truthy(xar_ty_opt_p(inner)):
                return inner
            elif al_eq(inner, head(tail(ty))):
                return ty
            else:
                return [sym("?"), inner]
        else:
            return ty

# Resolve a bare, non-generic type-alias name to the type expression it was declared with, honoring
# module-qualified names, the enclosing module, and unqualified imports; nil when it names no alias.
def xar_type_alias_target(ty, env, stbl):
    if ((stbl is None) or (ty is None) or (not symbolp(ty))):
        return None
    else:
        raw = str(ty)
        n = al_len(raw)
        sl = xar_last_slash_loop(raw, 0, n, -1)
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(raw, 0, sl))
            meml = string_downcase(al_sub(raw, al_wrap((sl + 1)), n))
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            return stbl.get(("__type_target_" + tm + "/" + meml))
        else:
            low = string_downcase(raw)
            cm = (None if (env is None) else xar_env_curmod(env))
            hit_cm = (None if (cm is None) else stbl.get(("__type_target_" + cm + "/" + low)))
            if (not (hit_cm is None)):
                return hit_cm
            else:
                uq = (None if (env is None) else xar_env_unqual(env))
                tm = (None if (uq is None) else uq.get(low))
                hit_uq = (None if (tm is None) else stbl.get(("__type_target_" + tm + "/" + low)))
                if (not (hit_uq is None)):
                    return hit_uq
                else:
                    return stbl.get(("__type_target_" + low))

# Follow a chain of bare type aliases to the underlying type expression, bounded so a cyclic
# declaration can never spin, and returning the original expression when nothing resolves.
def xar_expand_ty_alias(ty, env, stbl, depth):
    if (depth <= 0):
        return ty
    else:
        tgt = xar_type_alias_target(ty, env, stbl)
        if (tgt is None):
            return ty
        else:
            return xar_expand_ty_alias(tgt, env, stbl, al_wrap((depth - 1)))

# Drop duplicate rendered union alternatives, preserving first-occurrence order, so targets that
# collapse several Alien types onto one spelling (`sym` and `str` both become `str` in Python) do
# not print that spelling twice.
def xar_dedup_strs_loop(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    elif (head(xs) in seen):
        return xar_dedup_strs_loop(tail(xs), seen, acc)
    else:
        return xar_dedup_strs_loop(tail(xs), map_put(seen, head(xs), True), cons(head(xs), acc))

# Deduplicate a list of rendered type strings in declaration order.
def xar_dedup_strs(xs):
    return xar_dedup_strs_loop(xs, {}, None)

# Remove `/* ... */` spans from a rendered type string so a nested union comment never lands inside
# an enclosing union comment (block comments nest in neither Go nor C++).
def xar_strip_blk_cmts(s):
    i = string_find(s, "/*", 0)
    if (i < 0):
        return s
    else:
        e = string_find(s, "*/", al_wrap((i + 2)))
        if (e < 0):
            return s
        else:
            return xar_strip_blk_cmts((xar_trim(al_sub(s, 0, i)) + al_sub(s, al_wrap((e + 2)), al_len(s))))

# Strip embedded block comments from every rendered union alternative in order.
def xar_strip_blk_cmts_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xar_strip_blk_cmts_list(tail(xs), cons(xar_strip_blk_cmts(head(xs)), acc))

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

# Translate an Alien type expression (primitives, typed arrays, containers, closed unions, typed
# actor handles, `values`, `fn`, user/generic types) into Python, TS, or Rust syntax.
def xar_render_type_in(ty0, lang, kw, env, stbl):
    ty = xar_canon_or_nil_ty(ty0)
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
        elif al_truthy(xar_str_eq2(nm, "i64", "fixnum")):
            return xar_lang_case(lang, "int", "bigint", "i64")
        elif al_equal(nm, "int"):
            return xar_lang_case(lang, "int", "bigint", xar_t11_int_name(stbl, "rust"))
        elif al_truthy(xar_str_eq2(nm, "num", "number")):
            return xar_lang_case(lang, "int | float", "(bigint | number)", xar_t11_num_name(stbl))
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
        elif al_equal(nm, "future"):
            return xar_lang_case(lang, "Future[Any]", "Promise<any>", "Future<Value>")
        elif al_equal(nm, "tuple"):
            return xar_lang_case(lang, "tuple[Any, ...]", "readonly unknown[]", "Vec<Val>")
        elif (env is None):
            return xar_lookup_pascal(raw_sym, stbl, kw)
        else:
            return xar_lookup_pascal_in(raw_sym, env, stbl, kw, lang)
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = xar_strip_eff_type_args(tail(ty), hn, stbl, xar_env_to_mod_ctx(env))
        stbl_sub = xar_stbl_rust_dyn(stbl, lang)
        if al_equal(hn, "?"):
            inner = (
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
                if pairp(args)
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            if al_equal(lang, "py"):
                return (inner + " | None")
            elif al_equal(lang, "js"):
                return ("(" + inner + " | null)")
            elif al_equal(lang, "ts"):
                if (al_truthy(xar_str_contains_p(inner, "=>")) and (not al_truthy(xar_paren_wrapped_p(inner)))):
                    return ("(" + inner + ") | null")
                else:
                    return (inner + " | null")
            else:
                return ("Option<" + inner + ">")
        elif al_equal(hn, "tuple"):
            ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None)
            return xar_lang_case(lang, ("tuple[()]" if (ts is None) else ("tuple[" + string_join(ts, ", ") + "]")), ("[" + string_join(ts, ", ") + "]"), ("()" if (ts is None) else (("(" + head(ts) + ",)") if (tail(ts) is None) else ("(" + string_join(ts, ", ") + ")"))))
        elif al_equal(hn, "future"):
            elem = (
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
                if pairp(args)
                else xar_lang_case(lang, "Any", "any", "Value")
            )
            return xar_lang_case(lang, ("Future[" + elem + "]"), ("Promise<" + elem + ">"), ("Future<" + elem + ">"))
        elif (al_equal(hn, "list") or al_equal(hn, "vec") or al_equal(hn, "pvec")):
            elem = (
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
                if pairp(args)
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            vlen = (-1 if al_equal(hn, "list") else xar_vec_tail_len(args))
            ts_arr = (
                ("readonly (" + elem + ")[]")
                if ((al_truthy(xar_str_contains_p(elem, "=>")) or
                        al_truthy(xar_str_contains_p(elem, " | ")) or
                        al_truthy(xar_str_contains_p(elem, "/*")) or
                        ((al_len(elem) >= 9) and al_equal(al_sub(elem, 0, 9), "readonly "))) and
                    (not al_truthy(xar_paren_wrapped_p(elem))))
                else ("readonly " + elem + "[]")
            )
            if (vlen < 0):
                return xar_lang_case(lang, ("list[" + elem + "]"), ts_arr, ("Vec<" + elem + ">"))
            elif al_equal(lang, "py"):
                return ("Annotated[list[" + elem + "], " + str(vlen) + "]")
            elif al_equal(lang, "js"):
                return ("Array<" + elem + ">")
            elif al_equal(lang, "ts"):
                return (ts_arr + xar_len_cmt(vlen))
            else:
                return ("[" + elem + "; " + str(vlen) + "]")
        elif al_truthy(xar_prim_vec_head_p(hn)):
            vlen = xar_prim_vec_len(args)
            base = xar_render_type_in(head(ty), lang, kw, env, stbl)
            if (vlen < 0):
                return base
            elif al_equal(lang, "py"):
                return ("Annotated[" + base + ", " + str(vlen) + "]")
            elif al_equal(lang, "js"):
                return base
            elif al_equal(lang, "ts"):
                return (base + xar_len_cmt(vlen))
            else:
                return ("[" + xar_prim_vec_elem(hn, lang) + "; " + str(vlen) + "]")
        elif al_equal(hn, "map"):
            kt = (
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
                if pairp(args)
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            vt = (
                xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub)
                if (pairp(args) and pairp(tail(args)))
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            return xar_lang_case(lang, ("dict[" + kt + ", " + vt + "]"), ("ReadonlyMap<" + kt + ", " + vt + ">"), ("HashMap<" + kt + ", " + vt + ">"))
        elif al_equal(hn, "pair"):
            at = (
                xar_render_type_in(head(args), lang, kw, env, stbl_sub)
                if pairp(args)
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            bt = (
                xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub)
                if (pairp(args) and pairp(tail(args)))
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            return xar_lang_case(lang, ("tuple[" + at + ", " + bt + "]"), ("[" + at + ", " + bt + "]"), ("(" + at + ", " + bt + ")"))
        elif al_equal(hn, "values"):
            ts = xar_render_type_list_in(args, lang, kw, env, stbl_sub, None)
            return xar_lang_case(lang, ("tuple[()]" if (ts is None) else (head(ts) if (tail(ts) is None) else ("tuple[" + string_join(ts, ", ") + "]"))), (head(ts) if (pairp(ts) and (tail(ts) is None)) else ("[" + string_join(ts, ", ") + "]")), ("()" if (ts is None) else (head(ts) if (tail(ts) is None) else ("(" + string_join(ts, ", ") + ")"))))
        elif al_truthy(xar_str_eq2(hn, "fn", "function")):
            ps = (
                xar_render_type_list_in(head(args), lang, kw, env, stbl_sub, None)
                if (pairp(args) and al_truthy(xar_proper_list_p(head(args))))
                else None
            )
            rt = (
                xar_render_type_in(head(tail(args)), lang, kw, env, stbl_sub)
                if (pairp(args) and pairp(tail(args)))
                else xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            )
            rs_dyn = (
                al_equal(lang, "rust") and
                (al_bool((not (stbl is None))) and al_bool(("__rust_dyn_fn" in stbl)))
            )
            return xar_lang_case(lang, ("Callable[[" + string_join(ps, ", ") + "], " + rt + "]"), ("((" + xar_ts_fn_args_loop(ps, 0, None) + ") => " + rt + ")"), (
                ("Box<dyn Fn(" + string_join(ps, ", ") + ") -> " + rt + ">")
                if al_truthy(rs_dyn)
                else ("impl Fn(" + string_join(ps, ", ") + ") -> " + rt)
            ))
        elif al_equal(hn, "struct"):
            if (pairp(args) and (tail(args) is None)):
                return xar_render_type_in(head(args), lang, kw, env, stbl)
            else:
                return xar_render_type_in(sym("any"), lang, kw, env, stbl)
        elif al_equal(hn, "or"):
            ts = xar_dedup_strs(xar_render_type_list_in(xar_flatten_or_args(args), lang, kw, env, stbl_sub, None))
            if (ts is None):
                return xar_render_type_in(sym("any"), lang, kw, env, stbl_sub)
            elif (tail(ts) is None):
                return head(ts)
            elif al_equal(lang, "py"):
                return string_join(ts, " | ")
            elif al_equal(lang, "js"):
                return ("(" + string_join(ts, " | ") + ")")
            elif al_equal(lang, "ts"):
                return string_join(ts, " | ")
            else:
                return ("AlienVal<(" + string_join(ts, ", ") + ")>")
        elif al_equal(hn, "pid"):
            if pairp(args):
                m = xar_render_type_in(head(args), lang, kw, env, stbl_sub)
                if al_equal(lang, "py"):
                    return ("Pid[" + m + "]")
                else:
                    return ("Pid<" + m + ">")
            else:
                return "Pid"
        else:
            cname = (
                xar_lookup_pascal(str(head(ty)), stbl, kw)
                if (env is None)
                else xar_lookup_pascal_in(str(head(ty)), env, stbl, kw, lang)
            )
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

# Check whether a compound type application carries a module-qualified constructor or an effect-shaped argument
# (e.g. `(ExtRouter !e)`, `(ExtRouter !io)`, `(ExtRouter ())`, `(m/ExtBox i64)`) so single-field structs using
# imported/external parameterized types are never split into two untyped fields.
def xar_ext_type_app_p(ty, evset) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                lambda hs:
                                    (True if (string_find(hs, "/", 0) >= 0) else xar_any_eff_arg_for_evset_p(tail(ty), evset))
                            )(str(head(ty)))
                            if pairp(tail(ty))
                            else None
                        )
                        if al_truthy(xar_proper_list_p(ty))
                        else None
                    )
                    if (not al_eq(head(ty), True))
                    else None
                )
                if (not (head(ty) is None))
                else None
            )
            if symbolp(head(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# True when any argument of a type application is a concrete capability, `()`, capability list, or active `!e`.
def xar_any_eff_arg_for_evset_p(args, evset) -> bool:
    if (not pairp(args)):
        return None
    elif al_truthy((
        lambda a:
            (
                True
                if (a is None)
                else al_or(
                    xar_cap_type_arg_p(a),
                    lambda: al_or(
                        xar_evset_eff_arg_p(a, "", evset),
                        lambda: (
                            (xar_all_p(a, xar_eff_sym_valid_p) if al_truthy(xar_proper_list_p(a)) else None)
                            if pairp(a)
                            else None
                        )
                    )
                )
            )
    )(head(args))):
        return True
    else:
        return xar_any_eff_arg_for_evset_p(tail(args), evset)

# Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
# Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
# typed field `(x i64)` (including imported effect-parameterized types) from a field list.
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
            if (symbolp(head(f0)) and
                pairp(tail(f0)) and
                (tail(tail(f0)) is None) and
                (al_truthy(xar_is_type_expr_ctx_p(head(tail(f0)), stbl, tpset, mod_ctx)) or
                    al_truthy(xar_ext_type_app_p(head(tail(f0)), xar_cur_evset(stbl))))):
                return r2
            else:
                return f0
        else:
            return r2

# Extract normalized struct field specs using a local type-parameter set and no module context.
def xar_struct_fields_with(form, stbl, tpset):
    return xar_struct_fields_ctx(form, stbl, tpset, None)

# Extract normalized struct field specs by deriving the type- and effect-parameter sets from the struct header.
def xar_struct_fields(form, stbl):
    _sym, _raw, tps = xar_split_type_hdr(head(tail(form)))
    tpset = xar_tparam_strs_to_set(xar_value_tparams(tps), {})
    stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tps)
    return xar_struct_fields_with(form, stbl_tp, tpset)

# Strip optional type annotations from struct/variant field specs, returning bare field name symbols.
def xar_field_names_loop(fields, acc):
    if (fields is None):
        return reverse(acc)
    else:
        fnm, _has, _ty = xar_split_typed_item(head(fields))
        return xar_field_names_loop(tail(fields), cons(fnm, acc))

# Extract raw field type expressions (`nil` for untyped or type-parameterized fields) from struct/variant specs.
def xar_field_tys_loop(fields, tpset, acc):
    if (fields is None):
        return reverse(acc)
    else:
        _fnm, has_ty, ty = xar_split_typed_item(head(fields))
        keep = (
            (
                True
                if (not symbolp(ty))
                else (
                    True
                    if (tpset is None)
                    else (lambda _isb, nm: al_bool((not (nm in tpset))))(*(xar_strip_bang(string_downcase(str(ty)))))
                )
            )
            if al_truthy(has_ty)
            else None
        )
        return xar_field_tys_loop(tail(fields), tpset, cons((ty if al_truthy(keep) else None), acc))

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

# Recognize the twelve static capability/effect names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`,
# `actors`, `jit`, `try`, `dyn`, `ffi`, `pure`).
def xar_cap_name_valid_p(low):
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
                                (
                                    al_equal(low, "jit") or
                                    (
                                        al_equal(low, "try") or
                                        (al_equal(low, "dyn") or (al_equal(low, "ffi") or al_equal(low, "pure")))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Validate a single static `!cap` capability annotation symbol.
def xar_cap_sym_valid_p(x):
    return (
        (
            lambda s:
                (
                    (
                        xar_cap_name_valid_p(string_downcase(al_sub(s, 1, al_len(s))))
                        if al_num_eq(al_at(s, 0), 33)
                        else None
                    )
                    if (al_len(s) > 1)
                    else None
                )
        )(str(x))
        if symbolp(x)
        else None
    )

# Validate a single `!`-prefixed capability or declared effect-variable symbol in a `def` header.
def xar_cap_sym_valid_ev_p(x, evset):
    return al_or(
        xar_cap_sym_valid_p(x),
        lambda: (
            al_bool((not (evset is None))) and
            (symbolp(x) and al_bool((string_downcase(str(x)) in evset)))
        )
    )

# Validate that every element of a capability list `(!io !fs ...)` is a valid static capability symbol.
def xar_cap_list_valid_p(xs) -> bool:
    return (xar_all_p(xs, xar_cap_sym_valid_p) if al_truthy(xar_proper_list_p(xs)) else None)

# Validate that every element of a capability/effect list is a static capability or declared effect variable.
def xar_cap_list_valid_ev_p(xs, evset) -> bool:
    return (
        xar_all_p(xs, (lambda x: xar_cap_sym_valid_ev_p(x, evset)))
        if al_truthy(xar_proper_list_p(xs))
        else None
    )

# Check whether a form is a valid static capability spec (`!cap` or non-empty proper list `(!cap ...)`).
def xar_cap_spec_valid_p(c0):
    return al_or(
        xar_cap_sym_valid_p(c0),
        lambda: (
            (xar_cap_list_valid_p(c0) if al_truthy(xar_proper_list_p(c0)) else None)
            if pairp(c0)
            else None
        )
    )

# Check whether a form is a valid `def` capability/effect spec under the function's declared effect-variable set.
def xar_cap_spec_valid_ev_p(c0, evset):
    return al_or(
        xar_cap_sym_valid_ev_p(c0, evset),
        lambda: (
            (xar_cap_list_valid_ev_p(c0, evset) if al_truthy(xar_proper_list_p(c0)) else None)
            if pairp(c0)
            else None
        )
    )

# Validate a single `!`-prefixed effect/capability symbol in `(fn (A ...) R eff)` type position.
def xar_eff_sym_valid_p(x):
    return (
        (lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Check whether a form is a valid 3rd-argument `(fn ...)` effect spec (`()`, `!pure`, `!cap`, `!e`, or `(!cap !e ...)`).
def xar_eff_spec_valid_p(c0):
    return (
        True
        if (c0 is None)
        else al_or(
            xar_eff_sym_valid_p(c0),
            lambda: (
                (xar_all_p(c0, xar_eff_sym_valid_p) if al_truthy(xar_proper_list_p(c0)) else None)
                if pairp(c0)
                else None
            )
        )
    )

# Return true if a capability spec denotes pure-only (`!pure` or `(!pure ...)`).
def xar_cap_spec_pure_p(c0):
    if symbolp(c0):
        return al_equal(string_downcase(str(c0)), "!pure")
    elif (pairp(c0) and al_truthy(xar_proper_list_p(c0))):
        return xar_all_p(c0, (lambda x: (symbolp(x) and al_equal(string_downcase(str(x)), "!pure"))))
    else:
        return None

# Peel an optional static capability or declared effect-variable spec from a function header when followed by a body.
def xar_split_defun_cap_ev(rest, evset):
    if (pairp(rest) and pairp(tail(rest))):
        c0 = head(rest)
        if al_truthy(xar_cap_spec_valid_ev_p(c0, evset)):
            return (True, c0, tail(rest))
        else:
            return (None, None, rest)
    else:
        return (None, None, rest)

# Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
# followed by a body.
def xar_split_defun_cap(rest):
    return xar_split_defun_cap_ev(rest, None)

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
    if (pairp(rawret) and
        al_truthy(xar_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None)):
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
    if (pairp(rest) and
        symbolp(head(rest)) and
        al_eq(head(rest), sym("->")) and
        pairp(tail(rest)) and
        pairp(tail(tail(rest)))):
        return (True, head(tail(rest)), tail(tail(rest)))
    else:
        return (None, None, ([None] if (rest is None) else rest))

# Parse a function header's optional return type, capability/effect spec (honoring declared `evset`), contract clauses, and body.
def xar_split_defun_parts_ev(rest, evset):
    has_ret, ret_ty, after_ret = xar_split_defun_body(rest)
    has_cap, cap_spec, rem = xar_split_defun_cap_ev(after_ret, evset)
    reqs, ens, decs, body = xar_split_contracts_loop(rem, None, None, None)
    return (has_ret, ret_ty, has_cap, cap_spec, reqs, ens, decs, body)

# Parse a function header's optional return type, static capability spec, contract clauses
# (`requires`/`ensures`/`decreases`), and body.
def xar_split_defun_parts_ex(rest):
    return xar_split_defun_parts_ev(rest, None)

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
    return (
        al_equal(hn, "mmap-file") or
        (
            al_equal(hn, "unix-listen") or
            (
                al_equal(hn, "unix-accept") or
                (
                    al_equal(hn, "unix-connect") or
                    (
                        al_equal(hn, "unix-read-line") or
                        (
                            al_equal(hn, "unix-write") or
                            (
                                al_equal(hn, "unix-close") or
                                (
                                    al_equal(hn, "proc-spawn") or
                                    (al_equal(hn, "proc-write") or (al_equal(hn, "proc-read-line") or al_equal(hn, "proc-wait")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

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
                    njt = (
                        al_wrap((jt + 1))
                        if (al_equal(hn, "xa-jit-call") or
                            al_equal(hn, "xa-jit-sandbox") or
                            al_equal(hn, "xa-jit-sandbox-stats") or
                            al_equal(hn, "xa-jit-sandbox-isolated"))
                        else jt
                    )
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
        is_self = (
            (
                (symbolp(ty) and al_equal(string_downcase(str(ty)), tlow)) or
                (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), tlow)))
            )
            if al_truthy(has_ty)
            else None
        )
        return xar_data_self_flags(tail(fields), tlow, cons(is_self, acc))

# Record the original spelling only for tokens that contribute to the casing map.
# local
def xar_decl_case_put(src: str, start: int, end: int, cases: dict[Any, Any]) -> dict[Any, Any]:
    tok = al_sub(src, start, end)
    return map_put(cases, string_downcase(tok), tok)

# Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
# variant names before reader case-folding.
# local
def xar_scan_decl_cases_loop(src: str, idx: int, n: int, depth: int, kind: int, inmod: bool, quoted: bool, cases: dict[Any, Any]) -> dict[Any, Any]:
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
            end = xar_cs_skip_str(src, al_wrap((p + 1)), n)
            nkind = (
                0
                if (al_num_eq(depth, d_top) and (al_num_eq(kind, 1) or al_num_eq(kind, 2) or al_num_eq(kind, 3)))
                else kind
            )
            return xar_scan_decl_cases_loop(src, end, n, depth, nkind, inmod, None, cases)
        elif (al_num_eq(cc, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            if al_num_eq(depth, 0):
                return xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, 1), n, 0, 0, None, None, cases)
            else:
                nkind = (6 if (al_num_eq(depth, d_top) and al_num_eq(kind, 4)) else (0 if (al_num_eq(depth, d_top) and (al_num_eq(kind, 1) or al_num_eq(kind, 2) or al_num_eq(kind, 3))) else kind))
                return xar_scan_decl_cases_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
        elif al_num_eq(cc, 40):
            if (al_num_eq(depth, 0) and al_truthy(quoted)):
                return xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, 1), n, 0, 0, None, None, cases)
            else:
                nkind = (1 if al_num_eq(depth, 0) else (1 if (al_num_eq(depth, 1) and al_num_eq(kind, 11)) else (7 if (al_num_eq(depth, d_top) and al_num_eq(kind, 2)) else (8 if (al_num_eq(depth, d_top) and al_num_eq(kind, 3)) else (5 if (al_num_eq(depth, d_top) and al_num_eq(kind, 4)) else (0 if (al_num_eq(depth, d_top) and (al_num_eq(kind, 1) or al_num_eq(kind, 2) or al_num_eq(kind, 3))) else (6 if (al_num_eq(depth, d_hdr) and al_num_eq(kind, 5)) else kind)))))))
                return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), nkind, inmod, None, cases)
        elif al_num_eq(cc, 41):
            if (depth <= 0):
                return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, 0, 0, None, None, cases)
            else:
                nd = al_wrap((depth - 1))
                ninmod = (None if al_num_eq(nd, 0) else inmod)
                nd_top = (2 if al_truthy(ninmod) else 1)
                nkind = (0 if al_num_eq(nd, 0) else (11 if (al_truthy(ninmod) and al_num_eq(nd, 1)) else (4 if (al_num_eq(nd, nd_top) and
                    (al_num_eq(kind, 5) or al_num_eq(kind, 6) or al_num_eq(kind, 7) or al_num_eq(kind, 9))) else kind)))
                return xar_scan_decl_cases_loop(src, al_wrap((p + 1)), n, nd, nkind, ninmod, None, cases)
        else:
            end0 = xar_atom_end(src, p, n, p)
            end = (al_wrap((p + 1)) if (end0 <= p) else end0)
            if (al_num_eq(depth, d_top) and al_num_eq(kind, 1)):
                low = string_downcase(al_sub(src, p, end))
                nk = (2 if al_equal(low, "data") else (3 if (al_equal(low, "struct") or
                    al_equal(low, "defstruct") or
                    al_equal(low, "type") or
                    al_equal(low, "trait")) else (10 if (al_num_eq(depth, 1) and al_equal(low, "module")) else 0)))
                if al_num_eq(nk, 0):
                    return xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, end, n, 1), n, (1 if al_truthy(inmod) else 0), (11 if al_truthy(inmod) else 0), inmod, None, cases)
                else:
                    return xar_scan_decl_cases_loop(src, end, n, depth, nk, inmod, None, cases)
            elif (al_num_eq(depth, 1) and al_num_eq(kind, 10)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 11, True, None, cases)
            elif (al_num_eq(depth, d_top) and al_num_eq(kind, 2)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, xar_decl_case_put(src, p, end, cases))
            elif (al_num_eq(depth, d_top) and al_num_eq(kind, 3)):
                return xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, end, n, 1), n, (1 if al_truthy(inmod) else 0), (11 if al_truthy(inmod) else 0), inmod, None, xar_decl_case_put(src, p, end, cases))
            elif (al_num_eq(depth, d_hdr) and al_num_eq(kind, 7)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 9, inmod, None, xar_decl_case_put(src, p, end, cases))
            elif (al_num_eq(depth, d_hdr) and al_num_eq(kind, 8)):
                return xar_scan_decl_cases_loop(src, xar_fast_skip_sexpr(src, end, n, 2), n, (1 if al_truthy(inmod) else 0), (11 if al_truthy(inmod) else 0), inmod, None, xar_decl_case_put(src, p, end, cases))
            elif (al_num_eq(depth, d_top) and al_num_eq(kind, 4)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 4, inmod, None, xar_decl_case_put(src, p, end, cases))
            elif (al_num_eq(depth, d_hdr) and al_num_eq(kind, 5)):
                return xar_scan_decl_cases_loop(src, end, n, depth, 6, inmod, None, xar_decl_case_put(src, p, end, cases))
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
        elif (al_num_eq(c, 61) or
            al_num_eq(c, 45) or
            al_num_eq(c, 95) or
            al_num_eq(c, 42) or
            al_num_eq(c, 126) or
            al_num_eq(c, 35)):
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
        if (al_num_eq(cc, 32) or
            al_num_eq(cc, 9) or
            al_num_eq(cc, 13) or
            al_num_eq(cc, 11) or
            al_num_eq(cc, 12)):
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
    collect_p = (
        al_bool((not al_truthy(quoted))) and
        (
            al_bool(al_num_eq(depth, 0)) or
            (al_bool(al_num_eq(depth, 1)) and al_bool(al_num_eq(mod_st, 3)))
        )
    )
    p, pend = (
    xar_doc_skip_ws(src, idx, n, at_bol, pending)
    if al_truthy(collect_p)
    else (xar_skip_ws(src, idx, n), None)
)
    if (p >= n):
        return docmap
    else:
        cc = al_at(src, p)
        if (al_num_eq(cc, 39) or al_num_eq(cc, 96) or al_num_eq(cc, 44)):
            step = (
                2
                if (al_num_eq(cc, 44) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64))
                else 1
            )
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
            if al_num_eq(depth, 0):
                return xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, 1), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
            elif (al_num_eq(depth, 1) and al_num_eq(mod_st, 3)):
                return xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 2)), n, 1), n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, docmap)
            else:
                nmod = (0 if (al_num_eq(depth, 1) and (al_num_eq(mod_st, 1) or al_num_eq(mod_st, 2))) else mod_st)
                return xar_scan_docblocks_loop(src, al_wrap((p + 2)), n, al_wrap((depth + 1)), nmod, top_idx, sub_idx, None, None, None, docmap)
        elif al_num_eq(cc, 40):
            if al_num_eq(depth, 0):
                if al_truthy(quoted):
                    return xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, 1), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
                else:
                    dm2 = xar_doc_put(docmap, ("t:" + str(top_idx)), pend)
                    return xar_scan_docblocks_loop(src, al_wrap((p + 1)), n, 1, 1, top_idx, 0, None, None, None, dm2)
            elif (al_num_eq(depth, 1) and al_num_eq(mod_st, 3)):
                dm2 = (
                    docmap
                    if al_truthy(quoted)
                    else xar_doc_put(docmap, ("m:" + str(top_idx) + ":" + str(sub_idx)), pend)
                )
                return xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, al_wrap((p + 1)), n, 1), n, 1, 3, top_idx, al_wrap((sub_idx + 1)), None, None, None, dm2)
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
                if (al_equal(low, "module") or al_equal(tok, "|module|")):
                    return xar_scan_docblocks_loop(src, end, n, 1, 2, top_idx, 0, None, None, None, docmap)
                else:
                    return xar_scan_docblocks_loop(src, xar_fast_skip_sexpr(src, end, n, 1), n, 0, 0, al_wrap((top_idx + 1)), 0, None, None, None, docmap)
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

# Record declared generic value type parameters (excluding `!e` effect vars) and their Python TypeVar names in the symbol table.
def xar_add_tparams_map(tps, stbl):
    vtps, _evs = xar_partition_tparams(tps)
    if (vtps is None):
        return stbl
    else:
        tvars, _tpm = xar_disambig_tparams(vtps, xar_kw_py(), None)
        old = stbl.get("__all_tparams")
        m0 = ({} if (old is None) else old)
        m1 = xar_tparam_strs_to_set(vtps, m0)
        oldv = stbl.get("__all_tvar_names")
        v0 = ({} if (oldv is None) else oldv)
        v1 = xar_tparam_strs_to_set(tvars, v0)
        return map_put(map_put(map_put(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", True)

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

# Collect raw variant names of a `(data ...)` declaration in source order so renderers can emit
# tag/class runtime dispatch checks across multi-impl trait forwarders.
def xar_data_var_raws(vs, acc):
    if (not pairp(vs)):
        return reverse(acc)
    else:
        v = head(vs)
        return xar_data_var_raws(tail(vs), (cons(str(v), acc) if symbolp(v) else (cons(str(head(v)), acc) if (pairp(v) and symbolp(head(v))) else acc)))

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
            st00 = map_put(map_put(map_put(map_put(stbl, key, None), ("__adt_" + key), tlow), ("__adt_self_" + key), None), ("__pascal_" + key), pbase)
            st0 = map_put(st00, (("__top_type_" if (mod_pfx is None) else "__mod_type_") + key), True)
            return xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        elif (pairp(v) and symbolp(head(v))):
            vraw = str(head(v))
            vlow = string_downcase(vraw)
            pbase = xar_pascal_base_for(vraw, cases)
            fnames = xar_field_names_loop(tail(v), None)
            tkey = (tlow if (mod_pfx is None) else (mod_pfx + "/" + tlow))
            ttps = stbl.get(("__type_tparams_" + tkey))
            ttpset = (None if (ttps is None) else xar_tparam_strs_to_set(ttps, {}))
            ftys = xar_field_tys_loop(tail(v), ttpset, None)
            sflags = xar_data_self_flags(tail(v), tlow, None)
            key = (vlow if (mod_pfx is None) else (mod_pfx + "/" + vlow))
            st00 = map_put(map_put(map_put(map_put(map_put(stbl, key, fnames), ("__ftys_" + key), ftys), ("__adt_" + key), tlow), ("__adt_self_" + key), sflags), ("__pascal_" + key), pbase)
            st0 = map_put(st00, (("__top_type_" if (mod_pfx is None) else "__mod_type_") + key), True)
            return xar_prescan_data_variants(tlow, tail(variants), st0, cases, mod_pfx)
        else:
            return xar_prescan_data_variants(tlow, tail(variants), stbl, cases, mod_pfx)

# Extract the `(impl ...)` form from a prescanned impl record vector `#(form impl-mod aliases unqual)`.
def xar_impl_rec_form(r):
    if vecp(r):
        return al_at(r, 0)
    else:
        return r

# Extract the enclosing inline module name (or `nil`) from a prescanned impl record.
def xar_impl_rec_mod(r):
    if vecp(r):
        return al_at(r, 1)
    else:
        return None

# Extract the import-alias map from a prescanned impl record.
def xar_impl_rec_al(r):
    if vecp(r):
        return al_at(r, 2)
    else:
        return {}

# Extract the unqualified-import map from a prescanned impl record.
def xar_impl_rec_uq(r):
    if vecp(r):
        return al_at(r, 3)
    else:
        return {}

# Rebuild a scope env matching the module and import scope where impl record `r` was written.
def xar_impl_rec_env(r, env):
    return [{}, {}, xar_env_kw(env), xar_impl_rec_mod(r), xar_impl_rec_al(r), xar_impl_rec_uq(r)]

# Extract alias (`__al_*`) or unqualified-import (`__uq_*`) submaps from a prescan `mod-ctx` map.
def xar_ctx_extract_pfx_loop(ks, mod_ctx, pfx: str, plen: int, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xar_ctx_extract_pfx_loop(tail(ks), mod_ctx, pfx, plen, (
            map_put(acc, al_sub(k, plen, al_len(k)), mod_ctx.get(k))
            if ((al_len(k) > plen) and al_equal(al_sub(k, 0, plen), pfx))
            else acc
        ))

# Extract the alias map (`alias -> mod`) from a prescan `mod-ctx`.
def xar_ctx_aliases(mod_ctx):
    if (mod_ctx is None):
        return {}
    else:
        return xar_ctx_extract_pfx_loop(map_keys(mod_ctx), mod_ctx, "__al_", 5, {})

# Extract the unqualified-import map (`sym -> mod`) from a prescan `mod-ctx`.
def xar_ctx_unqual(mod_ctx):
    if (mod_ctx is None):
        return {}
    else:
        return xar_ctx_extract_pfx_loop(map_keys(mod_ctx), mod_ctx, "__uq_", 5, {})

# Resolve a surface trait name (`Ord`, `m/Ord`, `o/Ord`) to its canonical key (`"ord"` or `"m/ord"`).
def xar_resolve_trait_key_raw(traw: str, curmod, aliases, unqual, stbl) -> str:
    n = al_len(traw)
    sl = xar_last_slash_loop(traw, 0, n, -1)
    if ((sl > 0) and (al_wrap((sl + 1)) < n)):
        pfx = string_downcase(al_sub(traw, 0, sl))
        mem = string_downcase(al_sub(traw, al_wrap((sl + 1)), n))
        tm = (pfx if (aliases is None) else al_map_get_or(aliases, pfx, pfx))
        return (tm + "/" + mem)
    else:
        low = string_downcase(traw)
        uq_m = (None if (unqual is None) else unqual.get(low))
        if ((not (curmod is None)) and
            (not (stbl is None)) and
            (("__trait_" + curmod + "/" + low) in stbl)):
            return (curmod + "/" + low)
        elif ((not (uq_m is None)) and (not (stbl is None)) and (("__trait_" + uq_m + "/" + low) in stbl)):
            return (uq_m + "/" + low)
        elif ((not (stbl is None)) and (("__trait_" + low) in stbl)):
            return low
        elif ((not (uq_m is None)) and (not (stbl is None)) and al_truthy(xar_inline_mod_p(uq_m, stbl))):
            return (uq_m + "/" + low)
        else:
            return low

# Resolve a surface trait name in a rendering scope `env` to its canonical trait key.
def xar_resolve_trait_key_env(traw: str, env, stbl) -> str:
    if (env is None):
        return xar_resolve_trait_key_raw(traw, None, None, None, stbl)
    else:
        return xar_resolve_trait_key_raw(traw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env), stbl)

# Resolve a surface trait name in a prescan `mod-ctx` to its canonical trait key.
def xar_resolve_trait_key_ctx(traw: str, mod_ctx, stbl) -> str:
    if (mod_ctx is None):
        return xar_resolve_trait_key_raw(traw, None, None, None, stbl)
    else:
        n = al_len(traw)
        sl = xar_last_slash_loop(traw, 0, n, -1)
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(traw, 0, sl))
            mem = string_downcase(al_sub(traw, al_wrap((sl + 1)), n))
            tm = al_map_get_or(mod_ctx, ("__al_" + pfx), pfx)
            return (tm + "/" + mem)
        else:
            low = string_downcase(traw)
            cm = mod_ctx.get("__curmod")
            uq_m = mod_ctx.get(("__uq_" + low))
            if ((not (cm is None)) and (not (stbl is None)) and (("__trait_" + cm + "/" + low) in stbl)):
                return (cm + "/" + low)
            elif ((not (uq_m is None)) and (not (stbl is None)) and (("__trait_" + uq_m + "/" + low) in stbl)):
                return (uq_m + "/" + low)
            elif ((not (stbl is None)) and (("__trait_" + low) in stbl)):
                return low
            elif ((not (uq_m is None)) and (not (stbl is None)) and al_truthy(xar_inline_mod_p(uq_m, stbl))):
                return (uq_m + "/" + low)
            else:
                return low

# Resolve a surface method call head (`cmp`, `m/cmp`, `o/cmp`) in `env` to `(values canonical-trait-key bare-method-low)`.
def xar_method_trait_in(raw: str, env, stbl):
    if (stbl is None):
        return (None, string_downcase(raw))
    else:
        n = al_len(raw)
        sl = (
            -1
            if (al_equal(raw, "/") or al_equal(raw, "fx/") or al_equal(raw, "f64/"))
            else xar_last_slash_loop(raw, 0, n, -1)
        )
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(raw, 0, sl))
            mem = string_downcase(al_sub(raw, al_wrap((sl + 1)), n))
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            return (stbl.get(("__trait_of_" + tm + "/" + mem)), mem)
        else:
            low = string_downcase(raw)
            cm = (None if (env is None) else xar_env_curmod(env))
            uq = (None if (env is None) else xar_env_unqual(env))
            tm = (None if (uq is None) else uq.get(low))
            hit_cm = (None if (cm is None) else stbl.get(("__trait_of_" + cm + "/" + low)))
            hit_uq = (None if (tm is None) else stbl.get(("__trait_of_" + tm + "/" + low)))
            if (not (hit_cm is None)):
                return (hit_cm, low)
            elif (not (hit_uq is None)):
                return (hit_uq, low)
            else:
                return (stbl.get(("__trait_of_" + low)), low)

# Record each trait method's owning canonical trait key, module def entry, and lowercased name list.
def xar_prescan_trait_methods(tkey: str, mod_pfx, ms, stbl, macc):
    if (ms is None):
        return map_put(stbl, ("__trait_methods_" + tkey), reverse(macc))
    else:
        mlow = string_downcase(str(head(head(ms))))
        mkey = (mlow if (mod_pfx is None) else (mod_pfx + "/" + mlow))
        k = ("__trait_of_" + mkey)
        s1 = (stbl if (k in stbl) else map_put(stbl, k, tkey))
        s2 = xar_mod_put_def(s1, mod_pfx, mlow)
        return xar_prescan_trait_methods(tkey, mod_pfx, tail(ms), s2, cons(mlow, macc))

# Register a Wave-T9C `trait` declaration under its canonical key (`ord` or `m/ord`), its PascalCase
# base, its method index, and its enclosing module's definition table.
def xar_prescan_trait(f, stbl, cases, mod_pfx):
    traw, _tv = xar_trait_hdr(f)
    tlow = string_downcase(traw)
    tkey = (tlow if (mod_pfx is None) else (mod_pfx + "/" + tlow))
    s0 = map_put(map_put(map_put(map_put(xar_mod_put_def(stbl, mod_pfx, tlow), ("__trait_" + tkey), f), ("__trait_pascal_" + tkey), xar_pascal_base_for(traw, cases)), "__has_traits", True), "__has_trait_decl", True)
    syn = xar_trait_synth_names(f)
    s1 = (
        s0
        if (syn is None)
        else map_put(s0, "__synth_defs", xar_rev_set_add(syn, al_map_get_or(s0, "__synth_defs", {})))
    )
    return xar_prescan_trait_methods(tkey, mod_pfx, xar_trait_methods(f), s1, None)

# Add every string of a list to a set map, the shape `__synth_defs` keeps its names in.
# local
def xar_rev_set_add(xs, m):
    if (xs is None):
        return m
    else:
        return xar_rev_set_add(tail(xs), map_put(m, head(xs), True))

# Add a list of lowercased method names into an inline module's export map `exps`.
def xar_put_exp_list(ms, exps):
    if (ms is None):
        return exps
    else:
        return xar_put_exp_list(tail(ms), map_put(exps, head(ms), True))

# Extend `__mod_exps_<mpfx>` with the methods of every exported trait declared in `mpfx`, matching
# the compiler rule that `(export Ord)` exports `Ord`'s methods with it.
def xar_prescan_expand_trait_exps_loop(ks, mpfx: str, stbl, exps):
    if (ks is None):
        return exps
    else:
        ms = stbl.get(("__trait_methods_" + mpfx + "/" + head(ks)))
        return xar_prescan_expand_trait_exps_loop(tail(ks), mpfx, stbl, (exps if (ms is None) else xar_put_exp_list(ms, exps)))

# Apply trait-method export expansion to `__mod_exps_<mpfx>` after a module body finishes Pass 1.
def xar_prescan_expand_trait_exps(stbl, mpfx: str):
    exps = stbl.get(("__mod_exps_" + mpfx))
    if (exps is None):
        return stbl
    else:
        return map_put(stbl, ("__mod_exps_" + mpfx), xar_prescan_expand_trait_exps_loop(map_keys(exps), mpfx, stbl, exps))

# Register the per-impl function names an impl expands into, so module-scope resolution and name
# mangling treat them exactly like hand-written top-level definitions.
def xar_prescan_impl_names(ds, stbl, mod_pfx):
    if (ds is None):
        return stbl
    else:
        _fs, fraw, _tps = xar_split_fn_hdr(head(tail(head(ds))))
        return xar_prescan_impl_names(tail(ds), xar_mod_put_def(stbl, mod_pfx, string_downcase(fraw)), mod_pfx)

# Append one `impl` record (carrying its source module and import context) to its canonical trait's
# implementation list, mark the synthesized default stubs it inherits, and register its expanded
# member names in `mod-pfx`.
def xar_prescan_impl_ctx(f, stbl, mod_ctx, mod_pfx):
    traw, ty = xar_impl_hdr(f)
    tkey = xar_resolve_trait_key_ctx(traw, mod_ctx, stbl)
    k = ("__impls_" + tkey)
    prev = al_map_get_or(stbl, k, None)
    rec = [f, mod_pfx, xar_ctx_aliases(mod_ctx), xar_ctx_unqual(mod_ctx)]
    s0 = map_put(map_put(stbl, k, xar_append_fast(prev, [rec])), "__has_traits", True)
    s1 = xar_mark_stub_defs(xar_impl_default_stub_lows(f), xar_impl_base_raw_in(tkey, mod_pfx, ty), s0)
    return xar_prescan_impl_names(xar_impl_renamed_members_in(f, tkey, mod_pfx), s1, mod_pfx)

# Record the expanded names of an impl's synthesized default stubs (`ord-i64-le`) under
# `__stub_def_<name>`, so annotations can leave them out.
# local
def xar_mark_stub_defs(lows, base: str, stbl):
    if (lows is None):
        return stbl
    else:
        return xar_mark_stub_defs(tail(lows), base, map_put(stbl, ("__stub_def_" + base + "-" + head(lows)), True))

# Trait declaration form registered under a canonical trait key (`"ord"` or `"m/ord"`), or `nil`.
def xar_trait_form_of(tkey, stbl):
    if (stbl is None):
        return None
    else:
        return stbl.get(("__trait_" + tkey))

# Impl records `#(form impl-mod aliases unqual)` registered for a canonical trait key, in source order.
def xar_trait_impl_recs(tkey, stbl):
    if (stbl is None):
        return None
    else:
        return al_map_get_or(stbl, ("__impls_" + tkey), None)

# Impl AST forms registered for a canonical trait key, in source order.
def xar_trait_impls(tkey, stbl):
    return xar_map_list(xar_trait_impl_recs(tkey, stbl), (lambda r: xar_impl_rec_form(r)))

# True when `(f, impl-mod)` is the last registered impl record in `recs`.
def xar_impl_is_last_rec_p(f, impl_mod, recs) -> bool:
    if (recs is None):
        return True
    elif (tail(recs) is None):
        return (
            al_equal(f, xar_impl_rec_form(head(recs))) and
            al_equal(impl_mod, xar_impl_rec_mod(head(recs)))
        )
    else:
        return xar_impl_is_last_rec_p(f, impl_mod, tail(recs))

# Accept a `struct`/`type`/`data` header that is a bare name symbol or a `(Name tparam ...)` list.
# local
def xar_core_m_type_hdr_p(hdr) -> bool:
    return (symbolp(hdr) or (pairp(hdr) and symbolp(head(hdr))))

# True when `(f, impl-mod)` is the last impl record in `recs` that belongs to module `want-mod`.
def xar_impl_is_last_in_mod_p(f, impl_mod, want_mod, recs) -> bool:
    in_mod = xar_filter(recs, (lambda r: al_equal(xar_impl_rec_mod(r), want_mod)))
    return (xar_impl_is_last_rec_p(f, impl_mod, in_mod) if (not (in_mod is None)) else None)

# True when `recs` contains at least one impl record written inside `want-mod`.
def xar_trait_has_impl_in_mod_p(want_mod, recs) -> bool:
    return al_bool((not (xar_filter(recs, (lambda r: al_equal(xar_impl_rec_mod(r), want_mod))) is None)))

# Lowercased canonical trait key declaring a method key (`"cmp"` or `"m/cmp"`), or `nil`.
def xar_method_trait(mkey, stbl):
    if (stbl is None):
        return None
    else:
        return stbl.get(("__trait_of_" + mkey))

# True when a trait `tkey` may own the monomorphic forwarder of method `mlow` in its declaring module:
# that module must not define `mlow` as an ordinary function, and no earlier trait in that module
# may declare the same method.
def xar_trait_owns_method_p(tkey: str, mlow: str, stbl) -> bool:
    tmod = xar_key_mod(tkey)
    mkey = (mlow if (tmod is None) else (tmod + "/" + mlow))
    return (
        (
            lambda owner:
                (al_bool((owner is None)) or al_equal(owner, tkey))
        )(xar_method_trait(mkey, stbl))
        if (not (("__def_name_" + mkey) in stbl))
        else None
    )

# Rendered trait name for a target identifier namespace, honoring module qualification in Py/JS
# (`M__Ord`), TS (`Ord` / `m.Ord`), and Rust (`Ord` / `crate::m::Ord` / `crate::Ord`).
def xar_trait_pascal_in(traw: str, env, stbl, kw, lang: str) -> str:
    tkey = xar_resolve_trait_key_env(traw, env, stbl)
    tmod = xar_key_mod(tkey)
    tbase = xar_key_base(tkey)
    hit = (None if (stbl is None) else stbl.get(("__trait_pascal_" + tkey)))
    pbase = xar_fix_ident_head((xar_pascal_loop(tbase, 0, al_len(tbase), True, None) if (hit is None) else hit), kw)
    cm = (None if (env is None) else xar_env_curmod(env))
    if ((tmod is None) and al_equal(lang, "rust") and (not (cm is None))):
        return ("crate::" + pbase)
    elif (tmod is None):
        return pbase
    elif al_truthy(xar_str_eq2(lang, "py", "js")):
        return xar_fix_ident_head((xar_mod_pascal_pfx(tmod, kw) + "__" + pbase), kw)
    elif al_equal(lang, "ts"):
        if al_equal(cm, tmod):
            return pbase
        else:
            return (xar_fmt_mod_path(tmod, "ts", kw) + "." + pbase)
    elif al_equal(lang, "rust"):
        if al_equal(cm, tmod):
            return pbase
        else:
            return ("crate::" + xar_fmt_mod_path(tmod, "rust", kw) + "::" + pbase)
    else:
        return pbase

# Rendered trait name without module scope (falls back to raw spelling for external traits).
def xar_trait_pascal(traw, stbl, kw) -> str:
    tlow = string_downcase(traw)
    hit = (None if (stbl is None) else stbl.get(("__trait_pascal_" + tlow)))
    return xar_fix_ident_head((xar_pascal_loop(traw, 0, al_len(traw), True, None) if (hit is None) else hit), kw)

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
                mroot = head(xar_split_dot_loop(mpfx, 0, al_len(mpfx), 0, None))
                s0 = map_put(map_put(stbl, ("__inline_mod_" + mpfx), True), ("__inline_mod_root_" + mroot), True)
                s1 = xar_prescan_type_hdrs_loop(tail(tail(f)), s0, cases, mpfx)
                s2 = xar_prescan_expand_trait_exps(s1, mpfx)
                return xar_prescan_type_hdrs_loop(rem, s2, cases, mod_pfx)
            elif (al_equal(hn, "export") and (not (mod_pfx is None))):
                return xar_prescan_type_hdrs_loop(rem, xar_prescan_mod_exps(tail(f), stbl, mod_pfx), cases, mod_pfx)
            elif al_truthy(xar_trait_form_p(f)):
                return xar_prescan_type_hdrs_loop(rem, xar_prescan_trait(f, stbl, cases, mod_pfx), cases, mod_pfx)
            elif al_truthy(xar_impl_form_p(f)):
                return xar_prescan_type_hdrs_loop(rem, map_put(stbl, "__has_traits", True), cases, mod_pfx)
            elif ((al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-")) and
                pairp(tail(f)) and
                al_truthy(xar_fn_hdr_p(head(tail(f))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                low = string_downcase(fraw)
                dkey = (low if (mod_pfx is None) else (mod_pfx + "/" + low))
                return xar_prescan_type_hdrs_loop(rem, map_put(xar_mod_put_def(stbl, mod_pfx, low), ("__def_name_" + dkey), True), cases, mod_pfx)
            elif (al_equal(hn, "type") and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                al_truthy(xar_core_m_type_hdr_p(head(tail(f))))):
                _tsym, traw, tps = xar_split_type_hdr(head(tail(f)))
                tlow = string_downcase(traw)
                tpbase = xar_pascal_base_for(traw, cases)
                key = (tlow if (mod_pfx is None) else (mod_pfx + "/" + tlow))
                st00 = map_put(map_put(map_put(stbl, ("__type_" + key), True), ("__pascal_" + key), tpbase), "__has_type_alias", True)
                st0a = map_put(st00, (("__top_type_" if (mod_pfx is None) else "__mod_type_") + key), True)
                st0 = (map_put(st0a, ("__type_target_" + key), head(tail(tail(f)))) if (tps is None) else st0a)
                st1 = (st0 if (tps is None) else map_put(st0, ("__type_tparams_" + key), tps))
                st2 = xar_mod_put_def(st1, mod_pfx, tlow)
                return xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and
                pairp(tail(f)) and
                al_truthy(xar_core_m_type_hdr_p(head(tail(f))))):
                _ssym, sname, tps = xar_split_type_hdr(head(tail(f)))
                slow = string_downcase(sname)
                pbase = xar_pascal_base_for(sname, cases)
                key = (slow if (mod_pfx is None) else (mod_pfx + "/" + slow))
                st00 = map_put(map_put(map_put(stbl, ("__type_" + key), True), ("__is_struct_" + key), True), ("__pascal_" + key), pbase)
                st0 = map_put(st00, (("__top_type_" if (mod_pfx is None) else "__mod_type_") + key), True)
                st1 = (
                    st0
                    if (tps is None)
                    else xar_add_tparams_map(tps, map_put(st0, ("__type_tparams_" + key), tps))
                )
                st2 = xar_mod_put_def(xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, slow), mod_pfx, ("make-" + slow)), mod_pfx, (slow + "-p"))
                return xar_prescan_type_hdrs_loop(rem, st2, cases, mod_pfx)
            elif (al_equal(hn, "data") and pairp(tail(f)) and al_truthy(xar_core_m_type_hdr_p(head(tail(f))))):
                _tsym, traw, tps = xar_split_type_hdr(head(tail(f)))
                tlow = string_downcase(traw)
                tpbase = xar_pascal_base_for(traw, cases)
                dtag = xar_data_pick_dtag(tail(tail(f)))
                vraws = xar_data_var_raws(tail(tail(f)), None)
                key = (tlow if (mod_pfx is None) else (mod_pfx + "/" + tlow))
                st00 = map_put(map_put(map_put(map_put(stbl, ("__type_" + key), True), ("__adt_dtag_" + key), dtag), ("__adt_vraws_" + key), vraws), ("__pascal_" + key), tpbase)
                st0 = map_put(st00, (("__top_type_" if (mod_pfx is None) else "__mod_type_") + key), True)
                st1 = (
                    st0
                    if (tps is None)
                    else xar_add_tparams_map(tps, map_put(st0, ("__type_tparams_" + key), tps))
                )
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
            elif al_truthy(xar_impl_form_p(f)):
                return xar_prescan_type_fields_loop(rem, xar_prescan_impl_ctx(f, stbl, mod_ctx, mod_pfx), mod_ctx, mod_pfx)
            elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and
                pairp(tail(f)) and
                al_truthy(xar_core_m_type_hdr_p(head(tail(f))))):
                _ssym, sname, tps = xar_split_type_hdr(head(tail(f)))
                slow = string_downcase(sname)
                tpset = xar_tparam_strs_to_set(xar_value_tparams(tps), {})
                stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tps)
                fields = xar_struct_fields_ctx(f, stbl_tp, tpset, mod_ctx)
                fnames = xar_field_names_loop(fields, None)
                ftys = xar_field_tys_loop(fields, tpset, None)
                st0 = (
                    map_put(map_put(map_put(stbl, sname, fnames), slow, fnames), ("__ftys_" + slow), ftys)
                    if (mod_pfx is None)
                    else (
                        lambda qlow:
                            (
                                lambda md0:
                                    map_put(map_put(map_put(map_put(stbl, (mod_pfx + "/" + sname), fnames), qlow, fnames), ("__ftys_" + qlow), ftys), ("__mod_defs_" + mod_pfx), xar_mod_add_struct_def_names(md0, slow, fnames))
                            )(al_map_get_or(stbl, ("__mod_defs_" + mod_pfx), {}))
                    )((mod_pfx + "/" + slow))
                )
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
                    return xar_core_m_prescan_resume(rem, mres, cases, mod_ctx, mod_pfx)
                elif al_equal(hn, "import"):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xar_mod_ctx_apply_import(mod_ctx, f, stbl), mod_pfx)
                elif al_equal(hn, "export"):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                elif al_truthy(xar_trait_form_p(f)):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                elif al_truthy(xar_impl_form_p(f)):
                    traw, _ty = xar_impl_hdr(f)
                    tkey = xar_resolve_trait_key_ctx(traw, mod_ctx, stbl)
                    mres = xar_prescan_top_loop_mod(xar_impl_renamed_members_in(f, tkey, mod_pfx), df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                    return xar_core_m_prescan_resume(rem, mres, cases, mod_ctx, mod_pfx)
                elif (al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-")):
                    tps0 = (
                        (lambda _fs, _fr, ts: ts)(*(xar_split_fn_hdr(head(tail(f)))))
                        if (pairp(tail(f)) and al_truthy(xar_fn_hdr_p(head(tail(f)))))
                        else None
                    )
                    tps, evars = xar_partition_tparams(tps0)
                    tpset = (None if (tps is None) else xar_tparam_strs_to_set(tps, {}))
                    evset = (None if (evars is None) else xar_tparam_strs_to_set(evars, {}))
                    rest = (tail(tail(tail(f))) if (pairp(tail(f)) and pairp(tail(tail(f)))) else None)
                    ppreds = (
                        xar_prescan_param_preds(head(tail(tail(f))), None)
                        if (pairp(tail(f)) and pairp(tail(tail(f))))
                        else None
                    )
                    hr, rty, hc, cs, reqs, ens, decs, body = xar_split_defun_parts_ev(rest, evset)
                    _rbase, hrp, rpred = (
    xar_split_ret_refinement_tp(rty, stbl, tpset, mod_ctx)
    if al_truthy(hr)
    else (None, None, None)
)
                    e0 = xar_push_list_rev(ppreds, xar_push_list_rev(reqs, xar_push_list_rev(ens, xar_push_list_rev(decs, xar_push_list_rev(body, None)))))
                    all_e = (cons(rpred, e0) if al_truthy(hrp) else e0)
                    is_eff = (al_bool((not al_truthy(xar_cap_spec_pure_p(cs)))) if al_truthy(hc) else None)
                    nsx, njt, nsp, npm, nio = xar_prescan_expr_loop(all_e, sx, jt, sp, pm, io)
                    return xar_prescan_top_loop_mod(rem, al_wrap((df + 1)), st, (al_wrap((ef + 1)) if al_truthy(is_eff) else ef), nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)
                elif (al_equal(hn, "type") and pairp(tail(f)) and pairp(tail(tail(f)))):
                    return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                elif (al_equal(hn, "defstruct") or al_equal(hn, "struct") or al_equal(hn, "data")):
                    if (pairp(tail(f)) and al_truthy(xar_core_m_type_hdr_p(head(tail(f))))):
                        return xar_prescan_top_loop_mod(rem, df, al_wrap((st + 1)), ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                    else:
                        return xar_prescan_top_loop_mod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, mod_ctx, mod_pfx)
                else:
                    nsx, njt, nsp, npm, nio = xar_prescan_expr_loop([f], sx, jt, sp, pm, io)
                    return xar_prescan_top_loop_mod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, mod_ctx, mod_pfx)

# Continue the top-level pre-scan over REM from the counters and symbol table a nested module or
# impl-body pre-scan returned as #(df st ef sx jt sp pm stbl io).
# local
def xar_core_m_prescan_resume(rem, mres, cases, mod_ctx, mod_pfx):
    return xar_prescan_top_loop_mod(rem, al_at(mres, 0), al_at(mres, 1), al_at(mres, 2), al_at(mres, 3), al_at(mres, 4), al_at(mres, 5), al_at(mres, 6), al_at(mres, 8), al_at(mres, 7), cases, mod_ctx, mod_pfx)

# Record every variadic `&rest` function as `__varfn_<key>` -> fixed leading parameter count, so a
# target without variadics (Rust) can pack a call's trailing arguments into the single tail argument
# its rendered parameter list declares.
def xar_prescan_varfns_loop(forms, stbl, mod_pfx):
    if (not pairp(forms)):
        return stbl
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_prescan_varfns_loop(rem, stbl, mod_pfx)
        else:
            hn = string_downcase(str(head(f)))
            flen = xar_proper_list_len(f)
            if (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                return xar_prescan_varfns_loop(rem, xar_prescan_varfns_loop(tail(tail(f)), stbl, string_downcase(str(head(tail(f))))), mod_pfx)
            elif ((flen >= 3) and
                (al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                al_truthy(xar_fn_hdr_p(head(tail(f))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                k = xar_fn_fixed_arity(head(tail(tail(f))), None, 0)
                low = string_downcase(fraw)
                key = (low if (mod_pfx is None) else (mod_pfx + "/" + low))
                return xar_prescan_varfns_loop(rem, (map_put(stbl, ("__varfn_" + key), k) if (k >= 0) else stbl), mod_pfx)
            else:
                return xar_prescan_varfns_loop(rem, stbl, mod_pfx)

# Fixed leading parameter count of a `(lambda (... &rest tail) ...)` form, or -1 when the
# expression is not a variadic lambda, so a target without variadic closures can pack its tail.
def xar_lambda_rest_k(e):
    if (pairp(e) and
        symbolp(head(e)) and
        (not (head(e) is None)) and
        al_equal(string_downcase(str(head(e))), "lambda") and
        pairp(tail(e)) and
        pairp(head(tail(e)))):
        return xar_fn_fixed_arity(head(tail(e)), None, 0)
    else:
        return -1

# Record one local binder in the `__lamvar_` table, poisoning the entry to -1 as soon as the same
# name is bound twice with different shapes so no call site is ever packed on a guess.
def xar_prescan_lamvars_put(stbl, nm, k):
    key = ("__lamvar_" + string_downcase(nm))
    prev = stbl.get(key)
    if (prev is None):
        return map_put(stbl, key, k)
    elif al_num_eq(prev, k):
        return stbl
    else:
        return map_put(stbl, key, -1)

# Record every `let`/`let*`/`bind` binder, mapping a name bound to a variadic `&rest` lambda to its
# fixed arity and poisoning every other binder of that name.
def xar_prescan_lamvars_binds(bs, stbl):
    if (not pairp(bs)):
        return stbl
    else:
        b = head(bs)
        s1 = (xar_prescan_lamvars_put(stbl, str(head(b)), xar_lambda_rest_k(head(tail(b)))) if (pairp(b) and symbolp(head(b)) and (not (head(b) is None)) and pairp(tail(b))) else (xar_prescan_lamvars_put(stbl, str(b), -1) if (symbolp(b) and (not (b is None))) else stbl))
        return xar_prescan_lamvars_binds(tail(bs), s1)

# Poison every function or lambda parameter name, since a parameter holding a closure carries no
# statically known rest arity.
def xar_prescan_lamvars_params(ps, stbl):
    if (not pairp(ps)):
        if (symbolp(ps) and (not (ps is None))):
            return xar_prescan_lamvars_put(stbl, str(ps), -1)
        else:
            return stbl
    else:
        p = head(ps)
        nm = (str(p) if (symbolp(p) and (not (p is None))) else (str(head(p)) if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))) else None))
        s1 = (stbl if (nm is None) else xar_prescan_lamvars_put(stbl, nm, -1))
        return xar_prescan_lamvars_params(tail(ps), s1)

# Push a form's children onto the pre-scan work list, skipping the improper lists the typed
# append rejects (quoted dotted pairs reach this walk as ordinary data).
def xar_prescan_lamvars_push(xs, rem):
    if al_truthy(xar_proper_list_p(xs)):
        return xar_append_fast(xs, rem)
    else:
        return rem

# Walk every form recording which local names always hold a variadic `&rest` lambda, so Rust, C++20
# and Erlang can pack the trailing arguments of a `funcall` on such a name into the single list or
# vector parameter their rendered closure signature declares.
def xar_prescan_lamvars_loop(stk, stbl):
    if (not pairp(stk)):
        return stbl
    else:
        f = head(stk)
        rem = tail(stk)
        if (not pairp(f)):
            return xar_prescan_lamvars_loop(rem, stbl)
        elif (not (symbolp(head(f)) and (not (head(f) is None)))):
            return xar_prescan_lamvars_loop(xar_prescan_lamvars_push(f, rem), stbl)
        else:
            hn = string_downcase(str(head(f)))
            if (pairp(tail(f)) and
                (al_equal(hn, "let") or
                    al_equal(hn, "let*") or
                    al_equal(hn, "par-let") or
                    al_equal(hn, "bind") or
                    al_equal(hn, "mv-let"))):
                return xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(tail(f)), rem), xar_prescan_lamvars_binds(head(tail(f)), stbl))
            elif (al_equal(hn, "lambda") and pairp(tail(f))):
                return xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(tail(f)), rem), xar_prescan_lamvars_params(head(tail(f)), stbl))
            elif (pairp(tail(f)) and
                pairp(tail(tail(f))) and
                (al_equal(hn, "def") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "defmacro"))):
                return xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(tail(tail(f))), rem), xar_prescan_lamvars_params(head(tail(tail(f))), stbl))
            elif al_truthy(xar_str_eq2(hn, "quote", "quasiquote")):
                return xar_prescan_lamvars_loop(rem, stbl)
            else:
                return xar_prescan_lamvars_loop(xar_prescan_lamvars_push(tail(f), rem), stbl)

# Fixed leading parameter count of the variadic `&rest` lambda a `funcall` targets, whether written
# inline or named by a local binding the pre-scan proved always holds one; -1 when neither applies.
def xar_lamvar_call_k(callee, stbl):
    k = xar_lambda_rest_k(callee)
    if (k >= 0):
        return k
    elif ((stbl is None) or (callee is None) or (not symbolp(callee))):
        return -1
    else:
        hit = stbl.get(("__lamvar_" + string_downcase(str(callee))))
        if (hit is None):
            return -1
        else:
            return hit

# Push every element of a form onto the length-indexed-vector scan worklist paired with its active type-param set.
def xar_sized_vec_push(f, tpset, stk):
    if (not pairp(f)):
        return stk
    else:
        return xar_sized_vec_push(tail(f), tpset, cons(cons(head(f), tpset), stk))

# Extract the enclosing declaration's value type-parameter set when a form introduces a generic header,
# so `(vec a 4)` inside `(def (f a) ...)` / `(struct (S a) ...)` / `(data (D a) ...)` / `(type (T a) ...)`
# is recognized as a length-indexed vector and emits Python's `from typing import Annotated`.
def xar_sized_vec_child_tpset(f, cur_tpset):
    if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
        hn = string_downcase(str(head(f)))
        if (al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun") or
            al_equal(hn, "defun-local")):
            if al_truthy(xar_fn_hdr_p(head(tail(f)))):
                _fs, _fr, tps = xar_split_fn_hdr(head(tail(f)))
                vtps = xar_value_tparams(tps)
                if (vtps is None):
                    return cur_tpset
                else:
                    return xar_tparam_strs_to_set(vtps, ({} if (cur_tpset is None) else cur_tpset))
            else:
                return cur_tpset
        elif (al_equal(hn, "struct") or
            al_equal(hn, "defstruct") or
            al_equal(hn, "data") or
            al_equal(hn, "type")):
            if pairp(head(tail(f))):
                _ts, _tr, tps = xar_split_type_hdr(head(tail(f)))
                vtps = xar_value_tparams(tps)
                if (vtps is None):
                    return cur_tpset
                else:
                    return xar_tparam_strs_to_set(vtps, ({} if (cur_tpset is None) else cur_tpset))
            else:
                return cur_tpset
        else:
            return cur_tpset
    else:
        return cur_tpset

# Recognize a length-indexed vector annotation (`(vec T N)`, `(pvec T N)`, `(f64-vec N)`, ...), using
# the element type (under the active generic `tpset`) to reject value forms such as `(vec 1 2)`.
def xar_sized_vec_form_p(f, stbl, tpset):
    return (
        (
            (
                (
                    (
                        (
                            lambda _isb, hn:
                                (
                                    lambda args:
                                        (al_bool((xar_prim_vec_len(args) >= 0)) if al_truthy(xar_prim_vec_head_p(hn)) else ((
                                            xar_is_type_expr_ctx_p(head(args), stbl, ({} if (tpset is None) else tpset), None)
                                            if (xar_vec_tail_len(args) >= 0)
                                            else None
                                        ) if (al_equal(hn, "vec") or al_equal(hn, "pvec")) else None))
                                )(tail(f))
                        )(*(xar_strip_bang(string_downcase(str(head(f))))))
                        if al_truthy(xar_proper_list_p(f))
                        else None
                    )
                    if (not al_eq(head(f), True))
                    else None
                )
                if (not (head(f) is None))
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Flag programs that annotate a length-indexed vector anywhere, so the Python view imports
# `Annotated` exactly when its `Annotated[list[T], N]` annotations need the name.
def xar_prescan_sized_vec_loop(stk, stbl):
    if (not pairp(stk)):
        return stbl
    else:
        it = head(stk)
        f = head(it)
        tpset = tail(it)
        rem = tail(stk)
        if (not pairp(f)):
            return xar_prescan_sized_vec_loop(rem, stbl)
        elif al_truthy(xar_sized_vec_form_p(f, stbl, tpset)):
            return map_put(stbl, "__has_sized_vec", True)
        else:
            return xar_prescan_sized_vec_loop(xar_sized_vec_push(f, xar_sized_vec_child_tpset(f, tpset), rem), stbl)

# Run the four-phase pre-scan (type headers, struct fields, variadic functions, effect/def counts)
# and return the summary stats vector.
def xar_prescan_top_loop(forms, df, st, ef, sx, jt, sp, pm, io, stbl, cases):
    s1 = xar_prescan_type_hdrs_loop(forms, stbl, cases, None)
    s1b = (s1 if ("__has_adt" in s1) else map_put(s1, "__no_adt", True))
    s2 = xar_prescan_type_fields_loop(forms, s1b, {}, None)
    s3 = xar_prescan_varfns_loop(forms, s2, None)
    s4 = xar_prescan_lamvars_loop(forms, s3)
    s5 = xar_prescan_sized_vec_loop([cons(forms, None)], s4)
    return xar_prescan_top_loop_mod(forms, df, st, ef, sx, jt, sp, pm, io, s5, cases, {}, None)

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
    int_line = (
        (cmt + "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n" + cmt + "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n")
        if (al_equal(lang, "js") or al_equal(lang, "ts"))
        else ""
    )
    py_dc = (
        "from __future__ import annotations\nfrom dataclasses import dataclass\n"
        if (al_equal(lang, "py") and (st > 0))
        else ""
    )
    py_gen = (
        (
            lambda atv:
                (
                    lambda vs:
                        (("" if (st > 0) else "from __future__ import annotations\n") + "from typing import Generic, TypeVar\n" + xar_render_py_tvar_names(vs, None))
                )((None if (atv is None) else map_keys(atv)))
        )(stbl.get("__all_tvar_names"))
        if (al_equal(lang, "py") and al_truthy(has_gen))
        else ""
    )
    py_ann = (
        (("" if ((st > 0) or al_truthy(has_gen)) else "from __future__ import annotations\n") + "from typing import Annotated\n")
        if (al_equal(lang, "py") and (not (stbl is None)) and ("__has_sized_vec" in stbl))
        else ""
    )
    py_tr = (
        ((
            ""
            if ((st > 0) or al_truthy(has_gen) or (al_len(py_ann) > 0))
            else "from __future__ import annotations\n"
        ) + "from typing import Protocol\n")
        if (al_equal(lang, "py") and (not (stbl is None)) and ("__has_trait_decl" in stbl))
        else ""
    )
    return (head_2 + eff_line + int_line + py_dc + py_gen + py_ann + py_tr)

