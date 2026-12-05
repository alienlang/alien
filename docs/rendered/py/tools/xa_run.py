# [Alien pure view (python) | 222 fns, 0 structs | 92 effectful]
# effects: sys-exec=35, io=6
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
# runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
# clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
# mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
def xar_sh_portable_fns() -> str:
    return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "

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

# Return the first regular, executable path from a candidate list, canonicalizing hits via zero-fork xar-realpath.
# !caps: (!fs-ro !exec !try)
def xar_probe_exec(paths: XarStrList, mnts: Any) -> Any:
    if (paths is None):
        return None
    else:
        p = head(paths)
        if ((not (p is None)) and (al_len(p) > 0) and al_truthy(xar_exec_ok_p(p, mnts))):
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

# Split a module name like 'exp.sh' into relative directory and filename segments.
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

# Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
# !caps: (!fs-ro !try)
def xar_probe_one_mod_root(root: Any, segs: XarStrList) -> XarTagResult:
    if ((root is None) or al_num_eq(al_len(root), 0)):
        return cons(sym("missing"), None)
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
                return xar_probe_mod_segs_loop(clean, segs)

# Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
# !caps: (!fs-ro !try)
def xar_probe_mod_roots(entry_dir: str, lib_dir: Any, segs: XarStrList) -> XarTagResult:
    if al_truthy(xar_has_bad_ctrl_p(entry_dir)):
        return cons(sym("sec"), ("Security error: invalid search root: " + entry_dir))
    elif ((not (lib_dir is None)) and al_truthy(xar_has_bad_ctrl_p(lib_dir))):
        return cons(sym("sec"), ("Security error: invalid search root: " + lib_dir))
    else:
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
    if (not al_truthy(xar_valid_mod_name_p(mod_name))):
        return cons(sym("err"), ("Security error: invalid module name: " + mod_name))
    else:
        segs = xar_split_mod_segs(mod_name)
        r = xar_probe_mod_roots(entry_dir, lib_dir, segs)
        if al_eq(head(r), sym("ok")):
            return r
        elif al_eq(head(r), sym("sec")):
            return cons(sym("err"), tail(r))
        elif (not (lib_dir is None)):
            return cons(
                sym("err"),
                ("Module error: module '" + mod_name + "' not found in " + entry_dir + " or " + lib_dir)
            )
        else:
            return cons(sym("err"), ("Module error: module '" + mod_name + "' not found in " + entry_dir))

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
                        end = xar_raw_skip_balanced(txt, hend, n, 1, None)
                        if (end < 0):
                            return (sym("fallback"), n, seen_imps, imps_rev)
                        elif al_eq(xar_parse_one_sym(txt, hp, hend), sym("import")):
                            st, a, b = xar_check_raw_import(txt, p, end, cur_mod, seen_imps, imps_rev)
                            if al_eq(st, sym("ok")):
                                return xar_fast_scan_mod_children(txt, end, n, cur_mod, a, b)
                            else:
                                return (st, a, b, None)
                        else:
                            return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)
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
                    is_imp = (xar_import_at_p(txt, hp, n) if al_num_eq(al_wrap((hend - hp)), 6) else None)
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
        else:
            end = xar_raw_skip_datum(txt, p, n)
            if (end < 0):
                return (sym("fallback"), n, seen_imps, imps_rev)
            elif (al_num_eq(al_wrap((end - p)), 1) and al_num_eq(c, 46)):
                return (sym("fallback"), n, seen_imps, imps_rev)
            else:
                return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev)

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
                        hsym = xar_parse_one_sym(txt, hp, hend)
                        if al_eq(hsym, sym("import")):
                            end = xar_raw_skip_balanced(txt, hend, n, 1, None)
                            if (end < 0):
                                return (sym("fallback"), None, None)
                            else:
                                st, a, b = xar_check_raw_import(txt, p, end, None, seen_imps, imps_rev)
                                if al_eq(st, sym("ok")):
                                    return xar_fast_scan_top(txt, end, n, inlines, a, b)
                                else:
                                    return (st, a, None)
                        elif al_eq(hsym, sym("module")):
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
                    if (al_num_eq(hlen, 6) and al_truthy(xar_import_at_p(txt, hp, n))):
                        end = xar_raw_skip_balanced(txt, hend, n, 1, None)
                        if (end < 0):
                            return (sym("fallback"), None, None)
                        else:
                            st, a, b = xar_check_raw_import(txt, p, end, None, seen_imps, imps_rev)
                            if al_eq(st, sym("ok")):
                                return xar_fast_scan_top(txt, end, n, inlines, a, b)
                            else:
                                return (st, a, None)
                    elif (al_num_eq(hlen, 6) and al_truthy(xar_module_at_p(txt, hp, n))):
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

# Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
# !caps: (!fs-ro !try)
def xar_resolve_dfs_loop(stack: list[Any], visiting: XarStrSet, active: XarStrList, visited: XarStrSet, cnt: int, ordered_rev: list[XarVecRes], entry_dir: str, lib_dir: Any) -> XarResult:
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
            return xar_resolve_dfs_loop(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, True), cnt, cons([mname, mpath, mtxt], ordered_rev), entry_dir, lib_dir)
        else:
            depth = nth(2, fr)
            if (mname in visited):
                return xar_resolve_dfs_loop(rem, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir)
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
                return xar_let_err_with(e(cons(None, e)), (mpath(xar_find_mod_file(mname, entry_dir, lib_dir)))(), xar_let_ok(mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))), (
                    lambda inlines, imps:
                        (cons(None, ("Module error: file " + mpath + " must declare (module " + mname + " ...)")) if (not (mname in inlines)) else (cons(None, ("Module error: circular import detected: " + mname + " -> " + mname)) if al_truthy(xar_str_list_contains_p(imps, mname)) else (
                            lambda ext_imps:
                                (
                                    lambda st1:
                                        (
                                            lambda st2:
                                                xar_resolve_dfs_loop(st2, map_put(visiting, mname, True), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir)
                                        )(xar_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1))
                                )(cons([sym("finish"), mname, mpath, mtxt], rem))
                        )(xar_filter_ext_imports_loop(imps, inlines, None))))
                )(al_vec_get_or(info, 0, {}), al_vec_get_or(info, 1, None))))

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

# Compute an untrusted zero-fork speculative hint key reusing a pre-built script+mods payload blob.
# local
def xar_compute_hint_key_blob(opts: XarOpts, rp1: str, st1: Any, rp2: str, st2: Any, body_blob: str) -> str:
    fast_fp = (rp1 + ":" + str(nth(0, st1)) + ":" + str(nth(1, st1)) + ":" + str(nth(2, st1)) + "\n" + rp2 + ":" + str(nth(0, st2)) + ":" + str(nth(1, st2)) + ":" + str(nth(2, st2)))
    tier = ("O2" if al_truthy(al_map_get_or(opts, "o2", None)) else "O1")
    tc = ("no-tc" if al_truthy(al_map_get_or(opts, "no-typecheck", None)) else ("strict" if al_truthy(al_map_get_or(opts, "strict-types", None)) else "tc"))
    caps = al_map_get_or(opts, "caps", None)
    caps_k = ("-" if (caps is None) else ("=" + caps))
    cc_k = ("1" if al_truthy(al_map_get_or(opts, "check-contracts", None)) else "0")
    fast_k = ("1" if al_truthy(al_map_get_or(opts, "fast", None)) else "0")
    shake_k = ("1" if al_truthy(al_map_get_or(opts, "shake", None)) else "0")
    parts = [
        "alien-run-hint-v1\n",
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
        body_blob
    ]
    return xar_sha256_hex(bytes_concat(parts))

# Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
def xar_compute_hint_key(opts: XarOpts, rp1: str, st1: Any, rp2: str, st2: Any, src: str, mods: list[XarVecRes]) -> str:
    return xar_compute_hint_key_blob(opts, rp1, st1, rp2, st2, xar_build_key_body_blob(src, mods))

# Compute the alien-run-v3 SHA-256 hex cache key reusing a pre-built script+mods payload blob (v3 retires v2
# entries, which predate the entrypoint check and could cache a silently no-op entrypoint-less binary).
# local
def xar_compute_cache_key_blob(opts: XarOpts, tool_fp: str, body_blob: str) -> str:
    tier = ("O2" if al_truthy(al_map_get_or(opts, "o2", None)) else "O1")
    tc = ("no-tc" if al_truthy(al_map_get_or(opts, "no-typecheck", None)) else ("strict" if al_truthy(al_map_get_or(opts, "strict-types", None)) else "tc"))
    caps = al_map_get_or(opts, "caps", None)
    caps_k = ("-" if (caps is None) else ("=" + caps))
    cc_k = ("1" if al_truthy(al_map_get_or(opts, "check-contracts", None)) else "0")
    fast_k = ("1" if al_truthy(al_map_get_or(opts, "fast", None)) else "0")
    shake_k = ("1" if al_truthy(al_map_get_or(opts, "shake", None)) else "0")
    parts = [
        "alien-run-v3\n",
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
        body_blob
    ]
    return xar_sha256_hex(bytes_concat(parts))

# Compute the alien-run-v3 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
def xar_compute_cache_key(opts: XarOpts, tool_fp: str, src: str, mods: list[XarVecRes]) -> str:
    return xar_compute_cache_key_blob(opts, tool_fp, xar_build_key_body_blob(src, mods))

# Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
# !caps: !exec
def xar_ensure_cache_dir_slow(dir: str) -> XarResult:
    sh_cmd = ("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; " + "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; " + xar_sh_portable_fns() + "chk_pfx() { " + "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; " + "done; return 0; }; " + "chk_pfx \"$d\" || exit 2; " + "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " + "need_purge=0; me=$(id -u) || exit 1; " + "if [ -e \"$d\" ]; then " + "[ -d \"$d\" ] || exit 3; " + "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; " + "[ \"$ow\" = \"$me\" ] || exit 4; " + "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; " + "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " + "else " + "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " + "need_purge=1; " + "fi; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " + "sent=\"$d/.alien-run-v2-owner\"; " + "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; " + "if [ \"$need_purge\" = 1 ]; then " + "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; " + "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; " + "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; " + "done; set -f; " + "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; " + "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; " + "fi; " + "readlink -f -- \"$d\"")
    ex = sys_exec(xar_safe_sh_argv(sh_cmd, ["_", dir]), "")
    rc = nth(0, ex)
    out = xar_strip_one_nl(nth(1, ex))
    if (al_num_eq(rc, 0) and al_truthy(xar_abs_path_p(out))):
        return cons(True, out)
    elif al_num_eq(rc, 2):
        return cons(
            None,
            ("Security error: refusing symlinked cache directory: " + (out if (al_len(out) > 0) else dir))
        )
    elif al_num_eq(rc, 3):
        return cons(None, ("cache directory path is not a directory: " + dir))
    elif al_num_eq(rc, 4):
        return cons(None, ("Security error: cache directory not owned by current user: " + dir))
    elif al_num_eq(rc, 5):
        return cons(None, ("Security error: failed to enforce mode 0700 on cache directory: " + dir))
    elif al_num_eq(rc, 6):
        return cons(None, ("failed to create cache directory: " + dir))
    else:
        return cons(None, ("failed to validate cache directory: " + dir))

# Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
# !caps: (!fs-ro !exec !try)
def xar_cache_sentinel_ok_p(canon_dir: str, proc_st: XarVecRes, mnts: Any) -> bool:
    if (not (al_truthy(al_vec_get_or(proc_st, 2, None)) and
        al_truthy(xar_posix_dac_mount_p(mnts, canon_dir)))):
        return None
    else:
        uid_str = al_vec_get_or(proc_st, 1, "")
        sent = xar_path_join(canon_dir, ".alien-run-v2-owner")
        st1 = sys_lstat(sent)
        if (not (al_truthy(xar_reg_stat_p(st1)) and al_num_eq((nth(2, st1) & 4095), 384))):
            return None
        else:
            bs = xar_stat_batch(None, [canon_dir, sent])
            if ((head(bs) is None) or
                (not al_truthy(xar_stat_rec_dir_0700_p(nth(0, tail(bs)), uid_str))) or
                (not al_truthy(xar_stat_rec_reg_p(nth(1, tail(bs)), uid_str, 384)))):
                return None
            else:
                sr = xar_try_mmap_file(sent)
                if (head(sr) is None):
                    return None
                else:
                    st2 = sys_lstat(sent)
                    return (al_equal(st1, st2) and al_equal(xar_trim(tail(sr)), uid_str))

# Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
# !caps: (!fs-ro !exec !try)
def xar_ensure_cache_dir(dir: Any, proc_env: Any, proc_st: XarVecRes, mnts: Any) -> XarResult:
    if ((dir is None) or al_num_eq(al_len(dir), 0) or al_truthy(xar_has_bad_ctrl_p(dir))):
        return cons(None, "invalid cache directory path")
    else:
        shit = xar_path_symlink_hit(dir, proc_env)
        if (not (shit is None)):
            return cons(None, ("Security error: refusing symlinked cache directory: " + shit))
        else:
            clean = xar_strip_trailing_slashes(dir, al_len(dir))
            st = sys_lstat(clean)
            if (al_truthy(xar_dir_stat_p(st)) and
                al_num_eq((nth(2, st) & 4095), 448) and
                al_truthy(al_vec_get_or(proc_st, 2, None))):
                rp = xar_realpath(clean)
                if ((not (rp is None)) and al_truthy(xar_cache_sentinel_ok_p(rp, proc_st, mnts))):
                    return cons(True, rp)
                else:
                    return xar_ensure_cache_dir_slow(dir)
            else:
                return xar_ensure_cache_dir_slow(dir)

# Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
# !caps: !exec
def xar_default_tmp_cache(proc_env: Any, proc_st: XarVecRes) -> XarResult:
    if (al_truthy(al_vec_get_or(proc_st, 0, None)) and (not (al_vec_get_or(proc_st, 1, None) is None))):
        td_raw = xar_getenv(proc_env, "TMPDIR")
        td = (td_raw if ((not (td_raw is None)) and (al_len(td_raw) > 0)) else "/tmp")
        return cons(True, (td + "/alien-script-cache-" + al_vec_get_or(proc_st, 1, "")))
    else:
        ex = sys_exec(
            xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"", None),
            ""
        )
        out = nth(1, ex)
        if (al_num_eq(nth(0, ex), 0) and (al_len(out) > 0)):
            return cons(True, out)
        else:
            return cons(None, "failed to determine default temporary cache directory")

# Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
# !caps: (!fs-ro !exec !try)
def xar_resolve_cache_dir(explicit: Any, repo_root: Any, proc_env: Any, proc_st: XarVecRes, mnts: Any) -> XarResult:
    if (not (explicit is None)):
        return xar_ensure_cache_dir(explicit, proc_env, proc_st, mnts)
    else:
        env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE")
        if ((not (env_c is None)) and (al_len(env_c) > 0)):
            return xar_ensure_cache_dir(env_c, proc_env, proc_st, mnts)
        elif (not (repo_root is None)):
            repo_c = xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts")
            r = xar_ensure_cache_dir(repo_c, proc_env, proc_st, mnts)
            if al_truthy(head(r)):
                return r
            elif al_truthy(xar_str_contains_p(tail(r), "Security error")):
                return r
            else:
                return xar_let_ok((tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(), xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts))
        else:
            return xar_let_ok((tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(), xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts))

# Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
# !caps: !exec
def xar_cache_check_owners_slow(cache_dir: str, entry: str, sidecar: str) -> bool:
    sh_cmd = ("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; " + xar_sh_portable_fns() + "me=$(id -u) || exit 1; " + "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " + "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; " + "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0")
    ex = sys_exec(xar_safe_sh_argv(sh_cmd, ["_", cache_dir, entry, sidecar]), "")
    return al_bool(al_num_eq(nth(0, ex), 0))

# Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
# !caps: (!fs-ro !exec !try)
def xar_cache_check(cache_dir: str, key: str, proc_st: XarVecRes, mnts: Any) -> Any:
    entry = xar_path_join(cache_dir, ("script-" + key))
    sidecar = (entry + ".sha256")
    st_dir = sys_lstat(cache_dir)
    st_bin = sys_lstat(entry)
    st_sha = sys_lstat(sidecar)
    if (not (al_truthy(xar_dir_stat_p(st_dir)) and
        al_num_eq((nth(2, st_dir) & 4095), 448) and
        al_truthy(xar_reg_stat_p(st_bin)) and
        al_num_eq((nth(2, st_bin) & 4095), 448) and
        al_truthy(xar_reg_stat_p(st_sha)) and
        al_num_eq((nth(2, st_sha) & 4095), 384))):
        return None
    else:
        own_ok = (
            (
                lambda uid_str, bs:
                    (
                        (
                            (
                                xar_stat_rec_reg_p(nth(2, tail(bs)), uid_str, 384)
                                if al_truthy(xar_stat_rec_reg_p(nth(1, tail(bs)), uid_str, 448))
                                else None
                            )
                            if al_truthy(xar_stat_rec_dir_0700_p(nth(0, tail(bs)), uid_str))
                            else None
                        )
                        if al_truthy(head(bs))
                        else None
                    )
            )(al_vec_get_or(proc_st, 1, ""), xar_stat_batch(None, [cache_dir, entry, sidecar]))
            if (al_truthy(al_vec_get_or(proc_st, 2, None)) and
                al_truthy(xar_posix_dac_mount_p(mnts, cache_dir)))
            else xar_cache_check_owners_slow(cache_dir, entry, sidecar)
        )
        if (not al_truthy(own_ok)):
            return None
        else:
            sr = xar_try_mmap_file(sidecar)
            if ((head(sr) is None) or (not al_equal(st_sha, sys_lstat(sidecar)))):
                return None
            else:
                want = xar_trim(tail(sr))
                if (not al_truthy(xar_hex64_p(want))):
                    return None
                else:
                    br = xar_try_mmap_file(entry)
                    if ((head(br) is None) or (not al_equal(st_bin, sys_lstat(entry)))):
                        return None
                    elif al_equal(want, xar_sha256_hex(tail(br))):
                        return cons(True, entry)
                    else:
                        return None

# Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
def xar_build_alien_cmd(cli: str, compiler: str, lib_dir: Any, opts: XarOpts, script_path: str, out_bin: str) -> XarStrList:
    p0 = [cli, "--compiler", compiler]
    p1 = (append(p0, ["--lib-dir", lib_dir]) if (not (lib_dir is None)) else p0)
    p2 = (append(p1, ["-O2"]) if al_truthy(al_map_get_or(opts, "o2", None)) else p1)
    p3 = (append(p2, ["--no-typecheck"]) if al_truthy(al_map_get_or(opts, "no-typecheck", None)) else (append(p2, ["--strict-types"]) if al_truthy(al_map_get_or(opts, "strict-types", None)) else p2))
    caps = al_map_get_or(opts, "caps", None)
    p4 = (append(p3, ["--caps", caps]) if (not (caps is None)) else p3)
    p5 = (
        append(p4, ["--check-contracts"])
        if al_truthy(al_map_get_or(opts, "check-contracts", None))
        else p4
    )
    p6 = (append(p5, ["--fast"]) if al_truthy(al_map_get_or(opts, "fast", None)) else p5)
    p7 = (append(p6, ["--shake"]) if al_truthy(al_map_get_or(opts, "shake", None)) else p6)
    safe_script = (
        ("./" + script_path)
        if (al_truthy(xar_starts_with_dash_p(script_path)) and
            (xar_last_slash(script_path, al_wrap((al_len(script_path) - 1))) < 0))
        else script_path
    )
    return append(p7, ["--file", safe_script, "--bin", out_bin])

# Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
# !caps: !exec
def xar_compile_to_bin(cli: str, compiler: str, lib_dir: Any, opts: XarOpts, script_path: str, out_bin: str) -> XarVecRes:
    cmd = xar_build_alien_cmd(cli, compiler, lib_dir, opts, script_path, out_bin)
    argv = xar_shell_argv(append(["exec \"$@\"", "_"], cmd))
    ex = sys_exec(argv, "")
    rc = nth(0, ex)
    out = nth(1, ex)
    err = nth(2, ex)
    if al_num_eq(rc, 0):
        return [sym("ok"), None]
    else:
        return [sym("err"), xar_norm_rc(rc), out, err]

# Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
# !caps: (!fs-ro !exec)
def xar_ensure_file_mode(path: str, want_mode: int, oct_str: str) -> bool:
    st = sys_lstat(path)
    if (not al_truthy(xar_reg_stat_p(st))):
        return None
    elif al_num_eq((nth(2, st) & 4095), want_mode):
        return True
    elif (not al_num_eq(nth(0, sys_exec(["chmod", "--", oct_str, path], "")), 0)):
        return None
    else:
        st2 = sys_lstat(path)
        return (
            al_bool(al_num_eq((nth(2, st2) & 4095), want_mode))
            if al_truthy(xar_reg_stat_p(st2))
            else None
        )

# Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
# !caps: (!fs !exec !try)
def xar_publish_hint_in_stage(stage_dir: str, cache_dir: str, hint_key: Any, full_key: str) -> Any:
    if ((hint_key is None) or al_num_eq(al_len(hint_key), 0)):
        return None
    else:
        staged_hint = xar_path_join(stage_dir, "script.hint")
        hint_path = xar_path_join(cache_dir, (".hint-" + hint_key))
        wh = xa_try((lambda : bytes_write_file((full_key + "\n"), staged_hint, 384)))
        if (al_eq(al_vec_get_or(wh, 0, sym("err")), sym("ok")) and
            al_truthy(xar_ensure_file_mode(staged_hint, 384, "00600"))):
            _r = xa_try((lambda : sys_rename(staged_hint, hint_path)))
            return None
        else:
            return None

# Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
# !caps: (!io !fs !try)
def xar_refresh_hint_best_effort(cache_dir: str, hint_key: Any, full_key: str) -> Any:
    if ((hint_key is None) or al_num_eq(al_len(hint_key), 0)):
        return None
    else:
        hint_path = xar_path_join(cache_dir, (".hint-" + hint_key))
        tmp_path = xar_path_join(cache_dir, (".tmp.hint-" + str(sys_time_ns())))
        wh = xa_try((lambda : bytes_write_file((full_key + "\n"), tmp_path, 384)))
        if al_eq(al_vec_get_or(wh, 0, sym("err")), sym("ok")):
            st = sys_lstat(tmp_path)
            if (al_truthy(xar_reg_stat_p(st)) and al_num_eq((nth(2, st) & 4095), 384)):
                rn = xa_try((lambda : sys_rename(tmp_path, hint_path)))
                if (al_eq(al_vec_get_or(rn, 0, sym("err")), sym("ok")) and al_truthy(al_vec_get_or(rn, 1, None))):
                    return None
                else:
                    _u = xa_try((lambda : sys_unlink(tmp_path)))
                    return None
            else:
                _u = xa_try((lambda : sys_unlink(tmp_path)))
                return None
        else:
            return None

# True when the script and every transitively imported module still hash to key after compilation, proving the
# compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
# local
# !caps: (!fs-ro !try)
def xar_sources_still_match_p(key: str, opts: XarOpts, tool_fp: str, script_path: str, lib_dir: Any) -> bool:
    dr = xar_collect_script_deps(script_path, lib_dir)
    return (
        al_equal(xar_compute_cache_key(opts, tool_fp, al_vec_get_or(tail(dr), 0, ""), al_vec_get_or(tail(dr), 1, None)), key)
        if al_truthy(head(dr))
        else None
    )

# True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
# local
def xar_stale_temp_name_p(name: str) -> bool:
    return (
        (
            al_or(
                string_eq_at(name, 5, "stage."),
                lambda: al_or(string_eq_at(name, 5, "hint-"), lambda: string_eq_at(name, 5, "owner."))
            )
            if al_truthy(string_eq_at(name, 0, ".tmp."))
            else None
        )
        if (al_len(name) > 5)
        else None
    )

# Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
# local
# !caps: (!fs !exec !try)
def xar_sweep_stale_loop(cache_dir: str, names: XarStrList, now_sec: int) -> Any:
    if (names is None):
        return None
    else:
        nm = head(names)
        if (not al_truthy(xar_stale_temp_name_p(nm))):
            return xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
        else:
            p = xar_path_join(cache_dir, nm)
            st = xar_try_lstat(p)
            if ((st is None) or (not ((nth(1, st) + 86400) < now_sec))):
                return xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            elif al_truthy(xar_dir_stat_p(st)):
                xar_rm_temp_dir(p)
                return xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            else:
                _u = xa_try((lambda : sys_unlink(p)))
                return xar_sweep_stale_loop(cache_dir, tail(names), now_sec)

# Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
# local
# !caps: (!fs !exec !try)
def xar_sweep_stale_temps(cache_dir: str, stage_dir: str) -> Any:
    st = xar_try_lstat(stage_dir)
    r = xa_try((lambda : sys_readdir(cache_dir)))
    if (al_truthy(xar_dir_stat_p(st)) and al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok"))):
        return xar_sweep_stale_loop(cache_dir, al_vec_get_or(r, 1, None), nth(1, st))
    else:
        return None

# Compile script into a private staging directory inside cache-dir and atomically publish sidecar, binary, and optional
# hint; returns #(changed) without publishing when a source changed while compiling, so the caller re-hashes and retries.
# !caps: (!fs !exec !try)
def xar_cache_compile_store(cache_dir: str, key: str, hint_key: Any, cli: str, compiler: str, lib_dir: Any, opts: XarOpts, script_path: str, tool_fp: str) -> XarVecRes:
    return xar_let_ok_with(e([sym("sys-err"), e]), (stage_dir(xar_mktemp_dir_in(cache_dir, ".tmp.stage")))(), (
        lambda _sw:
            (
                lambda staged_bin:
                    (
                        lambda staged_sha:
                            (
                                lambda entry:
                                    (
                                        lambda sidecar:
                                            (
                                                lambda cres:
                                                    ((xar_rm_temp_dir(stage_dir), cres)[-1] if (not al_eq(al_vec_get_or(cres, 0, sym("err")), sym("ok"))) else ((xar_rm_temp_dir(stage_dir), [sym("changed"), None])[-1] if (not al_truthy(xar_sources_still_match_p(key, opts, tool_fp, script_path, lib_dir))) else xar_cache_publish_staged(stage_dir, staged_bin, staged_sha, entry, sidecar, cache_dir, hint_key, key)))
                                            )(xar_compile_to_bin(cli, compiler, lib_dir, opts, script_path, staged_bin))
                                    )((entry + ".sha256"))
                            )(xar_path_join(cache_dir, ("script-" + key)))
                    )(xar_path_join(stage_dir, "script.sha256"))
            )(xar_path_join(stage_dir, "script"))
    )(xar_sweep_stale_temps(cache_dir, stage_dir)))

# Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
# local
# !caps: (!fs !exec !try)
def xar_cache_publish_staged(stage_dir: str, staged_bin: str, staged_sha: str, entry: str, sidecar: str, cache_dir: str, hint_key: Any, key: str) -> XarVecRes:
    if (not al_truthy(xar_regular_file_p(staged_bin))):
        xar_rm_temp_dir(stage_dir)
        return [sym("sys-err"), "compiler succeeded but produced no binary"]
    elif (not al_truthy(xar_ensure_file_mode(staged_bin, 448, "0700"))):
        xar_rm_temp_dir(stage_dir)
        return [sym("sys-err"), "failed to chmod 0700 staged script binary"]
    else:
        br = xar_try_mmap_file(staged_bin)
        if (head(br) is None):
            xar_rm_temp_dir(stage_dir)
            return [sym("sys-err"), tail(br)]
        else:
            bsha = xar_sha256_hex(tail(br))
            wr = xa_try((lambda : bytes_write_file((bsha + "\n"), staged_sha, 384)))
            if (not al_eq(al_vec_get_or(wr, 0, sym("err")), sym("ok"))):
                xar_rm_temp_dir(stage_dir)
                return [sym("sys-err"), "failed to write cache sha256 sidecar"]
            elif (not al_truthy(xar_ensure_file_mode(staged_sha, 384, "0600"))):
                xar_rm_temp_dir(stage_dir)
                return [sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"]
            elif (not al_truthy(sys_rename(staged_sha, sidecar))):
                xar_rm_temp_dir(stage_dir)
                return [sym("sys-err"), "failed to publish cache sha256 sidecar"]
            elif (not al_truthy(sys_rename(staged_bin, entry))):
                xar_rm_temp_dir(stage_dir)
                return [sym("sys-err"), "failed to publish cached script binary"]
            else:
                xar_publish_hint_in_stage(stage_dir, cache_dir, hint_key, key)
                xar_rm_temp_dir(stage_dir)
                return [sym("ok"), entry]

# Shield an executable path containing '=' from env's NAME=VALUE argument parser.
# local
# !caps: (!fs-ro !try)
def xar_equals_safe_argv(exe: str, args: XarStrList) -> XarStrList:
    nice_bin = ("/usr/bin/nice" if (al_truthy(xar_regular_file_p("/usr/bin/nice")) and
        al_truthy(xar_executable_p("/usr/bin/nice"))) else ("/bin/nice" if (al_truthy(xar_regular_file_p("/bin/nice")) and al_truthy(xar_executable_p("/bin/nice"))) else None))
    if al_truthy(nice_bin):
        return cons(nice_bin, cons("-n", cons("0", cons("--", cons(exe, args)))))
    else:
        return cons("/bin/sh", cons("-c", cons("exec -- \"$@\"", cons("_", cons(exe, args)))))

# Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
# !caps: (!fs-ro !try)
def xar_build_exec_argv(bin_path: str, script_path: str, script_args: XarStrList) -> XarStrList:
    abs_script = xar_realpath(script_path)
    have_script = (
        al_bool((not (abs_script is None))) and
        al_bool((not al_truthy(xar_has_bad_ctrl_p(abs_script))))
    )
    safe_bin = (bin_path if al_truthy(xar_abs_path_p(bin_path)) else ("./" + bin_path))
    env_bin = ("/usr/bin/env" if al_truthy(xar_regular_file_p("/usr/bin/env")) else ("/bin/env" if al_truthy(xar_regular_file_p("/bin/env")) else None))
    env_cmd = (
        xar_equals_safe_argv(safe_bin, script_args)
        if (al_truthy(env_bin) and (string_find(safe_bin, "=", 0) >= 0))
        else cons(safe_bin, script_args)
    )
    if (al_truthy(have_script) and al_truthy(env_bin)):
        return cons(env_bin, cons("--", cons(("ALIEN_SCRIPT_PATH=" + abs_script), env_cmd)))
    elif al_truthy(have_script):
        return cons(
            "/bin/sh",
            cons(
                "-c",
                cons(
                    "ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"",
                    cons("_", cons(abs_script, cons(safe_bin, script_args)))
                )
            )
        )
    elif al_truthy(env_bin):
        return cons(env_bin, cons("-u", cons("ALIEN_SCRIPT_PATH", cons("--", env_cmd))))
    else:
        return cons(
            "/bin/sh",
            cons("-c", cons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", cons("_", cons(safe_bin, script_args))))
        )

# Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
# !caps: (!io !fs-ro !exec !try)
def xar_run_compiled(bin_path: str, script_path: str, script_args: XarStrList) -> int:
    cmd = xar_build_exec_argv(bin_path, script_path, script_args)
    ex = sys_exec(cmd, "")
    rc = nth(0, ex)
    out = nth(1, ex)
    err = nth(2, ex)
    xar_forward_io(out, err)
    return xar_norm_rc(rc)

# Emit compiler diagnostics on failed script compilation and return its normalized exit code.
# !caps: (!io !fs-ro !exec !try)
def xar_report_compile_fail(cres: XarVecRes) -> int:
    rc = al_vec_get_or(cres, 1, 1)
    out = al_vec_get_or(cres, 2, "")
    err = al_vec_get_or(cres, 3, "")
    xar_forward_io(out, err)
    if al_num_eq(rc, 0):
        return 1
    else:
        return rc

# Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
# fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
# local
# !caps: (!fs-ro !try)
def xar_no_cache_entry_diagnostic(script_path: str, lib_dir: Any) -> Any:
    dr = xar_collect_script_deps(script_path, lib_dir)
    if al_truthy(head(dr)):
        return xar_entry_diagnostic(script_path, al_vec_get_or(tail(dr), 0, ""), al_vec_get_or(tail(dr), 1, None), True)
    else:
        sr = xar_try_read_file(script_path)
        if al_truthy(head(sr)):
            return xar_entry_diagnostic(script_path, tail(sr), None, None)
        else:
            return None

# Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
# !caps: (!io !fs !exec !try)
def xar_run_no_cache(opts: XarOpts, cli: str, compiler: str, lib_dir: Any) -> int:
    script_path = al_map_get_or(opts, "script", "")
    script_args = al_map_get_or(opts, "script-args", None)
    diag = xar_no_cache_entry_diagnostic(script_path, lib_dir)
    if (not (diag is None)):
        return xar_err(diag, 1)
    else:
        return xar_let_ok_with(e(xar_err(e, 1)), tmp_dir(xar_mktemp_dir("alien-run"))(), (
            lambda tmp_bin:
                (
                    lambda cres:
                        (
                            (xar_rm_temp_dir(tmp_dir), xar_report_compile_fail(cres))[-1]
                            if (not al_eq(al_vec_get_or(cres, 0, sym("err")), sym("ok")))
                            else (
                                lambda rc:
                                    (xar_rm_temp_dir(tmp_dir), rc)[-1]
                            )(xar_run_compiled(tmp_bin, script_path, script_args))
                        )
                )(xar_compile_to_bin(cli, compiler, lib_dir, opts, script_path, tmp_bin))
        )(xar_path_join(tmp_dir, "script")))

# Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
# !caps: !exec
def xar_pick_fast_cache_dir(explicit: Any, repo_root: Any, proc_env: Any, proc_st: XarVecRes) -> Any:
    if (not (explicit is None)):
        return explicit
    else:
        env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE")
        if ((not (env_c is None)) and (al_len(env_c) > 0)):
            return env_c
        elif (not (repo_root is None)):
            return xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts")
        elif (al_truthy(al_vec_get_or(proc_st, 0, None)) and (not (al_vec_get_or(proc_st, 1, None) is None))):
            td_raw = xar_getenv(proc_env, "TMPDIR")
            td = (td_raw if ((not (td_raw is None)) and (al_len(td_raw) > 0)) else "/tmp")
            return (td + "/alien-script-cache-" + al_vec_get_or(proc_st, 1, ""))
        else:
            return None

# Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
# !caps: (!fs-ro !try)
def xar_make_hint_key(opts: XarOpts, compiler: str, cli: str, src: str, mods: list[XarVecRes]) -> Any:
    rp1 = xar_realpath(compiler)
    rp2 = xar_realpath(cli)
    if ((rp1 is None) or (rp2 is None)):
        return None
    else:
        st1 = sys_lstat(rp1)
        st2 = sys_lstat(rp2)
        if (al_truthy(xar_reg_stat_p(st1)) and al_truthy(xar_reg_stat_p(st2))):
            return xar_compute_hint_key(opts, rp1, st1, rp2, st2, src, mods)
        else:
            return None

# Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
# !caps: (!fs-ro !try)
def xar_read_valid_hint_key(canon_dir: str, hkey: str) -> Any:
    hpath = xar_path_join(canon_dir, (".hint-" + hkey))
    st_h = sys_lstat(hpath)
    if (not (al_truthy(xar_reg_stat_p(st_h)) and
        al_num_eq((nth(2, st_h) & 4095), 384) and
        (nth(0, st_h) <= 128))):
        return None
    else:
        hr = xar_try_mmap_file(hpath)
        if (head(hr) is None):
            return None
        else:
            cand_key = xar_trim(tail(hr))
            if al_truthy(xar_hex64_p(cand_key)):
                return cand_key
            else:
                return None

# Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
# !caps: (!fs-ro !exec !try)
def xar_verify_fast_warm_entry(canon_dir: str, st_dir0: Any, sent: str, st_sent: Any, rp_comp: str, st_c1: Any, rp_cli: str, st_c2: Any, cand_key: str, opts: XarOpts, body_blob: str, uid_str: str) -> XarTagResult:
    entry = xar_path_join(canon_dir, ("script-" + cand_key))
    sidecar = (entry + ".sha256")
    st_bin = sys_lstat(entry)
    st_sha = sys_lstat(sidecar)
    if (not (al_truthy(xar_reg_stat_p(st_bin)) and
        al_num_eq((nth(2, st_bin) & 4095), 448) and
        al_truthy(xar_reg_stat_p(st_sha)) and
        al_num_eq((nth(2, st_sha) & 4095), 384))):
        return cons(sym("miss"), None)
    else:
        bs = xar_stat_batch(None, [canon_dir, sent, rp_comp, rp_cli, entry, sidecar])
        if (head(bs) is None):
            return cons(sym("miss"), None)
        else:
            recs = tail(bs)
            r_dir = nth(0, recs)
            r_sent = nth(1, recs)
            r_comp = nth(2, recs)
            r_cli = nth(3, recs)
            r_bin = nth(4, recs)
            r_sha = nth(5, recs)
            if (not (al_truthy(xar_stat_rec_dir_0700_p(r_dir, uid_str)) and
                al_truthy(xar_stat_rec_reg_p(r_sent, uid_str, 384)) and
                al_truthy(xar_stat_rec_any_reg_p(r_comp)) and
                al_truthy(xar_stat_rec_any_reg_p(r_cli)) and
                al_truthy(xar_stat_rec_reg_p(r_bin, uid_str, 448)) and
                al_truthy(xar_stat_rec_reg_p(r_sha, uid_str, 384)))):
                return cons(sym("miss"), None)
            else:
                tool_fp = (rp_comp + ":" + al_at(r_comp, 3) + "\n" + rp_cli + ":" + al_at(r_cli, 3))
                real_key = xar_compute_cache_key_blob(opts, tool_fp, body_blob)
                if (not al_equal(real_key, cand_key)):
                    return cons(sym("miss"), None)
                else:
                    sent_r = xar_try_mmap_file(sent)
                    sr = xar_try_mmap_file(sidecar)
                    br = xar_try_mmap_file(entry)
                    if (al_truthy(head(sent_r)) and
                        al_equal(st_sent, sys_lstat(sent)) and
                        al_equal(xar_trim(tail(sent_r)), uid_str) and
                        al_truthy(head(sr)) and
                        al_equal(st_sha, sys_lstat(sidecar)) and
                        al_truthy(xar_hex64_p(xar_trim(tail(sr)))) and
                        al_truthy(head(br)) and
                        al_equal(st_bin, sys_lstat(entry)) and
                        al_equal(st_c1, sys_lstat(rp_comp)) and
                        al_equal(st_c2, sys_lstat(rp_cli)) and
                        al_equal(st_dir0, sys_lstat(canon_dir)) and
                        al_equal(xar_trim(tail(sr)), xar_sha256_hex(tail(br)))):
                        return cons(sym("hit"), entry)
                    else:
                        return cons(sym("miss"), None)

# Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
# Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
# !caps: (!fs-ro !exec !try)
def xar_try_fast_warm_hit(raw_dir: Any, opts: XarOpts, compiler: str, cli: str, src: str, mods: list[XarVecRes], proc_env: Any, proc_st: XarVecRes, mnts: Any) -> XarTagResult:
    if ((raw_dir is None) or al_num_eq(al_len(raw_dir), 0) or al_truthy(xar_has_bad_ctrl_p(raw_dir))):
        return cons(sym("miss"), None)
    else:
        shit = xar_path_symlink_hit(raw_dir, proc_env)
        if (not (shit is None)):
            return cons(sym("sec"), ("Security error: refusing symlinked cache directory: " + shit))
        elif (not al_truthy(al_vec_get_or(proc_st, 2, None))):
            return cons(sym("miss"), None)
        else:
            uid_str = al_vec_get_or(proc_st, 1, "")
            clean = xar_strip_trailing_slashes(raw_dir, al_len(raw_dir))
            st_dir0 = sys_lstat(clean)
            if (not (al_truthy(xar_dir_stat_p(st_dir0)) and al_num_eq((nth(2, st_dir0) & 4095), 448))):
                return cons(sym("miss"), None)
            else:
                canon_dir = xar_realpath(clean)
                if ((canon_dir is None) or (not al_truthy(xar_posix_dac_mount_p(mnts, canon_dir)))):
                    return cons(sym("miss"), None)
                else:
                    sent = xar_path_join(canon_dir, ".alien-run-v2-owner")
                    st_sent = sys_lstat(sent)
                    rp_comp = xar_realpath(compiler)
                    rp_cli = xar_realpath(cli)
                    if ((not (al_truthy(xar_reg_stat_p(st_sent)) and al_num_eq((nth(2, st_sent) & 4095), 384))) or
                        (rp_comp is None) or
                        (rp_cli is None)):
                        return cons(sym("miss"), None)
                    else:
                        st_c1 = sys_lstat(rp_comp)
                        st_c2 = sys_lstat(rp_cli)
                        if ((not al_truthy(xar_reg_stat_p(st_c1))) or (not al_truthy(xar_reg_stat_p(st_c2)))):
                            return cons(sym("miss"), None)
                        else:
                            body_blob = xar_build_key_body_blob(src, mods)
                            hkey = xar_compute_hint_key_blob(opts, rp_comp, st_c1, rp_cli, st_c2, body_blob)
                            cand_key = xar_read_valid_hint_key(canon_dir, hkey)
                            if (cand_key is None):
                                return cons(sym("miss"), None)
                            else:
                                return xar_verify_fast_warm_entry(canon_dir, st_dir0, sent, st_sent, rp_comp, st_c1, rp_cli, st_c2, cand_key, opts, body_blob, uid_str)

# Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
# !caps: (!io !fs !exec !try)
def xar_run_cached(opts: XarOpts, cli: str, compiler: str, lib_dir: Any, repo_root: Any, proc_env: Any, proc_st: XarVecRes, mnts: Any) -> int:
    return xar_run_cached_try(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts, 1)

# One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
# local
# !caps: (!io !fs !exec !try)
def xar_run_cached_try(opts: XarOpts, cli: str, compiler: str, lib_dir: Any, repo_root: Any, proc_env: Any, proc_st: XarVecRes, mnts: Any, attempt: int) -> int:
    script_path = al_map_get_or(opts, "script", "")
    script_args = al_map_get_or(opts, "script-args", None)
    build_only = al_map_get_or(opts, "build-only", None)
    return xar_let_ok_with(e(xar_err(e, 1)), (deps(xar_collect_script_deps(script_path, lib_dir)))(), (
        lambda src:
            (
                lambda mods:
                    (
                        lambda raw_cdir:
                            (
                                lambda fast:
                                    (xar_err(tail(fast), 1) if al_eq(head(fast), sym("sec")) else ((
                                        lambda bin_path:
                                            (
                                                (print(bin_path), 0)[-1]
                                                if al_truthy(build_only)
                                                else xar_run_compiled(bin_path, script_path, script_args)
                                            )
                                    )(tail(fast)) if al_eq(head(fast), sym("hit")) else xar_let_ok_with(e(xar_err(e, 1)), (cache_dir(xar_resolve_cache_dir(al_map_get_or(opts, "cache-dir", None), repo_root, proc_env, proc_st, mnts)))(tool_fp(xar_stat_fingerprint(compiler, cli))), (
                                        lambda key:
                                            (
                                                lambda hkey:
                                                    (
                                                        lambda hit:
                                                            (
                                                                (
                                                                    lambda bin_path:
                                                                        (xar_refresh_hint_best_effort(cache_dir, hkey, key), (
                                                                            (print(bin_path), 0)[-1]
                                                                            if al_truthy(build_only)
                                                                            else xar_run_compiled(bin_path, script_path, script_args)
                                                                        ))[-1]
                                                                )(tail(hit))
                                                                if (not (hit is None))
                                                                else (
                                                                    lambda diag:
                                                                        (
                                                                            xar_err(diag, 1)
                                                                            if (not (diag is None))
                                                                            else (
                                                                                lambda sres:
                                                                                    ((
                                                                                        lambda bin_path:
                                                                                            (
                                                                                                (print(bin_path), 0)[-1]
                                                                                                if al_truthy(build_only)
                                                                                                else xar_run_compiled(bin_path, script_path, script_args)
                                                                                            )
                                                                                    )(al_vec_get_or(sres, 1, "")) if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("ok")) else (xar_report_compile_fail(sres) if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("err")) else (xar_run_cached_try(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts, al_wrap((attempt + 1))) if (al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("changed")) and (attempt < 3)) else (xar_err(("script or imported module sources kept changing during compilation (" + str(attempt) + " attempts); refusing to cache a binary that does not match them"), 1) if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("changed")) else xar_err(al_vec_get_or(sres, 1, "cache compile error"), 1)))))
                                                                            )(xar_cache_compile_store(cache_dir, key, hkey, cli, compiler, lib_dir, opts, script_path, tool_fp))
                                                                        )
                                                                )(xar_entry_diagnostic(script_path, src, mods, True))
                                                            )
                                                    )(xar_cache_check(cache_dir, key, proc_st, mnts))
                                            )(xar_make_hint_key(opts, compiler, cli, src, mods))
                                    )(xar_compute_cache_key(opts, tool_fp, src, mods)))))
                            )(xar_try_fast_warm_hit(raw_cdir, opts, compiler, cli, src, mods, proc_env, proc_st, mnts))
                    )(xar_pick_fast_cache_dir(al_map_get_or(opts, "cache-dir", None), repo_root, proc_env, proc_st))
            )(al_vec_get_or(deps, 1, None))
    )(al_vec_get_or(deps, 0, "")))

# Check whether a single capability token is one of the 9 supported static capability names.
def xar_caps_name_ok_p(s):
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
                        (al_equal(s, "exec") or (al_equal(s, "actors") or (al_equal(s, "jit") or al_equal(s, "try"))))
                    )
                )
            )
        )
    )

# Validate each comma-separated capability token inside a --caps specification.
def xar_caps_parts_valid_loop(s, n, start, i):
    if (i >= n):
        return xar_caps_name_ok_p(al_sub(s, start, n))
    elif al_num_eq(al_at(s, i), 44):
        return (
            xar_caps_parts_valid_loop(s, n, al_wrap((i + 1)), al_wrap((i + 1)))
            if al_truthy(xar_caps_name_ok_p(al_sub(s, start, i)))
            else None
        )
    else:
        return xar_caps_parts_valid_loop(s, n, start, al_wrap((i + 1)))

# Accept none, all, *, empty string, or a comma-separated list of known capability names.
def xar_caps_valid_p(s):
    return (
        True
        if al_equal(s, "")
        else (
            True
            if al_equal(s, "none")
            else (
                True
                if al_equal(s, "all")
                else (True if al_equal(s, "*") else xar_caps_parts_valid_loop(s, al_len(s), 0, 0))
            )
        )
    )

# Print alien-run usage and option reference to stdout.
# !caps: !io
def xar_print_help() -> int:
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]")
    print("Options:")
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)")
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)")
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)")
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)")
    print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)")
    print("  --check-contracts     Enable runtime requires/ensures contract checks")
    print("  --fast                Use warm compile daemon when running (falls back to cold)")
    print("  --shake               Enable dead-code elimination for smaller cached binaries")
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)")
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)")
    print("  --no-typecheck        Skip offline static type checking for faster script launch")
    print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any")
    print("  -O2, --O2, --o2       Compile script with -O2 optimization")
    print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap")
    print("  --self-test           Run the built-in self-test suite")
    print("  -h, --help            Print usage and exit 0")
    return 0

# Initialize the default CLI option map.
def xar_default_opts() -> XarOpts:
    return {}

# Consume a required string value for flag and continue parsing alien-run options.
def xar_take_opt(flag: str, rest: XarStrList, opts: XarOpts, key: str) -> XarResult:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Consume, lowercase, and validate a --caps argument before continuing option parsing.
def xar_take_caps(rest, opts):
    if (rest is None):
        return cons(None, "missing value for --caps")
    else:
        v = string_downcase(head(rest))
        if al_truthy(xar_caps_valid_p(v)):
            return xar_parse_args_loop(tail(rest), map_put(opts, "caps", v))
        else:
            return cons(
                None,
                ("invalid --caps value: " + head(rest) + " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)")
            )

# Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
def xar_parse_args_loop(args: XarStrList, opts: XarOpts) -> XarResult:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if al_equal(a, "--"):
            if (rest is None):
                return cons(None, "missing <script.aln> after --")
            else:
                return cons(True, map_put(map_put(opts, "script", head(rest)), "script-args", tail(rest)))
        elif (al_equal(a, "-h") or al_equal(a, "--help")):
            return cons(True, map_put(opts, "help", True))
        elif al_equal(a, "--self-test"):
            return xar_parse_args_loop(rest, map_put(opts, "self-test", True))
        elif al_equal(a, "--build-only"):
            return xar_parse_args_loop(rest, map_put(opts, "build-only", True))
        elif al_equal(a, "--no-cache"):
            return xar_parse_args_loop(rest, map_put(opts, "no-cache", True))
        elif al_equal(a, "--no-typecheck"):
            return xar_parse_args_loop(rest, map_put(opts, "no-typecheck", True))
        elif al_equal(a, "--strict-types"):
            return xar_parse_args_loop(rest, map_put(opts, "strict-types", True))
        elif (al_equal(a, "-O2") or al_equal(a, "--o2") or al_equal(a, "--O2")):
            return xar_parse_args_loop(rest, map_put(opts, "o2", True))
        elif al_equal(a, "--check-contracts"):
            return xar_parse_args_loop(rest, map_put(opts, "check-contracts", True))
        elif al_equal(a, "--fast"):
            return xar_parse_args_loop(rest, map_put(opts, "fast", True))
        elif al_equal(a, "--shake"):
            return xar_parse_args_loop(rest, map_put(opts, "shake", True))
        elif al_equal(a, "--caps"):
            return xar_take_caps(rest, opts)
        elif al_equal(a, "--lib-dir"):
            return xar_take_opt(a, rest, opts, "lib-dir")
        elif al_equal(a, "--compiler"):
            return xar_take_opt(a, rest, opts, "compiler")
        elif al_equal(a, "--cli"):
            return xar_take_opt(a, rest, opts, "cli")
        elif al_equal(a, "--cache-dir"):
            return xar_take_opt(a, rest, opts, "cache-dir")
        elif (al_equal(a, "--gc-size") or al_equal(a, "--gc-thresh")):
            if (rest is None):
                return cons(None, ("missing value for " + a))
            elif (not al_truthy(xar_uint_str_p(head(rest)))):
                return cons(None, ("invalid integer for " + a + ": " + head(rest)))
            else:
                return xar_parse_args_loop(tail(rest), map_put(opts, "gc-size", head(rest)))
        elif al_truthy(xar_starts_with_dash_p(a)):
            return cons(None, ("unknown option: " + a))
        else:
            return cons(True, map_put(map_put(opts, "script", a), "script-args", rest))

# Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
# !caps: !io
def xar_st_record(ok: bool, name: str, detail: str, st: list[int]) -> list[int]:
    passed = al_vec_get_or(st, 0, 0)
    failed = al_vec_get_or(st, 1, 0)
    label = (str(al_wrap((al_wrap((passed + failed)) + 1))) + ". " + name)
    if al_truthy(ok):
        print(("[PASS] " + label + ((" (" + detail + ")") if (al_len(detail) > 0) else "")))
        return [al_wrap((passed + 1)), failed]
    else:
        print(("[FAIL] " + label + ((": " + detail) if (al_len(detail) > 0) else "")))
        return [passed, al_wrap((failed + 1))]

# Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
# !caps: !exec
def xar_st_inode_stamp(path: str) -> str:
    ex = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path],
        ""
    )
    out = xar_trim(nth(1, ex))
    if al_num_eq(nth(0, ex), 0):
        return out
    else:
        return ""

# Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
# !caps: !fs-ro
def xar_st_dir_entry_count(dir: str) -> int:
    xs = sys_readdir(dir)
    return xar_st_count_real_entries(xs, 0)

# Tail-recursively count directory entries excluding "." and "..".
def xar_st_count_real_entries(xs: XarStrList, acc: int) -> int:
    if (xs is None):
        return acc
    else:
        e = head(xs)
        if (al_equal(e, ".") or al_equal(e, "..")):
            return xar_st_count_real_entries(tail(xs), acc)
        else:
            return xar_st_count_real_entries(tail(xs), al_wrap((acc + 1)))

# Verify that every element of a string list is pairwise distinct (for cache key separation checks).
def xar_st_all_distinct_p(xs):
    if (xs is None):
        return True
    elif al_truthy(xar_str_list_contains_p(tail(xs), head(xs))):
        return None
    else:
        return xar_st_all_distinct_p(tail(xs))

# Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
def xar_st_base_cmd(self_exe: str, cli: str, compiler: str, gc_size: Any) -> XarStrList:
    if (not (gc_size is None)):
        return [self_exe, "--gc-size", gc_size, "--cli", cli, "--compiler", compiler]
    else:
        return [self_exe, "--cli", cli, "--compiler", compiler]

# Run a child alien-run invocation and return #(rc out err elapsed-ns).
# !caps: (!io !exec)
def xar_st_exec(cmd: XarStrList) -> XarVecRes:
    t0 = sys_time_ns()
    ex = sys_exec(cmd, "")
    t1 = sys_time_ns()
    return [xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]

# Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
# !caps: (!io !exec)
def xar_st_exec_tmpdir(tmpdir: str, cmd: XarStrList) -> XarVecRes:
    sh_cmd = append(["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir], cmd)
    t0 = sys_time_ns()
    ex = sys_exec(sh_cmd, "")
    t1 = sys_time_ns()
    return [xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]

# Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
# !caps: (!io !exec)
def xar_st_exec_env_nocache(tmpdir: str, cmd: XarStrList) -> XarVecRes:
    sh_cmd = append(
        [
            "/bin/sh",
            "-c",
            "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
            "_",
            tmpdir
        ],
        cmd
    )
    t0 = sys_time_ns()
    ex = sys_exec(sh_cmd, "")
    t1 = sys_time_ns()
    return [xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]

# Return t iff string s ends with exact suffix sfx.
def xar_ends_with_p(s: str, sfx: str) -> bool:
    slen = al_len(s)
    flen = al_len(sfx)
    return (xar_match_at_loop(s, al_wrap((slen - flen)), sfx, 0, flen) if (slen >= flen) else None)

# Read stat inode:nlink string for path via stat -c '%i:%h' to verify hardlink rejection and inode replacement.
# !caps: !exec
def xar_st_ino_nlink(path: str) -> str:
    ex = sys_exec(["stat", "-c", "%i:%h", "--", path], "")
    out = xar_trim(nth(1, ex))
    if al_num_eq(nth(0, ex), 0):
        return out
    else:
        return ""

# Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
# !caps: (!io !fs !exec !try)
def xar_st_run_audit_checks(self_exe: str, cli: str, compiler: str, base: XarStrList, work: str, cache_dir: str, fast_script: str, st0: list[int]) -> list[int]:
    mi1 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" + "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n")
    mi2 = (mi1 + "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n")
    mi3 = (mi2 + "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n")
    mi4 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n" + "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n")
    mi5 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" + "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n")
    ok15 = (
        (
            (
                al_bool((not al_truthy(xar_mount_exec_ok_p(mi3, "/a/parent/sub/comp")))) and
                (
                    al_bool((not al_truthy(xar_posix_dac_mount_p(mi4, "/a/parent/sub/c")))) and
                    al_bool((not al_truthy(xar_posix_dac_mount_p(mi5, "/a/parent/sub/c"))))
                )
            )
            if al_truthy(xar_mount_exec_ok_p(mi2, "/a/parent/sub/comp"))
            else None
        )
        if (not al_truthy(xar_mount_exec_ok_p(mi1, "/a/parent/sub/comp")))
        else None
    )
    st15 = xar_st_record(ok15, "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)", ("5 over-mount cases verified" if al_truthy(ok15) else "over-mount bypassed"), st0)
    hl_cache = xar_path_join(work, "hl_cache")
    hl_other = xar_path_join(work, "hl_other")
    hl_script = xar_path_join(work, "hl_s.aln")
    _mhl = sys_mkdir(hl_other)
    _whl = write_file(hl_script, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n")
    r16_0 = xar_st_exec(append(base, ["--cache-dir", hl_cache, "--build-only", hl_script]))
    hl_bin = xar_trim(al_vec_get_or(r16_0, 1, ""))
    hl_sha = (hl_bin + ".sha256")
    hl_sent = xar_path_join(hl_cache, ".alien-run-v2-owner")
    in1 = xar_st_ino_nlink(hl_bin)
    _l1 = sys_exec(["ln", "--", hl_bin, xar_path_join(hl_other, "b1")], "")
    _l2 = sys_exec(["ln", "--", hl_sent, xar_path_join(hl_other, "s1")], "")
    r16_1 = xar_st_exec(append(base, ["--cache-dir", hl_cache, hl_script]))
    in2 = xar_st_ino_nlink(hl_bin)
    sn2 = xar_st_ino_nlink(hl_sent)
    _l3 = sys_exec(["ln", "--", hl_bin, xar_path_join(hl_other, "b2")], "")
    r16_2 = xar_st_exec(append(base, ["--cache-dir", hl_cache, hl_script]))
    in3 = xar_st_ino_nlink(hl_bin)
    sh3 = xar_st_ino_nlink(hl_sha)
    _l4 = sys_exec(["ln", "--", hl_sha, xar_path_join(hl_other, "h4")], "")
    r16_3 = xar_st_exec(append(base, ["--cache-dir", hl_cache, hl_script]))
    sh4 = xar_st_ino_nlink(hl_sha)
    ok16 = (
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
                                                    (xar_ends_with_p(sh4, ":1") if (not al_equal(sh3, sh4)) else None)
                                                    if al_equal(al_vec_get_or(r16_3, 1, ""), "hl-ok\n")
                                                    else None
                                                )
                                                if al_num_eq(al_vec_get_or(r16_3, 0, 1), 0)
                                                else None
                                            )
                                            if al_truthy(xar_ends_with_p(in3, ":1"))
                                            else None
                                        )
                                        if (not al_equal(in2, in3))
                                        else None
                                    )
                                    if al_equal(al_vec_get_or(r16_2, 1, ""), "hl-ok\n")
                                    else None
                                )
                                if al_num_eq(al_vec_get_or(r16_2, 0, 1), 0)
                                else None
                            )
                            if al_truthy(xar_ends_with_p(sn2, ":1"))
                            else None
                        )
                        if al_truthy(xar_ends_with_p(in2, ":1"))
                        else None
                    )
                    if (not al_equal(in1, in2))
                    else None
                )
                if al_equal(al_vec_get_or(r16_1, 1, ""), "hl-ok\n")
                else None
            )
            if al_num_eq(al_vec_get_or(r16_1, 0, 1), 0)
            else None
        )
        if al_num_eq(al_vec_get_or(r16_0, 0, 1), 0)
        else None
    )
    st16 = xar_st_record(ok16, "cache fast path enforces nlink == 1 on sentinel/binary/sidecar", (
        "hardlinks rejected & replaced"
        if al_truthy(ok16)
        else (in1 + " -> " + in2 + " -> " + in3 + " / " + sh3 + " -> " + sh4)
    ), st15)
    rp_file = xar_path_join(work, "rp_reg_file")
    rp_dir = xar_path_join(work, "rp_real_dir")
    rp_bad = xar_path_join(work, "rp_bad_slash")
    rp_flink = xar_path_join(work, "rp_file_link")
    rp_bad_ch = xar_path_join(work, "rp_bad_chain")
    rp_good = xar_path_join(work, "rp_good_slash")
    rp_dlink = xar_path_join(work, "rp_dir_link")
    rp_good_ch = xar_path_join(work, "rp_good_chain")
    _wrf = write_file(rp_file, "x")
    _mrd = sys_mkdir(rp_dir)
    _rl1 = sys_exec(["ln", "-s", (rp_file + "/"), rp_bad], "")
    _rl2 = sys_exec(["ln", "-s", rp_file, rp_flink], "")
    _rl3 = sys_exec(["ln", "-s", (rp_flink + "/"), rp_bad_ch], "")
    _rl4 = sys_exec(["ln", "-s", (rp_dir + "/"), rp_good], "")
    _rl5 = sys_exec(["ln", "-s", rp_dir, rp_dlink], "")
    _rl6 = sys_exec(["ln", "-s", (rp_dlink + "/"), rp_good_ch], "")
    rp_dir_c = xar_realpath(rp_dir)
    ok17 = (
        al_bool((xar_realpath(rp_bad) is None)) and
        (
            al_bool((xar_realpath(rp_bad_ch) is None)) and
            (
                al_bool((not (rp_dir_c is None))) and
                (al_equal(xar_realpath(rp_good), rp_dir_c) and al_equal(xar_realpath(rp_good_ch), rp_dir_c))
            )
        )
    )
    st17 = xar_st_record(ok17, "xar-realpath preserves trailing '/' on symlink targets", ("file/ -> nil, dir/ -> dir" if al_truthy(ok17) else "trailing-slash mismatch"), st16)
    f3_sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; " + "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; " + "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; " + "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; " + "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " + "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " + "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); " + "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); " + "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; " + "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; " + "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; " + "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; " + "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; " + "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; " + "exit 0")
    r18 = xar_st_exec(["/bin/sh", "-c", f3_sh, "_", work, self_exe, cli, compiler, fast_script, cache_dir])
    ok18 = al_bool(al_num_eq(al_vec_get_or(r18, 0, 1), 0))
    st18 = xar_st_record(ok18, "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)", (
        "CWD hijack & lib injection blocked"
        if al_truthy(ok18)
        else ("rc=" + str(al_vec_get_or(r18, 0, -1)) + " " + al_vec_get_or(r18, 2, ""))
    ), st17)
    f4_sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; " + "mkdir -p \"$w/fp/build\"; " + "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; " + "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; " + "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; " + "sz=$(stat -c %s -- \"$w/fp/build/alien-compiler\"); mt=$(stat -c %Y -- \"$w/fp/build/alien-compiler\"); " + "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 755 \"$w/fp/build/c.new\"; " + "mv -f -- \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; touch -d \"@$mt\" -- \"$w/fp/build/alien-compiler\"; " + "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; " + "exit 0")
    r19 = xar_st_exec(["/bin/sh", "-c", f4_sh, "_", work, self_exe, cli, compiler])
    ok19 = al_bool(al_num_eq(al_vec_get_or(r19, 0, 1), 0))
    st19 = xar_st_record(ok19, "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)", (
        "same-size/mtime swap caused cache miss"
        if al_truthy(ok19)
        else ("rc=" + str(al_vec_get_or(r19, 0, -1)))
    ), st18)
    f11_sh = ("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; " + "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; " + "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; " + "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); " + "[ \"$out\" = \"UNSET\" ]")
    r20 = xar_st_exec(append(["/bin/sh", "-c", f11_sh, "_", work, cache_dir], base))
    ok20 = al_bool(al_num_eq(al_vec_get_or(r20, 0, 1), 0))
    st20 = xar_st_record(ok20, "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)", (
        "ALIEN_SCRIPT_PATH=UNSET"
        if al_truthy(ok20)
        else ("rc=" + str(al_vec_get_or(r20, 0, -1)) + " " + al_vec_get_or(r20, 2, ""))
    ), st19)
    bf_sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " + "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; " + "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; " + "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; " + "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; " + "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; " + "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" " + "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " + "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; " + "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" " + "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" " + "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " + "[ \"$out2\" = \"fast-ok\" ]; [ \"$(stat -c '%a' -- \"$c0777\")\" = \"700\" ]; " + "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" " + "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); " + "[ \"$out3\" = \"fast-ok\" ]")
    r21 = xar_st_exec(["/bin/sh", "-c", bf_sh, "_", work, self_exe, cli, compiler, fast_script])
    ok21 = al_bool(al_num_eq(al_vec_get_or(r21, 0, 1), 0))
    st21 = xar_st_record(ok21, "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]", (
        "mktemp/0700/exec-ok hardened"
        if al_truthy(ok21)
        else ("rc=" + str(al_vec_get_or(r21, 0, -1)) + " " + al_vec_get_or(r21, 2, ""))
    ), st20)
    eq_sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " + "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; " + "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); " + "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]")
    r22 = xar_st_exec(["/bin/sh", "-c", eq_sh, "_", work, self_exe, cli, compiler, fast_script])
    ok22 = al_bool(al_num_eq(al_vec_get_or(r22, 0, 1), 0))
    st22 = xar_st_record(ok22, "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths", (
        "stderr clean on '=' cache path"
        if al_truthy(ok22)
        else ("rc=" + str(al_vec_get_or(r22, 0, -1)) + " " + al_vec_get_or(r22, 2, ""))
    ), st21)
    return st22

# Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
# local
# !caps: (!io !exec)
def xar_st_entry_rejected_p(base: XarStrList, flags: XarStrList, script: str, diag_sub: str) -> bool:
    r = xar_st_exec(append(base, append(flags, [script])))
    return (
        (
            xar_str_contains_p(al_vec_get_or(r, 2, ""), diag_sub)
            if al_equal(al_vec_get_or(r, 1, "x"), "")
            else None
        )
        if al_num_eq(al_vec_get_or(r, 0, 0), 1)
        else None
    )

# Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
# a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
# !caps: (!io !fs !exec !try)
def xar_st_run_entry_checks(cli: str, base: XarStrList, work: str, st0: list[int]) -> list[int]:
    ep_main = xar_path_join(work, "ep_main.aln")
    ep_priv = xar_path_join(work, "ep_priv.aln")
    ep_unexp = xar_path_join(work, "ep_unexported.aln")
    ep_mod = xar_path_join(work, "ep_module.aln")
    ep_none = xar_path_join(work, "ep_none.aln")
    ep_top = xar_path_join(work, "ep_toplevel.aln")
    ep_call = xar_path_join(work, "ep_main_called.aln")
    ep_mac = xar_path_join(work, "ep_macro.aln")
    ep_gen = xar_path_join(work, "ep_generic.aln")
    ep_cache = xar_path_join(work, "ep_cache")
    _w1 = write_file(ep_main, "(def main () -> i64 !io (print \"main-ran\") 7)\n")
    _w2 = write_file(ep_priv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n")
    _w3 = write_file(
        ep_unexp,
        "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n"
    )
    _w4 = write_file(
        ep_mod,
        "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n"
    )
    _w5 = write_file(ep_none, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n")
    _w6 = write_file(ep_top, "(def helper () 1)\n(print \"top-ran\")\n")
    _w7 = write_file(ep_call, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n")
    _w8 = write_file(
        ep_mac,
        "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n"
    )
    _w9 = write_file(ep_gen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n")
    cf = ["--cache-dir", ep_cache]
    rej_ok = (
        (
            (
                (
                    (
                        (
                            xar_st_entry_rejected_p(base, cf, ep_none, "defines no xa-cli-main entrypoint")
                            if al_truthy(xar_st_entry_rejected_p(base, cf, ep_mod, "module-scoped"))
                            else None
                        )
                        if al_truthy(xar_st_entry_rejected_p(base, cf, ep_unexp, "omits xa-cli-main"))
                        else None
                    )
                    if al_truthy(xar_st_entry_rejected_p(base, cf, ep_priv, "defined with def- or defun-local"))
                    else None
                )
                if al_truthy(xar_st_entry_rejected_p(base, append(cf, ["--build-only"]), ep_main, "defines main but no xa-cli-main"))
                else None
            )
            if al_truthy(xar_st_entry_rejected_p(base, ["--no-cache"], ep_main, "defines main but no xa-cli-main entrypoint"))
            else None
        )
        if al_truthy(xar_st_entry_rejected_p(base, cf, ep_main, "defines main but no xa-cli-main entrypoint"))
        else None
    )
    r_top = xar_st_exec(append(base, append(cf, [ep_top])))
    r_call = xar_st_exec(append(base, append(cf, [ep_call])))
    r_mac = xar_st_exec(append(base, append(cf, [ep_mac])))
    r_gen = xar_st_exec(append(base, append(cf, [ep_gen])))
    left = (xar_st_dir_entry_count(ep_cache) if al_truthy(xar_dir_p(ep_cache)) else 0)
    ok24 = (
        (
            al_bool(al_num_eq(al_vec_get_or(r_top, 0, 1), 0)) and
            (
                al_equal(al_vec_get_or(r_top, 1, ""), "top-ran\n") and
                (
                    al_bool(al_num_eq(al_vec_get_or(r_call, 0, 1), 0)) and
                    (
                        al_equal(al_vec_get_or(r_call, 1, ""), "called-ran\n") and
                        (
                            al_bool(al_num_eq(al_vec_get_or(r_mac, 0, 1), 5)) and
                            (
                                al_equal(al_vec_get_or(r_mac, 1, ""), "macro-ran\n") and
                                (
                                    al_bool(al_num_eq(al_vec_get_or(r_gen, 0, 1), 6)) and
                                    al_equal(al_vec_get_or(r_gen, 1, ""), "generic-ran\n")
                                )
                            )
                        )
                    )
                )
            )
        )
        if al_truthy(rej_ok)
        else None
    )
    st24 = xar_st_record(ok24, "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0", (
        "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run"
        if al_truthy(ok24)
        else ("rejected=" + ("ok" if al_truthy(rej_ok) else "FAIL") + " top=" + str(al_vec_get_or(r_top, 0, -1)) + " call=" + str(al_vec_get_or(r_call, 0, -1)) + " macro=" + str(al_vec_get_or(r_mac, 0, -1)) + " generic=" + str(al_vec_get_or(r_gen, 0, -1)) + " cache-entries=" + str(left))
    ), st0)
    tt_dir = xar_path_join(work, "toctou")
    _md = sys_mkdir(tt_dir)
    tt_script = xar_path_join(tt_dir, "s.aln")
    tt_cli = xar_path_join(tt_dir, "fakecli")
    tt_cache = xar_path_join(tt_dir, "cache")
    v1_src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n"
    _wv1 = write_file(tt_script, v1_src)
    _wfc = write_file(
        tt_cli,
        ("#!/bin/sh\n" + "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; " + "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n" + "exec \"$XAR_TT_CLI\" \"$@\"\n")
    )
    _cfc = sys_exec(["chmod", "--", "755", tt_cli], "")
    tt_env = ["/usr/bin/env", ("XAR_TT_DIR=" + tt_dir), ("XAR_TT_CLI=" + cli)]
    tt_cmd = append(tt_env, append(base, ["--cli", tt_cli, "--cache-dir", tt_cache, tt_script]))
    r25a = xar_st_exec(tt_cmd)
    _wv2 = write_file(tt_script, v1_src)
    r25b = xar_st_exec(tt_cmd)
    ok25 = (
        al_bool(al_num_eq(al_vec_get_or(r25a, 0, 1), 0)) and
        (
            al_equal(al_vec_get_or(r25a, 1, ""), "v2\n") and
            (
                al_bool(al_num_eq(al_vec_get_or(r25b, 0, 1), 0)) and
                al_equal(al_vec_get_or(r25b, 1, ""), "v1\n")
            )
        )
    )
    st25 = xar_st_record(ok25, "source edited mid-compile is never cached under the pre-edit key", (
        "edit re-hashed & recompiled; restored source recompiled"
        if al_truthy(ok25)
        else ("run1=" + xar_strip_one_nl(al_vec_get_or(r25a, 1, "")) + " run2=" + xar_strip_one_nl(al_vec_get_or(r25b, 1, "")) + " " + al_vec_get_or(r25a, 2, "") + al_vec_get_or(r25b, 2, ""))
    ), st24)
    sw_cache = xar_path_join(work, "sweep_cache")
    sw_script = xar_path_join(work, "sweep_s.aln")
    _ws1 = write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n")
    r26a = xar_st_exec(append(base, ["--cache-dir", sw_cache, sw_script]))
    sw_sh = ("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; " + ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; " + "touch -d '2 days ago' -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"")
    r26s = xar_st_exec(["/bin/sh", "-c", sw_sh, "_", sw_cache])
    _ws2 = write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n")
    r26b = xar_st_exec(append(base, ["--cache-dir", sw_cache, sw_script]))
    ok26 = (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((not (xar_try_lstat(xar_path_join(sw_cache, ".tmp.keep")) is None)))
                                if al_truthy(xar_dir_p(xar_path_join(sw_cache, ".tmp.stage.NEWX")))
                                else None
                            )
                            if (xar_try_lstat(xar_path_join(sw_cache, ".tmp.hint-1")) is None)
                            else None
                        )
                        if (xar_try_lstat(xar_path_join(sw_cache, ".tmp.stage.OLDX")) is None)
                        else None
                    )
                    if al_equal(al_vec_get_or(r26b, 1, ""), "sw2\n")
                    else None
                )
                if al_num_eq(al_vec_get_or(r26b, 0, 1), 0)
                else None
            )
            if al_num_eq(al_vec_get_or(r26s, 0, 1), 0)
            else None
        )
        if al_num_eq(al_vec_get_or(r26a, 0, 1), 0)
        else None
    )
    st26 = xar_st_record(ok26, "day-old staging dirs/temps of killed runs are swept on the next cold compile", (
        "stale stage dir & hint temp removed; fresh stage dir kept"
        if al_truthy(ok26)
        else ("rc=" + str(al_vec_get_or(r26a, 0, -1)) + "/" + str(al_vec_get_or(r26s, 0, -1)) + "/" + str(al_vec_get_or(r26b, 0, -1)) + " " + al_vec_get_or(r26s, 2, ""))
    ), st25)
    return st26

# Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
# !caps: (!io !fs !exec !try)
def xar_st_run_safety_and_speed(base: XarStrList, work: str, cache_dir: str, st0: list[int]) -> list[int]:
    pure_script = xar_path_join(work, "pure_ok.aln")
    io_script = xar_path_join(work, "io_need.aln")
    cc_script = xar_path_join(work, "contracts.aln")
    fast_script = xar_path_join(work, "fast_hello.aln")
    write_file(pure_script, "(def xa-cli-main ()\n  0)\n")
    write_file(io_script, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n")
    write_file(
        cc_script,
        ("(def pos-inc (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 0))\n" + "  (+ x 1))\n" + "(def bad-ens (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 100))\n" + "  (+ x 1))\n" + "(def xa-cli-main () !io\n" + "  (let ((a (cdr (sys-argv))))\n" + "    (cond\n" + "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n" + "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n" + "      (t (print (pos-inc 5)) 0))))\n")
    )
    write_file(fast_script, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n")
    r10_pure = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--caps", "none", pure_script]))
    r10_io = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--caps", "none", io_script]))
    r10_io_ok = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--caps", "io", io_script]))
    ok10 = (
        (
            (
                (
                    al_bool(al_num_eq(al_vec_get_or(r10_io_ok, 0, 1), 0)) and
                    al_equal(al_vec_get_or(r10_io_ok, 1, ""), "io-ok\n")
                )
                if al_truthy(xar_str_contains_p(al_vec_get_or(r10_io, 2, ""), "Capability error"))
                else None
            )
            if (not al_num_eq(al_vec_get_or(r10_io, 0, 0), 0))
            else None
        )
        if al_num_eq(al_vec_get_or(r10_pure, 0, 1), 0)
        else None
    )
    st10 = xar_st_record(ok10, "--caps static isolation (pure ok, !io rejected under none)", ("pure=" + str(al_vec_get_or(r10_pure, 0, -1)) + ", io/none=" + str(al_vec_get_or(r10_io, 0, -1)) + ", io/io=" + str(al_vec_get_or(r10_io_ok, 0, -1))), st0)
    r11_ok = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--check-contracts", cc_script]))
    r11_req = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--check-contracts", cc_script, "req"]))
    r11_ens = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--check-contracts", cc_script, "ens"]))
    ok11 = (
        (
            (
                (
                    (
                        xar_str_contains_p(al_vec_get_or(r11_ens, 2, ""), "Contract violation")
                        if (not al_num_eq(al_vec_get_or(r11_ens, 0, 0), 0))
                        else None
                    )
                    if al_truthy(xar_str_contains_p(al_vec_get_or(r11_req, 2, ""), "Contract violation"))
                    else None
                )
                if (not al_num_eq(al_vec_get_or(r11_req, 0, 0), 0))
                else None
            )
            if al_equal(al_vec_get_or(r11_ok, 1, ""), "6\n")
            else None
        )
        if al_num_eq(al_vec_get_or(r11_ok, 0, 1), 0)
        else None
    )
    st11 = xar_st_record(ok11, "--check-contracts catches requires & ensures violations", ("ok=" + str(al_vec_get_or(r11_ok, 0, -1)) + ", req=" + str(al_vec_get_or(r11_req, 0, -1)) + ", ens=" + str(al_vec_get_or(r11_ens, 0, -1))), st10)
    b_base = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--build-only", io_script]))
    b_o2 = xar_st_exec(append(base, ["--cache-dir", cache_dir, "-O2", "--build-only", io_script]))
    b_caps = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--caps", "io", "--build-only", io_script]))
    b_cc = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--check-contracts", "--build-only", io_script]))
    b_shk = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--shake", "--build-only", io_script]))
    b_fst = xar_st_exec(append(base, ["--cache-dir", cache_dir, "--fast", "--build-only", io_script]))
    paths12 = [
        xar_strip_one_nl(al_vec_get_or(b_base, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_o2, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_caps, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_cc, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_shk, 1, "")),
        xar_strip_one_nl(al_vec_get_or(b_fst, 1, ""))
    ]
    st_b0 = sys_lstat(head(paths12))
    st_s0 = sys_lstat((head(paths12) + ".sha256"))
    ok12 = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (al_bool(al_num_eq((nth(2, st_s0) & 4095), 384)) if al_truthy(xar_reg_stat_p(st_s0)) else None)
                                        if al_num_eq((nth(2, st_b0) & 4095), 448)
                                        else None
                                    )
                                    if al_truthy(xar_reg_stat_p(st_b0))
                                    else None
                                )
                                if al_truthy(xar_st_all_distinct_p(paths12))
                                else None
                            )
                            if al_num_eq(al_vec_get_or(b_fst, 0, 1), 0)
                            else None
                        )
                        if al_num_eq(al_vec_get_or(b_shk, 0, 1), 0)
                        else None
                    )
                    if al_num_eq(al_vec_get_or(b_cc, 0, 1), 0)
                    else None
                )
                if al_num_eq(al_vec_get_or(b_caps, 0, 1), 0)
                else None
            )
            if al_num_eq(al_vec_get_or(b_o2, 0, 1), 0)
            else None
        )
        if al_num_eq(al_vec_get_or(b_base, 0, 1), 0)
        else None
    )
    st12 = xar_st_record(ok12, "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast", ("6 distinct 0700/0600 entries" if al_truthy(ok12) else "cache key collision or build error"), st11)
    sp_script = xar_path_join(work, "script_path_check.aln")
    _wsp = write_file(
        sp_script,
        "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n"
    )
    r13_sp = xar_st_exec(append(base, ["--cache-dir", cache_dir, sp_script]))
    want_sp = xar_realpath(sp_script)
    r13_cold = xar_st_exec(append(base, ["--cache-dir", cache_dir, fast_script]))
    r13_warm = xar_st_exec(append(base, ["--cache-dir", cache_dir, fast_script]))
    ok13 = (
        al_bool(al_num_eq(al_vec_get_or(r13_sp, 0, 1), 0)) and
        (
            al_bool((not (want_sp is None))) and
            (
                al_equal(xar_strip_one_nl(al_vec_get_or(r13_sp, 1, "")), want_sp) and
                (
                    al_bool(al_num_eq(al_vec_get_or(r13_cold, 0, 1), 0)) and
                    (
                        al_equal(al_vec_get_or(r13_cold, 1, ""), "fast-ok\n") and
                        (
                            al_bool(al_num_eq(al_vec_get_or(r13_warm, 0, 1), 0)) and
                            (
                                al_equal(al_vec_get_or(r13_warm, 1, ""), "fast-ok\n") and
                                (
                                    al_bool((al_vec_get_or(r13_warm, 3, 0) < al_vec_get_or(r13_cold, 3, 0))) and
                                    al_bool((al_vec_get_or(r13_warm, 3, 0) < 50000000))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    st13 = xar_st_record(ok13, "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH", ("cold=" + xar_format_ms(al_vec_get_or(r13_cold, 3, 0)) + "ms, warm=" + xar_format_ms(al_vec_get_or(r13_warm, 3, 0)) + "ms"), st12)
    return st13

# Execute the 26-check built-in self-test suite in an isolated temporary workspace.
# !caps: (!io !fs !exec !try)
def xar_run_self_test(opts: XarOpts, self_exe: str, self_dir: str, mnts: Any) -> int:
    return xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(al_map_get_or(opts, "cli", None), self_dir, ["alien"], "alien CLI", "--cli", mnts)))(
        compiler(xar_resolve_tool(al_map_get_or(opts, "compiler", None), self_dir, ["alien-compiler", "xa_stage2"], "compiler", "--compiler", mnts)),
        work(xar_mktemp_dir("alien-run-selftest"))
    ), (
        lambda proc_env:
            (
                lambda gc_size:
                    (
                        lambda cli_rp:
                            (
                                lambda comp_rp:
                                    (
                                        lambda cli_abs:
                                            (
                                                lambda comp_abs:
                                                    (
                                                        lambda raw_base:
                                                            (
                                                                lambda base:
                                                                    (
                                                                        lambda lib_dir:
                                                                            (
                                                                                lambda sub_dir:
                                                                                    (
                                                                                        lambda cache_dir:
                                                                                            (
                                                                                                lambda tmp_root:
                                                                                                    (
                                                                                                        lambda real_sym_tgt:
                                                                                                            (
                                                                                                                lambda sym_cache:
                                                                                                                    (
                                                                                                                        lambda sym_work:
                                                                                                                            (
                                                                                                                                lambda sym_lib:
                                                                                                                                    (
                                                                                                                                        lambda unused_cache:
                                                                                                                                            (
                                                                                                                                                lambda mod_leaf:
                                                                                                                                                    (
                                                                                                                                                        lambda mod_wrap:
                                                                                                                                                            (
                                                                                                                                                                lambda app_script:
                                                                                                                                                                    (
                                                                                                                                                                        lambda args_script:
                                                                                                                                                                            (
                                                                                                                                                                                lambda exit_script:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda notc_script:
                                                                                                                                                                                            (sys_mkdir(lib_dir), sys_mkdir(sub_dir), sys_mkdir(tmp_root), sys_mkdir(real_sym_tgt), sys_exec(["ln", "-s", real_sym_tgt, sym_cache], ""), sys_exec(["ln", "-s", work, sym_work], ""), sys_exec(["ln", "-s", lib_dir, sym_lib], ""), write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n"), write_file(
                                                                                                                                                                                                mod_wrap,
                                                                                                                                                                                                "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"
                                                                                                                                                                                            ), write_file(
                                                                                                                                                                                                app_script,
                                                                                                                                                                                                "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"
                                                                                                                                                                                            ), write_file(args_script, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n"), write_file(
                                                                                                                                                                                                exit_script,
                                                                                                                                                                                                "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"
                                                                                                                                                                                            ), write_file(
                                                                                                                                                                                                notc_script,
                                                                                                                                                                                                "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"
                                                                                                                                                                                            ), (
                                                                                                                                                                                                lambda cmd_app:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda r1:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda b1:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda bin1:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda stamp1:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda ok1:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda st1:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda r2:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda stamp2:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda ok2:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda st2:
                                                                                                                                                                                                                                                                                    (write_file(
                                                                                                                                                                                                                                                                                        app_script,
                                                                                                                                                                                                                                                                                        "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"
                                                                                                                                                                                                                                                                                    ), (
                                                                                                                                                                                                                                                                                        lambda r3:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda b3:
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        lambda bin3:
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                lambda ok3:
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        lambda st3:
                                                                                                                                                                                                                                                                                                                            (write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n"), (
                                                                                                                                                                                                                                                                                                                                lambda r4:
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        lambda b4:
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                lambda bin4:
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        lambda ok4:
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                lambda st4:
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        lambda r5a:
                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                lambda r5b:
                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                        lambda ok5:
                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                lambda st5:
                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                        lambda e0:
                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                lambda e1:
                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                        lambda e2:
                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                lambda e42:
                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda ok6:
                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda st6:
                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda b7:
                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda bin7:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda d7:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda bad7:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda ok7:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda st7:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r8a:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda left8a:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r8b:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda left8b:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r8c:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda left8c:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r8d:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda ok8:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda st8:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9a:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r9b:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9c:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r9e:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda dang_sym:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda _ds9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9j:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r9k:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9l:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda sgid_parent:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda _sg1:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda _sg2:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9d:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda real_cwd9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda dang_pwd9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda _rc9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda _dp9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r9f:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9g:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r9h:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r9i:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r9m:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda tgt_cnt:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda ok9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda st9:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda st13:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r14a:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r14b:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r14c:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda b14a:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda b14b:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda bin14a:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda bin14b:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda ok14:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda st14:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda strict_script:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda _w15:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda r15_cf:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda r15_run:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda b15d:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda b15n:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda b15s:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda bin15d:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda bin15n:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda bin15s:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda ok15s:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda st15s:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        lambda st23:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                lambda st_final:
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (xar_rm_temp_dir(work), print(("alien-run self-test: " + str(al_vec_get_or(st_final, 0, 0)) + " passed, " + str(al_vec_get_or(st_final, 1, 1)) + " failed")), (0 if al_num_eq(al_vec_get_or(st_final, 1, 1), 0) else 1))[-1]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_run_entry_checks(cli_abs, base, work, st23))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_run_audit_checks(self_exe, cli_abs, comp_abs, base, work, cache_dir, xar_path_join(work, "fast_hello.aln"), st15s))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok15s, "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key", (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    "3 distinct tc/no-tc/strict cache keys"
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(ok15s)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else ("cf=" + str(al_vec_get_or(r15_cf, 0, -1)) + " run=" + str(al_vec_get_or(r15_run, 0, -1)))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                ), st14))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (al_bool((not al_equal(bin15s, bin15d))) and al_bool((not al_equal(bin15s, bin15n))))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_regular_file_p(bin15s))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xar_regular_file_p(bin15n))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xar_regular_file_p(bin15d))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(b15s, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_num_eq(al_vec_get_or(b15n, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_num_eq(al_vec_get_or(b15d, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_equal(al_vec_get_or(r15_run, 1, ""), "strict-ok\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(r15_run, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(al_vec_get_or(r15_cf, 2, ""), "--strict-types cannot be combined with --no-typecheck"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r15_cf, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_strip_one_nl(al_vec_get_or(b15s, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_strip_one_nl(al_vec_get_or(b15n, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_strip_one_nl(al_vec_get_or(b15d, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--strict-types", "--build-only", strict_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--no-typecheck", "--build-only", strict_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--build-only", strict_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--strict-types", strict_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--strict-types", "--no-typecheck", strict_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(write_file(strict_script, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_path_join(work, "strict_ok.aln"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok14, "--no-typecheck bypass + cache key separation", (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    "distinct cache keys"
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(ok14)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else ("rc=" + str(al_vec_get_or(r14a, 0, -1)) + "/" + str(al_vec_get_or(r14b, 0, -1)) + "/" + str(al_vec_get_or(r14c, 0, -1)))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                ), st13))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (al_bool((not al_equal(bin14a, bin14b))) if al_truthy(xar_regular_file_p(bin14b)) else None)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xar_regular_file_p(bin14a))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_num_eq(al_vec_get_or(b14b, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(b14a, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_equal(al_vec_get_or(r14c, 1, ""), "2\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_num_eq(al_vec_get_or(r14c, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_equal(al_vec_get_or(r14b, 1, ""), "2\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(r14b, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(al_or(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    xar_str_contains_p(al_vec_get_or(r14a, 2, ""), "Type error"),
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    lambda: xar_str_contains_p(al_vec_get_or(r14a, 1, ""), "Type error")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r14a, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_strip_one_nl(al_vec_get_or(b14b, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_strip_one_nl(al_vec_get_or(b14a, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--no-typecheck", "--build-only", args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--build-only", args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec_tmpdir(tmp_root, append(base, ["--no-cache", "--no-typecheck", notc_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--no-typecheck", notc_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, notc_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_run_safety_and_speed(base, work, cache_dir, st9))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok9, "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)", ("rc=" + str(al_vec_get_or(r9a, 0, -1)) + "/" + str(al_vec_get_or(r9c, 0, -1)) + "/" + str(al_vec_get_or(r9e, 0, -1)) + "/" + str(al_vec_get_or(r9g, 0, -1)) + "/" + str(al_vec_get_or(r9h, 0, -1)) + "/" + str(al_vec_get_or(r9i, 0, -1)) + ", target-entries=" + str(tgt_cnt)), st8))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )((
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
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            xar_str_contains_p(al_vec_get_or(r9m, 2, ""), "symlink")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r9m, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xar_str_contains_p(al_vec_get_or(r9i, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if (not al_num_eq(al_vec_get_or(r9i, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(al_vec_get_or(r9h, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r9h, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_equal(al_vec_get_or(r9g, 1, ""), "val2=42\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(r9g, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_equal(al_vec_get_or(r9f, 1, ""), "(\"dpwd-ok\")\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_num_eq(al_vec_get_or(r9f, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_equal(al_vec_get_or(r9d, 1, ""), "(\"sgid-ok\")\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(r9d, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(al_vec_get_or(r9l, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r9l, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xar_str_contains_p(al_vec_get_or(r9k, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if (not al_num_eq(al_vec_get_or(r9k, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(al_vec_get_or(r9j, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r9j, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xar_str_contains_p(al_vec_get_or(r9e, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if (not al_num_eq(al_vec_get_or(r9e, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(al_vec_get_or(r9c, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r9c, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_num_eq(tgt_cnt, 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(r9b, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xar_str_contains_p(al_vec_get_or(r9a, 2, ""), "symlink"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (not al_num_eq(al_vec_get_or(r9a, 0, 0), 0))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_dir_entry_count(real_sym_tgt))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            base,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ["--lib-dir", "ghost/../sym_lib/../lib", "--cache-dir", cache_dir, "./app.aln"]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    base,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    ["--lib-dir", "ghost/../sym_lib", "--cache-dir", cache_dir, "./app.aln"]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            base,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ["--lib-dir", "sym_lib", "--cache-dir", cache_dir, "./app.aln"]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", sym_work],
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    base,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    ["--lib-dir", "lib", "--cache-dir", cache_dir, "./app.aln"]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            [
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                "/bin/sh",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                "-c",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                "_",
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                real_cwd9,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                dang_pwd9
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ],
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            base,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            ["--cache-dir", "okcache", args_script, "dpwd-ok"]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(sys_exec(["ln", "-s", xar_path_join(work, "no_such_dir/../real_cwd9"), dang_pwd9], ""))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(sys_mkdir(real_cwd9))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_path_join(work, "dangling_pwd9"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_path_join(work, "real_cwd9"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", xar_path_join(sgid_parent, "subcache"), args_script, "sgid-ok"])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(sys_exec(["chmod", "--", "2755", sgid_parent], ""))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(sys_mkdir(sgid_parent))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_path_join(work, "sgid_parent"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", xar_path_join(work, "ghost/../dang_sym/../sub"), args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", xar_path_join(work, "ghost/../dang_sym/.."), args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", xar_path_join(work, "ghost/../sym_cache/.."), args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(sys_exec(["ln", "-s", xar_path_join(real_sym_tgt, "nonexistent"), dang_sym], ""))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_path_join(work, "dang_sym"))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", xar_path_join(work, "ghost/../sym_cache/sub"), args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", sym_cache],
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    base,
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    ["--cache-dir", "relcache", args_script]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", (sym_cache + " "), args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", sym_cache, args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_record(ok8, "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup", ("leftover=" + str(left8a) + "," + str(left8b) + "," + str(left8c)), st7))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )((
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        xar_regular_file_p(xar_strip_one_nl(al_vec_get_or(r8d, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_num_eq(al_vec_get_or(r8d, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if (not al_truthy(xar_dir_p(unused_cache)))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_num_eq(left8c, 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_equal(al_vec_get_or(r8c, 1, ""), "(\"env-nocache\")\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_num_eq(al_vec_get_or(r8c, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(left8b, 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                if al_num_eq(al_vec_get_or(r8b, 0, 0), 42)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if al_num_eq(left8a, 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        if al_equal(al_vec_get_or(r8a, 1, ""), "(\"nocache\")\n")
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(r8a, 0, 1), 0)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec_env_nocache(tmp_root, append(raw_base, ["--cache-dir", cache_dir, "--build-only", args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_dir_entry_count(tmp_root))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec_env_nocache(tmp_root, append(raw_base, ["--cache-dir", unused_cache, args_script, "env-nocache"])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_dir_entry_count(tmp_root))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec_tmpdir(tmp_root, append(base, ["--no-cache", exit_script, "42"])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_dir_entry_count(tmp_root))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec_tmpdir(tmp_root, append(base, ["--no-cache", args_script, "nocache"])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok7, "--build-only direct exec + --no-cache conflict (rc=2)", (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    "verified"
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(ok7)
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    else ("rc=" + str(al_vec_get_or(b7, 0, -1)) + "/" + str(al_vec_get_or(d7, 0, -1)) + "/" + str(al_vec_get_or(bad7, 0, -1)))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                ), st6))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            al_bool(al_num_eq(al_vec_get_or(b7, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                al_bool(al_num_eq(al_vec_get_or(d7, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    al_equal(al_vec_get_or(d7, 1, ""), "(\"direct\" \"--ok\")\n") and
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    al_bool(al_num_eq(al_vec_get_or(bad7, 0, 0), 2))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--build-only", "--no-cache", args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            xar_st_exec([bin7, "direct", "--ok"])
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            if (al_num_eq(al_vec_get_or(b7, 0, 1), 0) and
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                al_truthy(xar_abs_path_p(bin7)) and
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                al_truthy(xar_executable_p(bin7)))
                                                                                                                                                                                                                                                                                                                                                                                                                                                                            else [1, "", "", 0]
                                                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_strip_one_nl(al_vec_get_or(b7, 1, "")))
                                                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--build-only", args_script])))
                                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok6, "exact exit code propagation (0, 1, 2, 42)", (str(al_vec_get_or(e0, 0, -1)) + "," + str(al_vec_get_or(e1, 0, -1)) + "," + str(al_vec_get_or(e2, 0, -1)) + "," + str(al_vec_get_or(e42, 0, -1))), st5))
                                                                                                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                                                                                                            al_bool(al_num_eq(al_vec_get_or(e0, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                                                                al_bool(al_num_eq(al_vec_get_or(e1, 0, 0), 1)) and
                                                                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                                                                    al_bool(al_num_eq(al_vec_get_or(e2, 0, 0), 2)) and
                                                                                                                                                                                                                                                                                                                                                                                                                                                    al_bool(al_num_eq(al_vec_get_or(e42, 0, 0), 42))
                                                                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "42"])))
                                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "2"])))
                                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "1"])))
                                                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "0"])))
                                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok5, "verbatim argument forwarding (--help/--unknown/--)", ("forwarded exact" if al_truthy(ok5) else ("out=" + al_vec_get_or(r5a, 1, ""))), st4))
                                                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                                                            al_bool(al_num_eq(al_vec_get_or(r5a, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                al_equal(al_vec_get_or(r5a, 1, ""), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") and
                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                    al_bool(al_num_eq(al_vec_get_or(r5b, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                                                                                                    al_equal(al_vec_get_or(r5b, 1, ""), "(\"--help\")\n")
                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--", args_script, "--help"])))
                                                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--cache-dir", cache_dir, args_script, "--help", "--unknown", "-h", "--", "-j", "4"])))
                                                                                                                                                                                                                                                                                                                                                            )(xar_st_record(ok4, "cache invalidation on transitive module change", ("new cache key" if al_truthy(ok4) else ("out=" + al_vec_get_or(r4, 1, ""))), st3))
                                                                                                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                                                                                                            al_bool(al_num_eq(al_vec_get_or(r4, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                                                            (al_equal(al_vec_get_or(r4, 1, ""), "val2=42\n") and al_bool((not al_equal(bin4, bin3))))
                                                                                                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                                                                                                            )(xar_trim(al_vec_get_or(b4, 1, "")))
                                                                                                                                                                                                                                                                                                                                    )(xar_st_exec(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script])))
                                                                                                                                                                                                                                                                                                                            )(xar_st_exec(cmd_app)))[-1]
                                                                                                                                                                                                                                                                                                                    )(xar_st_record(ok3, "cache invalidation on script change", ("new cache key" if al_truthy(ok3) else ("out=" + al_vec_get_or(r3, 1, ""))), st2))
                                                                                                                                                                                                                                                                                                            )((
                                                                                                                                                                                                                                                                                                                    al_bool(al_num_eq(al_vec_get_or(r3, 0, 1), 0)) and
                                                                                                                                                                                                                                                                                                                    (al_equal(al_vec_get_or(r3, 1, ""), "val2=15\n") and al_bool((not al_equal(bin3, bin1))))
                                                                                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                                                                                    )(xar_trim(al_vec_get_or(b3, 1, "")))
                                                                                                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script])))
                                                                                                                                                                                                                                                                                    )(xar_st_exec(cmd_app)))[-1]
                                                                                                                                                                                                                                                                            )(xar_st_record(ok2, "warm cache hit (reused + faster)", ("warm=" + xar_format_ms(al_vec_get_or(r2, 3, 0)) + "ms vs cold=" + xar_format_ms(al_vec_get_or(r1, 3, 0)) + "ms"), st1))
                                                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                                                            al_bool(al_num_eq(al_vec_get_or(r2, 0, 1), 0)) and
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_equal(al_vec_get_or(r2, 1, ""), "val=15\n") and
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_bool((al_len(stamp1) > 0)) and
                                                                                                                                                                                                                                                                                    (al_equal(stamp1, stamp2) and al_bool((al_vec_get_or(r2, 3, 0) < al_vec_get_or(r1, 3, 0))))
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                                                            )(xar_st_inode_stamp(bin1))
                                                                                                                                                                                                                                                    )(xar_st_exec(cmd_app))
                                                                                                                                                                                                                                            )(xar_st_record(ok1, "cold compile + transitive --lib-dir import", ("cold=" + xar_format_ms(al_vec_get_or(r1, 3, 0)) + "ms"), [0, 0]))
                                                                                                                                                                                                                                    )((
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (xar_regular_file_p((bin1 + ".sha256")) if al_truthy(xar_regular_file_p(bin1)) else None)
                                                                                                                                                                                                                                                    if al_num_eq(al_vec_get_or(b1, 0, 1), 0)
                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                if al_equal(al_vec_get_or(r1, 1, ""), "val=15\n")
                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                            if al_num_eq(al_vec_get_or(r1, 0, 1), 0)
                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                        ))
                                                                                                                                                                                                                            )(xar_st_inode_stamp(bin1))
                                                                                                                                                                                                                    )(xar_trim(al_vec_get_or(b1, 1, "")))
                                                                                                                                                                                                            )(xar_st_exec(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script])))
                                                                                                                                                                                                    )(xar_st_exec(cmd_app))
                                                                                                                                                                                            )(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, app_script])))[-1]
                                                                                                                                                                                    )(xar_path_join(work, "notc.aln"))
                                                                                                                                                                            )(xar_path_join(work, "exit_code.aln"))
                                                                                                                                                                    )(xar_path_join(work, "args.aln"))
                                                                                                                                                            )(xar_path_join(work, "app.aln"))
                                                                                                                                                    )(xar_path_join(lib_dir, "wrap.aln"))
                                                                                                                                            )(xar_path_join(sub_dir, "leaf.aln"))
                                                                                                                                    )(xar_path_join(work, "unused_nocache_dir"))
                                                                                                                            )(xar_path_join(work, "sym_lib"))
                                                                                                                    )(xar_path_join(work, "sym_work"))
                                                                                                            )(xar_path_join(work, "sym_cache"))
                                                                                                    )(xar_path_join(work, "real_cache"))
                                                                                            )(xar_path_join(work, "tmproot"))
                                                                                    )(xar_path_join(work, "cache"))
                                                                            )(xar_path_join(lib_dir, "sub"))
                                                                    )(xar_path_join(work, "lib"))
                                                            )((
                                                                    append(["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"], raw_base)
                                                                    if al_equal(xar_getenv(proc_env, "ALIEN_SCRIPT_NO_CACHE"), "1")
                                                                    else raw_base
                                                                ))
                                                    )(xar_st_base_cmd(self_exe, cli_abs, comp_abs, gc_size))
                                            )((comp_rp if (not (comp_rp is None)) else compiler))
                                    )((cli_rp if (not (cli_rp is None)) else cli))
                            )(xar_realpath(compiler))
                    )(xar_realpath(cli))
            )(al_map_get_or(opts, "gc-size", None))
    )(xar_load_proc_env()))

# Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
# !caps: (!io !fs !exec !try)
def xa_cli_main() -> int:
    argv = sys_argv()
    argv0 = al_list_head_or(argv, "")
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xar_err("no script given (use --help for usage)", 2)
    else:
        return xar_let_ok_with(e(xar_err(e, 2)), (opts(xar_parse_args_loop(args, xar_default_opts())))(), (xar_print_help() if al_truthy(al_map_get_or(opts, "help", None)) else ((
            lambda self_exe:
                (
                    lambda self_dir:
                        (lambda mnts: xar_run_self_test(opts, self_exe, self_dir, mnts))(xar_load_mountinfo())
                )((xar_dirname(self_exe) if al_truthy(xar_abs_path_p(self_exe)) else ""))
        )(xar_real_self_exe(argv0)) if al_truthy(al_map_get_or(opts, "self-test", None)) else (xar_err("--strict-types cannot be combined with --no-typecheck", 2) if (al_truthy(al_map_get_or(opts, "strict-types", None)) and
            al_truthy(al_map_get_or(opts, "no-typecheck", None))) else (xar_err("--build-only cannot be combined with --no-cache", 2) if (al_truthy(al_map_get_or(opts, "build-only", None)) and
            al_truthy(al_map_get_or(opts, "no-cache", None))) else (xar_err("missing <script.aln> (use --help for usage)", 2) if (al_map_get_or(opts, "script", None) is None) else (
            lambda script_path:
                (xar_err("invalid script path", 1) if (al_num_eq(al_len(script_path), 0) or al_truthy(xar_has_bad_ctrl_p(script_path))) else (xar_err(("script file not found or not a regular file: " + script_path), 1) if (not al_truthy(xar_regular_file_p(script_path))) else (
                    lambda self_dir, proc_env, proc_st, mnts:
                        xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(al_map_get_or(opts, "cli", None), self_dir, ["alien"], "alien CLI", "--cli", mnts)))(compiler(xar_resolve_tool(al_map_get_or(opts, "compiler", None), self_dir, ["alien-compiler", "xa_stage2"], "compiler", "--compiler", mnts))), (
                            lambda repo_root:
                                xar_let_ok_with(e(xar_err(e, 1)), (lib_dir(xar_resolve_lib_dir(al_map_get_or(opts, "lib-dir", None), repo_root)))(), (
                                    lambda env_no_cache:
                                        (
                                            lambda no_cache:
                                                (
                                                    xar_run_no_cache(opts, cli, compiler, lib_dir)
                                                    if al_truthy(no_cache)
                                                    else xar_run_cached(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts)
                                                )
                                        )(al_or(
                                                al_map_get_or(opts, "no-cache", None),
                                                lambda: (
                                                    al_bool((not al_truthy(al_map_get_or(opts, "build-only", None))))
                                                    if al_truthy(env_no_cache)
                                                    else None
                                                )
                                            ))
                                )(al_equal(xar_getenv(proc_env, "ALIEN_SCRIPT_NO_CACHE"), "1")))
                        )(xar_detect_repo_root(self_dir, cli)))
                )(xar_real_self_dir(argv0), xar_load_proc_env(), xar_load_proc_status(), xar_load_mountinfo())))
        )(al_map_get_or(opts, "script", ""))))))))

