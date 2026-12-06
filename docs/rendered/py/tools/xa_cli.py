# [Alien pure view (python) | 666 fns, 0 structs | 246 effectful]
# effects: sys-exec=66, io=3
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Short-circuiting Result binder: (cons t val) binds val, (cons nil err) returns early.
# macro
def xac_let_ok(bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xac-let-ok"), tail(bnds), *body]]]]

# Result binder with custom error handler (err-var err-expr) on (cons nil err).
# macro
def xac_let_ok_with(err_spec, bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        evar = head(err_spec)
        ebody = head(tail(err_spec))
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xac-let-ok-with"), err_spec, tail(bnds), *body]]]]

# Tagged-error binder with custom error handler (err-var err-expr) on ('err . msg).
# macro
def xac_let_err_with(err_spec, bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        evar = head(err_spec)
        ebody = head(tail(err_spec))
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("eq"), [sym("car"), sym("res#")], [sym("quote"), sym("err")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xac-let-err-with"), err_spec, tail(bnds), *body]]]]

# Tagged-pair binder for ('err . msg) | (pair-tag . (pair . val)) | (_ . val).
# macro
def xac_let_tagged(err_spec, pair_tag, val_var, pair_var, expr, *body):
    evar = head(err_spec)
    ebody = head(tail(err_spec))
    bforms = ([None] if (body is None) else body)
    return [sym("let"), [[sym("res#"), expr]], [sym("if"), [sym("eq"), [sym("car"), sym("res#")], [sym("quote"), sym("err")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let*"), [[sym("ptag#"), pair_tag], [sym("hit#"), [sym("eq"), [sym("car"), sym("res#")], sym("ptag#")]], [val_var, [sym("if"), sym("hit#"), [sym("cdr"), [sym("cdr"), sym("res#")]], [sym("cdr"), sym("res#")]]], [pair_var, [sym("if"), sym("hit#"), [sym("cdr"), sym("res#")], None]]], *bforms]]]

# List of string tokens, paths, or lines.
type XacStrList = list[str]

# CLI options map keyed by option name.
type XacOpts = dict[str, Any]

# String set represented as a map from key to boolean presence.
type XacStrSet = dict[str, bool]

# Symbol set represented as a map from symbol to boolean presence.
type XacSymSet = dict[str, bool]

# String-to-integer map (e.g., declared type arity table).
type XacStrIntMap = dict[str, int]

# String-to-string map.
type XacStrMap = dict[str, str]

# Per-module exported type sets indexed by lowercased module name.
type XacModTypeMap = dict[str, XacStrSet]

# Duplicate-definition tracker mapping symbol name to (first-path . public-path-or-nil).
type XacDupSeenMap = dict[str, tuple[str, Any]]

# Pair of strings (e.g., (tmpdir . filepath) or (path . source)).
type XacStrPair = tuple[str, str]

# Standard (ok-flag . value-or-error) result pair.
type XacResult[A] = tuple[bool, A]

# Tagged (tag . payload) result pair (e.g., 'ok/'err/'sec/'direct/'bundled/'expanded).
type XacTagged[A] = tuple[str, A]

# Write non-empty text to stdout without duplicating a trailing newline.
# !caps: !io
def xac_write_stdout(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, -1), 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# print-err writes to fd 2 without truncating/seeking (unlike write-file on
# /dev/stderr) and appends one newline; drop a trailing newline so the text
# is emitted exactly once.
# !caps: !io
def xac_print_err_raw(s: str, n: int):
    if al_num_eq(al_at(s, -1), 10):
        return print_err(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print_err(s)

# Write text to stderr when /dev/stderr is present, falling back to stdout otherwise.
# !caps: (!io !fs)
def xac_write_stderr(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        return xac_print_err_raw(s, n)
    else:
        return xac_write_stdout(s)

# Print a formatted xa_cli error line to stderr and return exit code 1.
# !caps: (!io !fs)
def xac_err(msg: str) -> int:
    xac_write_stderr(("xa_cli: error: " + msg + "\n"))
    return 1

# Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
def xac_norm_rc(rc: int) -> int:
    if (rc < 0):
        return al_wrap((128 + al_wrap((0 - rc))))
    else:
        return rc

# Relay captured child stdout and stderr verbatim to the CLI's own streams.
# !caps: (!io !fs)
def xac_forward_io(out: str, err: str):
    xac_write_stdout(out)
    xac_write_stderr(err)
    return None

# Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
def xac_hex_nibble(v: int) -> str:
    if (v < 10):
        return bytes_byte(al_wrap((48 + v)))
    else:
        return bytes_byte(al_wrap((87 + v)))

# Escape a single special or invalid byte into its JSON string escape sequence.
def xac_json_esc_char(cc: int) -> str:
    if al_num_eq(cc, 92):
        return "\\\\"
    elif al_num_eq(cc, 34):
        return "\\\""
    elif al_num_eq(cc, 10):
        return "\\n"
    elif al_num_eq(cc, 13):
        return "\\r"
    elif al_num_eq(cc, 9):
        return "\\t"
    else:
        return ("\\u00" + xac_hex_nibble(((cc >> 4) & 15)) + xac_hex_nibble((cc & 15)))

# Check whether the byte at index i is in bounds and within the UTF-8 continuation range [lo, hi].
def xac_cont_at_p(s: str, i: int, n: int, lo: int, hi: int) -> bool:
    return (al_bool((i < n)) and (al_bool((al_at(s, i) >= lo)) and al_bool((al_at(s, i) <= hi))))

# Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
# byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
# surrogate, > U+10FFFF, truncated, lone continuation).
def xac_utf8_len(s: str, i: int, n: int) -> int:
    c = al_at(s, i)
    if ((c >= 194) and (c <= 223)):
        if al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)):
            return 2
        else:
            return 0
    elif al_num_eq(c, 224):
        if (al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 160, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 237):
        if (al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 159)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif ((c >= 225) and (c <= 239)):
        if (al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191))):
            return 3
        else:
            return 0
    elif al_num_eq(c, 240):
        if (al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 144, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif al_num_eq(c, 244):
        if (al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 143)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    elif ((c >= 241) and (c <= 243)):
        if (al_truthy(xac_cont_at_p(s, al_wrap((i + 1)), n, 128, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 2)), n, 128, 191)) and
            al_truthy(xac_cont_at_p(s, al_wrap((i + 3)), n, 128, 191))):
            return 4
        else:
            return 0
    else:
        return 0

# Valid UTF-8 passes through unchanged; every byte of an invalid sequence
# becomes \u00XX; quote, backslash and controls are escaped.
def xac_json_esc_loop(s: str, i: int, n: int, seg: int, acc: XacStrList) -> str:
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cc = al_at(s, i)
        if (cc < 128):
            if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32)):
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xac_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xac_json_esc_char(cc), acc2))
            else:
                return xac_json_esc_loop(s, al_wrap((i + 1)), n, seg, acc)
        else:
            ul = xac_utf8_len(s, i, n)
            if (ul > 0):
                return xac_json_esc_loop(s, al_wrap((i + ul)), n, seg, acc)
            else:
                acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
                return xac_json_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xac_json_esc_char(cc), acc2))

# Escape an arbitrary byte string for safe inclusion inside a JSON string literal.
def xac_json_esc(s: Any) -> str:
    if (s is None):
        return ""
    else:
        n = al_len(s)
        if al_num_eq(n, 0):
            return ""
        else:
            return xac_json_esc_loop(s, 0, n, 0, None)

# Wrap a JSON-escaped string in double quotes.
def xac_json_str(s: Any) -> str:
    return ("\"" + xac_json_esc(s) + "\"")

# Identify unsafe ASCII control bytes (NUL..US except tab/LF/CR, plus DEL) rejected in IPC/CLI inputs.
def xac_bad_ctrl_byte_p(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 127)) or
        (
            al_bool((cc < 32)) and
            al_bool((not (al_num_eq(cc, 9) or al_num_eq(cc, 10) or al_num_eq(cc, 13))))
        )
    )

# Tail-recursively scan a string for disallowed ASCII control bytes.
def xac_has_bad_ctrl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_truthy(xac_bad_ctrl_byte_p(al_at(s, i))):
        return True
    else:
        return xac_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a string contains any unsafe control byte that could corrupt IPC or generated code.
def xac_has_bad_ctrl_p(s: Any) -> bool:
    if (s is None):
        return None
    else:
        return xac_has_bad_ctrl_loop(s, 0, al_len(s))

# Identify any ASCII control byte (NUL..US including tab/LF/CR, plus DEL) forbidden in filesystem paths.
def xac_bad_path_ctrl_byte_p(cc: int) -> bool:
    return (al_bool((cc < 32)) or al_bool(al_num_eq(cc, 127)))

# Tail-recursively scan a path string for disallowed ASCII control bytes (including tab/LF/CR).
def xac_has_bad_path_ctrl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_truthy(xac_bad_path_ctrl_byte_p(al_at(s, i))):
        return True
    else:
        return xac_has_bad_path_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a filesystem path contains any ASCII control byte (NUL..US or DEL).
def xac_has_bad_path_ctrl_p(s: Any) -> bool:
    if (s is None):
        return None
    else:
        return xac_has_bad_path_ctrl_loop(s, 0, al_len(s))

# Map a special byte to its Alien string literal escape sequence, dropping raw control bytes.
def xac_lisp_esc_char(cc: int) -> str:
    if al_num_eq(cc, 92):
        return "\\\\"
    elif al_num_eq(cc, 34):
        return "\\\""
    elif al_num_eq(cc, 10):
        return "\\n"
    elif al_num_eq(cc, 13):
        return "\\r"
    elif al_num_eq(cc, 9):
        return "\\t"
    else:
        return ""

# Tail-recursively accumulate escaped chunks for an Alien string literal.
def xac_lisp_esc_loop(s: str, i: int, n: int, seg: int, acc: XacStrList) -> str:
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(reverse(acc2))
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 34) or al_num_eq(cc, 92) or (cc < 32) or al_num_eq(cc, 127)):
            acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
            rep = xac_lisp_esc_char(cc)
            acc3 = (cons(rep, acc2) if (al_len(rep) > 0) else acc2)
            return xac_lisp_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc3)
        else:
            return xac_lisp_esc_loop(s, al_wrap((i + 1)), n, seg, acc)

# Escape quotes, backslashes, and control bytes for embedding a string inside generated Alien source.
def xac_lisp_esc(s: Any) -> str:
    if (s is None):
        return ""
    else:
        n = al_len(s)
        if al_num_eq(n, 0):
            return ""
        else:
            return xac_lisp_esc_loop(s, 0, n, 0, None)

# Format a string as a double-quoted Alien string literal.
def xac_lisp_str(s: Any) -> str:
    return ("\"" + xac_lisp_esc(s) + "\"")

# Tail-recursively escape embedded single quotes for POSIX single-quoted shell strings.
def xac_sh_quote_loop(s: str, i: int, n: int, seg: int, acc: XacStrList) -> str:
    if (i >= n):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return bytes_concat(reverse(acc2))
    elif al_num_eq(al_at(s, i), 39):
        acc2 = (cons(al_sub(s, seg, i), acc) if (i > seg) else acc)
        return xac_sh_quote_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("'\\''", acc2))
    else:
        return xac_sh_quote_loop(s, al_wrap((i + 1)), n, seg, acc)

# Safely wrap a string in POSIX single quotes for shell commands and git textconv config.
def xac_sh_quote(s: Any) -> str:
    if (s is None):
        return "''"
    else:
        return ("'" + xac_sh_quote_loop(s, 0, al_len(s), 0, None) + "'")

# Test list membership by structural equality.
def xac_list_contains_p[A](xs: list[A], target: A) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), target):
        return True
    else:
        return xac_list_contains_p(tail(xs), target)

# Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
def xac_ws_byte_p(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Advance past leading ASCII whitespace to find the first non-blank index.
def xac_trim_left(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    elif al_truthy(xac_ws_byte_p(al_at(s, i))):
        return xac_trim_left(s, al_wrap((i + 1)), n)
    else:
        return i

# Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
def xac_trim_right(s: str, lo: int, hi: int) -> int:
    if (hi <= lo):
        return lo
    elif al_truthy(xac_ws_byte_p(al_at(s, al_wrap((hi - 1))))):
        return xac_trim_right(s, lo, al_wrap((hi - 1)))
    else:
        return hi

# Strip leading and trailing ASCII whitespace, returning empty string for nil.
def xac_trim(s: Any) -> str:
    if (s is None):
        return ""
    else:
        n = al_len(s)
        lo = xac_trim_left(s, 0, n)
        hi = xac_trim_right(s, lo, n)
        return al_sub(s, lo, hi)

# Check whether a string begins with the given prefix.
def xac_starts_with_p(s: Any, pfx: Any) -> bool:
    if ((s is None) or (pfx is None)):
        return None
    else:
        sn = al_len(s)
        pn = al_len(pfx)
        return (al_bool((sn >= pn)) and al_equal(al_sub(s, 0, pn), pfx))

# Compare needle bytes against haystack starting at pos.
def xac_match_at_loop(hay: str, pos: int, needle: str, j: int, nlen: int) -> bool:
    if (j >= nlen):
        return True
    elif al_num_eq(al_at(hay, al_wrap((pos + j))), al_at(needle, j)):
        return xac_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    else:
        return None

# Linearly scan haystack positions for the first occurrence of needle.
def xac_str_find_loop(hay: str, pos: int, maxpos: int, needle: str, nlen: int) -> int:
    if (pos > maxpos):
        return -1
    elif al_truthy(xac_match_at_loop(hay, pos, needle, 0, nlen)):
        return pos
    else:
        return xac_str_find_loop(hay, al_wrap((pos + 1)), maxpos, needle, nlen)

# Find the first index of needle in hay at or after start, returning -1 if absent.
def xac_str_find_from(hay: Any, needle: Any, start: int) -> int:
    if ((hay is None) or (needle is None)):
        return -1
    else:
        hlen = al_len(hay)
        nlen = al_len(needle)
        if al_num_eq(nlen, 0):
            return start
        elif ((start < 0) or (al_wrap((start + nlen)) > hlen)):
            return -1
        else:
            return xac_str_find_loop(hay, start, al_wrap((hlen - nlen)), needle, nlen)

# Return true if needle occurs anywhere in hay.
def xac_str_contains_p(hay: Any, needle: Any) -> bool:
    return al_bool((xac_str_find_from(hay, needle, 0) >= 0))

# Scan forward to the next LF or CR line break, or end of string.
def xac_find_nl(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            return i
        else:
            return xac_find_nl(s, al_wrap((i + 1)), n)

# Advance past leading whitespace and blank lines before extracting an error summary.
def xac_skip_ws_nl(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    elif al_truthy(xac_ws_byte_p(al_at(s, i))):
        return xac_skip_ws_nl(s, al_wrap((i + 1)), n)
    else:
        return i

# Extract the headline diagnostic line before any Backtrace section, stripping a leading LispError prefix.
def xac_first_err_line(s: Any) -> str:
    if (s is None):
        return ""
    else:
        n = al_len(s)
        st = xac_skip_ws_nl(s, 0, n)
        s1 = al_sub(s, st, n)
        bt = xac_str_find_from(s1, "\nBacktrace:", 0)
        s2 = (al_sub(s1, 0, bt) if (bt >= 0) else s1)
        nl = xac_find_nl(s2, 0, al_len(s2))
        line = al_sub(s2, 0, nl)
        ln = al_len(line)
        if ((ln >= 11) and al_equal(al_sub(line, 0, 11), "LispError: ")):
            return al_sub(line, 11, ln)
        else:
            return line

# Map a compiler or runtime error message to a structured JSON diagnostic error kind.
def xac_classify_err(msg: str) -> str:
    if al_truthy(xac_str_contains_p(msg, "Security error")):
        return "security_error"
    elif al_truthy(xac_str_contains_p(msg, "Module error")):
        return "module_error"
    elif (al_truthy(xac_str_contains_p(msg, "Type error")) or
        al_truthy(xac_str_contains_p(msg, "Strict type error")) or
        al_truthy(xac_str_contains_p(msg, "type error"))):
        return "type_error"
    elif al_truthy(xac_str_contains_p(msg, "Capability error")):
        return "capability_error"
    elif (al_truthy(xac_str_contains_p(msg, "Pure error")) or
        al_truthy(xac_str_contains_p(msg, "Pure mode forbids"))):
        return "pure_error"
    elif al_truthy(xac_str_contains_p(msg, "Contract violation")):
        return "contract_violation"
    elif (al_truthy(xac_str_contains_p(msg, "Non-exhaustive match")) or
        al_truthy(xac_str_contains_p(msg, "Match error"))):
        return "match_error"
    elif (al_truthy(xac_str_contains_p(msg, "parse error")) or
        al_truthy(xac_str_contains_p(msg, "Parse error"))):
        return "parse_error"
    elif (al_truthy(xac_str_contains_p(msg, "Unbound variable")) or
        al_truthy(xac_str_contains_p(msg, "Unbound function")) or
        al_truthy(xac_str_contains_p(msg, "Undefined function"))):
        return "name_error"
    else:
        return "runtime_error"

# Scan forward to the delimiter ending a function name inside an error diagnostic.
def xac_fn_end_loop(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        cc = al_at(s, i)
        if (al_num_eq(cc, 58) or
            al_num_eq(cc, 32) or
            al_num_eq(cc, 9) or
            al_num_eq(cc, 10) or
            al_num_eq(cc, 13) or
            al_num_eq(cc, 41) or
            al_num_eq(cc, 44)):
            return i
        else:
            return xac_fn_end_loop(s, al_wrap((i + 1)), n)

# Parse the failing function name following 'in ' in a compiler or runtime error headline.
def xac_extract_err_fn(msg: Any) -> str:
    if (msg is None):
        return ""
    else:
        p0 = xac_str_find_from(msg, " in ", 0)
        start = (al_wrap((p0 + 4)) if (p0 >= 0) else (3 if al_truthy(xac_starts_with_p(msg, "in ")) else -1))
        if (start < 0):
            return ""
        else:
            end = xac_fn_end_loop(msg, start, al_len(msg))
            if (end > start):
                return al_sub(msg, start, end)
            else:
                return ""

# Print a single-line JSON error envelope with stage, kind, function name, exit code, and elapsed ms.
# !caps: !io
def xac_emit_json_err_fn(stage: str, msg: str, default_fn: str, rc: int, t0: int) -> int:
    core = xac_first_err_line(msg)
    kind = ("cli_error" if al_equal(stage, "cli") else xac_classify_err(core))
    efn = xac_extract_err_fn(core)
    fn = (efn if (al_len(efn) > 0) else default_fn)
    ms = xac_format_ms((sys_time_ns() - t0))
    print(
        bytes_concat(
            [
                "{\"ok\":false,\"stage\":",
                xac_json_str(stage),
                ",\"kind\":",
                xac_json_str(kind),
                ",\"fn\":",
                xac_json_str(fn),
                ",\"error\":",
                xac_json_str(core),
                ",\"rc\":",
                str(rc),
                ",\"ms\":",
                ms,
                "}"
            ]
        )
    )
    return rc

# Emit a JSON error envelope without a default function name.
# !caps: !io
def xac_emit_json_err(stage: str, msg: str, rc: int, t0: int) -> int:
    return xac_emit_json_err_fn(stage, msg, "", rc, t0)

# Report a CLI error as structured JSON when --json is set, or as a stderr message otherwise.
# !caps: (!io !fs)
def xac_err_opts(opts: XacOpts, stage: str, msg: str, rc: int, t0: int) -> int:
    if al_truthy(opts.get("json")):
        return xac_emit_json_err(stage, msg, rc, t0)
    else:
        xac_write_stderr(("xa_cli: error: " + msg + "\n"))
        return rc

# Choose the best available failure message, preferring non-empty stderr, then stdout, then a fallback.
def xac_pick_err_msg(out: str, err: str, fallback: str) -> str:
    te = xac_trim(err)
    if (al_len(te) > 0):
        return err
    else:
        to = xac_trim(out)
        if (al_len(to) > 0):
            return out
        else:
            return fallback

# Scan newline-separated output for the first line matching a Lean diagnostic needle (`: error:`, `: warning:`, `sorryAx`).
def xac_find_line_with(s: str, pos: int, n: int, needle: str) -> Any:
    if (pos >= n):
        return None
    else:
        nl = xac_find_nl(s, pos, n)
        line = xac_trim(al_sub(s, pos, nl))
        nxt = (al_wrap((nl + 1)) if (nl < n) else n)
        if ((al_len(line) > 0) and al_truthy(xac_str_contains_p(line, needle))):
            return line
        else:
            return xac_find_line_with(s, nxt, n, needle)

# Pick the actual Lean 4 error/warning diagnostic line ahead of informational `#print axioms` stdout lines.
def xac_pick_lean_err_msg(out: str, err: str, fallback: str) -> str:
    full = (err + "\n" + out)
    return al_or(
        xac_find_line_with(full, 0, al_len(full), ": error:"),
        lambda: al_or(
            xac_find_line_with(full, 0, al_len(full), "error:"),
            lambda: al_or(
                xac_find_line_with(full, 0, al_len(full), "sorryAx"),
                lambda: al_or(
                    xac_find_line_with(full, 0, al_len(full), ": warning:"),
                    lambda: xac_pick_err_msg(out, err, fallback)
                )
            )
        )
    )

# Format a nanosecond duration as milliseconds rounded to one decimal place.
def xac_format_ms(dt_ns: int) -> str:
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
def xac_parse_uint_loop(s: str, i: int, n: int, acc) -> Any:
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xac_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        else:
            return None

# Parse a non-empty unsigned decimal integer string for numeric CLI flags and PIDs.
def xac_parse_uint(s: Any) -> Any:
    if ((s is None) or (not stringp(s))):
        return None
    else:
        n = al_len(s)
        if al_num_eq(n, 0):
            return None
        else:
            return xac_parse_uint_loop(s, 0, n, 0)

# Scan backward to find the last '/' separator in a path, or -1 if none.
def xac_last_slash(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xac_last_slash(s, al_wrap((i - 1)))

# Return the parent directory portion of a POSIX path.
def xac_dirname(path: str) -> str:
    n = al_len(path)
    idx = xac_last_slash(path, al_wrap((n - 1)))
    if (idx < 0):
        return "."
    elif al_num_eq(idx, 0):
        return "/"
    else:
        return al_sub(path, 0, idx)

# Join a directory and filename with a single slash separator.
def xac_path_join(dir: str, name: str) -> str:
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, -1), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Test whether a CLI token starts with '-', indicating an option flag.
def xac_starts_with_dash(s: str) -> bool:
    return (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 45)))

# Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so CLI file checks emit diagnostics.
# !caps: (!fs-ro !try)
def xac_try_stat(path: str) -> Any:
    r = xa_try((lambda : sys_stat(path)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
# !caps: (!fs-ro !try)
def xac_try_lstat(path: str) -> Any:
    r = xa_try((lambda : sys_lstat(path)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Check via sys-stat that a path exists and is a regular file (S_IFREG).
# !caps: (!fs-ro !try)
def xac_regular_file_p(path: str) -> bool:
    st = xac_try_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool(al_num_eq((nth(2, st) & 61440), 32768)))
    )

# Check via sys-stat that a non-directory path has at least one execute permission bit.
# !caps: (!fs-ro !try)
def xac_executable_p(path: str) -> bool:
    st = xac_try_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Return a file's byte length from sys-stat, or 0 if stat fails.
# !caps: (!fs-ro !try)
def xac_file_size(path: str) -> int:
    return al_list_head_or(xac_try_stat(path), 0)

# Check whether a path is non-empty and starts with '/'.
def xac_abs_path_p(p: Any) -> bool:
    return (
        al_bool((not (p is None))) and
        (al_bool((al_len(p) > 0)) and al_bool(al_num_eq(al_at(p, 0), 47)))
    )

# Check via a precomputed sys-stat tuple whether a path is a regular file (S_IFREG).
# local
def xac_stat_regular_p(st: Any) -> bool:
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool(al_num_eq((nth(2, st) & 61440), 32768)))
    )

# Check via a precomputed sys-stat tuple whether a path is an executable regular file (S_IFREG + x-bit).
# local
def xac_stat_regular_exec_p(st: Any) -> bool:
    return (
        (
            (
                lambda mode:
                    (al_bool(al_num_eq((mode & 61440), 32768)) and al_bool((not al_num_eq((mode & 73), 0))))
            )(nth(2, st))
            if (not al_truthy(nth(3, st)))
            else None
        )
        if (not (st is None))
        else None
    )

# Check via a single sys-stat that a path exists, is a regular file (S_IFREG), and has an execute bit.
# !caps: (!fs-ro !try)
def xac_regular_exec_p(path: str) -> bool:
    return xac_stat_regular_exec_p(xac_try_stat(path))

# Return (path . stat-tuple) for the first absolute, regular, executable path from a candidate list, or nil.
# local
# !caps: (!fs-ro !try)
def xac_probe_exec_st(paths: XacStrList) -> Any:
    if (paths is None):
        return None
    else:
        p = head(paths)
        if al_truthy(xac_abs_path_p(p)):
            st = xac_try_stat(p)
            if al_truthy(xac_stat_regular_exec_p(st)):
                return cons(p, st)
            else:
                return xac_probe_exec_st(tail(paths))
        else:
            return xac_probe_exec_st(tail(paths))

# Return the first absolute, regular, executable path from a candidate list.
# !caps: (!fs-ro !try)
def xac_probe_exec(paths: XacStrList) -> Any:
    hit = xac_probe_exec_st(paths)
    if (hit is None):
        return None
    else:
        return head(hit)

# Security: only absolute $PATH entries without "."/".." segments are searched (never `command -v`, which in bash's
# POSIX mode turns an empty or "." entry into "$PWD/./tool"), so a CWD-relative or repo-planted tool is never run.
# !caps: (!fs-ro !exec !try)
def xac_which(name: str) -> Any:
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "set -f; unset -f printf test 2>/dev/null; case \"$1\" in ''|*/*) exit 1;; esac; IFS=:; for _d in $PATH; do case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ]; then printf %s \"$_p\"; exit 0; fi; done; exit 1",
            "_",
            name
        ],
        ""
    )
    rc = nth(0, ex)
    out = xac_trim(nth(1, ex))
    if (al_num_eq(rc, 0) and al_truthy(xac_abs_path_p(out)) and al_truthy(xac_executable_p(out))):
        return out
    else:
        return None

# POSIX shell trust predicates for tool discovery (the lib/exp/sh.aln policy): same-named shell functions are unset
# and external tools run with PATH pinned; upg_ok/chk/anc_ok vet ownership and writability of every ancestor up to /,
# chk_hit vets a hit and its readlink -f target, and path_hit prints the first vetted absolute-$PATH match.
def xac_sh_trust_fns() -> str:
    return "set -f; unset -f ls id getent readlink printf test 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_ww() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; esac; return 0; }; under_home() { case \"$HOME\" in /*) ;; *) return 1;; esac; h=\"$HOME\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || true); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || true); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_ww \"$hd\" && no_ww \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_ww \"$rhd\" && no_ww \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _ifs=\"$IFS\"; IFS=:; set -f; for _d in $PATH; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )"

# Strip trailing '/' characters from a non-root path so lstat inspects the link itself.
def xac_strip_trailing_slashes_loop(p: str, hi: int) -> str:
    if ((hi > 1) and al_num_eq(al_at(p, al_wrap((hi - 1))), 47)):
        return xac_strip_trailing_slashes_loop(p, al_wrap((hi - 1)))
    else:
        return al_sub(p, 0, hi)

# Return path with any redundant trailing slashes removed while preserving root "/".
def xac_strip_trailing_slashes(p: str) -> str:
    n = al_len(p)
    if (n <= 1):
        return p
    else:
        return xac_strip_trailing_slashes_loop(p, n)

# Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK = 0120000).
# !caps: (!fs-ro !try)
def xac_lstat_symlink_p(p: str) -> bool:
    st = xac_try_lstat(p)
    return (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 40960)))

# Check via sys-lstat whether a path entry itself is a non-symlink regular file (S_IFREG = 0100000).
# !caps: (!fs-ro !try)
def xac_lstat_regular_p(p: str) -> bool:
    st = xac_try_lstat(p)
    return (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 32768)))

# Tail-recursively split a path string on '/' into non-empty path segments.
def xac_split_path_segs_loop(s: str, i: int, n: int, start: int, acc: XacStrList) -> XacStrList:
    if (i >= n):
        return reverse((cons(al_sub(s, start, i), acc) if (i > start) else acc))
    elif al_num_eq(al_at(s, i), 47):
        acc2 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
        return xac_split_path_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2)
    else:
        return xac_split_path_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Split a POSIX path into its non-empty '/' delimited segments.
def xac_split_path_segs(s: str) -> XacStrList:
    return xac_split_path_segs_loop(s, 0, al_len(s), 0, None)

# Pop the last component of a canonical absolute path, clamping at root "/".
def xac_path_parent(cur: str) -> str:
    n = al_len(cur)
    if (n <= 1):
        return "/"
    else:
        idx = xac_last_slash(cur, al_wrap((n - 1)))
        if (idx <= 0):
            return "/"
        else:
            return al_sub(cur, 0, idx)

# Walk canonical path segments via sys-lstat and sys-readlink (capped at 40 hops), matching readlink -f or -m.
# !caps: (!fs-ro !try)
def xac_realpath_loop(cur: str, segs: XacStrList, hops: int, allow_missing: bool, trail: bool) -> Any:
    if (hops > 40):
        return None
    elif (segs is None):
        if ((not al_truthy(allow_missing)) and al_truthy(trail) and (not al_equal(cur, "/"))):
            st = xac_try_lstat(cur)
            if ((not (st is None)) and (nth(3, st) is None)):
                return None
            else:
                return cur
        else:
            return cur
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xac_realpath_loop(cur, rem, hops, allow_missing, trail)
        elif al_equal(seg, ".."):
            return xac_realpath_loop(xac_path_parent(cur), rem, hops, allow_missing, trail)
        else:
            next_p = (("/" + seg) if al_equal(cur, "/") else (cur + "/" + seg))
            st = xac_try_lstat(next_p)
            if ((not (st is None)) and al_num_eq((nth(2, st) & 61440), 40960)):
                target = sys_readlink(next_p)
                if ((target is None) or al_num_eq(al_len(target), 0) or al_truthy(xac_has_bad_ctrl_p(target))):
                    return None
                else:
                    ttrail = (al_bool((al_len(target) > 1)) and al_bool(al_num_eq(al_at(target, -1), 47)))
                    tsegs = xac_split_path_segs(target)
                    ntrail = ((trail if al_truthy(trail) else ttrail) if (rem is None) else trail)
                    base = ("/" if al_truthy(xac_abs_path_p(target)) else cur)
                    return xac_realpath_loop(base, append(tsegs, rem), al_wrap((hops + 1)), allow_missing, ntrail)
            elif al_truthy(allow_missing):
                return xac_realpath_loop(next_p, rem, hops, True, trail)
            elif (rem is None):
                return xac_realpath_loop(next_p, None, hops, None, trail)
            elif ((not (st is None)) and (not (nth(3, st) is None))):
                return xac_realpath_loop(next_p, rem, hops, None, trail)
            else:
                return None

# Canonicalize path using native syscalls without forking; allow-missing selects readlink -m vs -f rules.
# !caps: (!fs-ro !try)
def xac_realpath_core(path: Any, allow_missing: bool) -> Any:
    if ((path is None) or al_num_eq(al_len(path), 0) or al_truthy(xac_has_bad_ctrl_p(path))):
        return None
    else:
        trail = (al_bool((al_len(path) > 1)) and al_bool(al_num_eq(al_at(path, -1), 47)))
        abs_p = (
            path
            if al_truthy(xac_abs_path_p(path))
            else (lambda cwd: (None if (cwd is None) else xac_path_join(cwd, path)))(xac_current_dir())
        )
        if (abs_p is None):
            return None
        else:
            return xac_realpath_loop("/", xac_split_path_segs(abs_p), 0, allow_missing, trail)

# Canonical absolute path of PATH (symlinks resolved, matching readlink -f) or nil.
# !caps: (!fs-ro !try)
def xac_realpath(path: Any) -> Any:
    return xac_realpath_core(path, None)

# Canonical absolute path of PATH allowing missing components (matching readlink -m) or nil.
# !caps: (!fs-ro !try)
def xac_realpath_missing(path: Any) -> Any:
    return xac_realpath_core(path, True)

# Directory of the running binary, read from /proc/self/exe without forking (Linux, never argv[0]/CWD); without
# /proc (macOS) an absolute argv[0], or a relative one containing '/' (`build/alien`) canonicalized against the CWD.
# !caps: (!fs-ro !try)
def xac_real_self_dir(argv0: str) -> str:
    out = sys_readlink("/proc/self/exe")
    if ((not (out is None)) and (al_len(out) > 1) and al_truthy(xac_abs_path_p(out))):
        return xac_dirname(out)
    elif al_truthy(xac_abs_path_p(argv0)):
        return xac_dirname(argv0)
    elif ((al_len(argv0) > 0) and (string_find(argv0, "/", 0) >= 0)):
        rp = xac_realpath(argv0)
        if (stringp(rp) and al_truthy(xac_abs_path_p(rp))):
            return xac_dirname(rp)
        else:
            return ""
    else:
        return ""

# Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
# every macOS install ships is a regular file, so every Linux code path stays unchanged.
# !caps: (!fs-ro !try)
def xac_host_is_macos_p() -> bool:
    return (
        xac_regular_file_p("/System/Library/CoreServices/SystemVersion.plist")
        if (xac_try_lstat("/proc/self") is None)
        else None
    )

# Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
# on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
# !caps: (!fs-ro !try)
def xac_apple_os_symlink_target(p: str) -> Any:
    if ((al_equal(p, "/tmp") or al_equal(p, "/var")) and al_truthy(xac_host_is_macos_p())):
        r = xa_try((lambda : sys_readlink(p)))
        tg = (al_at(r, 1) if al_eq(al_at(r, 0), sym("ok")) else None)
        phys = ("/private" + p)
        if (stringp(tg) and
            (al_equal(tg, ("private" + p)) or al_equal(tg, phys)) and
            (not al_truthy(xac_lstat_symlink_p("/private"))) and
            (not al_truthy(xac_lstat_symlink_p(phys))) and
            al_truthy(xac_dir_p(phys))):
            return phys
        else:
            return None
    else:
        return None

# POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
# runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
# clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
# mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
def xac_sh_portable_fns() -> str:
    return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "

# Join a candidate binary name onto dir only when dir is an absolute path.
def xac_abs_join(dir: str, name: str) -> str:
    if al_truthy(xac_abs_path_p(dir)):
        return xac_path_join(dir, name)
    else:
        return ""

# Tail-recursively join candidate tool binary names onto an absolute directory path.
def xac_join_all_loop(dir: str, names: XacStrList, acc: XacStrList) -> XacStrList:
    if (names is None):
        return reverse(acc)
    else:
        return xac_join_all_loop(dir, tail(names), cons(xac_abs_join(dir, head(names)), acc))

# NOTE: the "self-dir" parameter threaded through the CLI is really argv[0]; the
# real directory of the running binary is computed lazily via /proc/$PPID/exe.
# Map candidate tool binary names onto an absolute directory path for sibling probing.
def xac_join_all(dir: str, names: XacStrList) -> XacStrList:
    return xac_join_all_loop(dir, names, None)

# The real executable (kernel view, symlinks resolved) is always consulted first;
# argv0 is only a fallback when /proc is unavailable.  Never trust a dir next to a symlink.
# Returns (path . stat-tuple-or-nil), or nil if no tool is found.
# local
# !caps: (!fs-ro !exec !try)
def xac_find_tool_st(argv0: str, names: XacStrList) -> Any:
    d = xac_real_self_dir(argv0)
    hit = xac_probe_exec_st(xac_join_all(d, names))
    if (not (hit is None)):
        return hit
    else:
        w = xac_which_first(names)
        if (w is None):
            return None
        else:
            return cons(w, None)

# Resolve a sibling tool next to the running binary or via trusted PATH lookup.
# !caps: (!fs-ro !exec !try)
def xac_find_tool(argv0: str, names: XacStrList) -> Any:
    hit = xac_find_tool_st(argv0, names)
    if (hit is None):
        return None
    else:
        return head(hit)

# Resolve the first candidate tool name available via trusted absolute PATH lookup.
# !caps: (!fs-ro !exec !try)
def xac_which_first(names: XacStrList) -> Any:
    if (names is None):
        return None
    else:
        hit = xac_which(head(names))
        if (not (hit is None)):
            return hit
        else:
            return xac_which_first(tail(names))

# Read $TMPDIR without forking via /proc/self/environ, defaulting to /tmp when unset or empty.
# local
# !caps: (!fs-ro !exec !try)
def xac_tmp_base() -> str:
    td = xac_getenv("TMPDIR")
    if (stringp(td) and (al_len(td) > 0)):
        return td
    else:
        return "/tmp"

# Create a mode-0700 private temporary directory under $TMPDIR or /tmp using a single mktemp exec when possible.
# !caps: (!fs-ro !exec !try)
def xac_mktemp_dir(pfx: str) -> XacResult[str]:
    template = xac_path_join(xac_tmp_base(), (pfx + ".XXXXXX"))
    ex = sys_exec(["mktemp", "-d", "--", template], "")
    rc = nth(0, ex)
    out = xac_trim(nth(1, ex))
    if (al_num_eq(rc, 0) and (al_len(out) > 0)):
        st = xac_try_lstat(out)
        if ((not (st is None)) and al_num_eq((nth(2, st) & 4095), 448)):
            return cons(True, out)
        else:
            ch0 = sys_exec(["chmod", "--", "00700", out], "")
            ch = (ch0 if al_num_eq(nth(0, ch0), 0) else sys_exec(["chmod", "--", "0700", out], ""))
            if al_num_eq(nth(0, ch), 0):
                return cons(True, out)
            else:
                xac_rm_temp_dir(out)
                return cons(None, "failed to create private temporary directory")
    else:
        return cons(None, "failed to create private temporary directory")

# Recursively delete a temporary directory created by the CLI.
# !caps: !exec
def xac_rm_temp_dir(dir: Any):
    if ((not (dir is None)) and (al_len(dir) > 0)):
        _ = sys_exec(["/bin/rm", "-rf", "--", dir], "")
        return None
    else:
        return None

# Return true when every byte of s is an ASCII hex digit or '-'.
# local
def xac_uuid_chars_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if (((c >= 48) and (c <= 57)) or
            ((c >= 97) and (c <= 102)) or
            ((c >= 65) and (c <= 70)) or
            al_num_eq(c, 45)):
            return xac_uuid_chars_p(s, al_wrap((i + 1)), n)
        else:
            return None

# Read a 36-byte kernel CSPRNG UUID from /proc/sys/kernel/random/uuid without forking, or nil if unavailable.
# local
# !caps: (!fs-ro !try)
def xac_read_proc_uuid() -> Any:
    r = xa_try((lambda : read_file("/proc/sys/kernel/random/uuid")))
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        s = xac_trim(al_at(r, 1))
        n = al_len(s)
        if ((n >= 36) and (n <= 64) and al_truthy(xac_uuid_chars_p(s, 0, n))):
            return s
        else:
            return None

# Read the effective UID from procfs, or return nil if it cannot be established without a fork.
# local
# !caps: (!fs-ro !try)
def xac_proc_euid() -> Any:
    r = xa_try((lambda : read_file("/proc/self/status")))
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        txt = al_at(r, 1)
        n = al_len(txt)
        pos = string_find(txt, "\nUid:\t", 0)
        if (pos < 0):
            return None
        else:
            p0 = al_wrap((pos + 6))
            t1 = bytes_find_byte(txt, p0, 9)
            if ((t1 < 0) or (al_wrap((t1 + 1)) >= n)):
                return None
            else:
                p1 = al_wrap((t1 + 1))
                t2 = bytes_find_byte(txt, p1, 9)
                euid = (al_sub(txt, p1, t2) if (t2 > p1) else "")
                if ((al_len(euid) > 0) and al_truthy(xac_all_digits_p(euid))):
                    return euid
                else:
                    return None

# Restrict the pre-created staging-file path to callers proven not to be root.
# local
# !caps: (!fs-ro !try)
def xac_proc_euid_nonzero_p() -> bool:
    euid = xac_proc_euid()
    return (al_bool((not al_equal(euid, "0"))) if al_truthy(euid) else None)

# Check whether Linux kernel fs.protected_symlinks is enabled ("1") via /proc without forking.
# local
# !caps: (!fs-ro !try)
def xac_protected_symlinks_p() -> bool:
    r = xa_try((lambda : read_file("/proc/sys/fs/protected_symlinks")))
    return (al_eq(al_at(r, 0), sym("ok")) and al_equal(xac_trim(al_at(r, 1)), "1"))

# Verify dir is safe for a pre-created mode-0600 CSPRNG staging file without a staging subdirectory:
# standard root-owned sticky temp dirs (/tmp, /var/tmp, /dev/shm) verified via lstat (non-symlink + sticky bit)
# under a non-root EUID with kernel protected_symlinks enabled, or a non-group/world-writable dir under a non-root EUID.
# local
# !caps: (!fs-ro !try)
def xac_staging_dir_safe_for_file_p(dir: str) -> bool:
    if (al_equal(dir, "/tmp") or al_equal(dir, "/var/tmp") or al_equal(dir, "/dev/shm")):
        st = xac_try_lstat(dir)
        return (
            (
                (
                    lambda mode:
                        (
                            (
                                (xac_protected_symlinks_p() if al_truthy(xac_proc_euid_nonzero_p()) else None)
                                if (not al_num_eq((mode & 512), 0))
                                else None
                            )
                            if al_num_eq((mode & 61440), 16384)
                            else None
                        )
                )(nth(2, st))
                if (not (nth(3, st) is None))
                else None
            )
            if (not (st is None))
            else None
        )
    else:
        st = xac_try_stat(dir)
        return (
            (
                (
                    lambda mode:
                        (
                            (xac_proc_euid_nonzero_p() if al_num_eq((mode & 18), 0) else None)
                            if al_num_eq((mode & 61440), 16384)
                            else None
                        )
                )(nth(2, st))
                if (not (nth(3, st) is None))
                else None
            )
            if (not (st is None))
            else None
        )

# Write a private mode-0600 staging file with a kernel CSPRNG name, or return nil for directory staging.
# local
# !caps: (!fs !try)
def xac_alloc_staging_file(dir: str, body: str) -> Any:
    if (al_num_eq(al_len(dir), 0) or (not al_truthy(xac_staging_dir_safe_for_file_p(dir)))):
        return None
    else:
        uuid = xac_read_proc_uuid()
        if (uuid is None):
            return None
        else:
            path = xac_path_join(dir, (".alien-build." + uuid))
            if (not (xac_try_lstat(path) is None)):
                return None
            else:
                w = xa_try((lambda : bytes_write_file(body, path, 384)))
                if (not al_eq(al_at(w, 0), sym("ok"))):
                    st_fail = xac_try_lstat(path)
                    if ((not (st_fail is None)) and
                        (nth(3, st_fail) is None) and
                        al_num_eq((nth(2, st_fail) & 61440), 32768)):
                        _ = xa_try((lambda : sys_unlink(path)))
                        return None
                    else:
                        return None
                else:
                    st = xac_try_lstat(path)
                    if ((not (st is None)) and
                        (nth(3, st) is None) and
                        al_num_eq((nth(2, st) & 61440), 32768) and
                        al_num_eq(nth(0, st), al_len(body)) and
                        al_num_eq((nth(2, st) & 511), 384)):
                        return cons(sym("file"), path)
                    else:
                        if ((not (st is None)) and (nth(3, st) is None) and al_num_eq((nth(2, st) & 61440), 32768)):
                            _ = xa_try((lambda : sys_unlink(path)))
                            None
                        return None

# An explicit tool path without a slash is taken relative to the CWD ("./name"): the
# runtime never execs a bare name from the CWD, so make the intent explicit.
def xac_explicit_path(p: Any) -> Any:
    if ((p is None) or al_num_eq(al_len(p), 0) or (xac_last_slash(p, al_wrap((al_len(p) - 1))) >= 0)):
        return p
    else:
        return ("./" + p)

# Verify via kernel eaccess (test -x) that the current user can execute path, respecting noexec mounts and POSIX ACLs.
# !caps: (!fs-ro !exec !try)
def xac_exec_ok_p(path: str) -> bool:
    st = xac_try_stat(path)
    if ((st is None) or
        al_truthy(nth(3, st)) or
        (not al_num_eq((nth(2, st) & 61440), 32768)) or
        al_num_eq((nth(2, st) & 73), 0)):
        return None
    else:
        rc = nth(0, sys_exec(["test", "-x", path], ""))
        if al_num_eq(rc, 127):
            return al_bool(al_num_eq(nth(0, sys_exec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")), 0))
        else:
            return al_bool(al_num_eq(rc, 0))

# Resolve a helper tool binary from an explicit CLI override, sibling executable dir, or trusted PATH.
# !caps: (!fs-ro !exec !try)
def xac_resolve_tool(opts: XacOpts, key: str, self_dir: str, names: XacStrList, label: str, flag: str) -> XacResult[str]:
    explicit = xac_explicit_path(opts.get(key))
    if (not (explicit is None)):
        if al_num_eq(al_len(explicit), 0):
            return cons(None, (label + " binary path cannot be empty"))
        elif (not al_truthy(xac_regular_file_p(explicit))):
            return cons(None, (label + " binary not found: " + explicit))
        elif (not (al_truthy(xac_executable_p(explicit)) and al_truthy(xac_exec_ok_p(explicit)))):
            return cons(None, (label + " binary is not executable: " + explicit))
        else:
            return cons(True, explicit)
    else:
        hit = xac_find_tool(self_dir, names)
        if (not (hit is None)):
            return cons(True, hit)
        else:
            return cons(None, ("no native " + head(names) + " found (pass " + flag + " <path> or run 'make all')"))

# Resolve the native Alien compiler binary along with its cached stat tuple (when probed), avoiding redundant stats.
# local
# !caps: (!fs-ro !exec !try)
def xac_resolve_compiler_st(opts: XacOpts, self_dir: str) -> XacResult[Any]:
    explicit = xac_explicit_path(opts.get("compiler"))
    if (not (explicit is None)):
        if al_num_eq(al_len(explicit), 0):
            return cons(None, "compiler binary path cannot be empty")
        else:
            st = xac_try_stat(explicit)
            if (not al_truthy(xac_stat_regular_p(st))):
                return cons(None, ("compiler binary not found: " + explicit))
            elif (not (al_truthy(xac_stat_regular_exec_p(st)) and al_truthy(xac_exec_ok_p(explicit)))):
                return cons(None, ("compiler binary is not executable: " + explicit))
            else:
                return cons(True, cons(explicit, st))
    else:
        hit = xac_find_tool_st(self_dir, ["alien-compiler", "xa_stage2"])
        if (not (hit is None)):
            return cons(True, hit)
        else:
            return cons(None, "no native compiler found (pass --compiler <path> or run 'make all')")

# Resolve the native Alien compiler binary (alien-compiler or xa_stage2) from --compiler, sibling dir, or PATH.
# !caps: (!fs-ro !exec !try)
def xac_resolve_compiler(opts: XacOpts, self_dir: str) -> XacResult[str]:
    r = xac_resolve_compiler_st(opts, self_dir)
    if al_truthy(head(r)):
        return cons(True, head(tail(r)))
    else:
        return r

# Resolve the native incremental XAO linker binary (alien-link or xa_xao_linker).
# !caps: (!fs-ro !exec !try)
def xac_resolve_xao_linker(opts: XacOpts, self_dir: str) -> XacResult[str]:
    return xac_resolve_tool(opts, "xao-linker", self_dir, ["alien-link", "xa_xao_linker"], "xao linker", "--xao-linker")

# Resolve the native E-Graph optimizer binary (alien-opt).
# !caps: (!fs-ro !exec !try)
def xac_resolve_opt_bin(opts: XacOpts, self_dir: str) -> XacResult[str]:
    return xac_resolve_tool(opts, "opt-bin", self_dir, ["alien-opt"], "optimizer", "--opt-bin")

# Resolve the native Lean 4 extractor binary (alien-lean).
# !caps: (!fs-ro !exec !try)
def xac_resolve_lean_bin(opts: XacOpts, self_dir: str) -> XacResult[str]:
    return xac_resolve_tool(opts, "lean-bin", self_dir, ["alien-lean"], "lean extractor", "--lean-bin")

# Resolve the native zero-dependency certifying verifier binary (alien-verify).
# !caps: (!fs-ro !exec !try)
def xac_resolve_verify_bin(opts: XacOpts, self_dir: str) -> XacResult[str]:
    return xac_resolve_tool(opts, "verify-bin", self_dir, ["alien-verify"], "native verifier", "--verify-bin")

# Resolve the native Alien source renderer binary (alien-render).
# !caps: (!fs-ro !exec !try)
def xac_resolve_render_bin(opts: XacOpts, self_dir: str) -> XacResult[str]:
    return xac_resolve_tool(opts, "render-bin", self_dir, ["alien-render"], "render", "--render-bin")

# Resolve the native Alien formatter binary (alien-fmt).
# !caps: (!fs-ro !exec !try)
def xac_resolve_fmt_bin(opts: XacOpts, self_dir: str) -> XacResult[str]:
    return xac_resolve_tool(opts, "fmt-bin", self_dir, ["alien-fmt"], "formatter", "--fmt-bin")

# Reverse-append a reversed prefix list onto a tail list in O(n) tail-recursive steps.
def xac_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xac_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Unlink a path only if it exists as a regular file.
# !caps: (!fs !try)
def xac_safe_unlink(path: Any):
    if ((not (path is None)) and al_truthy(xac_regular_file_p(path))):
        return sys_unlink(path)
    else:
        return None

# Print complete CLI usage, mode flags, backend options, and execution flags.
# !caps: !io
def xac_print_help() -> int:
    print(" .-- --.   Alien -- Agent Language: Immutable, Effect-safe, Native")
    print("(  \\ /  )  Pure-by-Default Native x86-64 / AArch64 / ELF64 Compiler CLI")
    print(" \\     /")
    print("  `- -'")
    print("")
    print("Usage: alien [options]")
    print("")
    print("Modes:")
    print(("  --assemble [dir]          Assemble " + str(al_len(xac_compiler_modules())) + " compiler .aln modules -> <dir>/xa_compiler_all.aln"))
    print("  --file <path>             Input .aln source file to compile or extract")
    print("  --aln-manifest <path>     Manifest file listing .aln sources to compile")
    print("  --jit-aln <path>          Run in-process W^X JIT directly via native compiler")
    print("  --no-macro-cache          Bypass the private macro expansion cache")
    print("  --sandbox                 Run --jit-aln in Tier 1 hardened in-process sandbox")
    print("  --safe-jit                Run --jit-aln in Tier 2 OS-isolated seccomp-bpf sandbox (--caps none)")
    print("  --compile-daemon          Invoke native compiler --compile-daemon")
    print("  --daemon-input <file>     Batch stdin file for --compile-daemon")
    print("  --daemon-start            Start persistent background compile daemon in --daemon-dir")
    print("  --daemon-stop             Stop persistent background compile daemon")
    print("  --daemon-status           Report persistent compile daemon status")
    print("  --daemon-dir <dir>        Daemon socket/PID directory (default: private per-user 0700 dir)")
    print("  --eval-fast <code-str>    Evaluate Lisp snippet in warm daemon sandbox (with --run <fn>)")
    print("  --reader-self-test        Check the source readers against the compiler reader (tests/reader_corpus.aln)")
    print("  --verify                  Verify pure compilation + Lean 4 extraction + Lean 4 kernel")
    print("  --verify-native           Verify pure compilation + zero-dep native certifying verifier (alien-verify)")
    print("  --native                  Use native verifier backend with --verify (alias for --verify-native)")
    print("  --lean                    Extract pure Alien --file to Lean 4 via alien-lean")
    print("  --render <py|js|ts|rust|go|erl|cpp|compact>")
    print("                            Render Alien --file to human-readable or compact Alien syntax via alien-render")
    print("  --fmt                     Format/flatten Alien --file (let->let*, ->>, cond, and/or) via alien-fmt")
    print("  --fmt-in-place, -i        Format --file in place (implies --fmt; requires regular file)")
    print("  --fmt-check               Check if --file needs formatting (implies --fmt; exits non-zero on diff)")
    print("  --expand-macros           Expand pure defmacro forms in --file via native sandbox (stdout or --out <path>)")
    print("  --macroexpand             Alias for --expand-macros")
    print("  --emit-air                Emit verified AIR-H IR for --file (stdout or --out <path>)")
    print("  --emit-air-l              Emit verified AIR-L IR for --file (stdout or --out <path>)")
    print("  --setup-git-diff <py|js|ts|rust|go|erl>")
    print("                            Configure git diff.alien.textconv + .gitattributes for Alien files")
    print("")
    print("Target & Output:")
    print("  --acr                     Opt-in ACR M:N preemptive green-actor runtime (zero stock overhead)")
    print("  --runtime <stock|acr>     Actor runtime: stock (default) or acr (alias for --acr)")
    print("  --acr-coop                Cooperative ACR mode without preemption checkpoints (with --acr)")
    print("  --acr-rt-qos              Opt-in soft-real-time QoS build: stamps lib/acr_qos.aln enabled (with --acr)")
    print("  --acr-workers <N>         ACR worker thread count 1..64 (sets ALIEN_ACR_WORKERS=<N>)")
    print("  --no-actor-fastpath       Disable automatic stock delegation for actor-free programs under --acr")
    print("  --target <triple>         Target OS/arch (default: x86-64-linux; aarch64-apple-darwin on a macOS arm64 host)")
    print("  --a64-lse                 Enable ARMv8.1-A LSE atomics on Linux/Android AArch64 (auto-ON on Apple Silicon)")
    print("                            Supported: x86-64-linux (x86_64-linux, x86-64), aarch64-linux (arm64-linux, aarch64),")
    print("                            aarch64-apple-darwin (arm64-apple-darwin, arm64-macos),")
    print("                            aarch64-apple-ios (arm64-ios), aarch64-apple-ios-sim (arm64-ios-sim),")
    print("                            aarch64-linux-android (arm64-android, android-arm64),")
    print("                            x86-64-linux-android (x86_64-linux-android, android-x64),")
    print("                            x86-64-pc-windows-msvc (x86_64-pc-windows-msvc, x86-64-windows, win64),")
    print("                            wasm32-unknown-unknown (wasm32, wasm32-web), wasm32-wasi (wasm32-wasip1)")
    print("  --bin, --out-elf <path>   Output ELF64 path (x86-64-linux/aarch64-linux; a clang-linked Mach-O on a macOS host;")
    print("                            default: temp file cleaned up after run)")
    print("  --out-obj <path>          Emit a relocatable object: ELF64 .o (Linux/Android), Mach-O .o (Apple),")
    print("                            COFF .obj (Windows) or a .wasm module (wasm32); zero external tools")
    print("  --lib                     Library mode (valid with --out-obj/--link-*; required on iOS targets, implied there)")
    print("  --lib-prefix <ident>      ASCII C identifier prefix for the 5 library lifecycle exports")
    print("  --emit-header <path>      Emit deterministic C99/C++ header for exported C-ABI symbols")
    print("  --emit-modulemap <path>   Emit a Clang/Swift module.modulemap for the --emit-header header")
    print("  --android-api <N>         Android API level 21..99 for NDK linking (default: 26)")
    print("  --minos <ver>             Apple LC_BUILD_VERSION minos (major.minor[.patch], Apple targets only)")
    print("  --sdk-version <ver>       Apple LC_BUILD_VERSION sdk (major.minor[.patch], Apple targets only)")
    print("  --link-exe <path>         Emit temp .o and link native executable via host cc")
    print("  --link-shared <path>      Emit temp .o (--lib) and link shared library (.so/.dylib) via host cc")
    print("                            Android: <arch>-linux-android<N>-clang (NDK); Windows: lld-link or link.exe")
    print("                            with kernel32.lib ws2_32.lib bcrypt.lib; wasm32 has no link step (.wasm is final)")
    print("  --link-staticlib <path>   Emit temp .o (--lib) and archive static library (.a/.lib) via host ar")
    print("                            Apple: llvm-ar rcsD --format=darwin ($LLVM_AR or PATH; host ar only on macOS)")
    print("  --link-lib <name>         Repeatable library name (-l<name>) for --link-exe/--link-shared")
    print("  --link-dir <dir>          Repeatable library search dir (-L<dir>) for --link-exe/--link-shared")
    print("  --check-contracts         Enable runtime requires/ensures contract checks")
    print("  --no-typecheck            Skip offline static type checking for fast scripting/JIT iteration")
    print("                            (preserves runtime type/memory safety guards and capability checks)")
    print("  --strict-types            Require explicit type annotations on all top-level defs and reject implicit any")
    print("  --caps <list>             Restrict static capabilities: none, all, or a comma list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi")
    print("                            Valid names: io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi (unknown names are an error)")
    print("  --                        End of options; arguments after -- are rejected (use --args for function arguments)")
    print("  --fast                    Use warm background compile daemon when eligible (x86-64; falls back to cold)")
    print("  --json                    Emit machine-readable single-line JSON output and diagnostics")
    print("  --dry-run                 Preview --setup-git-diff changes without writing config or files")
    print("  --opt                     Run proof-carrying E-Graph AST optimizer (alien-opt) before compile")
    print("  --opt-laws <path>         Custom agent rewrite laws file for --opt")
    print("  --opt-stats               Pass --stats to alien-opt and print OPT summary before compile")
    print("  --opt-bin <path>          Path to native alien-opt binary")
    print("  --out, --lean-out, --render-out <path>")
    print("                            Output path for --lean, --render, --expand-macros, --emit-air* (default: stdout)")
    print("  --module, --lean-module <Name>")
    print("                            Lean 4 namespace name for --lean (default: AlienExtracted)")
    print("  --stats                   Print stats summary in --lean or --render mode")
    print("  --lean-bin <path>         Path to native alien-lean binary")
    print("  --verify-bin <path>       Path to native alien-verify binary")
    print("  --annotate                Include original Alien signature comments in --render output")
    print("  --render-bin <path>       Path to native alien-render binary")
    print("  --fmt-bin <path>          Path to native alien-fmt binary")
    print("  --no-letstar              Disable nested let -> let* in --fmt mode")
    print("  --no-thread               Disable linear let* -> ->> in --fmt mode")
    print("  --no-cond                 Disable else-if -> cond in --fmt mode")
    print("  --no-and                  Disable then-guard/and/or flattening in --fmt mode")
    print("  --shake                   Dead-code elimination (tree-shaken ELF64; the default)")
    print("  --no-shake                Disable dead-code elimination")
    print("  -O1, --O1                 Default fast optimization tier (~45 ms cold compile)")
    print("  -O2, --O2                 Release optimization tier (leaf loops, peel inline, escape, FBIP, O2 peephole)")
    print("  --profile                 Compile instrumented ELF64 and pass --profile on run")
    print("  --profile-json            Compile instrumented ELF64 and pass --profile-json on run")
    print("  --trace <fn>              Trace function calls (or \"*\") during compiled execution")
    print("  --max-bytes <N>           Sandbox heap limit in bytes (--eval-fast: 1048576, --sandbox/--safe-jit: 4194304)")
    print("  --max-steps <N>           Sandbox step limit (default: 1000000)")
    print("  --timeout-ms <N>          Wall-clock timeout in ms for --safe-jit (default: 5000)")
    print("  --xao-cache <dir>         Incremental .xao object cache via native alien-link (xa_xao_linker)")
    print("  --auto-xao                Auto incremental .xao cache in <entry_dir>/.alien_xao_cache")
    print("  --lib-dir <dir>           Additional trusted search root for (import ...) modules")
    print("  --xao-linker <path>       Path to native alien-link (xa_xao_linker) binary")
    print("  --workers <N>             Parallel compile workers for --xao-cache")
    print("  --compiler, --native-compiler <path>")
    print("                            Native stage-2 compiler binary (auto-probes alien-compiler, xa_stage2)")
    print("")
    print("Execution (--run / --call / --jit-aln):")
    print("  --run, --call <fn>        Exported function to invoke on compiled binary or JIT")
    print("  --args <sexp>             S-expression argument list for --run/--call")
    print("  --file-arg <path>         Pass file contents as string arg to --run/--call")
    print("  --aln-file-arg <path>     Pass parsed Alien forms from file as arg to --run/--call")
    print("  --raw                     Print raw string return value")
    print("  --format-program          Format returned Lisp forms as program")
    print("  --bench <N>               Run benchmark loop N iterations")
    print("  --gc-stats                Print GC statistics")
    print("  --gc-size <bytes>         Override the GC nursery size (1..4294967296 bytes; clamped to 64 KiB..1 GiB)")
    print("  --help, -h                Show this help message")
    return 0

# Construct the initial (empty) CLI options map.
def xac_default_opts() -> XacOpts:
    return {}

# Consume a required string flag argument and continue parsing CLI options.
def xac_take_str(flag: str, rest: XacStrList, opts: XacOpts, key: str) -> XacResult[Any]:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xac_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Validates one proper argument list, preserving its spelling and treating whitespace or comments as no arguments.
def xac_validate_args(raw: Any) -> XacResult[Any]:
    if (raw is None):
        return cons(True, None)
    else:
        parsed = xac_parse_lisp(raw)
        forms = tail(parsed)
        if (head(parsed) is None):
            return cons(None, ("invalid --args: " + forms))
        elif (forms is None):
            return cons(True, None)
        elif (pairp(forms) and (tail(forms) is None) and (xac_proper_list_len_loop(head(forms), 0) >= 0)):
            return cons(True, raw)
        else:
            return cons(None, "invalid --args: expected exactly one proper list")

# Consume and validate a non-negative decimal integer flag argument and continue parsing.
def xac_take_uint(flag: str, rest: XacStrList, opts: XacOpts, key: str) -> XacResult[Any]:
    if (rest is None):
        return cons(None, ("missing integer value for " + flag))
    else:
        raw = head(rest)
        val = xac_parse_uint(raw)
        if (val is None):
            return cons(None, ("invalid non-negative integer for " + flag + ": " + raw))
        else:
            return xac_parse_args_loop(tail(rest), map_put(opts, key, raw))

# Consume --gc-size: a positive byte count up to 4294967296, forwarded unchanged to every build and run mode, each
# of which clamps it to the runtime's 64 KiB..1 GiB nursery range. 0 is rejected (it used to mean the default heap for
# --file / --jit-aln runs but a 64 KiB nursery for --out-obj objects).
def xac_take_gc_size(flag: str, rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, ("missing integer value for " + flag))
    else:
        raw = head(rest)
        val = xac_parse_uint(raw)
        if ((val is None) or (val < 1) or (val > 4294967296)):
            return cons(None, ("invalid " + flag + " (expected a byte count from 1 to 4294967296): " + raw))
        else:
            return xac_parse_args_loop(tail(rest), map_put(opts, "gc-size", raw))

# Validate and store a --runtime value ("stock" or "acr") into opts.
def xac_set_runtime(val: str, rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if al_equal(val, "acr"):
        return xac_parse_args_loop(rest, map_put(map_put(opts, "acr", True), "runtime-set", True))
    elif al_equal(val, "stock"):
        return xac_parse_args_loop(rest, map_put(map_put(opts, "acr", None), "runtime-set", True))
    else:
        return cons(None, ("invalid --runtime value: " + val + " (expected stock or acr)"))

# Consume and validate the --runtime <stock|acr> flag.
def xac_take_runtime(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing value for --runtime (expected stock or acr)")
    else:
        return xac_set_runtime(head(rest), tail(rest), opts)

# Validate and store an --acr-workers integer in 1..64 into opts.
def xac_set_acr_workers(raw: str, rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    val = xac_parse_uint(raw)
    if ((val is None) or (val < 1) or (val > 64)):
        return cons(None, ("invalid --acr-workers value: " + raw + " (expected integer 1..64)"))
    else:
        return xac_parse_args_loop(rest, map_put(opts, "acr-workers", str(val)))

# Consume and validate the --acr-workers <1..64> flag.
def xac_take_acr_workers(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing integer value for --acr-workers (expected 1..64)")
    else:
        return xac_set_acr_workers(head(rest), tail(rest), opts)

# Return the canonical target triple selected in opts (defaulting to x86-64-linux).
def xac_target_name(opts: XacOpts) -> str:
    return al_map_get_or(opts, "target", "x86-64-linux")

# Check whether the parsed CLI options target aarch64-linux.
def xac_a64_target_p(opts: XacOpts) -> bool:
    return al_equal(opts.get("target"), "aarch64-linux")

# Check whether the parsed CLI options target aarch64-apple-darwin.
def xac_darwin_target_p(opts: XacOpts) -> bool:
    return al_equal(opts.get("target"), "aarch64-apple-darwin")

# Check whether the parsed CLI options target iOS or iOS Simulator.
def xac_ios_target_p(opts: XacOpts) -> bool:
    return (
        al_equal(opts.get("target"), "aarch64-apple-ios") or
        al_equal(opts.get("target"), "aarch64-apple-ios-sim")
    )

# Check whether the parsed CLI options target any Apple Silicon platform (Darwin, iOS, or iOS Simulator).
def xac_apple_target_p(opts: XacOpts) -> bool:
    return al_or(xac_darwin_target_p(opts), lambda: xac_ios_target_p(opts))

# Check whether the parsed CLI options explicitly select a non-x86-64-linux target.
def xac_non_x64_target_p(opts: XacOpts) -> bool:
    tgt = opts.get("target")
    return (al_bool((not (tgt is None))) and al_bool((not al_equal(tgt, "x86-64-linux"))))

# Check whether any object-emission or host-linking output flag is active (including the native macOS temporary
# link `darwin-tmp-link`).
def xac_obj_mode_p(opts: XacOpts) -> bool:
    return (
        True
        if (not (opts.get("out-obj") is None))
        else al_or(
            opts.get("darwin-tmp-link"),
            lambda: (
                al_bool((not (opts.get("link-exe") is None))) or
                (
                    al_bool((not (opts.get("link-shared") is None))) or
                    al_bool((not (opts.get("link-staticlib") is None)))
                )
            )
        )
    )

# Check whether library mode is active (explicit --lib, iOS target, or --link-shared/--link-staticlib).
def xac_effective_lib_p(opts: XacOpts) -> bool:
    return (
        True
        if (not (opts.get("lib") is None))
        else al_or(
            xac_ios_target_p(opts),
            lambda: (
                al_bool((not (opts.get("link-shared") is None))) or
                al_bool((not (opts.get("link-staticlib") is None)))
            )
        )
    )

# Canonical --target triples paired with their accepted aliases (mirrors the compiler's xa-tgt-lookup table).
def xac_target_table() -> Any:
    return [
        ["x86-64-linux", "x86_64-linux", "x86-64"],
        ["aarch64-linux", "arm64-linux", "aarch64"],
        ["aarch64-apple-darwin", "arm64-apple-darwin", "arm64-macos"],
        ["aarch64-apple-ios", "arm64-ios"],
        ["aarch64-apple-ios-sim", "arm64-ios-sim"],
        ["aarch64-linux-android", "arm64-android", "android-arm64"],
        ["x86-64-linux-android", "x86_64-linux-android", "android-x64"],
        ["x86-64-pc-windows-msvc", "x86_64-pc-windows-msvc", "x86-64-windows", "win64"],
        ["wasm32-unknown-unknown", "wasm32", "wasm32-web"],
        ["wasm32-wasi", "wasm32-wasip1"]
    ]

# Scan the target table for a row whose canonical name or alias equals tgt, returning the canonical triple or nil.
def xac_normalize_target_loop(rows: Any, tgt: str) -> Any:
    if (rows is None):
        return None
    elif al_truthy(xac_list_contains_p(head(rows), tgt)):
        return head(head(rows))
    else:
        return xac_normalize_target_loop(tail(rows), tgt)

# Normalize a --target triple or accepted alias to its canonical triple, or nil if unsupported.
def xac_normalize_target(tgt: str) -> Any:
    return xac_normalize_target_loop(xac_target_table(), tgt)

# Human-readable list of the 10 canonical --target triples for diagnostics.
def xac_target_expected_msg() -> str:
    return "expected x86-64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-linux-android, x86-64-linux-android, x86-64-pc-windows-msvc, wasm32-unknown-unknown, or wasm32-wasi"

# Consume and normalize the --target flag against all supported canonical triples and aliases.
def xac_take_target(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, ("missing value for --target (" + xac_target_expected_msg() + ")"))
    else:
        tgt = head(rest)
        canon = xac_normalize_target(tgt)
        if (canon is None):
            return cons(None, ("invalid --target value: " + tgt + " (" + xac_target_expected_msg() + ")"))
        else:
            return xac_parse_args_loop(tail(rest), map_put(map_put(opts, "target", canon), "target-set", True))

# Consume and validate --android-api <N> (Android API level 21..99; 64-bit NDK targets start at API 21).
def xac_take_android_api(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing value for --android-api (expected an integer API level 21..99)")
    else:
        n = xac_parse_uint(head(rest))
        if ((not (n is None)) and (n >= 21) and (n <= 99) and (al_len(head(rest)) <= 2)):
            return xac_parse_args_loop(tail(rest), map_put(opts, "android-api", head(rest)))
        else:
            return cons(
                None,
                ("invalid --android-api value: " + head(rest) + " (expected an integer API level 21..99)")
            )

# Return the selected Android API level string (default 26, Android 8.0).
def xac_android_api(opts: XacOpts) -> str:
    return al_map_get_or(opts, "android-api", "26")

# Check whether the parsed CLI options target Android (aarch64-linux-android or x86-64-linux-android).
def xac_android_target_p(opts: XacOpts) -> bool:
    return (
        al_equal(opts.get("target"), "aarch64-linux-android") or
        al_equal(opts.get("target"), "x86-64-linux-android")
    )

# Check whether the parsed CLI options target Windows x64 (x86-64-pc-windows-msvc).
def xac_windows_target_p(opts: XacOpts) -> bool:
    return al_equal(opts.get("target"), "x86-64-pc-windows-msvc")

# Check whether the parsed CLI options target WebAssembly (wasm32-unknown-unknown or wasm32-wasi).
def xac_wasm_target_p(opts: XacOpts) -> bool:
    return (
        al_equal(opts.get("target"), "wasm32-unknown-unknown") or
        al_equal(opts.get("target"), "wasm32-wasi")
    )

# Check whether the selected target can build a static --out-elf executable directly (Linux glibc-free ELF only).
def xac_elf_exe_target_p(opts: XacOpts) -> bool:
    tgt = xac_target_name(opts)
    return (al_equal(tgt, "x86-64-linux") or al_equal(tgt, "aarch64-linux"))

# Return the object-only artifact hint used when a target cannot emit --out-elf executables.
def xac_obj_only_hint(opts: XacOpts) -> str:
    if al_truthy(xac_wasm_target_p(opts)):
        return "use --out-obj <path.wasm>"
    elif al_truthy(xac_windows_target_p(opts)):
        return "use --out-obj <path.obj>, --link-exe, --link-shared, or --link-staticlib"
    elif al_truthy(xac_android_target_p(opts)):
        return "use --out-obj <path.o>, --link-shared, --link-exe, or --link-staticlib"
    else:
        return "use --out-obj <path.o>"

# Return true if byte cc is an ASCII letter or underscore ([A-Za-z_]).
def xac_c_ident_head_p(cc: int) -> bool:
    return (
        (al_bool((cc >= 65)) and al_bool((cc <= 90))) or
        ((al_bool((cc >= 97)) and al_bool((cc <= 122))) or al_bool(al_num_eq(cc, 95)))
    )

# Return true if byte cc is an ASCII alphanumeric or underscore ([A-Za-z0-9_]).
def xac_c_ident_body_p(cc: int) -> bool:
    return al_or(xac_c_ident_head_p(cc), lambda: (al_bool((cc >= 48)) and al_bool((cc <= 57))))

# Tail-recursively verify all remaining bytes in a C identifier satisfy [A-Za-z0-9_].
def xac_c_ident_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(xac_c_ident_body_p(al_at(s, i))):
        return xac_c_ident_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Return true iff s matches the strict ASCII C identifier grammar ^[A-Za-z_][A-Za-z0-9_]*$.
def xac_c_ident_p(s: str) -> bool:
    n = al_len(s)
    return (
        (xac_c_ident_loop(s, 1, n) if al_truthy(xac_c_ident_head_p(al_at(s, 0))) else None)
        if (n > 0)
        else None
    )

# Consume and validate --lib-prefix <ident> against ^[A-Za-z_][A-Za-z0-9_]*$.
def xac_take_lib_prefix(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing value for --lib-prefix")
    else:
        pfx = head(rest)
        if al_truthy(xac_c_ident_p(pfx)):
            return xac_parse_args_loop(tail(rest), map_put(opts, "lib-prefix", pfx))
        else:
            return cons(None, ("invalid --lib-prefix value: " + pfx + " (must match ^[A-Za-z_][A-Za-z0-9_]*$)"))

# Split a dot-separated Apple version string into raw component strings without empty-segment loss.
def xac_split_dots_loop(s: str, i: int, n: int, start: int, acc: XacStrList) -> XacStrList:
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), 46):
        return xac_split_dots_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(al_sub(s, start, i), acc))
    else:
        return xac_split_dots_loop(s, al_wrap((i + 1)), n, start, acc)

# Parse a numeric Apple version component and check that it lies within [0, maxv].
def xac_apple_ver_part_ok_p(part: str, maxv: int) -> bool:
    v = xac_parse_uint(part)
    return (al_bool((not (v is None))) and (al_bool((v >= 0)) and al_bool((v <= maxv))))

# Validate an Apple version string major.minor[.patch] against Mach-O LC_BUILD_VERSION ranges.
def xac_valid_apple_ver_p(s: str) -> bool:
    if (al_num_eq(al_len(s), 0) or al_truthy(xac_has_bad_path_ctrl_p(s))):
        return None
    else:
        parts = xac_split_dots_loop(s, 0, al_len(s), 0, None)
        cnt = al_len(parts)
        if al_num_eq(cnt, 2):
            return (
                xac_apple_ver_part_ok_p(nth(1, parts), 255)
                if al_truthy(xac_apple_ver_part_ok_p(nth(0, parts), 65535))
                else None
            )
        elif al_num_eq(cnt, 3):
            return (
                (
                    xac_apple_ver_part_ok_p(nth(2, parts), 255)
                    if al_truthy(xac_apple_ver_part_ok_p(nth(1, parts), 255))
                    else None
                )
                if al_truthy(xac_apple_ver_part_ok_p(nth(0, parts), 65535))
                else None
            )
        else:
            return None

# Consume and validate --minos or --sdk-version as major.minor[.patch].
def xac_take_apple_ver(flag: str, rest: XacStrList, opts: XacOpts, key: str) -> XacResult[Any]:
    if (rest is None):
        return cons(None, ("missing value for " + flag + " (expected major.minor[.patch])"))
    else:
        ver = head(rest)
        if al_truthy(xac_valid_apple_ver_p(ver)):
            return xac_parse_args_loop(tail(rest), map_put(opts, key, ver))
        else:
            return cons(None, ("invalid " + flag + " value: " + ver + " (expected numeric major.minor[.patch])"))

# Consume and validate repeatable --link-lib / --link-dir arguments, rejecting empty, control-char, or leading-dash values.
def xac_take_link_arg(flag: str, rest: XacStrList, opts: XacOpts, key: str) -> XacResult[Any]:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        val = head(rest)
        if (al_num_eq(al_len(val), 0) or al_truthy(xac_has_bad_path_ctrl_p(val))):
            return cons(None, ("invalid " + flag + " value (empty or contains control characters)"))
        elif al_num_eq(al_at(val, 0), 45):
            return cons(None, ("invalid " + flag + " value: " + val + " (leading '-' is forbidden)"))
        else:
            prev = al_map_get_or(opts, key, None)
            return xac_parse_args_loop(tail(rest), map_put(opts, key, cons(val, prev)))

# Validate a --render target language alias (py, js, ts, rust, go, erl, cpp/c++/cxx, compact/alien).
def xac_valid_render_lang_p(raw: str) -> bool:
    low = string_downcase(raw)
    return (
        al_equal(low, "py") or
        (
            al_equal(low, "python") or
            (
                al_equal(low, "js") or
                (
                    al_equal(low, "javascript") or
                    (
                        al_equal(low, "ts") or
                        (
                            al_equal(low, "typescript") or
                            (
                                al_equal(low, "rust") or
                                (
                                    al_equal(low, "rs") or
                                    (
                                        al_equal(low, "go") or
                                        (
                                            al_equal(low, "golang") or
                                            (
                                                al_equal(low, "erl") or
                                                (
                                                    al_equal(low, "erlang") or
                                                    (
                                                        al_equal(low, "cpp") or
                                                        (
                                                            al_equal(low, "c++") or
                                                            (al_equal(low, "cxx") or (al_equal(low, "compact") or al_equal(low, "alien")))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Consume and validate the --render language option.
def xac_take_render(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing value for --render (expected py, js, ts, rust, go, erl, cpp, or compact)")
    else:
        lang = head(rest)
        if al_truthy(xac_valid_render_lang_p(lang)):
            return xac_parse_args_loop(tail(rest), map_put(opts, "render", lang))
        else:
            return cons(
                None,
                ("invalid --render value: " + lang + " (expected py, js, ts, rust, go, erl, cpp, or compact)")
            )

# Normalize a --setup-git-diff language alias to its canonical short name (py, js, ts, rust, go, erl).
def xac_normalize_git_diff_lang(raw: str) -> Any:
    low = string_downcase(raw)
    if (al_equal(low, "py") or al_equal(low, "python")):
        return "py"
    elif (al_equal(low, "js") or al_equal(low, "javascript")):
        return "js"
    elif (al_equal(low, "ts") or al_equal(low, "typescript")):
        return "ts"
    elif (al_equal(low, "rust") or al_equal(low, "rs")):
        return "rust"
    elif (al_equal(low, "go") or al_equal(low, "golang")):
        return "go"
    elif (al_equal(low, "erl") or al_equal(low, "erlang")):
        return "erl"
    else:
        return None

# Consume and validate the --setup-git-diff language option.
def xac_take_git_diff(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing value for --setup-git-diff (expected py, js, ts, rust, go, or erl)")
    else:
        raw = head(rest)
        norm = xac_normalize_git_diff_lang(raw)
        if (norm is None):
            return cons(None, ("invalid --setup-git-diff value: " + raw + " (expected py, js, ts, rust, go, or erl)"))
        else:
            return xac_parse_args_loop(tail(rest), map_put(opts, "setup-git-diff", norm))

# Check whether a single capability token is one of the 10 supported static capability names.
def xac_caps_flag_name_ok_p(s: str) -> bool:
    return (
        al_equal(s, "io") or
        (
            al_equal(s, "fs-ro") or
            (
                al_equal(s, "fs-rw") or
                (
                    al_equal(s, "fs") or
                    (
                        al_equal(s, "net") or
                        (
                            al_equal(s, "exec") or
                            (al_equal(s, "actors") or (al_equal(s, "jit") or (al_equal(s, "try") or al_equal(s, "ffi"))))
                        )
                    )
                )
            )
        )
    )

# Validate each comma-separated capability name in a --caps list.
def xac_caps_parts_valid_loop(s: str, n: int, start: int, i: int) -> bool:
    if (i >= n):
        return xac_caps_flag_name_ok_p(al_sub(s, start, n))
    elif al_num_eq(al_at(s, i), 44):
        return (
            xac_caps_parts_valid_loop(s, n, al_wrap((i + 1)), al_wrap((i + 1)))
            if al_truthy(xac_caps_flag_name_ok_p(al_sub(s, start, i)))
            else None
        )
    else:
        return xac_caps_parts_valid_loop(s, n, start, al_wrap((i + 1)))

# "none" / "all" / "*" / "" stand alone; otherwise every comma-separated name must be a known capability.
def xac_caps_valid_p(s: str) -> bool:
    return (
        True
        if al_equal(s, "")
        else (
            True
            if al_equal(s, "none")
            else (
                True
                if al_equal(s, "all")
                else (True if al_equal(s, "*") else xac_caps_parts_valid_loop(s, al_len(s), 0, 0))
            )
        )
    )

# Consume, lowercase, and validate the --caps static capability specification.
def xac_take_caps(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (rest is None):
        return cons(None, "missing value for --caps")
    else:
        v = string_downcase(head(rest))
        if al_truthy(xac_caps_valid_p(v)):
            return xac_parse_args_loop(tail(rest), map_put(opts, "caps", v))
        else:
            return cons(
                None,
                ("invalid --caps value: " + head(rest) + " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi)")
            )

# Consume the --assemble flag and its optional directory argument (defaulting to '.').
def xac_take_assemble(rest: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if ((not (rest is None)) and (not al_truthy(xac_starts_with_dash(head(rest))))):
        return xac_parse_args_loop(tail(rest), map_put(opts, "assemble", head(rest)))
    else:
        return xac_parse_args_loop(rest, map_put(opts, "assemble", "."))

# Parse all CLI argv tokens into a HAMT options map, rejecting unknown flags and post-'--' args.
def xac_parse_args_loop(args: XacStrList, opts: XacOpts) -> XacResult[Any]:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xac_parse_args_loop(rest, map_put(opts, "help", True))
        elif al_equal(a, "--assemble"):
            return xac_take_assemble(rest, opts)
        elif al_equal(a, "--file"):
            return xac_take_str(a, rest, opts, "file")
        elif al_equal(a, "--aln-manifest"):
            return xac_take_str(a, rest, opts, "manifest")
        elif al_equal(a, "--jit-aln"):
            return xac_take_str(a, rest, opts, "jit-aln")
        elif al_equal(a, "--no-macro-cache"):
            return xac_parse_args_loop(rest, map_put(opts, "no-macro-cache", True))
        elif al_equal(a, "--reader-self-test"):
            return xac_parse_args_loop(rest, map_put(opts, "reader-self-test", True))
        elif al_equal(a, "--sandbox"):
            return xac_parse_args_loop(rest, map_put(opts, "sandbox", True))
        elif al_equal(a, "--safe-jit"):
            return xac_parse_args_loop(rest, map_put(opts, "safe-jit", True))
        elif al_equal(a, "--timeout-ms"):
            return xac_take_uint(a, rest, opts, "timeout-ms")
        elif al_equal(a, "--compile-daemon"):
            return xac_parse_args_loop(rest, map_put(opts, "compile-daemon", True))
        elif al_equal(a, "--daemon-input"):
            return xac_take_str(a, rest, opts, "daemon-input")
        elif al_equal(a, "--daemon-start"):
            return xac_parse_args_loop(rest, map_put(opts, "daemon-start", True))
        elif al_equal(a, "--daemon-stop"):
            return xac_parse_args_loop(rest, map_put(opts, "daemon-stop", True))
        elif al_equal(a, "--daemon-status"):
            return xac_parse_args_loop(rest, map_put(opts, "daemon-status", True))
        elif al_equal(a, "--daemon-dir"):
            return xac_take_str(a, rest, opts, "daemon-dir")
        elif al_equal(a, "--fast"):
            return xac_parse_args_loop(rest, map_put(opts, "fast", True))
        elif al_equal(a, "--eval-fast"):
            return xac_take_str(a, rest, opts, "eval-fast")
        elif al_equal(a, "--max-bytes"):
            return xac_take_uint(a, rest, opts, "max-bytes")
        elif al_equal(a, "--max-steps"):
            return xac_take_uint(a, rest, opts, "max-steps")
        elif al_equal(a, "--verify"):
            return xac_parse_args_loop(rest, map_put(opts, "verify", True))
        elif al_equal(a, "--verify-native"):
            return xac_parse_args_loop(rest, map_put(opts, "verify-native", True))
        elif (al_equal(a, "--expand-macros") or al_equal(a, "--macroexpand")):
            return xac_parse_args_loop(rest, map_put(opts, "expand-macros", True))
        elif al_equal(a, "--emit-air"):
            return xac_parse_args_loop(rest, map_put(opts, "emit-air", True))
        elif al_equal(a, "--emit-air-l"):
            return xac_parse_args_loop(rest, map_put(opts, "emit-air-l", True))
        elif al_equal(a, "--native"):
            return xac_parse_args_loop(rest, map_put(opts, "native", True))
        elif al_equal(a, "--verify-bin"):
            return xac_take_str(a, rest, opts, "verify-bin")
        elif al_equal(a, "--trace"):
            return xac_take_str(a, rest, opts, "trace")
        elif al_equal(a, "--json"):
            return xac_parse_args_loop(rest, map_put(opts, "json", True))
        elif al_equal(a, "--setup-git-diff"):
            return xac_take_git_diff(rest, opts)
        elif al_equal(a, "--dry-run"):
            return xac_parse_args_loop(rest, map_put(opts, "dry-run", True))
        elif al_equal(a, "--check-contracts"):
            return xac_parse_args_loop(rest, map_put(opts, "check-contracts", True))
        elif al_equal(a, "--no-typecheck"):
            return xac_parse_args_loop(rest, map_put(opts, "no-typecheck", True))
        elif al_equal(a, "--strict-types"):
            return xac_parse_args_loop(rest, map_put(opts, "strict-types", True))
        elif al_equal(a, "--caps"):
            return xac_take_caps(rest, opts)
        elif al_equal(a, "--acr"):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "acr", True), "runtime-set", True))
        elif al_equal(a, "--runtime"):
            return xac_take_runtime(rest, opts)
        elif al_truthy(xac_starts_with_p(a, "--runtime=")):
            return xac_set_runtime(al_sub(a, 10, al_len(a)), rest, opts)
        elif al_equal(a, "--acr-coop"):
            return xac_parse_args_loop(rest, map_put(opts, "acr-coop", True))
        elif al_equal(a, "--acr-rt-qos"):
            return xac_parse_args_loop(rest, map_put(opts, "acr-rt-qos", True))
        elif al_equal(a, "--acr-workers"):
            return xac_take_acr_workers(rest, opts)
        elif al_truthy(xac_starts_with_p(a, "--acr-workers=")):
            return xac_set_acr_workers(al_sub(a, 14, al_len(a)), rest, opts)
        elif al_equal(a, "--no-actor-fastpath"):
            return xac_parse_args_loop(rest, map_put(opts, "no-actor-fastpath", True))
        elif al_equal(a, "--target"):
            return xac_take_target(rest, opts)
        elif al_equal(a, "--a64-lse"):
            return xac_parse_args_loop(rest, map_put(opts, "a64-lse", True))
        elif (al_equal(a, "--bin") or al_equal(a, "--out-elf")):
            return xac_take_str(a, rest, opts, "bin")
        elif al_equal(a, "--out-obj"):
            return xac_take_str(a, rest, opts, "out-obj")
        elif al_equal(a, "--lib"):
            return xac_parse_args_loop(rest, map_put(opts, "lib", True))
        elif al_equal(a, "--lib-prefix"):
            return xac_take_lib_prefix(rest, opts)
        elif al_equal(a, "--emit-header"):
            return xac_take_str(a, rest, opts, "emit-header")
        elif al_equal(a, "--emit-modulemap"):
            return xac_take_str(a, rest, opts, "emit-modulemap")
        elif al_equal(a, "--android-api"):
            return xac_take_android_api(rest, opts)
        elif al_equal(a, "--minos"):
            return xac_take_apple_ver(a, rest, opts, "minos")
        elif al_equal(a, "--sdk-version"):
            return xac_take_apple_ver(a, rest, opts, "sdk-version")
        elif al_equal(a, "--link-exe"):
            return xac_take_str(a, rest, opts, "link-exe")
        elif al_equal(a, "--link-shared"):
            return xac_take_str(a, rest, opts, "link-shared")
        elif al_equal(a, "--link-staticlib"):
            return xac_take_str(a, rest, opts, "link-staticlib")
        elif al_equal(a, "--link-lib"):
            return xac_take_link_arg(a, rest, opts, "link-libs-rev")
        elif al_equal(a, "--link-dir"):
            return xac_take_link_arg(a, rest, opts, "link-dirs-rev")
        elif (al_equal(a, "--native-compiler") or al_equal(a, "--compiler")):
            return xac_take_str(a, rest, opts, "compiler")
        elif al_equal(a, "--xao-cache"):
            return xac_take_str(a, rest, opts, "xao-cache")
        elif al_equal(a, "--auto-xao"):
            return xac_parse_args_loop(rest, map_put(opts, "auto-xao", True))
        elif al_equal(a, "--lib-dir"):
            return xac_take_str(a, rest, opts, "lib-dir")
        elif al_equal(a, "--xao-linker"):
            return xac_take_str(a, rest, opts, "xao-linker")
        elif al_equal(a, "--workers"):
            return xac_take_uint(a, rest, opts, "workers")
        elif (al_equal(a, "--run") or al_equal(a, "--call")):
            return xac_take_str(a, rest, opts, "run")
        elif al_equal(a, "--args"):
            return xac_take_str(a, rest, opts, "args")
        elif al_equal(a, "--file-arg"):
            return xac_take_str(a, rest, opts, "file-arg")
        elif al_equal(a, "--aln-file-arg"):
            return xac_take_str(a, rest, opts, "aln-file-arg")
        elif al_equal(a, "--raw"):
            return xac_parse_args_loop(rest, map_put(opts, "raw", True))
        elif al_equal(a, "--format-program"):
            return xac_parse_args_loop(rest, map_put(opts, "format-program", True))
        elif al_equal(a, "--bench"):
            return xac_take_uint(a, rest, opts, "bench")
        elif al_equal(a, "--gc-stats"):
            return xac_parse_args_loop(rest, map_put(opts, "gc-stats", True))
        elif al_equal(a, "--gc-size"):
            return xac_take_gc_size(a, rest, opts)
        elif al_equal(a, "--opt"):
            return xac_parse_args_loop(rest, map_put(opts, "opt", True))
        elif al_equal(a, "--opt-laws"):
            return xac_take_str(a, rest, opts, "opt-laws")
        elif al_equal(a, "--opt-stats"):
            return xac_parse_args_loop(rest, map_put(opts, "opt-stats", True))
        elif al_equal(a, "--opt-bin"):
            return xac_take_str(a, rest, opts, "opt-bin")
        elif al_equal(a, "--lean"):
            return xac_parse_args_loop(rest, map_put(opts, "lean", True))
        elif (al_equal(a, "--lean-out") or al_equal(a, "--out")):
            return xac_take_str(a, rest, map_put(opts, "lean-out-flag", a), "lean-out")
        elif (al_equal(a, "--lean-module") or al_equal(a, "--module")):
            return xac_take_str(a, rest, opts, "lean-module")
        elif al_equal(a, "--lean-bin"):
            return xac_take_str(a, rest, opts, "lean-bin")
        elif al_equal(a, "--render"):
            return xac_take_render(rest, opts)
        elif al_equal(a, "--render-bin"):
            return xac_take_str(a, rest, opts, "render-bin")
        elif al_equal(a, "--annotate"):
            return xac_parse_args_loop(rest, map_put(opts, "annotate", True))
        elif al_equal(a, "--render-out"):
            return xac_take_str(a, rest, map_put(opts, "lean-out-flag", a), "lean-out")
        elif al_equal(a, "--fmt"):
            return xac_parse_args_loop(rest, map_put(opts, "fmt", True))
        elif (al_equal(a, "--fmt-in-place") or al_equal(a, "-i")):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "fmt", True), "fmt-in-place", True))
        elif al_equal(a, "--fmt-check"):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "fmt", True), "fmt-check", True))
        elif al_equal(a, "--fmt-bin"):
            return xac_take_str(a, rest, opts, "fmt-bin")
        elif al_equal(a, "--no-letstar"):
            return xac_parse_args_loop(rest, map_put(opts, "no-letstar", True))
        elif al_equal(a, "--no-thread"):
            return xac_parse_args_loop(rest, map_put(opts, "no-thread", True))
        elif al_equal(a, "--no-cond"):
            return xac_parse_args_loop(rest, map_put(opts, "no-cond", True))
        elif al_equal(a, "--no-and"):
            return xac_parse_args_loop(rest, map_put(opts, "no-and", True))
        elif al_equal(a, "--stats"):
            return xac_parse_args_loop(rest, map_put(opts, "stats", True))
        elif al_equal(a, "--shake"):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "shake", True), "no-shake", None))
        elif al_equal(a, "--no-shake"):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "shake", None), "no-shake", True))
        elif (al_equal(a, "-O2") or al_equal(a, "--O2")):
            return xac_parse_args_loop(rest, map_put(opts, "o2", True))
        elif (al_equal(a, "-O1") or al_equal(a, "--O1")):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "o2", None), "o1-set", True))
        elif al_equal(a, "--profile"):
            return xac_parse_args_loop(rest, map_put(opts, "profile", True))
        elif al_equal(a, "--profile-json"):
            return xac_parse_args_loop(rest, map_put(map_put(opts, "profile", True), "profile-json", True))
        elif al_equal(a, "--"):
            if (rest is None):
                return cons(True, opts)
            else:
                return cons(
                    None,
                    ("arguments after -- are not supported (they would be silently ignored): " + head(rest) + " (use --args for function arguments)")
                )
        else:
            return cons(None, ("unknown argument: " + a))

# Return true when a numeric option string parses to a strictly positive integer.
def xac_pos_uint_str(s: Any) -> bool:
    if (s is None):
        return None
    else:
        v = xac_parse_uint(s)
        return (al_bool((not (v is None))) and al_bool((v > 0)))

# Prepend a flag/value pair onto a reversed argv accumulator when val is non-nil.
def xac_push_opt_kv(rev: XacStrList, flag: str, val: Any) -> XacStrList:
    if (val is None):
        return rev
    else:
        return cons(val, cons(flag, rev))

# Prepend a boolean flag onto a reversed argv accumulator when enabled.
def xac_push_opt_flag(rev: XacStrList, flag: str, on: Any) -> XacStrList:
    if (on is None):
        return rev
    else:
        return cons(flag, rev)

# Append execution-time flags (--args, --file-arg, --bench, GC, profiling) to a compiled binary command.
def xac_append_run_flags(base_cmd: XacStrList, opts: XacOpts) -> XacStrList:
    r0 = reverse(base_cmd)
    r1 = xac_push_opt_kv(r0, "--args", opts.get("args"))
    r2 = xac_push_opt_kv(r1, "--file-arg", opts.get("file-arg"))
    r3 = xac_push_opt_kv(r2, "--aln-file-arg", opts.get("aln-file-arg"))
    r4 = xac_push_opt_flag(r3, "--raw", opts.get("raw"))
    r5 = xac_push_opt_flag(r4, "--format-program", opts.get("format-program"))
    bench_s = opts.get("bench")
    r6 = (xac_push_opt_kv(r5, "--bench", bench_s) if al_truthy(xac_pos_uint_str(bench_s)) else r5)
    r7 = xac_push_opt_flag(r6, "--gc-stats", opts.get("gc-stats"))
    gcsz_s = opts.get("gc-size")
    r8 = (xac_push_opt_kv(r7, "--gc-size", gcsz_s) if al_truthy(xac_pos_uint_str(gcsz_s)) else r7)
    r9 = (xac_push_opt_flag(r8, "--profile-json", True) if al_truthy(opts.get("profile-json")) else (xac_push_opt_flag(r8, "--profile", True) if al_truthy(opts.get("profile")) else r8))
    return reverse(r9)

# Return the compiler module names in Makefile COMPILER_MODULES order for --assemble.
def xac_compiler_modules() -> XacStrList:
    return [
        "xa_ir_asm.aln",
        "xa_ir_asm_enc.aln",
        "xa_obj_elf.aln",
        "xa_obj_macho.aln",
        "xa_obj_coff.aln",
        "xa_obj_wasm.aln",
        "xa_stdlib.aln",
        "xa_stdlib_embed.aln",
        "xa_air.aln",
        "xa_air_fmt.aln",
        "xa_air_verify.aln",
        "xa_air_selftest.aln",
        "xa_air_lower.aln",
        "xa_ffi_abi.aln",
        "xa_air_rt.aln",
        "xa_air_rt_expand.aln",
        "xa_air_rt_core.aln",
        "xa_air_rt_core_str.aln",
        "xa_air_rt_link.aln",
        "xa_air_rt_pal.aln",
        "xa_air_rt_pal_ffi.aln",
        "xa_air_rt_pal_lib.aln",
        "xa_air_rt_pal_win.aln",
        "xa_air_rt_w1_num.aln",
        "xa_air_rt_w1_num_big.aln",
        "xa_air_rt_w1_data.aln",
        "xa_air_rt_w1_data_hamt_a.aln",
        "xa_air_rt_w1_data_hamt_b.aln",
        "xa_air_rt_w1_data_str.aln",
        "xa_air_rt_w1_data_pvec.aln",
        "xa_air_rt_w1_data_bytes.aln",
        "xa_air_rt_w1_data_poly.aln",
        "xa_air_rt_w1_sys.aln",
        "xa_air_rt_w1_fd.aln",
        "xa_air_rt_w2_sb.aln",
        "xa_air_rt_w2_sb_iso.aln",
        "xa_air_rt_w2_par.aln",
        "xa_air_rt_w2_par_lock.aln",
        "xa_air_rt_w2_par_pool.aln",
        "xa_air_rt_w2_par_tcp.aln",
        "xa_air_rt_x64_tmpl.aln",
        "xa_air_rt_x64_tmpl_core.aln",
        "xa_air_rt_x64_tmpl_num.aln",
        "xa_air_rt_x64_tmpl_data.aln",
        "xa_air_rt_x64_tmpl_sys.aln",
        "xa_air_rt_x64_tmpl_sb.aln",
        "xa_air_rt_x64_tmpl_par.aln",
        "xa_air_rt_x64_tmpl_pal.aln",
        "xa_air_opt.aln",
        "xa_air_opt_airh.aln",
        "xa_air_opt_airl_a.aln",
        "xa_air_opt_airl_b.aln",
        "xa_air_opt_selftest.aln",
        "xa_air_ra.aln",
        "xa_air_ra_live.aln",
        "xa_air_ra_alloc.aln",
        "xa_air_ra_emit.aln",
        "xa_be_x64.aln",
        "xa_be_a64.aln",
        "xa_be_a64_asm_a.aln",
        "xa_be_a64_asm_b.aln",
        "xa_be_a64_elf.aln",
        "xa_be_a64_abi.aln",
        "xa_be_a64_isel_a.aln",
        "xa_be_a64_isel_b.aln",
        "xa_be_a64_term.aln",
        "xa_be_a64_api_a.aln",
        "xa_be_a64_api_b.aln",
        "xa_be_a64_prog_a.aln",
        "xa_be_a64_prog_b.aln",
        "xa_be_a64_selftest_a.aln",
        "xa_be_a64_selftest_b.aln",
        "xa_be_wasm.aln",
        "xa_be_wasm_isel.aln",
        "xa_comp_mac.aln",
        "xa_comp_traits.aln",
        "xa_comp_types.aln",
        "xa_comp_o2.aln",
        "xa_comp_o2_rewrite.aln",
        "xa_comp_o2_fbip.aln",
        "xa_comp_o2_noalloc.aln",
        "xa_comp_caps.aln",
        "xa_comp_mod.aln",
        "xa_comp_modscope.aln",
        "xa_acr_driver.aln",
        "xa_acr_x64_switch.aln",
        "xa_acr_a64_switch.aln",
        "xa_acr_links.aln",
        "xa_acr_runtime.aln",
        "xa_acr_runtime_core.aln",
        "xa_acr_runtime_sched.aln",
        "xa_acr_dirty_io.aln",
        "xa_acr_dirty_io_pool.aln",
        "xa_acr_reactor.aln",
        "xa_acr_par.aln",
        "xa_acr_pass.aln",
        "xa_acr_compile.aln",
        "xa_acr_compile_a64.aln"
    ]

# Read all compiler module files in order, inserting newline separators and verifying each exists.
# !caps: (!fs-ro !try)
def xac_read_modules_loop(dir: str, mods: XacStrList, first: bool, acc_rev: XacStrList) -> XacResult[Any]:
    if (mods is None):
        return cons(True, reverse(acc_rev))
    else:
        mfile = head(mods)
        mpath = xac_path_join(dir, mfile)
        if (not al_truthy(xac_regular_file_p(mpath))):
            return cons(None, ("missing compiler module: " + mpath))
        else:
            txt = read_file(mpath)
            acc1 = (acc_rev if al_truthy(first) else cons("\n", acc_rev))
            acc2 = cons(txt, acc1)
            rem = tail(mods)
            if (rem is None):
                n = al_len(txt)
                acc3 = (acc2 if ((n > 0) and al_num_eq(al_at(txt, -1), 10)) else cons("\n", acc2))
                return cons(True, reverse(acc3))
            else:
                return xac_read_modules_loop(dir, rem, None, acc2)

# Concatenate modular compiler sources and atomically publish xa_compiler_all.aln via temp-file rename.
# !caps: (!io !fs !exec !try)
def xac_do_assemble(dir: str, opts: XacOpts, emit_ok: bool, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "assemble", e, 1, t0)), (parts(xac_read_modules_loop(dir, xac_compiler_modules(), True, None)))(), (
        lambda prog:
            (
                lambda out_path:
                    (
                        lambda script:
                            (
                                lambda run:
                                    (
                                        xac_err_opts(opts, "assemble", "failed to publish assembled compiler source", 1, t0)
                                        if (not al_num_eq(head(run), 0))
                                        else ((
                                            (
                                                lambda t1:
                                                    (
                                                        lambda ms:
                                                            (
                                                                print(
                                                                    bytes_concat(
                                                                        [
                                                                            "{\"ok\":true,\"stage\":\"assemble\",\"out\":",
                                                                            xac_json_str(out_path),
                                                                            ",\"bytes\":",
                                                                            str(al_len(prog)),
                                                                            ",\"ms\":",
                                                                            ms,
                                                                            "}"
                                                                        ]
                                                                    )
                                                                )
                                                                if al_truthy(opts.get("json"))
                                                                else print(("Assembled " + str(al_len(xac_compiler_modules())) + " modules -> " + out_path + " (" + str(al_len(prog)) + " B) in " + ms + " ms"))
                                                            )
                                                    )(xac_format_ms((t1 - t0)))
                                            )(sys_time_ns())
                                            if al_truthy(emit_ok)
                                            else None
                                        ), 0)[-1]
                                    )
                            )(sys_exec(["/bin/sh", "-c", script, "_", dir, out_path], prog))
                    )(("set -eu; PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "t=$(mktemp -- \"$1/.xa_compiler_all.XXXXXXXX\"); " + "trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; chmod -- 644 \"$t\"; " + "mv_t \"$t\" \"$2\""))
            )(xac_path_join(dir, "xa_compiler_all.aln"))
    )(bytes_concat(parts)))

# Resolve and ownership/mode-verify (0700, non-symlink) the background compile daemon directory.
# !caps: (!fs-ro !exec !try)
def xac_resolve_daemon_dir(opts: XacOpts, create_p: bool) -> XacResult[str]:
    d = opts.get("daemon-dir")
    xdg = (xac_getenv("XDG_RUNTIME_DIR") if (d is None) else None)
    xdg_ne = (al_bool((not (xdg is None))) and al_bool((al_len(xdg) > 0)))
    if ((not (d is None)) and (al_num_eq(al_len(d), 0) or al_truthy(xac_has_bad_path_ctrl_p(d)))):
        return cons(None, "invalid --daemon-dir path")
    elif ((not (d is None)) and (not (xac_path_symlink_hit(d) is None))):
        return cons(None, ("Security error: refusing symlinked --daemon-dir path: " + xac_path_symlink_hit(d)))
    elif (al_truthy(xdg_ne) and al_truthy(xac_has_bad_path_ctrl_p(xdg))):
        return cons(None, "invalid XDG_RUNTIME_DIR path")
    elif (al_truthy(xdg_ne) and (not (xac_path_symlink_hit(xdg) is None))):
        return cons(
            None,
            ("Security error: refusing symlinked daemon runtime directory: " + xac_path_symlink_hit(xdg))
        )
    else:
        sh_pfx = (xac_sh_portable_fns() + "chk_pfx() { p=\"$1\"; " + "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " + "while [ \"${#d}\" -gt 1 ]; do case \"$d\" in */) d=\"${d%/}\";; *) break;; esac; done; " + "chk_pfx \"$d\" || exit 1; ")
        sh_def = "PATH=/usr/bin:/bin; d=\"${XDG_RUNTIME_DIR:-/tmp}/alien_daemon_$(id -u)\""
        sh_chk = (
            (sh_pfx + "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; [ \"$ow\" = \"$me\" ] || exit 1; else (umask 077 && mkdir -p -- \"$d\") || exit 1; chk_pfx \"$d\" || exit 1; [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; fi; cm_d 0700 \"$d\" || exit 1; [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$(id -u):700\" ] || exit 1; printf %s \"$d\"")
            if al_truthy(create_p)
            else (sh_pfx + "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; fi; printf %s \"$d\"")
        )
        ex = (
            sys_exec(["/bin/sh", "-c", (sh_def + "; " + sh_chk)], "")
            if (d is None)
            else sys_exec(
                ["/bin/sh", "-c", ("PATH=/usr/bin:/bin; d=\"$1\"; [ -n \"$d\" ] || exit 1; " + sh_chk), "_", d],
                ""
            )
        )
        rc = nth(0, ex)
        out = nth(1, ex)
        if (al_num_eq(rc, 0) and (al_len(out) > 0)):
            cwd = (None if al_truthy(xac_abs_path_p(out)) else xac_current_dir())
            if (al_truthy(xac_abs_path_p(out)) or al_truthy(cwd)):
                return cons(True, xac_caller_path(cwd, out))
            else:
                return cons(None, "could not resolve daemon directory")
        else:
            return cons(None, "untrusted or inaccessible daemon directory")

# Classify the daemon AF_UNIX socket path as ok, missing, or untrusted based on owner and non-symlink checks.
# !caps: !exec
def xac_check_daemon_sock(ddir: str, sock: str) -> str:
    sh_cmd = ("PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "if [ -e \"$2\" ] || [ -L \"$2\" ]; then [ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -S \"$2\" ] && [ ! -L \"$2\" ] || exit 2; me=$(id -u); owners=$(st '%u' -- \"$1\" \"$2\" 2>/dev/null) || exit 2; [ \"$owners\" = \"$me\n$me\" ] || exit 2; exit 0; fi; exit 1")
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", ddir, sock], "")
    rc = nth(0, ex)
    if al_num_eq(rc, 0):
        return "ok"
    elif al_num_eq(rc, 1):
        return "missing"
    else:
        return "untrusted"

# Resolve the client endpoint without a shell, keeping the managed start/stop path separate.
# local
# !caps: (!fs-ro !exec !try)
def xac_daemon_client_dir(opts: XacOpts, uid: str) -> XacResult[str]:
    explicit = opts.get("daemon-dir")
    xdg = (None if al_truthy(explicit) else xac_getenv("XDG_RUNTIME_DIR"))
    runtime = (xdg if (al_truthy(xdg) and (al_len(xdg) > 0)) else None)
    raw = (
        explicit
        if al_truthy(explicit)
        else xac_path_join((runtime if al_truthy(runtime) else "/tmp"), ("alien_daemon_" + uid))
    )
    if (al_truthy(explicit) and
        (al_num_eq(al_len(explicit), 0) or al_truthy(xac_has_bad_path_ctrl_p(explicit)))):
        return cons(None, "invalid --daemon-dir path")
    elif (al_truthy(runtime) and al_truthy(xac_has_bad_path_ctrl_p(runtime))):
        return cons(None, "invalid XDG_RUNTIME_DIR path")
    else:
        xdg_link = (xac_path_symlink_hit(runtime) if al_truthy(runtime) else None)
        link = (None if al_truthy(xdg_link) else xac_path_symlink_hit(raw))
        cwd = (None if al_truthy(xac_abs_path_p(raw)) else xac_current_dir())
        if al_truthy(xdg_link):
            return cons(None, ("Security error: refusing symlinked daemon runtime directory: " + xdg_link))
        elif al_truthy(link):
            return cons(
                None,
                (
                    ("Security error: refusing symlinked --daemon-dir path: " + link)
                    if al_truthy(explicit)
                    else "untrusted or inaccessible daemon directory"
                )
            )
        elif (al_truthy(cwd) or al_truthy(xac_abs_path_p(raw))):
            return cons(True, xac_caller_path(cwd, xac_strip_trailing_slashes(raw)))
        else:
            return cons(None, "could not resolve daemon directory")

# Fetch ownership, socket mode and the compiler identity in one no-follow stat batch.
# sys-lstat lacks uid/dev/ino; canonicalize only the compiler, never the endpoint entries.
# local
# !caps: (!fs-ro !exec !try)
def xac_daemon_client_endpoint(opts: XacOpts, compiler: Any) -> XacResult[Any]:
    uid = al_or(
        xac_proc_euid(),
        lambda: (
            lambda r:
                (xac_trim(head(tail(r))) if al_num_eq(head(r), 0) else None)
        )(sys_exec(["/usr/bin/id", "-u"], ""))
    )
    comp = (xac_realpath(compiler) if al_truthy(compiler) else None)
    if ((uid is None) or (al_truthy(compiler) and (comp is None))):
        return cons(None, "could not determine daemon client identity")
    else:
        return xac_let_ok((dir(xac_daemon_client_dir(opts, uid)))(), (
            lambda sock:
                (
                    lambda paths:
                        (
                            lambda res:
                                (
                                    lambda out:
                                        (
                                            lambda nl1:
                                                (
                                                    lambda nl2:
                                                        (cons(
                                                            None,
                                                            (
                                                                "daemon not running"
                                                                if (xac_try_lstat(dir) is None)
                                                                else "untrusted or inaccessible daemon directory"
                                                            )
                                                        ) if ((nl1 < 0) or (not al_truthy(string_eq_at(out, 0, (uid + ":41c0:"))))) else (cons(
                                                            None,
                                                            (
                                                                "daemon not running"
                                                                if (xac_try_lstat(sock) is None)
                                                                else "untrusted daemon socket ownership or symlink"
                                                            )
                                                        ) if ((nl2 < 0) or (not al_truthy(string_eq_at(out, al_wrap((nl1 + 1)), (uid + ":c180:"))))) else (cons(None, "could not fingerprint compiler") if (not al_num_eq(head(res), 0)) else (cons(True, cons(sock, None)) if (comp is None) else (
                                                            lambda owner_end:
                                                                (
                                                                    lambda mode_end:
                                                                        (
                                                                            lambda end:
                                                                                (
                                                                                    cons(True, cons(sock, al_sub(out, al_wrap((mode_end + 1)), end)))
                                                                                    if ((owner_end >= 0) and
                                                                                        (mode_end >= 0) and
                                                                                        (al_wrap((mode_end + 1)) < end) and
                                                                                        al_num_eq(al_at(out, end), 10))
                                                                                    else cons(None, "could not fingerprint compiler")
                                                                                )
                                                                        )(al_wrap((al_len(out) - 1)))
                                                                )((-1 if (owner_end < 0) else bytes_find_byte(out, al_wrap((owner_end + 1)), 58)))
                                                        )(bytes_find_byte(out, al_wrap((nl2 + 1)), 58))))))
                                                )((-1 if (nl1 < 0) else bytes_find_byte(out, al_wrap((nl1 + 1)), 10)))
                                        )(bytes_find_byte(out, 0, 10))
                                )(head(tail(res)))
                        )(sys_exec(append(["/usr/bin/stat", "-c", "%u:%f:%d:%i:%s:%Y", "--"], paths), ""))
                )(([dir, sock, comp] if al_truthy(comp) else [dir, sock]))
        )(xac_path_join(dir, "alien.sock")))

# Read a numeric daemon PID only from a regular, non-symlink, user-owned pidfile.
# !caps: !exec
def xac_read_trusted_pid(pidfile: str) -> str:
    sh_cmd = ("PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "[ -f \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u' \"$1\" 2>/dev/null)\" = \"$(id -u)\" ] && cat \"$1\"")
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", pidfile], "")
    rc = nth(0, ex)
    raw = xac_trim(nth(1, ex))
    pv = xac_parse_uint(raw)
    if (al_num_eq(rc, 0) and (not (pv is None))):
        return raw
    else:
        return "0"

# Invoke the native compiler's one-shot --compile-daemon mode with optional --daemon-input batch stdin.
# !caps: (!io !fs !exec !try)
def xac_do_daemon(opts: XacOpts, self_dir: str, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "compile-daemon", e, 1, t0)), (compiler(xac_resolve_compiler(opts, self_dir)))(), (
        lambda din_path:
            (
                xac_err_opts(opts, "compile-daemon", ("daemon input file not found: " + din_path), 1, t0)
                if ((not (din_path is None)) and (not al_truthy(xac_regular_file_p(din_path))))
                else (
                    lambda in_str:
                        (
                            lambda r0:
                                (
                                    lambda r1:
                                        (
                                            lambda gcsz_s:
                                                (
                                                    lambda r2:
                                                        (
                                                            lambda r3:
                                                                (
                                                                    lambda r4:
                                                                        (
                                                                            lambda cmd:
                                                                                (
                                                                                    lambda ex:
                                                                                        (
                                                                                            lambda rc:
                                                                                                (
                                                                                                    lambda out:
                                                                                                        (
                                                                                                            lambda err:
                                                                                                                (
                                                                                                                    lambda nrc:
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (print(
                                                                                                                                    bytes_concat(
                                                                                                                                        [
                                                                                                                                            "{\"ok\":true,\"stage\":\"compile-daemon\",\"stdout\":",
                                                                                                                                            xac_json_str(out),
                                                                                                                                            ",\"stderr\":",
                                                                                                                                            xac_json_str(err),
                                                                                                                                            ",\"rc\":0,\"ms\":",
                                                                                                                                            xac_format_ms((sys_time_ns() - t0)),
                                                                                                                                            "}"
                                                                                                                                        ]
                                                                                                                                    )
                                                                                                                                ), 0)[-1]
                                                                                                                                if al_num_eq(rc, 0)
                                                                                                                                else xac_emit_json_err("compile-daemon", xac_pick_err_msg(out, err, "compile-daemon failed"), nrc, t0)
                                                                                                                            )
                                                                                                                            if al_truthy(opts.get("json"))
                                                                                                                            else (xac_forward_io(out, err), (
                                                                                                                                xac_write_stderr("Note: --compile-daemon invoked with empty stdin; pass --daemon-input <file> for batch requests.\n")
                                                                                                                                if ((din_path is None) and al_num_eq(rc, 0) and al_num_eq(al_len(out), 0))
                                                                                                                                else None
                                                                                                                            ), nrc)[-1]
                                                                                                                        )
                                                                                                                )(xac_norm_rc(rc))
                                                                                                        )(nth(2, ex))
                                                                                                )(nth(1, ex))
                                                                                        )(nth(0, ex))
                                                                                )(sys_exec(cmd, in_str))
                                                                        )(reverse(r4))
                                                                )(xac_push_opt_flag(r3, "--strict-types", opts.get("strict-types")))
                                                        )(xac_push_opt_flag(r2, "--no-typecheck", opts.get("no-typecheck")))
                                                )((xac_push_opt_kv(r1, "--gc-size", gcsz_s) if al_truthy(xac_pos_uint_str(gcsz_s)) else r1))
                                        )(opts.get("gc-size"))
                                )(xac_push_opt_flag(r0, "--gc-stats", opts.get("gc-stats")))
                        )(["--compile-daemon", compiler])
                )(("" if (din_path is None) else read_file(din_path)))
            )
    )(opts.get("daemon-input")))

# Read the private pipe in chunks, avoiding one syscall per byte of RPC frame.
# local
# !caps: (!io !fs-ro !try)
def xac_ux_rpc_read_request(pipe_p: bool) -> Any:
    if al_truthy(pipe_p):
        r = xa_try((lambda : read_file("/proc/self/fd/0")))
        if al_eq(al_at(r, 0), sym("ok")):
            frame = al_at(r, 1)
            n = al_len(frame)
            if ((n > 0) and (n <= 65536) and al_num_eq(bytes_find_byte(frame, 0, 10), al_wrap((n - 1)))):
                return frame
            else:
                return None
        else:
            return None
    else:
        return (read_line() + "\n")

# The watchdog covers connect, send and receive together. A full accept queue
# can block unix-connect even before the bounded read and write operations.
# !caps: (!io !fs-ro !net !try)
def xac_ux_rpc_worker(sock: str, wait_ms: int, pipe_p: bool) -> int:
    frame = xac_ux_rpc_read_request(pipe_p)
    fd = (unix_connect(sock) if al_truthy(frame) else None)
    if (fd is None):
        return 2
    else:
        sent = unix_write_bounded(fd, frame, wait_ms)
        reply = (unix_read_line_bounded(fd, 262144, wait_ms) if al_truthy(sent) else None)
        unix_close(fd)
        if (reply is None):
            return 3
        else:
            print(reply)
            return 0

# Keep the watchdog and the running executable, resolving its procfs path without a shell when possible.
# !caps: (!fs-ro !exec)
def xac_ux_rpc(sock: str, req_str: str, deadline: str, wait_ms: str) -> XacResult[str]:
    if (al_truthy(xac_has_bad_ctrl_p(req_str)) or
        al_truthy(xac_str_contains_p(req_str, "\n")) or
        al_truthy(xac_str_contains_p(req_str, "\r"))):
        return cons(None, "unsafe control character in daemon request")
    elif (al_len(req_str) > 65535):
        return cons(None, "daemon request too large")
    else:
        self = sys_readlink("/proc/self")
        ex = sys_exec(
            (
                [
                    "/usr/bin/timeout",
                    "--kill-after=0.1s",
                    deadline,
                    ("/proc/" + self + "/exe"),
                    "--internal-daemon-rpc",
                    sock,
                    wait_ms,
                    "pipe"
                ]
                if (al_truthy(self) and al_truthy(xac_pos_uint_str(self)))
                else [
                    "/bin/sh",
                    "-c",
                    "exec /usr/bin/timeout --kill-after=0.1s \"$1\" \"/proc/$PPID/exe\" --internal-daemon-rpc \"$2\" \"$3\"",
                    "_",
                    deadline,
                    sock,
                    wait_ms
                ]
            ),
            (req_str + "\n")
        )
        rc = head(ex)
        if al_num_eq(rc, 0):
            out = head(tail(ex))
            return cons(True, al_sub(out, 0, al_wrap((al_len(out) - 1))))
        elif al_num_eq(rc, 2):
            return cons(None, "daemon not running")
        elif (al_num_eq(rc, 124) or al_num_eq(rc, 137)):
            return cons(None, "daemon RPC deadline exceeded")
        else:
            return cons(None, "daemon closed connection or timed out")

# Send a short-timeout (0.5s) daemon control RPC such as (ping), (identity), or (quit).
# !caps: (!fs-ro !exec)
def xac_ux_rpc_control(sock: str, req: str) -> XacResult[str]:
    return xac_ux_rpc(sock, req, "0.5s", "500")

# Fingerprint a compiler binary via stat device/inode/size/mtime to detect stale daemons.
# !caps: !exec
def xac_compiler_fingerprint(compiler: str) -> Any:
    ex = sys_exec(["/usr/bin/stat", "-Lc", "%d:%i:%s:%Y", "--", compiler], "")
    fingerprint = xac_trim(head(tail(ex)))
    if (al_num_eq(head(ex), 0) and (al_len(fingerprint) > 0)):
        return fingerprint
    else:
        return None

# Compare an identity RPC reply with the selected compiler fingerprint.
def xac_daemon_identity_matches_p(reply: XacResult[str], fingerprint: str) -> bool:
    return (al_equal(tail(reply), ("PONG " + fingerprint)) if al_truthy(head(reply)) else None)

# Confirm the selected compiler fingerprint before sending a build request.
# !caps: (!fs-ro !exec)
def xac_daemon_matches_p(sock: str, fingerprint: str) -> bool:
    return xac_daemon_identity_matches_p(xac_ux_rpc_control(sock, "(identity)"), fingerprint)

# Poll briefly until a newly spawned compile daemon binds, listens, and reports the expected compiler identity.
# !caps: (!fs-ro !exec)
def xac_wait_daemon_loop(ddir: str, sock: str, fingerprint: str, tries: int) -> bool:
    st = xac_check_daemon_sock(ddir, sock)
    if al_equal(st, "ok"):
        return al_or(
            xac_daemon_matches_p(sock, fingerprint),
            lambda: (sys_exec(["/bin/sleep", "0.02"], ""), xac_daemon_matches_p(sock, fingerprint))[-1]
        )
    elif (al_equal(st, "untrusted") or (tries <= 0)):
        return None
    else:
        sys_exec(["/bin/sleep", "0.02"], "")
        return xac_wait_daemon_loop(ddir, sock, fingerprint, al_wrap((tries - 1)))

# Print the --daemon-start success summary in either JSON or human-readable format.
# !caps: !io
def xac_emit_daemon_start_ok(opts: XacOpts, pid_val: str, sock: str, ddir: str, t0: int) -> int:
    ms = xac_format_ms((sys_time_ns() - t0))
    if al_truthy(opts.get("json")):
        print(
            bytes_concat(
                [
                    "{\"ok\":true,\"stage\":\"daemon-start\",\"pid\":",
                    pid_val,
                    ",\"sock\":",
                    xac_json_str(sock),
                    ",\"dir\":",
                    xac_json_str(ddir),
                    ",\"ms\":",
                    ms,
                    "}"
                ]
            )
        )
    else:
        print(("Daemon started (pid=" + pid_val + ", sock=" + sock + ", dir=" + ddir + ") in " + ms + " ms"))
    return 0

# Acquire an atomic mkdir lock directory for daemon start/stop, reaping locks stale for >= 10 seconds.
# !caps: !exec
def xac_acquire_start_lock(lockdir: str, tries: int) -> bool:
    ex = sys_exec(["/bin/mkdir", lockdir], "")
    rc = nth(0, ex)
    if al_num_eq(rc, 0):
        return True
    elif (tries <= 0):
        sh_stale = ("PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "if [ -d \"$1\" ] && [ ! -L \"$1\" ]; then mt=$(st '%Y' \"$1\" 2>/dev/null || echo 0); now=$(date +%s 2>/dev/null || echo 0); if [ \"$((now - mt))\" -ge 10 ]; then rmdir \"$1\" 2>/dev/null || true; fi; fi; mkdir \"$1\" 2>/dev/null")
        ex2 = sys_exec(["/bin/sh", "-c", sh_stale, "_", lockdir], "")
        return al_bool(al_num_eq(nth(0, ex2), 0))
    else:
        _ = sys_exec(["/bin/sleep", "0.02"], "")
        return xac_acquire_start_lock(lockdir, al_wrap((tries - 1)))

# Release the daemon start/stop mkdir lock directory.
# !caps: !exec
def xac_release_start_lock(lockdir: str):
    _ = sys_exec(["/bin/rmdir", lockdir], "")
    return None

# Compiler entry `--daemon-start` launches: the warm AIR x86-64 compile daemon.
def xac_daemon_entry() -> str:
    return "xa-unix-daemon-serve-air"

# Start the compile daemon (`xac-daemon-entry`) detached in the background, record its PID, and await identity readiness.
# !caps: (!fs !exec)
def xac_launch_daemon(ddir: str, sock: str, pidfile: str, compiler: str, fingerprint: str) -> XacResult[Any]:
    sh_cmd = "\"$1\" --call \"$4\" --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; /bin/rm -f -- \"$3\" && printf '%s\\n' \"$pid\" > \"$3\""
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", compiler, sock, pidfile, xac_daemon_entry()], "")
    if (not al_num_eq(head(ex), 0)):
        return cons(None, xac_pick_err_msg(head(tail(ex)), nth(2, ex), "failed to launch compile daemon"))
    elif al_truthy(xac_wait_daemon_loop(ddir, sock, fingerprint, 40)):
        return cons(True, None)
    else:
        return cons(None, "compile daemon failed to report its compiler identity")

# The start lock serializes CLI writers. Recheck the socket inode before unlinking it.
# !caps: !exec
def xac_daemon_socket_id(sock: str) -> Any:
    r = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "st '%d:%i:%u:%f' -- \"$1\""),
            "_",
            sock
        ],
        ""
    )
    if al_num_eq(head(r), 0):
        return head(tail(r))
    else:
        return None

# A failed unix-connect conflates several errors. Also require the trusted inode to have no
# bound socket in the kernel table (including a daemon that has bound but not called listen).
# !caps: !exec
def xac_reap_stale_daemon_sock(sock: str, socket_id: str) -> bool:
    cmd = ("set -eu; PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "[ -S \"$1\" ] && [ ! -L \"$1\" ] && [ -w \"$1\" ] || exit 1; " + "[ \"$(st '%u' -- \"$1\")\" = \"$(id -u)\" ] || exit 1; " + "paths=$(awk 'NR>1 && index($0,\"alien.sock\") && NF>=8 {for(i=0;i<7;i++) sub(/^[^[:space:]]+[[:space:]]+/,\"\"); print}' /proc/net/unix) || exit 1; " + "while IFS= read -r p; do case \"$p\" in " + "/*) if [ \"$p\" = \"$1\" ] || [ \"$p\" -ef \"$1\" ]; then exit 1; fi ;; " + "alien.sock|*/alien.sock) exit 1 ;; esac; done <<EOF\n$paths\nEOF\n" + "[ \"$(st '%d:%i:%u:%f' -- \"$1\")\" = \"$2\" ] && [ ! -L \"$1\" ] && [ -S \"$1\" ] && rm -- \"$1\"")
    ex = sys_exec(["/bin/sh", "-c", cmd, "_", sock, xac_trim(socket_id)], "")
    return al_bool(al_num_eq(head(ex), 0))

# Under the start lock, reuse a matching daemon or replace only a confirmed stale socket.
# !caps: (!fs !exec)
def xac_daemon_start_locked(ddir: str, sock: str, pidfile: str, compiler: str, fingerprint: str) -> XacResult[Any]:
    sock_st = xac_check_daemon_sock(ddir, sock)
    if al_equal(sock_st, "untrusted"):
        return cons(None, "untrusted daemon socket ownership or symlink")
    elif al_equal(sock_st, "missing"):
        return xac_launch_daemon(ddir, sock, pidfile, compiler, fingerprint)
    else:
        socket_id = xac_daemon_socket_id(sock)
        reply = xac_ux_rpc_control(sock, "(identity)")
        if al_truthy(xac_daemon_identity_matches_p(reply, fingerprint)):
            return cons(True, None)
        elif ((head(reply) is None) and
            al_equal(tail(reply), "daemon not running") and
            al_truthy(socket_id) and
            al_truthy(xac_reap_stale_daemon_sock(sock, socket_id))):
            return xac_launch_daemon(ddir, sock, pidfile, compiler, fingerprint)
        else:
            return cons(None, "daemon identity mismatch or daemon unresponsive (use --daemon-stop before retrying)")

# Handle --daemon-start: validate AF_UNIX sun_path length, acquire start lock, launch daemon, and report status.
# !caps: (!io !fs !exec !try)
def xac_do_daemon_start(opts: XacOpts, self_dir: str, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "daemon-start", e, 1, t0)), (compiler(xac_resolve_compiler(opts, self_dir)))(ddir(xac_resolve_daemon_dir(opts, True))), (
        lambda fingerprint:
            (
                lambda sock:
                    (
                        lambda pidfile:
                            (
                                lambda lockdir:
                                    (xac_err_opts(opts, "daemon-start", ("daemon socket path is " + str(al_len(sock)) + " bytes, over the 107-byte AF_UNIX sun_path limit: " + sock + " -- pass a shorter --daemon-dir or a shorter XDG_RUNTIME_DIR"), 1, t0) if (al_len(sock) > 107) else (xac_err_opts(opts, "daemon-start", "could not fingerprint compiler", 1, t0) if (fingerprint is None) else (xac_err_opts(opts, "daemon-start", "timeout waiting for daemon start lock", 1, t0) if (not al_truthy(xac_acquire_start_lock(lockdir, 100))) else (
                                        lambda res:
                                            (xac_release_start_lock(lockdir), (
                                                xac_emit_daemon_start_ok(opts, xac_read_trusted_pid(pidfile), sock, ddir, t0)
                                                if al_truthy(head(res))
                                                else xac_err_opts(opts, "daemon-start", tail(res), 1, t0)
                                            ))[-1]
                                    )(xac_daemon_start_locked(ddir, sock, pidfile, compiler, fingerprint)))))
                            )(xac_path_join(ddir, "start.lock"))
                    )(xac_path_join(ddir, "daemon.pid"))
            )(xac_path_join(ddir, "alien.sock"))
    )(xac_compiler_fingerprint(compiler)))

# Confirm /proc/<pid>/cmdline is the managed daemon on this socket before waiting for exit or sending SIGTERM.
# !caps: !exec
def xac_stop_managed_daemon(pid_str: str, sock: str) -> bool:
    pid = xac_parse_uint(pid_str)
    return (
        (
            (
                lambda sh_cmd:
                    (
                        lambda ex:
                            al_bool(al_num_eq(head(ex), 0))
                    )(sys_exec(["/bin/sh", "-c", sh_cmd, "_", pid_str, sock], ""))
            )(("PATH=/usr/bin:/bin; " + "is_daemon() { ALIEN_DAEMON_SOCKET=\"$2\" awk 'BEGIN {RS=\"\\0\"} " + "NR==2 {a=$0} NR==3 {b=$0} NR==4 {c=$0} NR==5 {d=$0} " + "END {exit !(NR==5 && a==\"--call\" && b==\"xa-unix-daemon-serve-air\" && c==\"--arg\" && d==ENVIRON[\"ALIEN_DAEMON_SOCKET\"])}' \"/proc/$1/cmdline\" 2>/dev/null; }; " + "wait_daemon() { i=0; while is_daemon \"$1\" \"$2\"; do " + "[ \"$i\" -lt 15 ] || return 1; sleep 0.02; i=$((i+1)); done; }; " + "is_daemon \"$1\" \"$2\" || exit 1; " + "wait_daemon \"$1\" \"$2\" || { is_daemon \"$1\" \"$2\" && kill \"$1\" 2>/dev/null; wait_daemon \"$1\" \"$2\"; }"))
            if (pid > 1)
            else None
        )
        if al_truthy(pid)
        else None
    )

# Under the start lock, send (quit), stop any managed daemon process, and unlink pidfile and socket.
# !caps: (!fs !exec)
def xac_daemon_stop_locked(ddir: str, sock: str, pidfile: str) -> XacResult[Any]:
    sock_st = xac_check_daemon_sock(ddir, sock)
    if al_equal(sock_st, "untrusted"):
        return cons(None, "untrusted daemon socket ownership or symlink")
    else:
        pid = xac_read_trusted_pid(pidfile)
        reply = (xac_ux_rpc_control(sock, "(quit)") if al_equal(sock_st, "ok") else None)
        managed_stopped = xac_stop_managed_daemon(pid, sock)
        if (al_truthy(managed_stopped) or
            al_equal(xac_check_daemon_sock(ddir, sock), "missing") or
            (al_truthy(reply) and (head(reply) is None) and al_equal(tail(reply), "daemon not running"))):
            sys_unlink(pidfile)
            sys_unlink(sock)
            return cons(True, None)
        else:
            return cons(None, "daemon did not stop before the RPC deadline")

# Handle --daemon-stop: lock the daemon directory, shut down the managed daemon cleanly, and report result.
# !caps: (!io !fs !exec !try)
def xac_do_daemon_stop(opts: XacOpts, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "daemon-stop", e, 1, t0)), (ddir(xac_resolve_daemon_dir(opts, None)))(), (
        lambda sock:
            (
                lambda pidfile:
                    (
                        lambda lockdir:
                            (
                                lambda locked:
                                    (
                                        lambda res:
                                            (
                                                lambda ms:
                                                    ((xac_release_start_lock(lockdir) if al_truthy(locked) else None), (
                                                        xac_err_opts(opts, "daemon-stop", tail(res), 1, t0)
                                                        if (head(res) is None)
                                                        else ((
                                                            print(bytes_concat(["{\"ok\":true,\"stage\":\"daemon-stop\",\"dir\":", xac_json_str(ddir), ",\"ms\":", ms, "}"]))
                                                            if al_truthy(opts.get("json"))
                                                            else print(("Daemon stopped (dir=" + ddir + ") in " + ms + " ms"))
                                                        ), 0)[-1]
                                                    ))[-1]
                                            )(xac_format_ms((sys_time_ns() - t0)))
                                    )((xac_daemon_stop_locked(ddir, sock, pidfile) if al_truthy(locked) else (cons(True, None) if (xac_try_stat(ddir) is None) else cons(None, "timeout waiting for daemon start lock"))))
                            )((xac_acquire_start_lock(lockdir, 100) if al_truthy(xac_try_stat(ddir)) else None))
                    )(xac_path_join(ddir, "start.lock"))
            )(xac_path_join(ddir, "daemon.pid"))
    )(xac_path_join(ddir, "alien.sock")))

# Handle --daemon-status: verify socket ownership, probe (ping), and report running/stopped status.
# !caps: (!io !fs !net !exec !try)
def xac_do_daemon_status(opts: XacOpts, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "daemon-status", e, 1, t0)), (ddir(xac_resolve_daemon_dir(opts, None)))(), (
        lambda sock:
            (
                lambda sock_st:
                    (
                        xac_err_opts(opts, "daemon-status", "untrusted daemon socket ownership or symlink", 1, t0)
                        if al_equal(sock_st, "untrusted")
                        else (
                            lambda r:
                                (
                                    lambda running:
                                        ((
                                            print(
                                                bytes_concat(
                                                    [
                                                        "{\"ok\":true,\"stage\":\"daemon-status\",\"running\":",
                                                        ("true" if al_truthy(running) else "false"),
                                                        ",\"sock\":",
                                                        xac_json_str(sock),
                                                        ",\"dir\":",
                                                        xac_json_str(ddir),
                                                        "}"
                                                    ]
                                                )
                                            )
                                            if al_truthy(opts.get("json"))
                                            else (
                                                print(("Daemon running (sock=" + sock + ", dir=" + ddir + ")"))
                                                if al_truthy(running)
                                                else print(("Daemon stopped (dir=" + ddir + ")"))
                                            )
                                        ), 0)[-1]
                                )((al_equal(tail(r), "PONG") if al_truthy(head(r)) else None))
                        )((xac_ux_rpc_control(sock, "(ping)") if al_equal(sock_st, "ok") else cons(None, "missing")))
                    )
            )(xac_check_daemon_sock(ddir, sock))
    )(xac_path_join(ddir, "alien.sock")))

# True when .gitattributes exists via lstat but is a symlink or not a regular file.
# !caps: (!fs-ro !try)
def xac_gitattributes_unsafe_p() -> bool:
    st = xac_try_lstat(".gitattributes")
    return (al_bool((not (st is None))) and al_bool((not al_num_eq((nth(2, st) & 61440), 32768))))

# The new content is built in a fresh O_EXCL temp file (mktemp) in the same directory and
# rename(2)d over .gitattributes, so a symlink/hardlink swapped in at .gitattributes is
# replaced, never written through.  Preserves the original mode; refuses a read-only file.
# Returns the sys-exec result (rc out err); rc 0 = success.
# !caps: !exec
def xac_ensure_gitattributes(attr_line: str) -> list[Any]:
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("PATH=/usr/bin:/bin; " + xac_sh_portable_fns() + "if [ -L .gitattributes ]; then exit 1; fi; if [ -e .gitattributes ] && grep -qxF -- \"$1\" .gitattributes 2>/dev/null; then exit 0; fi; if [ -e .gitattributes ] && [ ! -w .gitattributes ]; then echo \".gitattributes is not writable\" >&2; exit 1; fi; t=$(mktemp ./.gitattributes.XXXXXX) || exit 1; if [ -f .gitattributes ]; then cat .gitattributes > \"$t\" || { rm -f \"$t\"; exit 1; }; if [ -s \"$t\" ] && [ \"$(tail -c 1 \"$t\" | od -An -tx1 | tr -d ' ')\" != 0a ]; then printf '\\n' >> \"$t\"; fi; fi; printf '%s\\n' \"$1\" >> \"$t\" && { if [ -f .gitattributes ]; then cp_mode .gitattributes \"$t\"; else chmod -- 644 \"$t\"; fi; } && mv_t \"$t\" .gitattributes || { rm -f \"$t\"; exit 1; }"),
            "_",
            attr_line
        ],
        ""
    )
    return ex

# Check whether the current working directory is inside a Git work tree.
# !caps: !exec
def xac_in_git_work_tree_p() -> bool:
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; [ \"$(git rev-parse --is-inside-work-tree 2>/dev/null)\" = true ]"
        ],
        ""
    )
    return al_bool(al_num_eq(nth(0, ex), 0))

# Handle --setup-git-diff: configure diff.alien.textconv with a canonical render path and safely update .gitattributes.
# !caps: (!io !fs !exec !try)
def xac_do_setup_git_diff(opts: XacOpts, self_dir: str, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "setup-git-diff", e, 1, t0)), (render_bin0(xac_resolve_render_bin(opts, self_dir)))(), (
        lambda render_bin:
            (
                lambda lang:
                    (
                        lambda textconv:
                            (
                                lambda attr_line:
                                    (
                                        lambda dry:
                                            (xac_err_opts(opts, "setup-git-diff", ("refusing to store a non-absolute render path in git config: " + render_bin0), 1, t0) if ((render_bin is None) or (not al_truthy(xac_abs_path_p(render_bin)))) else (xac_err_opts(opts, "setup-git-diff", ".gitattributes is a symlink or not a regular file; refusing to modify it", 1, t0) if al_truthy(xac_gitattributes_unsafe_p()) else (xac_err_opts(opts, "setup-git-diff", "not inside a git work tree (run --setup-git-diff from within a git repository); nothing was written", 1, t0) if ((not al_truthy(dry)) and (not al_truthy(xac_in_git_work_tree_p()))) else ((
                                                lambda ms:
                                                    ((
                                                        print(
                                                            bytes_concat(
                                                                [
                                                                    "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":true,\"lang\":",
                                                                    xac_json_str(lang),
                                                                    ",\"config_key\":\"diff.alien.textconv\"",
                                                                    ",\"textconv\":",
                                                                    xac_json_str(textconv),
                                                                    ",\"attr\":",
                                                                    xac_json_str(attr_line),
                                                                    ",\"ms\":",
                                                                    ms,
                                                                    "}"
                                                                ]
                                                            )
                                                        )
                                                        if al_truthy(opts.get("json"))
                                                        else (print(("Would run: git config diff.alien.textconv \"" + textconv + "\"")), print(("Would ensure .gitattributes contains: " + attr_line)))[-1]
                                                    ), 0)[-1]
                                            )(xac_format_ms((sys_time_ns() - t0))) if al_truthy(dry) else (
                                                lambda ga:
                                                    (
                                                        xac_err_opts(opts, "setup-git-diff", xac_pick_err_msg(nth(1, ga), nth(2, ga), "failed to update .gitattributes"), 1, t0)
                                                        if (not al_num_eq(nth(0, ga), 0))
                                                        else (
                                                            lambda ex:
                                                                (
                                                                    lambda rc:
                                                                        (
                                                                            lambda out:
                                                                                (
                                                                                    lambda err:
                                                                                        (
                                                                                            xac_err_opts(opts, "setup-git-diff", xac_pick_err_msg(out, err, "git config diff.alien.textconv failed"), xac_norm_rc(rc), t0)
                                                                                            if (not al_num_eq(rc, 0))
                                                                                            else (
                                                                                                lambda ms:
                                                                                                    ((
                                                                                                        print(
                                                                                                            bytes_concat(
                                                                                                                [
                                                                                                                    "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":false,\"lang\":",
                                                                                                                    xac_json_str(lang),
                                                                                                                    ",\"config_key\":\"diff.alien.textconv\"",
                                                                                                                    ",\"textconv\":",
                                                                                                                    xac_json_str(textconv),
                                                                                                                    ",\"attr\":",
                                                                                                                    xac_json_str(attr_line),
                                                                                                                    ",\"ms\":",
                                                                                                                    ms,
                                                                                                                    "}"
                                                                                                                ]
                                                                                                            )
                                                                                                        )
                                                                                                        if al_truthy(opts.get("json"))
                                                                                                        else (print(("Configured git diff.alien.textconv -> " + textconv)), print(("Ensured .gitattributes contains: " + attr_line)))[-1]
                                                                                                    ), 0)[-1]
                                                                                            )(xac_format_ms((sys_time_ns() - t0)))
                                                                                        )
                                                                                )(nth(2, ex))
                                                                        )(nth(1, ex))
                                                                )(nth(0, ex))
                                                        )(sys_exec(["git", "config", "diff.alien.textconv", textconv], ""))
                                                    )
                                            )(xac_ensure_gitattributes(attr_line))))))
                                    )(al_bool((not (opts.get("dry-run") is None))))
                            )("*.aln diff=alien")
                    )((xac_sh_quote(render_bin) + " --lang " + xac_sh_quote(lang) + " --file"))
            )(opts.get("setup-git-diff"))
    )(xac_realpath(render_bin0)))

# Reject --caps and --check-contracts when invoked in a mode that does not enforce them.
def xac_unsupported_sec_flags_err(opts: XacOpts, mode: str) -> Any:
    if (not (opts.get("caps") is None)):
        return (mode + " does not support --caps")
    elif al_truthy(opts.get("check-contracts")):
        return (mode + " does not support --check-contracts")
    else:
        return None

# Reject compiler flags (--caps, --check-contracts, --no-typecheck, -O2, --shake, --profile, --trace) unsupported by
# XAO linker mode (AIR XAO7 objects for x86-64 or aarch64-linux).
def xac_unsupported_xao_flags_err(opts: XacOpts, mode: str) -> Any:
    sec_err = xac_unsupported_sec_flags_err(opts, mode)
    if (not (sec_err is None)):
        return sec_err
    elif al_truthy(opts.get("no-typecheck")):
        return (mode + " does not support --no-typecheck")
    elif al_truthy(opts.get("strict-types")):
        return (mode + " does not support --strict-types")
    elif al_truthy(opts.get("o2")):
        return (mode + " does not support -O2")
    elif al_truthy(opts.get("shake")):
        return (mode + " does not support --shake")
    elif al_truthy(opts.get("profile")):
        return (mode + " does not support --profile / --profile-json")
    elif (not (opts.get("trace") is None)):
        return (mode + " does not support --trace")
    else:
        return None

# Build the Alien expression that unpacks validated --args and appends optional --file-arg/--aln-file-arg values.
def xac_sjit_args_expr(farg_snap: Any, has_lfarg: bool) -> str:
    e0 = "(if (and (pairp raw-args) (null (cdr raw-args)) (let ((a0 (car raw-args))) (or (null a0) (and (pairp a0) (xac-proper-list-p a0))))) (car raw-args) (error \"invalid --args: expected single proper list\"))"
    e1 = (
        e0
        if (farg_snap is None)
        else ("(append " + e0 + " (list (read-file " + xac_lisp_str(farg_snap) + ")))")
    )
    e2 = (e1 if (has_lfarg is None) else ("(append " + e1 + " (list lfval))"))
    return e2

# Generate the temporary Alien driver module invoking xa-jit-sandbox or xa-jit-sandbox-isolated (Tier-2 seccomp).
def xac_sjit_driver_src(farg_snap: Any, has_lfarg: bool, fn_name: str, caps_str: str, max_bytes: str, max_steps: str, timeout_ms: str, safe_jit: bool) -> str:
    args_expr = xac_sjit_args_expr(farg_snap, has_lfarg)
    hdr = ("(xac-safe-jit-run b c r)" if (al_truthy(safe_jit) and al_truthy(has_lfarg)) else ("(xac-safe-jit-run b r)" if al_truthy(safe_jit) else ("(xac-safe-jit-run a b c r)" if al_truthy(has_lfarg) else "(xac-safe-jit-run a b r)")))
    prog_param = ("(src-str str)" if al_truthy(safe_jit) else "(forms (list a))")
    params = (
        ("(" + prog_param + " (raw-args (list (list b))) (lfval (list c)))")
        if al_truthy(has_lfarg)
        else ("(" + prog_param + " (raw-args (list (list b))))")
    )
    caps_ann = ("!jit" if (farg_snap is None) else "(!jit !fs-ro)")
    sb_call = (
        ("(xa-jit-sandbox-isolated src-str " + xac_lisp_str(fn_name) + " args \"none\" " + max_bytes + " " + max_steps + " " + timeout_ms + ")")
        if al_truthy(safe_jit)
        else ("(xa-jit-sandbox forms " + xac_lisp_str(fn_name) + " args " + xac_lisp_str(caps_str) + " " + max_bytes + " " + max_steps + ")")
    )
    return bytes_concat(
        [
            "(def (xac-proper-list-p a) ((xs (list a))) -> bool\n",
            "  (if (null xs) t (let ((tl (cdr xs))) (if (null tl) t (if (pairp tl) (xac-proper-list-p tl) nil)))))\n",
            "(def ",
            hdr,
            " ",
            params,
            " -> r ",
            caps_ann,
            "\n",
            "  (let* ((args ",
            args_expr,
            ")\n",
            "         (res ",
            sb_call,
            "))\n",
            "    (if (and (vecp res) (fx>= (len res) 2) (eq (at res 0) 'ok))\n",
            "      (at res 1)\n",
            "      (let ((emsg (if (and (vecp res) (fx>= (len res) 2)) (at res 1) \"sandbox execution failed\")))\n",
            "        (error (if (stringp emsg) emsg (format-sexp emsg)))))))\n"
        ]
    )

# Report whether the host kernel runs natively on AArch64 (`uname -m` is aarch64 or arm64).
# !caps: !exec
def xac_jit_host_a64_p() -> bool:
    ex = sys_exec(["uname", "-m"], "")
    m = (xac_trim(nth(1, ex)) if al_num_eq(nth(0, ex), 0) else "")
    return (al_equal(m, "aarch64") or al_equal(m, "arm64"))

# Report whether the host OS kernel is Darwin (`uname -s` is Darwin).
# !caps: !exec
def xac_host_darwin_p() -> bool:
    ex = sys_exec(["uname", "-s"], "")
    s = (xac_trim(nth(1, ex)) if al_num_eq(nth(0, ex), 0) else "")
    return al_equal(s, "Darwin")

# Report whether this CLI runs on a macOS Apple Silicon host: a zero-fork stat of the macOS SystemVersion.plist
# gates the `uname -sm` check, so a Linux host only pays one failed stat and never forks.
# !caps: (!fs-ro !exec !try)
def xac_host_macos_arm64_p() -> bool:
    return (
        (
            lambda ex:
                (al_bool(al_num_eq(nth(0, ex), 0)) and al_equal(xac_trim(nth(1, ex)), "Darwin arm64"))
        )(sys_exec(["uname", "-sm"], ""))
        if al_truthy(xac_regular_file_p("/System/Library/CoreServices/SystemVersion.plist"))
        else None
    )

# True when opts describe a source build (a --file/--aln-manifest input with no non-compile mode such as --fmt,
# --lean, --verify, --emit-air or --jit-aln), the only invocations whose default target follows the host.
# local
def xac_source_build_p(opts: XacOpts) -> bool:
    return (
        (al_bool((not (opts.get("file") is None))) or al_bool((not (opts.get("manifest") is None)))) and
        (al_bool((opts.get("help") is None)) and al_bool((xac_active_non_compile_flag(opts) is None)))
    )

# Native macOS Apple Silicon host defaults: a source build without --target targets aarch64-apple-darwin, and an
# aarch64-apple-darwin build links through host clang: --bin/--out-elf <path> becomes --link-exe <path>, and a build
# without any output flag links a private temporary executable (`darwin-tmp-link`; run under --run or --acr, then
# removed). Linux hosts and explicit non-Darwin targets keep their options unchanged.
# !caps: (!fs-ro !exec !try)
def xac_host_darwin_opts(opts: XacOpts) -> XacOpts:
    tgt = opts.get("target")
    if ((not al_truthy(xac_source_build_p(opts))) or
        (not ((tgt is None) or al_equal(tgt, "aarch64-apple-darwin"))) or
        (not al_truthy(xac_host_macos_arm64_p()))):
        return opts
    else:
        o1 = (map_put(opts, "target", "aarch64-apple-darwin") if (tgt is None) else opts)
        if al_truthy(o1.get("lib")):
            return o1
        elif ((not (o1.get("bin") is None)) and al_num_eq(xac_output_mode_count(o1), 1)):
            return map_put(map_del(o1, "bin"), "link-exe", o1.get("bin"))
        elif al_num_eq(xac_output_mode_count(o1), 0):
            return map_put(o1, "darwin-tmp-link", True)
        else:
            return o1

# Apply `xac-host-darwin-opts` to a successful option parse, passing parse errors through unchanged.
# !caps: (!fs-ro !exec !try)
def xac_host_darwin_result(r: XacResult[Any]) -> XacResult[Any]:
    if al_truthy(head(r)):
        return cons(True, xac_host_darwin_opts(tail(r)))
    else:
        return r

# Validate a PATH-discovered helper before exec: absolute, regular, executable and free of control characters, then
# `chk_hit`: neither it nor its directory is world-writable, every ancestor of the path and of its readlink -f target
# passes `anc_ok`, and entries under $HOME are owned by the current user.
# !caps: (!fs-ro !exec !try)
def xac_jit_safe_exec_p(path: Any) -> bool:
    if ((not stringp(path)) or
        (not al_truthy(xac_abs_path_p(path))) or
        (not al_truthy(xac_regular_file_p(path))) or
        (not al_truthy(xac_executable_p(path))) or
        al_truthy(xac_has_bad_path_ctrl_p(path))):
        return None
    else:
        return al_bool(al_num_eq(nth(0, sys_exec(["/bin/sh", "-c", (xac_sh_trust_fns() + "; chk_hit \"$1\""), "_", path], "")), 0))

# Locate one qemu binary: a system bin dir or verified ~/.local/bin first, else the first vetted absolute-$PATH hit
# (`path_hit`) that also passes `xac-jit-safe-exec-p`; nil when absent or unsafe.
# !caps: (!fs-ro !exec !try)
def xac_jit_find_qemu_one(name: str) -> Any:
    q1 = xac_resolve_ext_bin(name)
    if (al_truthy(xac_abs_path_p(q1)) and
        al_truthy(xac_regular_file_p(q1)) and
        al_truthy(xac_executable_p(q1))):
        return q1
    else:
        ex = sys_exec(["/bin/sh", "-c", (xac_sh_trust_fns() + "; path_hit \"$1\""), "_", name], "")
        q2 = (nth(1, ex) if al_num_eq(nth(0, ex), 0) else None)
        if al_truthy(xac_jit_safe_exec_p(q2)):
            return q2
        else:
            return None

# Locate qemu-aarch64 (or qemu-aarch64-static) used to run AArch64 compiler binaries on non-AArch64 hosts.
# !caps: (!fs-ro !exec !try)
def xac_jit_find_qemu() -> Any:
    q1 = xac_jit_find_qemu_one("qemu-aarch64")
    if (not (q1 is None)):
        return q1
    else:
        return xac_jit_find_qemu_one("qemu-aarch64-static")

# Read a little-endian u16 at `off` of a raw byte string.
def xac_jit_u16_at(raw, off: int) -> int:
    return (al_at(raw, off) | al_wrap((al_at(raw, al_wrap((off + 1))) << 8)))

# Read a little-endian u64 at `off`, returning -1 for values >= 2^60 (never valid ELF offsets or sizes here).
def xac_jit_u64_at(raw, off: int) -> int:
    lo = bytes_u32_at(raw, off)
    hi = bytes_u32_at(raw, al_wrap((off + 4)))
    if (hi < 268435456):
        return al_wrap((lo + al_wrap((hi << 32))))
    else:
        return -1

# Round a note field size up to the ELF 4-byte note alignment.
def xac_jit_align4(n: int) -> int:
    r = (n & 3)
    if al_num_eq(r, 0):
        return n
    else:
        return al_wrap((n + al_wrap((4 - r))))

# Collect `(file-start . file-end)` ranges of non-empty PT_LOAD segments, or 'invalid when any PT_LOAD lies
# outside the file or has memsz < filesz.
def xac_jit_collect_loads(raw, flen: int, phoff: int, i: int, phnum: int, acc):
    if (i >= phnum):
        return acc
    else:
        ph = al_wrap((phoff + al_wrap((i * 56))))
        pty = bytes_u32_at(raw, ph)
        if al_num_eq(pty, 1):
            poff = xac_jit_u64_at(raw, al_wrap((ph + 8)))
            pfsz = xac_jit_u64_at(raw, al_wrap((ph + 32)))
            pmsz = xac_jit_u64_at(raw, al_wrap((ph + 40)))
            if ((poff < 0) or (pfsz < 0) or (pmsz < pfsz) or (poff > flen) or (pfsz > al_wrap((flen - poff)))):
                return sym("invalid")
            else:
                return xac_jit_collect_loads(raw, flen, phoff, al_wrap((i + 1)), phnum, (cons(cons(poff, al_wrap((poff + pfsz))), acc) if (pfsz > 0) else acc))
        else:
            return xac_jit_collect_loads(raw, flen, phoff, al_wrap((i + 1)), phnum, acc)

# True iff the file range [lo, hi) lies entirely inside one collected PT_LOAD range.
def xac_jit_in_loads_p(lo: int, hi: int, loads) -> bool:
    if (loads is None):
        return None
    elif ((lo >= head(head(loads))) and (hi <= tail(head(loads)))):
        return True
    else:
        return xac_jit_in_loads_p(lo, hi, tail(loads))

# Walk the ELF notes in [pos, end) for the `ALIEN_AIR_1` JIT capability note (type 0x41495201) whose descriptor
# matches the ELF machine: 'm4b-x64-jit (EM_X86_64) or 'a64-air-jit (EM_AARCH64); nil if none is present.
def xac_jit_scan_note_entries(raw, pos: int, end: int, emach: int) -> Any:
    if (al_wrap((pos + 12)) > end):
        return None
    else:
        nsz = bytes_u32_at(raw, pos)
        dsz = bytes_u32_at(raw, al_wrap((pos + 4)))
        nty = bytes_u32_at(raw, al_wrap((pos + 8)))
        if ((nsz > 1024) or (dsz > 4096)):
            return None
        else:
            npad = xac_jit_align4(nsz)
            dpad = xac_jit_align4(dsz)
            nxt = al_wrap((al_wrap((pos + 12)) + al_wrap((npad + dpad))))
            if ((nxt <= pos) or (nxt > end)):
                return None
            elif (al_num_eq(nty, 1095324161) and
                al_num_eq(nsz, 12) and
                al_num_eq(dsz, 16) and
                al_equal(al_sub(raw, al_wrap((pos + 12)), al_wrap((pos + 24))), ("ALIEN_" + "AIR_1" + bytes_byte(0)))):
                desc = al_sub(raw, al_wrap((pos + 24)), al_wrap((pos + 40)))
                if (al_num_eq(emach, 62) and al_equal(desc, ("M4B_X64_" + "JIT_V01" + bytes_byte(0)))):
                    return sym("m4b-x64-jit")
                elif (al_num_eq(emach, 183) and al_equal(desc, ("A64_AIR_" + "JIT_V01" + bytes_byte(0)))):
                    return sym("a64-air-jit")
                else:
                    return xac_jit_scan_note_entries(raw, nxt, end, emach)
            else:
                return xac_jit_scan_note_entries(raw, nxt, end, emach)

# Scan every PT_NOTE program header lying inside a PT_LOAD segment for the AIR JIT capability note.
def xac_jit_scan_note_phdrs(raw, flen: int, phoff: int, i: int, phnum: int, loads, emach: int) -> Any:
    if (i >= phnum):
        return None
    else:
        ph = al_wrap((phoff + al_wrap((i * 56))))
        pty = bytes_u32_at(raw, ph)
        if al_num_eq(pty, 4):
            poff = xac_jit_u64_at(raw, al_wrap((ph + 8)))
            pfsz = xac_jit_u64_at(raw, al_wrap((ph + 32)))
            pmsz = xac_jit_u64_at(raw, al_wrap((ph + 40)))
            hit = (
                xac_jit_scan_note_entries(raw, poff, al_wrap((poff + pfsz)), emach)
                if ((poff >= 64) and
                    (pfsz >= 12) and
                    (pfsz <= 65536) and
                    (pmsz >= pfsz) and
                    (poff <= flen) and
                    (pfsz <= al_wrap((flen - poff))) and
                    al_truthy(xac_jit_in_loads_p(poff, al_wrap((poff + pfsz)), loads)))
                else None
            )
            if (not (hit is None)):
                return hit
            else:
                return xac_jit_scan_note_phdrs(raw, flen, phoff, al_wrap((i + 1)), phnum, loads, emach)
        else:
            return xac_jit_scan_note_phdrs(raw, flen, phoff, al_wrap((i + 1)), phnum, loads, emach)

# Structurally inspect a static ELF64 LE executable (ET_EXEC, EV_CURRENT, 64-byte header) and return (e_machine .
# note-kind) where note-kind is the AIR JIT capability found via PT_NOTE (or nil); (0 . nil) for unreadable, non-ELF
# or malformed files. Marker bytes appended to a file or stored in user data never count: only a bounded PT_NOTE
# inside a PT_LOAD does.
# !caps: (!fs-ro !try)
def xac_jit_inspect_bin(path: str) -> tuple[int, Any]:
    if ((not al_truthy(xac_regular_file_p(path))) or (xac_file_size(path) > 268435456)):
        return cons(0, None)
    else:
        tr = xa_try((lambda : mmap_file(path)))
        if (vecp(tr) and (al_len(tr) >= 2) and al_eq(al_at(tr, 0), sym("ok"))):
            raw = al_at(tr, 1)
            flen = (al_len(raw) if stringp(raw) else 0)
            if ((flen >= 64) and
                al_num_eq(al_at(raw, 0), 127) and
                al_num_eq(al_at(raw, 1), 69) and
                al_num_eq(al_at(raw, 2), 76) and
                al_num_eq(al_at(raw, 3), 70) and
                al_num_eq(al_at(raw, 4), 2) and
                al_num_eq(al_at(raw, 5), 1) and
                al_num_eq(al_at(raw, 6), 1)):
                etype = xac_jit_u16_at(raw, 16)
                emach = xac_jit_u16_at(raw, 18)
                phoff = xac_jit_u64_at(raw, 32)
                phent = xac_jit_u16_at(raw, 54)
                phnum = xac_jit_u16_at(raw, 56)
                if (al_num_eq(etype, 2) and
                    al_num_eq(bytes_u32_at(raw, 20), 1) and
                    al_num_eq(xac_jit_u16_at(raw, 52), 64) and
                    al_num_eq(phent, 56) and
                    (phnum >= 1) and
                    (phnum <= 128) and
                    (phoff >= 64) and
                    (phoff <= flen) and
                    (al_wrap((phnum * 56)) <= al_wrap((flen - phoff)))):
                    loads = xac_jit_collect_loads(raw, flen, phoff, 0, phnum, None)
                    if (al_eq(loads, sym("invalid")) or (loads is None)):
                        return cons(0, None)
                    else:
                        return cons(emach, xac_jit_scan_note_phdrs(raw, flen, phoff, 0, phnum, loads, emach))
                else:
                    return cons(0, None)
            else:
                return cons(0, None)
        else:
            return cons(0, None)

# Resolve the JIT compiler: an explicit --compiler wins; otherwise prefer an `alt-name` build (e.g.
# alien-compiler-a64) next to the CLI's real executable, or on an absolute $PATH entry when it passes
# `xac-jit-safe-exec-p`, before the default alien-compiler.
# !caps: (!fs-ro !exec !try)
def xac_jit_resolve_comp_for(opts: XacOpts, self_dir: str, alt_name: Any) -> XacResult[str]:
    if ((opts.get("compiler") is None) and stringp(alt_name)):
        sib = xac_probe_exec(xac_join_all(xac_real_self_dir(self_dir), [alt_name]))
        hit = (
            (lambda ph: (ph if al_truthy(xac_jit_safe_exec_p(ph)) else None))(xac_which(alt_name))
            if (sib is None)
            else sib
        )
        if (hit is None):
            return xac_resolve_compiler(opts, self_dir)
        else:
            return cons(True, hit)
    else:
        return xac_resolve_compiler(opts, self_dir)

# Absolute, symlink-resolved form of a compiler path for running it under qemu-aarch64, whose option parser would
# otherwise take a relative path such as `-x/comp` for a flag; the path itself when it cannot be resolved.
# !caps: (!fs-ro !try)
def xac_jit_abs_comp(comp: str) -> str:
    rp = xac_realpath(comp)
    if (stringp(rp) and al_truthy(xac_abs_path_p(rp))):
        return rp
    else:
        return comp

# Resolve how to run a --jit-aln compiler as (exec-prefix . compiler): AArch64 targets need an AArch64 AIR binary
# carrying the A64 JIT note (through qemu-aarch64 off-host); x86-64 needs a compiler carrying the M4B x86-64 JIT note.
# !caps: (!fs-ro !exec !try)
def xac_jit_resolve_runner(opts: XacOpts, self_dir: str) -> XacResult[Any]:
    if al_truthy(xac_a64_target_p(opts)):
        host_a64 = xac_jit_host_a64_p()
        qbin = (None if al_truthy(host_a64) else xac_jit_find_qemu())
        if ((not al_truthy(host_a64)) and (qbin is None)):
            return cons(None, "--jit-aln --target aarch64-linux requires qemu-aarch64 on this host (not found)")
        else:
            cr = xac_jit_resolve_comp_for(opts, self_dir, "alien-compiler-a64")
            if (head(cr) is None):
                return cr
            else:
                comp = tail(cr)
                info = xac_jit_inspect_bin(comp)
                if al_eq(tail(info), sym("a64-air-jit")):
                    if (qbin is None):
                        return cons(True, cons(None, comp))
                    else:
                        return cons(True, cons([qbin], xac_jit_abs_comp(comp)))
                elif al_num_eq(head(info), 183):
                    return cons(
                        None,
                        ("--jit-aln --target aarch64-linux requires a JIT-capable AArch64 AIR compiler binary (missing A64 AIR JIT ELF note in: " + comp + ")")
                    )
                else:
                    return cons(
                        None,
                        ("--jit-aln --target aarch64-linux requires an AArch64 AIR compiler binary (pass --compiler <aarch64-compiler>; got non-AArch64 binary: " + comp + ")")
                    )
    else:
        cr = xac_resolve_compiler(opts, self_dir)
        if (head(cr) is None):
            return cr
        else:
            comp = tail(cr)
            if al_eq(tail(xac_jit_inspect_bin(comp)), sym("m4b-x64-jit")):
                return cons(True, cons(None, comp))
            else:
                return cons(
                    None,
                    ("--jit-aln requires a JIT-capable x86-64 compiler binary (missing M4B x86-64 JIT ELF note in: " + comp + ")")
                )

# Snapshot inputs into a private temp dir, execute the generated Tier-1/Tier-2 JIT sandbox driver (behind `exec-pfx`,
# e.g. qemu-aarch64, when non-nil), and format output.
# !caps: (!io !fs !exec !try)
def xac_sjit_run_driver(opts: XacOpts, exec_pfx: XacStrList, compiler: str, jit_path: str, io_pack: list[Any], fn_name: str, caps_str: str, max_bytes: str, max_steps: str, timeout_ms: str, safe_jit: bool, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "jit", e, 1, t0)), tmp_dir(xac_mktemp_dir("xa_cli_sjit"))(), (
        lambda input_path:
            (
                lambda driver_path:
                    (
                        lambda src:
                            (
                                lambda args_src:
                                    (
                                        lambda args_body:
                                            (
                                                lambda farg_data:
                                                    (
                                                        lambda lfarg_data:
                                                            (
                                                                lambda wrapped_args:
                                                                    (
                                                                        lambda has_farg:
                                                                            (
                                                                                lambda has_lfarg:
                                                                                    (
                                                                                        lambda farg_snap:
                                                                                            (
                                                                                                lambda lfarg_snap:
                                                                                                    (
                                                                                                        lambda _w1:
                                                                                                            (
                                                                                                                lambda _w1b:
                                                                                                                    (
                                                                                                                        lambda _w1c:
                                                                                                                            (
                                                                                                                                lambda drv:
                                                                                                                                    (
                                                                                                                                        lambda _w3:
                                                                                                                                            (
                                                                                                                                                lambda in_flag:
                                                                                                                                                    (
                                                                                                                                                        lambda r0:
                                                                                                                                                            (
                                                                                                                                                                lambda r0b:
                                                                                                                                                                    (
                                                                                                                                                                        lambda r1:
                                                                                                                                                                            (
                                                                                                                                                                                lambda r2:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda r3:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda gcsz_s:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda r4:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda r5:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda r6:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda cmd:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda ex:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda _rm:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda rc:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda out:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda err:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda nrc:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda mode_s:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    (print(
                                                                                                                                                                                                                                                                                                        bytes_concat(
                                                                                                                                                                                                                                                                                                            [
                                                                                                                                                                                                                                                                                                                "{\"ok\":true,\"stage\":\"jit\",\"mode\":",
                                                                                                                                                                                                                                                                                                                xac_json_str(mode_s),
                                                                                                                                                                                                                                                                                                                ",\"file\":",
                                                                                                                                                                                                                                                                                                                xac_json_str(jit_path),
                                                                                                                                                                                                                                                                                                                ",\"fn\":",
                                                                                                                                                                                                                                                                                                                xac_json_str(fn_name),
                                                                                                                                                                                                                                                                                                                ",\"stdout\":",
                                                                                                                                                                                                                                                                                                                xac_json_str(out),
                                                                                                                                                                                                                                                                                                                ",\"stderr\":",
                                                                                                                                                                                                                                                                                                                xac_json_str(err),
                                                                                                                                                                                                                                                                                                                ",\"rc\":0,\"ms\":",
                                                                                                                                                                                                                                                                                                                xac_format_ms((sys_time_ns() - t0)),
                                                                                                                                                                                                                                                                                                                "}"
                                                                                                                                                                                                                                                                                                            ]
                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                    ), 0)[-1]
                                                                                                                                                                                                                                                                                                    if al_num_eq(rc, 0)
                                                                                                                                                                                                                                                                                                    else xac_emit_json_err_fn("jit", xac_pick_err_msg(out, err, "JIT sandbox execution failed"), fn_name, nrc, t0)
                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                if al_truthy(opts.get("json"))
                                                                                                                                                                                                                                                                                                else (xac_forward_io(out, err), nrc)[-1]
                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                    )(("safe-jit" if al_truthy(safe_jit) else "sandbox"))
                                                                                                                                                                                                                                                                            )(xac_norm_rc(rc))
                                                                                                                                                                                                                                                                    )(nth(2, ex))
                                                                                                                                                                                                                                                            )(nth(1, ex))
                                                                                                                                                                                                                                                    )(nth(0, ex))
                                                                                                                                                                                                                                            )(xac_rm_temp_dir(tmp_dir))
                                                                                                                                                                                                                                    )(sys_exec(cmd, ""))
                                                                                                                                                                                                                            )(reverse(r6))
                                                                                                                                                                                                                    )(xac_push_opt_flag(r5, "--strict-types", opts.get("strict-types")))
                                                                                                                                                                                                            )(xac_push_opt_flag(r4, "--no-typecheck", opts.get("no-typecheck")))
                                                                                                                                                                                                    )((xac_push_opt_kv(r3, "--gc-size", gcsz_s) if al_truthy(xac_pos_uint_str(gcsz_s)) else r3))
                                                                                                                                                                                            )(opts.get("gc-size"))
                                                                                                                                                                                    )(xac_push_opt_flag(r2, "--gc-stats", opts.get("gc-stats")))
                                                                                                                                                                            )(xac_push_opt_flag(r1, "--format-program", opts.get("format-program")))
                                                                                                                                                                    )(xac_push_opt_flag(r0b, "--raw", opts.get("raw")))
                                                                                                                                                            )((xac_push_opt_kv(r0, "--aln-file-arg", lfarg_snap) if al_truthy(has_lfarg) else r0))
                                                                                                                                                    )(reverse(
                                                                                                                                                            append(
                                                                                                                                                                exec_pfx,
                                                                                                                                                                [
                                                                                                                                                                    compiler,
                                                                                                                                                                    "--jit-aln",
                                                                                                                                                                    driver_path,
                                                                                                                                                                    "--call",
                                                                                                                                                                    "xac-safe-jit-run",
                                                                                                                                                                    in_flag,
                                                                                                                                                                    input_path,
                                                                                                                                                                    "--args",
                                                                                                                                                                    wrapped_args
                                                                                                                                                                ]
                                                                                                                                                            )
                                                                                                                                                        ))
                                                                                                                                            )(("--file-arg" if al_truthy(safe_jit) else "--aln-file-arg"))
                                                                                                                                    )(write_file(driver_path, drv))
                                                                                                                            )(xac_sjit_driver_src(farg_snap, has_lfarg, fn_name, caps_str, max_bytes, max_steps, timeout_ms, safe_jit))
                                                                                                                    )((write_file(lfarg_snap, lfarg_data) if al_truthy(has_lfarg) else None))
                                                                                                            )((write_file(farg_snap, farg_data) if al_truthy(has_farg) else None))
                                                                                                    )(write_file(input_path, src))
                                                                                            )((xac_path_join(tmp_dir, "aln_file_arg.aln") if al_truthy(has_lfarg) else None))
                                                                                    )((xac_path_join(tmp_dir, "file_arg.dat") if al_truthy(has_farg) else None))
                                                                            )(al_bool((not (lfarg_data is None))))
                                                                    )(al_bool((not (farg_data is None))))
                                                            )((("((" + args_body + "\n))") if al_truthy(args_body) else "((nil))"))
                                                    )(nth(3, io_pack))
                                            )(nth(2, io_pack))
                                    )((
                                            (
                                                lambda sb:
                                                    (al_sub(args_src, sb, al_len(args_src)) if (sb > 0) else args_src)
                                            )(xac_skip_shebang(args_src, al_len(args_src)))
                                            if al_truthy(args_src)
                                            else None
                                        ))
                            )(nth(1, io_pack))
                    )(nth(0, io_pack))
            )(xac_path_join(tmp_dir, "driver.aln"))
    )(xac_path_join(tmp_dir, "input.aln")))

# Handle --jit-aln with --sandbox or --safe-jit: enforce size/limit/caps guards, read inputs, and launch the sandbox driver.
# !caps: (!io !fs !exec !try)
def xac_do_jit_sandboxed(opts: XacOpts, self_dir: str, safe_jit: bool, t0: int) -> int:
    caps_str = al_map_get_or(opts, "caps", "none")
    max_bytes = al_map_get_or(opts, "max-bytes", "4194304")
    max_steps = al_map_get_or(opts, "max-steps", "1000000")
    timeout_ms = al_map_get_or(opts, "timeout-ms", "5000")
    fn_name = al_map_get_or(opts, "run", "main")
    jit_path = opts.get("jit-aln")
    args_raw = opts.get("args")
    farg = opts.get("file-arg")
    lfarg = opts.get("aln-file-arg")
    if al_truthy(opts.get("check-contracts")):
        return xac_err_opts(opts, "jit", "--jit-aln --sandbox/--safe-jit does not support --check-contracts", 1, t0)
    elif (al_truthy(safe_jit) and (not al_equal(caps_str, "none"))):
        return xac_err_opts(opts, "jit", "--safe-jit requires --caps none (fail closed)", 1, t0)
    elif (not (al_truthy(xac_eval_limit_ok_p(max_bytes)) and
        al_truthy(xac_eval_limit_ok_p(max_steps)) and
        al_truthy(xac_eval_limit_ok_p(timeout_ms)))):
        return xac_err_opts(opts, "jit", "--max-bytes, --max-steps, and --timeout-ms must be positive decimal integers (at most 18 digits)", 1, t0)
    elif (al_num_eq(al_len(fn_name), 0) or
        al_truthy(xac_has_bad_ctrl_p(fn_name)) or
        al_truthy(xac_has_bad_ctrl_p(caps_str)) or
        al_truthy(xac_has_bad_ctrl_p(jit_path)) or
        al_truthy(xac_has_bad_ctrl_p(args_raw)) or
        al_truthy(xac_has_bad_ctrl_p(farg)) or
        al_truthy(xac_has_bad_ctrl_p(lfarg))):
        return xac_err_opts(opts, "jit", "unsafe control character or empty function name in safe-jit input", 1, t0)
    elif ((not (args_raw is None)) and (al_len(args_raw) > 1048576)):
        return xac_err_opts(opts, "jit", "--args exceeds 1048576 byte limit", 1, t0)
    elif (not al_truthy(xac_regular_file_p(jit_path))):
        return xac_err_opts(opts, "jit", ("JIT input file not found: " + jit_path), 1, t0)
    elif (xac_file_size(jit_path) > 1048576):
        return xac_err_opts(opts, "jit", ("JIT input file exceeds 1048576 byte limit: " + jit_path), 1, t0)
    elif ((not (farg is None)) and
        ((not al_truthy(xac_regular_file_p(farg))) or (xac_file_size(farg) > 1048576))):
        return xac_err_opts(opts, "jit", ("--file-arg missing or exceeds 1048576 byte limit: " + farg), 1, t0)
    elif ((not (lfarg is None)) and
        ((not al_truthy(xac_regular_file_p(lfarg))) or (xac_file_size(lfarg) > 1048576))):
        return xac_err_opts(opts, "jit", ("--aln-file-arg missing or exceeds 1048576 byte limit: " + lfarg), 1, t0)
    else:
        return xac_let_ok_with(e(xac_err_opts(opts, "jit", e, 1, t0)), args_src(xac_validate_args(args_raw))(runner(xac_jit_resolve_runner(opts, self_dir))), (
            lambda src:
                (
                    lambda farg_data:
                        (
                            lambda lfarg_data:
                                (xac_err_opts(opts, "jit", ("JIT input file exceeds 1048576 byte limit: " + jit_path), 1, t0) if (al_len(src) > 1048576) else (xac_err_opts(opts, "jit", ("--file-arg exceeds 1048576 byte limit: " + farg), 1, t0) if ((not (farg_data is None)) and (al_len(farg_data) > 1048576)) else (xac_err_opts(opts, "jit", ("--aln-file-arg exceeds 1048576 byte limit: " + lfarg), 1, t0) if ((not (lfarg_data is None)) and (al_len(lfarg_data) > 1048576)) else xac_sjit_run_driver(opts, head(runner), tail(runner), jit_path, [src, args_src, farg_data, lfarg_data], fn_name, caps_str, max_bytes, max_steps, timeout_ms, safe_jit, t0))))
                        )((None if (lfarg is None) else read_file(lfarg)))
                )((None if (farg is None) else read_file(farg)))
        )(read_file(jit_path)))

# Handle --jit-aln: validate the target (x86-64, or aarch64-linux through qemu off-host), then route
# --sandbox/--safe-jit to the sandboxed driver or bundle imports and invoke direct in-process JIT.
# !caps: (!io !fs !exec !try)
def xac_do_jit(opts: XacOpts, self_dir: str, t0: int) -> int:
    safe_jit = al_bool((not (opts.get("safe-jit") is None)))
    sandbox = al_bool((not (opts.get("sandbox") is None)))
    a64 = xac_a64_target_p(opts)
    if (not (opts.get("bench") is None)):
        return xac_err_opts(opts, "jit", "--jit-aln does not support --bench", 1, t0)
    elif al_truthy(opts.get("profile")):
        return xac_err_opts(opts, "jit", "--jit-aln does not support --profile / --profile-json", 1, t0)
    elif (not (opts.get("trace") is None)):
        return xac_err_opts(opts, "jit", "--jit-aln does not support --trace", 1, t0)
    elif al_truthy(opts.get("format-program")):
        return xac_err_opts(opts, "jit", "--jit-aln does not support --format-program", 1, t0)
    elif (al_truthy(a64) and al_truthy(safe_jit) and (not al_truthy(xac_jit_host_a64_p()))):
        return xac_err_opts(opts, "jit", "--jit-aln --target aarch64-linux --safe-jit requires a native aarch64 host (seccomp-bpf is unsupported under qemu-aarch64; use --sandbox for Tier-1 in-process sandboxing)", 1, t0)
    elif (al_truthy(safe_jit) or al_truthy(sandbox)):
        return xac_do_jit_sandboxed(opts, self_dir, safe_jit, t0)
    else:
        sec_err = xac_unsupported_sec_flags_err(opts, "--jit-aln")
        if (not (sec_err is None)):
            return xac_err_opts(opts, "jit", sec_err, 1, t0)
        else:
            jit_path = opts.get("jit-aln")
            if (not al_truthy(xac_regular_file_p(jit_path))):
                return xac_err_opts(opts, "jit", ("JIT input file not found: " + jit_path), 1, t0)
            else:
                return xac_let_ok_with(e(xac_err_opts(opts, "jit", e, 1, t0)), (runner(xac_jit_resolve_runner(opts, self_dir)))(), xac_let_tagged(e(xac_err_opts(opts, "jit", e, 1, t0)), sym("bundled"), bundled_path, bpair, xac_prepare_bundled_file_ex(opts, jit_path, None, self_dir, runner), (
                    lambda mac:
                        (
                            lambda mpair:
                                (
                                    lambda work_path:
                                        (
                                            lambda compiler:
                                                (
                                                    lambda run_fn:
                                                        (
                                                            lambda base0:
                                                                (
                                                                    lambda base1:
                                                                        (
                                                                            lambda cmd:
                                                                                (
                                                                                    lambda ex:
                                                                                        (
                                                                                            lambda rc:
                                                                                                (
                                                                                                    lambda out:
                                                                                                        (
                                                                                                            lambda err:
                                                                                                                (
                                                                                                                    lambda nrc:
                                                                                                                        (xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), (
                                                                                                                            (
                                                                                                                                (print(
                                                                                                                                    bytes_concat(
                                                                                                                                        [
                                                                                                                                            "{\"ok\":true,\"stage\":\"jit\",\"file\":",
                                                                                                                                            xac_json_str(jit_path),
                                                                                                                                            ",\"stdout\":",
                                                                                                                                            xac_json_str(out),
                                                                                                                                            ",\"stderr\":",
                                                                                                                                            xac_json_str(err),
                                                                                                                                            ",\"rc\":0,\"ms\":",
                                                                                                                                            xac_format_ms((sys_time_ns() - t0)),
                                                                                                                                            "}"
                                                                                                                                        ]
                                                                                                                                    )
                                                                                                                                ), 0)[-1]
                                                                                                                                if al_num_eq(rc, 0)
                                                                                                                                else xac_emit_json_err("jit", xac_pick_err_msg(out, err, "JIT execution failed"), nrc, t0)
                                                                                                                            )
                                                                                                                            if al_truthy(opts.get("json"))
                                                                                                                            else (xac_forward_io(out, err), nrc)[-1]
                                                                                                                        ))[-1]
                                                                                                                )(xac_norm_rc(rc))
                                                                                                        )(nth(2, ex))
                                                                                                )(nth(1, ex))
                                                                                        )(nth(0, ex))
                                                                                )(sys_exec(cmd, ""))
                                                                        )(xac_append_run_flags(base1, opts))
                                                                )((base0 if (run_fn is None) else append(base0, ["--call", run_fn])))
                                                        )(append(
                                                                head(runner),
                                                                ([compiler, "--no-typecheck", "--jit-aln", work_path] if al_truthy(opts.get("no-typecheck")) else ([compiler, "--strict-types", "--jit-aln", work_path] if al_truthy(opts.get("strict-types")) else [compiler, "--jit-aln", work_path]))
                                                            ))
                                                )(opts.get("run"))
                                        )(tail(runner))
                                )((tail(mpair) if al_truthy(mpair) else bundled_path))
                        )((tail(mac) if al_eq(head(mac), sym("expanded")) else None))
                )(xac_macro_compile_input(opts, runner, bundled_path, bpair))))

# Build the compiler CLI input flags for either --aln-manifest or --aln-file-arg.
def xac_input_flags(opts: XacOpts) -> XacStrList:
    man = opts.get("manifest")
    if (not (man is None)):
        return ["--aln-manifest", man]
    else:
        return ["--aln-file-arg", opts.get("file")]

# Print the human-readable build summary line using a precomputed byte size when >= 0 to avoid re-statting output.
# local
# !caps: (!io !fs-ro !try)
def xac_build_summary_sized(opts: XacOpts, bin_path: str, backend: str, t0: int, known_sz: int):
    t1 = sys_time_ns()
    sz = (known_sz if (known_sz >= 0) else xac_file_size(bin_path))
    ms = xac_format_ms((t1 - t0))
    desc = (
        ("target=" + opts.get("target"))
        if al_truthy(xac_non_x64_target_p(opts))
        else ("backend=" + backend)
    )
    return print(("Built " + bin_path + " (" + str(sz) + " B, " + desc + ") in " + ms + " ms"))

# Print the human-readable build summary line with output size, backend/target, and elapsed ms.
# !caps: (!io !fs-ro !try)
def xac_build_summary(opts: XacOpts, bin_path: str, backend: str, t0: int):
    return xac_build_summary_sized(opts, bin_path, backend, t0, -1)

# Emit compile-stage success output as single-line JSON or stderr diagnostics plus build summary, reusing known-sz when >= 0.
# local
# !caps: (!io !fs !try)
def xac_emit_build_ok_sized(opts: XacOpts, bin_path: str, backend: str, err: str, t0: int, known_sz: int):
    if al_truthy(opts.get("json")):
        t1 = sys_time_ns()
        sz = (known_sz if (known_sz >= 0) else xac_file_size(bin_path))
        ms = xac_format_ms((t1 - t0))
        tgt_json = (
            (",\"target\":" + xac_json_str(opts.get("target")))
            if al_truthy(xac_non_x64_target_p(opts))
            else ""
        )
        return print(
            bytes_concat(
                [
                    "{\"ok\":true,\"stage\":\"compile\",\"bin\":",
                    xac_json_str(bin_path),
                    ",\"bytes\":",
                    str(sz),
                    ",\"backend\":",
                    xac_json_str(backend),
                    tgt_json,
                    ",\"ms\":",
                    ms,
                    "}"
                ]
            )
        )
    else:
        xac_write_stderr(err)
        return xac_build_summary_sized(opts, bin_path, backend, t0, known_sz)

# Emit compile-stage success output as single-line JSON or stderr diagnostics plus a build summary.
# !caps: (!io !fs !try)
def xac_emit_build_ok(opts: XacOpts, bin_path: str, backend: str, err: str, t0: int):
    return xac_emit_build_ok_sized(opts, bin_path, backend, err, t0, -1)

# Build next to the destination so publication is a same-filesystem rename.
# !caps: (!fs-ro !exec !try)
def xac_build_staging_dir(destination: Any) -> XacResult[str]:
    if (destination is None):
        return xac_mktemp_dir("xa_cli_bin")
    else:
        template = xac_path_join(xac_dirname(destination), ".alien-build.XXXXXX")
        ex = sys_exec(["mktemp", "-d", "--", template], "")
        out = head(tail(ex))
        if (al_num_eq(head(ex), 0) and (al_len(out) > 1)):
            return cons(True, al_sub(out, 0, al_wrap((al_len(out) - 1))))
        else:
            return cons(None, "failed to create private staging directory next to output")

# Atomically rename a staged binary into the requested --bin destination and emit build success output with known byte size.
# local
# !caps: (!io !fs !try)
def xac_finish_build_sized(opts: XacOpts, staged: str, backend: str, err: str, t0: int, emit_ok: bool, known_sz: int) -> int:
    destination = opts.get("bin")
    if (al_truthy(destination) and (not al_truthy(sys_rename(staged, destination)))):
        return xac_err_opts(opts, "compile", ("could not publish output: " + destination), 1, t0)
    else:
        if al_truthy(emit_ok):
            xac_emit_build_ok_sized(opts, (destination if al_truthy(destination) else staged), backend, err, t0, known_sz)
        return 0

# Atomically rename a staged binary into the requested --bin destination and emit build success output.
# !caps: (!io !fs !try)
def xac_finish_build(opts: XacOpts, staged: str, backend: str, err: str, t0: int, emit_ok: bool) -> int:
    return xac_finish_build_sized(opts, staged, backend, err, t0, emit_ok, -1)

# Report a compile-stage failure via structured JSON or forwarded child stdout/stderr.
# !caps: (!io !fs)
def xac_emit_build_fail(opts: XacOpts, out: str, err: str, rc: int, fallback: str, t0: int) -> int:
    nrc = xac_norm_rc(rc)
    if al_truthy(opts.get("json")):
        return xac_emit_json_err("compile", xac_pick_err_msg(out, err, fallback), nrc, t0)
    else:
        xac_forward_io(out, err)
        return nrc

# Compile and link via the incremental XAO linker (alien-link), generating a temp manifest for single/bundled files.
# !caps: (!io !fs !exec !try)
def xac_build_xao(opts: XacOpts, compiler: str, self_dir: str, bin_path: str, t0: int, emit_ok: bool) -> int:
    sec_err = xac_unsupported_xao_flags_err(opts, "--xao-cache")
    xao_dir = opts.get("xao-cache")
    bad_xao = (
        (True if al_num_eq(al_len(xao_dir), 0) else xac_has_bad_path_ctrl_p(xao_dir))
        if (not (xao_dir is None))
        else None
    )
    xao_hit = (
        None
        if ((not (sec_err is None)) or (xao_dir is None) or al_truthy(bad_xao))
        else xac_path_symlink_hit(xao_dir)
    )
    if (not (sec_err is None)):
        return xac_err_opts(opts, "compile", sec_err, 1, t0)
    elif al_truthy(bad_xao):
        return xac_err_opts(opts, "compile", "invalid --xao-cache path", 1, t0)
    elif (not (xao_hit is None)):
        return xac_err_opts(opts, "compile", ("Security error: refusing symlinked --xao-cache path: " + xao_hit), 1, t0)
    else:
        return xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (linker(xac_resolve_xao_linker(opts, self_dir)))(), (
            xac_err_opts(opts, "compile", "output aliases the XAO linker", 1, t0)
            if al_truthy(xac_output_alias_p(bin_path, linker))
            else (
                lambda man_opt:
                    xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (tmp_dir((xac_mktemp_dir("xa_cli_man") if (man_opt is None) else cons(True, None))))(), (
                        lambda tmp_man:
                            (
                                lambda man_path:
                                    ((
                                        (
                                            lambda xfiles:
                                                (
                                                    lambda mtxt:
                                                        write_file(tmp_man, mtxt)
                                                )(((opts.get("file") + "\n") if (xfiles is None) else (string_join(xfiles, "\n") + "\n")))
                                        )(opts.get("xao-files"))
                                        if (not (tmp_man is None))
                                        else None
                                    ), (
                                        lambda workers_s:
                                            (
                                                lambda r0:
                                                    (
                                                        lambda r1:
                                                            (
                                                                lambda r2:
                                                                    (
                                                                        lambda cmd:
                                                                            (
                                                                                lambda ex:
                                                                                    (
                                                                                        lambda rc:
                                                                                            (
                                                                                                lambda out:
                                                                                                    (
                                                                                                        lambda err:
                                                                                                            (xac_rm_temp_dir(tmp_dir), (-2 if ((not al_num_eq(rc, 0)) and
                                                                                                                al_truthy(opts.get("xao-nan-fallback")) and
                                                                                                                (man_opt is None) and
                                                                                                                (string_find((out + err), "Cannot serialize f64 NaN as Alien source", 0) >= 0)) else (xac_emit_build_fail(opts, out, err, rc, "xao linker failed", t0) if (not al_num_eq(rc, 0)) else ((
                                                                                                                xac_emit_json_err("compile", xac_pick_err_msg(out, err, ("xao linker produced no output: " + bin_path)), 1, t0)
                                                                                                                if al_truthy(opts.get("json"))
                                                                                                                else (xac_forward_io(out, err), xac_err(("xao linker produced no output: " + bin_path)))[-1]
                                                                                                            ) if (not al_truthy(xac_regular_file_p(bin_path))) else ((xac_emit_build_ok(opts, bin_path, "xao", err, t0) if al_truthy(emit_ok) else None), 0)[-1]))))[-1]
                                                                                                    )(nth(2, ex))
                                                                                            )(nth(1, ex))
                                                                                    )(nth(0, ex))
                                                                            )(sys_exec(cmd, ""))
                                                                    )(reverse(r2))
                                                            )((xac_push_opt_kv(r1, "--target", "aarch64-linux") if al_truthy(xac_a64_target_p(opts)) else r1))
                                                    )((xac_push_opt_kv(r0, "--workers", workers_s) if al_truthy(xac_pos_uint_str(workers_s)) else r0))
                                            )(reverse(
                                                    [
                                                        linker,
                                                        "--manifest",
                                                        man_path,
                                                        "--out-elf",
                                                        bin_path,
                                                        "--compiler",
                                                        compiler,
                                                        "--cache-dir",
                                                        xao_dir
                                                    ]
                                                ))
                                    )(opts.get("workers")))[-1]
                            )((tmp_man if (man_opt is None) else man_opt))
                    )((xac_path_join(tmp_dir, "tmp.manifest") if (man_opt is None) else None)))
            )(opts.get("manifest"))
        ))

# Build the argument S-expression for the x86-64 and AArch64 `*-full-prof` entrypoints: caps, shake unless
# `--no-shake` (matching their packed defaults), profile, packed, O2, contract checks, trace target.
def xac_air_full_prof_args(opts: XacOpts) -> str:
    trace_raw = opts.get("trace")
    trace_enc = ("nil" if (trace_raw is None) else xac_lisp_str(trace_raw))
    return ("(" + xac_lisp_str(al_map_get_or(opts, "caps", "all")) + " " + ("nil " if al_truthy(opts.get("no-shake")) else "t ") + ("t " if al_truthy(opts.get("profile")) else "nil ") + "t " + ("t " if al_truthy(opts.get("o2")) else "nil ") + ("t " if al_truthy(opts.get("check-contracts")) else "nil ") + trace_enc + ")")

# Dispatch ELF compilation to the AIR x86-64 or AArch64 compiler entrypoint: the packed entry for default flags, else
# the `*-full-prof` entry with the flag argument list.
# !caps: !exec
def xac_run_elf_compile(opts: XacOpts, compiler: str, bin_path: str) -> list[Any]:
    if (al_truthy(xac_has_bad_ctrl_p(opts.get("caps"))) or
        al_truthy(xac_has_bad_ctrl_p(opts.get("trace")))):
        return [1, "", "unsafe control character in compiler option"]
    else:
        is_a64 = xac_a64_target_p(opts)
        use_full = al_or(
            opts.get("profile"),
            lambda: (
                True
                if (not (opts.get("caps") is None))
                else (
                    True
                    if (not (opts.get("check-contracts") is None))
                    else (True if (not (opts.get("trace") is None)) else opts.get("no-shake"))
                )
            )
        )
        in_flags = xac_input_flags(opts)
        gcsz_s = opts.get("gc-size")
        tail0 = (
            ["--out-elf", bin_path, "--gc-size", gcsz_s]
            if al_truthy(xac_pos_uint_str(gcsz_s))
            else ["--out-elf", bin_path]
        )
        tail1 = (append(tail0, ["--no-typecheck"]) if al_truthy(opts.get("no-typecheck")) else (append(tail0, ["--strict-types"]) if al_truthy(opts.get("strict-types")) else tail0))
        tail_2 = (
            append(tail1, ["--", "--a64-lse"])
            if (al_truthy(is_a64) and al_truthy(opts.get("a64-lse")))
            else tail1
        )
        cmd = ((
            lambda coop:
                (
                    lambda o2:
                        (
                            lambda base:
                                (
                                    lambda entry:
                                        append([compiler, "--call", entry], in_flags, tail_2)
                                )((xac_acr_rt_qos_entry(base) if al_truthy(opts.get("acr-rt-qos")) else base))
                        )(("xa-acr-compile-a64-elf-coop-packed" if (al_truthy(is_a64) and al_truthy(coop)) else ("xa-acr-compile-a64-elf-o2-packed" if (al_truthy(is_a64) and al_truthy(o2)) else ("xa-acr-compile-a64-elf-packed" if al_truthy(is_a64) else ("xa-acr-compile-elf-coop-packed" if al_truthy(coop) else ("xa-acr-compile-elf-o2-packed" if al_truthy(o2) else "xa-acr-compile-elf-packed"))))))
                )(opts.get("o2"))
        )(opts.get("acr-coop")) if (al_truthy(opts.get("acr")) and (opts.get("acr-fastpath") is None)) else (append(
            [
                compiler,
                "--call",
                (
                    "xa-compile-air-a64-to-elf-full-prof"
                    if al_truthy(is_a64)
                    else "xa-compile-air-m4b-elf-full-prof"
                )
            ],
            in_flags,
            ["--args", xac_air_full_prof_args(opts)],
            tail_2
        ) if al_truthy(use_full) else (append(
            [
                compiler,
                "--call",
                ("xa-compile-air-a64-to-elf-o2" if al_truthy(is_a64) else "xa-compile-air-m4b-elf-o2")
            ],
            in_flags,
            tail_2
        ) if al_truthy(opts.get("o2")) else append(
            [
                compiler,
                "--call",
                ("xa-compile-air-a64-to-elf-packed" if al_truthy(is_a64) else "xa-compile-air-m4b-elf-packed")
            ],
            in_flags,
            tail_2
        ))))
        return sys_exec(cmd, "")

# Invoke ELF compilation, verify the non-empty staged regular output file via lstat, and publish it with known byte size.
# !caps: (!io !fs !exec !try)
def xac_build_elf_as(opts: XacOpts, compiler: str, bin_path: str, bname: str, t0: int, emit_ok: bool) -> int:
    ex = xac_run_elf_compile(opts, compiler, bin_path)
    rc = nth(0, ex)
    out = nth(1, ex)
    err = nth(2, ex)
    if (not al_num_eq(rc, 0)):
        return xac_emit_build_fail(opts, out, err, rc, "compiler failed", t0)
    else:
        st = xac_try_lstat(bin_path)
        if ((st is None) or
            al_truthy(nth(3, st)) or
            (not al_num_eq((nth(2, st) & 61440), 32768)) or
            (nth(0, st) <= 0)):
            if al_truthy(opts.get("json")):
                return xac_emit_json_err("compile", xac_pick_err_msg(out, err, "compiler produced no output"), 1, t0)
            else:
                xac_forward_io(out, err)
                return xac_err("compiler produced no output")
        else:
            return xac_finish_build_sized(opts, bin_path, bname, err, t0, emit_ok, nth(0, st))

# Compile an Alien source or manifest to an x86-64 ELF64 binary under the `x86-64` backend label.
# !caps: (!io !fs !exec !try)
def xac_build_elf(opts: XacOpts, compiler: str, bin_path: str, t0: int, emit_ok: bool) -> int:
    return xac_build_elf_as(opts, compiler, bin_path, "x86-64", t0, emit_ok)

# Check whether the requested build options are eligible for the warm AF_UNIX background compile daemon
# (x86-64-linux ELF, without --out-obj/--link-*, XAO, `--gc-size` or profiling).
def xac_fast_eligible_p(opts: XacOpts) -> bool:
    return (
        al_bool((not (opts.get("fast") is None))) and
        (
            al_bool((not al_truthy(xac_non_x64_target_p(opts)))) and
            (
                al_bool((not al_truthy(xac_obj_mode_p(opts)))) and
                (
                    al_bool((opts.get("emit-air") is None)) and
                    (
                        al_bool((opts.get("emit-air-l") is None)) and
                        (
                            al_bool((opts.get("xao-cache") is None)) and
                            (al_bool((opts.get("gc-size") is None)) and al_bool((opts.get("profile") is None)))
                        )
                    )
                )
            )
        )
    )

# Resolve the caller's physical working directory via getcwd(2) under xa-try, returning nil on failure.
# !caps: (!fs-ro !try)
def xac_current_dir() -> Any:
    r = xa_try((lambda : sys_getcwd()))
    if (al_eq(al_at(r, 0), sym("ok")) and al_truthy(xac_abs_path_p(al_at(r, 1)))):
        return al_at(r, 1)
    else:
        return None

# Absolutize a relative path against the caller's working directory for daemon IPC requests.
def xac_caller_path(cwd: Any, path: str) -> str:
    if al_truthy(xac_abs_path_p(path)):
        return path
    else:
        return xac_path_join(cwd, path)

# Attempt a warm AF_UNIX compile-v2 RPC against a fingerprint-verified daemon, returning nil to fall back to cold compile.
# Requests carry the explicit `--no-typecheck` slot (14 elements) and shake unless `--no-shake`, mirroring the cold
# `xa-compile-air-m4b-*` entries.
# !caps: (!fs !exec !try)
def xac_try_build_fast(opts: XacOpts, compiler: str, bin_path: str) -> bool:
    man = opts.get("manifest")
    src = (man if al_truthy(man) else opts.get("file"))
    cwd = xac_current_dir()
    caps = al_map_get_or(opts, "caps", "all")
    trace = opts.get("trace")
    if ((cwd is None) or
        al_truthy(xac_has_bad_ctrl_p(src)) or
        al_truthy(xac_has_bad_ctrl_p(cwd)) or
        al_truthy(xac_has_bad_ctrl_p(bin_path)) or
        al_truthy(xac_has_bad_ctrl_p(caps)) or
        al_truthy(xac_has_bad_ctrl_p(trace))):
        return None
    else:
        endpoint = xac_daemon_client_endpoint(opts, compiler)
        if (head(endpoint) is None):
            return None
        else:
            sock = head(tail(endpoint))
            fingerprint = tail(tail(endpoint))
            if (not al_truthy(xac_daemon_matches_p(sock, fingerprint))):
                return None
            else:
                no_tc_part = (" t" if al_truthy(opts.get("no-typecheck")) else (" strict" if al_truthy(opts.get("strict-types")) else " nil"))
                shk = al_bool((opts.get("no-shake") is None))
                req = bytes_concat(
                    [
                        "(compile-v2 ",
                        xac_lisp_str(xac_caller_path(cwd, src)),
                        " ",
                        xac_lisp_str(xac_caller_path(cwd, bin_path)),
                        " ",
                        xac_lisp_str(caps),
                        " ",
                        ("t" if al_truthy(shk) else "nil"),
                        " t ",
                        ("t" if al_truthy(opts.get("o2")) else "nil"),
                        " ",
                        ("t" if al_truthy(opts.get("check-contracts")) else "nil"),
                        " ",
                        (xac_lisp_str(trace) if al_truthy(trace) else "nil"),
                        " ",
                        ("t" if al_truthy(man) else "nil"),
                        " nil ",
                        xac_lisp_str(fingerprint),
                        " ",
                        xac_lisp_str(cwd),
                        no_tc_part,
                        ")"
                    ]
                )
                res = xac_ux_rpc(sock, req, "30s", "30000")
                return (
                    (xac_regular_file_p(bin_path) if al_truthy(xac_starts_with_p(tail(res), "OK ")) else None)
                    if al_truthy(head(res))
                    else None
                )

# Locate an external host tool (qemu) in standard system bin dirs or an owner-, mode- and ancestor-verified
# ~/.local/bin (`xac-sh-trust-fns`); the bare name when neither has it.
# !caps: !exec
def xac_resolve_ext_bin(name: str) -> str:
    sh_cmd = (xac_sh_trust_fns() + "; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; for d in /usr/bin /bin /usr/local/bin; do p=\"$d/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; exit 0; fi; done; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\" && chk_hit \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac")
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
    p = (head(tail(ex)) if al_num_eq(head(ex), 0) else "")
    if (al_len(p) > 0):
        return p
    else:
        return name

# Execute the built binary's --run/--call entrypoint (or direct standalone execution for --acr without --bin),
# applying optional ALIEN_ACR_WORKERS and qemu-aarch64 emulation, and cleaning up temporary executables afterward.
# !caps: (!io !fs !exec !try)
def xac_run_built(opts: XacOpts, bin_path: str, tmp_bin: bool, used_backend: str, t0: int) -> int:
    run_fn = opts.get("run")
    acr_auto_run = (
        (al_bool((run_fn is None)) if al_truthy(tmp_bin) else None)
        if al_truthy(opts.get("acr"))
        else None
    )
    if ((run_fn is None) and (not al_truthy(acr_auto_run))):
        if al_truthy(tmp_bin):
            xac_safe_unlink(bin_path)
        return 0
    else:
        need_qemu = (
            (al_bool((not al_truthy(xac_jit_host_a64_p()))) if al_truthy(xac_a64_target_p(opts)) else None)
            if al_truthy(opts.get("acr"))
            else None
        )
        qbin = (xac_jit_find_qemu() if al_truthy(need_qemu) else None)
        if (al_truthy(need_qemu) and (qbin is None)):
            if al_truthy(tmp_bin):
                xac_safe_unlink(bin_path)
            return xac_err_opts(opts, "run", "--acr --target aarch64-linux execution requires qemu-aarch64 (not found)", 1, t0)
        else:
            exe_path = (xac_jit_abs_comp(bin_path) if al_truthy(need_qemu) else xac_explicit_path(bin_path))
            base_cmd = ([exe_path] if (run_fn is None) else [exe_path, "--call", run_fn])
            cmd0 = xac_append_run_flags(base_cmd, opts)
            cmd1 = (cons(qbin, cmd0) if al_truthy(need_qemu) else cmd0)
            acr_w = opts.get("acr-workers")
            cmd = (
                cons(
                    "/bin/sh",
                    cons(
                        "-c",
                        cons(
                            "ALIEN_ACR_WORKERS=\"$1\"; shift; export ALIEN_ACR_WORKERS; exec \"$@\"",
                            cons("alien-acr", cons(acr_w, cmd1))
                        )
                    )
                )
                if (not (acr_w is None))
                else cmd1
            )
            ex = sys_exec(cmd, "")
            rc = nth(0, ex)
            out = nth(1, ex)
            err = nth(2, ex)
            nrc = xac_norm_rc(rc)
            if al_truthy(opts.get("json")):
                if al_num_eq(rc, 0):
                    print(
                        bytes_concat(
                            [
                                "{\"ok\":true,\"stage\":\"run\",\"bin\":",
                                xac_json_str(("" if al_truthy(tmp_bin) else bin_path)),
                                ",\"backend\":",
                                xac_json_str(used_backend),
                                ",\"stdout\":",
                                xac_json_str(out),
                                ",\"stderr\":",
                                xac_json_str(err),
                                ",\"rc\":0,\"ms\":",
                                xac_format_ms((sys_time_ns() - t0)),
                                "}"
                            ]
                        )
                    )
                else:
                    xac_emit_json_err("run", xac_pick_err_msg(out, err, "program exited with non-zero status"), nrc, t0)
            else:
                xac_forward_io(out, err)
            if al_truthy(tmp_bin):
                xac_safe_unlink(bin_path)
            return nrc

# Check whether --acr builds an object: Apple Mach-O, Android ELF64, or an x86-64-linux / aarch64-linux library ELF64.
def xac_acr_obj_target_p(opts: XacOpts) -> bool:
    return al_or(
        xac_apple_target_p(opts),
        lambda: al_or(
            xac_android_target_p(opts),
            lambda: (
                (True if al_equal(xac_target_name(opts), "x86-64-linux") else xac_a64_target_p(opts))
                if al_truthy(xac_effective_lib_p(opts))
                else None
            )
        )
    )

# Object format named in --acr object diagnostics ("a Mach-O" on Apple, "an ELF64" on Android).
def xac_acr_obj_kind(opts: XacOpts) -> str:
    if al_truthy(xac_apple_target_p(opts)):
        return "a Mach-O"
    else:
        return "an ELF64"

# Compiler argv for an Apple or Android --acr object: the AArch64 ACR object compiler (Mach-O with the kqueue reactor on
# Apple, ELF64 with the Linux epoll reactor and Bionic pthreads on aarch64-linux-android) or the tc-r15 x86-64 ACR
# object compiler (x86-64-linux-android). iOS targets always build a library, like the stock object path.
def xac_apple_acr_obj_argv(opts: XacOpts, compiler: str, obj_path: str) -> XacStrList:
    entry = (
        "xa-acr-compile-x64-obj-cli"
        if (al_equal(xac_target_name(opts), "x86-64-linux-android") or
            al_equal(xac_target_name(opts), "x86-64-linux"))
        else "xa-acr-compile-a64-obj-cli"
    )
    r0 = reverse([compiler, "--call", entry, "--", "--target", xac_target_name(opts), "--out-obj", obj_path])
    r1 = xac_push_opt_flag(r0, "--lib", xac_effective_lib_p(opts))
    r2 = xac_push_opt_kv(r1, "--lib-prefix", opts.get("lib-prefix"))
    r2a = xac_push_opt_kv(r2, "--gc-size", opts.get("gc-size"))
    r2b = xac_push_opt_kv(r2a, "--emit-header", opts.get("emit-header"))
    r2c = xac_push_opt_kv(r2b, "--emit-modulemap", opts.get("emit-modulemap"))
    r3 = cons(("-O2" if al_truthy(opts.get("o2")) else "-O1"), r2c)
    r4 = xac_push_opt_kv(r3, "--file", opts.get("file"))
    return reverse(r4)

# Build deterministic compiler argv for --out-obj compilation (and --link-* temp object emission).
def xac_obj_compile_argv(opts: XacOpts, compiler: str, obj_path: str) -> XacStrList:
    if (al_truthy(opts.get("acr")) and al_truthy(xac_acr_obj_target_p(opts))):
        return xac_apple_acr_obj_argv(opts, compiler, obj_path)
    else:
        return xac_stock_obj_compile_argv(opts, compiler, obj_path)

# Build the stock-runtime compiler argv for --out-obj compilation.
def xac_stock_obj_compile_argv(opts: XacOpts, compiler: str, obj_path: str) -> XacStrList:
    r0 = reverse(
        [
            compiler,
            "--call",
            "xa-compile-air-obj-cli",
            "--",
            "--target",
            xac_target_name(opts),
            "--out-obj",
            obj_path
        ]
    )
    r1 = xac_push_opt_flag(r0, "--lib", xac_effective_lib_p(opts))
    r2 = xac_push_opt_kv(r1, "--lib-prefix", opts.get("lib-prefix"))
    r3a = xac_push_opt_kv(r2, "--emit-header", opts.get("emit-header"))
    r3 = xac_push_opt_kv(r3a, "--emit-modulemap", opts.get("emit-modulemap"))
    r4 = xac_push_opt_kv(r3, "--minos", opts.get("minos"))
    r5 = xac_push_opt_kv(r4, "--sdk-version", opts.get("sdk-version"))
    r5a = xac_push_opt_kv(r5, "--gc-size", opts.get("gc-size"))
    r6 = cons(("-O2" if al_truthy(opts.get("o2")) else "-O1"), r5a)
    r7 = xac_push_opt_kv(r6, "--caps", opts.get("caps"))
    r8 = (cons("--no-typecheck", r7) if al_truthy(opts.get("no-typecheck")) else (cons("--strict-types", r7) if al_truthy(opts.get("strict-types")) else r7))
    r9 = cons(("--no-shake" if al_truthy(opts.get("no-shake")) else "--shake"), r8)
    r10 = xac_push_opt_flag(r9, "--check-contracts", opts.get("check-contracts"))
    r10a = xac_push_opt_flag(r10, "--a64-lse", al_bool((not (opts.get("a64-lse") is None))))
    man = opts.get("manifest")
    r11 = (
        xac_push_opt_kv(r10a, "--aln-manifest", man)
        if (not (man is None))
        else xac_push_opt_kv(r10a, "--file", opts.get("file"))
    )
    return reverse(r11)

# Prefix each item in a reversed list with pfx in original CLI order (e.g. "-L" or "-l").
def xac_prefix_link_args_loop(items: XacStrList, pfx: str, acc: XacStrList) -> XacStrList:
    if (items is None):
        return acc
    else:
        return xac_prefix_link_args_loop(tail(items), pfx, cons((pfx + head(items)), acc))

# Locate a host linking tool (cc or ar) in vetted system/user directories, returning its path or nil.
# !caps: (!fs-ro !exec !try)
def xac_find_host_bin(name: str) -> Any:
    return xac_jit_find_qemu_one(name)

# Return the Android NDK clang driver name for the selected target and --android-api (e.g. aarch64-linux-android26-clang).
def xac_android_clang_name(opts: XacOpts) -> str:
    arch = ("x86_64" if al_equal(opts.get("target"), "x86-64-linux-android") else "aarch64")
    return (arch + "-linux-android" + xac_android_api(opts) + "-clang")

# Probe one NDK root env var for toolchains/llvm/prebuilt/linux-x86_64/bin/<name>, returning a vetted path or nil.
# !caps: (!fs-ro !exec !try)
def xac_ndk_env_probe(var: str, name: str) -> Any:
    root = xac_getenv(var)
    if ((root is None) or al_num_eq(al_len(root), 0) or (not al_truthy(xac_abs_path_p(root)))):
        return None
    else:
        p = xac_path_join(root, ("toolchains/llvm/prebuilt/linux-x86_64/bin/" + name))
        if (al_truthy(xac_regular_file_p(p)) and al_truthy(xac_executable_p(p))):
            return p
        else:
            return None

# Locate the Android NDK clang driver via ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK or vetted PATH dirs.
# !caps: (!fs-ro !exec !try)
def xac_find_android_clang(opts: XacOpts) -> Any:
    name = xac_android_clang_name(opts)
    p1 = xac_ndk_env_probe("ANDROID_NDK_HOME", name)
    p2 = (xac_ndk_env_probe("ANDROID_NDK_ROOT", name) if (p1 is None) else p1)
    p3 = (xac_ndk_env_probe("ANDROID_NDK", name) if (p2 is None) else p2)
    if (p3 is None):
        return xac_find_host_bin(name)
    else:
        return p3

# Locate a Windows COFF linker (lld-link preferred, then link.exe), returning its path or nil.
# !caps: (!fs-ro !exec !try)
def xac_find_win_linker() -> Any:
    l1 = xac_find_host_bin("lld-link")
    if (l1 is None):
        return xac_find_host_bin("link.exe")
    else:
        return l1

# Return t when an archiver path names llvm-ar (so Apple archives get `--format=darwin` and a symbol table).
def xac_llvm_ar_path_p(p: str) -> bool:
    return al_bool((string_find(p, "llvm-ar", 0) >= 0))

# Locate an archiver that writes a Darwin-format symbol table for Apple --link-staticlib: $LLVM_AR (absolute llvm-ar),
# llvm-ar in vetted dirs, else the host BSD ar only on a macOS host; nil when none qualifies (GNU ar cannot index Mach-O).
# !caps: (!fs-ro !exec !try)
def xac_find_apple_ar() -> Any:
    ev = xac_getenv("LLVM_AR")
    p1 = (
        ev
        if (stringp(ev) and
            al_truthy(xac_abs_path_p(ev)) and
            al_truthy(xac_llvm_ar_path_p(ev)) and
            al_truthy(xac_regular_file_p(ev)) and
            al_truthy(xac_executable_p(ev)))
        else None
    )
    p2 = (xac_find_host_bin("llvm-ar") if (p1 is None) else p1)
    if ((p2 is None) and al_truthy(xac_host_darwin_p())):
        return xac_find_host_bin("ar")
    else:
        return p2

# Return the active link mode label (link-staticlib, link-shared, link-exe) or nil.
def xac_link_mode(opts: XacOpts) -> Any:
    if (not (opts.get("link-staticlib") is None)):
        return "link-staticlib"
    elif (not (opts.get("link-shared") is None)):
        return "link-shared"
    elif (not (opts.get("link-exe") is None)):
        return "link-exe"
    else:
        return None

# Shell-quote each argv entry in order for a copy-pasteable diagnostic command line.
def xac_argv_quote_loop(argv: XacStrList, acc: XacStrList) -> XacStrList:
    if (argv is None):
        return reverse(acc)
    else:
        return xac_argv_quote_loop(tail(argv), cons(xac_sh_quote(head(argv)), acc))

# Render an argv list as a single shell-quoted command line for diagnostics.
def xac_argv_to_cmdline(argv: XacStrList) -> str:
    return string_join(xac_argv_quote_loop(argv, None), " ")

# Check that the host or cross linker/archiver required by --link-exe/--link-shared/--link-staticlib exists.
# Android needs the NDK clang driver and Windows needs lld-link/link.exe; missing tools fail with the exact command.
# !caps: (!fs-ro !exec !try)
def xac_preflight_link_tool(opts: XacOpts) -> XacResult[Any]:
    mode = xac_link_mode(opts)
    tgt = xac_target_name(opts)
    dest = al_or(
        opts.get("link-exe"),
        lambda: al_or(opts.get("link-shared"), lambda: opts.get("link-staticlib"))
    )
    if (mode is None):
        return cons(True, None)
    elif (al_equal(mode, "link-staticlib") and al_truthy(xac_apple_target_p(opts))):
        ar = xac_find_apple_ar()
        if (ar is None):
            return cons(
                None,
                ("--link-staticlib for " + tgt + " requires llvm-ar (Darwin-format archive symbol table; GNU ar cannot index Mach-O):" + " set LLVM_AR=/abs/path/llvm-ar or install llvm-ar on PATH; exact command: " + xac_argv_to_cmdline(xac_build_host_link_argv(opts, "llvm-ar", "<staged>/out.o", dest)))
            )
        else:
            return cons(True, ar)
    elif al_equal(mode, "link-staticlib"):
        ar = xac_find_host_bin("ar")
        if (ar is None):
            return cons(None, "--link-staticlib requires host archiver 'ar' (not found on PATH)")
        else:
            return cons(True, ar)
    elif al_truthy(xac_android_target_p(opts)):
        name = xac_android_clang_name(opts)
        cl = xac_find_android_clang(opts)
        if (cl is None):
            return cons(
                None,
                ("--" + mode + " for " + tgt + " requires Android NDK clang '" + name + "' (not found on PATH or under $ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin);" + " exact command: " + xac_argv_to_cmdline(xac_build_host_link_argv(opts, name, "<staged>/out.o", dest)))
            )
        else:
            return cons(True, cl)
    elif al_truthy(xac_windows_target_p(opts)):
        ln = xac_find_win_linker()
        if (ln is None):
            return cons(
                None,
                ("--" + mode + " for " + tgt + " requires lld-link or link.exe (not found on PATH);" + " exact command: " + xac_argv_to_cmdline(xac_build_host_link_argv(opts, "lld-link", "<staged>/out.obj", dest)))
            )
        else:
            return cons(True, ln)
    else:
        cc = (xac_find_apple_cc() if al_truthy(xac_apple_target_p(opts)) else xac_find_host_bin("cc"))
        if (cc is None):
            return cons(None, ("--" + mode + " requires host C compiler 'cc' (not found on PATH)"))
        else:
            return cons(True, cc)

# Host C driver for Apple links: $CC when it names a vetted absolute executable or a bare tool name found by
# `xac-find-host-bin` (as `cc` is), else `cc` (Apple clang on macOS; SDKROOT reaches it through the environment).
# local
# !caps: (!fs-ro !exec !try)
def xac_find_apple_cc() -> Any:
    ev = xac_getenv("CC")
    hit = (None if ((ev is None) or al_num_eq(al_len(ev), 0) or al_truthy(xac_has_bad_path_ctrl_p(ev))) else ((ev if al_truthy(xac_jit_safe_exec_p(ev)) else None) if al_truthy(xac_abs_path_p(ev)) else (None if (string_find(ev, "/", 0) >= 0) else xac_find_host_bin(ev))))
    if (hit is None):
        return xac_find_host_bin("cc")
    else:
        return hit

# Prefix each item in a reversed list with pfx and append sfx in original CLI order (Windows /libpath: and .lib).
def xac_wrap_link_args_loop(items: XacStrList, pfx: str, sfx: str, acc: XacStrList) -> XacStrList:
    if (items is None):
        return acc
    else:
        return xac_wrap_link_args_loop(tail(items), pfx, sfx, cons((pfx + head(items) + sfx), acc))

# Build Windows lld-link/link.exe argv for a DLL (/dll /noentry) or console EXE against the staged COFF object.
def xac_build_win_link_argv(opts: XacOpts, tool: str, obj_path: str, out_path: str) -> XacStrList:
    dir_args = xac_wrap_link_args_loop(al_map_get_or(opts, "link-dirs-rev", None), "/libpath:", "", None)
    lib_args = xac_wrap_link_args_loop(al_map_get_or(opts, "link-libs-rev", None), "", ".lib", None)
    sys_libs = ["kernel32.lib", "ws2_32.lib", "bcrypt.lib"]
    head_2 = (
        [tool, "/nologo", "/dll", "/noentry", ("/out:" + out_path), obj_path]
        if (not (opts.get("link-shared") is None))
        else [tool, "/nologo", "/subsystem:console", ("/out:" + out_path), obj_path]
    )
    return append(
        head_2,
        dir_args,
        lib_args,
        sys_libs,
        (None if (not (opts.get("link-shared") is None)) else ["libcmt.lib"])
    )

# Build linker argv for --link-exe, --link-shared, or --link-staticlib against a staged object file
# (host cc on Linux/Apple, NDK clang on Android, lld-link/link.exe on Windows, ar for static archives).
def xac_build_host_link_argv(opts: XacOpts, tool: str, obj_path: str, out_path: str) -> XacStrList:
    dir_args = xac_prefix_link_args_loop(al_map_get_or(opts, "link-dirs-rev", None), "-L", None)
    lib_args = xac_prefix_link_args_loop(al_map_get_or(opts, "link-libs-rev", None), "-l", None)
    apple = xac_apple_target_p(opts)
    android = xac_android_target_p(opts)
    if ((not (opts.get("link-staticlib") is None)) and
        al_truthy(apple) and
        al_truthy(xac_llvm_ar_path_p(tool))):
        return [tool, "rcsD", "--format=darwin", out_path, obj_path]
    elif (not (opts.get("link-staticlib") is None)):
        return [tool, "rcs", out_path, obj_path]
    elif al_truthy(xac_windows_target_p(opts)):
        return xac_build_win_link_argv(opts, tool, obj_path, out_path)
    elif (not (opts.get("link-shared") is None)):
        head_2 = (append([tool, "-dynamiclib"], xac_darwin_link_arch_args(opts), [obj_path]) if al_truthy(apple) else ([tool, "-shared", obj_path] if al_truthy(android) else [tool, "-shared", obj_path, "-pthread"]))
        return append(
            head_2,
            dir_args,
            lib_args,
            (["-llog", "-o", out_path] if al_truthy(android) else ["-o", out_path])
        )
    else:
        head_2 = (append([tool], xac_darwin_link_arch_args(opts), [obj_path]) if al_truthy(apple) else ([tool, obj_path] if al_truthy(android) else [tool, obj_path, "-pthread"]))
        return append(
            head_2,
            dir_args,
            lib_args,
            ["-o", out_path],
            (["-lpthread", "-lm"] if al_truthy(xac_darwin_target_p(opts)) else None)
        )

# clang driver flags pinning a macOS link to arm64 and to the object's LC_BUILD_VERSION minos (--minos, else 14.0), so
# ld64 never warns that the object targets a newer macOS than the link; iOS links keep the toolchain defaults.
# local
def xac_darwin_link_arch_args(opts: XacOpts) -> XacStrList:
    if al_truthy(xac_darwin_target_p(opts)):
        return ["-arch", "arm64", ("-mmacosx-version-min=" + al_map_get_or(opts, "minos", "14.0"))]
    else:
        return None

# Return the staged object filename matching the target's object format (out.o, out.obj, or out.wasm).
def xac_staged_obj_name(opts: XacOpts) -> str:
    if al_truthy(xac_windows_target_p(opts)):
        return "out.obj"
    elif al_truthy(xac_wasm_target_p(opts)):
        return "out.wasm"
    else:
        return "out.o"

# Print the exact Android NDK / Windows cross-link command line to stderr before running it (skipped under --json).
# !caps: (!io !fs)
def xac_echo_cross_link_cmd(opts: XacOpts, argv: XacStrList) -> Any:
    if ((opts.get("json") is None) and
        (opts.get("link-staticlib") is None) and
        (al_truthy(xac_android_target_p(opts)) or al_truthy(xac_windows_target_p(opts)))):
        return xac_write_stderr(("xa_cli: link: " + xac_argv_to_cmdline(argv) + "\n"))
    else:
        return None

# Compile to a staged .o file and either publish --out-obj or invoke host cc/ar for --link-exe/--link-shared/--link-staticlib.
# A native macOS `darwin-tmp-link` build links into a private temporary directory that is removed afterwards.
# !caps: (!io !fs !exec !try)
def xac_do_compile_obj(opts: XacOpts, compiler: str, t0: int) -> int:
    if al_truthy(opts.get("darwin-tmp-link")):
        return xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), dir(xac_mktemp_dir("xa_cli_bin"))(), (
            lambda rc:
                (xac_rm_temp_dir(dir), rc)[-1]
        )(xac_do_compile_obj_at(map_put(opts, "link-exe", xac_path_join(dir, "a.out")), compiler, t0)))
    else:
        return xac_do_compile_obj_at(opts, compiler, t0)

# `xac-do-compile-obj` for a resolved destination: a temporary macOS link runs only under --run or --acr (like the
# Linux temporary ELF), prints no build line, and its executable is unlinked after the run.
# local
# !caps: (!io !fs !exec !try)
def xac_do_compile_obj_at(opts: XacOpts, compiler: str, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), link_tool(xac_preflight_link_tool(opts))(), (
        lambda out_obj:
            (
                lambda link_exe:
                    (
                        lambda link_shared:
                            (
                                lambda link_static:
                                    (
                                        lambda dest:
                                            (
                                                lambda tmp_link:
                                                    (
                                                        lambda will_run:
                                                            (
                                                                lambda emit_ok:
                                                                    xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), tmp_dir(xac_build_staging_dir(dest))(), (
                                                                        lambda staged_obj:
                                                                            (
                                                                                lambda cmd:
                                                                                    (
                                                                                        lambda ex:
                                                                                            (
                                                                                                lambda rc:
                                                                                                    (
                                                                                                        lambda out:
                                                                                                            (
                                                                                                                lambda err:
                                                                                                                    ((xac_rm_temp_dir(tmp_dir), xac_emit_build_fail(opts, out, err, rc, "compiler failed", t0))[-1] if (not al_num_eq(rc, 0)) else ((xac_rm_temp_dir(tmp_dir), (
                                                                                                                        xac_emit_json_err("compile", xac_pick_err_msg(out, err, "compiler produced no object output"), 1, t0)
                                                                                                                        if al_truthy(opts.get("json"))
                                                                                                                        else (xac_forward_io(out, err), xac_err("compiler produced no object output"))[-1]
                                                                                                                    ))[-1] if (not al_truthy(xac_regular_file_p(staged_obj))) else ((
                                                                                                                        lambda pub_ok:
                                                                                                                            (xac_rm_temp_dir(tmp_dir), (
                                                                                                                                xac_err_opts(opts, "compile", ("could not publish output: " + out_obj), 1, t0)
                                                                                                                                if (not al_truthy(pub_ok))
                                                                                                                                else ((xac_emit_build_ok(opts, out_obj, "obj", err, t0) if al_truthy(emit_ok) else None), 0)[-1]
                                                                                                                            ))[-1]
                                                                                                                    )(sys_rename(staged_obj, out_obj)) if (not (out_obj is None)) else (
                                                                                                                        lambda staged_link:
                                                                                                                            (
                                                                                                                                lambda lcmd:
                                                                                                                                    (
                                                                                                                                        lambda _echo:
                                                                                                                                            (
                                                                                                                                                lambda lex:
                                                                                                                                                    (
                                                                                                                                                        lambda lrc:
                                                                                                                                                            (
                                                                                                                                                                lambda lout:
                                                                                                                                                                    (
                                                                                                                                                                        lambda lerr:
                                                                                                                                                                            (
                                                                                                                                                                                lambda bname:
                                                                                                                                                                                    (xac_safe_unlink(staged_obj), ((xac_rm_temp_dir(tmp_dir), xac_emit_build_fail(opts, lout, lerr, lrc, (bname + " failed"), t0))[-1] if (not al_num_eq(lrc, 0)) else ((xac_rm_temp_dir(tmp_dir), (
                                                                                                                                                                                        xac_emit_json_err("compile", xac_pick_err_msg(lout, lerr, (bname + " produced no output")), 1, t0)
                                                                                                                                                                                        if al_truthy(opts.get("json"))
                                                                                                                                                                                        else (xac_forward_io(lout, lerr), xac_err((bname + " produced no output")))[-1]
                                                                                                                                                                                    ))[-1] if (not al_truthy(xac_regular_file_p(staged_link))) else ((xac_rm_temp_dir(tmp_dir), xac_err_opts(opts, "compile", ("could not publish output: " + dest), 1, t0))[-1] if (not al_truthy(sys_rename(staged_link, dest))) else (xac_rm_temp_dir(tmp_dir), (xac_emit_build_ok(opts, dest, bname, lerr, t0) if al_truthy(emit_ok) else None), (xac_run_built(opts, dest, tmp_link, bname, t0) if al_truthy(will_run) else 0))[-1]))))[-1]
                                                                                                                                                                            )(("link-staticlib" if (not (link_static is None)) else ("link-shared" if (not (link_shared is None)) else "link-exe")))
                                                                                                                                                                    )(nth(2, lex))
                                                                                                                                                            )(nth(1, lex))
                                                                                                                                                    )(nth(0, lex))
                                                                                                                                            )(sys_exec(lcmd, ""))
                                                                                                                                    )(xac_echo_cross_link_cmd(opts, lcmd))
                                                                                                                            )(xac_build_host_link_argv(opts, link_tool, staged_obj, staged_link))
                                                                                                                    )(xac_path_join(tmp_dir, "out_linked")))))
                                                                                                            )(nth(2, ex))
                                                                                                    )(nth(1, ex))
                                                                                            )(nth(0, ex))
                                                                                    )(sys_exec(cmd, ""))
                                                                            )(xac_obj_compile_argv(opts, compiler, staged_obj))
                                                                    )(xac_path_join(tmp_dir, xac_staged_obj_name(opts))))
                                                            )((al_bool((not al_truthy(will_run))) if al_truthy(opts.get("json")) else (None if al_truthy(tmp_link) else True)))
                                                    )((
                                                            (
                                                                True
                                                                if (not (opts.get("run") is None))
                                                                else (al_bool((not (opts.get("acr") is None))) if al_truthy(tmp_link) else None)
                                                            )
                                                            if (not (link_exe is None))
                                                            else None
                                                        ))
                                            )(al_bool((not (opts.get("darwin-tmp-link") is None))))
                                    )((
                                            out_obj
                                            if al_truthy(out_obj)
                                            else (link_exe if al_truthy(link_exe) else (link_shared if al_truthy(link_shared) else link_static))
                                        ))
                            )(opts.get("link-staticlib"))
                    )(opts.get("link-shared"))
            )(opts.get("link-exe"))
    )(opts.get("out-obj")))

# Allocate staging for a build: returns (cons t (vec tmp-dir staged-file)) or (cons nil err).
# local
# !caps: (!fs !exec !try)
def xac_alloc_build_stage(opts: XacOpts, destination: Any, xao_destination: Any) -> XacResult[Any]:
    if al_truthy(xao_destination):
        return cons(True, [None, None])
    elif ((not (destination is None)) and
        (opts.get("xao-cache") is None) and
        (not al_truthy(xac_fast_eligible_p(opts)))):
        stage_dir = xac_dirname(destination)
        sf = xac_alloc_staging_file(stage_dir, "")
        if (pairp(sf) and al_eq(head(sf), sym("file"))):
            return cons(True, [None, tail(sf)])
        else:
            dr = xac_build_staging_dir(destination)
            if al_truthy(head(dr)):
                return cons(True, [tail(dr), None])
            else:
                return dr
    else:
        dr = xac_build_staging_dir(destination)
        if al_truthy(head(dr)):
            return cons(True, [tail(dr), None])
        else:
            return dr

# Stage and execute the selected build (object/link, ACR, XAO, AArch64, fast daemon, or cold x86-64) and optionally run it.
# !caps: (!io !fs !net !exec !try)
def xac_do_compile_with(opts: XacOpts, compiler: str, self_dir: str, t0: int) -> int:
    if al_truthy(xac_obj_mode_p(opts)):
        return xac_do_compile_obj(opts, compiler, t0)
    else:
        destination = opts.get("bin")
        xao_destination = (destination if al_truthy(opts.get("xao-cache")) else None)
        return xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (stage(xac_alloc_build_stage(opts, destination, xao_destination)))(), (
            lambda tmp_dir:
                (
                    lambda staged_file:
                        (
                            lambda staged:
                                (
                                    lambda fast_staged:
                                        (
                                            lambda will_run:
                                                (
                                                    lambda emit_ok:
                                                        (
                                                            lambda res:
                                                                (
                                                                    lambda brc:
                                                                        (
                                                                            lambda used_backend:
                                                                                (
                                                                                    (
                                                                                        lambda xfiles:
                                                                                            (
                                                                                                lambda fb_file:
                                                                                                    (
                                                                                                        lambda fb_opts:
                                                                                                            ((
                                                                                                                xac_rm_temp_dir(tmp_dir)
                                                                                                                if (not (tmp_dir is None))
                                                                                                                else (
                                                                                                                    (lambda _: None)(xa_try((lambda : sys_unlink(staged_file))))
                                                                                                                    if (not (staged_file is None))
                                                                                                                    else None
                                                                                                                )
                                                                                                            ), xac_do_compile_with(fb_opts, compiler, self_dir, t0))[-1]
                                                                                                    )(map_put(map_del(map_del(map_del(map_del(opts, "xao-cache"), "auto-xao"), "xao-files"), "xao-nan-fallback"), "file", fb_file))
                                                                                            )((head(xfiles) if pairp(xfiles) else opts.get("file")))
                                                                                    )(opts.get("xao-files"))
                                                                                    if al_num_eq(brc, -2)
                                                                                    else (
                                                                                        lambda run_path:
                                                                                            (
                                                                                                lambda rc:
                                                                                                    ((
                                                                                                        xac_rm_temp_dir(tmp_dir)
                                                                                                        if (not (tmp_dir is None))
                                                                                                        else (
                                                                                                            (lambda _: None)(xa_try((lambda : sys_unlink(staged_file))))
                                                                                                            if ((not (staged_file is None)) and (not al_num_eq(brc, 0)))
                                                                                                            else None
                                                                                                        )
                                                                                                    ), rc)[-1]
                                                                                            )((
                                                                                                    xac_run_built(opts, run_path, al_bool((destination is None)), used_backend, t0)
                                                                                                    if al_num_eq(brc, 0)
                                                                                                    else brc
                                                                                                ))
                                                                                    )((
                                                                                            destination
                                                                                            if al_truthy(destination)
                                                                                            else (fast_staged if al_equal(used_backend, "daemon") else staged)
                                                                                        ))
                                                                                )
                                                                        )(tail(res))
                                                                )(head(res))
                                                        )(((
                                                                lambda bname:
                                                                    cons(xac_build_elf_as(opts, compiler, staged, bname, t0, emit_ok), bname)
                                                            )(("acr-a64" if al_truthy(xac_a64_target_p(opts)) else "acr")) if (al_truthy(opts.get("acr")) and (opts.get("acr-fastpath") is None)) else (cons(xac_build_xao(opts, compiler, self_dir, staged, t0, emit_ok), "xao") if al_truthy(opts.get("xao-cache")) else (cons(xac_build_elf_as(opts, compiler, staged, "aarch64", t0, emit_ok), "aarch64") if al_truthy(xac_a64_target_p(opts)) else (cons(xac_finish_build(opts, fast_staged, "daemon", "", t0, emit_ok), "daemon") if (al_truthy(xac_fast_eligible_p(opts)) and
                                                                al_truthy(xac_try_build_fast(opts, compiler, fast_staged))) else cons(xac_build_elf(opts, compiler, staged, t0, emit_ok), "x86-64"))))))
                                                )((al_bool((not al_truthy(will_run))) if al_truthy(opts.get("json")) else (None if (al_truthy(opts.get("acr")) and (destination is None)) else True)))
                                        )((
                                                True
                                                if (not (opts.get("run") is None))
                                                else (al_bool((destination is None)) if al_truthy(opts.get("acr")) else None)
                                            ))
                                )((xac_path_join(tmp_dir, "out_fast") if al_truthy(tmp_dir) else None))
                        )((
                                xao_destination
                                if al_truthy(xao_destination)
                                else (staged_file if al_truthy(staged_file) else xac_path_join(tmp_dir, "out_bin"))
                            ))
                )(al_at(stage, 1))
        )(al_at(stage, 0)))

# Remove the temporary optimized source file and temp directory produced by alien-opt.
# !caps: (!fs !exec !try)
def xac_cleanup_opt_pair(opt_pair: Any):
    if (not (opt_pair is None)):
        xac_safe_unlink(tail(opt_pair))
        return xac_rm_temp_dir(head(opt_pair))
    else:
        return None

# Run the proof-carrying E-Graph optimizer (alien-opt) into a private temp file before compilation or extraction.
# !caps: (!io !fs !exec !try)
def xac_run_egraph_opt(opts: XacOpts, self_dir: str, src_path: str) -> XacResult[Any]:
    return xac_let_ok((opt_bin(xac_resolve_opt_bin(opts, self_dir)))(tmp_dir(xac_mktemp_dir("xa_cli_opt"))), (
        lambda tmp_opt:
            (
                lambda laws_p:
                    (
                        lambda want_stats:
                            (
                                lambda r0:
                                    (
                                        lambda r1:
                                            (
                                                lambda r2:
                                                    (
                                                        lambda cmd:
                                                            (
                                                                lambda ex:
                                                                    (
                                                                        lambda rc:
                                                                            (
                                                                                lambda out:
                                                                                    (
                                                                                        lambda err:
                                                                                            (
                                                                                                (xac_rm_temp_dir(tmp_dir), (xac_forward_io(out, err) if (opts.get("json") is None) else None), cons(
                                                                                                    None,
                                                                                                    (
                                                                                                        xac_pick_err_msg(out, err, "alien-opt failed")
                                                                                                        if al_truthy(opts.get("json"))
                                                                                                        else "alien-opt failed"
                                                                                                    )
                                                                                                ))[-1]
                                                                                                if (not al_num_eq(rc, 0))
                                                                                                else ((
                                                                                                    ((xac_write_stdout(out) if al_truthy(want_stats) else None), xac_write_stderr(err))[-1]
                                                                                                    if (opts.get("json") is None)
                                                                                                    else None
                                                                                                ), cons(True, cons(tmp_dir, tmp_opt)))[-1]
                                                                                            )
                                                                                    )(nth(2, ex))
                                                                            )(nth(1, ex))
                                                                    )(nth(0, ex))
                                                            )(sys_exec(cmd, ""))
                                                    )(reverse(r2))
                                            )((r1 if (laws_p is None) else xac_push_opt_kv(r1, "--laws", laws_p)))
                                    )((r0 if (want_stats is None) else xac_push_opt_flag(r0, "--stats", True)))
                            )(reverse([opt_bin, "--file", src_path, "--out", tmp_opt]))
                    )(opts.get("opt-stats"))
            )(opts.get("opt-laws"))
    )(xac_path_join(tmp_dir, "opt.aln")))

# Invoke alien-lean on a prepared source file with optional --out, --module, and --stats flags.
# !caps: (!io !fs !exec !try)
def xac_run_lean_on(opts: XacOpts, self_dir: str, src_path: str, orig_path: str, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "lean", e, 1, t0)), (lean_bin(xac_resolve_lean_bin(opts, self_dir)))(), (
        lambda out_p:
            (
                lambda mod_p:
                    (
                        lambda stats_p:
                            (
                                lambda r0:
                                    (
                                        lambda r1:
                                            (
                                                lambda r2:
                                                    (
                                                        lambda r3:
                                                            (
                                                                lambda cmd:
                                                                    (
                                                                        lambda ex:
                                                                            (
                                                                                lambda rc:
                                                                                    (
                                                                                        lambda out:
                                                                                            (
                                                                                                lambda err:
                                                                                                    (
                                                                                                        lambda nrc:
                                                                                                            (
                                                                                                                (
                                                                                                                    (print(
                                                                                                                        bytes_concat(
                                                                                                                            [
                                                                                                                                "{\"ok\":true,\"stage\":\"lean\",\"file\":",
                                                                                                                                xac_json_str(orig_path),
                                                                                                                                ",\"stdout\":",
                                                                                                                                xac_json_str(out),
                                                                                                                                ",\"stderr\":",
                                                                                                                                xac_json_str(err),
                                                                                                                                ",\"rc\":0,\"ms\":",
                                                                                                                                xac_format_ms((sys_time_ns() - t0)),
                                                                                                                                "}"
                                                                                                                            ]
                                                                                                                        )
                                                                                                                    ), 0)[-1]
                                                                                                                    if al_num_eq(rc, 0)
                                                                                                                    else xac_emit_json_err("lean", xac_pick_err_msg(out, err, "alien-lean failed"), nrc, t0)
                                                                                                                )
                                                                                                                if al_truthy(opts.get("json"))
                                                                                                                else (xac_forward_io(out, err), nrc)[-1]
                                                                                                            )
                                                                                                    )(xac_norm_rc(rc))
                                                                                            )(nth(2, ex))
                                                                                    )(nth(1, ex))
                                                                            )(nth(0, ex))
                                                                    )(sys_exec(cmd, ""))
                                                            )(reverse(r3))
                                                    )((r2 if (stats_p is None) else xac_push_opt_flag(r2, "--stats", True)))
                                            )((r1 if (mod_p is None) else xac_push_opt_kv(r1, "--module", mod_p)))
                                    )((r0 if (out_p is None) else xac_push_opt_kv(r0, "--out", out_p)))
                            )(reverse([lean_bin, "--file", src_path]))
                    )(opts.get("stats"))
            )(opts.get("lean-module"))
    )(opts.get("lean-out")))

# Handle --lean mode: bundle imports, expand macros, optionally run alien-opt, and extract to Lean 4.
# !caps: (!io !fs !exec !try)
def xac_do_lean(opts: XacOpts, self_dir: str, t0: int) -> int:
    file_p = opts.get("file")
    if al_truthy(opts.get("no-typecheck")):
        return xac_err_opts(opts, "lean", "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)", 1, t0)
    elif al_truthy(xac_non_x64_target_p(opts)):
        return xac_err_opts(opts, "lean", ("--lean does not support --target " + opts.get("target")), 1, t0)
    elif (file_p is None):
        return xac_err_opts(opts, "lean", "--lean requires --file <path>", 1, t0)
    elif (not al_truthy(xac_regular_file_p(file_p))):
        return xac_err_opts(opts, "lean", ("input file not found: " + file_p), 1, t0)
    else:
        return xac_let_tagged(e(xac_err_opts(opts, "lean", e, 1, t0)), sym("bundled"), work_path0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e((xac_cleanup_bundle(bpair), xac_err_opts(opts, "lean", e, 1, t0))[-1]), sym("expanded"), work_path, mpair, xac_maybe_expand_macros(opts, self_dir, work_path0, bpair), (
            xac_let_ok_with(e((xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts, "opt", e, 1, t0))[-1]), (opt_pair(xac_run_egraph_opt(opts, self_dir, work_path)))(), (
                lambda rc:
                    (xac_cleanup_opt_pair(opt_pair), xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
            )(xac_run_lean_on(opts, self_dir, tail(opt_pair), file_p, t0)))
            if al_truthy(opts.get("opt"))
            else (
                lambda rc:
                    (xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
            )(xac_run_lean_on(opts, self_dir, work_path, file_p, t0))
        )))

# Invoke alien-render on a prepared source file to translate Alien into py, js, ts, rust, go, erl, cpp, or compact syntax.
# !caps: (!io !fs !exec !try)
def xac_run_render_on(opts: XacOpts, self_dir: str, src_path: str, orig_path: str, t0: int) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "render", e, 1, t0)), (render_bin(xac_resolve_render_bin(opts, self_dir)))(), (
        lambda lang_p:
            (
                lambda out_p:
                    (
                        lambda ann_p:
                            (
                                lambda stats_p:
                                    (
                                        lambda r0:
                                            (
                                                lambda r1:
                                                    (
                                                        lambda r2:
                                                            (
                                                                lambda r3:
                                                                    (
                                                                        lambda cmd:
                                                                            (
                                                                                lambda ex:
                                                                                    (
                                                                                        lambda rc:
                                                                                            (
                                                                                                lambda out:
                                                                                                    (
                                                                                                        lambda err:
                                                                                                            (
                                                                                                                lambda nrc:
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (print(
                                                                                                                                bytes_concat(
                                                                                                                                    [
                                                                                                                                        "{\"ok\":true,\"stage\":\"render\",\"file\":",
                                                                                                                                        xac_json_str(orig_path),
                                                                                                                                        ",\"lang\":",
                                                                                                                                        xac_json_str(lang_p),
                                                                                                                                        ",\"stdout\":",
                                                                                                                                        xac_json_str(out),
                                                                                                                                        ",\"stderr\":",
                                                                                                                                        xac_json_str(err),
                                                                                                                                        ",\"rc\":0,\"ms\":",
                                                                                                                                        xac_format_ms((sys_time_ns() - t0)),
                                                                                                                                        "}"
                                                                                                                                    ]
                                                                                                                                )
                                                                                                                            ), 0)[-1]
                                                                                                                            if al_num_eq(rc, 0)
                                                                                                                            else xac_emit_json_err("render", xac_pick_err_msg(out, err, "alien-render failed"), nrc, t0)
                                                                                                                        )
                                                                                                                        if al_truthy(opts.get("json"))
                                                                                                                        else (xac_forward_io(out, err), nrc)[-1]
                                                                                                                    )
                                                                                                            )(xac_norm_rc(rc))
                                                                                                    )(nth(2, ex))
                                                                                            )(nth(1, ex))
                                                                                    )(nth(0, ex))
                                                                            )(sys_exec(cmd, ""))
                                                                    )(reverse(r3))
                                                            )((r2 if (stats_p is None) else xac_push_opt_flag(r2, "--stats", True)))
                                                    )((r1 if (ann_p is None) else xac_push_opt_flag(r1, "--annotate", True)))
                                            )((r0 if (out_p is None) else xac_push_opt_kv(r0, "--out", out_p)))
                                    )(reverse([render_bin, "--file", src_path, "--lang", lang_p]))
                            )(opts.get("stats"))
                    )(opts.get("annotate"))
            )(opts.get("lean-out"))
    )(opts.get("render")))

# Handle --render mode: bundle imports, expand macros, optionally run alien-opt, and render to the target syntax.
# !caps: (!io !fs !exec !try)
def xac_do_render(opts: XacOpts, self_dir: str, t0: int) -> int:
    file_p = opts.get("file")
    if al_truthy(xac_non_x64_target_p(opts)):
        return xac_err_opts(opts, "render", ("--render does not support --target " + opts.get("target")), 1, t0)
    elif (file_p is None):
        return xac_err_opts(opts, "render", "--render requires --file <path>", 1, t0)
    elif (not al_truthy(xac_regular_file_p(file_p))):
        return xac_err_opts(opts, "render", ("input file not found: " + file_p), 1, t0)
    else:
        return xac_let_tagged(e(xac_err_opts(opts, "render", e, 1, t0)), sym("bundled"), work_path0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e((xac_cleanup_bundle(bpair), xac_err_opts(opts, "render", e, 1, t0))[-1]), sym("expanded"), work_path, mpair, xac_maybe_expand_macros(opts, self_dir, work_path0, bpair), (
            xac_let_ok_with(e((xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts, "opt", e, 1, t0))[-1]), (opt_pair(xac_run_egraph_opt(opts, self_dir, work_path)))(), (
                lambda rc:
                    (xac_cleanup_opt_pair(opt_pair), xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
            )(xac_run_render_on(opts, self_dir, tail(opt_pair), file_p, t0)))
            if al_truthy(opts.get("opt"))
            else (
                lambda rc:
                    (xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
            )(xac_run_render_on(opts, self_dir, work_path, file_p, t0))
        )))

# Return true if a path is a symlink or not a regular file via sys-lstat (guards --fmt-in-place without forking).
# !caps: (!fs-ro !try)
def xac_path_not_regular_p(path: Any) -> bool:
    return (
        True
        if (path is None)
        else (
            True
            if al_num_eq(al_len(path), 0)
            else al_or(xac_has_bad_ctrl_p(path), lambda: al_bool((not al_truthy(xac_lstat_regular_p(path)))))
        )
    )

# Tail-recursively replace every occurrence of needle in text with repl.
def xac_replace_all_loop(text: str, needle: str, repl: str, pos: int, acc: XacStrList) -> str:
    hit = string_find(text, needle, pos)
    if (hit < 0):
        return bytes_concat(reverse(cons(al_sub(text, pos, al_len(text)), acc)))
    else:
        return xac_replace_all_loop(text, needle, repl, al_wrap((hit + al_len(needle))), cons(repl, cons(al_sub(text, pos, hit), acc)))

# Rewrite temporary snapshot paths back to the user's original filename in formatter diagnostics.
def xac_replace_all(text: str, needle: str, repl: str) -> str:
    if (al_num_eq(al_len(needle), 0) or al_equal(needle, repl)):
        return text
    else:
        return xac_replace_all_loop(text, needle, repl, 0, None)

# Handle --fmt / --fmt-in-place / --fmt-check: validate safety constraints and invoke alien-fmt with requested pass toggles.
# !caps: (!io !fs !exec !try)
def xac_do_fmt(opts: XacOpts, self_dir: str, t0: int) -> int:
    file_p = opts.get("file")
    orig_p = xac_orig_label(opts, "file")
    in_place = opts.get("fmt-in-place")
    check_only = opts.get("fmt-check")
    if (file_p is None):
        return xac_err_opts(opts, "fmt", "--fmt requires --file <path>", 1, t0)
    elif (al_truthy(in_place) and al_truthy(check_only)):
        return xac_err_opts(opts, "fmt", "--fmt-in-place and --fmt-check are mutually exclusive", 1, t0)
    elif (al_truthy(in_place) and (not (opts.get("orig-file") is None))):
        return xac_err_opts(opts, "fmt", "--fmt-in-place requires a regular file path (not a pipe/fd stream)", 1, t0)
    elif (al_truthy(in_place) and al_truthy(xac_path_not_regular_p(file_p))):
        return xac_err_opts(opts, "fmt", ("--fmt-in-place refuses to overwrite symlink or non-regular file: " + orig_p), 1, t0)
    elif (not al_truthy(xac_regular_file_p(file_p))):
        return xac_err_opts(opts, "fmt", ("input file not found: " + orig_p), 1, t0)
    else:
        fres = xac_resolve_fmt_bin(opts, self_dir)
        if (head(fres) is None):
            return xac_err_opts(opts, "fmt", tail(fres), 1, t0)
        else:
            fmt_bin = tail(fres)
            r0 = [fmt_bin]
            r1 = (cons("-i", r0) if al_truthy(in_place) else r0)
            r2 = (cons("--check", r1) if al_truthy(check_only) else r1)
            r3 = (cons("--no-letstar", r2) if al_truthy(opts.get("no-letstar")) else r2)
            r4 = (cons("--no-thread", r3) if al_truthy(opts.get("no-thread")) else r3)
            r5 = (cons("--no-cond", r4) if al_truthy(opts.get("no-cond")) else r4)
            r6 = (cons("--no-and", r5) if al_truthy(opts.get("no-and")) else r5)
            cmd = reverse(cons(file_p, cons("--", r6)))
            ex = sys_exec(cmd, "")
            rc = nth(0, ex)
            out = xac_replace_all(nth(1, ex), file_p, orig_p)
            err = xac_replace_all(nth(2, ex), file_p, orig_p)
            nrc = xac_norm_rc(rc)
            if al_truthy(opts.get("json")):
                if al_num_eq(rc, 0):
                    print(
                        bytes_concat(
                            [
                                "{\"ok\":true,\"stage\":\"fmt\",\"file\":",
                                xac_json_str(orig_p),
                                ",\"in_place\":",
                                ("true" if al_truthy(in_place) else "false"),
                                ",\"check\":",
                                ("true" if al_truthy(check_only) else "false"),
                                ",\"stdout\":",
                                xac_json_str(out),
                                ",\"stderr\":",
                                xac_json_str(err),
                                ",\"rc\":0,\"ms\":",
                                xac_format_ms((sys_time_ns() - t0)),
                                "}"
                            ]
                        )
                    )
                    return 0
                else:
                    return xac_emit_json_err("fmt", xac_pick_err_msg(out, err, "alien-fmt failed"), nrc, t0)
            else:
                xac_forward_io(out, err)
                return nrc

# Validate ownership/permissions along --xao-cache ancestors and atomically cache a SHA-256-keyed multi-file bundle; pgdecide/pgsafe stay byte-identical to the linker's self-contained xal-pgsafe-defs-script (Phase 22 runs them without the st prelude; no /usr/bin/getent, e.g. macOS, rejects).
# !caps: (!fs-ro !exec !try)
def xac_ensure_bundle_cached(xao_dir: Any, bundle_src: str) -> XacResult[str]:
    if ((xao_dir is None) or
        al_num_eq(al_len(xao_dir), 0) or
        al_truthy(xac_has_bad_path_ctrl_p(xao_dir))):
        return cons(None, "invalid --xao-cache path")
    else:
        shit = xac_path_symlink_hit(xao_dir)
        if (not (shit is None)):
            return cons(None, ("Security error: refusing symlinked --xao-cache path: " + shit))
        else:
            script = ("set -eu; PATH=/usr/bin:/bin; umask 077; " + xac_sh_portable_fns() + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$2; case $directory in /*) ;; *) exit 1;; esac; chk_pfx \"$directory\"; me=$(id -u); " + "pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " + "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " + "parent=$directory; while :; do " + "if [ -e \"$parent\" ]; then " + "owner=$(st %u -- \"$parent\"); [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " + "mode=$(st %a -- \"$parent\"); " + "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$parent\" \"$mode\"; fi; " + "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " + "mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; _ua=$(st %u:%a -- \"$directory\"); { [ \"$_ua\" = \"$me:700\" ] || [ \"$_ua\" = \"$me:2700\" ]; }; " + "t=$(mktemp -- \"$directory/.bundle.XXXXXXXX\"); trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; " + "digest=$(sha256_ < \"$t\"); f=$directory/_bundle_${digest%% *}.aln; " + "if [ ! -L \"$f\" ] && [ -f \"$f\" ] && [ \"$(st %u:%a:%h -- \"$f\")\" = \"$me:600:1\" ] && cmp -s -- \"$t\" \"$f\"; then :; " + "else mv_t \"$t\" \"$f\"; fi; printf %s \"$f\"")
            phys = xac_realpath_missing(xao_dir)
            ex = (
                sys_exec(["/bin/sh", "-c", script, "_", xao_dir, phys], bundle_src)
                if stringp(phys)
                else [1, "", ""]
            )
            if al_num_eq(head(ex), 0):
                return cons(True, head(tail(ex)))
            else:
                return cons(None, ("Cannot prepare source bundle in private XAO cache: " + xao_dir))

# Return true iff source text src contains none of the conservative actor/import/socket needles.
def xac_acr_no_needles_p(src: str, needles: XacStrList) -> bool:
    if (needles is None):
        return True
    elif (string_find(src, head(needles), 0) >= 0):
        return None
    else:
        return xac_acr_no_needles_p(src, tail(needles))

# Conservatively check whether single-file source path is strictly actor-free for stock delegation under --acr.
# The reader folds ASCII case in every symbol (`SPAWN`, `|Import|` and `DefMacro` name the lowercase forms), so the
# lowercase needles are matched against an ASCII-lowercased copy of the source.
# !caps: (!fs-ro !try)
def xac_acr_source_actor_free_p(path: str) -> bool:
    r = xa_try((lambda : read_file(path)))
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        return xac_acr_no_needles_p(string_downcase(al_at(r, 1)), [
            "import",
            "load",
            "include",
            "require",
            "defmacro",
            "spawn",
            "self",
            "send",
            "recv",
            "receive",
            "monitor",
            "!actors",
            "supervisor",
            "link",
            "unlink",
            "trap-exit",
            "exit-actor",
            "epoll",
            "__acr",
            "acr-",
            "acr_",
            "unix-",
            "node-",
            "future",
            "pmap",
            "pfold",
            "par-run",
            "par-let",
            "proc-",
            "sys-exec",
            "read-line",
            "mmap-file",
            "xa-jit"
        ])

# Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
# local
# !caps: (!io !fs !net !exec !try)
def xac_do_compile_file_ex(opts: XacOpts, file_p: str, compiler: str, self_dir: str, t0: int, lib_ok: bool) -> int:
    acr_fp = (
        (
            (
                (
                    (
                        (
                            (xac_acr_source_actor_free_p(file_p) if (not al_truthy(xac_apple_target_p(opts))) else None)
                            if (not al_truthy(xac_a64_target_p(opts)))
                            else None
                        )
                        if (opts.get("no-actor-fastpath") is None)
                        else None
                    )
                    if (opts.get("acr-workers") is None)
                    else None
                )
                if (opts.get("acr-rt-qos") is None)
                else None
            )
            if (opts.get("acr-coop") is None)
            else None
        )
        if al_truthy(opts.get("acr"))
        else None
    )
    opts0 = (map_put(opts, "acr-fastpath", True) if al_truthy(acr_fp) else opts)
    eff_opts = (
        map_put(opts0, "xao-cache", xac_path_join(xac_dirname(file_p), ".alien_xao_cache"))
        if (al_truthy(opts0.get("auto-xao")) and (opts0.get("xao-cache") is None))
        else opts0
    )
    xao_dir = eff_opts.get("xao-cache")
    use_xao = (al_bool((not (xao_dir is None))) and al_bool((eff_opts.get("opt") is None)))
    if al_truthy(use_xao):
        sec_err = xac_unsupported_xao_flags_err(eff_opts, ("--auto-xao" if al_truthy(eff_opts.get("auto-xao")) else "--xao-cache"))
        if (not (sec_err is None)):
            return xac_err_opts(eff_opts, "compile", sec_err, 1, t0)
        else:
            dres = xac_resolve_entry_deps_ex(eff_opts, file_p, lib_ok)
            if al_eq(head(dres), sym("err")):
                return xac_err_opts(eff_opts, "compile", tail(dres), 1, t0)
            elif al_eq(head(dres), sym("direct")):
                return xac_do_compile_with(map_put(map_put(eff_opts, "xao-files", [file_p]), "xao-nan-fallback", True), compiler, self_dir, t0)
            else:
                bsrc = xac_concat_pair_contents_loop(tail(dres), None)
                return xac_let_ok_with(e(xac_err_opts(eff_opts, "compile", e, 1, t0)), (cached(xac_ensure_bundle_cached(xao_dir, bsrc)))(), xac_do_compile_with(map_put(map_put(map_put(eff_opts, "orig-file", xac_orig_label(eff_opts, "file")), "xao-files", [cached]), "xao-nan-fallback", True), compiler, self_dir, t0))
    else:
        return xac_let_tagged(e(xac_err_opts(eff_opts, "compile", e, 1, t0)), sym("bundled"), work_path, bpair, xac_prepare_bundled_file_ex(eff_opts, file_p, lib_ok, self_dir, cons(None, compiler)), (
            lambda opts_w:
                (
                    xac_let_tagged(e((xac_cleanup_bundle(bpair), xac_err_opts(opts_w, "opt", e, 1, t0))[-1]), sym("expanded"), mac_path, mpair, xac_macro_source_input(opts_w, cons(None, compiler), work_path, bpair, True), xac_let_ok_with(e((xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts_w, "opt", e, 1, t0))[-1]), (opt_pair(xac_run_egraph_opt(opts_w, self_dir, mac_path)))(), (
                        lambda rc:
                            (xac_cleanup_opt_pair(opt_pair), xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
                    )(xac_do_compile_with(map_put(opts_w, "file", tail(opt_pair)), compiler, self_dir, t0))))
                    if al_truthy(opts_w.get("opt"))
                    else (
                        lambda mac:
                            (
                                lambda mpair:
                                    (
                                        lambda run_opts:
                                            (
                                                lambda rc:
                                                    (xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
                                            )(xac_do_compile_with(run_opts, compiler, self_dir, t0))
                                    )((map_put(opts_w, "file", tail(mpair)) if al_truthy(mpair) else opts_w))
                            )((tail(mac) if al_eq(head(mac), sym("expanded")) else None))
                    )(xac_macro_compile_input(opts_w, cons(None, compiler), work_path, bpair))
                )
        )(map_put(map_put(eff_opts, "orig-file", xac_orig_label(eff_opts, "file")), "file", work_path)))

# Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes.
# !caps: (!io !fs !net !exec !try)
def xac_do_compile_file(opts: XacOpts, file_p: str, compiler: str, self_dir: str, t0: int) -> int:
    return xac_do_compile_file_ex(opts, file_p, compiler, self_dir, t0, None)

# Compare precomputed stat tuples for output and input, falling back to realpath / test -ef only when size/mtime/mode match.
# local
# !caps: (!fs-ro !exec !try)
def xac_output_alias_sts_p(output: Any, out_st: Any, input: Any, in_st: Any) -> bool:
    if ((output is None) or (out_st is None) or (input is None) or (in_st is None)):
        return None
    elif ((not al_equal(nth(0, out_st), nth(0, in_st))) or
        (not al_equal(nth(1, out_st), nth(1, in_st))) or
        (not al_num_eq(nth(2, out_st), nth(2, in_st)))):
        return None
    else:
        ro = xac_realpath(output)
        ri = xac_realpath(input)
        if (al_truthy(ro) and al_truthy(ri) and al_equal(ro, ri)):
            return True
        else:
            return al_bool(al_num_eq(head(sys_exec(["/bin/sh", "-c", "[ \"$1\" -ef \"$2\" ]", "_", output, input], "")), 0))

# Check whether output (with precomputed sys-stat tuple out-st) aliases input, falling back to shell test -ef only for distinct canonical paths sharing size/mtime/mode (hard links).
# !caps: (!fs-ro !exec !try)
def xac_output_alias_st_p(output: Any, out_st: Any, input: Any) -> bool:
    if ((output is None) or (out_st is None) or (input is None)):
        return None
    else:
        return xac_output_alias_sts_p(output, out_st, input, xac_try_stat(input))

# Check whether two existing paths refer to the same file without forking in the common non-hardlink case.
# !caps: (!fs-ro !exec !try)
def xac_output_alias_p(output: Any, input: Any) -> bool:
    if ((output is None) or (input is None)):
        return None
    else:
        return xac_output_alias_st_p(output, xac_try_stat(output), input)

# Scan every non-comment manifest entry to ensure a build output path does not alias any manifest input file.
# !caps: (!exec !fs-ro !try)
def xac_manifest_output_alias_loop(text: str, pos: int, output: str, out_st: Any, man_dir: Any) -> bool:
    if (pos >= al_len(text)):
        return None
    else:
        nl = string_find(text, "\n", pos)
        end = (al_len(text) if (nl < 0) else nl)
        entry = xac_trim(al_sub(text, pos, end))
        if ((al_len(entry) > 0) and
            (not al_num_eq(al_at(entry, 0), 35)) and
            al_truthy(xac_output_alias_st_p(output, out_st, (
                xac_path_join(man_dir, entry)
                if (al_truthy(man_dir) and
                    (not al_truthy(xac_abs_path_p(entry))) and
                    (not al_truthy(xac_regular_file_p(entry))))
                else entry
            )))):
            return True
        else:
            return xac_manifest_output_alias_loop(text, al_wrap((end + 1)), output, out_st, man_dir)

# Check whether a proposed build output aliases the compiler, source, manifest, or manifest members, reusing cached stat tuples.
# local
# !caps: (!exec !fs-ro !try)
def xac_build_output_alias_with_st_p(opts: XacOpts, output: Any, compiler: str, comp_st: Any, file_st: Any) -> bool:
    if (output is None):
        return None
    else:
        out_st = xac_try_stat(output)
        if (out_st is None):
            return None
        else:
            manifest = opts.get("manifest")
            file_p = opts.get("file")
            return al_or(
                (
                    xac_output_alias_st_p(output, out_st, compiler)
                    if (comp_st is None)
                    else xac_output_alias_sts_p(output, out_st, compiler, comp_st)
                ),
                lambda: al_or(
                    (None if (file_p is None) else (xac_output_alias_st_p(output, out_st, file_p) if (file_st is None) else xac_output_alias_sts_p(output, out_st, file_p, file_st))),
                    lambda: al_or(
                        xac_output_alias_st_p(output, out_st, manifest),
                        lambda: (
                            xac_manifest_output_alias_loop(read_file(manifest), 0, output, out_st, (xac_dirname(manifest) if al_truthy(opts.get("xao-cache")) else None))
                            if al_truthy(manifest)
                            else None
                        )
                    )
                )
            )

# Check whether a proposed build output aliases the compiler binary, source file, manifest, or any manifest member.
# !caps: (!exec !fs-ro !try)
def xac_build_output_alias_p(opts: XacOpts, output: Any, compiler: str) -> bool:
    return xac_build_output_alias_with_st_p(opts, output, compiler, None, None)

# Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
# `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
# their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
# `strict` (whole-program build, one flat scope) also rejects private `def-` collisions; XAO builds give every file its
# own scope for private helpers (a private helper may shadow a public name of another file inside its own unit), so only
# two PUBLIC definitions of one name in different files are an error there.
# Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil for other forms.
def xac_dup_def_name(f: Any) -> Any:
    if (pairp(f) and
        pairp(tail(f)) and
        symbolp(head(f)) and
        (al_equal(str(head(f)), "def") or
            al_equal(str(head(f)), "defun") or
            al_equal(str(head(f)), "def-") or
            al_equal(str(head(f)), "defun-local"))):
        hdr = nth(1, f)
        nm = (hdr if symbolp(hdr) else (head(hdr) if (pairp(hdr) and symbolp(head(hdr))) else None))
        if al_truthy(nm):
            return cons(str(nm), (al_equal(str(head(f)), "def") or al_equal(str(head(f)), "defun")))
        else:
            return None
    else:
        return None

# Scan one file's top-level forms for cross-file duplicate definitions under strict or public-only rules.
def xac_dup_scan_forms(forms: list[Any], path: str, seen: XacDupSeenMap, strict: bool) -> Any:
    if (forms is None):
        return seen
    else:
        d = xac_dup_def_name(head(forms))
        nm = (head(d) if al_truthy(d) else None)
        prev = (seen.get(nm) if al_truthy(nm) else None)
        pub_path = (tail(prev) if al_truthy(prev) else None)
        if (nm is None):
            return xac_dup_scan_forms(tail(forms), path, seen, strict)
        elif (al_truthy(strict) and al_truthy(prev) and (not al_equal(head(prev), path))):
            return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")")
        elif (al_truthy(tail(d)) and al_truthy(pub_path) and (not al_equal(pub_path, path))):
            return ("Duplicate definition of " + nm + " (in " + pub_path + " and " + path + ")")
        else:
            return xac_dup_scan_forms(tail(forms), path, map_put(seen, nm, cons(
                (head(prev) if al_truthy(prev) else path),
                ((pub_path if al_truthy(pub_path) else path) if al_truthy(tail(d)) else pub_path)
            )), strict)

# Parse and check a list of manifest files for duplicate top-level definitions across files.
# !caps: !fs-ro
def xac_dup_scan_files(paths: XacStrList, seen: XacDupSeenMap, strict: bool) -> Any:
    if (paths is None):
        return None
    else:
        pr = xac_parse_lisp(read_file(head(paths)))
        r = (xac_dup_scan_forms(tail(pr), head(paths), seen, strict) if al_truthy(head(pr)) else seen)
        if stringp(r):
            return r
        else:
            return xac_dup_scan_files(tail(paths), r, strict)

# Resolve non-comment regular file paths listed in a manifest for cross-file duplicate checking.
# !caps: (!fs-ro !try)
def xac_manifest_dup_paths(text: str, pos: int, man_dir: str, acc: XacStrList) -> XacStrList:
    if (pos >= al_len(text)):
        return reverse(acc)
    else:
        nl = string_find(text, "\n", pos)
        end = (al_len(text) if (nl < 0) else nl)
        entry = xac_trim(al_sub(text, pos, end))
        p = (
            xac_path_join(man_dir, entry)
            if ((not al_truthy(xac_abs_path_p(entry))) and (not al_truthy(xac_regular_file_p(entry))))
            else entry
        )
        return xac_manifest_dup_paths(text, al_wrap((end + 1)), man_dir, (
            cons(p, acc)
            if ((al_len(entry) > 0) and
                (not al_num_eq(al_at(entry, 0), 35)) and
                al_truthy(xac_regular_file_p(p)))
            else acc
        ))

# Run cross-file duplicate definition validation over all files referenced by a manifest.
# !caps: (!fs-ro !try)
def xac_manifest_dup_err(manifest: str, strict: bool) -> Any:
    return xac_dup_scan_files(xac_manifest_dup_paths(read_file(manifest), 0, xac_dirname(manifest), None), {}, strict)

# Name defined by a top-level `def`/`defun`/`def-`/`defun-local` form (plain or generic `(name tp ...)` header), or nil.
def xac_top_def_name(f: Any) -> Any:
    if (pairp(f) and
        symbolp(head(f)) and
        pairp(tail(f)) and
        al_truthy(xac_str_list_contains_p(["def", "defun", "def-", "defun-local"], str(head(f))))):
        nm = nth(1, f)
        if symbolp(nm):
            return str(nm)
        elif (pairp(nm) and symbolp(head(nm)) and pairp(tail(nm))):
            return str(head(nm))
        else:
            return None
    else:
        return None

# True when a top-level `(export ...)` form's symbol list names `nm`.
def xac_export_names_p(syms: Any, nm: str) -> bool:
    if (not pairp(syms)):
        return None
    elif (symbolp(head(syms)) and al_equal(str(head(syms)), nm)):
        return True
    else:
        return xac_export_names_p(tail(syms), nm)

# Scan top-level forms into `#(cli-main-public fn-defined exports-seen cli-main-listed)` for `xac-run-shadowed-p`.
def xac_run_shadow_scan(forms: Any, fn: str, acc: list[Any]) -> list[Any]:
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        hd = (str(head(f)) if (pairp(f) and symbolp(head(f))) else "")
        nm = xac_top_def_name(f)
        return xac_run_shadow_scan(tail(forms), fn, ([
            al_at(acc, 0),
            al_at(acc, 1),
            True,
            al_or(al_at(acc, 3), lambda: xac_export_names_p(tail(f), "xa-cli-main"))
        ] if al_equal(hd, "export") else (acc if (nm is None) else [
            al_or(
                al_at(acc, 0),
                lambda: (al_equal(nm, "xa-cli-main") and (al_equal(hd, "def") or al_equal(hd, "defun")))
            ),
            al_or(al_at(acc, 1), lambda: al_equal(nm, fn)),
            al_at(acc, 2),
            al_at(acc, 3)
        ])))

# A compiled program whose exported `xa-cli-main` owns argv ignores `--call`, so `--run <fn>` naming another
# top-level function of the entry file would silently run `xa-cli-main` instead (`--jit-aln` calls `fn`).
# !caps: (!fs-ro !try)
def xac_run_shadowed_p(path: str, fn: Any) -> bool:
    if ((not stringp(fn)) or al_equal(string_downcase(fn), "xa-cli-main")):
        return None
    else:
        r = xa_try((lambda : read_file(path)))
        txt = (al_at(r, 1) if al_eq(al_at(r, 0), sym("ok")) else "")
        if (string_find(string_downcase(txt), "xa-cli-main", 0) < 0):
            return None
        else:
            pr = try_parse_lisp(txt)
            if (not al_eq(al_at(pr, 0), sym("ok"))):
                return None
            else:
                acc = xac_run_shadow_scan(al_at(pr, 1), string_downcase(fn), [None, None, None, None])
                return (
                    (
                        (True if (not al_truthy(al_at(acc, 2))) else al_at(acc, 3))
                        if al_truthy(al_at(acc, 1))
                        else None
                    )
                    if al_truthy(al_at(acc, 0))
                    else None
                )

# Guard a writable output path against empty strings, control chars, symlinks, input aliasing, and directories.
# !caps: (!fs-ro !exec !try)
def xac_validate_out_path(opts: XacOpts, flag: str, out_p: Any, compiler: str) -> Any:
    if (out_p is None):
        return None
    elif (al_num_eq(al_len(out_p), 0) or al_truthy(xac_has_bad_path_ctrl_p(out_p))):
        return ("invalid " + flag + " path: " + out_p)
    else:
        shit = xac_path_symlink_hit(out_p)
        if (not (shit is None)):
            return ("Security error: refusing symlinked " + flag + " path: " + shit)
        elif al_truthy(xac_build_output_alias_p(opts, out_p, compiler)):
            return (flag + " aliases a compiler input")
        elif al_truthy((lambda st: (nth(3, st) if al_truthy(st) else None))(xac_try_stat(out_p))):
            return (flag + " path is a directory: " + out_p)
        else:
            return None

# Validate all active object/link/header output paths and check for output-to-header aliasing.
# !caps: (!fs-ro !exec !try)
def xac_validate_obj_outputs(opts: XacOpts, compiler: str) -> Any:
    out_obj = opts.get("out-obj")
    link_exe = opts.get("link-exe")
    link_shared = opts.get("link-shared")
    link_static = opts.get("link-staticlib")
    hdr = opts.get("emit-header")
    primary = (
        out_obj
        if al_truthy(out_obj)
        else (link_exe if al_truthy(link_exe) else (link_shared if al_truthy(link_shared) else link_static))
    )
    e1 = xac_validate_out_path(opts, "--out-obj", out_obj, compiler)
    e2 = (e1 if al_truthy(e1) else xac_validate_out_path(opts, "--link-exe", link_exe, compiler))
    e3 = (e2 if al_truthy(e2) else xac_validate_out_path(opts, "--link-shared", link_shared, compiler))
    e4 = (
        e3
        if al_truthy(e3)
        else xac_validate_out_path(opts, "--link-staticlib", link_static, compiler)
    )
    mm = opts.get("emit-modulemap")
    e5 = (e4 if al_truthy(e4) else xac_validate_out_path(opts, "--emit-header", hdr, compiler))
    e6 = (e5 if al_truthy(e5) else xac_validate_out_path(opts, "--emit-modulemap", mm, compiler))
    if (not (e6 is None)):
        return e6
    elif ((not (hdr is None)) and
        (not (primary is None)) and
        (al_equal(hdr, primary) or al_truthy(xac_output_alias_p(hdr, primary)))):
        return "--emit-header path aliases the primary build output"
    elif ((not (mm is None)) and
        (not (primary is None)) and
        (al_equal(mm, primary) or al_truthy(xac_output_alias_p(mm, primary)))):
        return "--emit-modulemap path aliases the primary build output"
    elif ((not (mm is None)) and
        (not (hdr is None)) and
        (al_equal(mm, hdr) or al_truthy(xac_output_alias_p(mm, hdr)))):
        return "--emit-modulemap path aliases the --emit-header path"
    else:
        return None

# Top-level compile mode dispatcher with optional precomputed sys-stat tuple for --file.
# local
# !caps: (!io !fs !net !exec !try)
def xac_do_compile_st(opts: XacOpts, self_dir: str, t0: int, cached_file_st: Any) -> int:
    file_p = opts.get("file")
    man_p = opts.get("manifest")
    file_st = (
        None
        if (file_p is None)
        else (cached_file_st if al_truthy(cached_file_st) else xac_try_stat(file_p))
    )
    if (al_truthy(opts.get("sandbox")) or al_truthy(opts.get("safe-jit"))):
        return xac_err_opts(opts, "cli", "--sandbox and --safe-jit require --jit-aln <path>", 1, t0)
    elif ((file_p is None) and (man_p is None)):
        return xac_err_opts(opts, "cli", "provide --file <path>, --aln-manifest <path>, --jit-aln <path>, --compile-daemon, or --assemble <dir>", 1, t0)
    elif ((not (file_p is None)) and (not al_truthy(xac_stat_regular_p(file_st)))):
        return xac_err_opts(opts, "cli", ("input file not found: " + file_p), 1, t0)
    elif ((not (man_p is None)) and (not al_truthy(xac_regular_file_p(man_p)))):
        return xac_err_opts(opts, "cli", ("manifest file not found: " + man_p), 1, t0)
    elif ((not (file_p is None)) and al_truthy(xac_run_shadowed_p(file_p, opts.get("run")))):
        return xac_err_opts(opts, "run", ("--run " + opts.get("run") + " would run xa-cli-main instead: the program exports xa-cli-main, which owns argv" + " and ignores --call (pass --run xa-cli-main to run the script entry, or use --jit-aln to call " + opts.get("run") + ")"), 1, t0)
    else:
        dup_err = (
            None
            if (man_p is None)
            else xac_manifest_dup_err(man_p, al_bool((opts.get("xao-cache") is None)))
        )
        if stringp(dup_err):
            return xac_err_opts(opts, "compile", dup_err, 1, t0)
        else:
            lib_err = xac_validate_lib_dir(opts)
            if (not (lib_err is None)):
                return xac_err_opts(opts, "cli", lib_err, 1, t0)
            else:
                return xac_let_ok_with(e(xac_err_opts(opts, "compile", e, 1, t0)), (comp_pair(xac_resolve_compiler_st(opts, self_dir)))(), (
                    lambda compiler, comp_st, binary, obj_err:
                        (xac_err_opts(opts, "compile", obj_err, 1, t0) if (not (obj_err is None)) else (xac_err_opts(opts, "compile", "output aliases a compiler input", 1, t0) if al_truthy(xac_build_output_alias_with_st_p(opts, binary, compiler, comp_st, file_st)) else (xac_do_compile_file_ex(opts, file_p, compiler, self_dir, t0, True) if al_truthy(file_p) else xac_do_compile_with(opts, compiler, self_dir, t0))))
                )(head(comp_pair), tail(comp_pair), opts.get("bin"), xac_validate_obj_outputs(opts, head(comp_pair))))

# Top-level compile mode dispatcher: validate inputs, duplicate definitions, --lib-dir, --run shadowing and output aliasing before building.
# !caps: (!io !fs !net !exec !try)
def xac_do_compile(opts: XacOpts, self_dir: str, t0: int) -> int:
    return xac_do_compile_st(opts, self_dir, t0, None)

# The limits are spliced unquoted into the daemon request: digits only, positive, no bignums.
def xac_eval_limit_ok_p(s: Any) -> bool:
    return (al_bool((al_len(s) <= 18)) if al_truthy(xac_pos_uint_str(s)) else None)

# Resolve and authenticate the local endpoint, then require the daemon to run the selected compiler build before
# sending the eval request: a daemon left over from a replaced compiler would otherwise evaluate with the stale build
# (`--fast` builds cold in that case).
# local
# !caps: (!fs-ro !exec !try)
def xac_eval_rpc(opts: XacOpts, compiler: str, req: str) -> XacResult[str]:
    return xac_let_ok((endpoint(xac_daemon_client_endpoint(opts, compiler)))(), (
        lambda sock:
            (
                lambda idr:
                    (idr if (head(idr) is None) else (xac_ux_rpc(sock, req, "7s", "7000") if al_truthy(xac_daemon_identity_matches_p(idr, tail(endpoint))) else cons(
                        None,
                        "the daemon runs a different compiler build (restart it: --daemon-stop, then --daemon-start)"
                    )))
            )(xac_ux_rpc(sock, "(identity)", "7s", "7000"))
    )(head(endpoint)))

# Handle --eval-fast: validate limits/syntax, check daemon socket trust and compiler identity, and run a sandboxed
# eval RPC over AF_UNIX.
# !caps: (!io !fs !net !exec !try)
def xac_do_eval_fast(opts: XacOpts, self_dir: str, t0: int) -> int:
    fn_name = opts.get("run")
    if (fn_name is None):
        return xac_err_opts(opts, "eval-fast", "--eval-fast requires --run <fn>", 1, t0)
    else:
        code_str = opts.get("eval-fast")
        args_str = al_map_get_or(opts, "args", "()")
        caps_str = al_map_get_or(opts, "caps", "none")
        max_bytes = al_map_get_or(opts, "max-bytes", "1048576")
        max_steps = al_map_get_or(opts, "max-steps", "1000000")
        if (al_len(code_str) > 1048576):
            return xac_err_opts(opts, "eval-fast", "eval-fast expression exceeds 1048576 byte limit", 1, t0)
        elif (al_len(args_str) > 1048576):
            return xac_err_opts(opts, "eval-fast", "eval-fast --args exceeds 1048576 byte limit", 1, t0)
        elif (not (al_truthy(xac_eval_limit_ok_p(max_bytes)) and al_truthy(xac_eval_limit_ok_p(max_steps)))):
            return xac_err_opts(opts, "eval-fast", "--max-bytes and --max-steps must be positive decimal integers (at most 18 digits)", 1, t0)
        elif (al_truthy(xac_has_bad_ctrl_p(code_str)) or
            al_truthy(xac_has_bad_ctrl_p(fn_name)) or
            al_truthy(xac_has_bad_ctrl_p(args_str)) or
            al_truthy(xac_has_bad_ctrl_p(caps_str))):
            return xac_err_opts(opts, "eval-fast", "unsafe control character in eval-fast input", 1, t0)
        else:
            return xac_let_ok_with(e(xac_err_opts(opts, "eval-fast", ("parse error: " + e), 1, t0)), _pchk(xac_parse_lisp(code_str))(), (
                lambda no_tc_part:
                    (
                        lambda req:
                            xac_let_ok_with(e(
                                xac_err_opts(opts, "eval-fast", (
                                    "eval-fast requires a running daemon (run --daemon-start first)"
                                    if al_equal(e, "daemon not running")
                                    else e
                                ), 1, t0)
                            ), (compiler(xac_resolve_compiler(opts, self_dir)))(rep(xac_eval_rpc(opts, compiler, req))), ((
                                lambda val_s:
                                    (
                                        lambda ms:
                                            ((
                                                print(
                                                    bytes_concat(
                                                        [
                                                            "{\"ok\":true,\"stage\":\"eval-fast\",\"fn\":",
                                                            xac_json_str(fn_name),
                                                            ",\"result\":",
                                                            xac_json_str(val_s),
                                                            ",\"ms\":",
                                                            ms,
                                                            "}"
                                                        ]
                                                    )
                                                )
                                                if al_truthy(opts.get("json"))
                                                else print(val_s)
                                            ), 0)[-1]
                                    )(xac_format_ms((sys_time_ns() - t0)))
                            )(al_sub(rep, 3, al_len(rep))) if al_truthy(xac_starts_with_p(rep, "OK ")) else ((
                                lambda emsg:
                                    (
                                        xac_emit_json_err_fn("eval-fast", emsg, fn_name, 1, t0)
                                        if al_truthy(opts.get("json"))
                                        else (xac_write_stderr(("xa_cli: error: " + emsg + "\n")), 1)[-1]
                                    )
                            )(al_sub(rep, 4, al_len(rep))) if al_truthy(xac_starts_with_p(rep, "ERR ")) else xac_err_opts(opts, "eval-fast", ("unexpected daemon reply: " + rep), 1, t0))))
                    )(bytes_concat(
                            [
                                "(eval ",
                                xac_lisp_str(code_str),
                                " ",
                                xac_lisp_str(fn_name),
                                " ",
                                xac_lisp_str(args_str),
                                " ",
                                xac_lisp_str(caps_str),
                                " ",
                                max_bytes,
                                " ",
                                max_steps,
                                no_tc_part,
                                ")"
                            ]
                        ))
            )((" t" if al_truthy(opts.get("no-typecheck")) else (" strict" if al_truthy(opts.get("strict-types")) else ""))))

# Locate a trusted Lean 4 executable in PATH or owner-verified ~/.local/~/.elan directories.
# !caps: (!fs-ro !exec !try)
def xac_probe_lean_exe() -> Any:
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd], "")
    out = xac_trim(nth(1, ex))
    if ((al_len(out) > 0) and al_truthy(xac_executable_p(out))):
        return out
    else:
        return None

# Tail-recursively count occurrences of a single byte value in text using bytes-find-byte.
def xac_count_byte_loop(text: str, b: int, pos: int, acc: int) -> int:
    hit = bytes_find_byte(text, pos, b)
    if (hit < 0):
        return acc
    else:
        return xac_count_byte_loop(text, b, al_wrap((hit + 1)), al_wrap((acc + 1)))

# Tail-recursively count non-overlapping occurrences of a multi-byte substring.
def xac_count_substr_loop(text: str, needle: str, pos: int, nlen: int, acc: int) -> int:
    hit = string_find(text, needle, pos)
    if (hit < 0):
        return acc
    else:
        return xac_count_substr_loop(text, needle, (hit + nlen), nlen, (acc + 1))

# Count occurrences of needle in text, dispatching single-byte needles to the fast byte scanner.
def xac_count_substr(text: Any, needle: Any) -> int:
    if ((text is None) or (needle is None) or al_num_eq(al_len(needle), 0)):
        return 0
    elif al_num_eq(al_len(needle), 1):
        return xac_count_byte_loop(text, al_at(needle, 0), 0, 0)
    else:
        return xac_count_substr_loop(text, needle, 0, al_len(needle), 0)

# Count lines in a text buffer for verification summary metrics.
def xac_count_lines(text: Any) -> int:
    if ((text is None) or al_num_eq(al_len(text), 0)):
        return 0
    else:
        nls = xac_count_substr(text, "\n")
        if al_num_eq(al_at(text, -1), 10):
            return nls
        else:
            return (nls + 1)

# Check whether a byte can start a Lean 4 identifier (ASCII letter or underscore).
def xac_lean_ident_start_p(c: int) -> bool:
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        ((al_bool((c >= 65)) and al_bool((c <= 90))) or al_bool(al_num_eq(c, 95)))
    )

# Check whether a byte can continue a Lean 4 identifier (alphanumeric, underscore, or prime).
def xac_lean_ident_char_p(c: int) -> bool:
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        (
            (al_bool((c >= 65)) and al_bool((c <= 90))) or
            (
                (al_bool((c >= 48)) and al_bool((c <= 57))) or
                (al_bool(al_num_eq(c, 95)) or al_bool(al_num_eq(c, 39)))
            )
        )
    )

# Advance past a Lean 4 character literal (including escapes and UTF-8 code points) when scanning Lean source.
def xac_lean_skip_char(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 39) or al_num_eq(c, 10) or al_num_eq(c, 13)):
            return i
        elif al_num_eq(c, 92):
            if (al_wrap((i + 1)) >= n):
                return i
            else:
                e1 = al_at(s, al_wrap((i + 1)))
                close_pos = (al_wrap((i + 4)) if al_num_eq(e1, 120) else (al_wrap((i + 6)) if al_num_eq(e1, 117) else (al_wrap((i + 10)) if al_num_eq(e1, 85) else al_wrap((i + 2)))))
                if ((close_pos < n) and al_num_eq(al_at(s, close_pos), 39)):
                    return al_wrap((close_pos + 1))
                else:
                    return i
        else:
            w = (1 if (c < 128) else (2 if ((c >= 192) and (c < 224)) else (3 if ((c >= 224) and (c < 240)) else (4 if (c >= 240) else 1))))
            close_pos = al_wrap((i + w))
            if ((close_pos < n) and al_num_eq(al_at(s, close_pos), 39)):
                return al_wrap((close_pos + 1))
            else:
                return i

# Identify Lean 4 soundness-bypassing tokens (sorry, admit, sorryAx, axiom, opaque, unsafe, extern, partial, native_decide).
# Extraction leaves unmodelled results to an explicit AValModel, so no `opaque` constant is ever legitimate output.
def xac_lean_forbidden_tok_p(tok: str) -> bool:
    return (
        al_equal(tok, "sorry") or
        (
            al_equal(tok, "admit") or
            (
                al_equal(tok, "sorryAx") or
                (
                    al_equal(tok, "axiom") or
                    (
                        al_equal(tok, "opaque") or
                        (
                            al_equal(tok, "unsafe") or
                            (
                                al_equal(tok, "implemented_by") or
                                (al_equal(tok, "extern") or (al_equal(tok, "partial") or al_equal(tok, "native_decide")))
                            )
                        )
                    )
                )
            )
        )
    )

# Scan Lean 4 output lines for any case-insensitive 'warning:' diagnostic.
def xac_has_lean_warning_loop(text: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        nl = xac_find_nl(text, i, n)
        line = string_downcase(al_sub(text, i, nl))
        nxt = (al_wrap((nl + 1)) if (nl < n) else n)
        if al_truthy(xac_str_contains_p(line, "warning:")):
            return True
        else:
            return xac_has_lean_warning_loop(text, nxt, n)

# Return true if Lean 4 kernel output contains any warning line.
def xac_has_lean_warning_p(text: Any) -> bool:
    if (text is None):
        return None
    else:
        return xac_has_lean_warning_loop(text, 0, al_len(text))

# Skip from '--' through the end of the current line in Lean 4 source.
def xac_lean_skip_line_comment(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_num_eq(al_at(s, i), 10):
        return al_wrap((i + 1))
    else:
        return xac_lean_skip_line_comment(s, al_wrap((i + 1)), n)

# Skip nested Lean 4 '/- ... -/' block comments while tracking nesting depth.
def xac_lean_skip_block_comment(s: str, i: int, n: int, depth: int) -> int:
    if ((i >= n) or (depth <= 0)):
        return i
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 47) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 45)):
            return xac_lean_skip_block_comment(s, al_wrap((i + 2)), n, al_wrap((depth + 1)))
        elif (al_num_eq(c, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 47)):
            return xac_lean_skip_block_comment(s, al_wrap((i + 2)), n, al_wrap((depth - 1)))
        else:
            return xac_lean_skip_block_comment(s, al_wrap((i + 1)), n, depth)

# Skip a double-quoted Lean 4 string literal, respecting backslash escapes.
def xac_lean_skip_str(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return al_wrap((i + 1))
        elif al_num_eq(c, 92):
            return xac_lean_skip_str(s, al_wrap((i + 2)), n)
        else:
            return xac_lean_skip_str(s, al_wrap((i + 1)), n)

# Scan inside an interpolated Lean 4 s!"..." string until closing quote or an embedded '{' expression.
def xac_lean_skip_interp_str(s: str, i: int, n: int) -> tuple[bool, int]:
    if (i >= n):
        return cons(None, n)
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return cons(None, al_wrap((i + 1)))
        elif al_num_eq(c, 92):
            return xac_lean_skip_interp_str(s, al_wrap((i + 2)), n)
        elif al_num_eq(c, 123):
            return cons(True, al_wrap((i + 1)))
        else:
            return xac_lean_skip_interp_str(s, al_wrap((i + 1)), n)

# Count leading '#' delimiters of a Lean 4 raw string literal r#"..."#.
def xac_lean_count_hashes(s: str, i: int, n: int, cnt: int) -> tuple[int, int]:
    if ((i < n) and al_num_eq(al_at(s, i), 35)):
        return xac_lean_count_hashes(s, al_wrap((i + 1)), n, al_wrap((cnt + 1)))
    else:
        return cons(cnt, i)

# Check whether the exact closing count of '#' characters immediately follows a raw string quote.
def xac_lean_match_hashes_p(s: str, i: int, n: int, rem: int) -> bool:
    if (rem <= 0):
        return True
    elif (i >= n):
        return None
    elif al_num_eq(al_at(s, i), 35):
        return xac_lean_match_hashes_p(s, al_wrap((i + 1)), n, al_wrap((rem - 1)))
    else:
        return None

# Advance past a Lean 4 raw string literal matching its opening '#' count.
def xac_lean_skip_raw_str(s: str, i: int, n: int, hashes: int) -> int:
    if (i >= n):
        return n
    elif (al_num_eq(al_at(s, i), 34) and
        al_truthy(xac_lean_match_hashes_p(s, al_wrap((i + 1)), n, hashes))):
        return al_wrap((al_wrap((i + 1)) + hashes))
    else:
        return xac_lean_skip_raw_str(s, al_wrap((i + 1)), n, hashes)

# Scan to the end of a Lean 4 identifier token starting at index i.
def xac_lean_scan_ident_end(s: str, i: int, n: int) -> int:
    if ((i < n) and al_truthy(xac_lean_ident_char_p(al_at(s, i)))):
        return xac_lean_scan_ident_end(s, al_wrap((i + 1)), n)
    else:
        return i

# Source reader: the compiler's own pure try-parse-lisp (authoritative; same grammar every mode compiles with), adapted
# to the (ok-flag . forms-or-message) convention used here.
# the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
def xac_lc_first(msg: Any) -> Any:
    if (stringp(msg) and (al_len(msg) > 0)):
        return (string_downcase(al_sub(msg, 0, 1)) + al_sub(msg, 1, al_len(msg)))
    else:
        return msg

# Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg) without requiring !try.
def xac_parse_lisp(src: str) -> XacResult[Any]:
    r = try_parse_lisp(src)
    if al_eq(al_at(r, 0), sym("ok")):
        return cons(True, al_at(r, 1))
    else:
        return cons(None, xac_lc_first(al_at(r, 1)))

# Check whether a byte is Alien Lisp whitespace (space, tab, LF, CR).
def xac_is_ws(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Check whether a byte terminates an Alien Lisp symbol token (whitespace, parens, comment, quote, comma, backquote).
def xac_is_delim(cc: int) -> bool:
    return al_or(
        xac_is_ws(cc),
        lambda: (
            al_bool(al_num_eq(cc, 40)) or
            (
                al_bool(al_num_eq(cc, 41)) or
                (
                    al_bool(al_num_eq(cc, 59)) or
                    (
                        al_bool(al_num_eq(cc, 34)) or
                        (al_bool(al_num_eq(cc, 39)) or (al_bool(al_num_eq(cc, 44)) or al_bool(al_num_eq(cc, 96))))
                    )
                )
            )
        )
    )

# Skip an Alien ';' line comment up to the next LF byte or end of buffer.
def xac_skip_comment(s: str, idx: int, n: int) -> int:
    nl = bytes_find_byte(s, idx, 10)
    if (nl < 0):
        return n
    else:
        return nl

# Skip an Alien double-quoted string literal, honoring backslash escapes.
def xac_skip_str_bytes(s: str, idx: int, n: int) -> int:
    if (idx >= n):
        return n
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, 34):
            return al_wrap((idx + 1))
        elif (al_num_eq(cc, 92) and (al_wrap((idx + 1)) < n)):
            return xac_skip_str_bytes(s, al_wrap((idx + 2)), n)
        else:
            return xac_skip_str_bytes(s, al_wrap((idx + 1)), n)

# Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
def xac_ascii_tolower(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# Test whether index i begins a case-insensitive delimiter-terminated 'defmacro' token.
def xac_match_defmacro_at_p(s: str, i: int, n: int) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (True if al_num_eq(al_wrap((i + 8)), n) else xac_is_delim(al_at(s, al_wrap((i + 8)))))
                                        if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 7)))), 111)
                                        else None
                                    )
                                    if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 6)))), 114)
                                    else None
                                )
                                if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 5)))), 99)
                                else None
                            )
                            if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 4)))), 97)
                            else None
                        )
                        if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 3)))), 109)
                        else None
                    )
                    if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 2)))), 102)
                    else None
                )
                if al_num_eq(xac_ascii_tolower(al_at(s, al_wrap((i + 1)))), 101)
                else None
            )
            if al_num_eq(xac_ascii_tolower(al_at(s, i)), 100)
            else None
        )
        if (al_wrap((i + 8)) <= n)
        else None
    )

# Decode a backslash escape character inside a '|...|' escaped Alien symbol.
def xac_bar_unesc_char(c: int) -> int:
    if al_num_eq(c, 110):
        return 10
    elif al_num_eq(c, 116):
        return 9
    elif al_num_eq(c, 114):
        return 13
    elif al_num_eq(c, 34):
        return 34
    elif al_num_eq(c, 92):
        return 92
    else:
        return c

# Return the expected lowercase ASCII byte at position pos of the keyword 'defmacro'.
def xac_defmacro_byte(pos: int) -> int:
    if al_num_eq(pos, 0):
        return 100
    elif al_num_eq(pos, 1):
        return 101
    elif al_num_eq(pos, 2):
        return 102
    elif al_num_eq(pos, 3):
        return 109
    elif al_num_eq(pos, 4):
        return 97
    elif al_num_eq(pos, 5):
        return 99
    elif al_num_eq(pos, 6):
        return 114
    elif al_num_eq(pos, 7):
        return 111
    else:
        return -1

# Scan a '|...|' escaped symbol to check whether its unescaped spelling is 'defmacro'.
def xac_scan_bar_defmacro(s: str, idx: int, n: int, pos: int, ok: bool) -> tuple[bool, int]:
    if (idx >= n):
        return cons(None, n)
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, 124):
            return cons((al_bool(al_num_eq(pos, 8)) if al_truthy(ok) else None), al_wrap((idx + 1)))
        elif al_num_eq(cc, 92):
            if (al_wrap((idx + 1)) >= n):
                return cons(None, n)
            else:
                uc = xac_bar_unesc_char(al_at(s, al_wrap((idx + 1))))
                nok = (
                    (al_bool((pos < 8)) and al_bool(al_num_eq(xac_ascii_tolower(uc), xac_defmacro_byte(pos))))
                    if al_truthy(ok)
                    else None
                )
                return xac_scan_bar_defmacro(s, al_wrap((idx + 2)), n, al_wrap((pos + 1)), nok)
        else:
            nok = (
                (al_bool((pos < 8)) and al_bool(al_num_eq(xac_ascii_tolower(cc), xac_defmacro_byte(pos))))
                if al_truthy(ok)
                else None
            )
            return xac_scan_bar_defmacro(s, al_wrap((idx + 1)), n, al_wrap((pos + 1)), nok)

# Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro token.
def xac_may_have_defmacro_loop(s: str, i: int, n: int, prev_delim: bool) -> bool:
    if (i >= n):
        return None
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 59):
            return xac_may_have_defmacro_loop(s, xac_skip_comment(s, al_wrap((i + 1)), n), n, True)
        elif al_num_eq(cc, 34):
            return xac_may_have_defmacro_loop(s, xac_skip_str_bytes(s, al_wrap((i + 1)), n), n, True)
        elif (al_truthy(prev_delim) and al_num_eq(cc, 124)):
            res = xac_scan_bar_defmacro(s, al_wrap((i + 1)), n, 0, True)
            if al_truthy(head(res)):
                return True
            else:
                return xac_may_have_defmacro_loop(s, tail(res), n, True)
        elif al_truthy(xac_is_delim(cc)):
            return xac_may_have_defmacro_loop(s, al_wrap((i + 1)), n, True)
        elif (al_truthy(prev_delim) and al_truthy(xac_match_defmacro_at_p(s, i, n))):
            return True
        else:
            return xac_may_have_defmacro_loop(s, al_wrap((i + 1)), n, None)

# Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
def xac_skip_shebang(s: str, n: int) -> int:
    if ((n >= 2) and al_num_eq(al_at(s, 0), 35) and al_num_eq(al_at(s, 1), 33)):
        nl = bytes_find_byte(s, 2, 10)
        if (nl < 0):
            return n
        else:
            return al_wrap((nl + 1))
    else:
        return 0

# Conservative fast check determining whether a source file may contain a defmacro form needing expansion.
def xac_may_have_defmacro_p(s: Any) -> bool:
    if (s is None):
        return None
    else:
        n = al_len(s)
        return xac_may_have_defmacro_loop(s, xac_skip_shebang(s, n), n, True)

# Check the CLI and environment bypasses before looking at the cache filesystem.
# local
# !caps: (!fs-ro !exec !try)
def xac_macro_cache_enabled_p(opts: XacOpts) -> bool:
    return (
        al_bool((not al_truthy(opts.get("no-macro-cache")))) and
        (
            al_bool((not al_equal(xac_getenv("ALIEN_NO_MACRO_CACHE"), "1"))) and
            (
                al_bool((not al_equal(xac_getenv("ALIEN_NO_DERIVED_CACHE"), "1"))) and
                al_bool((not al_equal(xac_getenv("ALIEN_SCRIPT_NO_CACHE"), "1")))
            )
        )
    )

# Treat an empty override as unset so cache directory precedence is unambiguous.
# local
# !caps: (!fs-ro !exec !try)
def xac_macro_cache_env(name: str) -> Any:
    value = xac_getenv(name)
    if (al_truthy(value) and (al_len(value) > 0)):
        return value
    else:
        return None

# Select an absolute cache path and whether its managed immediate parent may be created.
# local
# !caps: (!fs-ro !exec !try)
def xac_macro_cache_root() -> Any:
    direct = xac_macro_cache_env("ALIEN_MACRO_CACHE")
    if al_truthy(direct):
        if al_truthy(xac_abs_path_p(direct)):
            return cons(direct, None)
        else:
            return None
    else:
        derived = xac_macro_cache_env("ALIEN_DERIVED_CACHE")
        if al_truthy(derived):
            if al_truthy(xac_abs_path_p(derived)):
                return cons(xac_path_join(derived, "macros"), True)
            else:
                return None
        else:
            xdg = xac_macro_cache_env("XDG_CACHE_HOME")
            if al_truthy(xac_abs_path_p(xdg)):
                return cons(xac_path_join(xdg, "alien-macros"), None)
            else:
                home = xac_macro_cache_env("HOME")
                if al_truthy(xac_abs_path_p(home)):
                    return cons(xac_path_join(home, ".cache/alien-macros"), True)
                else:
                    return None

# Linux only exposes mode through sys-lstat. Without DAC bypass, successful search of
# a mode-0700 directory proves ownership (POSIX ACL masks also exclude group/named users).
# local
# !caps: (!fs-ro !try)
def xac_macro_cache_dac_p() -> bool:
    r = xa_try((lambda : read_file("/proc/self/status")))
    if al_eq(al_at(r, 0), sym("ok")):
        s = al_at(r, 1)
        i = string_find(s, "\nCapEff:\t", 0)
        end = (-1 if (i < 0) else bytes_find_byte(s, al_wrap((i + 9)), 10))
        return (
            (
                (
                    lambda c:
                        (
                            al_bool(al_num_eq(c, 48)) or
                            (al_bool(al_num_eq(c, 49)) or (al_bool(al_num_eq(c, 56)) or al_bool(al_num_eq(c, 57))))
                        )
                )(al_at(s, al_wrap((end - 1))))
                if (i >= 0)
                else None
            )
            if al_num_eq(end, al_wrap((i + 25)))
            else None
        )
    else:
        return None

# Verify every directory component, returning the first missing path if safe to create.
# A standard sticky temp directory must be followed by a private, searchable directory.
# local
# !caps: (!fs-ro !try)
def xac_macro_dir_state(parent: str, segs: XacStrList, sticky: bool) -> Any:
    dir = xac_path_join(parent, head(segs))
    st = xac_try_lstat(dir)
    if (st is None):
        return dir
    else:
        mode = nth(2, st)
        if (not al_truthy(nth(3, st))):
            return sym("unsafe")
        elif ((al_truthy(sticky) or (tail(segs) is None)) and
            (not (al_num_eq((mode & 4095), 448) and al_truthy(xac_try_lstat((dir + "/.")))))):
            return sym("unsafe")
        elif (tail(segs) is None):
            return sym("ready")
        elif al_num_eq((mode & 18), 0):
            return xac_macro_dir_state(dir, tail(segs), None)
        elif ((al_equal(dir, "/tmp") or al_equal(dir, "/var/tmp") or al_equal(dir, "/dev/shm")) and
            (not al_num_eq((mode & 512), 0)) and
            al_truthy(xac_protected_symlinks_p())):
            return xac_macro_dir_state(dir, tail(segs), True)
        else:
            return sym("unsafe")

# Create one component at a time; never chmod or mark an existing user directory.
# local
# !caps: !exec
def xac_macro_create_dir(dir: str, leaf: bool):
    return sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin:/usr/local/bin; unset -f mkdir chmod printf 2>/dev/null; umask 077; if mkdir -- \"$1\"; then chmod -- 00700 \"$1\" 2>/dev/null || chmod -- 0700 \"$1\" || exit; if [ \"$2\" = yes ]; then printf '%s\\n' 'Alien macro cache' > \"$1/.alien-cache-marker\"; fi; fi",
            "_",
            dir,
            ("yes" if al_truthy(leaf) else "no")
        ],
        ""
    )

# Only create the leaf and, for a managed path, its immediate parent. Recheck after each creation.
# local
# !caps: (!fs-ro !exec !try)
def xac_macro_ensure_dir(dir: str, segs: XacStrList, make_parent: bool) -> Any:
    state = xac_macro_dir_state("/", segs, None)
    if al_eq(state, sym("ready")):
        return dir
    elif al_equal(state, dir):
        xa_try((lambda : xac_macro_create_dir(dir, True)))
        if al_eq(xac_macro_dir_state("/", segs, None), sym("ready")):
            return dir
        else:
            return None
    elif (al_truthy(make_parent) and al_equal(state, xac_path_parent(dir))):
        xa_try((lambda : xac_macro_create_dir(state, None)))
        return xac_macro_ensure_dir(dir, segs, None)
    else:
        return None

# Return a private, searchable cache directory or nil. Unsafe and unsupported hosts miss silently.
# local
# !caps: (!fs-ro !exec !try)
def xac_macro_cache_dir(opts: XacOpts) -> Any:
    if (not al_truthy(xac_macro_cache_enabled_p(opts))):
        return None
    else:
        root = xac_macro_cache_root()
        abs_2 = (head(root) if al_truthy(root) else None)
        segs = (xac_split_path_segs(abs_2) if al_truthy(abs_2) else None)
        if (al_truthy(segs) and
            (not al_truthy(xac_has_bad_path_ctrl_p(abs_2))) and
            (not al_truthy(xac_has_dot_seg_p(segs))) and
            al_truthy(xac_macro_cache_dac_p())):
            return xac_macro_ensure_dir(("/" + string_join(segs, "/")), segs, tail(root))
        else:
            return None

# Encode a raw SHA-256 digest as 64 lowercase hexadecimal bytes for filenames and sidecars.
# local
def xac_macro_hex_loop(raw: str, i: int, acc: XacStrList) -> str:
    if al_num_eq(i, 32):
        return bytes_concat(reverse(acc))
    else:
        b = al_at(raw, i)
        return xac_macro_hex_loop(raw, al_wrap((i + 1)), cons(xac_hex_nibble((b & 15)), cons(xac_hex_nibble((b >> 4)), acc)))

# Format the SHA-256 of source bytes without delegating to a subprocess.
# local
def xac_macro_digest(src: str) -> str:
    return xac_macro_hex_loop(sha256(src), 0, None)

# Test whether `s` is exactly 64 lowercase hexadecimal digits (`0-9a-f`).
# local
def xac_macro_hex64_loop(s: str, i: int) -> bool:
    if al_num_eq(i, 64):
        return True
    else:
        c = al_at(s, i)
        if (((c >= 48) and (c <= 57)) or ((c >= 97) and (c <= 102))):
            return xac_macro_hex64_loop(s, al_wrap((i + 1)))
        else:
            return None

# Stat metadata for large (>256 KiB) compiler binaries capturing device, inode, size, mtime/ctime (ns on Linux), and mode.
# local
# !caps: (!fs-ro !exec !try)
def xac_macro_compiler_stat_fp(path: str) -> Any:
    ex = (
        sys_exec(["/usr/bin/stat", "-L", "-f", "%d:%i:%z:%m:%c:%Xp", "--", path], "")
        if al_truthy(xac_host_is_macos_p())
        else sys_exec(["/usr/bin/stat", "-Lc", "%d:%i:%s:%y:%z:%f", "--", path], "")
    )
    fp = xac_trim(nth(1, ex))
    if (al_num_eq(head(ex), 0) and (al_len(fp) > 0)):
        return fp
    else:
        return None

# Read a verified private 64-hex cached compiler SHA-256 sidecar, or nil on miss/corruption.
# local
# !caps: (!fs-ro !try)
def xac_macro_read_comp_sha(cf: str) -> Any:
    st = xac_try_lstat(cf)
    if (al_truthy(st) and al_num_eq(nth(2, st), 33152) and al_num_eq(head(st), 64)):
        r = xa_try((lambda : read_file(cf)))
        if (al_eq(al_at(r, 0), sym("ok")) and
            stringp(al_at(r, 1)) and
            al_num_eq(al_len(al_at(r, 1)), 64) and
            al_truthy(xac_macro_hex64_loop(al_at(r, 1), 0))):
            return al_at(r, 1)
        else:
            return None
    else:
        return None

# Collect `comp_<64hex>.sha256` sidecar filenames in the macro cache dir for bounded pruning.
# local
def xac_macro_comp_files(names: XacStrList, acc: XacStrList) -> XacStrList:
    if (names is None):
        return acc
    else:
        name = head(names)
        ok = (
            (
                (
                    xac_macro_hex64_loop(al_sub(name, 5, 69), 0)
                    if al_truthy(xac_str_ends_with_p(name, ".sha256"))
                    else None
                )
                if al_truthy(xac_starts_with_p(name, "comp_"))
                else None
            )
            if al_num_eq(al_len(name), 76)
            else None
        )
        return xac_macro_comp_files(tail(names), (cons(name, acc) if al_truthy(ok) else acc))

# Unlink excess `comp_*.sha256` sidecars beyond the small per-directory cap, never removing `keep`.
# local
# !caps: !fs
def xac_macro_prune_comp_loop(dir: str, files: XacStrList, keep: str, excess: int) -> Any:
    if ((files is None) or (excess <= 0)):
        return None
    else:
        p = xac_path_join(dir, head(files))
        rm = (0 if al_equal(p, keep) else (1 if al_truthy(sys_unlink(p)) else 0))
        return xac_macro_prune_comp_loop(dir, tail(files), keep, al_wrap((excess - rm)))

# Atomically publish a cached compiler SHA-256 sidecar (mode 0600) and cap total `comp_*.sha256` files at 16.
# local
# !caps: (!fs !try)
def xac_macro_publish_comp_sha(dir: str, cf: str, digest: str) -> Any:
    id = xac_read_proc_uuid()
    if al_truthy(id):
        tmp = xac_path_join(dir, (".tmp." + id + ".sha256"))
        _ = xa_try(
            (lambda : (
                (
                    lambda cfs:
                        (
                            lambda n:
                                (xac_macro_prune_comp_loop(dir, cfs, cf, al_wrap((n - 16))) if (n > 16) else None)
                        )(al_len(cfs))
                )(xac_macro_comp_files(sys_readdir(dir), None))
                if (al_truthy(bytes_write_file(digest, tmp, 384)) and al_truthy(sys_rename(tmp, cf)))
                else None
            ))
        )
        sys_unlink(tmp)
        return None
    else:
        return None

# Hash small compilers/wrappers (<=256 KiB) directly in-process with zero forks; cache full SHA-256 of larger
# binaries (<=64 MiB) in a private `comp_*.sha256` sidecar keyed by `(path, dev:ino:size:mtime_ns:ctime_ns:mode)`.
# local
# !caps: (!fs !exec !try)
def xac_macro_compiler_digest(dir: str, path: str, size: int) -> Any:
    r = xa_try(
        (lambda : (
            (
                lambda body:
                    (xac_macro_digest(body) if al_num_eq(al_len(body), size) else None)
            )(read_file(path))
            if (size <= 262144)
            else (
                lambda sfp:
                    (None if (sfp is None) else (("stat:" + sfp) if (size > 67108864) else (
                        lambda cf:
                            (
                                lambda hit:
                                    (
                                        hit
                                        if stringp(hit)
                                        else (
                                            lambda body:
                                                (
                                                    (lambda h: (xac_macro_publish_comp_sha(dir, cf, h), h)[-1])(xac_macro_digest(body))
                                                    if (al_num_eq(al_len(body), size) and al_equal(sfp, xac_macro_compiler_stat_fp(path)))
                                                    else None
                                                )
                                        )(read_file(path))
                                    )
                            )(xac_macro_read_comp_sha(cf))
                    )(xac_path_join(dir, ("comp_" + xac_macro_digest(("comp-sha-v1\n" + path + "\n" + sfp)) + ".sha256")))))
            )(xac_macro_compiler_stat_fp(path))
        ))
    )
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Bind both tiers to the resolved compiler's stat tuple and full content fingerprint. Failed probes bypass caching.
# local
# !caps: (!fs !exec !try)
def xac_macro_context(opts: XacOpts, compiler: str) -> Any:
    dir = xac_macro_cache_dir(opts)
    path = (xac_realpath(compiler) if al_truthy(dir) else None)
    st = (xac_try_stat(path) if al_truthy(path) else None)
    digest = (xac_macro_compiler_digest(dir, path, head(st)) if al_truthy(xac_stat_regular_p(st)) else None)
    if (al_truthy(digest) and al_equal(st, xac_try_stat(path))):
        return cons(dir, format_sexp([path, st, digest]))
    else:
        return None

# Invalidate pre-fix cache entries while keeping whole-program and private-module namespaces distinct.
# local
def xac_macro_key(ctx: Any, kind: str, src: str) -> str:
    return xac_macro_digest((("alien-macro-cache-v4\n" if al_equal(kind, "prog") else "alien-macro-cache-v5\n") + kind + "\n" + tail(ctx) + "\n" + src))

# Give an entry's payload and sidecar the same basename.
# local
def xac_macro_entry(ctx: Any, kind: str, key: str) -> str:
    return xac_path_join(head(ctx), (kind + "_" + key))

# Verify a private regular payload and its exact digest; return bytes, never an unchecked path.
# local
# !caps: (!fs-ro !try)
def xac_macro_read(entry: str) -> Any:
    src = (entry + ".aln")
    sum_2 = (entry + ".sha256")
    ss = xac_try_lstat(sum_2)
    ps = (
        xac_try_lstat(src)
        if (al_truthy(ss) and al_num_eq(nth(2, ss), 33152) and al_num_eq(head(ss), 64))
        else None
    )
    if (al_truthy(ps) and al_num_eq(nth(2, ps), 33152) and (head(ps) <= 33554432)):
        r = xa_try(
            (lambda : (
                lambda body:
                    (body if al_equal(read_file(sum_2), xac_macro_digest(body)) else None)
            )(read_file(src)))
        )
        if al_eq(al_at(r, 0), sym("ok")):
            return al_at(r, 1)
        else:
            return None
    else:
        return None

# Identify only entries in this cache's namespace for best-effort bounded pruning.
# local
def xac_macro_prune_stems(names: XacStrList, acc: XacStrList) -> XacStrList:
    if (names is None):
        return acc
    else:
        name = head(names)
        n = al_len(name)
        suffix = (4 if al_truthy(xac_str_ends_with_p(name, ".aln")) else (7 if al_truthy(xac_str_ends_with_p(name, ".sha256")) else 0))
        stem = al_sub(name, 0, al_wrap((n - suffix)))
        valid = (
            (
                xac_uuid_chars_p(stem, al_wrap((al_len(stem) - 64)), al_len(stem))
                if al_truthy(al_or(
                    (xac_starts_with_p(stem, "mod_") if al_num_eq(al_len(stem), 68) else None),
                    lambda: (
                        al_or(xac_starts_with_p(stem, "skip_"), lambda: xac_starts_with_p(stem, "prog_"))
                        if al_num_eq(al_len(stem), 69)
                        else None
                    )
                ))
                else None
            )
            if (suffix > 0)
            else None
        )
        return xac_macro_prune_stems(tail(names), (cons(stem, acc) if al_truthy(valid) else acc))

# Remove cache pairs when the number of artifact files exceeds twice the entry budget.
# local
# !caps: !fs
def xac_macro_prune_loop(dir: str, stems: XacStrList, keep: str, excess: int) -> Any:
    if ((stems is None) or (excess <= 0)):
        return None
    else:
        entry = xac_path_join(dir, head(stems))
        removed = (
            0
            if al_equal(entry, keep)
            else al_wrap(((1 if al_truthy(sys_unlink((entry + ".aln"))) else 0) + (1 if al_truthy(sys_unlink((entry + ".sha256"))) else 0)))
        )
        return xac_macro_prune_loop(dir, tail(stems), keep, al_wrap((excess - removed)))

# Reap only regular staging files in our namespace that predate this publication by at least a day.
# local
# !caps: (!fs !try)
def xac_macro_prune_temps(dir: str, names: XacStrList, cutoff: int) -> Any:
    if (names is None):
        return None
    else:
        name = head(names)
        n = al_len(name)
        end = (al_wrap((n - 4)) if al_truthy(xac_str_ends_with_p(name, ".aln")) else (al_wrap((n - 7)) if al_truthy(xac_str_ends_with_p(name, ".sha256")) else 0))
        if ((end >= 41) and
            (end <= 69) and
            al_truthy(xac_starts_with_p(name, ".tmp.")) and
            al_truthy(xac_uuid_chars_p(name, 5, end))):
            path = xac_path_join(dir, name)
            st = xac_try_lstat(path)
            if (al_truthy(xac_stat_regular_p(st)) and (nth(1, st) < cutoff)):
                sys_unlink(path)
        return xac_macro_prune_temps(dir, tail(names), cutoff)

# Publish checked pairs atomically. A corrupt pair is replaced, not unlinked by racing readers.
# local
# !caps: (!fs !try)
def xac_macro_publish(ctx: Any, entry: str, body: str) -> Any:
    id = (xac_read_proc_uuid() if (al_len(body) <= 33554432) else None)
    if al_truthy(id):
        dir = head(ctx)
        tmp = xac_path_join(dir, (".tmp." + id))
        s = (tmp + ".sha256")
        p = (tmp + ".aln")
        _ = xa_try(
            (lambda : (
                (
                    lambda names:
                        (
                            lambda published:
                                (
                                    lambda stems:
                                        (
                                            lambda n:
                                                ((
                                                    xac_macro_prune_temps(dir, names, (nth(1, published) - 86400))
                                                    if al_truthy(published)
                                                    else None
                                                ), (xac_macro_prune_loop(dir, stems, entry, al_wrap((n - 1024))) if (n > 1024) else None))[-1]
                                        )(al_len(stems))
                                )(xac_macro_prune_stems(names, None))
                        )(xac_try_lstat((entry + ".aln")))
                )(sys_readdir(dir))
                if (al_truthy(bytes_write_file(xac_macro_digest(body), s, 384)) and
                    al_truthy(bytes_write_file(body, p, 384)) and
                    al_truthy(sys_rename(s, (entry + ".sha256"))) and
                    al_truthy(sys_rename(p, (entry + ".aln"))))
                else None
            ))
        )
        sys_unlink(s)
        sys_unlink(p)
        return None
    else:
        return None

# Delete only private staging files or directories. Cache entries are never passed to cleanup.
# local
# !caps: (!fs !exec !try)
def xac_cleanup_source_stage(pair: Any) -> Any:
    if al_truthy(pair):
        tok = head(pair)
        if al_eq(tok, sym("file")):
            _ = xa_try((lambda : sys_unlink(tail(pair))))
            return None
        else:
            return xac_rm_temp_dir(tok)
    else:
        return None

# Snapshot source in private staging so a later cache replacement or prune cannot change compiler input.
# local
# !caps: (!fs !exec !try)
def xac_stage_source(src: str) -> XacResult[Any]:
    sf = xac_alloc_staging_file(xac_tmp_base(), src)
    if al_truthy(sf):
        return cons(True, sf)
    else:
        return xac_let_ok_with(e(cons(None, e)), dir(xac_mktemp_dir("xa_cli_src"))(), (
            lambda path:
                (
                    lambda r:
                        (
                            cons(True, cons(dir, path))
                            if al_eq(al_at(r, 0), sym("ok"))
                            else (xac_rm_temp_dir(dir), cons(None, "cannot write temporary source"))[-1]
                        )
                )(xa_try((lambda : bytes_write_file(src, path, 384))))
        )(xac_path_join(dir, "source.aln")))

# Run the native pure macro expander, preserving the subprocess's status and diagnostics.
# local
# !caps: !exec
def xac_macro_run(runner: Any, entry: str, path: str) -> Any:
    return sys_exec(append(head(runner), [tail(runner), "--call", entry, "--aln-file-arg", path, "--raw"]), "")

# Expand the exact bytes used as the cache key, not an input path that may have changed.
# local
# !caps: (!fs !exec !try)
def xac_macro_run_snapshot(runner: Any, entry: str, src: str) -> Any:
    st = xac_stage_source(src)
    if al_truthy(head(st)):
        pair = tail(st)
        r = xa_try((lambda : xac_macro_run(runner, entry, tail(pair))))
        xac_cleanup_source_stage(pair)
        if al_eq(al_at(r, 0), sym("ok")):
            return al_at(r, 1)
        else:
            return [1, "", format_sexp(al_at(r, 1))]
    else:
        return [1, "", tail(st)]

# Return the cached whole-program expansion or expand/publish an exact snapshot on a miss. An expansion the
# compiler marked non-cacheable (a module program whose flattened text drops module privacy) is never published,
# so a later build compiles the original source instead of reusing privacy-losing text.
# local
# !caps: (!fs !exec !try)
def xac_macro_program(runner: Any, ctx: Any, path: str, src: str) -> Any:
    if (ctx is None):
        return xac_macro_run(runner, "xa-expand-program-source", path)
    else:
        entry = xac_macro_entry(ctx, "prog", xac_macro_key(ctx, "prog", src))
        hit = xac_macro_read(entry)
        if stringp(hit):
            return [0, hit, ""]
        else:
            r = xac_macro_run_snapshot(runner, "xa-expand-program-source", src)
            if (al_num_eq(nth(0, r), 0) and (not al_truthy(xac_macro_nocache_p(nth(1, r))))):
                xac_macro_publish(ctx, entry, nth(1, r))
            return r

# Whether an expansion carries the compiler's non-cacheable marker line.
# local
def xac_macro_nocache_p(txt: str) -> bool:
    return string_eq_at(txt, 0, ";; xa-mod-flat:")

# Release the staging snapshot of an expansion. It never points at a cache entry.
# !caps: (!fs !exec !try)
def xac_cleanup_mac(mpair: Any) -> Any:
    return xac_cleanup_source_stage(mpair)

# Check whether any top-level form in `forms` is a surviving `(defmacro ...)`.
# local
def xac_forms_have_defmacro_p(forms: Any) -> bool:
    if (not pairp(forms)):
        return None
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "defmacro")):
            return True
        else:
            return xac_forms_have_defmacro_p(tail(forms))

# Detect surviving top-level `defmacro` forms in an expanded payload so compile/JIT never runs a spurious second pass.
# local
def xac_expanded_has_defmacro_p(txt: str) -> bool:
    return (
        (
            lambda r:
                (xac_forms_have_defmacro_p(tail(r)) if al_truthy(head(r)) else True)
        )(xac_parse_lisp(txt))
        if al_truthy(xac_may_have_defmacro_p(txt))
        else None
    )

# For compile/JIT, only split out expansion when caching is available. Tooling must expand even without it.
# local
# !caps: (!fs !exec !try)
def xac_expand_macro_input(opts: XacOpts, runner: Any, src_path: str, src: str, bundle: Any, required: bool) -> XacTagged[Any]:
    ctx = (al_at(head(bundle), 1) if al_truthy(bundle) else xac_macro_context(opts, tail(runner)))
    if (al_truthy(ctx) or al_truthy(required)):
        r = xac_macro_program(runner, ctx, src_path, src)
        if al_num_eq(nth(0, r), 0):
            if ((not al_truthy(required)) and
                (al_truthy(xac_expanded_has_defmacro_p(nth(1, r))) or al_truthy(xac_macro_nocache_p(nth(1, r))))):
                return cons(sym("direct"), src_path)
            else:
                return xac_let_ok_with(e((cons(sym("err"), e) if al_truthy(required) else cons(sym("direct"), src_path))), (stage(xac_stage_source(nth(1, r))))(), cons(sym("expanded"), stage))
        elif al_truthy(required):
            return cons(sym("err"), xac_pick_err_msg(nth(1, r), nth(2, r), "macro expansion failed"))
        else:
            return cons(sym("direct"), src_path)
    else:
        return cons(sym("direct"), src_path)

# Reuse the validated compiler when the bundler already resolved it for Tier 1.
# local
# !caps: (!fs-ro !exec !try)
def xac_bundle_compiler(opts: XacOpts, self_dir: str, bundle: Any) -> XacResult[str]:
    runner = (al_at(head(bundle), 2) if al_truthy(bundle) else None)
    if al_truthy(runner):
        return cons(True, tail(runner))
    else:
        return xac_resolve_compiler(opts, self_dir)

# Expand likely macro sources for tooling; return tagged read failures for the caller's bundle cleanup.
# !caps: (!fs !exec !try)
def xac_maybe_expand_macros(opts: XacOpts, self_dir: str, src_path: str, bundle: Any) -> XacTagged[Any]:
    r = xa_try((lambda : read_file(src_path)))
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return cons(sym("err"), format_sexp(al_at(r, 1)))
    elif (not al_truthy(xac_may_have_defmacro_p(al_at(r, 1)))):
        return cons(sym("direct"), src_path)
    else:
        return xac_let_ok_with(e(cons(sym("err"), e)), (compiler(xac_bundle_compiler(opts, self_dir, bundle)))(), xac_expand_macro_input(opts, cons(None, compiler), src_path, al_at(r, 1), bundle, True))

# Skip expansion when the source has no macro token. Report required reads as tagged errors so callers can clean up.
# local
# !caps: (!fs !exec !try)
def xac_macro_source_input(opts: XacOpts, runner: Any, src_path: str, bundle: Any, required: bool) -> XacTagged[Any]:
    r = xa_try((lambda : read_file(src_path)))
    if (not al_eq(al_at(r, 0), sym("ok"))):
        if al_truthy(required):
            return cons(sym("err"), format_sexp(al_at(r, 1)))
        else:
            return cons(sym("direct"), src_path)
    elif al_truthy(xac_may_have_defmacro_p(al_at(r, 1))):
        return xac_expand_macro_input(opts, runner, src_path, al_at(r, 1), bundle, required)
    else:
        return cons(sym("direct"), src_path)

# Opportunistically expand for compile/JIT, falling back to the original compiler path after a failed cache probe.
# local
# !caps: (!fs !exec !try)
def xac_macro_compile_input(opts: XacOpts, runner: Any, src_path: str, bundle: Any) -> XacTagged[Any]:
    if al_truthy(xac_macro_cache_enabled_p(opts)):
        r = xa_try((lambda : xac_macro_source_input(opts, runner, src_path, bundle, None)))
        if al_eq(al_at(r, 0), sym("ok")):
            return al_at(r, 1)
        else:
            return cons(sym("direct"), src_path)
    else:
        return cons(sym("direct"), src_path)

# Find the first active CLI option key in ks rejected by a mode's allowed-key predicate.
def xac_find_bad_opt_key(ks: XacStrList, opts: XacOpts, allowed_p: Callable[[str], bool]) -> Any:
    if (ks is None):
        return None
    else:
        k = head(ks)
        if ((not (opts.get(k) is None)) and (not al_truthy(allowed_p(k)))):
            return k
        else:
            return xac_find_bad_opt_key(tail(ks), opts, allowed_p)

# Whitelist option keys permitted alongside --expand-macros.
def xac_expand_macros_allowed_key_p(k: str) -> bool:
    return (
        al_equal(k, "lean-out-flag") or
        (
            al_equal(k, "expand-macros") or
            (
                al_equal(k, "file") or
                (
                    al_equal(k, "orig-file") or
                    (
                        al_equal(k, "lean-out") or
                        (
                            al_equal(k, "compiler") or
                            (
                                al_equal(k, "lib-dir") or
                                (al_equal(k, "no-macro-cache") or (al_equal(k, "json") or al_equal(k, "assemble")))
                            )
                        )
                    )
                )
            )
        )
    )

# Find the first active CLI option key incompatible with --expand-macros.
def xac_expand_macros_bad_key(ks: XacStrList, opts: XacOpts) -> Any:
    return xac_find_bad_opt_key(ks, opts, xac_expand_macros_allowed_key_p)

# Validate that --expand-macros is not combined with conflicting flags.
def xac_expand_macros_conflict_err(opts: XacOpts) -> Any:
    badk = xac_expand_macros_bad_key(map_keys(opts), opts)
    if (badk is None):
        return None
    else:
        return ("--expand-macros cannot be combined with " + xac_flag_for_key(opts, badk))

# Guard --out for --expand-macros/--emit-air against control chars, symlinks, input aliasing, and directories.
# !caps: (!fs-ro !exec !try)
def xac_validate_expand_out(opts: XacOpts, out_p: Any, compiler: str) -> Any:
    if (out_p is None):
        return None
    elif (al_num_eq(al_len(out_p), 0) or al_truthy(xac_has_bad_path_ctrl_p(out_p))):
        return ("invalid --out path: " + out_p)
    else:
        shit = xac_path_symlink_hit(out_p)
        if (not (shit is None)):
            return ("Security error: refusing symlinked --out path: " + shit)
        elif al_truthy(xac_build_output_alias_p(opts, out_p, compiler)):
            return "output aliases a compiler input"
        elif al_truthy((lambda st: (nth(3, st) if al_truthy(st) else None))(xac_try_stat(out_p))):
            return ("--out path is a directory: " + out_p)
        else:
            return None

# Handle --expand-macros: bundle imports, run xa-expand-program-source in the compiler, and emit to stdout or --out.
# !caps: (!io !fs !exec !try)
def xac_do_expand_macros(opts: XacOpts, self_dir: str, t0: int) -> int:
    file_p = opts.get("file")
    conf_err = xac_expand_macros_conflict_err(opts)
    if (not (conf_err is None)):
        return xac_err_opts(opts, "expand-macros", conf_err, 1, t0)
    elif (file_p is None):
        return xac_err_opts(opts, "expand-macros", "--expand-macros requires --file <path>", 1, t0)
    elif (not al_truthy(xac_regular_file_p(file_p))):
        return xac_err_opts(opts, "expand-macros", ("input file not found: " + file_p), 1, t0)
    else:
        return xac_let_tagged(e(xac_err_opts(opts, "expand-macros", e, 1, t0)), sym("bundled"), work_path, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_ok_with(e((xac_cleanup_bundle(bpair), xac_err_opts(opts, "expand-macros", e, 1, t0))[-1]), (compiler(xac_bundle_compiler(opts, self_dir, bpair)))(), (
            lambda out_p:
                (
                    lambda oerr:
                        (
                            (xac_cleanup_bundle(bpair), xac_err_opts(opts, "expand-macros", oerr, 1, t0))[-1]
                            if (not (oerr is None))
                            else (
                                lambda probe:
                                    (
                                        lambda ex:
                                            (
                                                lambda rc:
                                                    (
                                                        lambda out:
                                                            (
                                                                lambda err:
                                                                    (
                                                                        lambda nrc:
                                                                            (xac_cleanup_bundle(bpair), (
                                                                                (
                                                                                    xac_emit_json_err("expand-macros", xac_pick_err_msg(out, err, "macro expansion failed"), nrc, t0)
                                                                                    if al_truthy(opts.get("json"))
                                                                                    else (xac_forward_io(out, err), nrc)[-1]
                                                                                )
                                                                                if (not al_num_eq(rc, 0))
                                                                                else (
                                                                                    lambda out_txt:
                                                                                        (
                                                                                            lambda wres:
                                                                                                (
                                                                                                    xac_err_opts(opts, "expand-macros", ("cannot write --out file " + out_p + ": " + (al_at(wres, 1) if stringp(al_at(wres, 1)) else format_sexp(al_at(wres, 1)))), 1, t0)
                                                                                                    if (not al_eq(al_at(wres, 0), sym("ok")))
                                                                                                    else (
                                                                                                        (print(
                                                                                                            bytes_concat(
                                                                                                                [
                                                                                                                    "{\"ok\":true,\"stage\":\"expand-macros\",\"file\":",
                                                                                                                    xac_json_str(xac_orig_label(opts, "file")),
                                                                                                                    (
                                                                                                                        (",\"stdout\":" + xac_json_str(out))
                                                                                                                        if (out_p is None)
                                                                                                                        else (",\"out\":" + xac_json_str(out_p))
                                                                                                                    ),
                                                                                                                    ",\"rc\":0,\"ms\":",
                                                                                                                    xac_format_ms((sys_time_ns() - t0)),
                                                                                                                    "}"
                                                                                                                ]
                                                                                                            )
                                                                                                        ), 0)[-1]
                                                                                                        if al_truthy(opts.get("json"))
                                                                                                        else ((xac_forward_io(out, err) if (out_p is None) else None), 0)[-1]
                                                                                                    )
                                                                                                )
                                                                                        )(([sym("ok"), None] if (out_p is None) else xa_try((lambda : write_file(out_p, out_txt)))))
                                                                                )(((out + "\n") if ((al_len(out) > 0) and (not al_num_eq(al_at(out, -1), 10))) else out))
                                                                            ))[-1]
                                                                    )(xac_norm_rc(rc))
                                                            )(nth(2, ex))
                                                    )(nth(1, ex))
                                            )(nth(0, ex))
                                    )((
                                            al_at(probe, 1)
                                            if al_eq(al_at(probe, 0), sym("ok"))
                                            else [1, "", format_sexp(al_at(probe, 1))]
                                        ))
                            )(xa_try(
                                    (lambda : (
                                        lambda src:
                                            (
                                                lambda ctx:
                                                    xac_macro_program(cons(None, compiler), ctx, work_path, src)
                                            )((
                                                    al_at(head(bpair), 1)
                                                    if al_truthy(bpair)
                                                    else (xac_macro_context(opts, compiler) if al_truthy(xac_may_have_defmacro_p(src)) else None)
                                                ))
                                    )(read_file(work_path)))
                                ))
                        )
                )(xac_validate_expand_out(opts, out_p, compiler))
        )(opts.get("lean-out"))))

# Whitelist option keys permitted alongside --emit-air / --emit-air-l.
def xac_emit_air_allowed_key_p(k: str) -> bool:
    return (
        al_equal(k, "lean-out-flag") or
        (
            al_equal(k, "lean-out") or
            (
                al_equal(k, "emit-air") or
                (
                    al_equal(k, "emit-air-l") or
                    (
                        al_equal(k, "no-macro-cache") or
                        (
                            al_equal(k, "file") or
                            (
                                al_equal(k, "orig-file") or
                                (
                                    al_equal(k, "compiler") or
                                    (
                                        al_equal(k, "lib-dir") or
                                        (
                                            al_equal(k, "caps") or
                                            (
                                                al_equal(k, "shake") or
                                                (
                                                    al_equal(k, "no-shake") or
                                                    (
                                                        al_equal(k, "o2") or
                                                        (
                                                            al_equal(k, "o1-set") or
                                                            (al_equal(k, "strict-types") or (al_equal(k, "json") or al_equal(k, "assemble")))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Find the first active CLI option key incompatible with --emit-air / --emit-air-l.
def xac_emit_air_bad_key(ks: XacStrList, opts: XacOpts) -> Any:
    return xac_find_bad_opt_key(ks, opts, xac_emit_air_allowed_key_p)

# Reject mutually exclusive or unsupported flag combinations with --emit-air / --emit-air-l.
def xac_emit_air_conflict_err(opts: XacOpts) -> Any:
    if (al_truthy(opts.get("emit-air")) and al_truthy(opts.get("emit-air-l"))):
        return "--emit-air and --emit-air-l are mutually exclusive"
    elif (not (opts.get("manifest") is None)):
        return "--emit-air/--emit-air-l does not support --aln-manifest (use --file <path>)"
    elif al_truthy(xac_has_bad_ctrl_p(opts.get("caps"))):
        return "unsafe control character in --caps"
    else:
        badk = xac_emit_air_bad_key(map_keys(opts), opts)
        if (badk is None):
            return None
        else:
            return (("--emit-air-l" if al_truthy(opts.get("emit-air-l")) else "--emit-air") + " cannot be combined with " + xac_flag_for_key(opts, badk))

# Serialize caps, shake, and O2 options into the S-expression arg list for AIR text emission.
def xac_emit_air_args_str(opts: XacOpts) -> str:
    caps_str = al_map_get_or(opts, "caps", "all")
    return ("(" + xac_lisp_str(caps_str) + " " + ("t " if al_truthy(opts.get("shake")) else "nil ") + ("t)" if al_truthy(opts.get("o2")) else "nil)"))

# Handle --emit-air and --emit-air-l: bundle imports, invoke the compiler's AIR text emitter, and write stdout or --out.
# !caps: (!io !fs !exec !try)
def xac_do_emit_air(opts: XacOpts, self_dir: str, t0: int) -> int:
    is_l = opts.get("emit-air-l")
    stage = ("emit-air-l" if al_truthy(is_l) else "emit-air")
    file_p = opts.get("file")
    conf_err = xac_emit_air_conflict_err(opts)
    if (not (conf_err is None)):
        return xac_err_opts(opts, stage, conf_err, 1, t0)
    elif (file_p is None):
        return xac_err_opts(opts, stage, ("--" + stage + " requires --file <path>"), 1, t0)
    elif (not al_truthy(xac_regular_file_p(file_p))):
        return xac_err_opts(opts, stage, ("input file not found: " + file_p), 1, t0)
    else:
        return xac_let_tagged(e(xac_err_opts(opts, stage, e, 1, t0)), sym("bundled"), work_path, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_ok_with(e((xac_cleanup_bundle(bpair), xac_err_opts(opts, stage, e, 1, t0))[-1]), (compiler(xac_bundle_compiler(opts, self_dir, bpair)))(), (
            lambda out_p:
                (
                    lambda oerr:
                        (
                            (xac_cleanup_bundle(bpair), xac_err_opts(opts, stage, oerr, 1, t0))[-1]
                            if (not (oerr is None))
                            else (
                                lambda entry:
                                    (
                                        lambda cmd0:
                                            (
                                                lambda cmd:
                                                    (
                                                        lambda ex:
                                                            (
                                                                lambda rc:
                                                                    (
                                                                        lambda out:
                                                                            (
                                                                                lambda err:
                                                                                    (
                                                                                        lambda nrc:
                                                                                            (xac_cleanup_bundle(bpair), (
                                                                                                (
                                                                                                    xac_emit_json_err(stage, xac_pick_err_msg(out, err, "AIR emission failed"), nrc, t0)
                                                                                                    if al_truthy(opts.get("json"))
                                                                                                    else (xac_forward_io(out, err), nrc)[-1]
                                                                                                )
                                                                                                if (not al_num_eq(rc, 0))
                                                                                                else (
                                                                                                    lambda out_txt:
                                                                                                        (
                                                                                                            lambda wres:
                                                                                                                (
                                                                                                                    xac_err_opts(opts, stage, ("cannot write --out file " + out_p + ": " + (al_at(wres, 1) if stringp(al_at(wres, 1)) else format_sexp(al_at(wres, 1)))), 1, t0)
                                                                                                                    if (not al_eq(al_at(wres, 0), sym("ok")))
                                                                                                                    else (
                                                                                                                        (print(
                                                                                                                            bytes_concat(
                                                                                                                                [
                                                                                                                                    "{\"ok\":true,\"stage\":",
                                                                                                                                    xac_json_str(stage),
                                                                                                                                    ",\"file\":",
                                                                                                                                    xac_json_str(xac_orig_label(opts, "file")),
                                                                                                                                    (
                                                                                                                                        (",\"stdout\":" + xac_json_str(out_txt))
                                                                                                                                        if (out_p is None)
                                                                                                                                        else (",\"out\":" + xac_json_str(out_p))
                                                                                                                                    ),
                                                                                                                                    ",\"rc\":0,\"ms\":",
                                                                                                                                    xac_format_ms((sys_time_ns() - t0)),
                                                                                                                                    "}"
                                                                                                                                ]
                                                                                                                            )
                                                                                                                        ), 0)[-1]
                                                                                                                        if al_truthy(opts.get("json"))
                                                                                                                        else ((xac_forward_io(out_txt, err) if (out_p is None) else None), 0)[-1]
                                                                                                                    )
                                                                                                                )
                                                                                                        )(([sym("ok"), None] if (out_p is None) else xa_try((lambda : write_file(out_p, out_txt)))))
                                                                                                )(((out + "\n") if ((al_len(out) > 0) and (not al_num_eq(al_at(out, -1), 10))) else out))
                                                                                            ))[-1]
                                                                                    )(xac_norm_rc(rc))
                                                                            )(nth(2, ex))
                                                                    )(nth(1, ex))
                                                            )(nth(0, ex))
                                                    )(sys_exec(cmd, ""))
                                            )((append(cmd0, ["--strict-types"]) if al_truthy(opts.get("strict-types")) else cmd0))
                                    )([
                                            compiler,
                                            "--call",
                                            entry,
                                            "--aln-file-arg",
                                            work_path,
                                            "--args",
                                            xac_emit_air_args_str(opts),
                                            "--raw"
                                        ])
                            )(("xa-emit-air-l-text" if al_truthy(is_l) else "xa-emit-air-text"))
                        )
                )(xac_validate_expand_out(opts, out_p, compiler))
        )(opts.get("lean-out"))))

# Return the smaller non-negative position of a and b, or -1 when both are negative.
# local
def xac_min_pos(a: int, b: int) -> int:
    if ((a >= 0) and (b >= 0)):
        if (a < b):
            return a
        else:
            return b
    elif (a >= 0):
        return a
    else:
        return b

# Find earliest index >= start where s[st..st+5] matches ASCII case-insensitive "import",
# scanning on the rarer 'p'/'P' byte at offset +2 to minimize candidate probes.
# local
def xac_find_import_ci_from(s: str, i: int, last: int, p_lo: int, p_hi: int) -> int:
    p1 = (bytes_find_byte(s, i, 112) if (al_num_eq(p_lo, -2) or ((p_lo >= 0) and (p_lo < i))) else p_lo)
    p2 = (bytes_find_byte(s, i, 80) if (al_num_eq(p_hi, -2) or ((p_hi >= 0) and (p_hi < i))) else p_hi)
    hit = xac_min_pos(p1, p2)
    if ((hit < 0) or (hit > last)):
        return -1
    else:
        st = al_wrap((hit - 2))
        if (al_num_eq((bytes_u32_at(s, st) & 3755991007), 1330662729) and
            al_num_eq((bytes_u32_at(s, hit) & 3755991007), 1414680400)):
            return st
        else:
            return xac_find_import_ci_from(s, al_wrap((hit + 1)), last, p1, p2)

# Return earliest index >= start where case-insensitive "import" occurs in s, or -1.
# local
def xac_find_import_pos(s: str, start: int, n: int) -> int:
    if (al_wrap((start + 6)) > n):
        return -1
    else:
        return xac_find_import_ci_from(s, al_wrap((start + 2)), al_wrap((n - 4)), -2, -2)

# Search only at a candidate i/I. Folding bit 5 matches ASCII case pairs without copying the source.
def xac_find_import_case(s: str, i: int, last: int, lead: int) -> bool:
    p = bytes_find_byte(s, i, lead)
    return (
        (
            (
                True
                if (al_num_eq((bytes_u32_at(s, p) & 3755991007), 1330662729) and
                    al_num_eq((bytes_u32_at(s, al_wrap((p + 2))) & 3755991007), 1414680400))
                else xac_find_import_case(s, al_wrap((p + 1)), last, lead)
            )
            if (p <= last)
            else None
        )
        if (p >= 0)
        else None
    )

# Strictly O(n) string-body skipper retaining the next '"' position across non-quote escapes (\n, \\, etc.).
# local
def xac_skip_str_body_q(s: str, i: int, n: int, q: int) -> int:
    if (i >= n):
        return -1
    else:
        q1 = (bytes_find_byte(s, i, 34) if (al_num_eq(q, -2) or ((q >= 0) and (q < i))) else q)
        if (q1 < 0):
            return -1
        else:
            bs = bytes_find_byte(s, i, 92)
            if ((bs < 0) or (bs > q1)):
                return al_wrap((q1 + 1))
            elif (al_wrap((bs + 1)) >= n):
                return -1
            else:
                return xac_skip_str_body_q(s, al_wrap((bs + 2)), n, q1)

# Advance past a double-quoted string literal body starting at i in O(n) time, returning index after closing '"' or -1 on EOF.
def xac_skip_str_body(s: str, i: int, n: int) -> int:
    return xac_skip_str_body_q(s, i, n, -2)

# Jump-scan outside strings and ';' comments for '|' or case-insensitive "import" using cached native byte-search cursors.
# local
def xac_scan_code_import_fast(s: str, i: int, n: int, nq: int, ns: int, nb: int, ni: int) -> bool:
    if (i >= n):
        return None
    else:
        b1 = (bytes_find_byte(s, i, 124) if (al_num_eq(nb, -2) or ((nb >= 0) and (nb < i))) else nb)
        i1 = (xac_find_import_pos(s, i, n) if (al_num_eq(ni, -2) or ((ni >= 0) and (ni < i))) else ni)
        hit = xac_min_pos(b1, i1)
        if (hit < 0):
            return None
        else:
            q1 = (bytes_find_byte(s, i, 34) if (al_num_eq(nq, -2) or ((nq >= 0) and (nq < i))) else nq)
            s1 = (bytes_find_byte(s, i, 59) if (al_num_eq(ns, -2) or ((ns >= 0) and (ns < i))) else ns)
            delim = xac_min_pos(q1, s1)
            if ((delim < 0) or (hit < delim)):
                return True
            elif al_num_eq(delim, q1):
                nxt = xac_skip_str_body(s, al_wrap((delim + 1)), n)
                if (nxt < 0):
                    return True
                else:
                    return xac_scan_code_import_fast(s, nxt, n, -2, s1, b1, i1)
            else:
                nl = bytes_find_byte(s, al_wrap((delim + 1)), 10)
                if (nl < 0):
                    return None
                else:
                    return xac_scan_code_import_fast(s, al_wrap((nl + 1)), n, q1, -2, b1, i1)

# Return nil when no '|' or case-insensitive "import" occurs outside strings and comments, skipping full AST parse.
def xac_src_may_have_import_code_p(s: str) -> bool:
    n = al_len(s)
    st = xac_skip_shebang(s, n)
    return xac_scan_code_import_fast(s, st, n, -2, -2, -2, -2)

# Preserve the conservative reader gate: import text anywhere, bars, or backslashes trigger the full parse.
def xac_may_have_import_p(s: Any) -> bool:
    return (
        al_bool((not (s is None))) and
        (
            al_bool((bytes_find_byte(s, 0, 124) >= 0)) or
            (
                al_bool((bytes_find_byte(s, 0, 92) >= 0)) or
                al_bool((xac_find_import_pos(s, 0, al_len(s)) >= 0))
            )
        )
    )

# Check whether a byte is a valid leading character of a dotted module path segment (letter or underscore).
def xac_mod_seg_start_p(c: int) -> bool:
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Check whether a byte is valid inside a module path segment (alphanumeric, underscore, or hyphen).
def xac_mod_seg_char_p(c: int) -> bool:
    return al_or(
        xac_mod_seg_start_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Validate dot-separated module segments (at most 8 segments, no empty segments, safe identifier charset).
def xac_valid_mod_name_loop(s: str, i: int, n: int, seg_len: int, seg_cnt: int) -> bool:
    if (i >= n):
        return (al_bool((seg_len > 0)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if (al_num_eq(seg_len, 0) or (seg_cnt >= 8)):
                return None
            else:
                return xac_valid_mod_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
        elif al_num_eq(seg_len, 0):
            if al_truthy(xac_mod_seg_start_p(c)):
                return xac_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            else:
                return None
        elif al_truthy(xac_mod_seg_char_p(c)):
            return xac_valid_mod_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        else:
            return None

# Enforce module name syntax (1..64 bytes, safe dotted segments) to block path traversal in (import ...).
def xac_valid_mod_name_p(name: Any) -> bool:
    if ((name is None) or (not stringp(name))):
        return None
    else:
        n = al_len(name)
        if (al_num_eq(n, 0) or (n > 64)):
            return None
        else:
            return xac_valid_mod_name_loop(name, 0, n, 0, 1)

# Tail-recursively split a validated dotted module name on '.' into path segments.
def xac_split_mod_segs_loop(s: str, i: int, n: int, start: int, acc: XacStrList) -> XacStrList:
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), 46):
        return xac_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(al_sub(s, start, i), acc))
    else:
        return xac_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Split a module name like 'a.b.c' into relative directory/file segments.
def xac_split_mod_segs(name: str) -> XacStrList:
    return xac_split_mod_segs_loop(name, 0, al_len(name), 0, None)

# Test via sys-lstat whether a path (with trailing slashes stripped) is itself a symbolic link.
# !caps: (!fs-ro !try)
def xac_symlink_p(path: Any) -> bool:
    if ((path is None) or al_num_eq(al_len(path), 0) or al_truthy(xac_has_bad_path_ctrl_p(path))):
        return None
    else:
        return xac_lstat_symlink_p(xac_strip_trailing_slashes(path))

# Check via sys-stat that a path exists and is a directory.
# !caps: (!fs-ro !try)
def xac_dir_p(p: str) -> bool:
    st = xac_try_stat(p)
    return (al_bool((not (st is None))) and al_bool((not (nth(3, st) is None))))

# Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
def xac_proc_env_find_loop(buf: str, pos: int, n: int, name: str, nlen: int) -> Any:
    if (pos >= n):
        return None
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        elen = al_wrap((end - pos))
        if ((elen > nlen) and
            al_num_eq(al_at(buf, al_wrap((pos + nlen))), 61) and
            al_truthy(xac_match_at_loop(buf, pos, name, 0, nlen))):
            return cons(True, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1)))), end))
        else:
            return xac_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)

# Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
# !caps: (!fs-ro !exec !try)
def xac_getenv(name: str) -> Any:
    pr = xa_try((lambda : read_file("/proc/self/environ")))
    if al_eq(al_at(pr, 0), sym("ok")):
        buf = al_at(pr, 1)
        hit = xac_proc_env_find_loop(buf, 0, al_len(buf), name, al_len(name))
        if (hit is None):
            return None
        else:
            return tail(hit)
    else:
        sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
        if al_num_eq(nth(0, ex), 0):
            return nth(1, ex)
        else:
            return None

# Check whether a segment list contains "." or ".." traversal components.
def xac_has_dot_seg_p(segs: XacStrList) -> bool:
    if (segs is None):
        return None
    elif (al_equal(head(segs), ".") or al_equal(head(segs), "..")):
        return True
    else:
        return xac_has_dot_seg_p(tail(segs))

# Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else sys-getcwd) or nil on error.
# !caps: (!fs-ro !exec !try)
def xac_logical_cwd() -> Any:
    phys = xac_current_dir()
    if (phys is None):
        return None
    else:
        pwd_raw = xac_getenv("PWD")
        if ((not (pwd_raw is None)) and
            al_truthy(xac_abs_path_p(pwd_raw)) and
            (not al_truthy(xac_has_bad_path_ctrl_p(pwd_raw)))):
            pwd_clean = xac_strip_trailing_slashes(pwd_raw)
            if ((not al_truthy(xac_has_dot_seg_p(xac_split_path_segs(pwd_clean)))) and
                al_truthy(xac_dir_p(pwd_clean)) and
                al_equal(xac_realpath(pwd_clean), phys)):
                return pwd_clean
            else:
                return phys
        else:
            return phys

# Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
# !caps: (!fs-ro !try)
def xac_walk_abs_symlink_stack(segs: XacStrList, stk: XacStrList) -> Any:
    if (segs is None):
        return None
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xac_walk_abs_symlink_stack(rem, stk)
        elif al_equal(seg, ".."):
            return xac_walk_abs_symlink_stack(rem, (None if (stk is None) else tail(stk)))
        else:
            next_p = (("/" + seg) if (stk is None) else (head(stk) + "/" + seg))
            if al_truthy(xac_lstat_symlink_p(next_p)):
                os = (xac_apple_os_symlink_target(next_p) if (stk is None) else None)
                if (os is None):
                    return next_p
                else:
                    return xac_walk_abs_symlink_stack(rem, [os, "/private"])
            else:
                return xac_walk_abs_symlink_stack(rem, cons(next_p, stk))

# Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
# !caps: (!fs-ro !try)
def xac_walk_rel_symlink_stack(segs: XacStrList, stk: Any) -> Any:
    if (segs is None):
        return None
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xac_walk_rel_symlink_stack(rem, stk)
        elif al_equal(seg, ".."):
            if ((not (stk is None)) and (not al_equal(head(head(stk)), ".."))):
                return xac_walk_rel_symlink_stack(rem, tail(stk))
            else:
                next_p = (".." if (stk is None) else (tail(head(stk)) + "/.."))
                return xac_walk_rel_symlink_stack(rem, cons(cons("..", next_p), stk))
        else:
            next_p = (seg if (stk is None) else (tail(head(stk)) + "/" + seg))
            if al_truthy(xac_lstat_symlink_p(next_p)):
                return next_p
            else:
                return xac_walk_rel_symlink_stack(rem, cons(cons(seg, next_p), stk))

# Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
# !caps: (!fs-ro !try)
def xac_check_abs_symlink_hit(abs_path: str) -> Any:
    return xac_walk_abs_symlink_stack(xac_split_path_segs(abs_path), None)

# Check every incrementally-pushed prefix of a relative path without prepending $PWD.
# !caps: (!fs-ro !try)
def xac_check_rel_symlink_hit(rel_path: str) -> Any:
    return xac_walk_rel_symlink_stack(xac_split_path_segs(rel_path), None)

# Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
# !caps: (!fs-ro !try)
def xac_mod_path_symlink_hit(path: Any) -> Any:
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xac_has_bad_path_ctrl_p(path)):
        return path
    else:
        p = xac_strip_trailing_slashes(path)
        if al_truthy(xac_abs_path_p(p)):
            return xac_check_abs_symlink_hit(p)
        else:
            return xac_check_rel_symlink_hit(p)

# Walk every prefix component of a writable path (expanding logical $PWD for relative paths and incrementally checking every segment) via sys-lstat.
# !caps: (!fs-ro !exec !try)
def xac_path_symlink_hit(path: Any) -> Any:
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xac_has_bad_path_ctrl_p(path)):
        return path
    else:
        p = xac_strip_trailing_slashes(path)
        if al_truthy(xac_abs_path_p(p)):
            return xac_check_abs_symlink_hit(p)
        else:
            lcwd = xac_logical_cwd()
            if (lcwd is None):
                return path
            else:
                return xac_check_abs_symlink_hit(xac_path_join(lcwd, p))

# Validate that --lib-dir has no control chars, contains no symlinks along its path, and is an existing directory.
# !caps: (!fs-ro !try)
def xac_validate_lib_dir(opts: XacOpts) -> Any:
    ld = opts.get("lib-dir")
    if (ld is None):
        return None
    elif (al_num_eq(al_len(ld), 0) or al_truthy(xac_has_bad_path_ctrl_p(ld))):
        return ("--lib-dir is invalid: " + ld)
    else:
        shit = xac_mod_path_symlink_hit(ld)
        if (not (shit is None)):
            return ("Security error: refusing symlinked --lib-dir path: " + shit)
        else:
            st = xac_try_stat(ld)
            if ((st is None) or (nth(3, st) is None)):
                return ("--lib-dir is not an existing directory: " + ld)
            else:
                return None

# Walk module segments under a verified root via sys-lstat, refusing symlinks and non-regular leaf files.
# !caps: (!fs-ro !try)
def xac_probe_mod_segs_loop(cur: str, segs: XacStrList) -> XacTagged[Any]:
    if (segs is None):
        return cons(sym("missing"), None)
    else:
        last_p = al_bool((tail(segs) is None))
        seg = ((head(segs) + ".aln") if al_truthy(last_p) else head(segs))
        next_p = ((cur + seg) if al_num_eq(al_at(cur, -1), 47) else (cur + "/" + seg))
        st = xac_try_lstat(next_p)
        if (st is None):
            return cons(sym("missing"), None)
        elif al_num_eq((nth(2, st) & 61440), 40960):
            return cons(sym("sec"), ("Security error: refusing symlinked module path: " + next_p))
        elif al_truthy(last_p):
            if al_num_eq((nth(2, st) & 61440), 32768):
                return cons(sym("ok"), next_p)
            else:
                return cons(sym("sec"), ("Security error: module path is not a regular file: " + next_p))
        elif (nth(3, st) is None):
            return cons(sym("missing"), None)
        else:
            return xac_probe_mod_segs_loop(next_p, tail(segs))

# Safely resolve a module under a trusted root via native sys-lstat, refusing symlinks at any ancestor or leaf and requiring a regular file.
# !caps: (!fs-ro !try)
def xac_probe_mod_in_root(root: str, segs: XacStrList) -> XacTagged[Any]:
    if al_truthy(xac_has_bad_path_ctrl_p(root)):
        return cons(sym("sec"), ("Security error: invalid search root: " + root))
    else:
        r = xac_strip_trailing_slashes(root)
        if al_num_eq(al_len(r), 0):
            return cons(sym("missing"), None)
        else:
            shit = xac_mod_path_symlink_hit(r)
            if (not (shit is None)):
                return cons(sym("sec"), ("Security error: refusing symlinked module path: " + shit))
            else:
                rst = xac_try_lstat(r)
                if ((rst is None) or (nth(3, rst) is None)):
                    return cons(sym("missing"), None)
                else:
                    return xac_probe_mod_segs_loop(r, segs)

# Locate an imported module file by probing the entry directory first and optional --lib-dir second.
# !caps: (!fs-ro !try)
def xac_find_mod_file(mod_name: str, entry_dir: str, lib_dir: Any) -> XacTagged[str]:
    if (not al_truthy(xac_valid_mod_name_p(mod_name))):
        return cons(sym("err"), ("Security error: invalid module name: " + mod_name))
    else:
        segs = xac_split_mod_segs(mod_name)
        r1 = xac_probe_mod_in_root(entry_dir, segs)
        if al_eq(head(r1), sym("ok")):
            return r1
        elif al_eq(head(r1), sym("sec")):
            return cons(sym("err"), tail(r1))
        elif (not (lib_dir is None)):
            r2 = xac_probe_mod_in_root(lib_dir, segs)
            if al_eq(head(r2), sym("ok")):
                return r2
            elif al_eq(head(r2), sym("sec")):
                return cons(sym("err"), tail(r2))
            else:
                return cons(
                    sym("err"),
                    ("Module error: module '" + mod_name + "' not found in " + entry_dir + " or " + lib_dir)
                )
        else:
            return cons(sym("err"), ("Module error: module '" + mod_name + "' not found in " + entry_dir))

# Format a non-symbol (import ...) argument for security error reporting.
def xac_format_bad_mod_arg(arg: Any) -> str:
    if stringp(arg):
        return arg
    elif (arg is None):
        return "nil"
    elif al_eq(arg, True):
        return "t"
    elif symbolp(arg):
        return str(arg)
    else:
        return format_sexp(arg)

# Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating seen imports.
def xac_check_import_form(form: tuple[Any, Any], cur_mod: Any, seen_imps: XacStrSet, imps_rev: XacStrList) -> XacResult[Any]:
    if (not pairp(tail(form))):
        return cons(None, "Security error: invalid module name: ")
    else:
        arg = head(tail(form))
        if (not symbolp(arg)):
            return cons(None, ("Security error: invalid module name: " + xac_format_bad_mod_arg(arg)))
        else:
            nm = str(arg)
            if (not al_truthy(xac_valid_mod_name_p(nm))):
                return cons(None, ("Security error: invalid module name: " + nm))
            elif ((not (cur_mod is None)) and al_equal(nm, cur_mod)):
                return cons(None, ("Module error: circular import detected: " + cur_mod + " -> " + cur_mod))
            elif (nm in seen_imps):
                return cons(True, cons(seen_imps, imps_rev))
            else:
                return cons(True, cons(map_put(seen_imps, nm, True), cons(nm, imps_rev)))

# Scan direct child forms inside a (module ...) block to collect and validate its (import ...) declarations.
def xac_scan_mod_children(forms: Any, cur_mod: Any, seen_imps: XacStrSet, imps_rev: XacStrList) -> XacResult[Any]:
    if (not pairp(forms)):
        return cons(True, cons(seen_imps, imps_rev))
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            return xac_let_ok((ir(xac_check_import_form(f, cur_mod, seen_imps, imps_rev)))(), xac_scan_mod_children(tail(forms), cur_mod, head(ir), tail(ir)))
        else:
            return xac_scan_mod_children(tail(forms), cur_mod, seen_imps, imps_rev)

# Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) dependencies.
def xac_scan_ast_mods_loop(forms: Any, inlines: XacStrSet, seen_imps: XacStrSet, imps_rev: XacStrList) -> XacResult[Any]:
    if (not pairp(forms)):
        return cons(True, [inlines, reverse(imps_rev)])
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("module"))):
            mname = (str(head(tail(f))) if (pairp(tail(f)) and symbolp(head(tail(f)))) else None)
            in2 = (map_put(inlines, mname, True) if (not (mname is None)) else inlines)
            return xac_let_ok((cr(
                (
                    xac_scan_mod_children(tail(tail(f)), mname, seen_imps, imps_rev)
                    if pairp(tail(f))
                    else cons(True, cons(seen_imps, imps_rev))
                )
            ))(), xac_scan_ast_mods_loop(tail(forms), in2, head(cr), tail(cr)))
        elif (pairp(f) and al_eq(head(f), sym("import"))):
            return xac_let_ok((ir(xac_check_import_form(f, None, seen_imps, imps_rev)))(), xac_scan_ast_mods_loop(tail(forms), inlines, head(ir), tail(ir)))
        else:
            return xac_scan_ast_mods_loop(tail(forms), inlines, seen_imps, imps_rev)

# Scan a parsed file's top-level forms for inline module declarations and imported module names.
def xac_scan_ast_mods_imports(forms: Any) -> XacResult[Any]:
    return xac_scan_ast_mods_loop(forms, {}, {}, None)

# Filter out inline-defined modules from an import list, retaining only external file dependencies.
def xac_filter_ext_imports_loop(imps: XacStrList, inlines: XacStrSet, acc: XacStrList) -> XacStrList:
    if (imps is None):
        return reverse(acc)
    else:
        m = head(imps)
        if (m in inlines):
            return xac_filter_ext_imports_loop(tail(imps), inlines, acc)
        else:
            return xac_filter_ext_imports_loop(tail(imps), inlines, cons(m, acc))

# Format a circular (import ...) chain from the active DFS stack for module error diagnostics.
def xac_format_cycle_loop(active: XacStrList, target: str, acc: XacStrList) -> str:
    if (active is None):
        return string_join(cons(target, acc), " -> ")
    else:
        m = head(active)
        if al_equal(m, target):
            return string_join(cons(m, acc), " -> ")
        else:
            return xac_format_cycle_loop(tail(active), target, cons(m, acc))

# Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
def xac_push_visit_frames(imps: XacStrList, depth: int, stack: list[Any]) -> list[Any]:
    if (imps is None):
        return stack
    else:
        return xac_push_visit_frames(tail(imps), depth, cons([sym("visit"), head(imps), depth], stack))

# Parse an Alien source file and extract its inline module names and external import list.
def xac_scan_file_imports(path: str, txt: str) -> XacResult[Any]:
    return xac_let_ok_with(e(cons(None, ("parse error in " + path + ": " + e))), forms(xac_parse_lisp(txt))(), xac_let_ok(info(xac_scan_ast_mods_imports(forms))(), cons(
        True,
        [
            al_at(info, 0),
            al_at(info, 1),
            (
                pairp(forms) and
                (
                    al_bool((tail(forms) is None)) and
                    (pairp(head(forms)) and al_eq(head(head(forms)), sym("module")))
                )
            )
        ]
    )))

# Resolve dependencies in topological order, retaining each file's name, imports and single-module flag for Tier 1.
# !caps: (!fs-ro !exec !try)
def xac_resolve_dfs_loop(stack: list[Any], visiting: XacStrSet, active: XacStrList, visited: XacStrSet, cnt: int, ordered_rev: list[Any], entry_dir: str, lib_dir: Any) -> XacResult[Any]:
    if (stack is None):
        return cons(True, reverse(ordered_rev))
    else:
        fr = head(stack)
        rem = tail(stack)
        tag = head(fr)
        mname = nth(1, fr)
        if al_eq(tag, sym("finish")):
            return xac_resolve_dfs_loop(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, True), cnt, cons(nth(2, fr), ordered_rev), entry_dir, lib_dir)
        else:
            depth = nth(2, fr)
            if (mname in visited):
                return xac_resolve_dfs_loop(rem, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir)
            elif (mname in visiting):
                return cons(
                    None,
                    ("Module error: circular import detected: " + xac_format_cycle_loop(active, mname, [mname]))
                )
            elif (depth > 64):
                return cons(None, "Module error: import recursion depth exceeds limit (64)")
            elif (cnt >= 256):
                return cons(None, "Module error: resolved module count exceeds limit (256)")
            else:
                return xac_let_err_with(e(cons(None, e)), (mpath(xac_find_mod_file(mname, entry_dir, lib_dir)))(), (
                    lambda mtxt:
                        xac_let_ok((info(xac_scan_file_imports(mpath, mtxt)))(), (
                            lambda inlines, imps:
                                (cons(None, ("Module error: file " + mpath + " must declare (module " + mname + " ...)")) if (not (mname in inlines)) else (cons(None, ("Module error: circular import detected: " + mname + " -> " + mname)) if al_truthy(xac_str_list_contains_p(imps, mname)) else (
                                    lambda ext_imps:
                                        (
                                            lambda part:
                                                (
                                                    lambda st1:
                                                        (
                                                            lambda st2:
                                                                xac_resolve_dfs_loop(st2, map_put(visiting, mname, True), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir)
                                                        )(xac_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1))
                                                )(cons([sym("finish"), mname, part], rem))
                                        )([cons(mpath, mtxt), mname, ext_imps, al_at(info, 2)])
                                )(xac_filter_ext_imports_loop(imps, inlines, None))))
                        )(al_at(info, 0), al_at(info, 1)))
                )(read_file(mpath)))

# Tail-recursively check whether output (with precomputed sys-stat tuple out-st) aliases any resolved module path.
# !caps: (!fs-ro !exec !try)
def xac_module_output_alias_loop(output, out_st, modules):
    if (modules is None):
        return None
    else:
        return al_or(
            xac_output_alias_st_p(output, out_st, head(head(modules))),
            lambda: xac_module_output_alias_loop(output, out_st, tail(modules))
        )

# Check whether a build output path aliases any resolved imported module file.
# !caps: (!fs-ro !exec !try)
def xac_module_output_alias_p(output: Any, modules: list[XacStrPair]) -> bool:
    if ((output is None) or (modules is None)):
        return None
    else:
        out_st = xac_try_stat(output)
        if (out_st is None):
            return None
        else:
            return xac_module_output_alias_loop(output, out_st, modules)

# Project resolved records back to source pairs for bundling and output-alias checks.
# local
def xac_dep_source_pairs(parts: list[Any], acc: list[XacStrPair]) -> list[XacStrPair]:
    if (parts is None):
        return reverse(acc)
    else:
        return xac_dep_source_pairs(tail(parts), cons(al_at(head(parts), 0), acc))

# Resolve transitive imports and retain their metadata for macro expansion, with the entry record last.
# local
# !caps: (!fs-ro !exec !try)
def xac_resolve_entry_deps_info(opts: XacOpts, entry_path: str, lib_ok: bool) -> XacTagged[Any]:
    lib_err = (None if al_truthy(lib_ok) else xac_validate_lib_dir(opts))
    if (not (lib_err is None)):
        return cons(sym("err"), lib_err)
    else:
        src = read_file(entry_path)
        if (not al_truthy(xac_src_may_have_import_code_p(src))):
            return cons(sym("direct"), cons(entry_path, src))
        else:
            return xac_let_ok_with(e(cons(sym("err"), e)), (info(xac_scan_file_imports(entry_path, src)))(), (
                lambda inlines:
                    (
                        lambda imps:
                            (
                                lambda ext_imps:
                                    (
                                        cons(sym("direct"), cons(entry_path, src))
                                        if (ext_imps is None)
                                        else (
                                            lambda entry_dir:
                                                (
                                                    lambda lib_dir:
                                                        (
                                                            lambda init_st:
                                                                xac_let_ok_with(e(cons(sym("err"), e)), (mods(xac_resolve_dfs_loop(init_st, {}, None, {}, 0, None, entry_dir, lib_dir)))(), (
                                                                    lambda pairs:
                                                                        (
                                                                            cons(sym("err"), "output aliases an imported source")
                                                                            if (al_truthy(xac_module_output_alias_p(opts.get("bin"), pairs)) or
                                                                                (al_truthy(opts.get("expand-macros")) and
                                                                                    al_truthy(xac_module_output_alias_p(opts.get("lean-out"), pairs))))
                                                                            else cons(sym("mods"), append(mods, [[cons(entry_path, src), None, None, None]]))
                                                                        )
                                                                )(xac_dep_source_pairs(mods, None)))
                                                        )(xac_push_visit_frames(reverse(ext_imps), 1, None))
                                                )(opts.get("lib-dir"))
                                        )(xac_dirname(entry_path))
                                    )
                            )(xac_filter_ext_imports_loop(imps, inlines, None))
                    )(al_at(info, 1))
            )(al_at(info, 0)))

# Return the original source pairs to callers that do not need Tier 1 dependency metadata.
# local
# !caps: (!fs-ro !exec !try)
def xac_resolve_entry_deps_ex(opts: XacOpts, entry_path: str, lib_ok: bool) -> XacTagged[Any]:
    r = xac_resolve_entry_deps_info(opts, entry_path, lib_ok)
    if al_eq(head(r), sym("mods")):
        return cons(sym("mods"), xac_dep_source_pairs(tail(r), None))
    else:
        return r

# Resolve transitive external imports for an entry file, guarding --lib-dir and output aliasing.
# !caps: (!fs-ro !exec !try)
def xac_resolve_entry_deps(opts: XacOpts, entry_path: str) -> XacTagged[Any]:
    return xac_resolve_entry_deps_ex(opts, entry_path, None)

# Concatenate ordered (path . source) module pairs with trailing newlines into a single bundle string,
# stripping any byte-0 `#!` shebang from each file (replacing with LF so line 2 cannot become a shebang).
def xac_concat_pair_contents_loop(pairs: list[XacStrPair], acc: XacStrList) -> str:
    if (pairs is None):
        return bytes_concat(reverse(acc))
    else:
        raw = tail(head(pairs))
        n = al_len(raw)
        sb = xac_skip_shebang(raw, n)
        txt = (("\n" + al_sub(raw, sb, n)) if (sb > 0) else raw)
        tn = al_len(txt)
        acc1 = cons(txt, acc)
        acc2 = (acc1 if ((tn > 0) and al_num_eq(al_at(txt, -1), 10)) else cons("\n", acc1))
        return xac_concat_pair_contents_loop(tail(pairs), acc2)

# Check raw bundle parts so macro-free builds never resolve or hash a compiler for the cache.
# local
def xac_macro_pairs_p(pairs: list[XacStrPair]) -> bool:
    return (
        al_or(xac_may_have_defmacro_p(tail(head(pairs))), lambda: xac_macro_pairs_p(tail(pairs)))
        if al_truthy(pairs)
        else None
    )

# Extract the lowercased declared name from a bare symbol or generic `(name ...)` header, or nil if invalid.
# local
def xac_macro_hdr_name(hdr: Any) -> Any:
    s = (head(hdr) if pairp(hdr) else hdr)
    if (symbolp(s) and (not (s is None))):
        return string_downcase(str(s))
    else:
        return None

# Record a lowercased ambient top-level name unless it is missing or collides with reserved `__mg_` gensyms.
# local
def xac_macro_add_name(nm: Any, names: XacStrSet) -> Any:
    if (stringp(nm) and (al_len(nm) > 0) and (not al_truthy(xac_starts_with_p(nm, "__mg_")))):
        return map_put(names, nm, True)
    else:
        return None

# Record conservative `<struct>-<sym>` and `<struct>-with-<sym>` names for every symbol in a struct's field specs.
# local
def xac_macro_add_struct_fields(sname: str, stk: list[Any], names: XacStrSet) -> Any:
    if (stk is None):
        return names
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xac_macro_add_struct_fields(sname, rem, names)
        elif symbolp(x):
            fn = string_downcase(str(x))
            a = xac_macro_add_name((sname + "-" + fn), names)
            b = (xac_macro_add_name((sname + "-with-" + fn), a) if al_truthy(a) else None)
            if al_truthy(b):
                return xac_macro_add_struct_fields(sname, rem, b)
            else:
                return None
        elif pairp(x):
            return xac_macro_add_struct_fields(sname, cons(head(x), cons(tail(x), rem)), names)
        else:
            return xac_macro_add_struct_fields(sname, rem, names)

# Record `<variant>-<field>` accessor names for a top-level `data` variant's field list.
# local
def xac_macro_add_data_fields(vname: str, fields: Any, names: XacStrSet) -> Any:
    if (fields is None):
        return names
    elif (not pairp(fields)):
        return None
    else:
        fl = head(fields)
        fs = (head(fl) if pairp(fl) else fl)
        n1 = (
            xac_macro_add_name((vname + "-" + string_downcase(str(fs))), names)
            if (symbolp(fs) and (not (fs is None)))
            else names
        )
        if al_truthy(n1):
            return xac_macro_add_data_fields(vname, tail(fields), n1)
        else:
            return None

# Record constructor, predicate, field-accessor, and nullary variant names for every variant of a top-level `data` form.
# local
def xac_macro_add_data_vars_ex(vars: Any, names: XacStrSet, nulls: XacStrSet) -> Any:
    if (vars is None):
        return cons(names, nulls)
    elif (not pairp(vars)):
        return None
    else:
        v = head(vars)
        vs = (head(v) if pairp(v) else v)
        vn = (string_downcase(str(vs)) if (symbolp(vs) and (not (vs is None))) else None)
        n1 = (xac_macro_add_name(vn, names) if al_truthy(vn) else None)
        n2 = (xac_macro_add_name((vn + "-p"), n1) if al_truthy(n1) else None)
        n3 = (xac_macro_add_data_fields(vn, tail(v), n2) if (al_truthy(n2) and pairp(v)) else n2)
        is_nullary = (symbolp(v) or (pairp(v) and al_bool((tail(v) is None))))
        nu1 = (
            map_put(nulls, vn, True)
            if (al_truthy(n3) and al_truthy(is_nullary) and al_truthy(vn))
            else nulls
        )
        if al_truthy(n3):
            return xac_macro_add_data_vars_ex(tail(vars), n3, nu1)
        else:
            return None

# Record method names declared by a top-level `trait` form.
# local
def xac_macro_add_trait_methods(ms: Any, names: XacStrSet) -> Any:
    if (ms is None):
        return names
    elif (not pairp(ms)):
        return None
    else:
        m = head(ms)
        mn = (
            string_downcase(str(head(m)))
            if (pairp(m) and symbolp(head(m)) and (not (head(m) is None)))
            else None
        )
        n1 = (xac_macro_add_name(mn, names) if al_truthy(mn) else None)
        if al_truthy(n1):
            return xac_macro_add_trait_methods(tail(ms), n1)
        else:
            return None

# Collect top-level `(vec all-names type-names nullary-variants)` outside `(module ...)` blocks; return nil on
# top-level `defmacro`, `progn`, bare expressions, or malformed forms.
# local
def xac_macro_ambient_forms(forms: Any, names: XacStrSet, typs: XacStrSet, nulls: XacStrSet) -> Any:
    if (forms is None):
        return [names, typs, nulls]
    elif (not pairp(forms)):
        return None
    else:
        f = head(forms)
        if ((not pairp(f)) or
            (not symbolp(head(f))) or
            (head(f) is None) or
            (xac_proper_list_len_loop(f, 0) < 2)):
            return None
        else:
            hn = string_downcase(str(head(f)))
            st = ([names, typs, nulls] if (al_equal(hn, "module") or
                al_equal(hn, "import") or
                al_equal(hn, "export") or
                al_equal(hn, "impl") or
                al_equal(hn, "export-c")) else ((
                lambda n1:
                    ([n1, typs, nulls] if al_truthy(n1) else None)
            )(xac_macro_add_name(xac_macro_hdr_name(head(tail(f))), names)) if (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "defvar") or
                al_equal(hn, "extern-c")) else ((
                lambda tn:
                    (
                        lambda n1:
                            ([n1, map_put(typs, tn, True), nulls] if al_truthy(n1) else None)
                    )((xac_macro_add_name(tn, names) if al_truthy(tn) else None))
            )(xac_macro_hdr_name(head(tail(f)))) if al_equal(hn, "type") else ((
                lambda sn:
                    (
                        lambda a:
                            (
                                lambda b:
                                    (
                                        lambda c:
                                            (
                                                lambda d:
                                                    ([d, map_put(typs, sn, True), nulls] if al_truthy(d) else None)
                                            )((xac_macro_add_struct_fields(sn, tail(tail(f)), c) if al_truthy(c) else None))
                                    )((xac_macro_add_name((sn + "-p"), b) if al_truthy(b) else None))
                            )((xac_macro_add_name(("make-" + sn), a) if al_truthy(a) else None))
                    )((xac_macro_add_name(sn, names) if al_truthy(sn) else None))
            )(xac_macro_hdr_name(head(tail(f)))) if (al_equal(hn, "struct") or al_equal(hn, "defstruct")) else ((
                lambda dn:
                    (
                        lambda a:
                            (
                                lambda b:
                                    (
                                        lambda pr:
                                            ([head(pr), map_put(typs, dn, True), tail(pr)] if al_truthy(pr) else None)
                                    )((xac_macro_add_data_vars_ex(tail(tail(f)), b, nulls) if al_truthy(b) else None))
                            )((xac_macro_add_name((dn + "-p"), a) if al_truthy(a) else None))
                    )((xac_macro_add_name(dn, names) if al_truthy(dn) else None))
            )(xac_macro_hdr_name(head(tail(f)))) if al_equal(hn, "data") else ((
                lambda tn:
                    (
                        lambda a:
                            (
                                lambda b:
                                    ([b, typs, nulls] if al_truthy(b) else None)
                            )((xac_macro_add_trait_methods(tail(tail(f)), a) if al_truthy(a) else None))
                    )((xac_macro_add_name(tn, names) if al_truthy(tn) else None))
            )(xac_macro_hdr_name(head(tail(f)))) if al_equal(hn, "trait") else None))))))
            if al_truthy(st):
                return xac_macro_ambient_forms(tail(forms), al_at(st, 0), al_at(st, 1), al_at(st, 2))
            else:
                return None

# Scan all non-single-module bundle parts (entry file and multi-form files) for ambient top-level names;
# return `(vec amb-all amb-types amb-nullaries)` or nil if any part is unparseable or holds a top-level macro/progn/expr.
# local
def xac_macro_ambient_scope(parts: list[Any], names: XacStrSet, typs: XacStrSet, nulls: XacStrSet) -> Any:
    if (parts is None):
        return [names, typs, nulls]
    else:
        part = head(parts)
        if al_truthy(al_at(part, 3)):
            return xac_macro_ambient_scope(tail(parts), names, typs, nulls)
        else:
            r = xac_parse_lisp(tail(al_at(part, 0)))
            if al_truthy(head(r)):
                st = xac_macro_ambient_forms(tail(r), names, typs, nulls)
                if al_truthy(st):
                    return xac_macro_ambient_scope(tail(parts), al_at(st, 0), al_at(st, 1), al_at(st, 2))
                else:
                    return None
            else:
                return None

# Push vector elements onto an iterative AST worklist.
# local
def xac_macro_push_vec(v: Any, i: int, n: int, stk: list[Any]) -> list[Any]:
    if (i >= n):
        return stk
    else:
        return xac_macro_push_vec(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), stk))

# Collect all lowercased symbol names appearing anywhere in an AST worklist.
# local
def xac_mac_all_syms(stk: list[Any], out: XacStrList) -> XacStrList:
    if (stk is None):
        return out
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            return xac_mac_all_syms(rem, cons(string_downcase(str(x)), out))
        elif pairp(x):
            return xac_mac_all_syms(cons(head(x), cons(tail(x), rem)), out)
        elif vecp(x):
            return xac_mac_all_syms(xac_macro_push_vec(x, 0, al_len(x), rem), out)
        else:
            return xac_mac_all_syms(rem, out)

# Add one parameter or binder name (ignoring `&rest`) into a lexical-shadowing set.
# local
def xac_mac_bind_one(p: Any, lex: XacStrSet) -> XacStrSet:
    s = (head(p) if pairp(p) else p)
    if (symbolp(s) and (not (s is None))):
        sn = string_downcase(str(s))
        if al_equal(sn, "&rest"):
            return lex
        else:
            return map_put(lex, sn, True)
    else:
        return lex

# Add all parameter names from a proper or dotted parameter list into a lexical-shadowing set.
# local
def xac_mac_bind_ps(ps: Any, lex: XacStrSet) -> XacStrSet:
    if (ps is None):
        return lex
    elif pairp(ps):
        return xac_mac_bind_ps(tail(ps), xac_mac_bind_one(head(ps), lex))
    else:
        return xac_mac_bind_one(ps, lex)

# Push proper or dotted list elements paired with lexical set `lex` onto the eval-symbol worklist.
# local
def xac_mac_push_lex(xs: Any, lex: XacStrSet, stk: list[Any]) -> list[Any]:
    if (xs is None):
        return stk
    elif pairp(xs):
        return xac_mac_push_lex(tail(xs), lex, cons(cons(head(xs), lex), stk))
    else:
        return cons(cons(xs, lex), stk)

# Push all elements (including dotted tail) onto a plain AST worklist.
# local
def xac_mac_push_any(xs: Any, stk: list[Any]) -> list[Any]:
    if (xs is None):
        return stk
    elif pairp(xs):
        return xac_mac_push_any(tail(xs), cons(head(xs), stk))
    else:
        return cons(xs, stk)

# Push vector elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
# local
def xac_mac_push_qq_vec(v: Any, i: int, n: int, d: int, stk: list[Any]) -> list[Any]:
    if (i >= n):
        return stk
    else:
        return xac_mac_push_qq_vec(v, al_wrap((i + 1)), n, d, cons(cons(al_vec_ref(v, i), d), stk))

# Push list elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack.
# local
def xac_mac_push_qq_list(xs: Any, d: int, stk: list[Any]) -> list[Any]:
    if (xs is None):
        return stk
    elif pairp(xs):
        return xac_mac_push_qq_list(tail(xs), d, cons(cons(head(xs), d), stk))
    else:
        return cons(cons(xs, d), stk)

# Walk a quasiquote template (including `#(...)` vectors) and enqueue only depth-0 `unquote`/`unquote-splicing` expressions.
# local
def xac_mac_push_qq_unq(stk: list[Any], lex: XacStrSet, out: list[Any]) -> list[Any]:
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if vecp(e):
            return xac_mac_push_qq_unq(xac_mac_push_qq_vec(e, 0, al_len(e), d, rem), lex, out)
        elif (not pairp(e)):
            return xac_mac_push_qq_unq(rem, lex, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xac_mac_push_qq_unq(xac_mac_push_qq_list(tl, d, rem), lex, out)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_num_eq(d, 0):
                    return xac_mac_push_qq_unq(rem, lex, cons(cons(head(tl), lex), out))
                else:
                    return xac_mac_push_qq_unq(cons(cons(head(tl), al_wrap((d - 1))), rem), lex, out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xac_mac_push_qq_unq(cons(cons(head(tl), al_wrap((d + 1))), rem), lex, out)
            else:
                return xac_mac_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out)

# Collect pattern-bound variable names (excluding `_`) from a `match`/`recv-match` pattern.
# local
def xac_mac_pat_lex(stk: list[Any], lex: XacStrSet) -> XacStrSet:
    if (stk is None):
        return lex
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or al_eq(p, True) or numberp(p) or f64p(p) or stringp(p)):
            return xac_mac_pat_lex(rem, lex)
        elif symbolp(p):
            sn = string_downcase(str(p))
            if al_equal(sn, "_"):
                return xac_mac_pat_lex(rem, lex)
            else:
                return xac_mac_pat_lex(rem, map_put(lex, sn, True))
        elif pairp(p):
            if (symbolp(head(p)) and
                (al_equal(string_downcase(str(head(p))), "quote") or
                    al_equal(string_downcase(str(head(p))), "__xa_vec_lit"))):
                return xac_mac_pat_lex(rem, lex)
            else:
                return xac_mac_pat_lex(xac_mac_push_any(tail(p), rem), lex)
        else:
            return xac_mac_pat_lex(rem, lex)

# Shadowing set of one `match` clause pattern (bare top-level `else` binds nothing).
# local
def xac_mac_clause_pat_lex(pat: Any, lex: XacStrSet) -> XacStrSet:
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return lex
    else:
        return xac_mac_pat_lex([pat], lex)

# Enqueue constructor heads appearing inside `match` patterns so top-level/module ADTs are tracked.
# local
def xac_mac_push_pat_ctors(pstk: list[Any], lex: XacStrSet, stk: list[Any]) -> list[Any]:
    if (pstk is None):
        return stk
    else:
        p = head(pstk)
        rem = tail(pstk)
        if (not pairp(p)):
            return xac_mac_push_pat_ctors(rem, lex, stk)
        else:
            hd = head(p)
            if (not symbolp(hd)):
                return xac_mac_push_pat_ctors(rem, lex, stk)
            else:
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xac_mac_push_pat_ctors(rem, lex, stk)
                elif (al_equal(hn, "or") or
                    al_equal(hn, "cons") or
                    al_equal(hn, "list") or
                    al_equal(hn, "vec") or
                    al_equal(hn, "and") or
                    al_equal(hn, "as")):
                    return xac_mac_push_pat_ctors(xac_mac_push_any(tail(p), rem), lex, stk)
                else:
                    return xac_mac_push_pat_ctors(xac_mac_push_any(tail(p), rem), lex, cons(cons(hd, lex), stk))

# Enqueue `let`/`let*`/`par-let` binding RHSs and typed-binder type annotations, returning `(vec stk blex out)`.
# local
def xac_mac_scan_let_bnds(bnds: Any, lex: XacStrSet, blex: XacStrSet, is_st: bool, stk: list[Any], out: XacStrList) -> Any:
    if (not pairp(bnds)):
        return [stk, blex, out]
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            lhs = head(b)
            s1 = cons(cons(head(tail(b)), (blex if al_truthy(is_st) else lex)), stk)
            nb = xac_mac_bind_one(lhs, blex)
            out1 = (xac_mac_all_syms([tail(lhs)], out) if (pairp(lhs) and pairp(tail(lhs))) else out)
            return xac_mac_scan_let_bnds(tail(bnds), lex, nb, is_st, s1, out1)
        else:
            nb = xac_mac_bind_one((head(b) if pairp(b) else b), blex)
            return xac_mac_scan_let_bnds(tail(bnds), lex, nb, is_st, stk, out)

# Enqueue parameter type annotations and refinement predicates of a `def*` or `lambda` parameter list.
# local
def xac_mac_scan_param_meta(ps: Any, lex: XacStrSet, stk: list[Any], out: XacStrList) -> tuple[list[Any], XacStrList]:
    if (not pairp(ps)):
        return cons(stk, out)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p))):
            out1 = xac_mac_all_syms([head(tail(p))], out)
            stk1 = (cons(cons(nth(2, p), lex), stk) if pairp(tail(tail(p))) else stk)
            return xac_mac_scan_param_meta(tail(ps), lex, stk1, out1)
        else:
            return xac_mac_scan_param_meta(tail(ps), lex, stk, out)

# Enqueue `case` clause bodies (skipping datum keys) for free-symbol scanning.
# local
def xac_mac_scan_case_cls(cls: Any, lex: XacStrSet, stk: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xac_mac_scan_case_cls(tail(cls), lex, xac_mac_push_lex(tail(cl), lex, stk))
        else:
            return xac_mac_scan_case_cls(tail(cls), lex, stk)

# Enqueue `match`/`recv-match` pattern constructors, `:after` timeouts, and arm bodies with pattern vars shadowed.
# local
def xac_mac_scan_match_cls(cls: Any, isrecv: bool, lex: XacStrSet, stk: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        if (not pairp(cl)):
            return xac_mac_scan_match_cls(tail(cls), isrecv, lex, stk)
        else:
            pat = head(cl)
            crem = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after") and
                pairp(tail(pat))):
                return xac_mac_scan_match_cls(tail(cls), isrecv, lex, cons(cons(head(tail(pat)), lex), xac_mac_push_lex(crem, lex, stk)))
            else:
                nlex = xac_mac_clause_pat_lex(pat, lex)
                stk1 = xac_mac_push_pat_ctors([pat], lex, xac_mac_push_lex(crem, nlex, stk))
                return xac_mac_scan_match_cls(tail(cls), isrecv, lex, stk1)

# Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`, `case`).
# local
def xac_mac_scan_eval_syms(stk: list[Any], out: XacStrList) -> XacStrList:
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        lex = tail(it)
        if symbolp(e):
            sn = string_downcase(str(e))
            if (sn in lex):
                return xac_mac_scan_eval_syms(rem, out)
            else:
                return xac_mac_scan_eval_syms(rem, cons(sn, out))
        elif (not pairp(e)):
            return xac_mac_scan_eval_syms(rem, out)
        elif (not symbolp(head(e))):
            return xac_mac_scan_eval_syms(xac_mac_push_lex(e, lex, rem), out)
        else:
            hd = head(e)
            args = tail(e)
            hn = string_downcase(str(head(e)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xac_mac_scan_eval_syms(rem, out)
            elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
                return xac_mac_scan_eval_syms(xac_mac_push_qq_unq([cons(head(args), 0)], lex, rem), out)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(args)):
                pr = xac_mac_scan_let_bnds(head(args), lex, lex, al_equal(hn, "let*"), rem, out)
                return xac_mac_scan_eval_syms(xac_mac_push_lex(tail(args), al_at(pr, 1), al_at(pr, 0)), al_at(pr, 2))
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and pairp(args) and pairp(tail(args))):
                nlex = xac_mac_bind_ps(head(args), lex)
                return xac_mac_scan_eval_syms(cons(cons(head(tail(args)), lex), xac_mac_push_lex(tail(tail(args)), nlex, rem)), out)
            elif (al_equal(hn, "lambda") and pairp(args)):
                nlex = xac_mac_bind_ps(head(args), lex)
                pm = xac_mac_scan_param_meta(head(args), nlex, rem, out)
                aft0 = tail(args)
                has_ret = (
                    (pairp(tail(aft0)) if al_truthy(xac_arrow_sym_p(head(aft0))) else None)
                    if pairp(aft0)
                    else None
                )
                out1 = (xac_mac_all_syms([head(tail(aft0))], tail(pm)) if al_truthy(has_ret) else tail(pm))
                stk1 = (
                    cons(cons(head(tail(head(tail(aft0)))), map_put(nlex, "result", True)), head(pm))
                    if (al_truthy(has_ret) and pairp(head(tail(aft0))) and pairp(tail(head(tail(aft0)))))
                    else head(pm)
                )
                aft1 = (tail(tail(aft0)) if al_truthy(has_ret) else aft0)
                body = xac_skip_cap_spec(aft1)
                return xac_mac_scan_eval_syms(xac_mac_push_lex(body, nlex, stk1), out1)
            elif (al_equal(hn, "case") and pairp(args)):
                return xac_mac_scan_eval_syms(cons(cons(head(args), lex), xac_mac_scan_case_cls(tail(args), lex, rem)), out)
            elif (al_equal(hn, "match") and pairp(args)):
                return xac_mac_scan_eval_syms(cons(cons(head(args), lex), xac_mac_scan_match_cls(tail(args), None, lex, rem)), out)
            elif al_equal(hn, "recv-match"):
                return xac_mac_scan_eval_syms(xac_mac_scan_match_cls(args, True, lex, rem), out)
            else:
                return xac_mac_scan_eval_syms(cons(cons(hd, lex), xac_mac_push_lex(args, lex, rem)), out)

# Add lowercased symbols from an `(export ...)` or `:only (...)` list into an `xac-StrSet`.
# local
def xac_mac_add_sym_list(xs: Any, acc: XacStrSet) -> XacStrSet:
    if (not pairp(xs)):
        return acc
    else:
        s = head(xs)
        return xac_mac_add_sym_list(tail(xs), (map_put(acc, string_downcase(str(s)), True) if (symbolp(s) and (not (s is None))) else acc))

# Collect all names defined inside one module body (used for local def sets and `(export *)` resolution).
# local
def xac_mac_mod_def_set(body: Any, defs: XacStrSet, typs: XacStrSet) -> tuple[XacStrSet, XacStrSet]:
    if (not pairp(body)):
        return cons(defs, typs)
    else:
        f = head(body)
        if ((not pairp(f)) or (not symbolp(head(f))) or (not pairp(tail(f)))):
            return xac_mac_mod_def_set(tail(body), defs, typs)
        else:
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "defmacro")):
                nm = xac_macro_hdr_name(head(tail(f)))
                return xac_mac_mod_def_set(tail(body), (map_put(defs, nm, True) if al_truthy(nm) else defs), typs)
            elif al_equal(hn, "type"):
                tn = xac_macro_hdr_name(head(tail(f)))
                return xac_mac_mod_def_set(tail(body), (map_put(defs, tn, True) if al_truthy(tn) else defs), (map_put(typs, tn, True) if al_truthy(tn) else typs))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                sn = xac_macro_hdr_name(head(tail(f)))
                d1 = (
                    map_put(map_put(map_put(defs, sn, True), ("make-" + sn), True), (sn + "-p"), True)
                    if al_truthy(sn)
                    else defs
                )
                d2 = (al_or(xac_macro_add_struct_fields(sn, tail(tail(f)), d1), lambda: d1) if al_truthy(sn) else d1)
                return xac_mac_mod_def_set(tail(body), d2, (map_put(typs, sn, True) if al_truthy(sn) else typs))
            elif al_equal(hn, "data"):
                dn = xac_macro_hdr_name(head(tail(f)))
                d1 = (map_put(map_put(defs, dn, True), (dn + "-p"), True) if al_truthy(dn) else defs)
                pr = (xac_macro_add_data_vars_ex(tail(tail(f)), d1, {}) if al_truthy(dn) else None)
                d2 = (head(pr) if al_truthy(pr) else d1)
                return xac_mac_mod_def_set(tail(body), d2, (map_put(typs, dn, True) if al_truthy(dn) else typs))
            elif al_equal(hn, "trait"):
                tn = xac_macro_hdr_name(head(tail(f)))
                d1 = (map_put(defs, tn, True) if al_truthy(tn) else defs)
                d2 = (al_or(xac_macro_add_trait_methods(tail(tail(f)), d1), lambda: d1) if al_truthy(tn) else d1)
                return xac_mac_mod_def_set(tail(body), d2, typs)
            else:
                return xac_mac_mod_def_set(tail(body), defs, typs)

# Collect exported names of a dependency `(module dname ...)` form into an `xac-StrSet`.
# local
def xac_mac_mod_exports(body: Any, all_defs: XacStrSet, exps: XacStrSet) -> XacStrSet:
    if (not pairp(body)):
        return exps
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "export")):
            syms = tail(f)
            if (pairp(syms) and symbolp(head(syms)) and al_equal(str(head(syms)), "*")):
                return all_defs
            else:
                return xac_mac_mod_exports(tail(body), all_defs, xac_mac_add_sym_list(syms, exps))
        else:
            return xac_mac_mod_exports(tail(body), all_defs, exps)

# Check whether an `(import mod ...)` clause is unqualified (no `:as`), returning `(cons t only-list-or-nil)` or `nil`.
# local
def xac_mac_unqual_imp_opts(opts: Any, only: Any) -> Any:
    if (opts is None):
        return cons(True, only)
    elif (not pairp(opts)):
        return None
    elif (not symbolp(head(opts))):
        return None
    else:
        k = string_downcase(str(head(opts)))
        if al_equal(k, ":as"):
            return None
        elif (al_equal(k, ":only") and pairp(tail(opts))):
            return xac_mac_unqual_imp_opts(tail(tail(opts)), head(tail(opts)))
        else:
            return None

# Put every key from `src` into `dst`.
# local
def xac_mac_union_set(ks: XacStrList, dst: XacStrSet) -> XacStrSet:
    if (ks is None):
        return dst
    else:
        return xac_mac_union_set(tail(ks), map_put(dst, head(ks), True))

# Index struct generated accessors/updaters into `vmap` pointing to the defining `struct` form.
# local
def xac_mac_put_struct_vmap(sname: str, stk: list[Any], f: Any, vmap: dict[str, Any]) -> dict[str, Any]:
    if (stk is None):
        return vmap
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xac_mac_put_struct_vmap(sname, rem, f, vmap)
        elif symbolp(x):
            fn = string_downcase(str(x))
            return xac_mac_put_struct_vmap(sname, rem, f, map_put(map_put(vmap, (sname + "-" + fn), f), (sname + "-with-" + fn), f))
        elif pairp(x):
            return xac_mac_put_struct_vmap(sname, cons(head(x), cons(tail(x), rem)), f, vmap)
        else:
            return xac_mac_put_struct_vmap(sname, rem, f, vmap)

# Index data variant constructors/predicates into `vmap` pointing to the defining `data` form.
# local
def xac_mac_put_data_vmap(vars: Any, f: Any, vmap: dict[str, Any]) -> dict[str, Any]:
    if (not pairp(vars)):
        return vmap
    else:
        v = head(vars)
        vs = (head(v) if pairp(v) else v)
        v1 = (
            (lambda vn: map_put(map_put(vmap, vn, f), (vn + "-p"), f))(string_downcase(str(vs)))
            if (symbolp(vs) and (not (vs is None)))
            else vmap
        )
        return xac_mac_put_data_vmap(tail(vars), f, v1)

# Index target module macros, local+imported defs, pure helper value map, and type map in one body pass.
# local
def xac_mac_index_target(body: Any, dep_exps: dict[str, XacStrSet], macs: list[Any], mset: XacStrSet, defs: XacStrSet, vmap: dict[str, Any], tmap: dict[str, Any]) -> Any:
    if (not pairp(body)):
        return [reverse(macs), mset, defs, vmap, tmap]
    else:
        f = head(body)
        if ((not pairp(f)) or (not symbolp(head(f))) or (not pairp(tail(f)))):
            return xac_mac_index_target(tail(body), dep_exps, macs, mset, defs, vmap, tmap)
        else:
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "defmacro"):
                mn = xac_macro_hdr_name(head(tail(f)))
                return xac_mac_index_target(tail(body), dep_exps, cons(f, macs), (map_put(mset, mn, True) if al_truthy(mn) else mset), (map_put(defs, mn, True) if al_truthy(mn) else defs), vmap, tmap)
            elif al_equal(hn, "import"):
                dn = (string_downcase(str(head(tail(f)))) if symbolp(head(tail(f))) else None)
                uo = (xac_mac_unqual_imp_opts(tail(tail(f)), None) if al_truthy(dn) else None)
                defs1 = (defs if (uo is None) else (xac_mac_add_sym_list(tail(uo), defs) if (not (tail(uo) is None)) else (xac_mac_union_set(map_keys(dep_exps.get(dn)), defs) if (al_truthy(dn) and (dn in dep_exps)) else defs)))
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, defs1, vmap, tmap)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                nm = xac_macro_hdr_name(head(tail(f)))
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, (map_put(defs, nm, True) if al_truthy(nm) else defs), (map_put(vmap, nm, f) if (al_truthy(nm) and (xac_proper_list_len_loop(f, 0) >= 4)) else vmap), tmap)
            elif al_equal(hn, "type"):
                tn = xac_macro_hdr_name(head(tail(f)))
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, (map_put(defs, tn, True) if al_truthy(tn) else defs), vmap, (map_put(tmap, tn, f) if al_truthy(tn) else tmap))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                sn = xac_macro_hdr_name(head(tail(f)))
                d1 = (
                    map_put(map_put(map_put(defs, sn, True), ("make-" + sn), True), (sn + "-p"), True)
                    if al_truthy(sn)
                    else defs
                )
                d2 = (al_or(xac_macro_add_struct_fields(sn, tail(tail(f)), d1), lambda: d1) if al_truthy(sn) else d1)
                v1 = (
                    xac_mac_put_struct_vmap(sn, tail(tail(f)), f, map_put(map_put(vmap, ("make-" + sn), f), (sn + "-p"), f))
                    if al_truthy(sn)
                    else vmap
                )
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, d2, v1, (map_put(tmap, sn, f) if al_truthy(sn) else tmap))
            elif al_equal(hn, "data"):
                dn = xac_macro_hdr_name(head(tail(f)))
                d1 = (map_put(map_put(defs, dn, True), (dn + "-p"), True) if al_truthy(dn) else defs)
                pr = (xac_macro_add_data_vars_ex(tail(tail(f)), d1, {}) if al_truthy(dn) else None)
                d2 = (head(pr) if al_truthy(pr) else d1)
                v1 = (
                    xac_mac_put_data_vmap(tail(tail(f)), f, map_put(vmap, (dn + "-p"), f))
                    if al_truthy(dn)
                    else vmap
                )
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, d2, v1, (map_put(tmap, dn, f) if al_truthy(dn) else tmap))
            elif al_equal(hn, "trait"):
                tn = xac_macro_hdr_name(head(tail(f)))
                d1 = (map_put(defs, tn, True) if al_truthy(tn) else defs)
                d2 = (al_or(xac_macro_add_trait_methods(tail(tail(f)), d1), lambda: d1) if al_truthy(tn) else d1)
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, d2, vmap, tmap)
            else:
                return xac_mac_index_target(tail(body), dep_exps, macs, mset, defs, vmap, tmap)

# Collect symbols from `all-s` that appear in `vmap` (ADT constructors) or `tmap` (local types).
# local
def xac_mac_filter_local_refs(all_s: XacStrList, vmap: dict[str, Any], tmap: dict[str, Any], acc: XacStrList) -> XacStrList:
    if (all_s is None):
        return acc
    else:
        nm = head(all_s)
        if ((nm in tmap) or
            ((nm in vmap) and
                al_truthy((
                    lambda hf:
                        (pairp(hf) and (symbolp(head(hf)) and al_equal(string_downcase(str(head(hf))), "data")))
                )(vmap.get(nm))))):
            return xac_mac_filter_local_refs(tail(all_s), vmap, tmap, cons(nm, acc))
        else:
            return xac_mac_filter_local_refs(tail(all_s), vmap, tmap, acc)

# Test whether any symbol in `xs` is present in `sset`.
# local
def xac_mac_any_in_set_p(xs: XacStrList, sset: XacStrSet) -> bool:
    if (xs is None):
        return None
    elif (head(xs) in sset):
        return True
    else:
        return xac_mac_any_in_set_p(tail(xs), sset)

# Check whether any `defmacro` in `macs` is multi-wave (evaluates another module macro or mentions `defmacro`).
# local
def xac_mac_any_multi_wave_p(macs: list[Any], mset: XacStrSet) -> bool:
    if (macs is None):
        return None
    else:
        mf = head(macs)
        if (xac_proper_list_len_loop(mf, 0) < 4):
            return True
        else:
            ps = nth(2, mf)
            body = tail(tail(tail(mf)))
            mlex = xac_mac_bind_ps(ps, {})
            esyms = xac_mac_scan_eval_syms(xac_mac_push_lex(body, mlex, None), None)
            all_s = xac_mac_all_syms([body], None)
            if (al_truthy(xac_mac_any_in_set_p(esyms, mset)) or
                al_truthy(xac_str_list_contains_p(all_s, "defmacro"))):
                return True
            else:
                return xac_mac_any_multi_wave_p(tail(macs), mset)

# Extract all compile-time referenced symbols (evaluated body, param/return types & refinements) of a module helper form.
# When `multi-wave` is true, include all symbols in the helper body so quoted Wave-2 code cannot bypass conflict checks.
# local
def xac_mac_helper_syms(hf: Any, vmap: dict[str, Any], tmap: dict[str, Any], multi_wave: bool) -> XacStrList:
    hhd = string_downcase(str(head(hf)))
    if (al_equal(hhd, "struct") or
        al_equal(hhd, "defstruct") or
        al_equal(hhd, "data") or
        al_equal(hhd, "type")):
        return xac_mac_all_syms([tail(tail(hf))], None)
    elif ((al_equal(hhd, "def") or
            al_equal(hhd, "defun") or
            al_equal(hhd, "def-") or
            al_equal(hhd, "defun-local")) and
        (xac_proper_list_len_loop(hf, 0) >= 4)):
        ps = nth(2, hf)
        hlex = xac_mac_bind_ps(ps, {})
        pm = xac_mac_scan_param_meta(ps, hlex, None, None)
        rest0 = tail(tail(tail(hf)))
        has_ret = (
            (pairp(tail(rest0)) if al_truthy(xac_arrow_sym_p(head(rest0))) else None)
            if pairp(rest0)
            else None
        )
        out1 = (xac_mac_all_syms([head(tail(rest0))], tail(pm)) if al_truthy(has_ret) else tail(pm))
        stk1 = (
            cons(cons(head(tail(head(tail(rest0)))), map_put(hlex, "result", True)), head(pm))
            if (al_truthy(has_ret) and pairp(head(tail(rest0))) and pairp(tail(head(tail(rest0)))))
            else head(pm)
        )
        rest1 = (tail(tail(rest0)) if al_truthy(has_ret) else rest0)
        hbody = xac_skip_cap_spec(rest1)
        es = xac_mac_scan_eval_syms(xac_mac_push_lex(hbody, hlex, stk1), out1)
        all_b = xac_mac_all_syms([hbody], None)
        if al_truthy(multi_wave):
            return append(all_b, es)
        else:
            return xac_mac_filter_local_refs(all_b, vmap, tmap, es)
    else:
        return None

# Collect initial compile-time symbol roots from all `defmacro` bodies in `macs`.
# local
def xac_mac_macro_roots(macs: list[Any], vmap: dict[str, Any], tmap: dict[str, Any], multi_wave: bool, acc: XacStrList) -> XacStrList:
    if (macs is None):
        return acc
    else:
        mf = head(macs)
        if (xac_proper_list_len_loop(mf, 0) < 4):
            return xac_mac_macro_roots(tail(macs), vmap, tmap, multi_wave, xac_mac_all_syms([mf], acc))
        else:
            ps = nth(2, mf)
            body = tail(tail(tail(mf)))
            mlex = xac_mac_bind_ps(ps, {})
            esyms = xac_mac_scan_eval_syms(xac_mac_push_lex(body, mlex, None), None)
            all_s = xac_mac_all_syms([body], None)
            acc1 = (
                append(all_s, acc)
                if al_truthy(multi_wave)
                else xac_mac_filter_local_refs(all_s, vmap, tmap, append(esyms, acc))
            )
            return xac_mac_macro_roots(tail(macs), vmap, tmap, multi_wave, acc1)

# Follow reachable module-internal macro helpers and return true iff any genuinely free compile-time symbol hits
# `amb-all`; if a reachable helper calls another module macro (indirect multi-wave), restart conservatively.
# local
def xac_mac_reach_conflict_loop(todo: XacStrList, macs: list[Any], mset: XacStrSet, m_defs: XacStrSet, vmap: dict[str, Any], tmap: dict[str, Any], amb_all: XacStrSet, multi_wave: bool, seen: XacStrSet) -> bool:
    if (todo is None):
        return None
    else:
        nm = head(todo)
        rem = tail(todo)
        if ((string_find(nm, "/", 0) >= 0) or (nm in seen)):
            return xac_mac_reach_conflict_loop(rem, macs, mset, m_defs, vmap, tmap, amb_all, multi_wave, seen)
        elif ((not al_truthy(multi_wave)) and (nm in mset)):
            return xac_mac_reach_conflict_loop(xac_mac_macro_roots(macs, vmap, tmap, True, None), macs, mset, m_defs, vmap, tmap, amb_all, True, {})
        elif (not (nm in m_defs)):
            if (nm in amb_all):
                return True
            else:
                return xac_mac_reach_conflict_loop(rem, macs, mset, m_defs, vmap, tmap, amb_all, multi_wave, map_put(seen, nm, True))
        else:
            s1 = map_put(seen, nm, True)
            t1 = (
                append(xac_mac_helper_syms(vmap.get(nm), vmap, tmap, multi_wave), rem)
                if (nm in vmap)
                else rem
            )
            t2 = (append(xac_mac_helper_syms(tmap.get(nm), vmap, tmap, multi_wave), t1) if (nm in tmap) else t1)
            return xac_mac_reach_conflict_loop(t2, macs, mset, m_defs, vmap, tmap, amb_all, multi_wave, s1)

# Check whether any `(struct ...)`/`(defstruct ...)` field spec in `body` references an ambient type not defined locally.
# local
def xac_mac_struct_type_conflict_p(body: Any, local_typs: XacStrSet, amb_typs: XacStrSet) -> bool:
    if (not pairp(body)):
        return None
    else:
        f = head(body)
        if (pairp(f) and
            symbolp(head(f)) and
            al_truthy((
                lambda hn:
                    (al_equal(hn, "struct") or al_equal(hn, "defstruct"))
            )(string_downcase(str(head(f))))) and
            pairp(tail(f))):
            syms = xac_mac_all_syms([tail(tail(f))], None)
            if al_truthy(xac_mac_any_outside_p(syms, local_typs, amb_typs)):
                return True
            else:
                return xac_mac_struct_type_conflict_p(tail(body), local_typs, amb_typs)
        else:
            return xac_mac_struct_type_conflict_p(tail(body), local_typs, amb_typs)

# Return true iff any symbol in `syms` is in `target` and NOT in `local`.
# local
def xac_mac_any_outside_p(syms: XacStrList, local: XacStrSet, target: XacStrSet) -> bool:
    if (syms is None):
        return None
    else:
        s = head(syms)
        if ((s in target) and (not (s in local))):
            return True
        else:
            return xac_mac_any_outside_p(tail(syms), local, target)

# Check whether any `match`/`recv-match` pattern in `stk` mentions an ambient nullary ADT variant not defined in `m-defs`.
# local
def xac_mac_match_nullary_conflict_p(stk: list[Any], m_defs: XacStrSet, amb_nulls: XacStrSet) -> bool:
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (not pairp(x)):
            return xac_mac_match_nullary_conflict_p(rem, m_defs, amb_nulls)
        else:
            hd = head(x)
            if (symbolp(hd) and
                al_truthy((lambda hn: (al_equal(hn, "match") or al_equal(hn, "recv-match")))(string_downcase(str(hd))))):
                cls = (
                    (tail(tail(x)) if pairp(tail(x)) else None)
                    if al_equal(string_downcase(str(hd)), "match")
                    else tail(x)
                )
                if al_truthy(xac_mac_match_cls_nullary_p(cls, m_defs, amb_nulls)):
                    return True
                else:
                    return xac_mac_match_nullary_conflict_p(xac_mac_push_any(tail(x), rem), m_defs, amb_nulls)
            else:
                return xac_mac_match_nullary_conflict_p(cons(hd, cons(tail(x), rem)), m_defs, amb_nulls)

# Check clause heads of one `match`/`recv-match` against `amb-nulls` (ignoring local defs).
# local
def xac_mac_match_cls_nullary_p(cls: Any, m_defs: XacStrSet, amb_nulls: XacStrSet) -> bool:
    if (not pairp(cls)):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) and
            al_truthy(xac_mac_any_outside_p(xac_mac_all_syms([head(cl)], None), m_defs, amb_nulls))):
            return True
        else:
            return xac_mac_match_cls_nullary_p(tail(cls), m_defs, amb_nulls)

# Validate `(dep_1 ... dep_k target)`, check ambient type conflicts on deps, and collect `dep-exps`; returns `(cons target dep-exps)` or `nil`.
# local
def xac_mac_scan_input_mods(forms: Any, amb_typs: XacStrSet, dep_exps: dict[str, XacStrSet]) -> Any:
    if (not pairp(forms)):
        return None
    else:
        m = head(forms)
        rest = tail(forms)
        if ((not pairp(m)) or
            (not symbolp(head(m))) or
            (not al_equal(string_downcase(str(head(m))), "module")) or
            (not pairp(tail(m))) or
            (not symbolp(head(tail(m))))):
            return None
        else:
            body = tail(tail(m))
            dt = xac_mac_mod_def_set(body, {}, {})
            if ((al_len(amb_typs) > 0) and al_truthy(xac_mac_struct_type_conflict_p(body, tail(dt), amb_typs))):
                return None
            elif (rest is None):
                return cons(m, dep_exps)
            else:
                dname = string_downcase(str(head(tail(m))))
                exps = xac_mac_mod_exports(body, head(dt), {})
                return xac_mac_scan_input_mods(rest, amb_typs, map_put(dep_exps, dname, exps))

# Return true if `input` fails to parse or its compile-time macro scope, struct field types, or match patterns
# can observe any ambient top-level declaration in `amb = (vec amb-all amb-types amb-nullaries)`.
# local
def xac_macro_input_conflicts_p(input: str, amb: Any) -> bool:
    amb_all = al_at(amb, 0)
    amb_typs = al_at(amb, 1)
    amb_nulls = al_at(amb, 2)
    if al_num_eq(al_len(amb_all), 0):
        return None
    else:
        r = xac_parse_lisp(input)
        if (not al_truthy(head(r))):
            return True
        else:
            scanned = xac_mac_scan_input_mods(tail(r), amb_typs, {})
            if (scanned is None):
                return True
            else:
                target = head(scanned)
                dep_exps = tail(scanned)
                body = tail(tail(target))
                idx = xac_mac_index_target(body, dep_exps, None, {}, {}, {}, {})
                macs = al_at(idx, 0)
                mset = al_at(idx, 1)
                m_defs = al_at(idx, 2)
                vmap = al_at(idx, 3)
                tmap = al_at(idx, 4)
                return al_or(
                    (xac_mac_match_nullary_conflict_p(body, m_defs, amb_nulls) if (al_len(amb_nulls) > 0) else None),
                    lambda: (
                        lambda mw:
                            (
                                lambda roots:
                                    xac_mac_reach_conflict_loop(roots, macs, mset, m_defs, vmap, tmap, amb_all, mw, {})
                            )(xac_mac_macro_roots(macs, vmap, tmap, mw, None))
                    )(xac_mac_any_multi_wave_p(macs, mset))
                )

# Order a target's clean dependency closure by its own imports, independent of the caller's DFS order.
# Pending names visit dependencies; pending source pairs finish visits. Ambient-bypassed deps return `'conflict`.
# local
def xac_macro_deps_loop(pending: list[Any], clean_deps: dict[str, Any], conflict_deps: XacStrSet, seen: XacStrSet, acc: list[XacStrPair]) -> XacTagged[Any]:
    if (pending is None):
        return cons(sym("ok"), reverse(acc))
    else:
        item = head(pending)
        rest = tail(pending)
        if pairp(item):
            return xac_macro_deps_loop(rest, clean_deps, conflict_deps, seen, cons(item, acc))
        elif (item in seen):
            return xac_macro_deps_loop(rest, clean_deps, conflict_deps, seen, acc)
        elif (item in conflict_deps):
            return cons(sym("conflict"), None)
        elif (item in clean_deps):
            dep = clean_deps.get(item)
            return xac_macro_deps_loop(append(al_at(dep, 1), cons(al_at(dep, 0), rest)), clean_deps, conflict_deps, map_put(seen, item, True), acc)
        else:
            return cons(sym("miss"), None)

# Build the exact compiler input, return `'conflict` if a dependency was bypassed for caller shadowing, or `nil` if uncached.
# local
def xac_macro_module_input(part: Any, clean_deps: dict[str, Any], conflict_deps: XacStrSet) -> Any:
    if al_truthy(al_at(part, 3)):
        imports = al_at(part, 2)
        pair = al_at(part, 0)
        if (imports is None):
            return tail(pair)
        else:
            deps = xac_macro_deps_loop(imports, clean_deps, conflict_deps, {}, None)
            if al_eq(head(deps), sym("ok")):
                return xac_concat_pair_contents_loop(append(tail(deps), [pair]), None)
            elif al_eq(head(deps), sym("conflict")):
                return sym("conflict")
            else:
                return None
    else:
        return None

# Only a single macro-free module with the target name can replace one source pair in the bundle.
# local
def xac_macro_module_output_p(out: str, name: str) -> bool:
    return (
        (
            lambda r:
                (
                    lambda forms:
                        (
                            lambda form:
                                (
                                    (
                                        pairp(form) and
                                        (
                                            al_bool((tail(forms) is None)) and
                                            (
                                                al_eq(head(form), sym("module")) and
                                                (
                                                    pairp(tail(form)) and
                                                    (
                                                        symbolp(head(tail(form))) and
                                                        (al_equal(str(head(tail(form))), name) and al_bool((xac_proper_list_len_loop(form, 0) >= 2)))
                                                    )
                                                )
                                            )
                                        )
                                    )
                                    if al_truthy(head(r))
                                    else None
                                )
                        )((head(forms) if pairp(forms) else None))
                )(tail(r))
        )(xac_parse_lisp(out))
        if (not al_truthy(xac_may_have_defmacro_p(out)))
        else None
    )

# Cache only the expanded target. Keep its raw text when the closure is incomplete or expansion is rejected.
# local
# !caps: (!fs !exec !try)
def xac_macro_module(runner: Any, ctx: Any, src: str, input: Any, name: str) -> str:
    entry = (xac_macro_entry(ctx, "mod", xac_macro_key(ctx, "mod", input)) if al_truthy(input) else None)
    hit = (xac_macro_read(entry) if al_truthy(entry) else None)
    if stringp(hit):
        return hit
    else:
        skip = xac_macro_entry(ctx, "skip", xac_macro_key(ctx, "skip", (input if al_truthy(input) else src)))
        if al_equal(xac_macro_read(skip), "skip"):
            return src
        elif (input is None):
            xac_macro_publish(ctx, skip, "skip")
            return src
        else:
            r = xac_macro_run_snapshot(runner, "xa-expand-module-private-macros-source", input)
            rc = nth(0, r)
            out = nth(1, r)
            if (al_num_eq(rc, 0) and al_truthy(xac_macro_module_output_p(out, name))):
                xac_macro_publish(ctx, entry, out)
                return out
            else:
                msg = (out + nth(2, r))
                if (al_num_eq(rc, 0) or
                    (string_find(msg, "NOT_PRIVATE_MODULE:", 0) >= 0) or
                    (string_find(msg, "Unknown exported function", 0) >= 0)):
                    xac_macro_publish(ctx, skip, "skip")
                return src

# Preserve bundle order and index preceding macro-free modules, bypassing Tier 1 without publishing `skip_` when
# caller top-level names overlap free compile-time references of the target's macros or its type/pattern scopes.
# local
# !caps: (!fs !exec !try)
def xac_macro_modules_loop(runner: Any, ctx: Any, parts: list[Any], amb: Any, clean_deps: dict[str, Any], conflict_deps: XacStrSet, acc: list[XacStrPair]) -> list[XacStrPair]:
    part = head(parts)
    item = al_at(part, 0)
    if (tail(parts) is None):
        return reverse(cons(item, acc))
    else:
        src = tail(item)
        has_mac = xac_may_have_defmacro_p(src)
        input = (xac_macro_module_input(part, clean_deps, conflict_deps) if al_truthy(has_mac) else None)
        conflict = (
            (
                True
                if al_eq(input, sym("conflict"))
                else (xac_macro_input_conflicts_p(input, amb) if stringp(input) else None)
            )
            if al_truthy(has_mac)
            else None
        )
        next = (item if (not al_truthy(has_mac)) else (item if al_truthy(conflict) else cons(head(item), xac_macro_module(runner, ctx, src, input, al_at(part, 1)))))
        cdeps = (
            map_put(conflict_deps, al_at(part, 1), True)
            if (al_truthy(conflict) and stringp(al_at(part, 1)))
            else conflict_deps
        )
        clean = (
            map_put(clean_deps, al_at(part, 1), [next, al_at(part, 2)])
            if (al_truthy(al_at(part, 3)) and (xac_may_have_defmacro_p(tail(next)) is None))
            else clean_deps
        )
        return xac_macro_modules_loop(runner, ctx, tail(parts), amb, clean, cdeps, cons(next, acc))

# Materialize imports and carry one cache context through both expansion tiers.
# local
# !caps: (!fs !exec !try)
def xac_prepare_bundled_file_ex(opts: XacOpts, entry_path: str, lib_ok: bool, self_dir: str, runner: Any) -> XacTagged[Any]:
    dres = xac_resolve_entry_deps_info(opts, entry_path, lib_ok)
    if al_eq(head(dres), sym("err")):
        return dres
    elif al_eq(head(dres), sym("direct")):
        return cons(sym("direct"), entry_path)
    else:
        resolved = tail(dres)
        pairs = xac_dep_source_pairs(resolved, None)
        mac_runner = (
            (
                runner
                if al_truthy(runner)
                else (
                    lambda r:
                        (cons(None, tail(r)) if al_truthy(head(r)) else None)
                )(xac_resolve_compiler(opts, self_dir))
            )
            if (al_truthy(xac_macro_cache_enabled_p(opts)) and al_truthy(xac_macro_pairs_p(pairs)))
            else None
        )
        ctx = (xac_macro_context(opts, tail(mac_runner)) if al_truthy(mac_runner) else None)
        amb = (xac_macro_ambient_scope(resolved, {}, {}, {}) if al_truthy(ctx) else None)
        parts = (
            xac_macro_modules_loop(mac_runner, ctx, resolved, amb, {}, {}, None)
            if al_truthy(amb)
            else pairs
        )
        src = xac_concat_pair_contents_loop(parts, None)
        return xac_let_ok_with(e(cons(sym("err"), e)), stage(xac_stage_source(src))(), cons(sym("bundled"), cons([stage, ctx, mac_runner], tail(stage))))

# Return a self-contained entry directly or snapshot resolved imports for source tooling.
# !caps: (!fs !exec !try)
def xac_prepare_bundled_file(opts: XacOpts, entry_path: str, self_dir: str) -> XacTagged[Any]:
    return xac_prepare_bundled_file_ex(opts, entry_path, None, self_dir, None)

# Release only the staging snapshot, not the cache context or any of its entries.
# !caps: (!fs !exec !try)
def xac_cleanup_bundle(bpair: Any) -> Any:
    if al_truthy(bpair):
        return xac_cleanup_source_stage(al_at(head(bpair), 0))
    else:
        return None

# Return the length of a proper list, or -1 if the list is dotted/improper.
def xac_proper_list_len_loop(xs: Any, acc: int) -> int:
    if (xs is None):
        return acc
    elif pairp(xs):
        return xac_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Test whether an AST node is a symbol beginning with '!' (capability annotation).
def xac_bang_sym_p(x: Any) -> bool:
    return (
        (lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Lowercase a symbol name and strip a leading '!' if present.
def xac_unbang_str(sym_2: str) -> str:
    s = string_downcase(str(sym_2))
    if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
        return al_sub(s, 1, al_len(s))
    else:
        return s

# Test whether an AST node is the return-type arrow symbol '->'.
def xac_arrow_sym_p(x: Any) -> bool:
    return (symbolp(x) and al_equal(string_downcase(str(x)), "->"))

# Check whether a lowercased capability name (including 'dyn') is recognized in function signatures.
def xac_valid_cap_name_p(low: str) -> bool:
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

# Check whether an AST node is a valid '!cap' capability symbol.
def xac_valid_cap_sym_p(x: Any) -> bool:
    return (xac_valid_cap_name_p(xac_unbang_str(x)) if al_truthy(xac_bang_sym_p(x)) else None)

# Check whether an AST node is a non-empty proper list of valid '!cap' capability symbols.
def xac_valid_cap_list_p(xs: Any) -> bool:
    if ((xs is None) or (not pairp(xs))):
        return None
    elif (tail(xs) is None):
        return xac_valid_cap_sym_p(head(xs))
    else:
        return (xac_valid_cap_list_p(tail(xs)) if al_truthy(xac_valid_cap_sym_p(head(xs))) else None)

# Test whether an AST node is a valid capability annotation (single '!cap' or list of them).
def xac_cap_form_p(x: Any) -> bool:
    return al_or(xac_valid_cap_sym_p(x), lambda: xac_valid_cap_list_p(x))

# Skip an optional leading capability annotation before a function's contract/body forms.
def xac_skip_cap_spec(forms: Any) -> Any:
    if (pairp(forms) and al_truthy(xac_cap_form_p(head(forms))) and pairp(tail(forms))):
        return tail(forms)
    else:
        return forms

# Check whether a symbol names a built-in primitive or container type in contract/refinement scanning.
def xac_known_prim_type_p(sym_2: Any) -> bool:
    if (not symbolp(sym_2)):
        return None
    else:
        s = xac_unbang_str(sym_2)
        return (
            al_equal(s, "i64") or
            (
                al_equal(s, "int") or
                (
                    al_equal(s, "integer") or
                    (
                        al_equal(s, "fixnum") or
                        (
                            al_equal(s, "num") or
                            (
                                al_equal(s, "number") or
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
                                                                                                                            (
                                                                                                                                al_equal(s, "fn") or
                                                                                                                                (
                                                                                                                                    al_equal(s, "function") or
                                                                                                                                    (al_equal(s, "values") or (al_equal(s, "struct") or al_equal(s, "future")))
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Count the number of type parameters declared on a struct or ADT header form.
def xac_tparam_cnt(hdr: Any) -> int:
    if symbolp(hdr):
        return 0
    elif (pairp(hdr) and symbolp(head(hdr)) and pairp(tail(hdr))):
        n = xac_proper_list_len_loop(tail(hdr), 0)
        if (n > 0):
            return n
        else:
            return 0
    else:
        return 0

# Extract the lowercased type name from a struct/data header symbol or parameterized list.
def xac_type_hdr_name(hdr: Any) -> Any:
    if symbolp(hdr):
        return string_downcase(str(hdr))
    elif (pairp(hdr) and symbolp(head(hdr))):
        return string_downcase(str(head(hdr)))
    else:
        return None

# Find the index of the final '/' byte in a string, scanning forward.
def xac_last_slash_idx(s: str, i: int, last: int) -> int:
    if (i >= al_len(s)):
        return last
    else:
        return xac_last_slash_idx(s, al_wrap((i + 1)), (i if al_num_eq(al_at(s, i), 47) else last))

# Parse optional :as alias and :only symbol-list clauses from an (import ...) form.
def xac_parse_imp_alias_only(opts: Any, alias: Any, onlys: list[Any], has_only: bool) -> list[Any]:
    if (opts is None):
        return [alias, onlys, has_only]
    elif (not pairp(opts)):
        return [alias, onlys, has_only]
    else:
        kw = head(opts)
        if (symbolp(kw) and pairp(tail(opts))):
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                al = (string_downcase(str(head(tail(opts)))) if symbolp(head(tail(opts))) else alias)
                return xac_parse_imp_alias_only(tail(tail(opts)), al, onlys, has_only)
            elif al_equal(ks, ":only"):
                ol = (head(tail(opts)) if (xac_proper_list_len_loop(head(tail(opts)), 0) >= 0) else onlys)
                return xac_parse_imp_alias_only(tail(tail(opts)), alias, ol, True)
            else:
                return [alias, onlys, has_only]
        else:
            return [alias, onlys, has_only]

# Bind imported module type arities into the active type map under qualified and/or unqualified names.
def xac_bind_imported_tkeys(keys: XacStrList, tm: str, pfx: Any, unqual: bool, tmap: XacStrIntMap) -> XacStrIntMap:
    if (keys is None):
        return tmap
    else:
        k = head(keys)
        ar = tmap.get((tm + "/" + k))
        if (ar is None):
            return xac_bind_imported_tkeys(tail(keys), tm, pfx, unqual, tmap)
        else:
            t1 = (map_put(tmap, (pfx + "/" + k), ar) if (not (pfx is None)) else tmap)
            t2 = (map_put(t1, k, ar) if al_truthy(unqual) else t1)
            return xac_bind_imported_tkeys(tail(keys), tm, pfx, unqual, t2)

# Collect lowercased string names from a list of symbol AST nodes.
def xac_sym_names_loop(xs: list[Any], acc: XacStrList) -> XacStrList:
    if (xs is None):
        return reverse(acc)
    elif symbolp(head(xs)):
        return xac_sym_names_loop(tail(xs), cons(string_downcase(str(head(xs))), acc))
    else:
        return xac_sym_names_loop(tail(xs), acc)

# Apply an (import ...) form's exported type declarations into the current scope's type map.
def xac_apply_imp_types(f: tuple[Any, Any], cur_mod: Any, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> XacStrIntMap:
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return tmap
    else:
        tm = string_downcase(str(head(tail(f))))
        parsed = xac_parse_imp_alias_only(tail(tail(f)), None, None, None)
        al = al_at(parsed, 0)
        onlys = al_at(parsed, 1)
        hason = al_at(parsed, 2)
        allkeys = (lambda mt: (None if (mt is None) else map_keys(mt)))(mtyps.get(tm))
        keys = (xac_sym_names_loop(onlys, None) if al_truthy(hason) else allkeys)
        pfx = (tm if (al is None) else al)
        t1 = xac_bind_imported_tkeys(allkeys, tm, pfx, None, tmap)
        if (al is None):
            return xac_bind_imported_tkeys(keys, tm, None, True, t1)
        else:
            return t1

# Collect struct/data/type-alias arities and imported type bindings across top-level and module forms.
def xac_collect_tdecls_loop(forms: list[Any], cur_mod: Any, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> XacStrIntMap:
    if (forms is None):
        return tmap
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xac_collect_tdecls_loop(rem, cur_mod, tmap, mexps, mtyps)
        else:
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "module") and pairp(tail(f)) and symbolp(head(tail(f)))):
                mname = string_downcase(str(head(tail(f))))
                in_tmap = xac_collect_tdecls_loop(tail(tail(f)), mname, tmap, mexps, mtyps)
                return xac_collect_tdecls_loop(rem, cur_mod, in_tmap, mexps, mtyps)
            elif ((al_equal(hn, "struct") or
                    al_equal(hn, "defstruct") or
                    al_equal(hn, "data") or
                    al_equal(hn, "type")) and
                pairp(tail(f))):
                nm = xac_type_hdr_name(head(tail(f)))
                if (nm is None):
                    return xac_collect_tdecls_loop(rem, cur_mod, tmap, mexps, mtyps)
                else:
                    ar = xac_tparam_cnt(head(tail(f)))
                    t1 = (map_put(tmap, nm, ar) if (cur_mod is None) else map_put(tmap, (cur_mod + "/" + nm), ar))
                    mt1 = (
                        mtyps
                        if (cur_mod is None)
                        else map_put(mtyps, cur_mod, map_put(al_map_get_or(mtyps, cur_mod, {}), nm, True))
                    )
                    return xac_collect_tdecls_loop(rem, cur_mod, t1, mexps, mt1)
            elif al_equal(hn, "import"):
                return xac_collect_tdecls_loop(rem, cur_mod, xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps), mexps, mtyps)
            else:
                return xac_collect_tdecls_loop(rem, cur_mod, tmap, mexps, mtyps)

# Apply top-level (import ...) type bindings to build the effective type map for a scope.
def xac_resolve_imp_tmap_loop(forms: list[Any], cur_mod: Any, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> XacStrIntMap:
    if (forms is None):
        return tmap
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xac_resolve_imp_tmap_loop(rem, cur_mod, tmap, mexps, mtyps)
        else:
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "module") and pairp(tail(f)) and symbolp(head(tail(f)))):
                mname = string_downcase(str(head(tail(f))))
                mt = mtyps.get(mname)
                mod_t = (tmap if (mt is None) else xac_bind_imported_tkeys(map_keys(mt), mname, None, True, tmap))
                _sub = xac_resolve_imp_tmap_loop(tail(tail(f)), mname, mod_t, mexps, mtyps)
                return xac_resolve_imp_tmap_loop(rem, cur_mod, tmap, mexps, mtyps)
            elif al_equal(hn, "import"):
                return xac_resolve_imp_tmap_loop(rem, cur_mod, xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps), mexps, mtyps)
            else:
                return xac_resolve_imp_tmap_loop(rem, cur_mod, tmap, mexps, mtyps)

# Check whether every element of a list is a well-formed Alien type expression under tmap.
def xac_type_expr_list_p(xs: Any, tmap: XacStrIntMap) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xac_type_expr_p(head(xs), tmap))):
        return xac_type_expr_list_p(tail(xs), tmap)
    else:
        return None

# Check closed-union members, where the nullable `nil` member is legal beside ordinary type expressions.
def xac_union_member_list_p(xs: Any, tmap: XacStrIntMap) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and ((head(xs) is None) or al_truthy(xac_type_expr_p(head(xs), tmap)))):
        return xac_union_member_list_p(tail(xs), tmap)
    else:
        return None

# Recognize a well-formed closed union so `(list (or i64 str))` is read as a type, never as a refinement predicate.
def xac_or_type_expr_p(p0: Any, tmap: XacStrIntMap) -> bool:
    return (
        (
            (
                (xac_type_expr_p(p0, tmap) if al_equal(string_downcase(str(head(p0))), "or") else None)
                if (not (head(p0) is None))
                else None
            )
            if symbolp(head(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Check whether an AST node is a syntactically valid `!cap` or `!e` effect symbol inside a 3-arg `fn` type.
def xac_fn_eff_sym_p(x: Any, allow_pure: bool) -> bool:
    if (not symbolp(x)):
        return None
    else:
        raw = str(x)
        return (
            (
                (
                    (
                        lambda low:
                            (
                                (
                                    True
                                    if al_equal(low, "pure")
                                    else al_or(
                                        xac_valid_cap_name_p(low),
                                        lambda: al_bool((not (al_equal(low, "vec") or
                                            al_equal(low, "map") or
                                            al_equal(low, "i64-vec") or
                                            al_equal(low, "f64-vec") or
                                            al_equal(low, "f32-vec") or
                                            al_equal(low, "i32-vec") or
                                            al_equal(low, "u8-vec"))))
                                    )
                                )
                                if al_truthy((allow_pure if al_truthy(allow_pure) else al_bool((not al_equal(low, "pure")))))
                                else None
                            )
                    )(string_downcase(al_sub(raw, 1, al_len(raw))))
                    if (bytes_find_byte(raw, 0, 47) < 0)
                    else None
                )
                if al_num_eq(al_at(raw, 0), 33)
                else None
            )
            if (al_len(raw) > 1)
            else None
        )

# Check whether a non-empty proper list contains only valid `!cap`/`!e` effect symbols (excluding `!pure`).
def xac_fn_eff_list_p(xs: Any) -> bool:
    if ((xs is None) or (not pairp(xs))):
        return None
    elif (tail(xs) is None):
        return xac_fn_eff_sym_p(head(xs), None)
    else:
        return (xac_fn_eff_list_p(tail(xs)) if al_truthy(xac_fn_eff_sym_p(head(xs), None)) else None)

# Check whether the 3rd argument of `(fn (A ...) R eff)` is a valid effect annotation (`()`, `!pure`, `!cap`/`!e`, or list).
def xac_fn_eff_syntax_p(eff: Any) -> bool:
    if (eff is None):
        return True
    elif symbolp(eff):
        return xac_fn_eff_sym_p(eff, True)
    elif pairp(eff):
        return xac_fn_eff_list_p(eff)
    else:
        return None

# Largest element count a length-indexed vector type may declare, matching the compiler's static bound.
def xac_vec_len_max() -> int:
    return 1048576

# Check whether an AST node is a usable length index of `(vec T N)` / `(f64-vec N)`: an integer in `0..1048576`.
def xac_vec_len_ok_p(x: Any) -> bool:
    return (
        numberp(x) and
        (al_bool((not f64p(x))) and (al_bool((x >= 0)) and al_bool((x <= xac_vec_len_max()))))
    )

# Recognize the five unboxed typed-array heads that accept a length index, e.g. `(f64-vec 4)`.
def xac_typed_vec_head_p(s: str) -> bool:
    return (
        al_equal(s, "f64-vec") or
        (
            al_equal(s, "i64-vec") or
            (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or al_equal(s, "u8-vec")))
        )
    )

# Check whether every argument of a user-declared parameterized type parses, allowing effect arguments
# (`(Router !io)`, `(Router !pure)`, `(Router !e)`, `(Handler ())`, `(Handler (!io !fs))`) where bound.
def xac_targ_list_p(xs: Any, tmap: XacStrIntMap) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and
        (al_truthy(xac_fn_eff_syntax_p(head(xs))) or al_truthy(xac_type_expr_p(head(xs), tmap)))):
        return xac_targ_list_p(tail(xs), tmap)
    else:
        return None

# Validate whether an AST form is a recognized primitive, compound, or declared user type expression.
def xac_type_expr_p(expr: Any, tmap: XacStrIntMap) -> bool:
    if symbolp(expr):
        ls = string_downcase(str(expr))
        return al_or(xac_known_prim_type_p(expr), lambda: al_bool(al_num_eq(al_map_get_or(tmap, ls, -1), 0)))
    elif (pairp(expr) and
        (xac_proper_list_len_loop(expr, 0) >= 0) and
        symbolp(head(expr)) and
        (not (head(expr) is None)) and
        (not al_eq(head(expr), True))):
        hd = head(expr)
        args = tail(expr)
        hs = string_downcase(str(hd))
        s = xac_unbang_str(hd)
        n = xac_proper_list_len_loop(args, 0)
        if al_equal(s, "vec"):
            return (
                xac_type_expr_p(head(args), tmap)
                if al_truthy((True if al_num_eq(n, 1) else (xac_vec_len_ok_p(head(tail(args))) if al_num_eq(n, 2) else None)))
                else None
            )
        elif al_truthy(xac_typed_vec_head_p(s)):
            return (xac_vec_len_ok_p(head(args)) if al_num_eq(n, 1) else None)
        elif (al_equal(hs, "list") or al_equal(hs, "pvec") or al_equal(hs, "?") or al_equal(hs, "future")):
            return (xac_type_expr_p(head(args), tmap) if al_num_eq(n, 1) else None)
        elif (al_equal(hs, "pair") or al_equal(s, "map")):
            return (xac_type_expr_list_p(args, tmap) if al_num_eq(n, 2) else None)
        elif al_equal(hs, "pid"):
            return (xac_type_expr_p(head(args), tmap) if al_num_eq(n, 1) else None)
        elif al_equal(hs, "or"):
            return (xac_union_member_list_p(args, tmap) if (n >= 2) else None)
        elif al_equal(hs, "values"):
            return xac_type_expr_list_p(args, tmap)
        elif al_equal(hs, "tuple"):
            return (xac_type_expr_list_p(args, tmap) if (n >= 1) else None)
        elif al_equal(hs, "struct"):
            return (xac_type_expr_p(head(args), tmap) if al_num_eq(n, 1) else None)
        elif (al_equal(hs, "fn") or al_equal(hs, "function")):
            return (
                (
                    (
                        xac_type_expr_p(head(tail(args)), tmap)
                        if al_truthy(xac_type_expr_list_p(head(args), tmap))
                        else None
                    )
                    if (xac_proper_list_len_loop(head(args), 0) >= 0)
                    else None
                )
                if al_truthy((True if al_num_eq(n, 2) else (xac_fn_eff_syntax_p(nth(2, args)) if al_num_eq(n, 3) else None)))
                else None
            )
        else:
            nt = al_map_get_or(tmap, hs, 0)
            return ((xac_targ_list_p(args, tmap) if al_num_eq(n, nt) else None) if (nt > 0) else None)
    else:
        return None

# Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: true when an unquoted `result`
# symbol occurs anywhere in a form, call heads included (skips quote and __xa_vec_lit subforms).
def xac_ret_mentions_result_loop(stk: list[Any]) -> bool:
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_equal(string_downcase(str(e)), "result"):
                return True
            else:
                return xac_ret_mentions_result_loop(rem)
        elif pairp(e):
            hd = head(e)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xac_ret_mentions_result_loop(rem)
            else:
                return xac_ret_mentions_result_loop(cons(head(e), cons(tail(e), rem)))
        else:
            return xac_ret_mentions_result_loop(rem)

# Mirror of the compiler's xa-ret-pred-head-p: does a return spec's second item start with a refinement predicate?
def xac_ret_pred_head_p(p0: Any) -> bool:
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
                                                                                                                (
                                                                                                                    al_equal(s, "numberp") or
                                                                                                                    (al_equal(s, "stringp") or (al_equal(s, "symbolp") or al_equal(s, "futurep")))
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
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

# Mirror the compiler's return splitter (xa-split-ret-refinement-tp): is a 2-element return spec `(T0 P0)` a
# refinement (runtime ensures P0)? Keeps the anti-skip contract count >= the contracts the compiler emits.
def xac_ret_has_refinement_p(rawret: Any, tmap: XacStrIntMap, res_is_tp: bool) -> bool:
    if (pairp(rawret) and al_num_eq(xac_proper_list_len_loop(rawret, 0), 2)):
        t0 = head(rawret)
        p0 = head(tail(rawret))
        ment = (xac_ret_mentions_result_loop([p0]) if (not al_truthy(res_is_tp)) else None)
        if (not pairp(p0)):
            return None
        elif (not symbolp(t0)):
            return True
        else:
            ts = string_downcase(str(t0))
            ar = al_map_get_or(tmap, ts, -1)
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "struct") or
                al_equal(ts, "?") or
                al_equal(ts, "tuple")):
                return None
            elif (al_equal(ts, "or") or al_equal(ts, "pid")):
                return al_bool((not al_truthy(xac_type_expr_p(rawret, tmap))))
            elif (ar > 0):
                return ment
            elif (al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "future")):
                return (
                    ment
                    if al_truthy(ment)
                    else (
                        al_bool((not al_truthy(xac_or_type_expr_p(p0, tmap))))
                        if al_truthy(xac_ret_pred_head_p(p0))
                        else None
                    )
                )
            else:
                return True
    else:
        return None

# Return true when a function header's type-parameter list declares a parameter named `result` (case-insensitive).
def xac_hdr_result_tparam_p(hdr: Any) -> bool:
    return (xac_sym_list_has_result_p(tail(hdr)) if pairp(hdr) else None)

# Scan a (possibly improper) list for a symbol spelled `result` in any letter case, looking inside Wave-T9C
# `(a Trait ...)` constraint entries so a constrained type parameter named `result` is still seen.
def xac_sym_list_has_result_p(xs: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif (symbolp(head(xs)) and al_equal(string_downcase(str(head(xs))), "result")):
        return True
    elif (pairp(head(xs)) and
        symbolp(head(head(xs))) and
        al_equal(string_downcase(str(head(head(xs)))), "result")):
        return True
    else:
        return xac_sym_list_has_result_p(tail(xs))

# Accept a plain `name` or polymorphic `(name tp ...)` function header (the compiler emits contracts for both).
def xac_def_header_p(hdr: Any) -> bool:
    return (symbolp(hdr) or (pairp(hdr) and symbolp(head(hdr))))

# Scan leading requires/ensures/decreases contract clauses to check if any non-empty ensures clause is present.
def xac_split_contracts_has_ens_p(forms: Any, has_ens: bool) -> bool:
    if (pairp(forms) and pairp(tail(forms)) and pairp(head(forms)) and symbolp(head(head(forms)))):
        hd = string_downcase(str(head(head(forms))))
        if al_equal(hd, "ensures"):
            return xac_split_contracts_has_ens_p(tail(forms), (has_ens if al_truthy(has_ens) else pairp(tail(head(forms)))))
        elif (al_equal(hd, "requires") or al_equal(hd, "decreases")):
            return xac_split_contracts_has_ens_p(tail(forms), has_ens)
        else:
            return has_ens
    else:
        return has_ens

# Determine whether a top-level function definition (plain or polymorphic header) declares a return refinement or ensures postcondition.
def xac_defun_has_ensures_with(f: Any, tmap: XacStrIntMap) -> bool:
    if (pairp(f) and
        (al_eq(head(f), sym("defun")) or
            al_eq(head(f), sym("defun-local")) or
            al_eq(head(f), sym("def")) or
            al_eq(head(f), sym("def-"))) and
        (xac_proper_list_len_loop(f, 0) >= 4) and
        al_truthy(xac_def_header_p(head(tail(f))))):
        after = tail(tail(tail(f)))
        res_tp = xac_hdr_result_tparam_p(head(tail(f)))
        if (pairp(after) and al_truthy(xac_arrow_sym_p(head(after)))):
            if (xac_proper_list_len_loop(after, 0) >= 3):
                rawret = head(tail(after))
                if al_truthy(xac_ret_has_refinement_p(rawret, tmap, res_tp)):
                    return True
                else:
                    return xac_split_contracts_has_ens_p(xac_skip_cap_spec(tail(tail(after))), None)
            else:
                return None
        else:
            return xac_split_contracts_has_ens_p(xac_skip_cap_spec(after), None)
    else:
        return None

# Check whether a function definition declares an ensures contract using no extra user type map.
def xac_defun_has_ensures_p(f: Any) -> bool:
    return xac_defun_has_ensures_with(f, {})

# Test whether a top-level form is a Wave-T9C `(impl (Trait Type) (def m ...) ...)` declaration whose method
# clauses hold ordinary def bodies the contract and spec scanners must still see.
def xac_is_impl_form_p(f: Any) -> bool:
    return (
        pairp(f) and
        (
            symbolp(head(f)) and
            (al_equal(string_downcase(str(head(f))), "impl") and (pairp(tail(f)) and pairp(head(tail(f)))))
        )
    )

# Test whether an impl declaration is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
# whose first form is a constraint list (its head is itself a pair) rather than the `(Trait Type)` header.
def xac_impl_constrained_p(f: Any) -> bool:
    return (pairp(head(head(tail(f)))) if al_truthy(xac_is_impl_form_p(f)) else None)

# Method clauses of an impl declaration (its def forms), skipping a Wave-T11 leading constraint list, or nil
# for any other form.
def xac_impl_clauses(f: Any) -> Any:
    if (not al_truthy(xac_is_impl_form_p(f))):
        return None
    elif al_truthy(xac_impl_constrained_p(f)):
        if pairp(tail(tail(f))):
            return tail(tail(tail(f)))
        else:
            return None
    else:
        return tail(tail(f))

# Test whether a form introduces a trait default method: the `def` and `defun` heads a `(trait ...)` body may
# use. The private `def-` and `defun-local` heads are not among them (`xa-tr-trait-def-head-p` in
# `src/xa_comp_traits.aln` is the compiler's own answer), so a trait entry written with one is never scanned
# here as a default method the compiler then rejects.
def xac_def_clause_p(m: Any) -> bool:
    return (
        (
            (lambda h: (al_equal(h, "def") or al_equal(h, "defun")))(string_downcase(str(head(m))))
            if symbolp(head(m))
            else None
        )
        if pairp(m)
        else None
    )

# Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification.
def xac_super_kw_p(x: Any) -> bool:
    return (symbolp(x) and (al_bool((not (x is None))) and al_equal(string_downcase(str(x)), ":super")))

# Test whether a top-level form is a `(trait (Ord a) ...)` declaration, whose Wave-T11 body may carry default
# `(def ...)` methods the contract and spec scanners must still see.
def xac_is_trait_form_p(f: Any) -> bool:
    return (
        pairp(f) and
        (symbolp(head(f)) and (al_equal(string_downcase(str(head(f))), "trait") and pairp(tail(f))))
    )

# Collect the default `(def ...)` methods of a trait body, skipping bare method signatures and every
# `:super <spec>` pair.
def xac_trait_defs_loop(ms: Any, acc: Any) -> Any:
    if (not pairp(ms)):
        return reverse(acc)
    elif al_truthy(xac_super_kw_p(head(ms))):
        return xac_trait_defs_loop((tail(tail(ms)) if pairp(tail(ms)) else None), acc)
    elif al_truthy(xac_def_clause_p(head(ms))):
        return xac_trait_defs_loop(tail(ms), cons(head(ms), acc))
    else:
        return xac_trait_defs_loop(tail(ms), acc)

# Default method clauses of a trait declaration, or nil for any other form.
def xac_trait_clauses(f: Any) -> Any:
    if al_truthy(xac_is_trait_form_p(f)):
        return xac_trait_defs_loop(tail(tail(f)), None)
    else:
        return None

# Count functions with ensures/refinement contracts across top-level and module forms to guard against silent proof skipping.
def xac_count_contracts_loop(forms: list[Any], acc: int, cur_mod: Any, base_tmap: XacStrIntMap, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> int:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            pairp(tail(f)) and
            symbolp(head(tail(f))) and
            pairp(tail(tail(f)))):
            mname = string_downcase(str(head(tail(f))))
            mt = mtyps.get(mname)
            mod_t = (
                base_tmap
                if (mt is None)
                else xac_bind_imported_tkeys(map_keys(mt), mname, None, True, base_tmap)
            )
            sub_cnt = xac_count_contracts_loop(tail(tail(f)), 0, mname, mod_t, mod_t, mexps, mtyps)
            return xac_count_contracts_loop(rem, (acc + sub_cnt), cur_mod, base_tmap, tmap, mexps, mtyps)
        elif (pairp(f) and al_eq(head(f), sym("import"))):
            nt = xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps)
            return xac_count_contracts_loop(rem, acc, cur_mod, base_tmap, nt, mexps, mtyps)
        elif al_truthy(xac_is_impl_form_p(f)):
            sub_cnt = xac_count_contracts_loop(xac_impl_clauses(f), 0, cur_mod, base_tmap, tmap, mexps, mtyps)
            return xac_count_contracts_loop(rem, (acc + sub_cnt), cur_mod, base_tmap, tmap, mexps, mtyps)
        elif al_truthy(xac_is_trait_form_p(f)):
            sub_cnt = xac_count_contracts_loop(xac_trait_clauses(f), 0, cur_mod, base_tmap, tmap, mexps, mtyps)
            return xac_count_contracts_loop(rem, (acc + sub_cnt), cur_mod, base_tmap, tmap, mexps, mtyps)
        else:
            return xac_count_contracts_loop(rem, ((acc + 1) if al_truthy(xac_defun_has_ensures_with(f, tmap)) else acc), cur_mod, base_tmap, tmap, mexps, mtyps)

# Collect all declared struct/data/type-alias arities and per-module type sets across a parsed program.
def xac_collect_mod_tdecls_state(forms: list[Any], cur_mod: Any, tmap: XacStrIntMap, mtyps: XacModTypeMap) -> tuple[XacStrIntMap, XacModTypeMap]:
    if (forms is None):
        return cons(tmap, mtyps)
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xac_collect_mod_tdecls_state(rem, cur_mod, tmap, mtyps)
        else:
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "module") and pairp(tail(f)) and symbolp(head(tail(f)))):
                mname = string_downcase(str(head(tail(f))))
                sub = xac_collect_mod_tdecls_state(tail(tail(f)), mname, tmap, mtyps)
                return xac_collect_mod_tdecls_state(rem, cur_mod, head(sub), tail(sub))
            elif ((al_equal(hn, "struct") or
                    al_equal(hn, "defstruct") or
                    al_equal(hn, "data") or
                    al_equal(hn, "type")) and
                pairp(tail(f))):
                nm = xac_type_hdr_name(head(tail(f)))
                if (nm is None):
                    return xac_collect_mod_tdecls_state(rem, cur_mod, tmap, mtyps)
                else:
                    ar = xac_tparam_cnt(head(tail(f)))
                    t1 = (map_put(tmap, nm, ar) if (cur_mod is None) else map_put(tmap, (cur_mod + "/" + nm), ar))
                    mt1 = (
                        mtyps
                        if (cur_mod is None)
                        else map_put(mtyps, cur_mod, map_put(al_map_get_or(mtyps, cur_mod, {}), nm, True))
                    )
                    return xac_collect_mod_tdecls_state(rem, cur_mod, t1, mt1)
            else:
                return xac_collect_mod_tdecls_state(rem, cur_mod, tmap, mtyps)

# Parse a source file and count its declared postcondition contracts for --verify completeness checking.
# !caps: !fs-ro
def xac_count_contracts_file(path: str) -> XacResult[Any]:
    return xac_let_ok_with(e(cons(None, ("parse error in " + path + ": " + e))), forms(xac_parse_lisp(read_file(path)))(), (
        lambda st:
            (
                lambda base_t:
                    (
                        lambda mtyps:
                            cons(True, xac_count_contracts_loop(forms, 0, None, base_t, base_t, {}, mtyps))
                    )(tail(st))
            )(head(st))
    )(xac_collect_mod_tdecls_state(forms, None, {}, {})))

# Check whether any parameter binding in a function signature carries a refinement predicate.
def xac_params_have_refinement_p(params: Any) -> bool:
    if (not pairp(params)):
        return None
    else:
        p = head(params)
        if (pairp(p) and (xac_proper_list_len_loop(p, 0) >= 3)):
            return True
        else:
            return xac_params_have_refinement_p(tail(params))

# Scan leading contract clauses to check if any requires, ensures, or decreases specification is present.
def xac_split_contracts_has_any_p(forms: Any, has_c: bool) -> bool:
    if (pairp(forms) and pairp(tail(forms)) and pairp(head(forms)) and symbolp(head(head(forms)))):
        hd = string_downcase(str(head(head(forms))))
        if (al_equal(hd, "ensures") or al_equal(hd, "requires") or al_equal(hd, "decreases")):
            return xac_split_contracts_has_any_p(tail(forms), (has_c if al_truthy(has_c) else pairp(tail(head(forms)))))
        else:
            return has_c
    else:
        return has_c

# Determine whether a function definition (plain or polymorphic header) carries any parameter/return refinement or contract clause.
def xac_defun_has_any_contract_with(f: Any, tmap: XacStrIntMap) -> bool:
    if (pairp(f) and
        (al_eq(head(f), sym("defun")) or
            al_eq(head(f), sym("defun-local")) or
            al_eq(head(f), sym("def")) or
            al_eq(head(f), sym("def-"))) and
        (xac_proper_list_len_loop(f, 0) >= 4) and
        al_truthy(xac_def_header_p(head(tail(f))))):
        params = nth(2, f)
        after = tail(tail(tail(f)))
        res_tp = xac_hdr_result_tparam_p(head(tail(f)))
        if al_truthy(xac_params_have_refinement_p(params)):
            return True
        elif (pairp(after) and al_truthy(xac_arrow_sym_p(head(after)))):
            if (xac_proper_list_len_loop(after, 0) >= 3):
                rawret = head(tail(after))
                if al_truthy(xac_ret_has_refinement_p(rawret, tmap, res_tp)):
                    return True
                else:
                    return xac_split_contracts_has_any_p(xac_skip_cap_spec(tail(tail(after))), None)
            else:
                return None
        else:
            return xac_split_contracts_has_any_p(xac_skip_cap_spec(after), None)
    else:
        return None

# Test whether an AST form is a proof law declaration (law, bidi-law, or verify-theorem).
def xac_is_law_form_p(f: Any) -> bool:
    return (
        pairp(f) and
        (
            symbolp(head(f)) and
            (
                al_eq(head(f), sym("law")) or
                (al_eq(head(f), sym("bidi-law")) or al_eq(head(f), sym("verify-theorem")))
            )
        )
    )

# Validate that a law declaration's bound variable list consists of distinct non-boolean symbols.
def xac_law_binders_valid_p(vars: Any, seen: XacSymSet) -> bool:
    if (vars is None):
        return True
    else:
        return (
            (
                lambda v:
                    (
                        (
                            (
                                (xac_law_binders_valid_p(tail(vars), map_put(seen, v, True)) if (not (v in seen)) else None)
                                if (not al_eq(v, True))
                                else None
                            )
                            if (not (v is None))
                            else None
                        )
                        if symbolp(v)
                        else None
                    )
            )(head(vars))
            if pairp(vars)
            else None
        )

# Validate the 5-element shape, name, and distinct binder list of a law/bidi-law/verify-theorem form.
def xac_law_form_valid_p(f: Any) -> bool:
    return (
        (
            (
                (xac_law_binders_valid_p(nth(2, f), {}) if (not al_eq(head(tail(f)), True)) else None)
                if (not (head(tail(f)) is None))
                else None
            )
            if symbolp(head(tail(f)))
            else None
        )
        if al_num_eq(xac_proper_list_len_loop(f, 0), 5)
        else None
    )

# Only verification treats top-level laws as proof declarations. Keep the
# original source for the extractor, optimizer and source fingerprint.
def xac_verify_project_forms(forms: list[Any], acc: list[Any], laws: int, seen: XacSymSet) -> XacResult[Any]:
    if (forms is None):
        return cons(True, cons(reverse(acc), laws))
    else:
        f = head(forms)
        rem = tail(forms)
        if al_truthy(xac_is_law_form_p(f)):
            if (not al_truthy(xac_law_form_valid_p(f))):
                return cons(
                    None,
                    ("Malformed " + str(head(f)) + ": expected (name (vars...) lhs rhs) with valid, distinct variables")
                )
            elif (head(tail(f)) in seen):
                return cons(None, ("Duplicate law name '" + str(head(tail(f))) + "'"))
            else:
                return xac_verify_project_forms(rem, acc, al_wrap((laws + 1)), map_put(seen, head(tail(f)), True))
        elif (pairp(f) and
            al_eq(head(f), sym("module")) and
            (xac_proper_list_len_loop(f, 0) >= 2) and
            symbolp(head(tail(f)))):
            return xac_let_ok((projected(xac_verify_project_forms(tail(tail(f)), None, 0, {})))(), xac_verify_project_forms(rem, cons(cons(head(f), cons(head(tail(f)), head(projected))), acc), al_wrap((laws + tail(projected))), seen))
        else:
            return xac_verify_project_forms(rem, cons(f, acc), laws, seen)

# Lowercased base name of a symbol after its last '/' module qualifier.
def xac_sym_base_name(s: Any) -> str:
    low = string_downcase(str(s))
    i = xac_last_slash_idx(low, 0, -1)
    if (i < 0):
        return low
    else:
        return al_sub(low, al_wrap((i + 1)), al_len(low))

# Push every element of a vector literal onto an explicit scan stack.
def xac_push_vec_elems(v: Any, i: int, stk: list[Any]) -> list[Any]:
    if (i < 0):
        return stk
    else:
        return xac_push_vec_elems(v, al_wrap((i - 1)), cons(al_at(v, i), stk))

# Add the base name of every symbol occurring in a form (quoted data included, conservatively) to a set.
def xac_prune_scan_syms(stk: list[Any], acc: XacStrSet) -> XacStrSet:
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            return xac_prune_scan_syms(rem, map_put(acc, xac_sym_base_name(e), True))
        elif pairp(e):
            return xac_prune_scan_syms(cons(head(e), cons(tail(e), rem)), acc)
        elif vecp(e):
            return xac_prune_scan_syms(xac_push_vec_elems(e, al_wrap((al_len(e) - 1)), rem), acc)
        else:
            return xac_prune_scan_syms(rem, acc)

# Base name of a def/def-/defun/defun-local form's (plain or polymorphic) header, or nil for other forms.
def xac_prune_def_name(f: Any) -> Any:
    if (pairp(f) and
        (al_eq(head(f), sym("def")) or
            al_eq(head(f), sym("def-")) or
            al_eq(head(f), sym("defun")) or
            al_eq(head(f), sym("defun-local"))) and
        (xac_proper_list_len_loop(f, 0) >= 4)):
        hdr = head(tail(f))
        if symbolp(hdr):
            return xac_sym_base_name(hdr)
        elif (pairp(hdr) and symbolp(head(hdr))):
            return xac_sym_base_name(head(hdr))
        else:
            return None
    else:
        return None

# Conservative test: could a def carry any contract (parameter refinement, return refinement, or a
# requires/ensures/decreases clause)? Such defs are never pruned. The return check deliberately consults no user
# type map: the compiler's splitter treats a `(type ...)` alias head, or a type its scope cannot see, as a
# refinement head, so only builtin heads like `(? (list i64))` or `(tuple ...)` are ever judged contract-free.
def xac_prune_maybe_contract_p(f: Any) -> bool:
    after = tail(tail(tail(f)))
    res_tp = xac_hdr_result_tparam_p(head(tail(f)))
    return al_or(
        xac_params_have_refinement_p(nth(2, f)),
        lambda: al_or(
            (
                (
                    (xac_ret_has_refinement_p(head(tail(after)), {}, res_tp) if pairp(tail(after)) else None)
                    if al_truthy(xac_arrow_sym_p(head(after)))
                    else None
                )
                if pairp(after)
                else None
            ),
            lambda: xac_split_contracts_has_any_p(xac_skip_cap_spec((
                tail(tail(after))
                if (pairp(after) and al_truthy(xac_arrow_sym_p(head(after))) and pairp(tail(after)))
                else after
            )), None)
        )
    )

# Is a module-body form a prunable candidate (a contract-free def)?
def xac_prune_candidate_p(f: Any) -> bool:
    return (
        al_bool((not (xac_prune_def_name(f) is None))) and
        al_bool((not al_truthy(xac_prune_maybe_contract_p(f))))
    )

# Split top-level forms into (candidates . roots): candidates are contract-free defs directly inside
# (module ...) forms; roots are every other form (module export lists excluded).
def xac_prune_split_loop(forms: list[Any], cands: list[Any], roots: list[Any]) -> tuple[list[Any], list[Any]]:
    if (forms is None):
        return cons(cands, roots)
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("module")) and pairp(tail(f))):
            sub = xac_prune_split_body(tail(tail(f)), cands, roots)
            return xac_prune_split_loop(tail(forms), head(sub), tail(sub))
        else:
            return xac_prune_split_loop(tail(forms), cands, cons(f, roots))

# Classify the forms of one module body for xac-prune-split-loop.
def xac_prune_split_body(body: Any, cands: list[Any], roots: list[Any]) -> tuple[list[Any], list[Any]]:
    if (not pairp(body)):
        return cons(cands, roots)
    elif al_truthy(xac_prune_candidate_p(head(body))):
        return xac_prune_split_body(tail(body), cons(head(body), cands), roots)
    elif (pairp(head(body)) and al_eq(head(head(body)), sym("export"))):
        return xac_prune_split_body(tail(body), cands, roots)
    else:
        return xac_prune_split_body(tail(body), cands, cons(head(body), roots))

# One pass of the reachability fixpoint over indexed candidates: keep (and scan) every candidate whose base
# name is referenced. Returns (changed kept-ids names).
def xac_prune_pass(cands: list[Any], idx: int, kept_ids: dict[int, bool], names: XacStrSet, changed: bool) -> list[Any]:
    if (cands is None):
        return [changed, kept_ids, names]
    else:
        f = head(cands)
        nm = xac_prune_def_name(f)
        if ((idx in kept_ids) or (not (nm in names))):
            return xac_prune_pass(tail(cands), al_wrap((idx + 1)), kept_ids, names, changed)
        else:
            return xac_prune_pass(tail(cands), al_wrap((idx + 1)), map_put(kept_ids, idx, True), xac_prune_scan_syms([f], names), True)

# Iterate xac-prune-pass to a fixpoint; returns the final referenced-name set (kept candidates are exactly
# those whose base name it contains).
def xac_prune_fix(cands: list[Any], kept_ids: dict[int, bool], names: XacStrSet) -> XacStrSet:
    r = xac_prune_pass(cands, 0, kept_ids, names, None)
    if al_truthy(al_at(r, 0)):
        return xac_prune_fix(cands, al_at(r, 1), al_at(r, 2))
    else:
        return al_at(r, 2)

# Base names of all candidates (kept or not) for export-list filtering.
def xac_prune_cand_names(cands: list[Any], acc: XacStrSet) -> XacStrSet:
    if (cands is None):
        return acc
    else:
        return xac_prune_cand_names(tail(cands), map_put(acc, xac_prune_def_name(head(cands)), True))

# Drop exported names that only refer to pruned defs.
def xac_prune_export_syms(xs: Any, dropped: XacStrSet, acc: list[Any]) -> list[Any]:
    if (not pairp(xs)):
        return reverse(acc)
    elif (symbolp(head(xs)) and (xac_sym_base_name(head(xs)) in dropped)):
        return xac_prune_export_syms(tail(xs), dropped, acc)
    else:
        return xac_prune_export_syms(tail(xs), dropped, cons(head(xs), acc))

# Rewrite one module body, dropping pruned candidate defs and their export entries.
def xac_prune_body(body: Any, kept: XacStrSet, dropped: XacStrSet, acc: list[Any]) -> list[Any]:
    if (not pairp(body)):
        return reverse(acc)
    elif (al_truthy(xac_prune_candidate_p(head(body))) and
        (not (xac_prune_def_name(head(body)) in kept))):
        return xac_prune_body(tail(body), kept, dropped, acc)
    elif (pairp(head(body)) and al_eq(head(head(body)), sym("export"))):
        return xac_prune_body(tail(body), kept, dropped, cons(cons(sym("export"), xac_prune_export_syms(tail(head(body)), dropped, None)), acc))
    else:
        return xac_prune_body(tail(body), kept, dropped, cons(head(body), acc))

# Rewrite top-level forms with every module body pruned.
def xac_prune_forms_loop(forms: list[Any], kept: XacStrSet, dropped: XacStrSet, acc: list[Any]) -> list[Any]:
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        return xac_prune_forms_loop(tail(forms), kept, dropped, cons(
            (
                cons(sym("module"), cons(head(tail(f)), xac_prune_body(tail(tail(f)), kept, dropped, None)))
                if (pairp(f) and al_eq(head(f), sym("module")) and pairp(tail(f)))
                else f
            ),
            acc
        ))

# Names of pruned (unreachable) candidates that no kept candidate shares a base name with.
def xac_prune_dropped(names: list[str], kept: XacStrSet, acc: XacStrSet) -> XacStrSet:
    if (names is None):
        return acc
    elif (head(names) in kept):
        return xac_prune_dropped(tail(names), kept, acc)
    else:
        return xac_prune_dropped(tail(names), kept, map_put(acc, head(names), True))

# Prune a parsed program: returns (cons pruned-forms dropped-count).
def xac_prune_verify_forms(forms: list[Any]) -> tuple[list[Any], int]:
    sp = xac_prune_split_loop(forms, None, None)
    cands = head(sp)
    names0 = xac_prune_scan_syms(tail(sp), {})
    kept = xac_prune_fix(cands, {}, names0)
    dropped = xac_prune_dropped(map_keys(xac_prune_cand_names(cands, {})), kept, {})
    if (map_keys(dropped) is None):
        return cons(forms, 0)
    else:
        return cons(xac_prune_forms_loop(forms, kept, dropped, None), al_len(map_keys(dropped)))

# Write the pruned extractor input next to `src` (or return `src` unchanged when nothing is pruned),
# failing closed unless the pruned program round-trips through the reader.
# !caps: !fs
def xac_prune_verify_file(src: str, dir: str, tag: str) -> XacResult[Any]:
    return xac_let_ok_with(e(cons(None, ("parse error in " + src + ": " + e))), forms(xac_parse_lisp(read_file(src)))(), (
        lambda pr:
            (
                cons(True, src)
                if al_num_eq(tail(pr), 0)
                else (
                    lambda text, dest:
                        xac_let_ok(roundtrip(xac_parse_lisp(text))(), (
                            (write_file(dest, text), cons(True, dest))[-1]
                            if al_equal(roundtrip, head(pr))
                            else cons(None, "pruned verification source changed a kept form")
                        ))
                )(format_program(head(pr)), xac_path_join(dir, (tag + "_pruned.aln")))
            )
    )(xac_prune_verify_forms(forms)))

# Strip top-level proof law declarations into a verified round-trippable runtime source file for pure compilation.
# !caps: !fs
def xac_verify_runtime_source(source: str, dir: str) -> XacResult[Any]:
    return xac_let_ok_with(e(cons(None, ("parse error in " + source + ": " + e))), forms(xac_parse_lisp(read_file(source)))(), xac_let_ok((projected(xac_verify_project_forms(forms, None, 0, {})))(), (
        lambda laws:
            (
                cons(True, cons(source, laws))
                if al_num_eq(laws, 0)
                else (
                    lambda runtime_src:
                        (
                            lambda runtime_forms:
                                (
                                    lambda runtime_text:
                                        xac_let_ok(roundtrip(xac_parse_lisp(runtime_text))(), (
                                            (write_file(runtime_src, runtime_text), cons(True, cons(runtime_src, laws)))[-1]
                                            if al_equal(roundtrip, runtime_forms)
                                            else cons(None, "runtime source projection changed an executable form")
                                        ))
                                )(format_program(runtime_forms))
                        )(head(projected))
                )(xac_path_join(dir, "runtime.aln"))
            )
    )(tail(projected))))

# Count functions with any contract/refinement and top-level law declarations across a parsed program.
def xac_count_native_loop(forms: list[Any], s_acc: int, l_acc: int, cur_mod: Any, base_tmap: XacStrIntMap, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap) -> tuple[int, int]:
    if (forms is None):
        return cons(s_acc, l_acc)
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            pairp(tail(f)) and
            symbolp(head(tail(f))) and
            pairp(tail(tail(f)))):
            mname = string_downcase(str(head(tail(f))))
            mt = mtyps.get(mname)
            mod_t0 = (
                base_tmap
                if (mt is None)
                else xac_bind_imported_tkeys(map_keys(mt), mname, None, True, base_tmap)
            )
            mod_t = xac_resolve_imp_tmap_loop(tail(tail(f)), mname, mod_t0, mexps, mtyps)
            sub = xac_count_native_loop(tail(tail(f)), 0, 0, mname, mod_t, mod_t, mexps, mtyps)
            return xac_count_native_loop(rem, (s_acc + head(sub)), (l_acc + tail(sub)), cur_mod, base_tmap, tmap, mexps, mtyps)
        elif (pairp(f) and al_eq(head(f), sym("import"))):
            nt = xac_apply_imp_types(f, cur_mod, tmap, mexps, mtyps)
            return xac_count_native_loop(rem, s_acc, l_acc, cur_mod, base_tmap, nt, mexps, mtyps)
        elif al_truthy(xac_is_law_form_p(f)):
            return xac_count_native_loop(rem, s_acc, (l_acc + 1), cur_mod, base_tmap, tmap, mexps, mtyps)
        elif al_truthy(xac_is_impl_form_p(f)):
            sub = xac_count_native_loop(xac_impl_clauses(f), 0, 0, cur_mod, base_tmap, tmap, mexps, mtyps)
            return xac_count_native_loop(rem, (s_acc + head(sub)), (l_acc + tail(sub)), cur_mod, base_tmap, tmap, mexps, mtyps)
        elif al_truthy(xac_is_trait_form_p(f)):
            sub = xac_count_native_loop(xac_trait_clauses(f), 0, 0, cur_mod, base_tmap, tmap, mexps, mtyps)
            return xac_count_native_loop(rem, (s_acc + head(sub)), (l_acc + tail(sub)), cur_mod, base_tmap, tmap, mexps, mtyps)
        else:
            return xac_count_native_loop(rem, ((s_acc + 1) if al_truthy(xac_defun_has_any_contract_with(f, tmap)) else s_acc), l_acc, cur_mod, base_tmap, tmap, mexps, mtyps)

# Parse a source file and count declared specs and laws for --verify-native completeness checks.
# !caps: !fs-ro
def xac_count_native_specs_and_laws_file(path: str) -> XacResult[Any]:
    return xac_let_ok_with(e(cons(None, ("parse error in " + path + ": " + e))), forms(xac_parse_lisp(read_file(path)))(), (
        lambda st:
            (
                lambda base_t:
                    (
                        lambda mtyps:
                            (
                                lambda top_t:
                                    cons(True, xac_count_native_loop(forms, 0, 0, None, base_t, top_t, {}, mtyps))
                            )(xac_resolve_imp_tmap_loop(forms, None, base_t, {}, mtyps))
                    )(tail(st))
            )(head(st))
    )(xac_collect_mod_tdecls_state(forms, None, {}, {})))

# Advance past consecutive ASCII decimal digits starting at index i.
def xac_scan_digits_end(s: str, i: int, n: int) -> int:
    if ((i < n) and (al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xac_scan_digits_end(s, al_wrap((i + 1)), n)
    else:
        return i

# Find the first whitespace-delimited key=<uint> metric in tool output.
def xac_extract_stat_uint_loop(text: str, key: str, klen: int, start: int) -> Any:
    hit = xac_str_find_from(text, key, start)
    if (hit < 0):
        return None
    else:
        ok_bnd = (True if al_num_eq(hit, 0) else xac_ws_byte_p(al_at(text, al_wrap((hit - 1)))))
        dstart = al_wrap((hit + klen))
        if al_truthy(ok_bnd):
            dend = xac_scan_digits_end(text, dstart, al_len(text))
            num_s = al_sub(text, dstart, dend)
            if ((dend > dstart) and
                (al_num_eq(dend, al_len(text)) or al_truthy(xac_ws_byte_p(al_at(text, dend))))):
                return xac_parse_uint(num_s)
            else:
                return xac_extract_stat_uint_loop(text, key, klen, dstart)
        else:
            return xac_extract_stat_uint_loop(text, key, klen, dstart)

# Extract the first unsigned integer metric matching key from verifier or optimizer stats output.
def xac_extract_stat_uint(text: str, key: str) -> Any:
    return xac_extract_stat_uint_loop(text, key, al_len(key), 0)

# Scan tool output for the last whitespace-delimited key=<uint> metric to resist forged earlier lines.
def xac_extract_stat_uint_last_loop(text: str, key: str, klen: int, start: int, last_v: Any) -> Any:
    hit = xac_str_find_from(text, key, start)
    if (hit < 0):
        return last_v
    else:
        ok_bnd = (True if al_num_eq(hit, 0) else xac_ws_byte_p(al_at(text, al_wrap((hit - 1)))))
        dstart = al_wrap((hit + klen))
        if al_truthy(ok_bnd):
            dend = xac_scan_digits_end(text, dstart, al_len(text))
            num_s = al_sub(text, dstart, dend)
            v = (
                xac_parse_uint(num_s)
                if ((dend > dstart) and
                    (al_num_eq(dend, al_len(text)) or al_truthy(xac_ws_byte_p(al_at(text, dend)))))
                else None
            )
            return xac_extract_stat_uint_last_loop(text, key, klen, (dstart if (v is None) else dend), (last_v if (v is None) else v))
        else:
            return xac_extract_stat_uint_last_loop(text, key, klen, dstart, last_v)

# Extract the final unsigned integer metric matching key from verifier or optimizer stats output.
def xac_extract_stat_uint_last(text: str, key: str) -> Any:
    return xac_extract_stat_uint_last_loop(text, key, al_len(key), 0, None)

# Return the first existing regular file path from a candidate list.
# !caps: (!fs-ro !try)
def xac_probe_regular(paths: XacStrList) -> Any:
    if (paths is None):
        return None
    elif al_truthy(xac_regular_file_p(head(paths))):
        return head(paths)
    else:
        return xac_probe_regular(tail(paths))

# Locate bench/verify/alien_opt_rules.lean relative to the running binary for --verify --opt certification.
# !caps: (!fs-ro !exec !try)
def xac_resolve_opt_rules_lean(self_dir: str) -> Any:
    d = xac_real_self_dir(self_dir)
    if al_truthy(xac_abs_path_p(d)):
        return xac_probe_regular([
            xac_path_join(d, "../bench/verify/alien_opt_rules.lean"),
            xac_path_join(d, "bench/verify/alien_opt_rules.lean")
        ])
    else:
        return None

# Check whether a list of strings contains an exact match for needle.
def xac_str_list_contains_p(xs: XacStrList, needle: str) -> bool:
    return xac_list_contains_p(xs, needle)

# Check whether string s ends with suffix suf.
def xac_str_ends_with_p(s: str, suf: str) -> bool:
    slen = al_len(s)
    suflen = al_len(suf)
    return (al_bool((slen >= suflen)) and al_equal(al_sub(s, al_wrap((slen - suflen)), slen), suf))

# Check whether string s starts with prefix pfx.
def xac_str_starts_with_p(s: str, pfx: str) -> bool:
    slen = al_len(s)
    plen = al_len(pfx)
    return (al_bool((slen >= plen)) and al_equal(al_sub(s, 0, plen), pfx))

# Tail-recursively count elements of a list matching a pure predicate.
def xac_list_count_p[A](xs: list[A], pred: Callable[[A], bool], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return xac_list_count_p(tail(xs), pred, ((acc + 1) if al_truthy(pred(head(xs))) else acc))

# Count optimizer soundness theorems matching the opt_*_sound naming convention.
def xac_count_opt_sound_thms(thm_names: XacStrList, acc: int) -> int:
    return xac_list_count_p(thm_names, (lambda nm: (xac_str_ends_with_p(nm, "_sound") if al_truthy(xac_str_starts_with_p(nm, "opt_")) else None)), acc)

# Run alien-opt with --emit-lean-proof for --verify --opt, asserting rewritten == verified and disallowing --opt-laws.
# !caps: (!io !fs !exec !try)
def xac_run_opt_for_verify(opts: XacOpts, self_dir: str, src_path: str) -> XacResult[Any]:
    if (not (opts.get("opt-laws") is None)):
        return cons(
            None,
            "--verify --opt does not allow --opt-laws (custom uncertified rewrite laws cannot be kernel-certified)"
        )
    else:
        return xac_let_ok((opt_bin(xac_resolve_opt_bin(opts, self_dir)))(tmp_dir(xac_mktemp_dir("xa_cli_opt"))), (
            lambda tmp_opt:
                (
                    lambda tmp_cert:
                        (
                            lambda want_stats:
                                (
                                    lambda cmd:
                                        (
                                            lambda ex:
                                                (
                                                    lambda rc:
                                                        (
                                                            lambda out:
                                                                (
                                                                    lambda err:
                                                                        (
                                                                            (xac_rm_temp_dir(tmp_dir), (xac_forward_io(out, err) if (opts.get("json") is None) else None), cons(
                                                                                None,
                                                                                (
                                                                                    xac_pick_err_msg(out, err, "alien-opt proof-carrying optimization failed")
                                                                                    if al_truthy(opts.get("json"))
                                                                                    else "alien-opt proof-carrying optimization failed"
                                                                                )
                                                                            ))[-1]
                                                                            if ((not al_num_eq(rc, 0)) or
                                                                                (not al_truthy(xac_regular_file_p(tmp_opt))) or
                                                                                (not al_truthy(xac_regular_file_p(tmp_cert))))
                                                                            else (
                                                                                lambda combined:
                                                                                    (
                                                                                        lambda rw:
                                                                                            (
                                                                                                lambda vf:
                                                                                                    (
                                                                                                        (xac_safe_unlink(tmp_opt), xac_safe_unlink(tmp_cert), xac_rm_temp_dir(tmp_dir), cons(
                                                                                                            None,
                                                                                                            ("alien-opt rewrite verification failed (rewritten=" + ("missing" if (rw is None) else str(rw)) + ", verified=" + ("missing" if (vf is None) else str(vf)) + ")")
                                                                                                        ))[-1]
                                                                                                        if ((rw is None) or (vf is None) or (not al_num_eq(rw, vf)))
                                                                                                        else ((
                                                                                                            (xac_write_stdout(out), xac_write_stderr(err))[-1]
                                                                                                            if (al_truthy(want_stats) and (opts.get("json") is None))
                                                                                                            else None
                                                                                                        ), cons(True, [cons(tmp_dir, tmp_opt), rw]))[-1]
                                                                                                    )
                                                                                            )(xac_extract_stat_uint(combined, "verified="))
                                                                                    )(xac_extract_stat_uint(combined, "rewritten="))
                                                                            )((out + "\n" + err))
                                                                        )
                                                                )(nth(2, ex))
                                                        )(nth(1, ex))
                                                )(nth(0, ex))
                                        )(sys_exec(cmd, ""))
                                )([opt_bin, "--file", src_path, "--out", tmp_opt, "--emit-lean-proof", tmp_cert, "--stats"])
                        )(opts.get("opt-stats"))
                )(xac_path_join(tmp_dir, "opt_cert.lean"))
        )(xac_path_join(tmp_dir, "opt.aln")))

# Lex Lean 4 source (handling comments, raw/interpolated strings, and guillemets) to collect public theorems, namespace, and forbidden tokens.
def xac_lean_scan_loop(s: str, i: int, n: int, thm: int, thm_names: XacStrList, forb: XacStrList, mod_name: str, expect: int, istk: list[int]) -> list[Any]:
    if (i >= n):
        return [
            thm,
            reverse(thm_names),
            reverse(forb),
            ("AlienExtracted" if al_num_eq(al_len(mod_name), 0) else mod_name)
        ]
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 45) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 45)):
            return xac_lean_scan_loop(s, xac_lean_skip_line_comment(s, al_wrap((i + 2)), n), n, thm, thm_names, forb, mod_name, expect, istk)
        elif (al_num_eq(c, 47) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 45)):
            return xac_lean_scan_loop(s, xac_lean_skip_block_comment(s, al_wrap((i + 2)), n, 1), n, thm, thm_names, forb, mod_name, expect, istk)
        elif (al_num_eq(c, 194) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 171)):
            return xac_lean_scan_loop(s, al_wrap((i + 2)), n, thm, thm_names, forb, mod_name, expect, istk)
        elif (al_num_eq(c, 194) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 187)):
            return xac_lean_scan_loop(s, al_wrap((i + 2)), n, thm, thm_names, forb, mod_name, 0, istk)
        elif (al_num_eq(c, 123) and (not (istk is None))):
            return xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, 0, cons(al_wrap((head(istk) + 1)), tail(istk)))
        elif (al_num_eq(c, 125) and (not (istk is None))):
            if al_num_eq(head(istk), 0):
                ir = xac_lean_skip_interp_str(s, al_wrap((i + 1)), n)
                if al_truthy(head(ir)):
                    return xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, istk)
                else:
                    return xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, tail(istk))
            else:
                return xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, 0, cons(al_wrap((head(istk) - 1)), tail(istk)))
        elif (al_num_eq(c, 33) and
            (al_wrap((i + 1)) < n) and
            al_num_eq(al_at(s, al_wrap((i + 1))), 34) and
            (i > 0) and
            al_truthy(xac_lean_ident_char_p(al_at(s, al_wrap((i - 1)))))):
            ir = xac_lean_skip_interp_str(s, al_wrap((i + 2)), n)
            if al_truthy(head(ir)):
                return xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, cons(0, istk))
            else:
                return xac_lean_scan_loop(s, tail(ir), n, thm, thm_names, forb, mod_name, 0, istk)
        elif (al_num_eq(c, 114) and (al_wrap((i + 1)) < n) and al_num_eq(al_at(s, al_wrap((i + 1))), 35)):
            hr = xac_lean_count_hashes(s, al_wrap((i + 1)), n, 0)
            hashes = head(hr)
            qpos = tail(hr)
            if ((hashes > 0) and (qpos < n) and al_num_eq(al_at(s, qpos), 34)):
                return xac_lean_scan_loop(s, xac_lean_skip_raw_str(s, al_wrap((qpos + 1)), n, hashes), n, thm, thm_names, forb, mod_name, 0, istk)
            else:
                end = xac_lean_scan_ident_end(s, al_wrap((i + 1)), n)
                tok = al_sub(s, i, end)
                nforb = (cons(tok, forb) if al_truthy(xac_lean_forbidden_tok_p(tok)) else forb)
                if al_num_eq(expect, 1):
                    return xac_lean_scan_loop(s, end, n, (thm + 1), cons(tok, thm_names), nforb, mod_name, 0, istk)
                elif al_num_eq(expect, 2):
                    mn = (tok if al_num_eq(al_len(mod_name), 0) else mod_name)
                    return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mn, 0, istk)
                else:
                    return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 0, istk)
        elif al_num_eq(c, 34):
            return xac_lean_scan_loop(s, xac_lean_skip_str(s, al_wrap((i + 1)), n), n, thm, thm_names, forb, mod_name, 0, istk)
        elif al_num_eq(c, 39):
            return xac_lean_scan_loop(s, xac_lean_skip_char(s, al_wrap((i + 1)), n), n, thm, thm_names, forb, mod_name, 0, istk)
        elif al_truthy(xac_lean_ident_start_p(c)):
            end = xac_lean_scan_ident_end(s, al_wrap((i + 1)), n)
            tok = al_sub(s, i, end)
            nforb = (cons(tok, forb) if al_truthy(xac_lean_forbidden_tok_p(tok)) else forb)
            if al_num_eq(expect, 1):
                return xac_lean_scan_loop(s, end, n, (thm + 1), cons(tok, thm_names), nforb, mod_name, 0, istk)
            elif al_num_eq(expect, 2):
                mn = (tok if al_num_eq(al_len(mod_name), 0) else mod_name)
                return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mn, 0, istk)
            elif al_equal(tok, "private"):
                return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 3, istk)
            elif al_equal(tok, "theorem"):
                return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, (0 if al_num_eq(expect, 3) else 1), istk)
            elif al_equal(tok, "namespace"):
                return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 2, istk)
            else:
                return xac_lean_scan_loop(s, end, n, thm, thm_names, nforb, mod_name, 0, istk)
        elif al_truthy(xac_ws_byte_p(c)):
            return xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, expect, istk)
        else:
            return xac_lean_scan_loop(s, al_wrap((i + 1)), n, thm, thm_names, forb, mod_name, 0, istk)

# A `<fn>_spec` theorem name: the extracted proof of a declared user contract. Such a theorem is never a
# synthetic helper, whatever namespace its function lives in.
def xac_spec_suffix_p(tname: str) -> bool:
    return (xac_str_ends_with_p(tname, "_spec") if (al_len(tname) >= 6) else None)

# Identify built-in extracted Lean 4 prelude helper theorems, and the synthetic Wave-T9C `__xat_*`
# monomorphized trait helpers, excluded from user theorem counts. A `*_spec` theorem is excluded from that
# exclusion: `__xat_impl_<trait>_<ty>_<method>_spec` proves a contract the user declared on a trait impl
# method, so dropping it would let the proof-count gate pass a program whose contract was never proved.
def xac_prelude_thm_p(tname: str) -> bool:
    return (
        True
        if al_equal(tname, "aTruth_aBool")
        else (
            True
            if al_equal(tname, "aTruth_if_true_nil")
            else al_or(
                xac_str_starts_with_p(tname, "__xal_vlen_"),
                lambda: al_or(
                    (
                        al_bool((not al_truthy(xac_spec_suffix_p(tname))))
                        if al_truthy(xac_str_starts_with_p(tname, "__xat_"))
                        else None
                    ),
                    lambda: (
                        al_equal(tname, "aMapGetList_remove_ne") or
                        (
                            al_equal(tname, "aMapGetOrList_remove_ne") or
                            (
                                al_equal(tname, "aMapAnyDataTagCmp_sym") or
                                (
                                    al_equal(tname, "aMapAnyDataTagCmp_str") or
                                    (
                                        al_equal(tname, "aMapAnyDataTagCmp_nil") or
                                        (
                                            al_equal(tname, "aMapHasList_put_eq") or
                                            (
                                                al_equal(tname, "aMapHasList_put_ne") or
                                                (
                                                    al_equal(tname, "aMapHasList_remove_eq") or
                                                    (
                                                        al_equal(tname, "aMapHasList_remove_ne") or
                                                        (
                                                            al_equal(tname, "aI64VecLenTyped_set") or
                                                            (
                                                                al_equal(tname, "aI32VecLenTyped_set") or
                                                                (
                                                                    al_equal(tname, "aU8VecLenTyped_set") or
                                                                    (al_equal(tname, "aF32VecLenTyped_set") or al_equal(tname, "aF32VecLenTyped_scale"))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Identify non-prelude extracted Lean 4 contract specification theorems ending in '_spec'.
def xac_spec_thm_p(tname: str) -> bool:
    return (
        al_bool((not al_truthy(xac_prelude_thm_p(tname))))
        if al_truthy(xac_spec_suffix_p(tname))
        else None
    )

# Count extracted user *_spec contract theorems in a scanned Lean 4 file.
def xac_count_spec_thms(thm_names: XacStrList, acc: int) -> int:
    return xac_list_count_p(thm_names, xac_spec_thm_p, acc)

# Count non-prelude theorems in a scanned Lean 4 file.
def xac_count_user_thms(thm_names: XacStrList, acc: int) -> int:
    return xac_list_count_p(thm_names, (lambda nm: al_bool((not al_truthy(xac_prelude_thm_p(nm))))), acc)

# Count extracted law_* theorems in a scanned Lean 4 file.
def xac_count_law_thms(thm_names: XacStrList, acc: int) -> int:
    return xac_list_count_p(thm_names, (lambda nm: xac_str_starts_with_p(nm, "law_")), acc)

# Count theorems that are contract specs or laws, each ONCE (F4): a law named `foo-spec` (theorem `law_foo_spec`)
# must not satisfy both counts and so mask a contract whose spec theorem the extractor dropped.
def xac_count_spec_or_law_thms(thm_names: XacStrList, acc: int) -> int:
    return xac_list_count_p(thm_names, (lambda nm: al_or(xac_spec_thm_p(nm), lambda: xac_str_starts_with_p(nm, "law_"))), acc)

# Scan a Lean 4 source buffer inside a fresh arena and return theorem list, forbidden tokens, and namespace.
def xac_lean_scan_tokens(s: Any) -> list[Any]:
    if (s is None):
        return [0, None, None, "AlienExtracted"]
    else:
        # with-arena
        return xac_lean_scan_loop(s, 0, al_len(s), 0, None, None, "", 0, None)

# Generate '#print axioms <mod>.<thm>' lines for every theorem to be checked by the Lean 4 kernel.
def xac_build_print_axioms_loop(mod_name: str, thm_names: XacStrList, acc: XacStrList) -> str:
    if (thm_names is None):
        return bytes_concat(reverse(acc))
    else:
        return xac_build_print_axioms_loop(mod_name, tail(thm_names), cons(("#print axioms " + mod_name + "." + head(thm_names) + "\n"), acc))

# Whitelist the three standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound).
def xac_allowed_axiom_p(ax: str) -> bool:
    return (al_equal(ax, "propext") or (al_equal(ax, "Classical.choice") or al_equal(ax, "Quot.sound")))

# Advance past LF, CR, or CRLF at nl to the start index of the following line.
# local
def xac_next_line_pos(s: str, nl: int, n: int) -> int:
    if (nl >= n):
        return n
    elif (al_num_eq(al_at(s, nl), 13) and
        (al_wrap((nl + 1)) < n) and
        al_num_eq(al_at(s, al_wrap((nl + 1))), 10)):
        return al_wrap((nl + 2))
    else:
        return al_wrap((nl + 1))

# Verify every byte in a reported Lean theorem name is printable non-whitespace without brackets or double quotes.
# local
def xac_axiom_thm_name_ok_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if ((c <= 32) or al_num_eq(c, 127) or al_num_eq(c, 91) or al_num_eq(c, 93) or al_num_eq(c, 34)):
            return None
        else:
            return xac_axiom_thm_name_ok_loop(s, al_wrap((i + 1)), n)

# Check whether a continuation line starts with horizontal whitespace and holds non-whitespace content.
# local
def xac_axiom_cont_line_p(line: str) -> bool:
    return (
        al_bool((al_len(line) > 0)) and
        (
            (al_bool(al_num_eq(al_at(line, 0), 32)) or al_bool(al_num_eq(al_at(line, 0), 9))) and
            al_bool((al_len(xac_trim(line)) > 0))
        )
    )

# Join bounded indented continuation lines from the opening '[' tail through the closing ']', failing closed on malformed wraps.
# local
def xac_collect_axiom_body(text: str, seg: str, pos: int, n: int, cont_rem: int, tname: str, acc: XacStrList) -> XacResult[Any]:
    nested_lb = xac_str_find_from(seg, "[", 0)
    rb = xac_str_find_from(seg, "]", 0)
    if (nested_lb >= 0):
        return cons(None, ("malformed Lean axiom report: nested '[' in " + tname))
    elif (rb >= 0):
        if (not al_num_eq(al_wrap((rb + 1)), al_len(seg))):
            return cons(None, ("malformed Lean axiom report: trailing text after ']' in " + tname))
        else:
            body = bytes_concat(reverse(cons(al_sub(seg, 0, rb), acc)))
            return cons(True, cons(body, pos))
    elif (cont_rem <= 0):
        return cons(None, ("malformed Lean axiom report: too many continuation lines in " + tname))
    elif (pos >= n):
        return cons(None, ("malformed Lean axiom report: unclosed '[' in " + tname))
    else:
        nl2 = xac_find_nl(text, pos, n)
        cln = al_sub(text, pos, nl2)
        nxt2 = xac_next_line_pos(text, nl2, n)
        if (not al_truthy(xac_axiom_cont_line_p(cln))):
            return cons(None, ("malformed Lean axiom report: unclosed '[' in " + tname))
        else:
            return xac_collect_axiom_body(text, cln, nxt2, n, al_wrap((cont_rem - 1)), tname, cons("\n", cons(seg, acc)))

# Check whether a trimmed axiom token contains embedded ASCII whitespace (e.g. a missing comma).
# local
def xac_has_ws_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_truthy(xac_ws_byte_p(al_at(s, i))):
        return True
    else:
        return xac_has_ws_loop(s, al_wrap((i + 1)), n)

# Parse and validate a non-empty comma-separated Lean 4 axiom list against the allowed axiom whitelist.
def xac_split_check_axioms_loop(s: str, i: int, n: int, acc_ok: bool) -> Any:
    if (i > n):
        return acc_ok
    else:
        comma = xac_str_find_from(s, ",", i)
        end = (n if (comma < 0) else comma)
        item = xac_trim(al_sub(s, i, end))
        nxt = (al_wrap((n + 1)) if (comma < 0) else al_wrap((comma + 1)))
        if al_num_eq(al_len(item), 0):
            return cons(None, "")
        elif al_truthy(xac_has_ws_loop(item, 0, al_len(item))):
            return cons(None, " ")
        elif al_truthy(xac_allowed_axiom_p(item)):
            return xac_split_check_axioms_loop(s, nxt, n, True)
        else:
            return cons(None, item)

# Extract the column-0 single-quoted theorem name ending at pos from a Lean 4 '#print axioms' output line.
def xac_extract_quoted_thm(line: str, pos: int) -> Any:
    if ((pos <= 1) or
        (pos >= al_len(line)) or
        (not al_num_eq(al_at(line, 0), 39)) or
        (not al_num_eq(al_at(line, pos), 39))):
        return None
    else:
        tname = al_sub(line, 1, pos)
        if al_truthy(xac_axiom_thm_name_ok_loop(tname, 0, al_len(tname))):
            return tname
        else:
            return None

# Parse all '#print axioms' lines (including bounded multi-line wrapped lists) from Lean 4 output, rejecting malformed reports or forbidden axioms.
def xac_scan_axiom_lines(text: str, i: int, n: int, reported: XacStrSet) -> XacResult[Any]:
    if (i >= n):
        return cons(True, reported)
    else:
        nl = xac_find_nl(text, i, n)
        line = al_sub(text, i, nl)
        nxt = xac_next_line_pos(text, nl, n)
        dep_pos = xac_str_find_from(line, "' depends on axioms: [", 0)
        noax_pos = xac_str_find_from(line, "' does not depend on any axioms", 0)
        if al_num_eq(al_len(xac_trim(line)), 0):
            return xac_scan_axiom_lines(text, nxt, n, reported)
        elif (dep_pos >= 0):
            tname = xac_extract_quoted_thm(line, dep_pos)
            if (tname is None):
                return cons(None, ("malformed Lean axiom report: " + line))
            else:
                return xac_let_ok((collected(xac_collect_axiom_body(text, al_sub(line, al_wrap((dep_pos + 22)), al_len(line)), nxt, n, 8, tname, None)))(), (
                    lambda ax_body:
                        (
                            lambda next_i:
                                (
                                    lambda chk:
                                        (
                                            (cons(None, ("malformed Lean axiom report: empty axiom entry in " + tname)) if (pairp(chk) and al_num_eq(al_len(tail(chk)), 0)) else (cons(None, ("malformed Lean axiom report: missing comma in " + tname)) if (pairp(chk) and al_equal(tail(chk), " ")) else cons(None, ("forbidden Lean axiom in " + tname + ": " + (tail(chk) if pairp(chk) else ax_body)))))
                                            if (not al_eq(chk, True))
                                            else xac_scan_axiom_lines(text, next_i, n, map_put(reported, tname, True))
                                        )
                                )(xac_split_check_axioms_loop(ax_body, 0, al_len(ax_body), None))
                        )(tail(collected))
                )(head(collected)))
        elif (noax_pos >= 0):
            tname = xac_extract_quoted_thm(line, noax_pos)
            if ((tname is None) or (not al_num_eq(al_wrap((noax_pos + 31)), al_len(line)))):
                return cons(None, ("malformed Lean axiom report: " + line))
            else:
                return xac_scan_axiom_lines(text, nxt, n, map_put(reported, tname, True))
        else:
            return cons(None, ("malformed Lean axiom report: " + line))

# Verify that every expected theorem in mod-name appeared in Lean 4's '#print axioms' output.
def xac_check_all_thms_reported(mod_name: str, thm_names: XacStrList, reported: XacStrSet) -> XacResult[Any]:
    if (thm_names is None):
        return cons(True, None)
    else:
        full = (mod_name + "." + head(thm_names))
        if (full in reported):
            return xac_check_all_thms_reported(mod_name, tail(thm_names), reported)
        else:
            return cons(None, ("missing Lean #print axioms verification for " + full))

# Confirm Lean 4 reported axioms for every theorem and depended only on whitelisted kernel axioms.
def xac_verify_axioms_output(full_k: str, mod_name: str, thm_names: XacStrList) -> XacResult[Any]:
    return xac_let_ok((reported(xac_scan_axiom_lines(full_k, 0, al_len(full_k), {})))(), xac_check_all_thms_reported(mod_name, thm_names, reported))

# Kernel-check alien_opt_rules.lean and the emitted AlienOptCert Lean certificate with zero sorry/warnings/forbidden axioms.
# !caps: (!fs-ro !exec !try)
def xac_verify_opt_cert(lean_exe: str, opt_dir: str, self_dir: str, expected_rw: int) -> XacResult[Any]:
    cert_path = xac_path_join(opt_dir, "opt_cert.lean")
    if (not al_truthy(xac_regular_file_p(cert_path))):
        return cons(None, "alien-opt did not emit Lean proof certificate")
    else:
        cert_txt = read_file(cert_path)
        toks = xac_lean_scan_tokens(cert_txt)
        thm_names = al_at(toks, 1)
        thm_cnt = xac_proper_list_len_loop(thm_names, 0)
        sound_cnt = xac_count_opt_sound_thms(thm_names, 0)
        forb = al_at(toks, 2)
        mod_name = al_at(toks, 3)
        if (not (forb is None)):
            return cons(None, ("alien-opt Lean certificate contains forbidden token (" + head(forb) + ")"))
        elif (not al_equal(mod_name, "AlienOptCert")):
            return cons(None, ("alien-opt Lean certificate has unexpected namespace: " + mod_name))
        elif ((not al_truthy(xac_str_list_contains_p(thm_names, "opt_cert_laws_certified"))) or
            (not al_truthy(xac_str_list_contains_p(thm_names, "opt_cert_steps_certified")))):
            return cons(None, "alien-opt Lean certificate missing opt_cert_laws_certified / opt_cert_steps_certified")
        elif ((thm_cnt < (2 + expected_rw)) or (sound_cnt < expected_rw)):
            return cons(
                None,
                ("alien-opt Lean certificate incomplete: opt_theorems=" + str(thm_cnt) + " (opt_*_sound=" + str(sound_cnt) + "), required >= " + str((2 + expected_rw)) + " for rewritten=" + str(expected_rw))
            )
        else:
            rules_path = xac_resolve_opt_rules_lean(self_dir)
            if (rules_path is None):
                return cons(None, "bench/verify/alien_opt_rules.lean not found (required for --verify --opt)")
            else:
                rules_toks = xac_lean_scan_tokens(read_file(rules_path))
                rules_thms = al_at(rules_toks, 1)
                rules_forb = al_at(rules_toks, 2)
                rules_mod = al_at(rules_toks, 3)
                if (not (rules_forb is None)):
                    return cons(None, ("alien_opt_rules.lean contains forbidden token (" + head(rules_forb) + ")"))
                elif ((not al_equal(rules_mod, "AlienOptRules")) or (rules_thms is None)):
                    return cons(None, ("alien_opt_rules.lean missing AlienOptRules theorems (mod=" + rules_mod + ")"))
                else:
                    rules_dir = xac_dirname(rules_path)
                    olean_path = xac_path_join(opt_dir, "alien_opt_rules.olean")
                    ex_r = sys_exec([lean_exe, "-R", rules_dir, "-o", olean_path, rules_path], "")
                    rc_r = nth(0, ex_r)
                    out_r = nth(1, ex_r)
                    err_r = nth(2, ex_r)
                    full_r = (out_r + "\n" + err_r)
                    bt_sorry = ("uses " + bytes_byte(96) + "sorry" + bytes_byte(96))
                    if ((not al_num_eq(rc_r, 0)) or (not al_truthy(xac_regular_file_p(olean_path)))):
                        return cons(None, xac_pick_lean_err_msg(out_r, err_r, "Lean 4 compilation of alien_opt_rules.lean failed"))
                    elif (al_truthy(xac_str_contains_p(full_r, "sorryAx")) or
                        al_truthy(xac_str_contains_p(full_r, "uses 'sorry'")) or
                        al_truthy(xac_str_contains_p(full_r, bt_sorry))):
                        return cons(None, "alien_opt_rules.lean output references sorryAx/sorry")
                    elif al_truthy(xac_has_lean_warning_p(full_r)):
                        return cons(None, xac_pick_lean_err_msg(out_r, err_r, "alien_opt_rules.lean emitted a Lean 4 warning"))
                    else:
                        return xac_let_ok_with(e(cons(None, ("alien_opt_rules.lean axiom check failed: " + e))), (_rules(xac_verify_axioms_output(full_r, rules_mod, rules_thms)))(), (
                            lambda ex_c:
                                (
                                    lambda rc_c:
                                        (
                                            lambda out_c:
                                                (
                                                    lambda err_c:
                                                        (
                                                            lambda full_c:
                                                                (cons(
                                                                    None,
                                                                    xac_pick_lean_err_msg(out_c, err_c, "Lean 4 kernel verification of alien-opt certificate failed")
                                                                ) if (not al_num_eq(rc_c, 0)) else (cons(None, "alien-opt Lean certificate output references sorryAx/sorry") if (al_truthy(xac_str_contains_p(full_c, "sorryAx")) or
                                                                    al_truthy(xac_str_contains_p(full_c, "uses 'sorry'")) or
                                                                    al_truthy(xac_str_contains_p(full_c, bt_sorry))) else (cons(
                                                                    None,
                                                                    xac_pick_lean_err_msg(out_c, err_c, "alien-opt Lean certificate emitted a Lean 4 warning")
                                                                ) if al_truthy(xac_has_lean_warning_p(full_c)) else xac_let_ok_with(e(cons(None, ("alien-opt certificate axiom check failed: " + e))), (_ax(xac_verify_axioms_output(full_c, mod_name, thm_names)))(), cons(True, thm_cnt)))))
                                                        )((out_c + "\n" + err_c))
                                                )(nth(2, ex_c))
                                        )(nth(1, ex_c))
                                )(nth(0, ex_c))
                        )(sys_exec(["/usr/bin/env", ("LEAN_PATH=" + opt_dir), lean_exe, cert_path], "")))

# Fingerprint the verified source with SHA-256 and print the --verify success report in JSON or text format.
# !caps: (!io !fs !exec)
def xac_emit_verify_ok(opts: XacOpts, path: str, source: str, contracts: int, theorems: int, opt_thms: int, lean_lines: int, t0: int) -> int:
    hash_line = xac_macro_digest(read_file(source))
    ms = xac_format_ms((sys_time_ns() - t0))
    if (al_len(hash_line) < 64):
        return xac_err_opts(opts, "verify", "could not fingerprint checked source", 1, t0)
    else:
        digest = al_sub(hash_line, 0, 64)
        if al_truthy(opts.get("json")):
            print(
                bytes_concat(
                    [
                        "{\"ok\":true,\"stage\":\"verify\",\"file\":",
                        xac_json_str(path),
                        ",\"source_sha256\":",
                        xac_json_str(digest),
                        ",\"optimized_contracts_checked\":",
                        ("true" if al_truthy(opts.get("opt")) else "false"),
                        ",\"pure\":true,\"caps\":\"none\",\"lean_exit\":0,\"contracts\":",
                        str(contracts),
                        ",\"theorems\":",
                        str(theorems),
                        ((",\"opt_theorems\":" + str(opt_thms)) if (opt_thms > 0) else ""),
                        ",\"sorry\":0,\"lean_lines\":",
                        str(lean_lines),
                        ",\"ms\":",
                        ms,
                        "}"
                    ]
                )
            )
        else:
            print(("[VERIFIED] " + path + " (SHA-256 " + digest + ")" + ": pure --caps none OK, Lean 4 kernel exit=0" + ", contracts=" + str(contracts) + ", theorems=" + str(theorems) + ((", opt_theorems=" + str(opt_thms)) if (opt_thms > 0) else "") + ", sorry=0 (" + str(lean_lines) + " lines) in " + ms + " ms"))
        return 0

# Extract the (module-helper-pruned) source via alien-lean, check forbidden tokens and theorem counts, append #print axioms, and run the Lean 4 kernel.
# !caps: (!io !fs !exec !try)
def xac_verify_lean_kernel(opts: XacOpts, file_p: str, lean_bin: str, lean_exe: str, work_src: str, contracts_cnt: int, laws_cnt: int, opt_thms: int, t0: int, emit_ok: bool) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), lean_dir(xac_mktemp_dir("xa_ver_lean"))(), (
        lambda tmp_lean:
            (
                lambda pr:
                    (
                        lambda ex_gen:
                            (
                                lambda rc_gen:
                                    (
                                        lambda out_gen:
                                            (
                                                lambda err_gen:
                                                    (
                                                        (xac_rm_temp_dir(lean_dir), xac_err_opts(opts, "verify", xac_pick_err_msg(out_gen, err_gen, "alien-lean failed"), (1 if al_num_eq(rc_gen, 0) else xac_norm_rc(rc_gen)), t0))[-1]
                                                        if ((not al_num_eq(rc_gen, 0)) or (not al_truthy(xac_regular_file_p(tmp_lean))))
                                                        else (
                                                            lambda lean_txt:
                                                                (
                                                                    lambda toks:
                                                                        (
                                                                            lambda thm_names:
                                                                                (
                                                                                    lambda theorems:
                                                                                        (
                                                                                            lambda spec_theorems:
                                                                                                (
                                                                                                    lambda law_theorems:
                                                                                                        (
                                                                                                            lambda spec_law_theorems:
                                                                                                                (
                                                                                                                    lambda forb:
                                                                                                                        (
                                                                                                                            lambda mod_name:
                                                                                                                                (
                                                                                                                                    lambda lean_lines:
                                                                                                                                        ((xac_rm_temp_dir(lean_dir), xac_err_opts(opts, "verify", ("Lean proof contains forbidden construct (" + head(forb) + "): sorry/admit/sorryAx/axiom/opaque/unsafe/implemented_by/extern/partial/native_decide are disallowed"), 1, t0))[-1] if (not (forb is None)) else ((xac_rm_temp_dir(lean_dir), xac_err_opts(opts, "verify", ("Lean proof count (" + str(spec_theorems) + ") < declared contracts (" + str(contracts_cnt) + ")"), 1, t0))[-1] if (spec_theorems < contracts_cnt) else ((xac_rm_temp_dir(lean_dir), xac_err_opts(opts, "verify", ("Lean law proof count (" + str(law_theorems) + ") < declared laws (" + str(laws_cnt) + ")"), 1, t0))[-1] if (law_theorems < laws_cnt) else ((xac_rm_temp_dir(lean_dir), xac_err_opts(opts, "verify", ("Lean spec+law proof count (" + str(spec_law_theorems) + ") < declared contracts + laws (" + str((contracts_cnt + laws_cnt)) + ")"), 1, t0))[-1] if (spec_law_theorems < (contracts_cnt + laws_cnt)) else ((
                                                                                                                                            (
                                                                                                                                                lambda ax_cmds:
                                                                                                                                                    write_file(tmp_lean, (lean_txt + "\n" + ax_cmds))
                                                                                                                                            )(xac_build_print_axioms_loop(mod_name, thm_names, None))
                                                                                                                                            if (not (thm_names is None))
                                                                                                                                            else None
                                                                                                                                        ), (
                                                                                                                                            lambda ex_k:
                                                                                                                                                (
                                                                                                                                                    lambda rc_k:
                                                                                                                                                        (
                                                                                                                                                            lambda out_k:
                                                                                                                                                                (
                                                                                                                                                                    lambda err_k:
                                                                                                                                                                        (xac_rm_temp_dir(lean_dir), (
                                                                                                                                                                            xac_err_opts(opts, "verify", xac_pick_lean_err_msg(out_k, err_k, "Lean 4 kernel verification failed"), xac_norm_rc(rc_k), t0)
                                                                                                                                                                            if (not al_num_eq(rc_k, 0))
                                                                                                                                                                            else (
                                                                                                                                                                                lambda bt_sorry, full_k:
                                                                                                                                                                                    (xac_err_opts(opts, "verify", "Lean 4 verification output references sorryAx/sorry", 1, t0) if (al_truthy(xac_str_contains_p(full_k, "sorryAx")) or
                                                                                                                                                                                        al_truthy(xac_str_contains_p(full_k, "uses 'sorry'")) or
                                                                                                                                                                                        al_truthy(xac_str_contains_p(full_k, bt_sorry))) else (xac_err_opts(opts, "verify", xac_pick_lean_err_msg(out_k, err_k, "Lean 4 verification emitted a warning"), 1, t0) if al_truthy(xac_has_lean_warning_p(full_k)) else xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), (_ax(xac_verify_axioms_output(full_k, mod_name, thm_names)))(), (
                                                                                                                                                                                        xac_emit_verify_ok(opts, file_p, work_src, contracts_cnt, theorems, opt_thms, lean_lines, t0)
                                                                                                                                                                                        if al_truthy(emit_ok)
                                                                                                                                                                                        else 0
                                                                                                                                                                                    ))))
                                                                                                                                                                            )(("uses " + bytes_byte(96) + "sorry" + bytes_byte(96)), (out_k + "\n" + err_k))
                                                                                                                                                                        ))[-1]
                                                                                                                                                                )(nth(2, ex_k))
                                                                                                                                                        )(nth(1, ex_k))
                                                                                                                                                )(nth(0, ex_k))
                                                                                                                                        )(sys_exec([lean_exe, tmp_lean], "")))[-1]))))
                                                                                                                                )(xac_count_lines(lean_txt))
                                                                                                                        )(al_at(toks, 3))
                                                                                                                )(al_at(toks, 2))
                                                                                                        )(xac_count_spec_or_law_thms(thm_names, 0))
                                                                                                )(xac_count_law_thms(thm_names, 0))
                                                                                        )(xac_count_spec_thms(thm_names, 0))
                                                                                )(xac_count_user_thms(thm_names, 0))
                                                                        )(al_at(toks, 1))
                                                                )(xac_lean_scan_tokens(lean_txt))
                                                        )(read_file(tmp_lean))
                                                    )
                                            )(nth(2, ex_gen))
                                    )(nth(1, ex_gen))
                            )(nth(0, ex_gen))
                    )((
                            sys_exec([lean_bin, "--file", tail(pr), "--out", tmp_lean, "--stats"], "")
                            if al_truthy(head(pr))
                            else [1, "", tail(pr)]
                        ))
            )(xac_prune_verify_file(work_src, lean_dir, "lean_input"))
    )(xac_path_join(lean_dir, "verify.lean")))

# Project out proof laws, pure-compile with --caps none, and run Lean 4 kernel verification on a snapshot.
# !caps: (!io !fs !exec !try)
def xac_verify_file(opts: XacOpts, compiler: str, lean_bin: str, lean_exe: str, source: str, label: str, dir: str, contracts_cnt: int, opt_thms: int, t0: int, emit_ok: bool) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), (runtime_source(xac_verify_runtime_source(source, dir)))(), (
        lambda tmp_bin:
            (
                lambda opts_pure:
                    (
                        lambda _:
                            (
                                lambda ex:
                                    (
                                        lambda rc:
                                            (
                                                xac_err_opts(opts, "verify", xac_pick_err_msg(head(tail(ex)), nth(2, ex), "pure compilation failed"), (1 if al_num_eq(rc, 0) else xac_norm_rc(rc)), t0)
                                                if ((not al_num_eq(rc, 0)) or (not al_truthy(xac_regular_file_p(tmp_bin))))
                                                else xac_verify_lean_kernel(opts, label, lean_bin, lean_exe, source, contracts_cnt, tail(runtime_source), opt_thms, t0, emit_ok)
                                            )
                                    )(head(ex))
                            )(xac_run_elf_compile(opts_pure, compiler, tmp_bin))
                    )(xac_safe_unlink(tmp_bin))
            )(map_del(map_put(map_put(opts, "caps", "none"), "file", head(runtime_source)), "manifest"))
    )(xac_path_join(dir, "verify_bin")))

# Snapshot input source, count contracts, and run --verify (certifying alien-opt + both optimized and original snapshots if --opt).
# !caps: (!io !fs !exec !try)
def xac_verify_snapshot(opts: XacOpts, self_dir: str, compiler: str, lean_bin: str, lean_exe: str, src_file: str, orig_label: str, dir: str, t0: int) -> int:
    source = xac_path_join(dir, "source.aln")
    _ = write_file(source, read_file(src_file))
    return xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), contracts_cnt(xac_count_contracts_file(source))(), (
        xac_verify_file(opts, compiler, lean_bin, lean_exe, source, orig_label, dir, contracts_cnt, 0, t0, True)
        if (opts.get("opt") is None)
        else xac_let_ok_with(e(xac_err_opts(opts, "verify", e, 1, t0)), (opt_info(xac_run_opt_for_verify(opts, self_dir, source)))(), (
            lambda opt_pair, opt_rw:
                xac_let_ok_with(e((xac_cleanup_opt_pair(opt_pair), xac_err_opts(opts, "verify", e, 1, t0))[-1]), (opt_thms(xac_verify_opt_cert(lean_exe, head(opt_pair), self_dir, opt_rw)))(), (
                    lambda rc:
                        (xac_cleanup_opt_pair(opt_pair), (
                            xac_verify_file(opts, compiler, lean_bin, lean_exe, source, orig_label, dir, contracts_cnt, opt_thms, t0, True)
                            if al_num_eq(rc, 0)
                            else rc
                        ))[-1]
                )(xac_verify_file(opts, compiler, lean_bin, lean_exe, tail(opt_pair), orig_label, dir, contracts_cnt, opt_thms, t0, None)))
        )(al_at(opt_info, 0), al_at(opt_info, 1)))
    ))

# Run alien-opt for --verify-native --opt and independently prove equivalence via alien-verify --equiv-orig.
# !caps: (!io !fs !exec !try)
def xac_run_opt_for_verify_native(opts: XacOpts, self_dir: str, verify_bin: str, src_path: str) -> XacResult[Any]:
    if (not (opts.get("opt-laws") is None)):
        return cons(
            None,
            "--verify-native --opt does not allow --opt-laws (custom uncertified rewrite laws are disallowed)"
        )
    else:
        return xac_let_ok((opt_bin(xac_resolve_opt_bin(opts, self_dir)))(tmp_dir(xac_mktemp_dir("xa_cli_optn"))), (
            lambda tmp_opt:
                (
                    lambda snap_opt:
                        (
                            lambda want_stats:
                                (
                                    lambda cmd:
                                        (
                                            lambda ex:
                                                (
                                                    lambda rc:
                                                        (
                                                            lambda out:
                                                                (
                                                                    lambda err:
                                                                        (
                                                                            (xac_rm_temp_dir(tmp_dir), (xac_forward_io(out, err) if (opts.get("json") is None) else None), cons(
                                                                                None,
                                                                                (
                                                                                    xac_pick_err_msg(out, err, "alien-opt proof-carrying optimization failed")
                                                                                    if al_truthy(opts.get("json"))
                                                                                    else "alien-opt proof-carrying optimization failed"
                                                                                )
                                                                            ))[-1]
                                                                            if ((not al_num_eq(rc, 0)) or
                                                                                (not al_truthy(xac_regular_file_p(tmp_opt))) or
                                                                                al_truthy(xac_symlink_p(tmp_opt)))
                                                                            else (
                                                                                lambda _snap:
                                                                                    (
                                                                                        lambda _unlk:
                                                                                            (
                                                                                                lambda combined:
                                                                                                    (
                                                                                                        lambda rw:
                                                                                                            (
                                                                                                                lambda vf:
                                                                                                                    (
                                                                                                                        (xac_rm_temp_dir(tmp_dir), cons(
                                                                                                                            None,
                                                                                                                            ("alien-opt rewrite verification failed (rewritten=" + ("missing" if (rw is None) else str(rw)) + ", verified=" + ("missing" if (vf is None) else str(vf)) + ")")
                                                                                                                        ))[-1]
                                                                                                                        if ((rw is None) or (vf is None) or (not al_num_eq(rw, vf)))
                                                                                                                        else (
                                                                                                                            lambda ex_eq:
                                                                                                                                (
                                                                                                                                    lambda rc_eq:
                                                                                                                                        (
                                                                                                                                            lambda out_eq:
                                                                                                                                                (
                                                                                                                                                    lambda err_eq:
                                                                                                                                                        (
                                                                                                                                                            lambda comb_eq:
                                                                                                                                                                (
                                                                                                                                                                    lambda eq_rw:
                                                                                                                                                                        (
                                                                                                                                                                            lambda eq_certs:
                                                                                                                                                                                ((xac_rm_temp_dir(tmp_dir), cons(None, xac_pick_err_msg(out_eq, err_eq, "alien-verify optimizer equivalence proof failed")))[-1] if ((not al_num_eq(rc_eq, 0)) or (eq_rw is None) or (eq_certs is None)) else ((xac_rm_temp_dir(tmp_dir), cons(
                                                                                                                                                                                    None,
                                                                                                                                                                                    ("alien-opt rewrite count mismatch (opt reported rewritten=" + str(rw) + ", verifier observed rewritten=" + str(eq_rw) + ")")
                                                                                                                                                                                ))[-1] if (not al_num_eq(rw, eq_rw)) else ((xac_rm_temp_dir(tmp_dir), cons(None, "alien-verify optimizer equivalence produced 0 kernel certificates for rewritten defuns"))[-1] if ((eq_rw > 0) and al_num_eq(eq_certs, 0)) else ((
                                                                                                                                                                                    (xac_write_stdout(out), xac_write_stderr(err))[-1]
                                                                                                                                                                                    if (al_truthy(want_stats) and (opts.get("json") is None))
                                                                                                                                                                                    else None
                                                                                                                                                                                ), cons(True, [cons(tmp_dir, snap_opt), eq_rw, eq_certs]))[-1])))
                                                                                                                                                                        )(xac_extract_stat_uint_last(comb_eq, "kernel_certs="))
                                                                                                                                                                )(xac_extract_stat_uint_last(comb_eq, "rewritten="))
                                                                                                                                                        )((out_eq + "\n" + err_eq))
                                                                                                                                                )(nth(2, ex_eq))
                                                                                                                                        )(nth(1, ex_eq))
                                                                                                                                )(nth(0, ex_eq))
                                                                                                                        )(sys_exec([verify_bin, "--equiv-orig", src_path, "--file", snap_opt, "--stats"], ""))
                                                                                                                    )
                                                                                                            )(xac_extract_stat_uint_last(combined, "verified="))
                                                                                                    )(xac_extract_stat_uint_last(combined, "rewritten="))
                                                                                            )((out + "\n" + err))
                                                                                    )(xac_safe_unlink(tmp_opt))
                                                                            )(write_file(snap_opt, read_file(tmp_opt)))
                                                                        )
                                                                )(nth(2, ex))
                                                        )(nth(1, ex))
                                                )(nth(0, ex))
                                        )(sys_exec(cmd, ""))
                                )([opt_bin, "--file", src_path, "--out", tmp_opt, "--stats"])
                        )(opts.get("opt-stats"))
                )(xac_path_join(tmp_dir, "opt_snap.aln"))
        )(xac_path_join(tmp_dir, "opt.aln")))

# Fingerprint the verified source with SHA-256 and print the --verify-native success report in JSON or text format.
# !caps: (!io !fs !exec)
def xac_emit_verify_native_ok(opts: XacOpts, path: str, source: str, contracts: int, specs: int, laws: int, vcs: int, certs: int, opt_rw: int, opt_certs: int, t0: int) -> int:
    hash_line = xac_macro_digest(read_file(source))
    ms = xac_format_ms((sys_time_ns() - t0))
    if (al_len(hash_line) < 64):
        return xac_err_opts(opts, "verify-native", "could not fingerprint checked source", 1, t0)
    else:
        digest = al_sub(hash_line, 0, 64)
        if al_truthy(opts.get("json")):
            print(
                bytes_concat(
                    [
                        "{\"ok\":true,\"stage\":\"verify-native\",\"backend\":\"native\",\"file\":",
                        xac_json_str(path),
                        ",\"source_sha256\":",
                        xac_json_str(digest),
                        ",\"optimized_contracts_checked\":",
                        ("true" if al_truthy(opts.get("opt")) else "false"),
                        ",\"pure\":true,\"caps\":\"none\",\"contracts\":",
                        str(contracts),
                        ",\"specs\":",
                        str(specs),
                        ",\"laws\":",
                        str(laws),
                        ",\"vcs\":",
                        str(vcs),
                        ",\"kernel_certs\":",
                        str(certs),
                        ((",\"opt_rewrites_verified\":" + str(opt_rw)) if (opt_rw > 0) else ""),
                        (
                            (",\"opt_equiv_verified\":true,\"opt_equiv_certs\":" + str(opt_certs))
                            if al_truthy(opts.get("opt"))
                            else ""
                        ),
                        ",\"ms\":",
                        ms,
                        "}"
                    ]
                )
            )
        else:
            print(("[VERIFIED-NATIVE] " + path + " (SHA-256 " + digest + ")" + ": pure --caps none OK, native kernel exit=0" + ", contracts=" + str(contracts) + ", specs=" + str(specs) + ", laws=" + str(laws) + ", vcs=" + str(vcs) + ", kernel_certs=" + str(certs) + ((", opt_verified=" + str(opt_rw)) if (opt_rw > 0) else "") + ((", opt_equiv_certs=" + str(opt_certs)) if al_truthy(opts.get("opt")) else "") + " in " + ms + " ms"))
        return 0

# Pure-compile projected runtime source with --caps none and invoke alien-verify on the module-helper-pruned source, checking spec/law/VC/cert counts.
# !caps: (!io !fs !exec !try)
def xac_verify_native_file(opts: XacOpts, compiler: str, verify_bin: str, source: str, label: str, dir: str, contracts_cnt: int, laws_cnt: int, opt_rw: int, opt_certs: int, t0: int, emit_ok: bool) -> int:
    return xac_let_ok_with(e(xac_err_opts(opts, "verify-native", e, 1, t0)), (runtime_source(xac_verify_runtime_source(source, dir)))(), (
        lambda tmp_bin:
            (
                lambda opts_pure:
                    (
                        lambda _:
                            (
                                lambda ex:
                                    (
                                        lambda rc:
                                            (
                                                xac_err_opts(opts, "verify-native", xac_pick_err_msg(head(tail(ex)), nth(2, ex), "pure compilation failed"), (1 if al_num_eq(rc, 0) else xac_norm_rc(rc)), t0)
                                                if ((not al_num_eq(rc, 0)) or (not al_truthy(xac_regular_file_p(tmp_bin))))
                                                else (
                                                    lambda pr:
                                                        (
                                                            lambda ex_v:
                                                                (
                                                                    lambda rc_v:
                                                                        (
                                                                            lambda out_v:
                                                                                (
                                                                                    lambda err_v:
                                                                                        (
                                                                                            xac_err_opts(opts, "verify-native", xac_pick_err_msg(out_v, err_v, "alien-verify failed"), xac_norm_rc(rc_v), t0)
                                                                                            if (not al_num_eq(rc_v, 0))
                                                                                            else (
                                                                                                lambda combined:
                                                                                                    (
                                                                                                        lambda specs:
                                                                                                            (
                                                                                                                lambda laws:
                                                                                                                    (
                                                                                                                        lambda vcs:
                                                                                                                            (
                                                                                                                                lambda certs:
                                                                                                                                    (xac_err_opts(opts, "verify-native", "alien-verify did not emit verifiable stats", 1, t0) if ((specs is None) or (laws is None) or (vcs is None) or (certs is None)) else (xac_err_opts(opts, "verify-native", ("native verifier spec count (" + str(specs) + ") < declared contracts (" + str(contracts_cnt) + ")"), 1, t0) if (specs < contracts_cnt) else (xac_err_opts(opts, "verify-native", ("native verifier law count (" + str(laws) + ") < declared laws (" + str(laws_cnt) + ")"), 1, t0) if (laws < laws_cnt) else (xac_emit_verify_native_ok(opts, label, source, contracts_cnt, specs, laws, vcs, certs, opt_rw, opt_certs, t0) if al_truthy(emit_ok) else 0))))
                                                                                                                            )(xac_extract_stat_uint(combined, "kernel_certs="))
                                                                                                                    )(xac_extract_stat_uint(combined, "vcs="))
                                                                                                            )(xac_extract_stat_uint(combined, "laws="))
                                                                                                    )(xac_extract_stat_uint(combined, "specs="))
                                                                                            )((out_v + "\n" + err_v))
                                                                                        )
                                                                                )(nth(2, ex_v))
                                                                        )(nth(1, ex_v))
                                                                )(nth(0, ex_v))
                                                        )((
                                                                sys_exec([verify_bin, "--file", tail(pr), "--stats"], "")
                                                                if al_truthy(head(pr))
                                                                else [1, "", tail(pr)]
                                                            ))
                                                )(xac_prune_verify_file(source, dir, "native_input"))
                                            )
                                    )(head(ex))
                            )(xac_run_elf_compile(opts_pure, compiler, tmp_bin))
                    )(xac_safe_unlink(tmp_bin))
            )(map_del(map_put(map_put(opts, "caps", "none"), "file", head(runtime_source)), "manifest"))
    )(xac_path_join(dir, "verify_native_bin")))

# Snapshot input source, count specs/laws, and run native certification (verifying both optimized and original when --opt is set).
# !caps: (!io !fs !exec !try)
def xac_verify_native_snapshot(opts: XacOpts, self_dir: str, compiler: str, verify_bin: str, src_file: str, orig_label: str, dir: str, t0: int) -> int:
    source = xac_path_join(dir, "source.aln")
    _ = write_file(source, read_file(src_file))
    return xac_let_ok_with(e(xac_err_opts(opts, "verify-native", e, 1, t0)), counts(xac_count_native_specs_and_laws_file(source))(), (
        lambda contracts_cnt, laws_cnt:
            (
                xac_verify_native_file(opts, compiler, verify_bin, source, orig_label, dir, contracts_cnt, laws_cnt, 0, 0, t0, True)
                if (opts.get("opt") is None)
                else xac_let_ok_with(e(xac_err_opts(opts, "verify-native", e, 1, t0)), (opt_info(xac_run_opt_for_verify_native(opts, self_dir, verify_bin, source)))(), (
                    lambda opt_pair:
                        (
                            lambda opt_rw:
                                (
                                    lambda opt_certs:
                                        (
                                            lambda rc:
                                                (xac_cleanup_opt_pair(opt_pair), (
                                                    xac_verify_native_file(opts, compiler, verify_bin, source, orig_label, dir, contracts_cnt, laws_cnt, opt_rw, opt_certs, t0, True)
                                                    if al_num_eq(rc, 0)
                                                    else rc
                                                ))[-1]
                                        )(xac_verify_native_file(opts, compiler, verify_bin, tail(opt_pair), orig_label, dir, contracts_cnt, laws_cnt, opt_rw, opt_certs, t0, None))
                                )(al_at(opt_info, 2))
                        )(al_at(opt_info, 1))
                )(al_at(opt_info, 0)))
            )
    )(head(counts), tail(counts)))

# Whitelist option keys permitted alongside --verify-native.
def xac_verify_native_allowed_key_p(k: str) -> bool:
    return (
        al_equal(k, "lean-out-flag") or
        (
            al_equal(k, "verify-native") or
            (
                al_equal(k, "verify") or
                (
                    al_equal(k, "native") or
                    (
                        al_equal(k, "file") or
                        (
                            al_equal(k, "orig-file") or
                            (
                                al_equal(k, "caps") or
                                (
                                    al_equal(k, "opt") or
                                    (
                                        al_equal(k, "opt-bin") or
                                        (
                                            al_equal(k, "opt-stats") or
                                            (
                                                al_equal(k, "verify-bin") or
                                                (
                                                    al_equal(k, "compiler") or
                                                    (
                                                        al_equal(k, "lib-dir") or
                                                        (
                                                            al_equal(k, "no-macro-cache") or
                                                            (
                                                                al_equal(k, "json") or
                                                                (al_equal(k, "o2") or (al_equal(k, "o1-set") or al_equal(k, "strict-types")))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Find the first active CLI option key incompatible with --verify-native.
def xac_verify_native_bad_key(ks: XacStrList, opts: XacOpts) -> Any:
    return xac_find_bad_opt_key(ks, opts, xac_verify_native_allowed_key_p)

# Validate that --verify-native is not combined with disallowed laws, manifests, capabilities, or flags.
def xac_verify_native_conflict_err(opts: XacOpts) -> Any:
    if al_truthy(opts.get("no-typecheck")):
        return "--verify-native cannot be combined with --no-typecheck (formal verification requires full static type checking)"
    elif al_truthy(opts.get("opt-laws")):
        return "--verify-native requires built-in optimizer laws"
    elif (not (opts.get("manifest") is None)):
        return "--verify-native does not support --aln-manifest (use --file <path>)"
    elif ((not (opts.get("caps") is None)) and (not al_equal(opts.get("caps"), "none"))):
        return "--verify-native requires --caps none (or omit --caps)"
    elif ((opts.get("opt") is None) and
        ((not (opts.get("opt-bin") is None)) or al_truthy(opts.get("opt-stats")))):
        return "--verify-native: --opt-bin and --opt-stats require --opt"
    else:
        badk = xac_verify_native_bad_key(map_keys(opts), opts)
        if (badk is None):
            return None
        else:
            return ("--verify-native cannot be combined with " + xac_flag_for_key(opts, badk))

# Handle --verify-native / --verify --native: bundle imports, expand macros, resolve tools, and verify in a temp dir.
# !caps: (!io !fs !exec !try)
def xac_do_verify_native(opts: XacOpts, self_dir: str, t0: int) -> int:
    file_p = opts.get("file")
    conf_err = xac_verify_native_conflict_err(opts)
    if (not (conf_err is None)):
        return xac_err_opts(opts, "verify-native", conf_err, 1, t0)
    elif (file_p is None):
        return xac_err_opts(opts, "verify-native", "--verify-native requires --file <path>", 1, t0)
    elif (not al_truthy(xac_regular_file_p(file_p))):
        return xac_err_opts(opts, "verify-native", ("input file not found: " + file_p), 1, t0)
    else:
        return xac_let_tagged(e(xac_err_opts(opts, "verify-native", e, 1, t0)), sym("bundled"), work_src0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e((xac_cleanup_bundle(bpair), xac_err_opts(opts, "verify-native", e, 1, t0))[-1]), sym("expanded"), work_src, mpair, xac_maybe_expand_macros(opts, self_dir, work_src0, bpair), xac_let_ok_with(e((xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts, "verify-native", e, 1, t0))[-1]), (compiler(xac_resolve_compiler(opts, self_dir)))(
            verify_bin(xac_resolve_verify_bin(opts, self_dir)),
            td(xac_mktemp_dir("xa_verify_nat"))
        ), (
            lambda rc:
                (xac_rm_temp_dir(td), xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
        )(xac_verify_native_snapshot(opts, self_dir, compiler, verify_bin, work_src, xac_orig_label(opts, "file"), td, t0)))))

# Handle --verify: route --native to alien-verify, otherwise validate flags, locate Lean 4, and run full Lean kernel verification.
# !caps: (!io !fs !exec !try)
def xac_do_verify(opts: XacOpts, self_dir: str, t0: int) -> int:
    if al_truthy(opts.get("native")):
        return xac_do_verify_native(opts, self_dir, t0)
    else:
        file_p = opts.get("file")
        if al_truthy(opts.get("no-typecheck")):
            return xac_err_opts(opts, "verify", "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)", 1, t0)
        elif (not (opts.get("manifest") is None)):
            return xac_err_opts(opts, "verify", "--verify does not support --aln-manifest (use --file <path>)", 1, t0)
        elif (file_p is None):
            return xac_err_opts(opts, "verify", "--verify requires --file <path>", 1, t0)
        elif (not al_truthy(xac_regular_file_p(file_p))):
            return xac_err_opts(opts, "verify", ("input file not found: " + file_p), 1, t0)
        elif al_truthy(xac_non_x64_target_p(opts)):
            return xac_err_opts(opts, "verify", ("--verify does not support --target " + opts.get("target")), 1, t0)
        elif (not (opts.get("xao-cache") is None)):
            return xac_err_opts(opts, "verify", "--verify does not support --xao-cache", 1, t0)
        elif ((not (opts.get("caps") is None)) and (not al_equal(opts.get("caps"), "none"))):
            return xac_err_opts(opts, "verify", "--verify requires --caps none (or omit --caps)", 1, t0)
        elif al_truthy(opts.get("opt-laws")):
            return xac_err_opts(opts, "verify", "--verify requires built-in optimizer laws", 1, t0)
        else:
            return xac_let_tagged(e(xac_err_opts(opts, "verify", e, 1, t0)), sym("bundled"), work_src0, bpair, xac_prepare_bundled_file(opts, file_p, self_dir), xac_let_tagged(e((xac_cleanup_bundle(bpair), xac_err_opts(opts, "verify", e, 1, t0))[-1]), sym("expanded"), work_src, mpair, xac_maybe_expand_macros(opts, self_dir, work_src0, bpair), xac_let_ok_with(e((xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts, "verify", e, 1, t0))[-1]), (compiler(xac_resolve_compiler(opts, self_dir)))(lean_bin(xac_resolve_lean_bin(opts, self_dir))), (
                lambda lean_exe:
                    (
                        (xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts, "verify", "Lean 4 binary not found on PATH or $HOME/.local/lean4/bin/lean", 1, t0))[-1]
                        if (lean_exe is None)
                        else xac_let_ok_with(e((xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), xac_err_opts(opts, "verify", e, 1, t0))[-1]), td(xac_mktemp_dir("xa_verify"))(), (
                            lambda rc:
                                (xac_rm_temp_dir(td), xac_cleanup_mac(mpair), xac_cleanup_bundle(bpair), rc)[-1]
                        )(xac_verify_snapshot(opts, self_dir, compiler, lean_bin, lean_exe, work_src, xac_orig_label(opts, "file"), td, t0)))
                    )
            )(xac_probe_lean_exe()))))

# Return the 16 MiB cap enforced when snapshotting non-regular stream inputs (pipes, FIFOs, /dev/fd).
def xac_input_cap() -> int:
    return 16777216

# Check whether a string is a 1..9-digit ASCII decimal file descriptor number.
def xac_all_digits_p(s: str) -> bool:
    return (
        (xac_all_digits_loop(s, 0, al_len(s)) if (al_len(s) <= 9) else None)
        if (al_len(s) > 0)
        else None
    )

# Tail-recursively verify every byte in a string is an ASCII digit ('0'..'9').
def xac_all_digits_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xac_all_digits_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Test whether string s starts with literal prefix pfx.
def xac_has_prefix_p(s: str, pfx: str) -> bool:
    return (al_bool((al_len(s) >= al_len(pfx))) and al_equal(al_sub(s, 0, al_len(pfx)), pfx))

# Return (fd-or-nil . stat-or-nil) for p so callers can reuse the sys-stat tuple on ordinary regular files.
# local
# !caps: (!fs-ro !try)
def xac_stream_fd_with_stat(p: str) -> tuple[Any, Any]:
    if al_equal(p, "/dev/stdin"):
        return cons("0", None)
    elif (al_truthy(xac_has_prefix_p(p, "/dev/fd/")) and
        al_truthy(xac_all_digits_p(al_sub(p, 8, al_len(p))))):
        return cons(al_sub(p, 8, al_len(p)), None)
    elif (al_truthy(xac_has_prefix_p(p, "/proc/self/fd/")) and
        al_truthy(xac_all_digits_p(al_sub(p, 14, al_len(p))))):
        return cons(al_sub(p, 14, al_len(p)), None)
    else:
        st = xac_try_stat(p)
        if ((not (st is None)) and
            (not al_truthy(nth(3, st))) and
            al_truthy((
                lambda ty:
                    (
                        al_bool(al_num_eq(ty, 4096)) or
                        (al_bool(al_num_eq(ty, 8192)) or al_bool(al_num_eq(ty, 49152)))
                    )
            )((nth(2, st) & 61440)))):
            return cons("", st)
        else:
            return cons(None, st)

# Returns the fd number string for fd-style paths, "" for other stream
# paths (FIFO, char device, socket), nil for ordinary paths.
# !caps: (!fs-ro !try)
def xac_stream_fd(p: str) -> Any:
    return head(xac_stream_fd_with_stat(p))

# fd paths are read through /proc/<our pid>/fd/N (the child sees its own fds
# on /dev/fd), everything is capped with head -c.
# !caps: !exec
def xac_read_stream(p: str, fdn: str) -> XacResult[str]:
    cap = xac_input_cap()
    script = (
        "exec /usr/bin/head -c \"$1\" \"/proc/$PPID/fd/$2\""
        if (al_len(fdn) > 0)
        else "exec /usr/bin/head -c \"$1\" -- \"$2\""
    )
    ex = sys_exec(
        ["/bin/sh", "-c", script, "_", str(al_wrap((cap + 1))), (fdn if (al_len(fdn) > 0) else p)],
        ""
    )
    out = nth(1, ex)
    if (not al_num_eq(nth(0, ex), 0)):
        return cons(None, ("cannot read input " + p + ": " + xac_trim(nth(2, ex))))
    elif (al_len(out) > cap):
        return cons(None, ("input " + p + " exceeds " + str(cap) + " byte limit"))
    else:
        return cons(True, out)

# -> (ok . #(opts tmpdir file-st)) | (nil . (msg . tmpdir))
# Snapshot any non-regular stream inputs referenced by the listed CLI option keys into private temp files,
# returning any cached stat tuple for ordinary --file paths separately so opts stays pure CLI flags.
# !caps: (!fs !exec !try)
def xac_mat_keys(keys: XacStrList, opts: XacOpts, td: Any) -> XacResult[Any]:
    return xac_mat_keys_seen(keys, opts, td, {}, None)

# seen: map from normalized stream key to snapshot path so each distinct stream is read once
# and shared by every option that names it (a pipe cannot be read twice).
# !caps: (!fs !exec !try)
def xac_mat_keys_seen(keys: XacStrList, opts: XacOpts, td: Any, seen: XacStrMap, file_st: Any) -> XacResult[Any]:
    if (keys is None):
        return cons(True, [opts, td, file_st])
    else:
        k = head(keys)
        p = opts.get(k)
        sres = (
            xac_stream_fd_with_stat(p)
            if ((not (p is None)) and stringp(p) and (al_len(p) > 0))
            else cons(None, None)
        )
        fdn = head(sres)
        st = tail(sres)
        if (fdn is None):
            fst1 = (st if (al_equal(k, "file") and (not (st is None))) else file_st)
            return xac_mat_keys_seen(tail(keys), opts, td, seen, fst1)
        elif (xac_seen_key(p, fdn) in seen):
            return xac_mat_keys_seen(tail(keys), xac_mat_note(k, p, map_put(opts, k, seen.get(xac_seen_key(p, fdn)))), td, seen, file_st)
        else:
            return xac_let_ok_with(e(cons(None, cons(e, td))), (bytes(xac_read_stream(p, fdn)))(dir((xac_mktemp_dir("xa_cli_in") if (td is None) else cons(True, td)))), (
                lambda dest:
                    (
                        lambda w:
                            (
                                xac_mat_keys_seen(tail(keys), xac_mat_note(k, p, map_put(opts, k, dest)), dir, map_put(seen, xac_seen_key(p, fdn), dest), file_st)
                                if al_eq(al_at(w, 0), sym("ok"))
                                else cons(None, cons(("cannot snapshot input " + p), dir))
                            )
                    )(xa_try((lambda : bytes_write_file(bytes, dest, 384))))
            )(xac_path_join(dir, (k + ".in"))))

# Remember the path the user typed (snapshot paths are temp files).
# Normalize a stream path or numeric fd into a deduplication key so pipes are never read twice.
def xac_seen_key(p: str, fdn: str) -> str:
    if (al_len(fdn) > 0):
        return ("fd:" + fdn)
    else:
        return p

# Record the original user-supplied path under 'orig-<key>' before replacing it with a temp snapshot path.
def xac_mat_note(k: str, p: str, opts: XacOpts) -> XacOpts:
    return map_put(opts, ("orig-" + k), p)

# Return the user's original path label for an option key, falling back to its current value.
def xac_orig_label(opts: XacOpts, k: str) -> Any:
    return al_map_get_or(opts, ("orig-" + k), opts.get(k))

# Whitelist option keys permitted alongside --fmt / --fmt-in-place / --fmt-check.
def xac_fmt_allowed_key_p(k: str) -> bool:
    return (
        al_equal(k, "lean-out-flag") or
        (
            al_equal(k, "fmt") or
            (
                al_equal(k, "fmt-in-place") or
                (
                    al_equal(k, "fmt-check") or
                    (
                        al_equal(k, "fmt-bin") or
                        (
                            al_equal(k, "no-letstar") or
                            (
                                al_equal(k, "no-thread") or
                                (
                                    al_equal(k, "no-cond") or
                                    (
                                        al_equal(k, "no-and") or
                                        (al_equal(k, "file") or (al_equal(k, "orig-file") or al_equal(k, "json")))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Convert an internal options map key back into its user-facing '--flag' spelling for error messages.
def xac_flag_for_key(opts: XacOpts, k: str) -> str:
    if al_equal(k, "lean-out"):
        return al_map_get_or(opts, "lean-out-flag", "--lean-out")
    elif al_equal(k, "aln-manifest"):
        return "--aln-manifest"
    elif al_equal(k, "link-libs-rev"):
        return "--link-lib"
    elif al_equal(k, "link-dirs-rev"):
        return "--link-dir"
    else:
        return ("--" + k)

# Find the first active CLI option key incompatible with --fmt mode.
def xac_fmt_bad_key(ks: XacStrList, opts: XacOpts) -> Any:
    return xac_find_bad_opt_key(ks, opts, xac_fmt_allowed_key_p)

# Reject formatter-only flags (--fmt-bin, --no-letstar/thread/cond/and) when --fmt is not enabled.
def xac_fmt_only_opt_err(opts: XacOpts) -> Any:
    if al_truthy(opts.get("fmt")):
        return None
    elif (not (opts.get("fmt-bin") is None)):
        return "--fmt-bin is only valid with --fmt/--fmt-in-place/--fmt-check"
    elif al_truthy(opts.get("no-letstar")):
        return "--no-letstar is only valid with --fmt/--fmt-in-place/--fmt-check"
    elif al_truthy(opts.get("no-thread")):
        return "--no-thread is only valid with --fmt/--fmt-in-place/--fmt-check"
    elif al_truthy(opts.get("no-cond")):
        return "--no-cond is only valid with --fmt/--fmt-in-place/--fmt-check"
    elif al_truthy(opts.get("no-and")):
        return "--no-and is only valid with --fmt/--fmt-in-place/--fmt-check"
    else:
        return None

# Reject mutually exclusive or incompatible flag combinations with --fmt mode.
def xac_fmt_conflict_err(opts: XacOpts) -> Any:
    if (al_truthy(opts.get("fmt-in-place")) and al_truthy(opts.get("fmt-check"))):
        return "--fmt-in-place and --fmt-check are mutually exclusive"
    elif al_truthy(opts.get("o1-set")):
        return "--fmt cannot be combined with -O1"
    elif (not (opts.get("manifest") is None)):
        return "--fmt cannot be combined with --aln-manifest (use --file <path>)"
    else:
        badk = xac_fmt_bad_key(map_keys(opts), opts)
        if (badk is None):
            return None
        else:
            return ("--fmt cannot be combined with " + xac_flag_for_key(opts, badk))

# Check for tool modes that bypass AOT compilation, even if a source input is present.
def xac_non_compile_mode_p(opts: XacOpts) -> bool:
    return al_or(
        opts.get("reader-self-test"),
        lambda: al_or(
            opts.get("verify"),
            lambda: al_or(
                opts.get("verify-native"),
                lambda: al_or(
                    opts.get("compile-daemon"),
                    lambda: al_or(
                        opts.get("daemon-start"),
                        lambda: al_or(
                            opts.get("daemon-stop"),
                            lambda: al_or(
                                opts.get("daemon-status"),
                                lambda: al_or(
                                    opts.get("eval-fast"),
                                    lambda: al_or(
                                        opts.get("setup-git-diff"),
                                        lambda: al_or(
                                            opts.get("jit-aln"),
                                            lambda: al_or(
                                                opts.get("lean"),
                                                lambda: al_or(
                                                    opts.get("expand-macros"),
                                                    lambda: al_or(
                                                        opts.get("emit-air"),
                                                        lambda: al_or(opts.get("emit-air-l"), lambda: al_or(opts.get("render"), lambda: opts.get("fmt")))
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check whether assembly can chain into another mode or an AOT compile.
def xac_has_action_after_assemble(opts: XacOpts) -> bool:
    return al_or(
        xac_non_compile_mode_p(opts),
        lambda: al_or(opts.get("file"), lambda: opts.get("manifest"))
    )

# Reject incompatible source inputs before dispatch, stream reads, or other side effects.
def xac_source_output_conflict_err(opts: XacOpts) -> Any:
    file_p = opts.get("file")
    man_p = opts.get("manifest")
    auto_xao = opts.get("auto-xao")
    if (al_truthy(file_p) and al_truthy(man_p)):
        return "--file and --aln-manifest are mutually exclusive"
    elif (al_truthy(opts.get("jit-aln")) and (al_truthy(file_p) or al_truthy(man_p))):
        return "--jit-aln is mutually exclusive with --file and --aln-manifest"
    elif (al_truthy(auto_xao) and al_truthy(man_p)):
        return "--auto-xao cannot be combined with --aln-manifest (use --file <path>)"
    else:
        return None

# Top-level mode dispatcher with optional cached sys-stat tuple for --file.
# local
# !caps: (!io !fs !net !exec !try)
def xac_dispatch_st(opts: XacOpts, self_dir: str, t0: int, file_st: Any) -> int:
    if al_truthy(opts.get("help")):
        return xac_print_help()
    elif (al_truthy(opts.get("native")) and
        (opts.get("verify") is None) and
        (opts.get("verify-native") is None)):
        return xac_err_opts(opts, "cli", "--native is only valid with --verify (use --verify --native or --verify-native)", 1, t0)
    elif (al_truthy(opts.get("verify-native")) or
        (al_truthy(opts.get("verify")) and al_truthy(opts.get("native")))):
        return xac_do_verify_native(opts, self_dir, t0)
    else:
        asm_dir = opts.get("assemble")
        if (not (asm_dir is None)):
            has_next = xac_has_action_after_assemble(opts)
            emit_asm = (al_bool((opts.get("json") is None)) or al_bool((not al_truthy(has_next))))
            arc = xac_do_assemble(asm_dir, opts, emit_asm, t0)
            if ((not al_num_eq(arc, 0)) or (not al_truthy(has_next))):
                return arc
            else:
                return xac_dispatch_build_st(opts, self_dir, t0, None)
        else:
            return xac_dispatch_build_st(opts, self_dir, t0, file_st)

# Top-level mode dispatcher handling --help, --verify-native, optional chained --assemble, and build/tool modes.
# !caps: (!io !fs !net !exec !try)
def xac_dispatch(opts: XacOpts, self_dir: str, t0: int) -> int:
    return xac_dispatch_st(opts, self_dir, t0, None)

# Dispatch parsed CLI options with optional cached sys-stat tuple for --file.
# local
# !caps: (!io !fs !net !exec !try)
def xac_dispatch_build_st(opts: XacOpts, self_dir: str, t0: int, file_st: Any) -> int:
    if al_truthy(opts.get("reader-self-test")):
        return xac_reader_self_test()
    elif (al_truthy(opts.get("native")) and
        (opts.get("verify") is None) and
        (opts.get("verify-native") is None)):
        return xac_err_opts(opts, "cli", "--native is only valid with --verify (use --verify --native or --verify-native)", 1, t0)
    elif al_truthy(opts.get("verify-native")):
        return xac_do_verify_native(opts, self_dir, t0)
    elif al_truthy(opts.get("verify")):
        return xac_do_verify(opts, self_dir, t0)
    elif al_truthy(opts.get("compile-daemon")):
        return xac_do_daemon(opts, self_dir, t0)
    elif al_truthy(opts.get("daemon-start")):
        return xac_do_daemon_start(opts, self_dir, t0)
    elif al_truthy(opts.get("daemon-stop")):
        return xac_do_daemon_stop(opts, t0)
    elif al_truthy(opts.get("daemon-status")):
        return xac_do_daemon_status(opts, t0)
    elif (not (opts.get("eval-fast") is None)):
        return xac_do_eval_fast(opts, self_dir, t0)
    elif (not (opts.get("setup-git-diff") is None)):
        return xac_do_setup_git_diff(opts, self_dir, t0)
    elif (not (opts.get("jit-aln") is None)):
        return xac_do_jit(opts, self_dir, t0)
    elif al_truthy(opts.get("lean")):
        return xac_do_lean(opts, self_dir, t0)
    elif al_truthy(opts.get("expand-macros")):
        return xac_do_expand_macros(opts, self_dir, t0)
    elif (al_truthy(opts.get("emit-air")) or al_truthy(opts.get("emit-air-l"))):
        return xac_do_emit_air(opts, self_dir, t0)
    elif (not (opts.get("render") is None)):
        return xac_do_render(opts, self_dir, t0)
    elif al_truthy(opts.get("fmt")):
        return xac_do_fmt(opts, self_dir, t0)
    else:
        return xac_do_compile_st(opts, self_dir, t0, file_st)

# Dispatch parsed CLI options to the active tool, daemon, verification, JIT, formatting, or compilation handler.
# !caps: (!io !fs !net !exec !try)
def xac_dispatch_build(opts: XacOpts, self_dir: str, t0: int) -> int:
    return xac_dispatch_build_st(opts, self_dir, t0, None)

# Return embedded reader edge-case snippets (|...| escapes, quasiquote, BOM/NBSP/CR comments, shebang, malformed forms) for --reader-self-test.
def xac_rc_snippets() -> XacStrList:
    return [
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "; only a comment |\n",
        "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
        "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
        "#!/usr/bin/env alien-run\n(+ 1 2)",
        "#!/bin/sh",
        "#!/bin/sh\n; comment\n(list 1 2)",
        "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
        " #!/bin/sh\n(a)",
        "(a)\n#!/bin/sh",
        (bytes_byte(239) + bytes_byte(187) + bytes_byte(191) + "#!/bin/sh\n(a)"),
        " #!/bin/sh (\n1",
        "(a)\n#!/bin/sh (\n",
        ("(a" + bytes_byte(12) + "b" + bytes_byte(11) + "c " + bytes_byte(194) + bytes_byte(160) + "d " + bytes_byte(239) + bytes_byte(187) + bytes_byte(191) + "e)"),
        (bytes_byte(239) + bytes_byte(187) + bytes_byte(191) + "(a) (b)"),
        ("(a) ; c" + bytes_byte(13) + "(b)" + bytes_byte(10) + "(d)"),
        ("(a) ; c" + bytes_byte(12) + "(b)" + bytes_byte(11) + "(c)" + bytes_byte(10) + "(d)"),
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ]

# Agreed behaviour (readers review): these must be ACCEPTED by the native reader (agreement alone would also
# pass if every reader rejected them).  \f, \v, NBSP and the BOM are ordinary symbol bytes; `;` comments end only at \n;
# `#!` at byte offset 0 skips to `\n` or EOF.
# !caps: !try
def xac_rc_must_parse_p() -> bool:
    return xac_rc_must_parse_loop([
        "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
        "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
        "#!/usr/bin/env alien-run\n(+ 1 2)",
        "#!/bin/sh",
        "#!/bin/sh\n; comment\n(list 1 2)",
        "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
        ("(a" + bytes_byte(12) + "b" + bytes_byte(11) + "c)"),
        ("(" + bytes_byte(194) + bytes_byte(160) + "d)"),
        (bytes_byte(239) + bytes_byte(187) + bytes_byte(191) + "(a) (b)"),
        ("(a) ; c" + bytes_byte(13) + "(b)" + bytes_byte(10) + "(d)")
    ])

# Verify every snippet in the required-acceptance list parses cleanly under builtin parse-lisp.
# !caps: !try
def xac_rc_must_parse_loop(items: XacStrList) -> bool:
    if (items is None):
        return True
    elif al_eq(al_at(xa_try((lambda : parse_lisp(head(items)))), 0), sym("ok")):
        return xac_rc_must_parse_loop(tail(items))
    else:
        return None

# Assert exact parsed form counts for form-feed, CR-in-comment, comma-in-quoted-list, and line-0-only shebang edge cases.
# !caps: !try
def xac_rc_form_count_ok_p() -> bool:
    a = xa_try((lambda : parse_lisp(("(a" + bytes_byte(12) + "b)"))))
    c = xa_try((lambda : parse_lisp(("(a) ; c" + bytes_byte(13) + "(b)" + bytes_byte(10) + "(d)"))))
    q = xa_try((lambda : parse_lisp("'(a,b)")))
    sb1 = xa_try((lambda : parse_lisp("#!/usr/bin/env alien-run\n(+ 1 2)")))
    sb0 = xa_try((lambda : parse_lisp("#!/bin/sh")))
    sbs = xa_try((lambda : parse_lisp(" #!/bin/sh\n(a)")))
    sb2 = xa_try((lambda : parse_lisp("(a)\n#!/bin/sh")))
    sbb = xa_try((lambda : parse_lisp((bytes_byte(239) + bytes_byte(187) + bytes_byte(191) + "#!/bin/sh\n(a)"))))
    sbe1 = xa_try((lambda : parse_lisp(" #!/bin/sh (\n1")))
    sbe2 = xa_try((lambda : parse_lisp("(a)\n#!/bin/sh (\n")))
    return (
        al_eq(al_at(a, 0), sym("ok")) and
        (
            al_eq(al_at(c, 0), sym("ok")) and
            (
                al_eq(al_at(q, 0), sym("ok")) and
                (
                    al_eq(al_at(sb1, 0), sym("ok")) and
                    (
                        al_eq(al_at(sb0, 0), sym("ok")) and
                        (
                            al_eq(al_at(sbs, 0), sym("ok")) and
                            (
                                al_eq(al_at(sb2, 0), sym("ok")) and
                                (
                                    al_eq(al_at(sbb, 0), sym("ok")) and
                                    (
                                        al_bool((not al_eq(al_at(sbe1, 0), sym("ok")))) and
                                        (
                                            al_bool((not al_eq(al_at(sbe2, 0), sym("ok")))) and
                                            (
                                                al_bool(al_num_eq(al_len(head(al_at(a, 1))), 1)) and
                                                (
                                                    al_bool(al_num_eq(al_len(al_at(c, 1)), 2)) and
                                                    (
                                                        al_bool(al_num_eq(al_len(head(tail(head(al_at(q, 1))))), 2)) and
                                                        (
                                                            al_bool(al_num_eq(al_len(al_at(sb1, 1)), 1)) and
                                                            (
                                                                al_equal(head(al_at(sb1, 1)), [sym("+"), 1, 2]) and
                                                                (
                                                                    al_bool((al_at(sb0, 1) is None)) and
                                                                    (
                                                                        al_bool(al_num_eq(al_len(al_at(sbs, 1)), 2)) and
                                                                        (al_bool(al_num_eq(al_len(al_at(sb2, 1)), 2)) and al_bool(al_num_eq(al_len(al_at(sbb, 1)), 2)))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check that two parsed ASTs are structurally equal and format identically via format-program.
def xac_rc_same(a: Any, b: Any) -> bool:
    return (al_equal(a, b) and al_equal(format_program(a), format_program(b)))

# Compare xac-parse-lisp against builtin parse-lisp on one input, requiring matching accept/reject and AST.
# !caps: !try
def xac_rc_check(txt: str) -> Any:
    b = xa_try((lambda : parse_lisp(txt)))
    m = xac_parse_lisp(txt)
    if al_eq(al_at(b, 0), sym("ok")):
        if (head(m) is None):
            return "tool rejects input the compiler accepts"
        elif al_truthy(xac_rc_same(al_at(b, 1), tail(m))):
            return None
        else:
            return "AST differs from the compiler's reader"
    elif al_truthy(head(m)):
        return "tool accepts input the compiler rejects"
    else:
        return None

# Run reader-parity checks over every embedded snippet, returning the first failure message or nil.
# !caps: !try
def xac_rc_check_all(items: XacStrList, i: int) -> Any:
    if (items is None):
        return None
    else:
        e = xac_rc_check(head(items))
        if (e is None):
            return xac_rc_check_all(tail(items), al_wrap((i + 1)))
        else:
            return ("snippet " + str(i) + ": " + e)

# Locate tests/reader_corpus.aln from the repo root or one directory below.
# !caps: (!fs-ro !try)
def xac_rc_corpus_path() -> Any:
    if (not (sys_stat("tests/reader_corpus.aln") is None)):
        return "tests/reader_corpus.aln"
    elif (not (sys_stat("../tests/reader_corpus.aln") is None)):
        return "../tests/reader_corpus.aln"
    else:
        return None

# Handle --reader-self-test: verify CLI reader parity and import prescan against the compiler's builtin reader.
# !caps: (!io !fs-ro !try)
def xac_reader_self_test() -> int:
    e1 = xac_rc_check_all(xac_rc_snippets(), 0)
    imp_ok = (
        (
            (
                (
                    (
                        al_bool((not al_truthy(xac_may_have_import_p("(def a () 1)"))))
                        if al_truthy(xac_may_have_import_p("\\"))
                        else None
                    )
                    if al_truthy(xac_may_have_import_p("(|i\\mport| m)"))
                    else None
                )
                if al_truthy(xac_may_have_import_p("(ImPoRt m)"))
                else None
            )
            if al_truthy(xac_may_have_import_p("(def a () '|;|) (IMPORT m)"))
            else None
        )
        if al_truthy(xac_may_have_import_p("(def a () '|\"|) (import m)"))
        else None
    )
    args_ok = (
        (
            (
                (
                    (
                        (
                            al_bool((head(xac_validate_args("(42) (43)")) is None)) and
                            (
                                al_bool((head(xac_validate_args("(42) tail")) is None)) and
                                al_bool((head(xac_validate_args("(42 . 43)")) is None))
                            )
                        )
                        if al_truthy(head(xac_validate_args("(|a b| 2.5) ; comment")))
                        else None
                    )
                    if al_truthy(head(xac_validate_args("()")))
                    else None
                )
                if al_truthy(head(xac_validate_args("; comment")))
                else None
            )
            if al_truthy(head(xac_validate_args("  ")))
            else None
        )
        if al_truthy(head(xac_validate_args("")))
        else None
    )
    cp = xac_rc_corpus_path()
    e2 = (None if (cp is None) else xac_rc_check(read_file(cp)))
    e3 = (
        None
        if (al_truthy(xac_rc_must_parse_p()) and al_truthy(xac_rc_form_count_ok_p()))
        else "agreed reader syntax or whitespace bytes not accepted"
    )
    b_ok = (
        lambda b1:
            (
                lambda p1:
                    (
                        lambda b2:
                            (
                                lambda p2:
                                    (
                                        al_eq(al_at(p1, 0), sym("ok")) and
                                        (
                                            al_bool(al_num_eq(al_len(al_at(p1, 1)), 3)) and
                                            (al_eq(al_at(p2, 0), sym("ok")) and al_bool(al_num_eq(al_len(al_at(p2, 1)), 2)))
                                        )
                                    )
                            )(xa_try((lambda : parse_lisp(b2))))
                    )(xac_concat_pair_contents_loop([cons("a.aln", "#!/bin/sh\n#!/not-a-shebang\n(a)")], None))
            )(xa_try((lambda : parse_lisp(b1))))
    )(xac_concat_pair_contents_loop([
            cons("a.aln", "(module a (export f) (def f () 1))"),
            cons("b.aln", "#!/usr/bin/env alien\n(import a)\n(def main () (a/f))")
        ], None))
    dup_ok = (
        lambda f1:
            (
                lambda f2:
                    (
                        lambda s1:
                            (
                                lambda r2:
                                    (stringp(r2) and al_bool((string_find(r2, "Duplicate definition of gid", 0) >= 0)))
                            )((xac_dup_scan_forms(f2, "b.aln", s1, None) if mapp(s1) else ""))
                    )(xac_dup_scan_forms(f1, "a.aln", {}, None))
            )(tail(xac_parse_lisp("(def (gid a) ((x a)) -> a x)")))
    )(tail(xac_parse_lisp("(def (gid a) ((x a)) -> a x)")))
    if (cp is None):
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
    else:
        print((("[PASS] " if (e2 is None) else "[FAIL] ") + "reader-corpus " + cp + ("" if (e2 is None) else (": " + e2))))
    print((("[PASS] " if (e1 is None) else "[FAIL] ") + "reader-snippets" + ("" if (e1 is None) else (": " + e1))))
    print((("[PASS] " if (e3 is None) else "[FAIL] ") + "reader-agreed-syntax" + ("" if (e3 is None) else (": " + e3))))
    print((("[PASS] " if al_truthy(imp_ok) else "[FAIL] ") + "import-prescan sees import after |...| tokens"))
    print((("[PASS] " if al_truthy(b_ok) else "[FAIL] ") + "bundle-concat strips per-file byte-0 shebangs safely"))
    print((("[PASS] " if al_truthy(args_ok) else "[FAIL] ") + "--args accepts one proper list"))
    print((("[PASS] " if al_truthy(dup_ok) else "[FAIL] ") + "dup-scan detects cross-file generic (def (f a) ...) duplicates"))
    if ((e1 is None) and
        (e2 is None) and
        (e3 is None) and
        al_truthy(imp_ok) and
        al_truthy(b_ok) and
        al_truthy(args_ok) and
        al_truthy(dup_ok)):
        return 0
    else:
        return 1

# Reject --strict-types when combined with --no-typecheck or with non-compiling modes.
def xac_strict_types_conflict_err(opts: XacOpts) -> Any:
    if (opts.get("strict-types") is None):
        return None
    elif al_truthy(opts.get("no-typecheck")):
        return cons("cli", "--strict-types cannot be combined with --no-typecheck")
    elif al_truthy(opts.get("lean")):
        return cons("lean", "--lean cannot be combined with --strict-types")
    elif (not (opts.get("render") is None)):
        return cons("render", "--render cannot be combined with --strict-types")
    elif al_truthy(opts.get("daemon-start")):
        return cons(
            "daemon-start",
            "--daemon-start cannot be combined with --strict-types (pass --strict-types per request on --fast or --eval-fast)"
        )
    elif al_truthy(opts.get("daemon-stop")):
        return cons("daemon-stop", "--daemon-stop cannot be combined with --strict-types")
    elif al_truthy(opts.get("daemon-status")):
        return cons("daemon-status", "--daemon-status cannot be combined with --strict-types")
    elif (not (opts.get("setup-git-diff") is None)):
        return cons("setup-git-diff", "--setup-git-diff cannot be combined with --strict-types")
    elif al_truthy(opts.get("reader-self-test")):
        return cons("cli", "--reader-self-test cannot be combined with --strict-types")
    elif ((not (opts.get("assemble") is None)) and (not al_truthy(xac_has_action_after_assemble(opts)))):
        return cons("assemble", "--assemble cannot be combined with --strict-types")
    else:
        return None

# Map a stock ACR compile entry onto its `--acr-rt-qos` variant (mirrors xa-acr-rt-qos-entry in
# src/xa_acr_driver.aln), so the flag swaps exactly the compiler `--call` target and nothing else.
def xac_acr_rt_qos_entry(base: str) -> str:
    if al_equal(base, "xa-acr-compile-elf-packed"):
        return "xa-acr-compile-elf-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-elf-o2-packed"):
        return "xa-acr-compile-elf-o2-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-elf-coop-packed"):
        return "xa-acr-compile-elf-coop-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-a64-elf-packed"):
        return "xa-acr-compile-a64-elf-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-a64-elf-o2-packed"):
        return "xa-acr-compile-a64-elf-o2-rt-qos-packed"
    elif al_equal(base, "xa-acr-compile-a64-elf-coop-packed"):
        return "xa-acr-compile-a64-elf-coop-rt-qos-packed"
    else:
        raise RuntimeError(("--acr-rt-qos: no rt-qos variant of " + base))

# Reject invalid --acr option combinations and ACR-only flags used without --acr.
def xac_acr_conflict_err(opts: XacOpts) -> Any:
    if (opts.get("acr") is None):
        if al_truthy(opts.get("acr-coop")):
            return cons("cli", "--acr-coop requires --acr (or --runtime acr)")
        elif al_truthy(opts.get("acr-rt-qos")):
            return cons("cli", "--acr-rt-qos requires --acr (or --runtime acr)")
        elif (not (opts.get("acr-workers") is None)):
            return cons("cli", "--acr-workers requires --acr (or --runtime acr)")
        elif al_truthy(opts.get("no-actor-fastpath")):
            return cons("cli", "--no-actor-fastpath requires --acr (or --runtime acr)")
        else:
            return None
    elif (al_truthy(xac_acr_obj_target_p(opts)) and (not al_truthy(xac_obj_mode_p(opts)))):
        return cons(
            "compile",
            ("--acr on " + opts.get("target") + " builds " + xac_acr_obj_kind(opts) + " object: use --out-obj (or --link-*)")
        )
    elif (al_truthy(xac_acr_obj_target_p(opts)) and
        (al_truthy(opts.get("acr-coop")) or al_truthy(opts.get("acr-rt-qos")))):
        return cons(
            "compile",
            ("--acr-coop and --acr-rt-qos are not supported for " + opts.get("target") + " ACR objects")
        )
    elif (al_truthy(xac_acr_obj_target_p(opts)) and
        ((not (opts.get("acr-workers") is None)) or al_truthy(opts.get("no-actor-fastpath")))):
        return cons(
            "cli",
            "--acr-workers / --no-actor-fastpath apply to --acr runs; set ALIEN_ACR_WORKERS in the host process"
        )
    elif (al_truthy(xac_acr_obj_target_p(opts)) and
        ((not (opts.get("manifest") is None)) or
            (not (opts.get("minos") is None)) or
            (not (opts.get("sdk-version") is None)))):
        return cons(
            "compile",
            ("--acr on " + opts.get("target") + " supports only --file, --lib, --lib-prefix, --emit-header, --emit-modulemap, --gc-size and" + " -O2")
        )
    elif (al_truthy(xac_acr_obj_target_p(opts)) and
        (al_truthy(opts.get("strict-types")) or al_truthy(opts.get("no-typecheck")))):
        return cons(
            "compile",
            ("--acr on " + opts.get("target") + " does not support --strict-types or --no-typecheck")
        )
    elif ((not al_truthy(xac_acr_obj_target_p(opts))) and (not al_truthy(xac_elf_exe_target_p(opts)))):
        return cons(
            "compile",
            ("--acr is not supported on " + opts.get("target") + " (ACR targets: x86-64-linux, aarch64-linux, and Apple / Android --out-obj objects)")
        )
    elif ((not al_truthy(xac_acr_obj_target_p(opts))) and
        (al_truthy(xac_obj_mode_p(opts)) or al_truthy(opts.get("lib")))):
        return cons("compile", "--acr can only be used with ELF compilation (--file or --aln-manifest)")
    elif (al_truthy(opts.get("acr-coop")) and al_truthy(opts.get("o2"))):
        return cons("compile", "--acr-coop cannot be combined with -O2")
    elif (not (opts.get("jit-aln") is None)):
        return cons("cli", "--acr cannot be combined with --jit-aln")
    elif (al_truthy(opts.get("sandbox")) or al_truthy(opts.get("safe-jit"))):
        return cons("cli", "--acr cannot be combined with --sandbox or --safe-jit")
    elif al_truthy(opts.get("fast")):
        return cons("compile", "--acr cannot be combined with --fast")
    elif (al_truthy(opts.get("xao-cache")) or al_truthy(opts.get("auto-xao"))):
        return cons("compile", "--acr cannot be combined with --xao-cache or --auto-xao")
    elif (not (opts.get("eval-fast") is None)):
        return cons("cli", "--acr cannot be combined with --eval-fast")
    elif (al_truthy(opts.get("compile-daemon")) or
        al_truthy(opts.get("daemon-start")) or
        al_truthy(opts.get("daemon-stop")) or
        al_truthy(opts.get("daemon-status"))):
        return cons("cli", "--acr cannot be combined with daemon modes")
    elif (al_truthy(opts.get("verify")) or
        al_truthy(opts.get("verify-native")) or
        al_truthy(opts.get("lean")) or
        (not (opts.get("render") is None)) or
        al_truthy(opts.get("fmt")) or
        al_truthy(opts.get("expand-macros")) or
        al_truthy(opts.get("emit-air")) or
        al_truthy(opts.get("emit-air-l")) or
        (not (opts.get("setup-git-diff") is None)) or
        al_truthy(opts.get("reader-self-test"))):
        return cons("cli", "--acr can only be used with ELF compilation (--file or --aln-manifest)")
    elif ((not (opts.get("caps") is None)) and (not al_equal(opts.get("caps"), "all"))):
        return cons(
            "compile",
            ("--acr does not support --caps " + opts.get("caps") + " (ACR builds are not capability-restricted; omit --caps or use --caps all)")
        )
    elif al_truthy(opts.get("check-contracts")):
        return cons("compile", "--acr does not support --check-contracts")
    elif (not (opts.get("trace") is None)):
        return cons("compile", "--acr does not support --trace")
    elif al_truthy(opts.get("profile")):
        return cons(
            "compile",
            (
                "--acr does not support --profile-json"
                if al_truthy(opts.get("profile-json"))
                else "--acr does not support --profile"
            )
        )
    else:
        return None

# Name the batch-compile, daemon-control or warm-eval mode selected in opts (the CLI stage label), or nil.
def xac_daemon_like_mode(opts: XacOpts) -> Any:
    if al_truthy(opts.get("compile-daemon")):
        return "compile-daemon"
    elif al_truthy(opts.get("daemon-start")):
        return "daemon-start"
    elif al_truthy(opts.get("daemon-stop")):
        return "daemon-stop"
    elif al_truthy(opts.get("daemon-status")):
        return "daemon-status"
    elif (not (opts.get("eval-fast") is None)):
        return "eval-fast"
    else:
        return None

# First per-build flag in opts that mode cannot honor, as it would be spelled on the command line, or nil:
# `--compile-daemon` serves every batch request with the default packed x86-64 `-O1` shaken build and all capabilities,
# the daemon controls build nothing, and `--eval-fast` runs in the daemon's sandboxed eval worker (which validates
# `--caps` itself).
def xac_daemon_dropped_flag(opts: XacOpts, mode: str) -> Any:
    caps = opts.get("caps")
    if ((not (caps is None)) and (not al_equal(mode, "eval-fast")) and (not al_equal(caps, "all"))):
        return ("--caps " + caps)
    elif al_truthy(opts.get("check-contracts")):
        return "--check-contracts"
    elif (not (opts.get("trace") is None)):
        return "--trace"
    elif al_truthy(opts.get("profile")):
        if al_truthy(opts.get("profile-json")):
            return "--profile-json"
        else:
            return "--profile"
    elif al_truthy(opts.get("o2")):
        return "-O2"
    elif al_truthy(xac_non_x64_target_p(opts)):
        return ("--target " + opts.get("target"))
    elif al_truthy(opts.get("no-shake")):
        return "--no-shake"
    elif (al_truthy(opts.get("shake")) and (not al_equal(mode, "compile-daemon"))):
        return "--shake"
    else:
        return None

# Fail closed instead of silently dropping a capability restriction, contract checks, tracing, profiling, -O2, an
# AArch64 target or a shake setting that the batch compile daemon, the daemon controls or `--eval-fast` cannot apply.
def xac_daemon_flags_conflict_err(opts: XacOpts) -> Any:
    mode = xac_daemon_like_mode(opts)
    bad = (None if (mode is None) else xac_daemon_dropped_flag(opts, mode))
    if (bad is None):
        return None
    elif al_equal(mode, "compile-daemon"):
        return cons(
            mode,
            ("--compile-daemon does not support " + bad + " (batch requests always build the default x86-64 -O1 binary with all capabilities)")
        )
    elif al_equal(mode, "eval-fast"):
        return cons(mode, ("--eval-fast does not support " + bad))
    else:
        return cons(mode, ("--" + mode + " does not support " + bad + " (pass build flags per request on --fast)"))

# Reject --no-typecheck in verification, extraction, rendering, daemon-control, and non-compiling modes.
def xac_no_typecheck_conflict_err(opts: XacOpts) -> Any:
    if (opts.get("no-typecheck") is None):
        return None
    elif al_truthy(opts.get("verify")):
        return cons(
            "verify",
            "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)"
        )
    elif al_truthy(opts.get("lean")):
        return cons(
            "lean",
            "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)"
        )
    elif (not (opts.get("render") is None)):
        return cons("render", "--render cannot be combined with --no-typecheck")
    elif al_truthy(opts.get("daemon-start")):
        return cons(
            "daemon-start",
            "--daemon-start cannot be combined with --no-typecheck (pass --no-typecheck per request on --fast or --eval-fast)"
        )
    elif al_truthy(opts.get("daemon-stop")):
        return cons("daemon-stop", "--daemon-stop cannot be combined with --no-typecheck")
    elif al_truthy(opts.get("daemon-status")):
        return cons("daemon-status", "--daemon-status cannot be combined with --no-typecheck")
    elif (not (opts.get("setup-git-diff") is None)):
        return cons("setup-git-diff", "--setup-git-diff cannot be combined with --no-typecheck")
    elif al_truthy(opts.get("reader-self-test")):
        return cons("cli", "--reader-self-test cannot be combined with --no-typecheck")
    elif ((not (opts.get("assemble") is None)) and (not al_truthy(xac_has_action_after_assemble(opts)))):
        return cons("assemble", "--assemble cannot be combined with --no-typecheck")
    else:
        return None

# Count how many mutually exclusive primary build output flags are set in opts.
def xac_output_mode_count(opts: XacOpts) -> int:
    return al_wrap(((1 if (not (opts.get("bin") is None)) else 0) + al_wrap(((1 if (not (opts.get("out-obj") is None)) else 0) + al_wrap(((1 if (not (opts.get("link-exe") is None)) else 0) + al_wrap(((1 if (not (opts.get("link-shared") is None)) else 0) + (1 if (not (opts.get("link-staticlib") is None)) else 0)))))))))

# Return the first active multi-target/object/link flag name in opts, or nil if none is set.
def xac_first_mt_flag(opts: XacOpts) -> Any:
    if (not (opts.get("out-obj") is None)):
        return "--out-obj"
    elif (not (opts.get("link-exe") is None)):
        return "--link-exe"
    elif (not (opts.get("link-shared") is None)):
        return "--link-shared"
    elif (not (opts.get("link-staticlib") is None)):
        return "--link-staticlib"
    elif al_truthy(opts.get("lib")):
        return "--lib"
    elif (not (opts.get("lib-prefix") is None)):
        return "--lib-prefix"
    elif (not (opts.get("emit-header") is None)):
        return "--emit-header"
    elif (not (opts.get("emit-modulemap") is None)):
        return "--emit-modulemap"
    elif (not (opts.get("android-api") is None)):
        return "--android-api"
    elif (not (opts.get("minos") is None)):
        return "--minos"
    elif (not (opts.get("sdk-version") is None)):
        return "--sdk-version"
    elif (not (opts.get("link-libs-rev") is None)):
        return "--link-lib"
    elif (not (opts.get("link-dirs-rev") is None)):
        return "--link-dir"
    else:
        return None

# Return the active non-compile mode flag name for conflict diagnostics, or nil.
def xac_active_non_compile_flag(opts: XacOpts) -> Any:
    if al_truthy(opts.get("emit-air")):
        return "--emit-air"
    elif al_truthy(opts.get("emit-air-l")):
        return "--emit-air-l"
    elif al_truthy(opts.get("lean")):
        return "--lean"
    elif (not (opts.get("render") is None)):
        return "--render"
    elif al_truthy(opts.get("fmt")):
        return "--fmt"
    elif al_truthy(opts.get("verify")):
        return "--verify"
    elif al_truthy(opts.get("verify-native")):
        return "--verify-native"
    elif al_truthy(opts.get("expand-macros")):
        return "--expand-macros"
    elif (not (opts.get("jit-aln") is None)):
        return "--jit-aln"
    elif al_truthy(opts.get("compile-daemon")):
        return "--compile-daemon"
    elif al_truthy(opts.get("daemon-start")):
        return "--daemon-start"
    elif al_truthy(opts.get("daemon-stop")):
        return "--daemon-stop"
    elif al_truthy(opts.get("daemon-status")):
        return "--daemon-status"
    elif (not (opts.get("eval-fast") is None)):
        return "--eval-fast"
    elif (not (opts.get("setup-git-diff") is None)):
        return "--setup-git-diff"
    elif al_truthy(opts.get("reader-self-test")):
        return "--reader-self-test"
    else:
        return None

# Validate multi-target, --out-obj, --lib, Apple version, and --link-* flag combinations fail-closed.
# !caps: !exec
def xac_mt_conflict_err(opts: XacOpts) -> Any:
    apple = xac_apple_target_p(opts)
    ios = xac_ios_target_p(opts)
    tgt = xac_target_name(opts)
    nc_flag = xac_active_non_compile_flag(opts)
    mt_flag = xac_first_mt_flag(opts)
    wasm = xac_wasm_target_p(opts)
    xtgt = al_or(xac_android_target_p(opts), lambda: al_or(xac_windows_target_p(opts), lambda: wasm))
    if (al_truthy(apple) and al_truthy(opts.get("safe-jit"))):
        return cons("jit", ("--safe-jit is not supported on " + tgt))
    elif (al_truthy(apple) and al_truthy(opts.get("sandbox"))):
        return cons("jit", ("--sandbox is not supported on " + tgt))
    elif (al_truthy(apple) and (not (opts.get("jit-aln") is None))):
        return cons("jit", ("--jit-aln is not supported on " + tgt))
    elif (al_truthy(xtgt) and al_truthy(opts.get("safe-jit"))):
        return cons("jit", ("--safe-jit is not supported on " + tgt))
    elif (al_truthy(xtgt) and al_truthy(opts.get("sandbox"))):
        return cons("jit", ("--sandbox is not supported on " + tgt))
    elif (al_truthy(xtgt) and (not (opts.get("jit-aln") is None))):
        return cons("jit", ("--jit-aln is not supported on " + tgt))
    elif ((not (nc_flag is None)) and (not (mt_flag is None))):
        return cons("cli", (mt_flag + " cannot be combined with " + nc_flag))
    elif ((not al_truthy(xac_elf_exe_target_p(opts))) and (not (opts.get("bin") is None))):
        return cons("compile", ("--out-elf is not supported on " + tgt + " (" + xac_obj_only_hint(opts) + ")"))
    elif (al_truthy(wasm) and (not (xac_link_mode(opts) is None))):
        return cons(
            "compile",
            ("--" + xac_link_mode(opts) + " is not supported on " + tgt + " (wasm32 has no native link step; the --out-obj <path.wasm> module is the final artifact)")
        )
    elif (al_truthy(xtgt) and (not al_truthy(ios)) and (not (opts.get("run") is None))):
        return cons(
            "run",
            ("--run is not supported on " + tgt + " (cross-compiled artifact; run it on the target host)")
        )
    elif ((not (opts.get("android-api") is None)) and (not al_truthy(xac_android_target_p(opts)))):
        return cons(
            "cli",
            ("--android-api is only supported on Android targets (aarch64-linux-android, x86-64-linux-android); got " + tgt)
        )
    elif ((not (opts.get("emit-modulemap") is None)) and (opts.get("emit-header") is None)):
        return cons("cli", "--emit-modulemap requires --emit-header <path>")
    elif (al_truthy(ios) and (not (opts.get("link-exe") is None))):
        return cons(
            "compile",
            ("--link-exe is not supported on " + tgt + " (iOS targets are library-only; use --out-obj or --link-staticlib)")
        )
    elif (al_truthy(ios) and (not (opts.get("run") is None))):
        return cons("run", ("--run is not supported on " + tgt + " (iOS targets are library-only)"))
    elif (al_truthy(xac_darwin_target_p(opts)) and
        (not (opts.get("run") is None)) and
        (not al_truthy(xac_host_darwin_p()))):
        return cons("run", "--run on aarch64-apple-darwin is not supported on a non-Darwin host")
    elif ((not (opts.get("minos") is None)) and (not al_truthy(apple))):
        return cons(
            "cli",
            ("--minos is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got " + tgt)
        )
    elif ((not (opts.get("sdk-version") is None)) and (not al_truthy(apple))):
        return cons(
            "cli",
            ("--sdk-version is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got " + tgt)
        )
    elif ((not (opts.get("out-obj") is None)) and (not (opts.get("bin") is None))):
        return cons("cli", "--out-obj cannot be combined with --out-elf/--bin")
    elif (xac_output_mode_count(opts) > 1):
        return cons(
            "cli",
            "--out-elf/--bin, --out-obj, --link-exe, --link-shared, and --link-staticlib are mutually exclusive"
        )
    elif (al_truthy(opts.get("lib")) and (not (opts.get("bin") is None))):
        return cons(
            "cli",
            "--lib cannot be combined with --out-elf (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)"
        )
    elif (al_truthy(opts.get("lib")) and (not (opts.get("link-exe") is None))):
        return cons(
            "cli",
            "--lib cannot be combined with --link-exe (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)"
        )
    elif (al_truthy(opts.get("lib")) and (not al_truthy(xac_obj_mode_p(opts)))):
        return cons("cli", "--lib requires --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>")
    elif ((not (opts.get("lib-prefix") is None)) and (not al_truthy(xac_effective_lib_p(opts)))):
        return cons("cli", "--lib-prefix requires --lib (or --link-shared/--link-staticlib, or an iOS target)")
    elif ((not (opts.get("emit-header") is None)) and (not al_truthy(xac_obj_mode_p(opts)))):
        return cons("cli", "--emit-header requires --out-obj, --link-exe, --link-shared, or --link-staticlib")
    elif (((not (opts.get("link-libs-rev") is None)) or (not (opts.get("link-dirs-rev") is None))) and
        (opts.get("link-exe") is None) and
        (opts.get("link-shared") is None)):
        return cons("cli", "--link-lib and --link-dir require --link-exe or --link-shared")
    elif ((not (opts.get("run") is None)) and
        ((not (opts.get("out-obj") is None)) or
            (not (opts.get("link-shared") is None)) or
            (not (opts.get("link-staticlib") is None)) or
            al_truthy(opts.get("lib")))):
        return cons("cli", "--run cannot be combined with --out-obj, --lib, --link-shared, or --link-staticlib")
    elif (((not (opts.get("xao-cache") is None)) or al_truthy(opts.get("auto-xao"))) and
        (al_truthy(xac_obj_mode_p(opts)) or (not al_truthy(xac_elf_exe_target_p(opts))))):
        return cons(
            "compile",
            "--xao-cache/--auto-xao only supports Linux ELF builds (not --out-obj, --link-*, or Apple/Android/Windows/wasm32 targets)"
        )
    elif ((not al_truthy(xac_elf_exe_target_p(opts))) and
        (nc_flag is None) and
        (not al_truthy(xac_obj_mode_p(opts))) and
        ((not (opts.get("file") is None)) or (not (opts.get("manifest") is None)))):
        return cons("compile", ("--out-elf is not supported on " + tgt + " (" + xac_obj_only_hint(opts) + ")"))
    else:
        return None

# Exported standalone xa_cli entrypoint: handle internal daemon RPC worker, parse/validate args, snapshot streams, and dispatch.
# !caps: (!io !fs !net !exec !try)
def xa_cli_main() -> int:
    t0 = sys_time_ns()
    argv = sys_argv()
    argv0 = al_list_head_or(argv, "")
    args = (None if (argv is None) else tail(argv))
    self_dir = argv0
    if al_equal(head(args), "--internal-daemon-rpc"):
        ms = xac_parse_uint(nth(2, args))
        if ((not (head(tail(args)) is None)) and al_truthy(ms) and (ms >= 1) and (ms <= 60000)):
            return xac_ux_rpc_worker(head(tail(args)), ms, al_equal(al_list_head_or(tail(tail(tail(args))), None), "pipe"))
        else:
            return 1
    elif (args is None):
        return xac_err("no arguments given (use --help for usage)")
    else:
        return xac_let_ok_with(e(
            (
                xac_emit_json_err("cli", e, 1, t0)
                if al_truthy(xac_list_contains_p(args, "--json"))
                else xac_err(e)
            )
        ), (opts00(xac_host_darwin_result(xac_parse_args_loop(args, xac_default_opts()))))(_args(xac_validate_args(opts00.get("args")))), (
            lambda opts0:
                (
                    lambda source_output_err:
                        (
                            lambda pre_err:
                                (
                                    xac_err_opts(opts0, head(pre_err), tail(pre_err), 1, t0)
                                    if (not (pre_err is None))
                                    else (
                                        lambda mres:
                                            (
                                                (
                                                    lambda rc:
                                                        (xac_rm_temp_dir(tail(tail(mres))), rc)[-1]
                                                )(xac_err_opts(opts0, "cli", head(tail(mres)), 1, t0))
                                                if (head(mres) is None)
                                                else (
                                                    lambda mp:
                                                        (
                                                            lambda rc:
                                                                (xac_rm_temp_dir(al_at(mp, 1)), rc)[-1]
                                                        )(xac_dispatch_st(al_at(mp, 0), self_dir, t0, al_at(mp, 2)))
                                                )(tail(mres))
                                            )
                                    )(xac_mat_keys((
                                            ["file-arg", "aln-file-arg", "jit-aln"]
                                            if al_truthy(opts0.get("fmt-in-place"))
                                            else ["file", "file-arg", "aln-file-arg", "jit-aln"]
                                        ), opts0, None))
                                )
                        )((None if al_truthy(opts0.get("help")) else (cons("cli", "--strict-types cannot be combined with --no-typecheck") if (al_truthy(opts0.get("strict-types")) and al_truthy(opts0.get("no-typecheck"))) else (cons("cli", source_output_err) if al_truthy(source_output_err) else (cons("cli", "--native is only valid with --verify (use --verify --native or --verify-native)") if (al_truthy(opts0.get("native")) and
                                (opts0.get("verify") is None) and
                                (opts0.get("verify-native") is None)) else ((
                                lambda ce:
                                    (None if (ce is None) else cons("verify-native", ce))
                            )(xac_verify_native_conflict_err(opts0)) if (al_truthy(opts0.get("verify-native")) or
                                (al_truthy(opts0.get("verify")) and al_truthy(opts0.get("native")))) else (xac_strict_types_conflict_err(opts0) if (not (xac_strict_types_conflict_err(opts0) is None)) else (xac_acr_conflict_err(opts0) if (not (xac_acr_conflict_err(opts0) is None)) else (xac_daemon_flags_conflict_err(opts0) if (not (xac_daemon_flags_conflict_err(opts0) is None)) else (xac_no_typecheck_conflict_err(opts0) if (not (xac_no_typecheck_conflict_err(opts0) is None)) else (cons("cli", xac_fmt_only_opt_err(opts0)) if (not (xac_fmt_only_opt_err(opts0) is None)) else ((lambda ce: (None if (ce is None) else cons("fmt", ce)))(xac_fmt_conflict_err(opts0)) if al_truthy(opts0.get("fmt")) else ((
                                lambda ce:
                                    (None if (ce is None) else cons("expand-macros", ce))
                            )(xac_expand_macros_conflict_err(opts0)) if al_truthy(opts0.get("expand-macros")) else ((
                                lambda ce:
                                    (
                                        None
                                        if (ce is None)
                                        else cons(("emit-air-l" if al_truthy(opts0.get("emit-air-l")) else "emit-air"), ce)
                                    )
                            )(xac_emit_air_conflict_err(opts0)) if (al_truthy(opts0.get("emit-air")) or al_truthy(opts0.get("emit-air-l"))) else (xac_mt_conflict_err(opts0) if (not (xac_mt_conflict_err(opts0) is None)) else None)))))))))))))))
                )(xac_source_output_conflict_err(opts0))
        )((
                map_put(opts00, "a64-lse", True)
                if ((opts00.get("a64-lse") is None) and al_equal(xac_getenv("ALIEN_A64_LSE"), "1"))
                else opts00
            )))

