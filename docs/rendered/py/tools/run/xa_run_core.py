# [Alien pure view (python) | 174 fns, 0 structs | 53 effectful]
# effects: sys-exec=7, io=6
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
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

# Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
# macro
def xar_let_ok(bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xar-let-ok"), tail(bnds), *body]]]]

# Result binder invoking custom error handler (evar ebody) on (nil . err).
# macro
def xar_let_ok_with(err_spec, bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        evar = head(err_spec)
        ebody = head(tail(err_spec))
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xar-let-ok-with"), err_spec, tail(bnds), *body]]]]

# Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
# macro
def xar_let_err_with(err_spec, bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        evar = head(err_spec)
        ebody = head(tail(err_spec))
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("eq"), [sym("car"), sym("res#")], [sym("quote"), sym("err")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xar-let-err-with"), err_spec, tail(bnds), *body]]]]

# Run a child alien-run with the shared BASE command prefix followed by the given arguments.
# macro
def xar_m_st_run(base, *args):
    return [sym("xar-st-exec"), [sym("append"), base, [sym("list"), *args]]]

# True when a child run exited 0.
# macro
def xar_m_rc0(r):
    return [sym("fx="), [sym("vec-get-or"), r, 0, 1], 0]

# True when a child run exited 0 and printed exactly OUT on stdout.
# macro
def xar_m_ok_out(r, out):
    return [sym("and"), [sym("fx="), [sym("vec-get-or"), r, 0, 1], 0], [sym("equal"), [sym("vec-get-or"), r, 1, ""], out]]

# True when a child run failed with a nonzero exit and its stderr mentions SUB.
# macro
def xar_m_fail_has(r, sub):
    return [sym("and"), [sym("not"), [sym("fx="), [sym("vec-get-or"), r, 0, 0], 0]], [sym("xar-str-contains-p"), [sym("vec-get-or"), r, 2, ""], sub]]

# Run a child alien-run like `xar-m-st-run`, but from working directory DIR (with CDPATH cleared).
# macro
def xar_m_st_run_in(dir, base, *args):
    return [sym("xar-st-exec"), [sym("append"), [sym("list"), "/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", dir], base, [sym("list"), *args]]]

# A child run's stdout with one trailing newline stripped (e.g. a `--build-only` binary path).
# macro
def xar_m_out1(r):
    return [sym("xar-strip-one-nl"), [sym("vec-get-or"), r, 1, ""]]

# True when every listed child run failed with a nonzero exit and mentions SUB on stderr.
# macro
def xar_m_all_fail_has(sub, *rs):
    if (tail(rs) is None):
        return [sym("xar-m-fail-has"), head(rs), sub]
    else:
        return [sym("and"), [sym("xar-m-fail-has"), head(rs), sub], [sym("xar-m-all-fail-has"), sub, *tail(rs)]]

# Render a child run's exit code (-1 when absent) for failure diagnostics.
# macro
def xar_m_rc_str(r):
    return [sym("str"), [sym("vec-get-or"), r, 0, -1]]

# List of strings (CLI arguments, path segments, module names).
type XarStrList = list[str]

# CLI option map storing boolean flags, optional string paths, and forwarded arg lists.
type XarOpts = dict[str, Any]

# Set of string names backed by a bool-valued map.
type XarStrSet = dict[str, bool]

# Boolean-tagged result pair: (t . value) on success or (nil . error-message) on failure.
type XarResult = tuple[bool, Any]

# Symbol-tagged result pair: ('ok . value), ('err . msg), ('sec . msg), or ('missing . nil).
type XarTagResult = tuple[str, Any]

# Tagged tuple vector returned by compilation or self-test helpers.
type XarVecRes = list[Any]

# Build an internal shell command without inherited Bash options.
def xar_shell_argv(args: XarStrList) -> XarStrList:
    return append(["env", "-u", "SHELLOPTS", "-u", "BASHOPTS", "/bin/sh", "-c"], args)

# Write non-empty raw bytes to stdout verbatim via write-stdout without adding a trailing newline.
# !caps: (!io !try)
def xar_write_stdout(s: str) -> Any:
    if al_num_eq(al_len(s), 0):
        return None
    else:
        _r = xa_try((lambda : write_stdout(s)))
        return None

# Build an argv invoking /bin/sh -c with SHELLOPTS and BASHOPTS stripped so caller shell options cannot alter internal helpers.
def xar_safe_sh_argv(script: str, args: XarStrList) -> XarStrList:
    return cons(
        "/usr/bin/env",
        cons(
            "-u",
            cons("SHELLOPTS", cons("-u", cons("BASHOPTS", cons("/bin/sh", cons("-c", cons(script, args))))))
        )
    )

# Write non-empty raw bytes to fd 2 without adding a trailing newline (zero-fork print-err when LF-terminated).
# !caps: (!io !fs-ro !exec !try)
def xar_print_err_raw(s: str, n: int) -> Any:
    if al_num_eq(al_at(s, al_wrap((n - 1))), 10):
        return print_err(al_sub(s, 0, al_wrap((n - 1))))
    else:
        cat_bin = ("/usr/bin/cat" if al_truthy(xar_executable_p("/usr/bin/cat")) else "/bin/cat")
        cmd = xar_shell_argv([("exec " + cat_bin + " >&2")])
        sp = xa_try((lambda : proc_spawn(cmd)))
        if (not al_eq(al_at(sp, 0), sym("ok"))):
            return print_err(s)
        else:
            h = al_at(sp, 1)
            wr = xa_try((lambda : (proc_write(h, s), proc_write(h, None), True)[-1]))
            _cl = (None if al_eq(al_at(wr, 0), sym("ok")) else xa_try((lambda : proc_write(h, None))))
            wt = xa_try((lambda : proc_wait(h)))
            if (al_eq(al_at(wr, 0), sym("ok")) and
                al_eq(al_at(wt, 0), sym("ok")) and
                al_num_eq(al_at(wt, 1), 0)):
                return None
            else:
                return print_err(s)

# Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
# !caps: (!io !fs-ro !exec !try)
def xar_write_stderr(s: str) -> Any:
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (xar_try_stat("/dev/stderr") is None)):
        return xar_print_err_raw(s, n)
    else:
        return xar_write_stdout(s)

# Relay captured child stdout and stderr faithfully without adding spurious blank lines or trailing newlines.
# !caps: (!io !fs-ro !exec !try)
def xar_forward_io(out: str, err: str) -> Any:
    xar_write_stdout(out)
    xar_write_stderr(err)
    return None

# Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
def xar_norm_rc(rc: int) -> int:
    if (rc < 0):
        return al_wrap((128 + al_wrap((0 - rc))))
    else:
        return rc

# Print an alien-run error line to stderr and return the requested process exit code.
# !caps: (!io !fs-ro !exec !try)
def xar_err(msg: str, code: int) -> int:
    xar_write_stderr(("alien-run: error: " + msg + "\n"))
    return code

# Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
def xar_hex_nibble(v: int) -> str:
    if (v < 10):
        return bytes_byte(al_wrap((48 + v)))
    else:
        return bytes_byte(al_wrap((87 + v)))

# Decode a lowercase hexadecimal ASCII byte into 0..15, or -1 if invalid.
def xar_hex_val(c):
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    else:
        return -1

# Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
def xar_bytes_to_hex_loop(b: str, i: int, n: int, acc: XarStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(b, i)
        return xar_bytes_to_hex_loop(b, al_wrap((i + 1)), n, cons(xar_hex_nibble((c & 15)), cons(xar_hex_nibble(((c >> 4) & 15)), acc)))

# Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
def xar_sha256_hex(s: str) -> str:
    raw = sha256(s)
    return xar_bytes_to_hex_loop(raw, 0, al_len(raw), None)

# Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
def xar_hex_char_p(c: int) -> bool:
    return ((al_bool((c >= 48)) and al_bool((c <= 57))) or (al_bool((c >= 97)) and al_bool((c <= 102))))

# Test whether an ASCII byte code is a decimal digit ('0'-'9').
def xar_digit_byte_p(c: int) -> bool:
    return (al_bool((c >= 48)) and al_bool((c <= 57)))

# Tail-recursively verify that every byte of a string satisfies a checked byte predicate.
def xar_str_all_bytes_loop(s: str, i: int, n: int, pred: Callable[[int], bool]) -> bool:
    if (i >= n):
        return True
    elif al_truthy(pred(al_at(s, i))):
        return xar_str_all_bytes_loop(s, al_wrap((i + 1)), n, pred)
    else:
        return None

# Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
def xar_hex64_p(s: Any) -> bool:
    return (
        (xar_str_all_bytes_loop(s, 0, 64, xar_hex_char_p) if al_num_eq(al_len(s), 64) else None)
        if stringp(s)
        else None
    )

# Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
def xar_bad_ctrl_byte_p(cc: int) -> bool:
    return (al_bool((cc < 32)) or al_bool(al_num_eq(cc, 127)))

# Reject ASCII control bytes without going through generic sequence indexing.
def xar_has_bad_ctrl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_truthy(xar_bad_ctrl_byte_p(al_at(s, i))):
        return True
    else:
        return xar_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a string contains any unsafe control byte.
def xar_has_bad_ctrl_p(s: Any) -> bool:
    if (s is None):
        return None
    else:
        return xar_has_bad_ctrl_loop(s, 0, al_len(s))

# Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
def xar_strip_one_nl(s: Any) -> str:
    if (s is None):
        return ""
    else:
        n = al_len(s)
        if ((n > 0) and al_num_eq(al_at(s, al_wrap((n - 1))), 10)):
            return al_sub(s, 0, al_wrap((n - 1)))
        else:
            return s

# Validate that a string is a non-empty unsigned ASCII decimal integer.
def xar_uint_str_p(s: Any) -> bool:
    return (
        (xar_str_all_bytes_loop(s, 0, al_len(s), xar_digit_byte_p) if (al_len(s) > 0) else None)
        if stringp(s)
        else None
    )

# Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
def xar_ws_byte_p(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
def xar_trim_right(s: str, lo: int, hi: int) -> int:
    if (hi <= lo):
        return lo
    elif al_truthy(xar_ws_byte_p(al_at(s, al_wrap((hi - 1))))):
        return xar_trim_right(s, lo, al_wrap((hi - 1)))
    else:
        return hi

# Strip leading and trailing ASCII whitespace, returning empty string for nil.
def xar_trim(s: Any) -> str:
    if (s is None):
        return ""
    else:
        n = al_len(s)
        lo = bytes_skip_ws(s, 0)
        hi = xar_trim_right(s, lo, n)
        return al_sub(s, lo, hi)

# Scan backward to find the last '/' separator in a path, or -1 if none.
def xar_last_slash(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xar_last_slash(s, al_wrap((i - 1)))

# Strip trailing slashes from a POSIX path while preserving root "/".
def xar_strip_trailing_slashes(path: str, hi: int) -> str:
    if ((hi > 1) and al_num_eq(al_at(path, al_wrap((hi - 1))), 47)):
        return xar_strip_trailing_slashes(path, al_wrap((hi - 1)))
    else:
        return al_sub(path, 0, hi)

# Return the parent directory portion of a POSIX path.
def xar_dirname(path: Any) -> str:
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return "."
    else:
        clean = xar_strip_trailing_slashes(path, al_len(path))
        n = al_len(clean)
        idx = xar_last_slash(clean, al_wrap((n - 1)))
        if (idx < 0):
            return "."
        elif al_num_eq(idx, 0):
            return "/"
        else:
            return al_sub(clean, 0, idx)

# Return the final path component of a POSIX path after stripping trailing slashes.
def xar_basename(path: Any) -> str:
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return ""
    else:
        clean = xar_strip_trailing_slashes(path, al_len(path))
        n = al_len(clean)
        idx = xar_last_slash(clean, al_wrap((n - 1)))
        if (idx < 0):
            return clean
        else:
            return al_sub(clean, al_wrap((idx + 1)), n)

# Join a directory and child entry name with a single slash separator.
def xar_path_join(dir: str, name: str) -> str:
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, -1), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Check whether a path is non-empty and starts with '/'.
def xar_abs_path_p(p: Any) -> bool:
    return (
        al_bool((not (p is None))) and
        (al_bool((al_len(p) > 0)) and al_bool(al_num_eq(al_at(p, 0), 47)))
    )

# Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
def xar_explicit_path(p: Any) -> Any:
    if ((p is None) or al_num_eq(al_len(p), 0) or (xar_last_slash(p, al_wrap((al_len(p) - 1))) >= 0)):
        return p
    else:
        return ("./" + p)

# Test whether a CLI token begins with '-'.
def xar_starts_with_dash_p(s: Any) -> bool:
    return (
        al_bool((not (s is None))) and
        (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 45)))
    )

# Compare needle bytes against haystack starting at pos.
def xar_match_at_loop(hay: str, pos: int, needle: str, j: int, nlen: int) -> bool:
    if (j >= nlen):
        return True
    elif al_num_eq(al_at(hay, al_wrap((pos + j))), al_at(needle, j)):
        return xar_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    else:
        return None

# Return true if needle occurs anywhere inside haystack.
def xar_str_contains_p(hay: Any, needle: Any) -> bool:
    return (
        al_bool((not (hay is None))) and
        (al_bool((not (needle is None))) and al_bool((string_find(hay, needle, 0) >= 0)))
    )

# Test list membership by structural equality.
def xar_str_list_contains_p[A](xs: list[A], target: A) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), target):
        return True
    else:
        return xar_str_list_contains_p(tail(xs), target)

# Format a nanosecond duration as milliseconds rounded to one decimal place.
def xar_format_ms(dt_ns: int) -> str:
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Lowercase the first character of a parse-lisp error message for consistent formatting.
def xar_lc_first(msg: Any) -> Any:
    if (stringp(msg) and (al_len(msg) > 0)):
        return (string_downcase(al_sub(msg, 0, 1)) + al_sub(msg, 1, al_len(msg)))
    else:
        return msg

# Split a path into non-empty segments without allocating for repeated slashes.
def xar_split_slashes_loop(s: str, start: int, n: int, acc: XarStrList) -> XarStrList:
    if (start >= n):
        return reverse(acc)
    else:
        hit = bytes_find_byte(s, start, 47)
        if (hit < 0):
            return reverse(cons(al_sub(s, start, n), acc))
        elif al_num_eq(hit, start):
            return xar_split_slashes_loop(s, al_wrap((start + 1)), n, acc)
        else:
            return xar_split_slashes_loop(s, al_wrap((hit + 1)), n, cons(al_sub(s, start, hit), acc))

# Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments.
def xar_split_slashes(s):
    if (s is None):
        return None
    else:
        return xar_split_slashes_loop(s, 0, al_len(s), None)

# Check whether a segment list contains "." or ".." dot-traversal segments.
def xar_has_dot_seg_p(segs):
    if (segs is None):
        return None
    elif (al_equal(head(segs), ".") or al_equal(head(segs), "..")):
        return True
    else:
        return xar_has_dot_seg_p(tail(segs))

# Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
# !caps: (!fs-ro !try)
def xar_try_read_file(path: str) -> XarResult:
    r = xa_try((lambda : read_file(path)))
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")):
        return cons(True, al_vec_get_or(r, 1, ""))
    else:
        ev = al_vec_get_or(r, 1, "read error")
        return cons(None, ("cannot read " + path + ": " + (ev if stringp(ev) else format_sexp(ev))))

# Safely read a regular file via non-blocking mmap-file under xa-try, returning (t . bytes) or (nil . msg).
# !caps: (!fs-ro !try)
def xar_try_mmap_file(path: str) -> XarResult:
    r = xa_try((lambda : mmap_file(path)))
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")):
        return cons(True, al_vec_get_or(r, 1, ""))
    else:
        ev = al_vec_get_or(r, 1, "read error")
        return cons(None, ("cannot read " + path + ": " + (ev if stringp(ev) else format_sexp(ev))))

# Read /proc/self/environ once for zero-fork environment lookups, returning (t . buf) or nil.
# !caps: (!fs-ro !try)
def xar_load_proc_env():
    r = xar_try_read_file("/proc/self/environ")
    if al_truthy(head(r)):
        return r
    else:
        return None

# Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
def xar_proc_env_find_loop(buf, pos, n, name, nlen):
    if (pos >= n):
        return None
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        elen = al_wrap((end - pos))
        if ((elen > nlen) and
            al_num_eq(al_at(buf, al_wrap((pos + nlen))), 61) and
            al_truthy(string_eq_at(buf, pos, name))):
            return cons(True, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1)))), end))
        else:
            return xar_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)

# Look up an environment variable from cached /proc/self/environ bytes, falling back to /bin/sh if procfs is absent.
# !caps: !exec
def xar_getenv(proc_env, name):
    if (not (proc_env is None)):
        buf = tail(proc_env)
        hit = xar_proc_env_find_loop(buf, 0, al_len(buf), name, al_len(name))
        if (hit is None):
            return None
        else:
            return tail(hit)
    else:
        sh_cmd = "IFS=' \t\n'; set -f; unset -f '[' test printf 2>/dev/null; case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
        ex = sys_exec(xar_safe_sh_argv(sh_cmd, ["_", name]), "")
        if al_num_eq(nth(0, ex), 0):
            return nth(1, ex)
        else:
            return None

# Split a single line on ASCII space/tab into non-empty tokens for /proc/self/status parsing.
def xar_split_ws_loop(s, i, n, start, acc):
    if (i >= n):
        return reverse((cons(al_sub(s, start, i), acc) if (i > start) else acc))
    elif (al_num_eq(al_at(s, i), 32) or al_num_eq(al_at(s, i), 9)):
        return xar_split_ws_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), (cons(al_sub(s, start, i), acc) if (i > start) else acc))
    else:
        return xar_split_ws_loop(s, al_wrap((i + 1)), n, start, acc)

# Parse Uid: and CapEff: lines from /proc/self/status to identify euid and DAC-bypass capabilities.
def xar_parse_proc_status_loop(buf, pos, n, uid_line, cap_line):
    if ((pos >= n) or ((not (uid_line is None)) and (not (cap_line is None)))):
        return cons(uid_line, cap_line)
    else:
        nl = bytes_find_byte(buf, pos, 10)
        end = (n if (nl < 0) else nl)
        llen = al_wrap((end - pos))
        nxt = (n if (nl < 0) else al_wrap((nl + 1)))
        if ((uid_line is None) and (llen >= 4) and al_truthy(string_eq_at(buf, pos, "Uid:"))):
            return xar_parse_proc_status_loop(buf, nxt, n, al_sub(buf, al_wrap((pos + 4)), end), cap_line)
        elif ((cap_line is None) and (llen >= 7) and al_truthy(string_eq_at(buf, pos, "CapEff:"))):
            return xar_parse_proc_status_loop(buf, nxt, n, uid_line, al_sub(buf, al_wrap((pos + 7)), end))
        else:
            return xar_parse_proc_status_loop(buf, nxt, n, uid_line, cap_line)

# Read /proc/self/status once and return #(ok uid-str unpriv-p), where unpriv-p guarantees kernel DAC enforces 0700/0600 ownership.
# !caps: (!fs-ro !try)
def xar_load_proc_status():
    r = xar_try_read_file("/proc/self/status")
    if (head(r) is None):
        return [None, None, None]
    else:
        buf = tail(r)
        parsed = xar_parse_proc_status_loop(buf, 0, al_len(buf), None, None)
        uid_raw = head(parsed)
        cap_raw = tail(parsed)
        if ((uid_raw is None) or (cap_raw is None)):
            return [None, None, None]
        else:
            utoks = xar_split_ws_loop(uid_raw, 0, al_len(uid_raw), 0, None)
            cap_s = xar_trim(cap_raw)
            if ((al_len(utoks) < 4) or
                (not al_truthy(xar_uint_str_p(nth(0, utoks)))) or
                (not al_truthy(xar_uint_str_p(nth(1, utoks)))) or
                (not al_truthy(xar_uint_str_p(nth(3, utoks)))) or
                (not al_num_eq(al_len(cap_s), 16)) or
                (not al_truthy(xar_str_all_bytes_loop(cap_s, 0, 16, xar_hex_char_p)))):
                return [None, None, None]
            else:
                ruid = nth(0, utoks)
                euid = nth(1, utoks)
                fsuid = nth(3, utoks)
                last_nib = xar_hex_val(al_at(cap_s, 15))
                unpriv = (
                    al_equal(ruid, euid) and
                    (
                        al_equal(euid, fsuid) and
                        (
                            al_bool((not al_equal(euid, "0"))) and
                            (al_bool((last_nib >= 0)) and al_bool(al_num_eq((last_nib & 6), 0)))
                        )
                    )
                )
                return [True, euid, unpriv]

# Skip k single-space-delimited fields starting at pos within [pos, end), returning the start index of the next field or -1.
def xar_skip_spaces_loop(buf, pos, end, k):
    if (k <= 0):
        return pos
    elif (pos >= end):
        return -1
    else:
        sp = bytes_find_byte(buf, pos, 32)
        if ((sp < 0) or (sp >= end)):
            return -1
        else:
            return xar_skip_spaces_loop(buf, al_wrap((sp + 1)), end, al_wrap((k - 1)))

# Parse a non-empty unsigned decimal integer in buf[pos..end) (at most 15 digits), returning nil on invalid bytes.
def xar_parse_uint_slice_loop(buf, i, end, acc):
    if (i >= end):
        return acc
    else:
        c = al_at(buf, i)
        if ((c >= 48) and (c <= 57)):
            return xar_parse_uint_slice_loop(buf, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        else:
            return None

# Parse an unsigned fixnum decimal integer from buf[pos..end), or return nil if empty, too long, or non-numeric.
def xar_parse_uint_slice(buf, pos, end):
    n = al_wrap((end - pos))
    if ((n <= 0) or (n > 15)):
        return None
    else:
        return xar_parse_uint_slice_loop(buf, pos, end, 0)

# Test in-place (zero allocations) whether buf[mp-s..mp-e) is a path-boundary prefix of canonical path p.
def xar_mount_prefix_at_p(buf, mp_s, mp_e, p, plen):
    mlen = al_wrap((mp_e - mp_s))
    if (mlen <= 0):
        return None
    elif (al_num_eq(mlen, 1) and al_num_eq(al_at(buf, mp_s), 47)):
        return xar_abs_path_p(p)
    elif (mlen > plen):
        return None
    elif al_num_eq(mlen, plen):
        return xar_match_at_loop(buf, mp_s, p, 0, mlen)
    else:
        return (xar_match_at_loop(buf, mp_s, p, 0, mlen) if al_num_eq(al_at(p, mlen), 47) else None)

# Locate the first matching mountinfo separator without accepting any hit past this line.
# Extract (fstype . super-options) from the same line, or return nil if malformed.
def xar_mountinfo_tail_in_line(buf: str, pos: int, end: int):
    dash = string_find(buf, " - ", pos)
    if ((dash < 0) or (dash > al_wrap((end - 3)))):
        return None
    else:
        ft_s = al_wrap((dash + 3))
        sp1 = bytes_find_byte(buf, ft_s, 32)
        ft_e = (end if ((sp1 < 0) or (sp1 > end)) else sp1)
        if (ft_e <= ft_s):
            return None
        else:
            ft = al_sub(buf, ft_s, ft_e)
            src_s = (al_wrap((ft_e + 1)) if (ft_e < end) else end)
            sp2 = (bytes_find_byte(buf, src_s, 32) if (src_s < end) else -1)
            sb_s = (al_wrap((sp2 + 1)) if ((sp2 >= 0) and (sp2 < end)) else end)
            sb_opts = (al_sub(buf, sb_s, end) if (sb_s < end) else "")
            return cons(ft, sb_opts)

# Collect all /proc/self/mountinfo entries whose mount point is a path-boundary prefix of p, allocating only for matching lines.
# Returns (t . entries) where each entry is #(mid pid mlen opts fstype sb-opts), or (nil . nil) on malformed matching lines.
def xar_mount_collect_loop(buf, pos, n, p, plen, acc):
    if (pos >= n):
        return cons(True, reverse(acc))
    else:
        nl = bytes_find_byte(buf, pos, 10)
        end = (n if (nl < 0) else nl)
        nxt = (n if (nl < 0) else al_wrap((nl + 1)))
        mp_s = xar_skip_spaces_loop(buf, pos, end, 4)
        if (mp_s < 0):
            return xar_mount_collect_loop(buf, nxt, n, p, plen, acc)
        else:
            mp_e = bytes_find_byte(buf, mp_s, 32)
            if ((mp_e < 0) or (mp_e >= end)):
                return xar_mount_collect_loop(buf, nxt, n, p, plen, acc)
            elif (not al_truthy(xar_mount_prefix_at_p(buf, mp_s, mp_e, p, plen))):
                return xar_mount_collect_loop(buf, nxt, n, p, plen, acc)
            else:
                sp0 = bytes_find_byte(buf, pos, 32)
                sp1 = (bytes_find_byte(buf, al_wrap((sp0 + 1)), 32) if ((sp0 >= 0) and (sp0 < end)) else -1)
                mid = (xar_parse_uint_slice(buf, pos, sp0) if ((sp0 >= 0) and (sp0 < end)) else None)
                pid = (xar_parse_uint_slice(buf, al_wrap((sp0 + 1)), sp1) if ((sp1 >= 0) and (sp1 < end)) else None)
                bs = bytes_find_byte(buf, mp_s, 92)
                has_bs = (al_bool((bs >= 0)) and al_bool((bs < mp_e)))
                opt_s = al_wrap((mp_e + 1))
                opt_e0 = bytes_find_byte(buf, opt_s, 32)
                opt_e = (end if ((opt_e0 < 0) or (opt_e0 > end)) else opt_e0)
                tail_2 = xar_mountinfo_tail_in_line(buf, opt_e, end)
                if ((mid is None) or (pid is None) or (tail_2 is None) or al_truthy(has_bs)):
                    return cons(None, None)
                else:
                    return xar_mount_collect_loop(buf, nxt, n, p, plen, cons([mid, pid, al_wrap((mp_e - mp_s)), al_sub(buf, opt_s, opt_e), head(tail_2), tail(tail_2)], acc))

# Test whether any collected mount entry has mount ID equal to target-mid.
def xar_mount_has_mid_p(cands, target_mid):
    if (cands is None):
        return None
    elif al_num_eq(al_at(head(cands), 0), target_mid):
        return True
    else:
        return xar_mount_has_mid_p(tail(cands), target_mid)

# Find the unique root mount entry (mount point "/" with self-parent or parent outside cands), returning nil if absent or ambiguous.
def xar_mount_find_root_loop(xs, cands, root):
    if (xs is None):
        return root
    else:
        m = head(xs)
        mid = al_at(m, 0)
        pid = al_at(m, 1)
        mlen = al_at(m, 2)
        if (al_num_eq(mlen, 1) and
            (al_num_eq(pid, mid) or (not al_truthy(xar_mount_has_mid_p(cands, pid))))):
            if (not (root is None)):
                return None
            else:
                return xar_mount_find_root_loop(tail(xs), cands, m)
        else:
            return xar_mount_find_root_loop(tail(xs), cands, root)

# Find a unique stacked over-mount child mounted at the exact same mount point as cur (follow_mount step).
def xar_mount_find_same_child_loop(xs, cur_mid, cur_mlen, hit):
    if (xs is None):
        if (hit is None):
            return cons(sym("none"), None)
        else:
            return cons(sym("ok"), hit)
    else:
        m = head(xs)
        if (al_num_eq(al_at(m, 1), cur_mid) and
            al_num_eq(al_at(m, 2), cur_mlen) and
            (not al_num_eq(al_at(m, 0), cur_mid))):
            if (not (hit is None)):
                return cons(sym("ambig"), None)
            else:
                return xar_mount_find_same_child_loop(tail(xs), cur_mid, cur_mlen, m)
        else:
            return xar_mount_find_same_child_loop(tail(xs), cur_mid, cur_mlen, hit)

# Find the unique direct child of cur at the shallowest strictly deeper prefix of p (matching Linux VFS left-to-right lookup).
def xar_mount_find_shallow_child_loop(xs, cur_mid, cur_mlen, best, best_mlen, ambig):
    if (xs is None):
        if al_truthy(ambig):
            return cons(sym("ambig"), None)
        elif (best is None):
            return cons(sym("none"), None)
        else:
            return cons(sym("ok"), best)
    else:
        m = head(xs)
        mlen = al_at(m, 2)
        if (al_num_eq(al_at(m, 1), cur_mid) and (mlen > cur_mlen)):
            if (mlen < best_mlen):
                return xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, m, mlen, None)
            elif al_num_eq(mlen, best_mlen):
                return xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, best, best_mlen, True)
            else:
                return xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, best, best_mlen, ambig)
        else:
            return xar_mount_find_shallow_child_loop(tail(xs), cur_mid, cur_mlen, best, best_mlen, ambig)

# Walk the Linux VFS mount tree from root to the active mount covering p, failing closed on ambiguity or cycles.
def xar_mount_walk_loop(cur, cands, steps):
    if (steps > 256):
        return None
    else:
        same = xar_mount_find_same_child_loop(cands, al_at(cur, 0), al_at(cur, 2), None)
        if al_eq(head(same), sym("ambig")):
            return None
        elif al_eq(head(same), sym("ok")):
            return xar_mount_walk_loop(tail(same), cands, al_wrap((steps + 1)))
        else:
            nxt = xar_mount_find_shallow_child_loop(cands, al_at(cur, 0), al_at(cur, 2), None, 2147483647, None)
            if al_eq(head(nxt), sym("ambig")):
                return None
            elif al_eq(head(nxt), sym("none")):
                return cur
            else:
                return xar_mount_walk_loop(tail(nxt), cands, al_wrap((steps + 1)))

# Resolve the active mountinfo entry #(mid pid mlen opts fstype sb-opts) covering canon-path respecting over-mounts, or nil on error.
def xar_mount_resolve(mnt_buf, canon_path):
    if ((mnt_buf is None) or
        (not al_truthy(xar_abs_path_p(canon_path))) or
        al_truthy(xar_has_bad_ctrl_p(canon_path)) or
        al_truthy(xar_str_contains_p(canon_path, " ")) or
        al_truthy(xar_str_contains_p(canon_path, "\\"))):
        return None
    else:
        col = xar_mount_collect_loop(mnt_buf, 0, al_len(mnt_buf), canon_path, al_len(canon_path), None)
        if (head(col) is None):
            return None
        else:
            cands = tail(col)
            root = xar_mount_find_root_loop(cands, cands, None)
            if (root is None):
                return None
            else:
                return xar_mount_walk_loop(root, cands, 0)

# Read /proc/self/mountinfo raw bytes once with zero forks for fast on-demand mount lookups.
# !caps: (!fs-ro !try)
def xar_load_mountinfo():
    r = xar_try_read_file("/proc/self/mountinfo")
    if al_truthy(head(r)):
        return tail(r)
    else:
        return None

# Check whether a comma-separated mount option string contains an exact option token (e.g. "noexec").
def xar_mount_has_opt_loop(opts, pos, n, target, tlen):
    if (pos >= n):
        return None
    else:
        comma = bytes_find_byte(opts, pos, 44)
        end = (n if (comma < 0) else comma)
        olen = al_wrap((end - pos))
        nxt = (n if (comma < 0) else al_wrap((comma + 1)))
        if (al_num_eq(olen, tlen) and al_truthy(xar_match_at_loop(opts, pos, target, 0, tlen))):
            return True
        else:
            return xar_mount_has_opt_loop(opts, nxt, n, target, tlen)

# Identify standard local Linux filesystems where kernel POSIX DAC strictly enforces mode 0700/0600 ownership.
def xar_posix_dac_fstype_p(ft):
    return (
        al_equal(ft, "ext4") or
        (
            al_equal(ft, "btrfs") or
            (
                al_equal(ft, "xfs") or
                (
                    al_equal(ft, "tmpfs") or
                    (
                        al_equal(ft, "ext3") or
                        (
                            al_equal(ft, "ext2") or
                            (
                                al_equal(ft, "ramfs") or
                                (
                                    al_equal(ft, "zfs") or
                                    (
                                        al_equal(ft, "f2fs") or
                                        (
                                            al_equal(ft, "jfs") or
                                            (al_equal(ft, "bcachefs") or (al_equal(ft, "reiserfs") or al_equal(ft, "overlay")))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Return true only when mountinfo confirms path's active mount resides on a strict POSIX-DAC local filesystem.
def xar_posix_dac_mount_p(mnt_buf, canon_path):
    hit = xar_mount_resolve(mnt_buf, canon_path)
    if (hit is None):
        return None
    else:
        return xar_posix_dac_fstype_p(al_at(hit, 4))

# Return true only when mountinfo confirms path's active mount does not carry the noexec option.
def xar_mount_exec_ok_p(mnt_buf, canon_path):
    hit = xar_mount_resolve(mnt_buf, canon_path)
    if (hit is None):
        return None
    else:
        opts = al_at(hit, 3)
        sb_opts = al_at(hit, 5)
        return (
            al_bool((not al_truthy(xar_mount_has_opt_loop(opts, 0, al_len(opts), "noexec", 6)))) and
            al_bool((not al_truthy(xar_mount_has_opt_loop(sb_opts, 0, al_len(sb_opts), "noexec", 6))))
        )

# Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG).
def xar_reg_stat_p(st):
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool(al_num_eq((nth(2, st) & 61440), 32768)))
    )

# Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR).
def xar_dir_stat_p(st):
    return (
        al_bool((not (st is None))) and
        (al_bool((not (nth(3, st) is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 16384)))
    )

# Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK).
def xar_symlink_stat_p(st):
    return (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 40960)))

# Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so runner checks print clean diagnostics.
# !caps: (!fs-ro !try)
def xar_try_stat(path: str) -> Any:
    r = xa_try((lambda : sys_stat(path)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
# !caps: (!fs-ro !try)
def xar_try_lstat(path: str) -> Any:
    r = xa_try((lambda : sys_lstat(path)))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Check via sys-stat that a path exists and is a regular file (S_IFREG).
# !caps: (!fs-ro !try)
def xar_regular_file_p(path: str) -> bool:
    return xar_reg_stat_p(xar_try_stat(path))

# Check via sys-stat that a path exists and is a directory.
# !caps: (!fs-ro !try)
def xar_dir_p(path: str) -> bool:
    return xar_dir_stat_p(xar_try_stat(path))

# Check via sys-stat that a non-directory path has at least one execute permission bit.
# !caps: (!fs-ro !try)
def xar_executable_p(path: str) -> bool:
    st = xar_try_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Verify via sanitized shell test -x that the current user actually has execute permission on path.
# !caps: !exec
def xar_exec_ok_slow_p(path: str) -> bool:
    return al_bool(al_num_eq(nth(
        0,
        sys_exec(
            xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f '[' test 2>/dev/null; [ -x \"$1\" ]", ["_", path]),
            ""
        )
    ), 0))

# Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount.
# !caps: (!fs-ro !exec !try)
def xar_exec_ok_p(path: str, mnts: Any) -> bool:
    st = xar_try_stat(path)
    if (not al_truthy(xar_reg_stat_p(st))):
        return None
    elif al_num_eq((nth(2, st) & 73), 0):
        return None
    elif al_num_eq((nth(2, st) & 73), 73):
        rp = xar_realpath(path)
        if ((not (rp is None)) and al_truthy(xar_mount_exec_ok_p(mnts, rp))):
            return True
        else:
            return xar_exec_ok_slow_p(path)
    else:
        return xar_exec_ok_slow_p(path)

# Read physical current working directory via sys-getcwd under xa-try, returning nil on error.
# !caps: (!fs-ro !try)
def xar_try_getcwd() -> Any:
    r = xa_try((lambda : sys_getcwd()))
    if (al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")) and
        al_truthy(xar_abs_path_p(al_vec_get_or(r, 1, None)))):
        return al_vec_get_or(r, 1, None)
    else:
        return None

# Iteratively resolve path segments from root '/', enforcing intermediate directory existence, trailing-slash directory semantics, and following symlinks up to 40 hops.
# !caps: (!fs-ro !try)
def xar_realpath_loop(cur: str, segs: XarStrList, hops: int, want_dir: bool) -> Any:
    if (hops > 40):
        return None
    elif (segs is None):
        if (al_truthy(want_dir) and (not al_truthy(xar_dir_stat_p(xar_try_lstat(cur))))):
            return None
        else:
            return cur
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xar_realpath_loop(cur, rem, hops, want_dir)
        elif al_equal(seg, ".."):
            if (not al_truthy(xar_dir_stat_p(xar_try_lstat(cur)))):
                return None
            else:
                return xar_realpath_loop(xar_dirname(cur), rem, hops, want_dir)
        else:
            next = xar_path_join(cur, seg)
            st = xar_try_lstat(next)
            if al_truthy(xar_symlink_stat_p(st)):
                tgt = sys_readlink(next)
                if ((tgt is None) or al_num_eq(al_len(tgt), 0) or al_truthy(xar_has_bad_ctrl_p(tgt))):
                    return None
                else:
                    ttrail = (al_bool((al_len(tgt) > 1)) and al_bool(al_num_eq(al_at(tgt, al_wrap((al_len(tgt) - 1))), 47)))
                    nwant = ((want_dir if al_truthy(want_dir) else ttrail) if (rem is None) else want_dir)
                    tsegs = xar_split_slashes(tgt)
                    if al_truthy(xar_abs_path_p(tgt)):
                        return xar_realpath_loop("/", append(tsegs, rem), al_wrap((hops + 1)), nwant)
                    else:
                        return xar_realpath_loop(cur, append(tsegs, rem), al_wrap((hops + 1)), nwant)
            elif (rem is None):
                if (al_truthy(want_dir) and (not al_truthy(xar_dir_stat_p(st)))):
                    return None
                else:
                    return next
            elif al_truthy(xar_dir_stat_p(st)):
                return xar_realpath_loop(next, rem, hops, want_dir)
            else:
                return None

# Resolve canonical absolute path with zero subprocess forks using sys-getcwd, sys-lstat, and sys-readlink.
# !caps: (!fs-ro !try)
def xar_realpath(path: Any) -> Any:
    if ((path is None) or al_num_eq(al_len(path), 0) or al_truthy(xar_has_bad_ctrl_p(path))):
        return None
    else:
        want_dir = (
            al_bool((al_len(path) > 1)) and
            al_bool(al_num_eq(al_at(path, al_wrap((al_len(path) - 1))), 47))
        )
        if al_truthy(xar_abs_path_p(path)):
            return xar_realpath_loop("/", xar_split_slashes(path), 0, want_dir)
        else:
            cwd = xar_try_getcwd()
            if (cwd is None):
                return None
            else:
                return xar_realpath_loop("/", xar_split_slashes(xar_path_join(cwd, path)), 0, want_dir)

# Return POSIX logical CWD ($PWD when valid existing directory resolving to physical CWD, else sys-getcwd) with zero forks.
# !caps: (!fs-ro !exec !try)
def xar_logical_cwd(proc_env: Any) -> Any:
    phys = xar_try_getcwd()
    if (phys is None):
        return None
    else:
        pwd_raw = xar_getenv(proc_env, "PWD")
        if ((not (pwd_raw is None)) and
            al_truthy(xar_abs_path_p(pwd_raw)) and
            (not al_truthy(xar_has_bad_ctrl_p(pwd_raw)))):
            pwd_clean = xar_strip_trailing_slashes(pwd_raw, al_len(pwd_raw))
            if ((not al_truthy(xar_has_dot_seg_p(xar_split_slashes(pwd_clean)))) and
                al_truthy(xar_dir_p(pwd_clean)) and
                al_equal(xar_realpath(pwd_clean), phys)):
                return pwd_clean
            else:
                return phys
        else:
            return phys

# Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
# !caps: (!fs-ro !try)
def xar_walk_abs_symlink_stack(segs: XarStrList, stk: XarStrList) -> Any:
    if (segs is None):
        return None
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xar_walk_abs_symlink_stack(rem, stk)
        elif al_equal(seg, ".."):
            return xar_walk_abs_symlink_stack(rem, (None if (stk is None) else tail(stk)))
        else:
            next = (("/" + seg) if (stk is None) else (head(stk) + "/" + seg))
            st = xar_try_lstat(next)
            if al_truthy(xar_symlink_stat_p(st)):
                os = (xar_apple_os_symlink_target(next) if (stk is None) else None)
                if (os is None):
                    return next
                else:
                    return xar_walk_abs_symlink_stack(rem, [os, "/private"])
            else:
                return xar_walk_abs_symlink_stack(rem, cons(next, stk))

# Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
# !caps: (!fs-ro !try)
def xar_walk_rel_symlink_stack(segs: XarStrList, stk: Any) -> Any:
    if (segs is None):
        return None
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xar_walk_rel_symlink_stack(rem, stk)
        elif al_equal(seg, ".."):
            if ((not (stk is None)) and (not al_equal(head(head(stk)), ".."))):
                return xar_walk_rel_symlink_stack(rem, tail(stk))
            else:
                next = (".." if (stk is None) else (tail(head(stk)) + "/.."))
                return xar_walk_rel_symlink_stack(rem, cons(cons("..", next), stk))
        else:
            next = (seg if (stk is None) else (tail(head(stk)) + "/" + seg))
            st = xar_try_lstat(next)
            if al_truthy(xar_symlink_stat_p(st)):
                return next
            else:
                return xar_walk_rel_symlink_stack(rem, cons(cons(seg, next), stk))

# Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
# !caps: (!fs-ro !try)
def xar_check_abs_symlink_hit(abs_path: str) -> Any:
    return xar_walk_abs_symlink_stack(xar_split_slashes(abs_path), None)

# Check every incrementally-pushed prefix of a relative path without prepending $PWD.
# !caps: (!fs-ro !try)
def xar_check_rel_symlink_hit(rel_path: str) -> Any:
    return xar_walk_rel_symlink_stack(xar_split_slashes(rel_path), None)

# Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
# !caps: (!fs-ro !try)
def xar_mod_path_symlink_hit(path: Any) -> Any:
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xar_has_bad_ctrl_p(path)):
        return path
    else:
        clean = xar_strip_trailing_slashes(path, al_len(path))
        if al_truthy(xar_abs_path_p(clean)):
            return xar_check_abs_symlink_hit(clean)
        else:
            return xar_check_rel_symlink_hit(clean)

# Walk every prefix component of a writable cache path (expanding logical $PWD for relative paths) via sys-lstat and return the first symlink found.
# !caps: (!fs-ro !exec !try)
def xar_path_symlink_hit(path: Any, proc_env: Any) -> Any:
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xar_has_bad_ctrl_p(path)):
        return path
    else:
        clean = xar_strip_trailing_slashes(path, al_len(path))
        if al_truthy(xar_abs_path_p(clean)):
            return xar_check_abs_symlink_hit(clean)
        else:
            lcwd = xar_logical_cwd(proc_env)
            if (lcwd is None):
                return path
            else:
                return xar_check_abs_symlink_hit(xar_path_join(lcwd, clean))

# Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe; without /proc
# (macOS) fall back to argv0 when absolute or containing '/' (`build/alien-run`, canonicalized against the CWD).
# !caps: (!fs-ro !try)
def xar_real_self_exe(argv0: str) -> str:
    lnk = sys_readlink("/proc/self/exe")
    if ((not (lnk is None)) and (al_len(lnk) > 1) and al_truthy(xar_abs_path_p(lnk))):
        return lnk
    elif al_truthy(xar_abs_path_p(argv0)):
        rp = xar_realpath(argv0)
        if (not (rp is None)):
            return rp
        else:
            return argv0
    elif ((al_len(argv0) > 0) and (string_find(argv0, "/", 0) >= 0)):
        rp = xar_realpath(argv0)
        if (stringp(rp) and al_truthy(xar_abs_path_p(rp))):
            return rp
        else:
            return ""
    else:
        return ""

# Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
# every macOS install ships is a regular file, so every Linux code path stays unchanged.
# !caps: (!fs-ro !try)
def xar_host_is_macos_p() -> bool:
    return (
        xar_regular_file_p("/System/Library/CoreServices/SystemVersion.plist")
        if (xar_try_lstat("/proc/self") is None)
        else None
    )

# Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
# on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
# !caps: (!fs-ro !try)
def xar_apple_os_symlink_target(p: str) -> Any:
    if ((al_equal(p, "/tmp") or al_equal(p, "/var")) and al_truthy(xar_host_is_macos_p())):
        r = xa_try((lambda : sys_readlink(p)))
        tg = (al_at(r, 1) if al_eq(al_at(r, 0), sym("ok")) else None)
        phys = ("/private" + p)
        if (stringp(tg) and
            (al_equal(tg, ("private" + p)) or al_equal(tg, phys)) and
            (not al_truthy(xar_symlink_stat_p(xar_try_lstat("/private")))) and
            (not al_truthy(xar_symlink_stat_p(xar_try_lstat(phys)))) and
            al_truthy(xar_dir_p(phys))):
            return phys
        else:
            return None
    else:
        return None

# POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
# runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %i %Y %Z %s %f %A), `cm_d` applies a directory mode
# clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
# mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
def xar_sh_portable_fns() -> str:
    return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %i*) _so=\"$_so%i\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "

# Return the canonical directory containing the running executable, or "" when unknown.
# !caps: (!fs-ro !try)
def xar_real_self_dir(argv0: str) -> str:
    exe = xar_real_self_exe(argv0)
    if al_truthy(xar_abs_path_p(exe)):
        return xar_dirname(exe)
    else:
        return ""

# POSIX shell trust predicates for PATH tool discovery (matching tools/xa_cli.aln plus non-UPG group-write and
# intermediate symlink-hop checks): unsets shadow functions incl. '['/true, skips empty/relative/dot PATH entries,
# verifies owner under $HOME, and rejects world/untrusted-group writable hits, intermediate symlink dirs, and ancestors.
def xar_sh_trust_fns() -> str:
    return "IFS=' \t\n'; set -f; unset -f '[' test true ls id getent readlink printf 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_uw() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; under_home() { case \"${HOME-}\" in /*) ;; *) return 1;; esac; h=\"${HOME-}\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || :); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || :); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chain_ok() { _p=\"$1\"; _hops=0; while :; do case \"$_p\" in /*) ;; *) return 1;; esac; _cur=\"/\"; _rem=\"${_p#/}\"; while [ -n \"$_rem\" ]; do _seg=\"${_rem%%/*}\"; if [ \"$_seg\" = \"$_rem\" ]; then _rem=\"\"; else _rem=\"${_rem#*/}\"; fi; anc_ok \"$_cur\" || return 1; case \"$_seg\" in ''|.) continue;; ..) if [ \"$_cur\" != \"/\" ]; then _cur=\"${_cur%/*}\"; [ -n \"$_cur\" ] || _cur=\"/\"; fi; continue;; esac; if [ \"$_cur\" = \"/\" ]; then _nxt=\"/$_seg\"; else _nxt=\"$_cur/$_seg\"; fi; if [ -L \"$_nxt\" ]; then no_uw \"$_cur\" || return 1; if under_home \"$_cur\"; then chk \"$_cur\" || return 1; fi; _hops=$((_hops + 1)); [ \"$_hops\" -le 40 ] || return 1; _tgt=$(PATH=/usr/bin:/bin readlink -- \"$_nxt\" 2>/dev/null) || return 1; [ -n \"$_tgt\" ] || return 1; case \"$_tgt\" in /*) _p=\"$_tgt\";; *) if [ \"$_cur\" = \"/\" ]; then _p=\"/$_tgt\"; else _p=\"$_cur/$_tgt\"; fi;; esac; if [ -n \"$_rem\" ]; then _p=\"$_p/$_rem\"; fi; continue 2; fi; _cur=\"$_nxt\"; done; return 0; done; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; chain_ok \"$1\" || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_uw \"$hd\" && no_uw \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_uw \"$rhd\" && no_uw \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _nl='\n'; _ifs=\"$IFS\"; IFS=:; set -f; for _d in ${PATH-}; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d\" in *\"$_nl\"*) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; while [ \"${#_d}\" -gt 1 ]; do case \"$_d\" in */) _d=\"${_d%/}\";; *) break;; esac; done; if [ \"$_d\" = / ]; then _p=\"/$1\"; else _p=\"$_d/$1\"; fi; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )"

# Resolve a bare binary name on trusted absolute PATH entries, skipping empty/relative/dot entries and verifying owner/permissions.
# !caps: (!fs-ro !exec !try)
def xar_which(name: str) -> Any:
    if (al_num_eq(al_len(name), 0) or
        al_equal(name, ".") or
        al_equal(name, "..") or
        (bytes_find_byte(name, 0, 47) >= 0) or
        al_truthy(xar_has_bad_ctrl_p(name))):
        return None
    else:
        ex = sys_exec(
            [
                "/usr/bin/env",
                "-u",
                "SHELLOPTS",
                "-u",
                "BASHOPTS",
                "/bin/sh",
                "-c",
                (xar_sh_trust_fns() + "; case \"$1\" in ''|.|..|*/*) exit 1;; esac; path_hit \"$1\""),
                "_",
                name
            ],
            ""
        )
        rc = nth(0, ex)
        out = xar_strip_one_nl(nth(1, ex))
        if (al_num_eq(rc, 0) and
            al_truthy(xar_abs_path_p(out)) and
            (not al_truthy(xar_has_bad_ctrl_p(out))) and
            al_truthy(xar_regular_file_p(out)) and
            al_truthy(xar_executable_p(out))):
            return out
        else:
            return None

# Join candidate binary names onto an absolute directory path for sibling probing.
def xar_join_abs_all(dir: str, names: XarStrList, acc: XarStrList) -> XarStrList:
    if (names is None):
        return reverse(acc)
    else:
        p = (xar_path_join(dir, head(names)) if al_truthy(xar_abs_path_p(dir)) else "")
        return xar_join_abs_all(dir, tail(names), cons(p, acc))

# Return true when `p` is an absolute path without `/.`, `/..`, or `//` components (already canonical if symlink-free).
# local
def xar_abs_clean_p(p: str) -> bool:
    return (
        (
            al_bool((string_find(p, "//", 0) < 0)) and
            (
                al_bool((string_find(p, "/./", 0) < 0)) and
                (
                    al_bool((string_find(p, "/../", 0) < 0)) and
                    (
                        al_bool((not ((al_len(p) >= 2) and al_equal(al_sub(p, al_wrap((al_len(p) - 2)), al_len(p)), "/.")))) and
                        al_bool((not ((al_len(p) >= 3) and al_equal(al_sub(p, al_wrap((al_len(p) - 3)), al_len(p)), "/.."))))
                    )
                )
            )
        )
        if al_truthy(xar_abs_path_p(p))
        else None
    )

# Return the first regular, executable path from a candidate list, skipping `xar-realpath` when already canonical under `self-dir`.
# !caps: (!fs-ro !exec !try)
def xar_probe_exec(paths: XarStrList, mnts: Any) -> Any:
    if (paths is None):
        return None
    else:
        p = head(paths)
        if ((not (p is None)) and (al_len(p) > 0) and al_truthy(xar_exec_ok_p(p, mnts))):
            if (al_truthy(xar_abs_clean_p(p)) and al_truthy(xar_reg_stat_p(xar_try_lstat(p)))):
                return p
            else:
                rp = xar_realpath(p)
                if (not (rp is None)):
                    return rp
                else:
                    return p
        else:
            return xar_probe_exec(tail(paths), mnts)

# Search candidate binary names on trusted PATH and return the first hit.
# !caps: (!fs-ro !exec !try)
def xar_which_first(names: XarStrList) -> Any:
    if (names is None):
        return None
    else:
        hit = xar_which(head(names))
        if (not (hit is None)):
            return hit
        else:
            return xar_which_first(tail(names))

# Resolve an explicit or auto-discovered helper binary (sibling of self or trusted PATH; never untrusted CWD).
# !caps: (!fs-ro !exec !try)
def xar_resolve_tool(explicit: Any, self_dir: str, names: XarStrList, label: str, flag: str, mnts: Any) -> XarResult:
    if (not (explicit is None)):
        if (al_num_eq(al_len(explicit), 0) or al_truthy(xar_has_bad_ctrl_p(explicit))):
            return cons(None, (label + " binary path is invalid"))
        else:
            ep = xar_explicit_path(explicit)
            if (not al_truthy(xar_regular_file_p(ep))):
                return cons(None, (label + " binary not found: " + explicit))
            elif (not al_truthy(xar_exec_ok_p(ep, mnts))):
                return cons(None, (label + " binary is not executable: " + explicit))
            else:
                rp = xar_realpath(ep)
                return cons(True, (rp if (not (rp is None)) else ep))
    else:
        sib = xar_probe_exec(xar_join_abs_all(self_dir, names, None), mnts)
        if (not (sib is None)):
            return cons(True, sib)
        else:
            wh = xar_which_first(names)
            if (not (wh is None)):
                return cons(True, wh)
            else:
                return cons(
                    None,
                    ("no native " + al_list_head_or(names, label) + " found (pass " + flag + " <path> or run 'make all')")
                )

# Detect the Alien repository root strictly from the runner's or CLI's own build/ parent directory (never untrusted CWD).
# !caps: (!fs-ro !try)
def xar_detect_repo_root(self_dir: str, cli_path: str) -> Any:
    self_parent = (
        xar_dirname(self_dir)
        if (al_truthy(xar_abs_path_p(self_dir)) and al_equal(xar_basename(self_dir), "build"))
        else None
    )
    cli_dir = (xar_dirname(cli_path) if al_truthy(xar_abs_path_p(cli_path)) else "")
    cli_parent = (
        xar_dirname(cli_dir)
        if (al_truthy(xar_abs_path_p(cli_dir)) and al_equal(xar_basename(cli_dir), "build"))
        else None
    )
    if ((not (self_parent is None)) and al_truthy(xar_dir_p(self_parent))):
        return self_parent
    elif ((not (cli_parent is None)) and al_truthy(xar_dir_p(cli_parent))):
        return cli_parent
    else:
        return None

# Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
# !caps: (!fs-ro !try)
def xar_resolve_lib_dir(explicit: Any, repo_root: Any) -> XarResult:
    if (not (explicit is None)):
        if (al_num_eq(al_len(explicit), 0) or al_truthy(xar_has_bad_ctrl_p(explicit))):
            return cons(None, ("--lib-dir is invalid: " + explicit))
        else:
            shit = xar_mod_path_symlink_hit(explicit)
            if (not (shit is None)):
                return cons(None, ("Security error: refusing symlinked --lib-dir path: " + shit))
            elif (not al_truthy(xar_dir_p(explicit))):
                return cons(None, ("--lib-dir is not an existing directory: " + explicit))
            else:
                return cons(True, explicit)
    elif (repo_root is None):
        return cons(True, None)
    else:
        cand = xar_path_join(repo_root, "lib")
        if (al_truthy(xar_dir_p(cand)) and (xar_mod_path_symlink_hit(cand) is None)):
            return cons(True, cand)
        else:
            return cons(True, None)

# Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
# !caps: !exec
def xar_mktemp_dir(pfx: str) -> XarResult:
    ex = sys_exec(
        xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"", ["_", pfx]),
        ""
    )
    rc = nth(0, ex)
    out = nth(1, ex)
    if (al_num_eq(rc, 0) and (al_len(out) > 0) and (not al_truthy(xar_has_bad_ctrl_p(out)))):
        return cons(True, out)
    else:
        return cons(None, "failed to create private temporary directory")

# Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
# !caps: !exec
def xar_mktemp_dir_in(parent: str, pfx: str) -> XarResult:
    ex = sys_exec(
        xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"", ["_", parent, pfx]),
        ""
    )
    rc = nth(0, ex)
    out = nth(1, ex)
    if (al_num_eq(rc, 0) and (al_len(out) > 0) and (not al_truthy(xar_has_bad_ctrl_p(out)))):
        return cons(True, out)
    else:
        return cons(None, "failed to create staging directory in cache")

# Recursively delete a temporary directory created by alien-run.
# !caps: !exec
def xar_rm_temp_dir(dir: Any) -> Any:
    if ((not (dir is None)) and (al_len(dir) > 0)):
        _ = sys_exec(["rm", "-rf", "--", dir], "")
        return None
    else:
        return None

# Decode an ASCII hexadecimal byte ('0'-'9', 'a'-'f', 'A'-'F') into 0..15, or -1 if invalid.
def xar_hex_val_ci(c: int) -> int:
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    else:
        return -1

# Tail-recursively parse a non-empty hexadecimal unsigned integer string (at most 14 digits), returning nil on invalid bytes.
def xar_parse_hex_uint_loop(s: str, i: int, n: int, acc: int) -> Any:
    if (i >= n):
        return acc
    else:
        v = xar_hex_val_ci(al_at(s, i))
        if (v < 0):
            return None
        else:
            return xar_parse_hex_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc << 4)) + v)))

# Parse a non-empty ASCII hexadecimal unsigned integer (e.g. stat %f mode), returning nil on malformed input.
def xar_parse_hex_uint(s: Any) -> Any:
    n = (al_len(s) if stringp(s) else 0)
    if (al_num_eq(n, 0) or (n > 14)):
        return None
    else:
        return xar_parse_hex_uint_loop(s, 0, n, 0)

# Split on a single byte, preserving empty fields (or omitting the last empty field for lines).
def xar_split_byte_loop(s: str, start: int, n: int, sep: int, omit_final_empty: bool, acc: XarStrList) -> XarStrList:
    if (start >= n):
        return reverse((acc if al_truthy(omit_final_empty) else cons("", acc)))
    else:
        hit = bytes_find_byte(s, start, sep)
        if (hit < 0):
            return reverse(cons(al_sub(s, start, n), acc))
        else:
            return xar_split_byte_loop(s, al_wrap((hit + 1)), n, sep, omit_final_empty, cons(al_sub(s, start, hit), acc))

# Parse one pipe-delimited stat line (%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z) into #(mode-int uid-str nlink-str fp-str), or nil.
def xar_parse_stat_rec(line: str) -> Any:
    fs = xar_split_byte_loop(line, 0, al_len(line), 124, None, None)
    if (not al_num_eq(al_len(fs), 10)):
        return None
    else:
        mode_s = nth(0, fs)
        uid_s = nth(1, fs)
        nlink_s = nth(2, fs)
        dev_s = nth(3, fs)
        ino_s = nth(4, fs)
        sz_s = nth(5, fs)
        mt_s = nth(6, fs)
        ct_s = nth(7, fs)
        mns_s = nth(8, fs)
        cns_s = nth(9, fs)
        mode_i = xar_parse_hex_uint(mode_s)
        if ((mode_i is None) or
            (not al_truthy(xar_uint_str_p(uid_s))) or
            (not al_truthy(xar_uint_str_p(nlink_s))) or
            (not al_truthy(xar_uint_str_p(dev_s))) or
            (not al_truthy(xar_uint_str_p(ino_s))) or
            (not al_truthy(xar_uint_str_p(sz_s))) or
            al_num_eq(al_len(mt_s), 0) or
            al_num_eq(al_len(ct_s), 0) or
            al_num_eq(al_len(mns_s), 0) or
            al_num_eq(al_len(cns_s), 0)):
            return None
        else:
            return [
                mode_i,
                uid_s,
                nlink_s,
                (dev_s + ":" + ino_s + ":" + sz_s + ":" + mt_s + ":" + ct_s + ":" + mns_s + ":" + cns_s + ":" + mode_s)
            ]

# Parse a list of stat output lines into parsed records, returning nil if any line is malformed.
def xar_parse_stat_lines_loop(lines: XarStrList, acc: Any) -> Any:
    if (lines is None):
        return reverse(acc)
    else:
        rec = xar_parse_stat_rec(head(lines))
        if (rec is None):
            return None
        else:
            return xar_parse_stat_lines_loop(tail(lines), cons(rec, acc))

# Query authoritative kernel stat metadata (mode/uid/nlink/dev/ino/size/mtime/ctime) for paths in one direct stat call (no shell).
# macOS BSD stat prints the same ten fields via `stat [-L] -f` (%Xp hex mode, %l nlink, %z size, %m/%c and %Sm/%Sc).
# !caps: (!fs-ro !exec !try)
def xar_stat_batch(follow_p: bool, paths: XarStrList) -> XarResult:
    bsd = xar_host_is_macos_p()
    flags = ((
        ["-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
        if al_truthy(follow_p)
        else ["-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
    ) if al_truthy(bsd) else [("-Lc" if al_truthy(follow_p) else "-c"), "%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z"])
    cmd = cons("stat", append(flags, cons("--", paths)))
    ex = sys_exec(cmd, "")
    rc = nth(0, ex)
    out = nth(1, ex)
    if (not al_num_eq(rc, 0)):
        return cons(None, "stat failed")
    else:
        lines = xar_split_byte_loop(out, 0, al_len(out), 10, True, None)
        recs = (xar_parse_stat_lines_loop(lines, None) if al_num_eq(al_len(lines), al_len(paths)) else None)
        if (recs is None):
            return cons(None, "unexpected stat output")
        else:
            return cons(True, recs)

# Verify that a stat record is a non-symlink mode-0700 directory owned by uid-str.
def xar_stat_rec_dir_0700_p(rec: Any, uid_str: str) -> bool:
    return (
        al_bool((not (rec is None))) and
        (
            al_bool(al_num_eq((al_at(rec, 0) & 61440), 16384)) and
            (al_bool(al_num_eq((al_at(rec, 0) & 4095), 448)) and al_equal(al_at(rec, 1), uid_str))
        )
    )

# Verify that a stat record is a non-symlink regular file with exact permission bits, owner uid-str, and nlink == 1.
def xar_stat_rec_reg_p(rec: Any, uid_str: str, want_mode: int) -> bool:
    return (
        al_bool((not (rec is None))) and
        (
            al_bool(al_num_eq((al_at(rec, 0) & 61440), 32768)) and
            (
                al_bool(al_num_eq((al_at(rec, 0) & 4095), want_mode)) and
                (al_equal(al_at(rec, 1), uid_str) and al_equal(al_at(rec, 2), "1"))
            )
        )
    )

# Verify that a stat record is a non-symlink regular file (S_IFREG).
def xar_stat_rec_any_reg_p(rec: Any) -> bool:
    return (al_bool((not (rec is None))) and al_bool(al_num_eq((al_at(rec, 0) & 61440), 32768)))

# Compute authoritative stat fingerprints (canonical-path:dev:ino:size:mtime:ctime:mode) for compiler and CLI binaries.
# !caps: (!fs-ro !exec !try)
def xar_stat_fingerprint(compiler: str, cli: str) -> XarResult:
    rp1 = xar_realpath(compiler)
    rp2 = xar_realpath(cli)
    p1 = (rp1 if (not (rp1 is None)) else compiler)
    p2 = (rp2 if (not (rp2 is None)) else cli)
    sr = xar_stat_batch(True, [compiler, cli])
    if (head(sr) is None):
        return cons(None, "failed to stat compiler/CLI binaries for cache fingerprint")
    else:
        recs = tail(sr)
        r1 = nth(0, recs)
        r2 = nth(1, recs)
        return cons(True, (p1 + ":" + al_at(r1, 3) + "\n" + p2 + ":" + al_at(r2, 3)))

# Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg).
def xar_parse_lisp(src: str) -> XarResult:
    r = try_parse_lisp(src)
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")):
        return cons(True, al_vec_get_or(r, 1, None))
    else:
        return cons(None, xar_lc_first(al_vec_get_or(r, 1, "")))

# Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
def xar_ascii_tolower(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# Test whether the 6 bytes at index i spell 'import' case-insensitively.
def xar_import_at_p(s: str, i: int, n: int) -> bool:
    return (
        al_bool((al_wrap((i + 6)) <= n)) and
        (
            al_bool(al_num_eq(xar_ascii_tolower(al_at(s, i)), 105)) and
            (
                al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 1)))), 109)) and
                (
                    al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 2)))), 112)) and
                    (
                        al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 3)))), 111)) and
                        (
                            al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 4)))), 114)) and
                            al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 5)))), 116))
                        )
                    )
                )
            )
        )
    )

# Probe only possible initial bytes of a mixed-case import token, skipping intervening bytes natively.
# local
def xar_find_import_loop(s: str, i: int, n: int, initial: int) -> bool:
    p = bytes_find_byte(s, i, initial)
    return (
        (
            al_or(xar_import_at_p(s, p, n), lambda: xar_find_import_loop(s, al_wrap((p + 1)), n, initial))
            if (al_wrap((p + 6)) <= n)
            else None
        )
        if (p >= 0)
        else None
    )

# Fall back to AST scanning on any case of `import` or a possible escaped symbol.
def xar_may_have_import_p(s: Any) -> bool:
    return (
        (
            True
            if (bytes_find_byte(s, 0, 124) >= 0)
            else (
                True
                if (bytes_find_byte(s, 0, 92) >= 0)
                else (
                    lambda n:
                        al_or(xar_find_import_loop(s, 0, n, 105), lambda: xar_find_import_loop(s, 0, n, 73))
                )(al_len(s))
            )
        )
        if (not (s is None))
        else None
    )

# Check whether a byte is a valid leading character of a module segment (letter or underscore).
def xar_mod_seg_start_p(c: int) -> bool:
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
def xar_mod_seg_char_p(c: int) -> bool:
    return al_or(
        xar_mod_seg_start_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
def xar_valid_mod_name_loop(s: str, i: int, n: int, seg_len: int, seg_cnt: int) -> bool:
    if (i >= n):
        return (al_bool((seg_len > 0)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if (al_num_eq(seg_len, 0) or (seg_cnt >= 8)):
                return None
            else:
                return xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
        elif al_num_eq(seg_len, 0):
            if al_truthy(xar_mod_seg_start_p(c)):
                return xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            else:
                return None
        elif al_truthy(xar_mod_seg_char_p(c)):
            return xar_valid_mod_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        else:
            return None

# Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...).
def xar_valid_mod_name_p(name: Any) -> bool:
    if ((name is None) or (not stringp(name))):
        return None
    else:
        n = al_len(name)
        if (al_num_eq(n, 0) or (n > 64)):
            return None
        else:
            return xar_valid_mod_name_loop(name, 0, n, 0, 1)

# Tail-recursively split a validated dotted module name on '.' into relative path segments.
def xar_split_mod_segs_loop(s: str, i: int, n: int, start: int, acc: XarStrList) -> XarStrList:
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), 46):
        return xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(al_sub(s, start, i), acc))
    else:
        return xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Split a module name like 'sh' into relative directory and filename segments.
def xar_split_mod_segs(name: str) -> XarStrList:
    return xar_split_mod_segs_loop(name, 0, al_len(name), 0, None)

# Walk module segments below an already-validated root via sys-lstat, refusing symlinks and non-regular leaves.
# !caps: (!fs-ro !try)
def xar_probe_mod_segs_loop(cur: str, segs: XarStrList) -> XarTagResult:
    if (tail(segs) is None):
        leaf = xar_path_join(cur, (head(segs) + ".aln"))
        st = xar_try_lstat(leaf)
        if (st is None):
            return cons(sym("missing"), None)
        elif al_truthy(xar_symlink_stat_p(st)):
            return cons(sym("sec"), ("Security error: refusing symlinked module path: " + leaf))
        elif (not al_truthy(xar_reg_stat_p(st))):
            return cons(sym("sec"), ("Security error: module path is not a regular file: " + leaf))
        else:
            return cons(sym("ok"), leaf)
    else:
        next = xar_path_join(cur, head(segs))
        st = xar_try_lstat(next)
        if (st is None):
            return cons(sym("missing"), None)
        elif al_truthy(xar_symlink_stat_p(st)):
            return cons(sym("sec"), ("Security error: refusing symlinked module path: " + next))
        elif (not al_truthy(xar_dir_stat_p(st))):
            return cons(sym("missing"), None)
        else:
            return xar_probe_mod_segs_loop(next, tail(segs))

# Pre-validate a module search root once (control chars, symlink-free prefix, and directory check) for repeated DFS lookups.
# local
# !caps: (!fs-ro !try)
def xar_prep_mod_root(root: Any) -> XarTagResult:
    if ((root is None) or al_num_eq(al_len(root), 0)):
        return cons(sym("missing"), None)
    elif al_truthy(xar_has_bad_ctrl_p(root)):
        return cons(sym("sec"), ("Security error: invalid search root: " + root))
    else:
        clean = xar_strip_trailing_slashes(root, al_len(root))
        shit = xar_mod_path_symlink_hit(clean)
        if (not (shit is None)):
            return cons(sym("sec"), ("Security error: refusing symlinked module path: " + shit))
        else:
            st = xar_try_lstat(clean)
            if (not al_truthy(xar_dir_stat_p(st))):
                return cons(sym("missing"), None)
            else:
                return cons(sym("ok"), clean)

# Probe a module under an already-validated search root descriptor without repeating ancestor lstat walks.
# local
# !caps: (!fs-ro !try)
def xar_probe_prepped_root(prep: XarTagResult, segs: XarStrList) -> XarTagResult:
    if al_eq(head(prep), sym("ok")):
        return xar_probe_mod_segs_loop(tail(prep), segs)
    else:
        return prep

# Locate an imported module file using pre-validated entry-dir and lib-dir descriptors.
# local
# !caps: (!fs-ro !try)
def xar_find_mod_file_prepped(mod_name: str, entry_r: XarTagResult, lib_r: XarTagResult, entry_dir: str, lib_dir: Any) -> XarTagResult:
    if (not al_truthy(xar_valid_mod_name_p(mod_name))):
        return cons(sym("err"), ("Security error: invalid module name: " + mod_name))
    else:
        segs = xar_split_mod_segs(mod_name)
        r1 = xar_probe_prepped_root(entry_r, segs)
        if al_eq(head(r1), sym("ok")):
            return r1
        elif al_eq(head(r1), sym("sec")):
            return cons(sym("err"), tail(r1))
        elif (not (lib_dir is None)):
            r2 = xar_probe_prepped_root(lib_r, segs)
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

# Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
# !caps: (!fs-ro !try)
def xar_probe_one_mod_root(root: Any, segs: XarStrList) -> XarTagResult:
    return xar_probe_prepped_root(xar_prep_mod_root(root), segs)

# Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
# !caps: (!fs-ro !try)
def xar_probe_mod_roots(entry_dir: str, lib_dir: Any, segs: XarStrList) -> XarTagResult:
    r1 = xar_probe_one_mod_root(entry_dir, segs)
    if (not al_eq(head(r1), sym("missing"))):
        return r1
    elif (not (lib_dir is None)):
        return xar_probe_one_mod_root(lib_dir, segs)
    else:
        return cons(sym("missing"), None)

# Locate an imported module file by probing the script's directory first and --lib-dir second.
# !caps: (!fs-ro !try)
def xar_find_mod_file(mod_name: str, entry_dir: str, lib_dir: Any) -> XarTagResult:
    return xar_find_mod_file_prepped(mod_name, xar_prep_mod_root(entry_dir), xar_prep_mod_root(lib_dir), entry_dir, lib_dir)

# Format a non-symbol (import ...) argument for error diagnostics.
def xar_format_bad_mod_arg(arg: Any) -> str:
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

# Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports.
def xar_check_import_form(form: Any, cur_mod: Any, seen_imps: XarStrSet, imps_rev: XarStrList) -> XarResult:
    if (not pairp(tail(form))):
        return cons(None, "Security error: invalid module name: ")
    else:
        arg = head(tail(form))
        if (not symbolp(arg)):
            return cons(None, ("Security error: invalid module name: " + xar_format_bad_mod_arg(arg)))
        else:
            nm = str(arg)
            if (not al_truthy(xar_valid_mod_name_p(nm))):
                return cons(None, ("Security error: invalid module name: " + nm))
            elif ((not (cur_mod is None)) and al_equal(nm, cur_mod)):
                return cons(None, ("Module error: circular import detected: " + cur_mod + " -> " + cur_mod))
            elif (nm in seen_imps):
                return cons(True, cons(seen_imps, imps_rev))
            else:
                return cons(True, cons(map_put(seen_imps, nm, True), cons(nm, imps_rev)))

# Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
def xar_scan_mod_children(forms: Any, cur_mod: Any, seen_imps: XarStrSet, imps_rev: XarStrList) -> XarResult:
    if (not pairp(forms)):
        return cons(True, cons(seen_imps, imps_rev))
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            return xar_let_ok((ir(xar_check_import_form(f, cur_mod, seen_imps, imps_rev)))(), xar_scan_mod_children(tail(forms), cur_mod, head(ir), tail(ir)))
        else:
            return xar_scan_mod_children(tail(forms), cur_mod, seen_imps, imps_rev)

# Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
def xar_scan_ast_mods_loop(forms: Any, inlines: XarStrSet, seen_imps: XarStrSet, imps_rev: XarStrList) -> XarResult:
    if (not pairp(forms)):
        return cons(True, [inlines, reverse(imps_rev)])
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("module"))):
            mname = (str(head(tail(f))) if (pairp(tail(f)) and symbolp(head(tail(f)))) else None)
            in2 = (map_put(inlines, mname, True) if (not (mname is None)) else inlines)
            return xar_let_ok((cr(
                (
                    xar_scan_mod_children(tail(tail(f)), mname, seen_imps, imps_rev)
                    if pairp(tail(f))
                    else cons(True, cons(seen_imps, imps_rev))
                )
            ))(), xar_scan_ast_mods_loop(tail(forms), in2, head(cr), tail(cr)))
        elif (pairp(f) and al_eq(head(f), sym("import"))):
            return xar_let_ok((ir(xar_check_import_form(f, None, seen_imps, imps_rev)))(), xar_scan_ast_mods_loop(tail(forms), inlines, head(ir), tail(ir)))
        else:
            return xar_scan_ast_mods_loop(tail(forms), inlines, seen_imps, imps_rev)

# Extract inline module names and ordered external import names from parsed top-level AST forms.
def xar_scan_ast_mods_imports(forms: Any) -> XarResult:
    return xar_scan_ast_mods_loop(forms, {}, {}, None)

# Filter out inline-defined modules from an import list so only external file dependencies remain.
def xar_filter_ext_imports_loop(imps: XarStrList, inlines: XarStrSet, acc: XarStrList) -> XarStrList:
    if (imps is None):
        return reverse(acc)
    else:
        m = head(imps)
        if (m in inlines):
            return xar_filter_ext_imports_loop(tail(imps), inlines, acc)
        else:
            return xar_filter_ext_imports_loop(tail(imps), inlines, cons(m, acc))

# Format a circular import chain from the active DFS stack for diagnostics.
def xar_format_cycle_loop(active: XarStrList, target: str, acc: XarStrList) -> str:
    if (active is None):
        return string_join(cons(target, acc), " -> ")
    else:
        m = head(active)
        if al_equal(m, target):
            return string_join(cons(m, acc), " -> ")
        else:
            return xar_format_cycle_loop(tail(active), target, cons(m, acc))

# Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
def xar_push_visit_frames(imps: XarStrList, depth: int, stack: list[Any]) -> list[Any]:
    if (imps is None):
        return stack
    else:
        return xar_push_visit_frames(tail(imps), depth, cons([sym("visit"), head(imps), depth], stack))

# Test whether the 6 bytes at index i spell 'module' case-insensitively.
# local
def xar_module_at_p(s: str, i: int, n: int) -> bool:
    return (
        al_bool((al_wrap((i + 6)) <= n)) and
        (
            al_bool(al_num_eq(xar_ascii_tolower(al_at(s, i)), 109)) and
            (
                al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 1)))), 111)) and
                (
                    al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 2)))), 100)) and
                    (
                        al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 3)))), 117)) and
                        (
                            al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 4)))), 108)) and
                            al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 5)))), 101))
                        )
                    )
                )
            )
        )
    )

# Advance past optional line-0 `#!` shebang matching `try-parse-lisp`.
# local
def xar_raw_skip_shebang(s: str, n: int) -> int:
    if ((n >= 2) and al_num_eq(al_at(s, 0), 35) and al_num_eq(al_at(s, 1), 33)):
        nl = bytes_find_byte(s, 2, 10)
        if (nl < 0):
            return n
        else:
            return al_wrap((nl + 1))
    else:
        return 0

# Skip ASCII whitespace and `;`-to-newline comments natively.
# local
def xar_raw_skip_ws(s: str, i: int, n: int) -> int:
    p = bytes_skip_ws(s, i)
    if (p >= n):
        return n
    elif al_num_eq(al_at(s, p), 59):
        nl = bytes_find_byte(s, al_wrap((p + 1)), 10)
        if (nl < 0):
            return n
        else:
            return xar_raw_skip_ws(s, al_wrap((nl + 1)), n)
    else:
        return p

# Advance through a `"..."` or `|...|` literal in O(N) total bytes by retaining the next terminator offset `q` across non-terminator escapes.
# local
def xar_raw_skip_lit_loop(s: str, n: int, term: int, q: int, bs: int) -> int:
    if ((bs < 0) or (bs > q)):
        return al_wrap((q + 1))
    elif al_num_eq(al_wrap((bs + 1)), q):
        next = al_wrap((bs + 2))
        if (next >= n):
            return -1
        else:
            nq = bytes_find_byte(s, next, term)
            if (nq < 0):
                return -1
            else:
                return xar_raw_skip_lit_loop(s, n, term, nq, bytes_find_byte(s, next, 92))
    else:
        next = al_wrap((bs + 2))
        if (next >= n):
            return -1
        else:
            return xar_raw_skip_lit_loop(s, n, term, q, bytes_find_byte(s, next, 92))

# Skip a `"..."` string or `|...|` bar-symbol literal in linear O(N) time using native `bytes-find-byte`, returning -1 if unterminated.
# local
def xar_raw_skip_lit(s: str, i: int, n: int, term: int) -> int:
    if (i >= n):
        return -1
    else:
        q = bytes_find_byte(s, i, term)
        if (q < 0):
            return -1
        else:
            return xar_raw_skip_lit_loop(s, n, term, q, bytes_find_byte(s, i, 92))

# Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, inlining whitespace, comments, and post-atom delimiters.
# local
def xar_raw_skip_balanced(s: str, i: int, n: int, depth: int, dq: bool) -> int:
    p = (i if ((i < n) and (al_at(s, i) > 32)) else bytes_skip_ws(s, i))
    if (p >= n):
        return -1
    else:
        c = al_at(s, p)
        if al_num_eq(c, 41):
            if al_truthy(dq):
                return -1
            elif (depth <= 1):
                return al_wrap((p + 1))
            else:
                return xar_raw_skip_balanced(s, al_wrap((p + 1)), n, al_wrap((depth - 1)), None)
        elif al_num_eq(c, 40):
            return xar_raw_skip_balanced(s, al_wrap((p + 1)), n, al_wrap((depth + 1)), None)
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, al_wrap((p + 1)), 10)
            if (nl < 0):
                return -1
            else:
                return xar_raw_skip_balanced(s, al_wrap((nl + 1)), n, depth, dq)
        elif (al_num_eq(c, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(s, al_wrap((p + 1))), 40)):
            return xar_raw_skip_balanced(s, al_wrap((p + 2)), n, al_wrap((depth + 1)), None)
        elif (al_num_eq(c, 34) or al_num_eq(c, 124)):
            end = xar_raw_skip_lit(s, al_wrap((p + 1)), n, c)
            if (end < 0):
                return -1
            else:
                return xar_raw_skip_balanced(s, end, n, depth, None)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96)):
            return xar_raw_skip_balanced(s, al_wrap((p + 1)), n, depth, True)
        elif al_num_eq(c, 44):
            step = (2 if ((al_wrap((p + 1)) < n) and al_num_eq(al_at(s, al_wrap((p + 1))), 64)) else 1)
            return xar_raw_skip_balanced(s, al_wrap((p + step)), n, depth, True)
        else:
            end = bytes_scan_atom(s, al_wrap((p + 1)))
            if (end >= n):
                return -1
            else:
                c1 = al_at(s, end)
                if al_num_eq(c1, 32):
                    return xar_raw_skip_balanced(s, al_wrap((end + 1)), n, depth, None)
                elif al_num_eq(c1, 41):
                    if (depth <= 1):
                        return al_wrap((end + 1))
                    else:
                        return xar_raw_skip_balanced(s, al_wrap((end + 1)), n, al_wrap((depth - 1)), None)
                else:
                    return xar_raw_skip_balanced(s, end, n, depth, None)

# Skip one raw S-expression datum (including leading quote prefixes), returning end offset or -1 on error.
# local
def xar_raw_skip_datum(s: str, i: int, n: int) -> int:
    p = xar_raw_skip_ws(s, i, n)
    if (p >= n):
        return -1
    else:
        c = al_at(s, p)
        if al_num_eq(c, 41):
            return -1
        elif al_num_eq(c, 40):
            return xar_raw_skip_balanced(s, al_wrap((p + 1)), n, 1, None)
        elif (al_num_eq(c, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(s, al_wrap((p + 1))), 40)):
            return xar_raw_skip_balanced(s, al_wrap((p + 2)), n, 1, None)
        elif (al_num_eq(c, 34) or al_num_eq(c, 124)):
            return xar_raw_skip_lit(s, al_wrap((p + 1)), n, c)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96)):
            return xar_raw_skip_datum(s, al_wrap((p + 1)), n)
        elif al_num_eq(c, 44):
            step = (2 if ((al_wrap((p + 1)) < n) and al_num_eq(al_at(s, al_wrap((p + 1))), 64)) else 1)
            return xar_raw_skip_datum(s, al_wrap((p + step)), n)
        else:
            end = bytes_scan_atom(s, p)
            if (end <= p):
                return al_wrap((p + 1))
            else:
                return end

# Parse a tiny single-form slice `(import ...)` via `try-parse-lisp` and validate it via `xar-check-import-form`.
# local
def xar_check_raw_import(txt: str, start: int, end: int, cur_mod: Any, seen_imps: XarStrSet, imps_rev: XarStrList):
    r = try_parse_lisp(al_sub(txt, start, end))
    if (not al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok"))):
        return (sym("fallback"), None, None)
    else:
        fs = al_vec_get_or(r, 1, None)
        if (pairp(fs) and (tail(fs) is None) and pairp(head(fs))):
            ir = xar_check_import_form(head(fs), cur_mod, seen_imps, imps_rev)
            if al_truthy(head(ir)):
                return (sym("ok"), head(tail(ir)), tail(tail(ir)))
            else:
                return (sym("err"), tail(ir), None)
        else:
            return (sym("fallback"), None, None)

# Parse one tiny token slice via `try-parse-lisp` to decode bar-escaped `|...|` symbols with 100% One-Reader fidelity.
# local
def xar_parse_one_sym(s: str, start: int, end: int) -> Any:
    r = try_parse_lisp(al_sub(s, start, end))
    if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok")):
        fs = al_vec_get_or(r, 1, None)
        if (pairp(fs) and (tail(fs) is None) and symbolp(head(fs))):
            return head(fs)
        else:
            return None
    else:
        return None

# Finish one module-body child form whose head ends at HEND: validate it when it is an `(import ...)`, then
# resume the child scan after it.
# local
def xar_m_scan_mod_form(txt: str, p: int, hend: int, is_imp: bool, n: int, cur_mod: Any, seen_imps: XarStrSet, imps_rev: XarStrList):
    end = xar_raw_skip_balanced(txt, hend, n, 1, None)
    if (end < 0):
        return (sym("fallback"), n, seen_imps, imps_rev)
    elif al_truthy(is_imp):
        st, a, b = xar_check_raw_import(txt, p, end, cur_mod, seen_imps, imps_rev)
        if al_eq(st, sym("ok")):
            return xar_fast_scan_mod_children(txt, end, n, cur_mod, a, b)
        else:
            return (st, a, b, None)
    else:
        return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)

# Scan direct child forms inside a top-level `(module ...)` body, parsing only `(import ...)` forms and skipping all other forms.
# local
def xar_fast_scan_mod_children(txt: str, i: int, n: int, cur_mod: Any, seen_imps: XarStrSet, imps_rev: XarStrList):
    p = xar_raw_skip_ws(txt, i, n)
    if (p >= n):
        return (sym("fallback"), n, seen_imps, imps_rev)
    else:
        c = al_at(txt, p)
        if al_num_eq(c, 41):
            return (sym("ok"), al_wrap((p + 1)), seen_imps, imps_rev)
        elif al_num_eq(c, 40):
            hp = xar_raw_skip_ws(txt, al_wrap((p + 1)), n)
            if (hp >= n):
                return (sym("fallback"), n, seen_imps, imps_rev)
            else:
                hc = al_at(txt, hp)
                if al_num_eq(hc, 41):
                    return xar_fast_scan_mod_children(txt, al_wrap((hp + 1)), n, cur_mod, seen_imps, imps_rev)
                elif al_num_eq(hc, 124):
                    hend = xar_raw_skip_lit(txt, al_wrap((hp + 1)), n, 124)
                    if (hend < 0):
                        return (sym("fallback"), n, seen_imps, imps_rev)
                    else:
                        return xar_m_scan_mod_form(txt, p, hend, al_eq(xar_parse_one_sym(txt, hp, hend), sym("import")), n, cur_mod, seen_imps, imps_rev)
                elif (al_num_eq(hc, 40) or
                    al_num_eq(hc, 34) or
                    al_num_eq(hc, 39) or
                    al_num_eq(hc, 96) or
                    al_num_eq(hc, 44) or
                    (al_num_eq(hc, 35) and (al_wrap((hp + 1)) < n) and al_num_eq(al_at(txt, al_wrap((hp + 1))), 40))):
                    end = xar_raw_skip_balanced(txt, hp, n, 1, None)
                    if (end < 0):
                        return (sym("fallback"), n, seen_imps, imps_rev)
                    else:
                        return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)
                else:
                    hend = bytes_scan_atom(txt, hp)
                    return xar_m_scan_mod_form(txt, p, hend, (xar_import_at_p(txt, hp, n) if al_num_eq(al_wrap((hend - hp)), 6) else None), n, cur_mod, seen_imps, imps_rev)
        else:
            end = xar_raw_skip_datum(txt, p, n)
            if (end < 0):
                return (sym("fallback"), n, seen_imps, imps_rev)
            elif (al_num_eq(al_wrap((end - p)), 1) and al_num_eq(c, 46)):
                return (sym("fallback"), n, seen_imps, imps_rev)
            else:
                return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)

# Finish one top-level form whose head symbol ends at HEND: validate an `import` head, descend into a
# `module` body, or skip any other form, then resume the top-level scan after it.
# local
def xar_m_scan_top_form(txt: str, p: int, hend: int, kind: Any, n: int, inlines: XarStrSet, seen_imps: XarStrSet, imps_rev: XarStrList):
    if al_eq(kind, sym("import")):
        end = xar_raw_skip_balanced(txt, hend, n, 1, None)
        if (end < 0):
            return (sym("fallback"), None, None)
        else:
            st, a, b = xar_check_raw_import(txt, p, end, None, seen_imps, imps_rev)
            if al_eq(st, sym("ok")):
                return xar_fast_scan_top(txt, end, n, inlines, a, b)
            else:
                return (st, a, None)
    elif al_eq(kind, sym("module")):
        np = xar_raw_skip_ws(txt, hend, n)
        if (np >= n):
            return (sym("fallback"), None, None)
        elif al_num_eq(al_at(txt, np), 41):
            return xar_fast_scan_top(txt, al_wrap((np + 1)), n, inlines, seen_imps, imps_rev)
        else:
            nend = xar_raw_skip_datum(txt, np, n)
            nc = al_at(txt, np)
            if ((nend < 0) or (al_num_eq(al_wrap((nend - np)), 1) and al_num_eq(nc, 46))):
                return (sym("fallback"), None, None)
            else:
                msym = (
                    None
                    if (al_num_eq(nc, 40) or
                        al_num_eq(nc, 34) or
                        al_num_eq(nc, 39) or
                        al_num_eq(nc, 96) or
                        al_num_eq(nc, 44))
                    else xar_parse_one_sym(txt, np, nend)
                )
                mname = (None if (msym is None) else str(msym))
                in2 = (inlines if (mname is None) else map_put(inlines, mname, True))
                st, mend, s2, ir2 = xar_fast_scan_mod_children(txt, nend, n, mname, seen_imps, imps_rev)
                if al_eq(st, sym("ok")):
                    return xar_fast_scan_top(txt, mend, n, in2, s2, ir2)
                else:
                    return (st, mend, None)
    else:
        end = xar_raw_skip_balanced(txt, hend, n, 1, None)
        if (end < 0):
            return (sym("fallback"), None, None)
        else:
            return xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev)

# Scan top-level forms in raw source bytes without building a full AST, parsing only `(import ...)` and `(module <name> ...)` headers.
# local
def xar_fast_scan_top(txt: str, i: int, n: int, inlines: XarStrSet, seen_imps: XarStrSet, imps_rev: XarStrList):
    p = xar_raw_skip_ws(txt, i, n)
    if (p >= n):
        return (sym("ok"), inlines, reverse(imps_rev))
    else:
        c = al_at(txt, p)
        if al_num_eq(c, 41):
            return (sym("fallback"), None, None)
        elif al_num_eq(c, 40):
            hp = xar_raw_skip_ws(txt, al_wrap((p + 1)), n)
            if (hp >= n):
                return (sym("fallback"), None, None)
            else:
                hc = al_at(txt, hp)
                if al_num_eq(hc, 41):
                    return xar_fast_scan_top(txt, al_wrap((hp + 1)), n, inlines, seen_imps, imps_rev)
                elif al_num_eq(hc, 124):
                    hend = xar_raw_skip_lit(txt, al_wrap((hp + 1)), n, 124)
                    if (hend < 0):
                        return (sym("fallback"), None, None)
                    else:
                        return xar_m_scan_top_form(txt, p, hend, xar_parse_one_sym(txt, hp, hend), n, inlines, seen_imps, imps_rev)
                elif (al_num_eq(hc, 40) or
                    al_num_eq(hc, 34) or
                    al_num_eq(hc, 39) or
                    al_num_eq(hc, 96) or
                    al_num_eq(hc, 44) or
                    (al_num_eq(hc, 35) and (al_wrap((hp + 1)) < n) and al_num_eq(al_at(txt, al_wrap((hp + 1))), 40))):
                    end = xar_raw_skip_balanced(txt, hp, n, 1, None)
                    if (end < 0):
                        return (sym("fallback"), None, None)
                    else:
                        return xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev)
                else:
                    hend = bytes_scan_atom(txt, hp)
                    hlen = al_wrap((hend - hp))
                    kind = (sym("import") if (al_num_eq(hlen, 6) and al_truthy(xar_import_at_p(txt, hp, n))) else (sym("module") if (al_num_eq(hlen, 6) and al_truthy(xar_module_at_p(txt, hp, n))) else None))
                    return xar_m_scan_top_form(txt, p, hend, kind, n, inlines, seen_imps, imps_rev)
        else:
            end = xar_raw_skip_datum(txt, p, n)
            if ((end < 0) or (al_num_eq(al_wrap((end - p)), 1) and al_num_eq(c, 46))):
                return (sym("fallback"), None, None)
            else:
                return xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev)

# Scan an Alien source file purely to extract its inline module names and import list, falling back to full `xar-parse-lisp` on syntax errors.
def xar_scan_file_imports(path: str, txt: str) -> XarResult:
    n = al_len(txt)
    start = xar_raw_skip_shebang(txt, n)
    st, a, b = xar_fast_scan_top(txt, start, n, {}, {}, None)
    if al_eq(st, sym("ok")):
        return cons(True, [a, b])
    elif al_eq(st, sym("err")):
        return cons(None, a)
    else:
        return xar_let_ok_with(e(cons(None, ("parse error in " + path + ": " + e))), forms(xar_parse_lisp(txt))(), xar_scan_ast_mods_imports(forms))

# Iteratively resolve transitive external (import ...) dependencies using pre-validated search roots.
# local
# !caps: (!fs-ro !try)
def xar_resolve_dfs_prepped(stack: list[Any], visiting: XarStrSet, active: XarStrList, visited: XarStrSet, cnt: int, ordered_rev: list[XarVecRes], entry_dir: str, lib_dir: Any, entry_r: XarTagResult, lib_r: XarTagResult) -> XarResult:
    if (stack is None):
        return cons(True, reverse(ordered_rev))
    else:
        fr = head(stack)
        rem = tail(stack)
        tag = head(fr)
        mname = nth(1, fr)
        if al_eq(tag, sym("finish")):
            mpath = nth(2, fr)
            mtxt = nth(3, fr)
            return xar_resolve_dfs_prepped(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, True), cnt, cons([mname, mpath, mtxt], ordered_rev), entry_dir, lib_dir, entry_r, lib_r)
        else:
            depth = nth(2, fr)
            if (mname in visited):
                return xar_resolve_dfs_prepped(rem, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir, entry_r, lib_r)
            elif (mname in visiting):
                return cons(
                    None,
                    ("Module error: circular import detected: " + xar_format_cycle_loop(active, mname, [mname]))
                )
            elif (depth > 64):
                return cons(None, "Module error: import recursion depth exceeds limit (64)")
            elif (cnt >= 256):
                return cons(None, "Module error: resolved module count exceeds limit (256)")
            else:
                return xar_let_err_with(e(cons(None, e)), (mpath(xar_find_mod_file_prepped(mname, entry_r, lib_r, entry_dir, lib_dir)))(), xar_let_ok(mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))), (
                    lambda inlines, imps:
                        (cons(None, ("Module error: file " + mpath + " must declare (module " + mname + " ...)")) if (not (mname in inlines)) else (cons(None, ("Module error: circular import detected: " + mname + " -> " + mname)) if al_truthy(xar_str_list_contains_p(imps, mname)) else (
                            lambda ext_imps:
                                (
                                    lambda st1:
                                        (
                                            lambda st2:
                                                xar_resolve_dfs_prepped(st2, map_put(visiting, mname, True), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir, entry_r, lib_r)
                                        )(xar_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1))
                                )(cons([sym("finish"), mname, mpath, mtxt], rem))
                        )(xar_filter_ext_imports_loop(imps, inlines, None))))
                )(al_vec_get_or(info, 0, {}), al_vec_get_or(info, 1, None))))

# Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
# !caps: (!fs-ro !try)
def xar_resolve_dfs_loop(stack: list[Any], visiting: XarStrSet, active: XarStrList, visited: XarStrSet, cnt: int, ordered_rev: list[XarVecRes], entry_dir: str, lib_dir: Any) -> XarResult:
    return xar_resolve_dfs_prepped(stack, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir, xar_prep_mod_root(entry_dir), xar_prep_mod_root(lib_dir))

# Read the script source and resolve all transitive imported modules into (t . #(src mods)).
# !caps: (!fs-ro !try)
def xar_collect_script_deps(script_path: str, lib_dir: Any) -> XarResult:
    return xar_let_ok(src(xar_try_read_file(script_path))(), (
        cons(True, [src, None])
        if (not al_truthy(xar_may_have_import_p(src)))
        else xar_let_ok((info(xar_scan_file_imports(script_path, src)))(), (
            lambda inlines:
                (
                    lambda imps:
                        (
                            lambda ext_imps:
                                (
                                    cons(True, [src, None])
                                    if (ext_imps is None)
                                    else (
                                        lambda entry_dir:
                                            (
                                                lambda init_st:
                                                    xar_let_ok((mods(xar_resolve_dfs_loop(init_st, {}, None, {}, 0, None, entry_dir, lib_dir)))(), cons(True, [src, mods]))
                                            )(xar_push_visit_frames(reverse(ext_imps), 1, None))
                                    )(xar_dirname(script_path))
                                )
                        )(xar_filter_ext_imports_loop(imps, inlines, None))
                )(al_vec_get_or(info, 1, None))
        )(al_vec_get_or(info, 0, {})))
    ))

# Classify a top-level definition head as 'pub (def/defun), 'priv (def-/defun-local), or nil for any other head.
# local
def xar_def_kind(hd: Any) -> Any:
    if (al_eq(hd, sym("def")) or al_eq(hd, sym("defun"))):
        return sym("pub")
    elif (al_eq(hd, sym("def-")) or al_eq(hd, sym("defun-local"))):
        return sym("priv")
    else:
        return None

# Return the name a `(def name ...)` or generic `(def (name tvar ...) ...)` form defines, or nil when it has none.
# local
def xar_def_name(f: Any) -> Any:
    if (not pairp(tail(f))):
        return None
    else:
        h = head(tail(f))
        if symbolp(h):
            return str(h)
        elif (pairp(h) and symbolp(head(h))):
            return str(head(h))
        else:
            return None

# Recognize declaration heads (functions, macros, types, exports, FFI) that never run code at program init.
# local
def xar_inert_head_p(hd: Any) -> bool:
    return (
        al_bool((not (xar_def_kind(hd) is None))) or
        (
            al_eq(hd, sym("defmacro")) or
            (
                al_eq(hd, sym("struct")) or
                (
                    al_eq(hd, sym("data")) or
                    (
                        al_eq(hd, sym("type")) or
                        (al_eq(hd, sym("export")) or (al_eq(hd, sym("export-c")) or al_eq(hd, sym("extern-c"))))
                    )
                )
            )
        )
    )

# True when every form of a list is a declaration or an `(import ...)`, so evaluating it at init runs no code.
# local
def xar_inert_forms_p(forms: Any) -> bool:
    if (not pairp(forms)):
        return al_bool((forms is None))
    else:
        f = head(forms)
        return (
            (
                xar_inert_forms_p(tail(forms))
                if al_truthy(al_or(xar_inert_head_p(head(f)), lambda: al_eq(head(f), sym("import"))))
                else None
            )
            if pairp(f)
            else None
        )

# Collect the compiler's export names from an `(export ...)` element list (it applies `str` to every element).
# local
def xar_export_names_loop(xs: Any, acc: XarStrList) -> XarStrList:
    if (not pairp(xs)):
        return acc
    else:
        x = head(xs)
        return xar_export_names_loop(tail(xs), cons((str(x) if (symbolp(x) or stringp(x)) else ""), acc))

# True when a `(module name ...)` body directly defines xa-cli-main, which stays module-scoped and is never exported.
# local
def xar_mod_defines_cli_p(forms: Any) -> bool:
    if (not pairp(forms)):
        return None
    else:
        f = head(forms)
        return (
            True
            if (pairp(f) and
                (not (xar_def_kind(head(f)) is None)) and
                al_equal(xar_def_name(f), "xa-cli-main"))
            else xar_mod_defines_cli_p(tail(forms))
        )

# Fold entry-script top-level forms into #(cli-kind cli-in-mod main-def export-names active-p), where active-p
# marks a form (expression, macro call, defvar, code-running module) that runs or may generate code at init.
# local
def xar_entry_scan_loop(forms: Any, cli_kind: Any, cli_in_mod: bool, main_def: bool, exps: XarStrList, active: bool) -> XarVecRes:
    if (not pairp(forms)):
        return [cli_kind, cli_in_mod, main_def, exps, active]
    else:
        f = head(forms)
        rest = tail(forms)
        hd = (head(f) if pairp(f) else None)
        kind = xar_def_kind(hd)
        nm = (None if (kind is None) else xar_def_name(f))
        if (not pairp(f)):
            return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, True)
        elif ((not (kind is None)) and al_equal(nm, "xa-cli-main")):
            return xar_entry_scan_loop(rest, (sym("pub") if al_eq(cli_kind, sym("pub")) else kind), cli_in_mod, main_def, exps, active)
        elif ((not (kind is None)) and al_equal(nm, "main")):
            return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, True, exps, active)
        elif al_eq(hd, sym("export")):
            return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, xar_export_names_loop(tail(f), exps), active)
        elif al_eq(hd, sym("export-c")):
            afn = (
                str(head(tail(tail(f))))
                if (pairp(tail(f)) and pairp(tail(tail(f))) and symbolp(head(tail(tail(f)))))
                else ""
            )
            return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, cons(afn, exps), active)
        elif (al_truthy(xar_inert_head_p(hd)) or al_eq(hd, sym("import"))):
            return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, active)
        elif al_eq(hd, sym("module")):
            body = (tail(tail(f)) if pairp(tail(f)) else None)
            return xar_entry_scan_loop(rest, cli_kind, (cli_in_mod if al_truthy(cli_in_mod) else xar_mod_defines_cli_p(body)), main_def, exps, (active if al_truthy(active) else al_bool((not al_truthy(xar_inert_forms_p(body))))))
        else:
            return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, True)

# True when every transitively imported module source parses to declarations only (no init-time code).
# local
def xar_mods_inert_p(mods: list[XarVecRes]) -> bool:
    if (mods is None):
        return True
    else:
        r = try_parse_lisp(al_vec_get_or(head(mods), 2, ""))
        return (
            (
                xar_mods_inert_p(tail(mods))
                if al_truthy(xar_mods_forms_inert_p(al_vec_get_or(r, 1, None)))
                else None
            )
            if al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok"))
            else None
        )

# True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations.
# local
def xar_mods_forms_inert_p(forms: Any) -> bool:
    if (not pairp(forms)):
        return al_bool((forms is None))
    else:
        f = head(forms)
        return (
            (
                xar_mods_forms_inert_p(tail(forms))
                if al_truthy(al_or(
                    xar_inert_head_p(head(f)),
                    lambda: (
                        True
                        if al_eq(head(f), sym("import"))
                        else (
                            (xar_inert_forms_p(tail(tail(f))) if pairp(tail(f)) else None)
                            if al_eq(head(f), sym("module"))
                            else None
                        )
                    )
                ))
                else None
            )
            if pairp(f)
            else None
        )

# Diagnose an entry script whose compiled binary would never call an exported `(def xa-cli-main () ...)`: the
# runtime then runs only top-level init code and exits 0, so a `main`/private/unexported entry silently does nothing.
# Returns nil when xa-cli-main is exported, the source does not parse (the compiler reports it), or init code may run
# (mods-known nil means the imported modules were not resolved, so they may hold init code).
def xar_entry_diagnostic(label: str, src: str, mods: list[XarVecRes], mods_known: bool) -> Any:
    r = try_parse_lisp(src)
    if (not al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok"))):
        return None
    else:
        sc = xar_entry_scan_loop(al_vec_get_or(r, 1, None), None, None, None, None, None)
        cli_kind = al_vec_get_or(sc, 0, None)
        exps = al_vec_get_or(sc, 3, None)
        active = al_vec_get_or(sc, 4, None)
        listed = xar_str_list_contains_p(exps, "xa-cli-main")
        pfx = (label + ": ")
        hint = " (alien-run calls (def xa-cli-main () ...), whose integer result is the exit code)"
        if (al_eq(cli_kind, sym("pub")) and ((exps is None) or al_truthy(listed))):
            return None
        elif al_eq(cli_kind, sym("pub")):
            return (pfx + "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and" + " the script would exit 0 without running it; add xa-cli-main to the export list")
        elif al_eq(cli_kind, sym("priv")):
            return (pfx + "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would" + " exit 0 without running it; define it with def")
        elif al_truthy(al_vec_get_or(sc, 1, None)):
            return (pfx + "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;" + " define it at top level")
        elif (al_truthy(al_vec_get_or(sc, 2, None)) and (not al_truthy(active))):
            return (pfx + "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;" + " rename main to xa-cli-main" + hint + ", or run: alien --file " + label + " --run main")
        elif ((not al_truthy(active)) and al_truthy(mods_known) and al_truthy(xar_mods_inert_p(mods))):
            return (pfx + "defines no xa-cli-main entrypoint and no top-level expressions, so the script would exit 0" + " without running anything; define (def xa-cli-main () ...)" + hint)
        else:
            return None

# Append length-framed module name and source byte entries onto the SHA-256 preimage list.
def xar_key_append_mods(mods: list[XarVecRes], acc: XarStrList) -> XarStrList:
    if (mods is None):
        return reverse(acc)
    else:
        m = head(mods)
        mname = al_vec_get_or(m, 0, "")
        mtxt = al_vec_get_or(m, 2, "")
        entry = bytes_concat(["mod:", str(al_len(mname)), ":", mname, ":", str(al_len(mtxt)), ":", mtxt, "\n"])
        return xar_key_append_mods(tail(mods), cons(entry, acc))

# Push length-framed module name and source byte pieces onto a reversed preimage list for a single `bytes-concat`.
# local
def xar_key_push_mods_rev(mods: list[XarVecRes], acc: XarStrList) -> XarStrList:
    if (mods is None):
        return acc
    else:
        m = head(mods)
        mname = al_vec_get_or(m, 0, "")
        mtxt = al_vec_get_or(m, 2, "")
        return xar_key_push_mods_rev(tail(mods), cons(
            "\n",
            cons(
                mtxt,
                cons(
                    ":",
                    cons(
                        str(al_len(mtxt)),
                        cons(":", cons(mname, cons(":", cons(str(al_len(mname)), cons("mod:", acc)))))
                    )
                )
            )
        ))

# Pre-encode the shared `"script:<len>:<src>\n" + mods` SHA-256 preimage suffix in one flat `bytes-concat`.
# local
def xar_build_key_body_blob(src: str, mods: list[XarVecRes]) -> str:
    acc0 = ["\n", src, ":", str(al_len(src)), "script:"]
    return bytes_concat(reverse(xar_key_push_mods_rev(mods, acc0)))

# Pre-hash the shared `"script:<len>:<src>\n" + mods` payload once into a 64-hex SHA-256 digest so hint and real keys never hash sources twice.
# local
def xar_build_key_body_sha(src: str, mods: list[XarVecRes]) -> str:
    return xar_sha256_hex(xar_build_key_body_blob(src, mods))

# Compute an untrusted zero-fork speculative hint key reusing a precomputed 64-hex `body-sha`.
# local
def xar_compute_hint_key_sha(opts: XarOpts, rp1: str, st1: Any, rp2: str, st2: Any, body_sha: str) -> str:
    fast_fp = (rp1 + ":" + str(nth(0, st1)) + ":" + str(nth(1, st1)) + ":" + str(nth(2, st1)) + "\n" + rp2 + ":" + str(nth(0, st2)) + ":" + str(nth(1, st2)) + ":" + str(nth(2, st2)))
    tier = ("O2" if al_truthy(al_map_get_or(opts, "o2", None)) else "O1")
    tc = ("no-tc" if al_truthy(al_map_get_or(opts, "no-typecheck", None)) else ("strict" if al_truthy(al_map_get_or(opts, "strict-types", None)) else "tc"))
    caps = al_map_get_or(opts, "caps", None)
    caps_k = ("-" if (caps is None) else ("=" + caps))
    cc_k = ("1" if al_truthy(al_map_get_or(opts, "check-contracts", None)) else "0")
    fast_k = ("1" if al_truthy(al_map_get_or(opts, "fast", None)) else "0")
    shake_k = ("1" if al_truthy(al_map_get_or(opts, "shake", None)) else "0")
    parts = [
        "alien-run-hint-v2\n",
        "tier:",
        str(al_len(tier)),
        ":",
        tier,
        "\n",
        "tc:",
        str(al_len(tc)),
        ":",
        tc,
        "\n",
        "caps:",
        str(al_len(caps_k)),
        ":",
        caps_k,
        "\n",
        "contracts:",
        str(al_len(cc_k)),
        ":",
        cc_k,
        "\n",
        "fast:",
        str(al_len(fast_k)),
        ":",
        fast_k,
        "\n",
        "shake:",
        str(al_len(shake_k)),
        ":",
        shake_k,
        "\n",
        "tools:",
        str(al_len(fast_fp)),
        ":",
        fast_fp,
        "\n",
        "body:",
        body_sha,
        "\n"
    ]
    return xar_sha256_hex(bytes_concat(parts))

# Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
def xar_compute_hint_key(opts: XarOpts, rp1: str, st1: Any, rp2: str, st2: Any, src: str, mods: list[XarVecRes]) -> str:
    return xar_compute_hint_key_sha(opts, rp1, st1, rp2, st2, xar_build_key_body_sha(src, mods))

# Compute the alien-run-v4 SHA-256 hex cache key reusing a precomputed 64-hex `body-sha` (eliminating duplicate source hashing on warm hits).
# local
def xar_compute_cache_key_sha(opts: XarOpts, tool_fp: str, body_sha: str) -> str:
    tier = ("O2" if al_truthy(al_map_get_or(opts, "o2", None)) else "O1")
    tc = ("no-tc" if al_truthy(al_map_get_or(opts, "no-typecheck", None)) else ("strict" if al_truthy(al_map_get_or(opts, "strict-types", None)) else "tc"))
    caps = al_map_get_or(opts, "caps", None)
    caps_k = ("-" if (caps is None) else ("=" + caps))
    cc_k = ("1" if al_truthy(al_map_get_or(opts, "check-contracts", None)) else "0")
    fast_k = ("1" if al_truthy(al_map_get_or(opts, "fast", None)) else "0")
    shake_k = ("1" if al_truthy(al_map_get_or(opts, "shake", None)) else "0")
    parts = [
        "alien-run-v4\n",
        "tier:",
        str(al_len(tier)),
        ":",
        tier,
        "\n",
        "tc:",
        str(al_len(tc)),
        ":",
        tc,
        "\n",
        "caps:",
        str(al_len(caps_k)),
        ":",
        caps_k,
        "\n",
        "contracts:",
        str(al_len(cc_k)),
        ":",
        cc_k,
        "\n",
        "fast:",
        str(al_len(fast_k)),
        ":",
        fast_k,
        "\n",
        "shake:",
        str(al_len(shake_k)),
        ":",
        shake_k,
        "\n",
        "tools:",
        str(al_len(tool_fp)),
        ":",
        tool_fp,
        "\n",
        "body:",
        body_sha,
        "\n"
    ]
    return xar_sha256_hex(bytes_concat(parts))

# Compute the alien-run-v4 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
def xar_compute_cache_key(opts: XarOpts, tool_fp: str, src: str, mods: list[XarVecRes]) -> str:
    return xar_compute_cache_key_sha(opts, tool_fp, xar_build_key_body_sha(src, mods))

