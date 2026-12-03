# [Alien pure view (python) | 108 fns, 0 structs | 49 effectful]
# effects: sys-exec=22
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
defmacro(xar_let_ok, bnds(_rest, body), ((head(body) if (tail(body) is None) else quasiquote(unquote_splicing(body))) if (bnds is None) else (lambda b: quasiquote((lambda res_: (res_ if (head(res_) is None) else (lambda unquote: xar_let_ok(unquote(tail(bnds)), unquote_splicing(body)))(tail(res_))))(unquote(nth(1, b)))))(head(bnds))))

# Result binder invoking custom error handler (evar ebody) on (nil . err).
defmacro(xar_let_ok_with, err_spec(bnds, _rest, body), ((head(body) if (tail(body) is None) else quasiquote(unquote_splicing(body))) if (bnds is None) else (lambda b, evar, ebody: quasiquote((lambda res_: ((lambda unquote: unquote(ebody))(tail(res_)) if (head(res_) is None) else (lambda unquote: xar_let_ok_with(unquote(err_spec), unquote(tail(bnds)), unquote_splicing(body)))(tail(res_))))(unquote(nth(1, b)))))(head(bnds), head(err_spec), head(tail(err_spec)))))

# Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
defmacro(xar_let_err_with, err_spec(bnds, _rest, body), ((head(body) if (tail(body) is None) else quasiquote(unquote_splicing(body))) if (bnds is None) else (lambda b, evar, ebody: quasiquote((lambda res_: ((lambda unquote: unquote(ebody))(tail(res_)) if al_eq(head(res_), sym("err")) else (lambda unquote: xar_let_err_with(unquote(err_spec), unquote(tail(bnds)), unquote_splicing(body)))(tail(res_))))(unquote(nth(1, b)))))(head(bnds), head(err_spec), head(tail(err_spec)))))

# Write non-empty text to stdout without duplicating a trailing newline.
# !caps: !io
def xar_write_stdout(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, -1), 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# Write non-empty text to fd 2 via print-err without duplicating a trailing newline.
# !caps: !io
def xar_print_err_raw(s, n):
    if al_num_eq(al_at(s, -1), 10):
        return print_err(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print_err(s)

# Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
# !caps: (!io !fs-ro)
def xar_write_stderr(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        return xar_print_err_raw(s, n)
    else:
        return xar_write_stdout(s)

# Relay captured child stdout and stderr faithfully without adding spurious blank lines.
# !caps: (!io !fs-ro)
def xar_forward_io(out, err):
    xar_write_stdout(out)
    xar_write_stderr(err)
    return None

# Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
def xar_norm_rc(rc):
    if (rc < 0):
        return al_wrap((128 + al_wrap((0 - rc))))
    else:
        return rc

# Print an alien-run error line to stderr and return the requested process exit code.
# !caps: (!io !fs-ro)
def xar_err(msg, code):
    xar_write_stderr(("alien-run: error: " + msg + "\n"))
    return code

# Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
def xar_hex_nibble(v):
    if (v < 10):
        return bytes_byte(al_wrap((48 + v)))
    else:
        return bytes_byte(al_wrap((87 + v)))

# Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
def xar_bytes_to_hex_loop(b, i, n, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(b, i)
        return xar_bytes_to_hex_loop(b, al_wrap((i + 1)), n, cons(xar_hex_nibble((c & 15)), cons(xar_hex_nibble(((c >> 4) & 15)), acc)))

# Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
def xar_sha256_hex(s):
    raw = sha256(s)
    return xar_bytes_to_hex_loop(raw, 0, al_len(raw), None)

# Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
def xar_hex_char_p(c):
    return ((al_bool((c >= 48)) and al_bool((c <= 57))) or (al_bool((c >= 97)) and al_bool((c <= 102))))

# Tail-recursively verify that every byte of a string is lowercase hexadecimal.
def xar_hex64_loop(s, i, n):
    if (i >= n):
        return True
    elif al_truthy(xar_hex_char_p(al_at(s, i))):
        return xar_hex64_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
def xar_hex64_p(s):
    return ((xar_hex64_loop(s, 0, 64) if al_num_eq(al_len(s), 64) else None) if stringp(s) else None)

# Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
def xar_bad_ctrl_byte_p(cc):
    return (al_bool((cc < 32)) or al_bool(al_num_eq(cc, 127)))

# Tail-recursively scan a string for disallowed ASCII control bytes.
def xar_has_bad_ctrl_loop(s, i, n):
    if (i >= n):
        return None
    elif al_truthy(xar_bad_ctrl_byte_p(al_at(s, i))):
        return True
    else:
        return xar_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a string contains any unsafe control byte.
def xar_has_bad_ctrl_p(s):
    if (s is None):
        return None
    else:
        return xar_has_bad_ctrl_loop(s, 0, al_len(s))

# Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
def xar_strip_one_nl(s):
    if (s is None):
        return ""
    else:
        n = al_len(s)
        if ((n > 0) and al_num_eq(al_at(s, al_wrap((n - 1))), 10)):
            return al_sub(s, 0, al_wrap((n - 1)))
        else:
            return s

# Tail-recursively check that every byte in a string is an ASCII decimal digit ('0'-'9').
def xar_uint_str_loop(s, i, n):
    if (i >= n):
        return True
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xar_uint_str_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Validate that a string is a non-empty unsigned ASCII decimal integer.
def xar_uint_str_p(s):
    return ((xar_uint_str_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None) if stringp(s) else None)

# Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
def xar_ws_byte_p(cc):
    return (al_bool(al_num_eq(cc, 32)) or (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13)))))

# Advance past leading ASCII whitespace to find the first non-blank index.
def xar_trim_left(s, i, n):
    if (i >= n):
        return i
    elif al_truthy(xar_ws_byte_p(al_at(s, i))):
        return xar_trim_left(s, al_wrap((i + 1)), n)
    else:
        return i

# Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
def xar_trim_right(s, lo, hi):
    if (hi <= lo):
        return lo
    elif al_truthy(xar_ws_byte_p(al_at(s, al_wrap((hi - 1))))):
        return xar_trim_right(s, lo, al_wrap((hi - 1)))
    else:
        return hi

# Strip leading and trailing ASCII whitespace, returning empty string for nil.
def xar_trim(s):
    if (s is None):
        return ""
    else:
        n = al_len(s)
        lo = xar_trim_left(s, 0, n)
        hi = xar_trim_right(s, lo, n)
        return al_sub(s, lo, hi)

# Scan backward to find the last '/' separator in a path, or -1 if none.
def xar_last_slash(s, i):
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xar_last_slash(s, al_wrap((i - 1)))

# Strip trailing slashes from a POSIX path while preserving root "/".
def xar_strip_trailing_slashes(path, hi):
    if ((hi > 1) and al_num_eq(al_at(path, al_wrap((hi - 1))), 47)):
        return xar_strip_trailing_slashes(path, al_wrap((hi - 1)))
    else:
        return al_sub(path, 0, hi)

# Return the parent directory portion of a POSIX path.
def xar_dirname(path):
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
def xar_basename(path):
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
def xar_path_join(dir, name):
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, -1), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Check whether a path is non-empty and starts with '/'.
def xar_abs_path_p(p):
    return (al_bool((not (p is None))) and (al_bool((al_len(p) > 0)) and al_bool(al_num_eq(al_at(p, 0), 47))))

# Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
def xar_explicit_path(p):
    if ((p is None) or al_num_eq(al_len(p), 0) or (xar_last_slash(p, al_wrap((al_len(p) - 1))) >= 0)):
        return p
    else:
        return ("./" + p)

# Test whether a CLI token begins with '-'.
def xar_starts_with_dash_p(s):
    return (al_bool((not (s is None))) and (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 45))))

# Compare needle bytes against haystack starting at pos.
def xar_match_at_loop(hay, pos, needle, j, nlen):
    if (j >= nlen):
        return True
    elif al_num_eq(al_at(hay, al_wrap((pos + j))), al_at(needle, j)):
        return xar_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    else:
        return None

# Linearly scan haystack positions for the first occurrence of needle.
def xar_str_find_loop(hay, pos, maxpos, needle, nlen):
    if (pos > maxpos):
        return -1
    elif al_truthy(xar_match_at_loop(hay, pos, needle, 0, nlen)):
        return pos
    else:
        return xar_str_find_loop(hay, al_wrap((pos + 1)), maxpos, needle, nlen)

# Return true if needle occurs anywhere inside haystack.
def xar_str_contains_p(hay, needle):
    if ((hay is None) or (needle is None)):
        return None
    else:
        hlen = al_len(hay)
        nlen = al_len(needle)
        if al_num_eq(nlen, 0):
            return True
        elif (nlen > hlen):
            return None
        else:
            return al_bool((xar_str_find_loop(hay, 0, al_wrap((hlen - nlen)), needle, nlen) >= 0))

# Test string list membership by structural equality.
def xar_str_list_contains_p(xs, target):
    if (xs is None):
        return None
    elif al_equal(head(xs), target):
        return True
    else:
        return xar_str_list_contains_p(tail(xs), target)

# Format a nanosecond duration as milliseconds rounded to one decimal place.
def xar_format_ms(dt_ns):
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Lowercase the first character of a parse-lisp error message for consistent formatting.
def xar_lc_first(msg):
    if (stringp(msg) and (al_len(msg) > 0)):
        return (string_downcase(al_sub(msg, 0, 1)) + al_sub(msg, 1, al_len(msg)))
    else:
        return msg

# Check via sys-stat that a path exists and is a regular file (S_IFREG).
# !caps: !fs-ro
def xar_regular_file_p(path):
    st = sys_stat(path)
    return (al_bool((not (st is None))) and (al_bool((not al_truthy(nth(3, st)))) and al_bool(al_num_eq((nth(2, st) & 61440), 32768))))

# Check via sys-stat that a path exists and is a directory.
# !caps: !fs-ro
def xar_dir_p(path):
    st = sys_stat(path)
    return (al_bool((not (st is None))) and al_bool((not (nth(3, st) is None))))

# Check via sys-stat that a non-directory path has at least one execute permission bit.
# !caps: !fs-ro
def xar_executable_p(path):
    st = sys_stat(path)
    return (al_bool((not (st is None))) and (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0)))))

# Verify via shell test -x that the current user actually has execute permission on path.
# !caps: !exec
def xar_exec_ok_p(path):
    return al_bool(al_num_eq(nth(0, sys_exec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")), 0))

# Walk every prefix component of a path (expanding logical $PWD for relative paths) and return the first symlink found.
# !caps: !exec
def xar_path_symlink_hit(path):
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xar_has_bad_ctrl_p(path)):
        return path
    else:
        sh_cmd = ("PATH=/usr/bin:/bin; p=\"$1\"; " + "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "[ -n \"$p\" ] || exit 0; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; " + "done; exit 0")
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", path], "")
        if al_num_eq(nth(0, ex), 2):
            return nth(1, ex)
        else:
            return None

# Resolve canonical absolute path via readlink -f, stripping only the single trailing newline.
# !caps: !exec
def xar_realpath(path):
    if ((path is None) or al_num_eq(al_len(path), 0) or al_truthy(xar_has_bad_ctrl_p(path))):
        return None
    else:
        ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f -- \"$1\" 2>/dev/null", "_", path], "")
        out = xar_strip_one_nl(nth(1, ex))
        if (al_num_eq(nth(0, ex), 0) and al_truthy(xar_abs_path_p(out))):
            return out
        else:
            return None

# Return the canonical absolute path of the running executable via /proc/$PPID/exe, falling back to argv0.
# !caps: !exec
def xar_real_self_exe(argv0):
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "")
    out = xar_strip_one_nl(nth(1, ex))
    if (al_num_eq(nth(0, ex), 0) and (al_len(out) > 1) and al_truthy(xar_abs_path_p(out))):
        return out
    elif al_truthy(xar_abs_path_p(argv0)):
        return argv0
    else:
        return ""

# Return the canonical directory containing the running executable, or "" when unknown.
# !caps: !exec
def xar_real_self_dir(argv0):
    exe = xar_real_self_exe(argv0)
    if al_truthy(xar_abs_path_p(exe)):
        return xar_dirname(exe)
    else:
        return ""

# Resolve a binary name on PATH, accepting only absolute executable hits to prevent CWD hijacking.
# !caps: (!fs-ro !exec)
def xar_which(name):
    ex = sys_exec(["/bin/sh", "-c", "p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) [ -x \"$p\" ] && printf %s \"$p\" ;; esac", "_", name], "")
    rc = nth(0, ex)
    out = xar_strip_one_nl(nth(1, ex))
    if (al_num_eq(rc, 0) and al_truthy(xar_abs_path_p(out)) and al_truthy(xar_regular_file_p(out)) and al_truthy(xar_executable_p(out))):
        return out
    else:
        return None

# Join candidate binary names onto an absolute directory path for sibling probing.
def xar_join_abs_all(dir, names, acc):
    if (names is None):
        return reverse(acc)
    else:
        p = (xar_path_join(dir, head(names)) if al_truthy(xar_abs_path_p(dir)) else "")
        return xar_join_abs_all(dir, tail(names), cons(p, acc))

# Return the first regular, executable path from a candidate list, canonicalizing relative hits.
# !caps: (!fs-ro !exec)
def xar_probe_exec(paths):
    if (paths is None):
        return None
    else:
        p = head(paths)
        if ((not (p is None)) and (al_len(p) > 0) and al_truthy(xar_regular_file_p(p)) and al_truthy(xar_executable_p(p)) and al_truthy(xar_exec_ok_p(p))):
            rp = xar_realpath(p)
            if (not (rp is None)):
                return rp
            else:
                return p
        else:
            return xar_probe_exec(tail(paths))

# Search candidate binary names on trusted PATH and return the first hit.
# !caps: (!fs-ro !exec)
def xar_which_first(names):
    if (names is None):
        return None
    else:
        hit = xar_which(head(names))
        if (not (hit is None)):
            return hit
        else:
            return xar_which_first(tail(names))

# Resolve an explicit or auto-discovered helper binary (sibling of self, build/ fallback, or trusted PATH).
# !caps: (!fs-ro !exec)
def xar_resolve_tool(explicit, self_dir, names, rel_fallbacks, label, flag):
    if (not (explicit is None)):
        if (al_num_eq(al_len(explicit), 0) or al_truthy(xar_has_bad_ctrl_p(explicit))):
            return cons(None, (label + " binary path is invalid"))
        else:
            ep = xar_explicit_path(explicit)
            if (not al_truthy(xar_regular_file_p(ep))):
                return cons(None, (label + " binary not found: " + explicit))
            elif (not (al_truthy(xar_executable_p(ep)) and al_truthy(xar_exec_ok_p(ep)))):
                return cons(None, (label + " binary is not executable: " + explicit))
            else:
                return cons(True, ep)
    else:
        sib = xar_probe_exec(xar_join_abs_all(self_dir, names, None))
        if (not (sib is None)):
            return cons(True, sib)
        else:
            rel = xar_probe_exec(rel_fallbacks)
            if (not (rel is None)):
                return cons(True, rel)
            else:
                wh = xar_which_first(names)
                if (not (wh is None)):
                    return cons(True, wh)
                else:
                    return cons(None, ("no native " + head(names) + " found (pass " + flag + " <path> or run 'make all')"))

# Detect the Alien repository root from the runner's build/ parent, CLI's build/ parent, or CWD with Alien markers.
# !caps: (!fs-ro !exec)
def xar_detect_repo_root(self_dir, cli_path):
    self_parent = (xar_dirname(self_dir) if (al_truthy(xar_abs_path_p(self_dir)) and al_equal(xar_basename(self_dir), "build")) else None)
    cli_dir = (xar_dirname(cli_path) if al_truthy(xar_abs_path_p(cli_path)) else "")
    cli_parent = (xar_dirname(cli_dir) if (al_truthy(xar_abs_path_p(cli_dir)) and al_equal(xar_basename(cli_dir), "build")) else None)
    if ((not (self_parent is None)) and al_truthy(xar_dir_p(self_parent))):
        return self_parent
    elif ((not (cli_parent is None)) and al_truthy(xar_dir_p(cli_parent))):
        return cli_parent
    else:
        cwd = xar_realpath(".")
        if ((not (cwd is None)) and (al_truthy(xar_regular_file_p(xar_path_join(cwd, "src/xa_compiler_all.aln"))) or al_truthy(xar_regular_file_p(xar_path_join(cwd, "lib/macros.aln"))))):
            return cwd
        else:
            return None

# Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
# !caps: (!fs-ro !exec)
def xar_resolve_lib_dir(explicit, repo_root):
    if (not (explicit is None)):
        if (al_num_eq(al_len(explicit), 0) or al_truthy(xar_has_bad_ctrl_p(explicit))):
            return cons(None, ("--lib-dir is invalid: " + explicit))
        else:
            shit = xar_path_symlink_hit(explicit)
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
        if (al_truthy(xar_dir_p(cand)) and (xar_path_symlink_hit(cand) is None)):
            return cons(True, cand)
        else:
            return cons(True, None)

# Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
# !caps: !exec
def xar_mktemp_dir(pfx):
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", pfx], "")
    rc = nth(0, ex)
    out = nth(1, ex)
    if (al_num_eq(rc, 0) and (al_len(out) > 0)):
        return cons(True, out)
    else:
        return cons(None, "failed to create private temporary directory")

# Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
# !caps: !exec
def xar_mktemp_dir_in(parent, pfx):
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", parent, pfx], "")
    rc = nth(0, ex)
    out = nth(1, ex)
    if (al_num_eq(rc, 0) and (al_len(out) > 0)):
        return cons(True, out)
    else:
        return cons(None, "failed to create staging directory in cache")

# Recursively delete a temporary directory created by alien-run.
# !caps: !exec
def xar_rm_temp_dir(dir):
    if ((not (dir is None)) and (al_len(dir) > 0)):
        _ = sys_exec(["rm", "-rf", "--", dir], "")
        return None
    else:
        return None

# Compute stable stat fingerprints (dev:ino:size:mtime:ctime) for compiler and CLI binaries.
# !caps: !exec
def xar_stat_fingerprint(compiler, cli):
    sh_cmd = ("PATH=/usr/bin:/bin; " + "a=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$1\" 2>/dev/null) || exit 1; " + "b=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$2\" 2>/dev/null) || exit 1; " + "printf '%s\\n%s' \"$a\" \"$b\"")
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", compiler, cli], "")
    rc = nth(0, ex)
    out = nth(1, ex)
    if (al_num_eq(rc, 0) and (al_len(out) > 0)):
        return cons(True, out)
    else:
        return cons(None, "failed to stat compiler/CLI binaries for cache fingerprint")

# Parse Alien source via builtin parse-lisp under xa-try, normalizing errors to (nil . msg).
# !caps: !try
def xar_parse_lisp(src):
    r = xa_try((lambda : parse_lisp(src)))
    if al_eq(al_at(r, 0), sym("ok")):
        return cons(True, al_at(r, 1))
    else:
        return cons(None, xar_lc_first(al_at(r, 1)))

# Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
def xar_ascii_tolower(c):
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# Test whether the 6 bytes at index i spell 'import' case-insensitively.
def xar_import_at_p(s, i, n):
    return (al_bool((al_wrap((i + 6)) <= n)) and (al_bool(al_num_eq(xar_ascii_tolower(al_at(s, i)), 105)) and (al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 1)))), 109)) and (al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 2)))), 112)) and (al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 3)))), 111)) and (al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 4)))), 114)) and al_bool(al_num_eq(xar_ascii_tolower(al_at(s, al_wrap((i + 5)))), 116))))))))

# Conservative prescan for any potential import form or '|'/'\' escape that requires full parsing.
def xar_may_have_import_loop(s, i, n):
    if (i >= n):
        return None
    elif al_truthy(xar_import_at_p(s, i, n)):
        return True
    elif al_num_eq(al_at(s, i), 124):
        return True
    elif al_num_eq(al_at(s, i), 92):
        return True
    else:
        return xar_may_have_import_loop(s, al_wrap((i + 1)), n)

# Return true if source text could contain an (import ...) form and needs AST import scanning.
def xar_may_have_import_p(s):
    if (s is None):
        return None
    else:
        return xar_may_have_import_loop(s, 0, al_len(s))

# Check whether a byte is a valid leading character of a module segment (letter or underscore).
def xar_mod_seg_start_p(c):
    return ((al_bool((c >= 65)) and al_bool((c <= 90))) or ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95))))

# Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
def xar_mod_seg_char_p(c):
    return al_or(xar_mod_seg_start_p(c), lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45))))

# Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
def xar_valid_mod_name_loop(s, i, n, seg_len, seg_cnt):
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
def xar_valid_mod_name_p(name):
    if ((name is None) or (not stringp(name))):
        return None
    else:
        n = al_len(name)
        if (al_num_eq(n, 0) or (n > 64)):
            return None
        else:
            return xar_valid_mod_name_loop(name, 0, n, 0, 1)

# Tail-recursively split a validated dotted module name on '.' into relative path segments.
def xar_split_mod_segs_loop(s, i, n, start, acc):
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), 46):
        return xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(al_sub(s, start, i), acc))
    else:
        return xar_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Split a module name like 'exp.sh' into relative directory and filename segments.
def xar_split_mod_segs(name):
    return xar_split_mod_segs_loop(name, 0, al_len(name), 0, None)

# Convert module path segments into shell arguments, appending '.aln' to the leaf filename.
def xar_mod_probe_args_loop(segs, acc):
    if (segs is None):
        return reverse(acc)
    elif (tail(segs) is None):
        return reverse(cons((head(segs) + ".aln"), acc))
    else:
        return xar_mod_probe_args_loop(tail(segs), cons(head(segs), acc))

# Safely probe a module under entry-dir first and optional lib-dir second in one symlink-safe shell check.
# !caps: !exec
def xar_probe_mod_roots(entry_dir, lib_dir, segs):
    if al_truthy(xar_has_bad_ctrl_p(entry_dir)):
        return cons(sym("sec"), ("Security error: invalid search root: " + entry_dir))
    elif ((not (lib_dir is None)) and al_truthy(xar_has_bad_ctrl_p(lib_dir))):
        return cons(sym("sec"), ("Security error: invalid search root: " + lib_dir))
    else:
        sh_cmd = ("PATH=/usr/bin:/bin; r1=\"$1\"; r2=\"$2\"; shift 2; " + "probe_one() { " + "r=\"$1\"; shift; " + "while [ \"${#r}\" -gt 1 ]; do case \"$r\" in */) r=\"${r%/}\";; *) break;; esac; done; " + "[ -n \"$r\" ] || return 1; " + "p=\"$r\"; case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "done; " + "cur=\"$r\"; if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; " + "while [ \"$#\" -gt 1 ]; do " + "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; " + "shift; done; " + "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "if [ ! -e \"$cur\" ]; then return 1; fi; " + "if [ ! -f \"$cur\" ]; then printf '%s' \"$cur\"; return 3; fi; " + "printf '%s' \"$cur\"; return 0; }; " + "probe_one \"$r1\" \"$@\"; rc=$?; " + "if [ \"$rc\" -ne 1 ]; then exit \"$rc\"; fi; " + "if [ -n \"$r2\" ]; then probe_one \"$r2\" \"$@\"; exit $?; fi; " + "exit 1")
        args = xar_mod_probe_args_loop(segs, None)
        cmd = append(["/bin/sh", "-c", sh_cmd, "_", entry_dir, ("" if (lib_dir is None) else lib_dir)], args)
        ex = sys_exec(cmd, "")
        rc = nth(0, ex)
        out = nth(1, ex)
        if al_num_eq(rc, 0):
            return cons(sym("ok"), out)
        elif al_num_eq(rc, 2):
            return cons(sym("sec"), ("Security error: refusing symlinked module path: " + out))
        elif al_num_eq(rc, 3):
            return cons(sym("sec"), ("Security error: module path is not a regular file: " + out))
        else:
            return cons(sym("missing"), None)

# Locate an imported module file by probing the script's directory first and --lib-dir second.
# !caps: !exec
def xar_find_mod_file(mod_name, entry_dir, lib_dir):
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
            return cons(sym("err"), ("Module error: module '" + mod_name + "' not found in " + entry_dir + " or " + lib_dir))
        else:
            return cons(sym("err"), ("Module error: module '" + mod_name + "' not found in " + entry_dir))

# Format a non-symbol (import ...) argument for error diagnostics.
def xar_format_bad_mod_arg(arg):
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
def xar_check_import_form(form, cur_mod, seen_imps, imps_rev):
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
def xar_scan_mod_children(forms, cur_mod, seen_imps, imps_rev):
    if (not pairp(forms)):
        return cons(True, cons(seen_imps, imps_rev))
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            return xar_let_ok((ir(xar_check_import_form(f, cur_mod, seen_imps, imps_rev)))(), xar_scan_mod_children(tail(forms), cur_mod, head(ir), tail(ir)))
        else:
            return xar_scan_mod_children(tail(forms), cur_mod, seen_imps, imps_rev)

# Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
def xar_scan_ast_mods_loop(forms, inlines, seen_imps, imps_rev):
    if (not pairp(forms)):
        return cons(True, [inlines, reverse(imps_rev)])
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("module"))):
            mname = (str(head(tail(f))) if (pairp(tail(f)) and symbolp(head(tail(f)))) else None)
            in2 = (map_put(inlines, mname, True) if (not (mname is None)) else inlines)
            return xar_let_ok((cr((xar_scan_mod_children(tail(tail(f)), mname, seen_imps, imps_rev) if pairp(tail(f)) else cons(True, cons(seen_imps, imps_rev)))))(), xar_scan_ast_mods_loop(tail(forms), in2, head(cr), tail(cr)))
        elif (pairp(f) and al_eq(head(f), sym("import"))):
            return xar_let_ok((ir(xar_check_import_form(f, None, seen_imps, imps_rev)))(), xar_scan_ast_mods_loop(tail(forms), inlines, head(ir), tail(ir)))
        else:
            return xar_scan_ast_mods_loop(tail(forms), inlines, seen_imps, imps_rev)

# Extract inline module names and ordered external import names from parsed top-level AST forms.
def xar_scan_ast_mods_imports(forms):
    return xar_scan_ast_mods_loop(forms, {}, {}, None)

# Filter out inline-defined modules from an import list so only external file dependencies remain.
def xar_filter_ext_imports_loop(imps, inlines, acc):
    if (imps is None):
        return reverse(acc)
    else:
        m = head(imps)
        if (m in inlines):
            return xar_filter_ext_imports_loop(tail(imps), inlines, acc)
        else:
            return xar_filter_ext_imports_loop(tail(imps), inlines, cons(m, acc))

# Format a circular import chain from the active DFS stack for diagnostics.
def xar_format_cycle_loop(active, target, acc):
    if (active is None):
        return string_join(cons(target, acc), " -> ")
    else:
        m = head(active)
        if al_equal(m, target):
            return string_join(cons(m, acc), " -> ")
        else:
            return xar_format_cycle_loop(tail(active), target, cons(m, acc))

# Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
def xar_push_visit_frames(imps, depth, stack):
    if (imps is None):
        return stack
    else:
        return xar_push_visit_frames(tail(imps), depth, cons([sym("visit"), head(imps), depth], stack))

# Parse an Alien source file and extract its inline module names and import list.
# !caps: !try
def xar_scan_file_imports(path, txt):
    return xar_let_ok_with(e(cons(None, ("parse error in " + path + ": " + e))), forms(xar_parse_lisp(txt))(), xar_scan_ast_mods_imports(forms))

# Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
# !caps: (!fs-ro !try)
def xar_try_read_file(path):
    r = xa_try((lambda : read_file(path)))
    if al_eq(al_at(r, 0), sym("ok")):
        return cons(True, al_at(r, 1))
    else:
        return cons(None, ("cannot read " + path + ": " + (al_at(r, 1) if stringp(al_at(r, 1)) else format_sexp(al_at(r, 1)))))

# Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
# !caps: (!fs-ro !exec !try)
def xar_resolve_dfs_loop(stack, visiting, active, visited, cnt, ordered_rev, entry_dir, lib_dir):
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
                return cons(None, ("Module error: circular import detected: " + xar_format_cycle_loop(active, mname, [mname])))
            elif (depth > 64):
                return cons(None, "Module error: import recursion depth exceeds limit (64)")
            elif (cnt >= 256):
                return cons(None, "Module error: resolved module count exceeds limit (256)")
            else:
                return xar_let_err_with(e(cons(None, e)), (mpath(xar_find_mod_file(mname, entry_dir, lib_dir)))(), xar_let_ok(mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))), (lambda inlines, imps: (cons(None, ("Module error: file " + mpath + " must declare (module " + mname + " ...)")) if (not (mname in inlines)) else (cons(None, ("Module error: circular import detected: " + mname + " -> " + mname)) if al_truthy(xar_str_list_contains_p(imps, mname)) else (lambda ext_imps: (lambda st1: (lambda st2: xar_resolve_dfs_loop(st2, map_put(visiting, mname, True), cons(mname, active), visited, al_wrap((cnt + 1)), ordered_rev, entry_dir, lib_dir))(xar_push_visit_frames(reverse(ext_imps), al_wrap((depth + 1)), st1)))(cons([sym("finish"), mname, mpath, mtxt], rem)))(xar_filter_ext_imports_loop(imps, inlines, None)))))(al_at(info, 0), al_at(info, 1))))

# Read the script source and resolve all transitive imported modules into (t . #(src mods)).
# !caps: (!fs-ro !exec !try)
def xar_collect_script_deps(script_path, lib_dir):
    return xar_let_ok(src(xar_try_read_file(script_path))(), (cons(True, [src, None]) if (not al_truthy(xar_may_have_import_p(src))) else xar_let_ok((info(xar_scan_file_imports(script_path, src)))(), (lambda inlines: (lambda imps: (lambda ext_imps: (cons(True, [src, None]) if (ext_imps is None) else (lambda entry_dir: (lambda init_st: xar_let_ok((mods(xar_resolve_dfs_loop(init_st, {}, None, {}, 0, None, entry_dir, lib_dir)))(), cons(True, [src, mods])))(xar_push_visit_frames(reverse(ext_imps), 1, None)))(xar_dirname(script_path))))(xar_filter_ext_imports_loop(imps, inlines, None)))(al_at(info, 1)))(al_at(info, 0)))))

# Append length-framed module name and source byte entries onto the SHA-256 preimage list.
def xar_key_append_mods(mods, acc):
    if (mods is None):
        return reverse(acc)
    else:
        m = head(mods)
        mname = al_at(m, 0)
        mtxt = al_at(m, 2)
        entry = bytes_concat(["mod:", str(al_len(mname)), ":", mname, ":", str(al_len(mtxt)), ":", mtxt, "\n"])
        return xar_key_append_mods(tail(mods), cons(entry, acc))

# Compute the single SHA-256 hex cache key covering version tag, optimization tier, tool fingerprint, script, and transitive modules.
def xar_compute_cache_key(o2, tool_fp, src, mods):
    tier = ("O2" if al_truthy(o2) else "O1")
    hdr = ["alien-run-v1\n", "tier:", str(al_len(tier)), ":", tier, "\n", "tools:", str(al_len(tool_fp)), ":", tool_fp, "\n", "script:", str(al_len(src)), ":", src, "\n"]
    parts = append(hdr, xar_key_append_mods(mods, None))
    return xar_sha256_hex(bytes_concat(parts))

# Validate or create a mode-0700 user-owned non-symlink cache directory and return its canonical path.
# !caps: !exec
def xar_ensure_cache_dir(dir):
    if ((dir is None) or al_num_eq(al_len(dir), 0) or al_truthy(xar_has_bad_ctrl_p(dir))):
        return cons(None, "invalid cache directory path")
    else:
        sh_cmd = ("PATH=/usr/bin:/bin; d=\"$1\"; " + "p=\"$d\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; " + "done; " + "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " + "if [ -e \"$d\" ]; then " + "[ -d \"$d\" ] || exit 3; " + "me=$(id -u) || exit 1; " + "ow=$(stat -c '%u' -- \"$d\" 2>/dev/null) || exit 1; " + "[ \"$ow\" = \"$me\" ] || exit 4; " + "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " + "else " + "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " + "fi; " + "me=$(id -u) || exit 1; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "[ \"$(stat -c '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " + "readlink -f -- \"$d\"")
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", dir], "")
        rc = nth(0, ex)
        out = xar_strip_one_nl(nth(1, ex))
        if (al_num_eq(rc, 0) and al_truthy(xar_abs_path_p(out))):
            return cons(True, out)
        elif al_num_eq(rc, 2):
            return cons(None, ("Security error: refusing symlinked cache directory: " + (out if (al_len(out) > 0) else dir)))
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

# Read $ALIEN_SCRIPT_CACHE from the process environment, returning "" when unset.
# !caps: !exec
def xar_get_env_cache():
    ex = sys_exec(["/bin/sh", "-c", "printf %s \"${ALIEN_SCRIPT_CACHE:-}\""], "")
    if al_num_eq(nth(0, ex), 0):
        return nth(1, ex)
    else:
        return ""

# Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid>.
# !caps: !exec
def xar_default_tmp_cache():
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\""], "")
    out = nth(1, ex)
    if (al_num_eq(nth(0, ex), 0) and (al_len(out) > 0)):
        return cons(True, out)
    else:
        return cons(None, "failed to determine default temporary cache directory")

# Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
# !caps: !exec
def xar_resolve_cache_dir(explicit, repo_root):
    if (not (explicit is None)):
        return xar_ensure_cache_dir(explicit)
    else:
        env_c = xar_get_env_cache()
        if (al_len(env_c) > 0):
            return xar_ensure_cache_dir(env_c)
        elif (not (repo_root is None)):
            repo_c = xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts")
            r = xar_ensure_cache_dir(repo_c)
            if al_truthy(head(r)):
                return r
            elif al_truthy(xar_str_contains_p(tail(r), "Security error")):
                return r
            else:
                return xar_let_ok(tmp_c(xar_default_tmp_cache())(), xar_ensure_cache_dir(tmp_c))
        else:
            return xar_let_ok(tmp_c(xar_default_tmp_cache())(), xar_ensure_cache_dir(tmp_c))

# Verify an existing cached binary and its .sha256 sidecar (ownership, non-symlink, executable, exact SHA-256 match).
# !caps: (!fs-ro !exec !try)
def xar_cache_check(cache_dir, key):
    entry = xar_path_join(cache_dir, ("script-" + key))
    sidecar = (entry + ".sha256")
    sh_cmd = ("PATH=/usr/bin:/bin; me=$(id -u) || exit 1; " + "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(stat -c '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " + "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(stat -c '%u' -- \"$2\" 2>/dev/null)\" = \"$me\" ] || exit 1; " + "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(stat -c '%u' -- \"$3\" 2>/dev/null)\" = \"$me\" ] || exit 1; exit 0")
    ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", cache_dir, entry, sidecar], "")
    if (not al_num_eq(nth(0, ex), 0)):
        return None
    else:
        sr = xar_try_read_file(sidecar)
        if (head(sr) is None):
            return None
        else:
            want = xar_trim(tail(sr))
            if (not al_truthy(xar_hex64_p(want))):
                return None
            else:
                br = xar_try_read_file(entry)
                if (head(br) is None):
                    return None
                elif al_equal(want, xar_sha256_hex(tail(br))):
                    return cons(True, entry)
                else:
                    return None

# Build the argv list for invoking the alien CLI to compile a script to an ELF binary.
def xar_build_alien_cmd(cli, compiler, lib_dir, o2, script_path, out_bin):
    p0 = [cli, "--compiler", compiler]
    p1 = (append(p0, ["--lib-dir", lib_dir]) if (not (lib_dir is None)) else p0)
    p2 = (append(p1, ["-O2"]) if al_truthy(o2) else p1)
    safe_script = (("./" + script_path) if (al_truthy(xar_starts_with_dash_p(script_path)) and (xar_last_slash(script_path, al_wrap((al_len(script_path) - 1))) < 0)) else script_path)
    return append(p2, ["--file", safe_script, "--bin", out_bin])

# Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
# !caps: !exec
def xar_compile_to_bin(cli, compiler, lib_dir, o2, script_path, out_bin):
    cmd = xar_build_alien_cmd(cli, compiler, lib_dir, o2, script_path, out_bin)
    ex = sys_exec(cmd, "")
    rc = nth(0, ex)
    out = nth(1, ex)
    err = nth(2, ex)
    if al_num_eq(rc, 0):
        return [sym("ok"), None]
    else:
        return [sym("err"), xar_norm_rc(rc), out, err]

# Compile script into a private staging directory inside cache-dir and atomically publish sidecar before binary.
# !caps: (!fs !exec !try)
def xar_cache_compile_store(cache_dir, key, cli, compiler, lib_dir, o2, script_path):
    return xar_let_ok_with(e([sym("sys-err"), e]), (stage_dir(xar_mktemp_dir_in(cache_dir, ".tmp.stage")))(), (lambda staged_bin: (lambda staged_sha: (lambda entry: (lambda sidecar: (lambda cres: ((xar_rm_temp_dir(stage_dir), cres)[-1] if (not al_eq(al_at(cres, 0), sym("ok"))) else ((xar_rm_temp_dir(stage_dir), [sym("sys-err"), "compiler succeeded but produced no binary"])[-1] if (not al_truthy(xar_regular_file_p(staged_bin))) else (lambda chm: ((xar_rm_temp_dir(stage_dir), [sym("sys-err"), "failed to chmod 755 staged script binary"])[-1] if (not al_num_eq(nth(0, chm), 0)) else (lambda br: ((xar_rm_temp_dir(stage_dir), [sym("sys-err"), tail(br)])[-1] if (head(br) is None) else (lambda bsha: (lambda wr: ((xar_rm_temp_dir(stage_dir), [sym("sys-err"), "failed to write cache sha256 sidecar"])[-1] if (not al_eq(al_at(wr, 0), sym("ok"))) else ((xar_rm_temp_dir(stage_dir), [sym("sys-err"), "failed to publish cache sha256 sidecar"])[-1] if (not al_truthy(sys_rename(staged_sha, sidecar))) else ((xar_rm_temp_dir(stage_dir), [sym("sys-err"), "failed to publish cached script binary"])[-1] if (not al_truthy(sys_rename(staged_bin, entry))) else (xar_rm_temp_dir(stage_dir), [sym("ok"), entry])[-1]))))(xa_try((lambda : bytes_write_file((bsha + "\n"), staged_sha, 384)))))(xar_sha256_hex(tail(br)))))(xar_try_read_file(staged_bin))))(sys_exec(["chmod", "00755", "--", staged_bin], "")))))(xar_compile_to_bin(cli, compiler, lib_dir, o2, script_path, staged_bin)))((entry + ".sha256")))(xar_path_join(cache_dir, ("script-" + key))))(xar_path_join(stage_dir, "script.sha256")))(xar_path_join(stage_dir, "script")))

# Execute a compiled script binary with verbatim forwarded arguments and relay stdout/stderr and exit code.
# !caps: (!io !fs-ro !exec)
def xar_run_compiled(bin_path, script_args):
    ex = sys_exec(cons(bin_path, script_args), "")
    rc = nth(0, ex)
    out = nth(1, ex)
    err = nth(2, ex)
    xar_forward_io(out, err)
    return xar_norm_rc(rc)

# Emit compiler diagnostics on failed script compilation and return its normalized exit code.
# !caps: (!io !fs-ro)
def xar_report_compile_fail(cres):
    rc = al_at(cres, 1)
    out = al_at(cres, 2)
    err = al_at(cres, 3)
    xar_forward_io(out, err)
    if al_num_eq(rc, 0):
        return 1
    else:
        return rc

# Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
# !caps: (!io !fs !exec !try)
def xar_run_no_cache(opts, cli, compiler, lib_dir):
    script_path = opts.get("script")
    script_args = opts.get("script-args")
    o2 = opts.get("o2")
    return xar_let_ok_with(e(xar_err(e, 1)), tmp_dir(xar_mktemp_dir("alien-run"))(), (lambda tmp_bin: (lambda cres: ((xar_rm_temp_dir(tmp_dir), xar_report_compile_fail(cres))[-1] if (not al_eq(al_at(cres, 0), sym("ok"))) else (lambda rc: (xar_rm_temp_dir(tmp_dir), rc)[-1])(xar_run_compiled(tmp_bin, script_args))))(xar_compile_to_bin(cli, compiler, lib_dir, o2, script_path, tmp_bin)))(xar_path_join(tmp_dir, "script")))

# Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
# !caps: (!io !fs !exec !try)
def xar_run_cached(opts, cli, compiler, lib_dir, repo_root):
    script_path = opts.get("script")
    script_args = opts.get("script-args")
    o2 = opts.get("o2")
    build_only = opts.get("build-only")
    return xar_let_ok_with(e(xar_err(e, 1)), (cache_dir(xar_resolve_cache_dir(opts.get("cache-dir"), repo_root)))(deps(xar_collect_script_deps(script_path, lib_dir)), tool_fp(xar_stat_fingerprint(compiler, cli))), (lambda src: (lambda mods: (lambda key: (lambda hit: ((lambda bin_path: ((print(bin_path), 0)[-1] if al_truthy(build_only) else xar_run_compiled(bin_path, script_args)))(tail(hit)) if (not (hit is None)) else (lambda sres: ((lambda bin_path: ((print(bin_path), 0)[-1] if al_truthy(build_only) else xar_run_compiled(bin_path, script_args)))(al_at(sres, 1)) if al_eq(al_at(sres, 0), sym("ok")) else (xar_report_compile_fail(sres) if al_eq(al_at(sres, 0), sym("err")) else xar_err(al_at(sres, 1), 1))))(xar_cache_compile_store(cache_dir, key, cli, compiler, lib_dir, o2, script_path))))(xar_cache_check(cache_dir, key)))(xar_compute_cache_key(o2, tool_fp, src, mods)))(al_at(deps, 1)))(al_at(deps, 0)))

# Print alien-run usage and option reference to stdout.
# !caps: !io
def xar_print_help():
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]")
    print("Options:")
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)")
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)")
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)")
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)")
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)")
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (cleaned up after run)")
    print("  -O2, --o2             Compile script with -O2 optimization")
    print("  --self-test           Run built-in self-test suite")
    print("  -h, --help            Print usage and exit 0")
    return 0

# Initialize the default CLI option map.
def xar_default_opts():
    return map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, "lib-dir", None), "compiler", None), "cli", None), "cache-dir", None), "build-only", None), "no-cache", None), "o2", None), "self-test", None), "help", None), "gc-size", None), "script", None)

# Consume a required string value for flag and continue parsing alien-run options.
def xar_take_opt(flag, rest, opts, key):
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
def xar_parse_args_loop(args, opts):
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
        elif (al_equal(a, "-O2") or al_equal(a, "--o2") or al_equal(a, "--O2")):
            return xar_parse_args_loop(rest, map_put(opts, "o2", True))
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

# Record one self-test check result, printing [PASS] or [FAIL] and incrementing pass/fail counters.
# !caps: !io
def xar_st_record(ok, name, detail, st):
    passed = al_at(st, 0)
    failed = al_at(st, 1)
    if al_truthy(ok):
        print(("[PASS] " + name + ((" (" + detail + ")") if (al_len(detail) > 0) else "")))
        return [al_wrap((passed + 1)), failed]
    else:
        print(("[FAIL] " + name + ((": " + detail) if (al_len(detail) > 0) else "")))
        return [passed, al_wrap((failed + 1))]

# Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
# !caps: !exec
def xar_st_inode_stamp(path):
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path], "")
    out = xar_trim(nth(1, ex))
    if al_num_eq(nth(0, ex), 0):
        return out
    else:
        return ""

# Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
# !caps: !fs-ro
def xar_st_dir_entry_count(dir):
    xs = sys_readdir(dir)
    return xar_st_count_real_entries(xs, 0)

# Tail-recursively count directory entries excluding "." and "..".
def xar_st_count_real_entries(xs, acc):
    if (xs is None):
        return acc
    else:
        e = head(xs)
        if (al_equal(e, ".") or al_equal(e, "..")):
            return xar_st_count_real_entries(tail(xs), acc)
        else:
            return xar_st_count_real_entries(tail(xs), al_wrap((acc + 1)))

# Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
def xar_st_base_cmd(self_exe, cli, compiler, gc_size):
    if (not (gc_size is None)):
        return [self_exe, "--gc-size", gc_size, "--cli", cli, "--compiler", compiler]
    else:
        return [self_exe, "--cli", cli, "--compiler", compiler]

# Run a child alien-run invocation and return #(rc out err elapsed-ns).
# !caps: (!io !exec)
def xar_st_exec(cmd):
    t0 = sys_time_ns()
    ex = sys_exec(cmd, "")
    t1 = sys_time_ns()
    return [xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]

# Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
# !caps: (!io !exec)
def xar_st_exec_tmpdir(tmpdir, cmd):
    sh_cmd = append(["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir], cmd)
    t0 = sys_time_ns()
    ex = sys_exec(sh_cmd, "")
    t1 = sys_time_ns()
    return [xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]

# Execute the 9-check built-in self-test suite in an isolated temporary workspace.
# !caps: (!io !fs !exec !try)
def xar_run_self_test(opts, self_exe, self_dir):
    return xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(opts.get("cli"), self_dir, ["alien"], ["build/alien"], "alien CLI", "--cli")))(compiler(xar_resolve_tool(opts.get("compiler"), self_dir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler")), work(xar_mktemp_dir("alien-run-selftest"))), (lambda gc_size: (lambda base: (lambda lib_dir: (lambda sub_dir: (lambda cache_dir: (lambda tmp_root: (lambda real_sym_tgt: (lambda sym_cache: (lambda mod_leaf: (lambda mod_wrap: (lambda app_script: (lambda args_script: (lambda exit_script: (sys_mkdir(lib_dir), sys_mkdir(sub_dir), sys_mkdir(tmp_root), sys_mkdir(real_sym_tgt), sys_exec(["ln", "-s", real_sym_tgt, sym_cache], ""), write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n"), write_file(mod_wrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"), write_file(app_script, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"), write_file(args_script, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n"), write_file(exit_script, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"), (lambda cmd_app: (lambda r1: (lambda b1: (lambda bin1: (lambda stamp1: (lambda ok1: (lambda st1: (lambda r2: (lambda stamp2: (lambda ok2: (lambda st2: (write_file(app_script, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"), (lambda r3: (lambda b3: (lambda bin3: (lambda ok3: (lambda st3: (write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n"), (lambda r4: (lambda b4: (lambda bin4: (lambda ok4: (lambda st4: (lambda r5a: (lambda r5b: (lambda ok5: (lambda st5: (lambda e0: (lambda e1: (lambda e2: (lambda e42: (lambda ok6: (lambda st6: (lambda b7: (lambda bin7: (lambda d7: (lambda bad7: (lambda ok7: (lambda st7: (lambda r8a: (lambda left8a: (lambda r8b: (lambda left8b: (lambda ok8: (lambda st8: (lambda r9a: (lambda r9b: (lambda r9c: (lambda sgid_parent: (lambda _sg1: (lambda _sg2: (lambda r9d: (lambda tgt_cnt: (lambda ok9: (lambda st9: (xar_rm_temp_dir(work), print(("alien-run self-test: " + str(al_at(st9, 0)) + " passed, " + str(al_at(st9, 1)) + " failed")), (0 if al_num_eq(al_at(st9, 1), 0) else 1))[-1])(xar_st_record(ok9, "9. cache security guards (symlink/trailing-space/symlink-cwd/setgid)", ("rc=" + str(al_at(r9a, 0)) + "/" + str(al_at(r9c, 0)) + ", target-entries=" + str(tgt_cnt)), st8)))((((((((al_bool(al_num_eq(al_at(r9d, 0), 0)) and al_equal(al_at(r9d, 1), "(\"sgid-ok\")\n")) if al_truthy(xar_str_contains_p(al_at(r9c, 2), "symlink")) else None) if (not al_num_eq(al_at(r9c, 0), 0)) else None) if al_num_eq(tgt_cnt, 0) else None) if al_num_eq(al_at(r9b, 0), 0) else None) if al_truthy(xar_str_contains_p(al_at(r9a, 2), "symlink")) else None) if (not al_num_eq(al_at(r9a, 0), 0)) else None)))(xar_st_dir_entry_count(real_sym_tgt)))(xar_st_exec(append(base, ["--cache-dir", xar_path_join(sgid_parent, "subcache"), args_script, "sgid-ok"]))))(sys_exec(["chmod", "2755", "--", sgid_parent], "")))(sys_mkdir(sgid_parent)))(xar_path_join(work, "sgid_parent")))(xar_st_exec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", sym_cache], base, ["--cache-dir", "relcache", args_script]))))(xar_st_exec(append(base, ["--cache-dir", (sym_cache + " "), args_script]))))(xar_st_exec(append(base, ["--cache-dir", sym_cache, args_script]))))(xar_st_record(ok8, "8. --no-cache temp directory cleanup", ("leftover=" + str(left8a) + "," + str(left8b)), st7)))((al_bool(al_num_eq(al_at(r8a, 0), 0)) and (al_equal(al_at(r8a, 1), "(\"nocache\")\n") and (al_bool(al_num_eq(left8a, 0)) and (al_bool(al_num_eq(al_at(r8b, 0), 42)) and al_bool(al_num_eq(left8b, 0))))))))(xar_st_dir_entry_count(tmp_root)))(xar_st_exec_tmpdir(tmp_root, append(base, ["--no-cache", exit_script, "42"]))))(xar_st_dir_entry_count(tmp_root)))(xar_st_exec_tmpdir(tmp_root, append(base, ["--no-cache", args_script, "nocache"]))))(xar_st_record(ok7, "7. --build-only direct exec + --no-cache conflict (rc=2)", ("verified" if al_truthy(ok7) else ("rc=" + str(al_at(b7, 0)) + "/" + str(al_at(d7, 0)) + "/" + str(al_at(bad7, 0)))), st6)))((al_bool(al_num_eq(al_at(b7, 0), 0)) and (al_bool(al_num_eq(al_at(d7, 0), 0)) and (al_equal(al_at(d7, 1), "(\"direct\" \"--ok\")\n") and al_bool(al_num_eq(al_at(bad7, 0), 2)))))))(xar_st_exec(append(base, ["--build-only", "--no-cache", args_script]))))((xar_st_exec([bin7, "direct", "--ok"]) if (al_num_eq(al_at(b7, 0), 0) and al_truthy(xar_abs_path_p(bin7)) and al_truthy(xar_executable_p(bin7))) else [1, "", ""])))(xar_strip_one_nl(al_at(b7, 1))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--build-only", args_script]))))(xar_st_record(ok6, "6. exact exit code propagation (0, 1, 2, 42)", (str(al_at(e0, 0)) + "," + str(al_at(e1, 0)) + "," + str(al_at(e2, 0)) + "," + str(al_at(e42, 0))), st5)))((al_bool(al_num_eq(al_at(e0, 0), 0)) and (al_bool(al_num_eq(al_at(e1, 0), 1)) and (al_bool(al_num_eq(al_at(e2, 0), 2)) and al_bool(al_num_eq(al_at(e42, 0), 42)))))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "42"]))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "2"]))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "1"]))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, exit_script, "0"]))))(xar_st_record(ok5, "5. verbatim argument forwarding (--help/--unknown/--)", ("forwarded exact" if al_truthy(ok5) else ("out=" + al_at(r5a, 1))), st4)))((al_bool(al_num_eq(al_at(r5a, 0), 0)) and (al_equal(al_at(r5a, 1), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") and (al_bool(al_num_eq(al_at(r5b, 0), 0)) and al_equal(al_at(r5b, 1), "(\"--help\")\n"))))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, "--", args_script, "--help"]))))(xar_st_exec(append(base, ["--cache-dir", cache_dir, args_script, "--help", "--unknown", "-h", "--", "-j", "4"]))))(xar_st_record(ok4, "4. cache invalidation on transitive module change", ("new cache key" if al_truthy(ok4) else ("out=" + al_at(r4, 1))), st3)))((al_bool(al_num_eq(al_at(r4, 0), 0)) and (al_equal(al_at(r4, 1), "val2=42\n") and al_bool((not al_equal(bin4, bin3)))))))(xar_trim(al_at(b4, 1))))(xar_st_exec(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]))))(xar_st_exec(cmd_app)))[-1])(xar_st_record(ok3, "3. cache invalidation on script change", ("new cache key" if al_truthy(ok3) else ("out=" + al_at(r3, 1))), st2)))((al_bool(al_num_eq(al_at(r3, 0), 0)) and (al_equal(al_at(r3, 1), "val2=15\n") and al_bool((not al_equal(bin3, bin1)))))))(xar_trim(al_at(b3, 1))))(xar_st_exec(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]))))(xar_st_exec(cmd_app)))[-1])(xar_st_record(ok2, "2. warm cache hit (reused + faster)", ("warm=" + xar_format_ms(al_at(r2, 3)) + "ms vs cold=" + xar_format_ms(al_at(r1, 3)) + "ms"), st1)))((al_bool(al_num_eq(al_at(r2, 0), 0)) and (al_equal(al_at(r2, 1), "val=15\n") and (al_bool((al_len(stamp1) > 0)) and (al_equal(stamp1, stamp2) and al_bool((al_at(r2, 3) < al_at(r1, 3)))))))))(xar_st_inode_stamp(bin1)))(xar_st_exec(cmd_app)))(xar_st_record(ok1, "1. cold compile + transitive --lib-dir import", ("cold=" + xar_format_ms(al_at(r1, 3)) + "ms"), [0, 0])))(((((xar_regular_file_p((bin1 + ".sha256")) if al_truthy(xar_regular_file_p(bin1)) else None) if al_num_eq(al_at(b1, 0), 0) else None) if al_equal(al_at(r1, 1), "val=15\n") else None) if al_num_eq(al_at(r1, 0), 0) else None)))(xar_st_inode_stamp(bin1)))(xar_trim(al_at(b1, 1))))(xar_st_exec(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script]))))(xar_st_exec(cmd_app)))(append(base, ["--lib-dir", lib_dir, "--cache-dir", cache_dir, app_script])))[-1])(xar_path_join(work, "exit_code.aln")))(xar_path_join(work, "args.aln")))(xar_path_join(work, "app.aln")))(xar_path_join(lib_dir, "wrap.aln")))(xar_path_join(sub_dir, "leaf.aln")))(xar_path_join(work, "sym_cache")))(xar_path_join(work, "real_cache")))(xar_path_join(work, "tmproot")))(xar_path_join(work, "cache")))(xar_path_join(lib_dir, "sub")))(xar_path_join(work, "lib")))(xar_st_base_cmd(self_exe, cli, compiler, gc_size)))(opts.get("gc-size")))

# Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
# !caps: (!io !fs !exec !try)
def xa_cli_main():
    argv = sys_argv()
    argv0 = ("" if (argv is None) else head(argv))
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xar_err("no script given (use --help for usage)", 2)
    else:
        return xar_let_ok_with(e(xar_err(e, 2)), (opts(xar_parse_args_loop(args, xar_default_opts())))(), (xar_print_help() if al_truthy(opts.get("help")) else ((lambda self_exe: (lambda self_dir: xar_run_self_test(opts, self_exe, self_dir))((xar_dirname(self_exe) if al_truthy(xar_abs_path_p(self_exe)) else "")))(xar_real_self_exe(argv0)) if al_truthy(opts.get("self-test")) else (xar_err("--build-only cannot be combined with --no-cache", 2) if (al_truthy(opts.get("build-only")) and al_truthy(opts.get("no-cache"))) else (xar_err("missing <script.aln> (use --help for usage)", 2) if (opts.get("script") is None) else (lambda script_path: (xar_err("invalid script path", 1) if (al_num_eq(al_len(script_path), 0) or al_truthy(xar_has_bad_ctrl_p(script_path))) else (xar_err(("script file not found or not a regular file: " + script_path), 1) if (not al_truthy(xar_regular_file_p(script_path))) else (lambda self_dir: xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(opts.get("cli"), self_dir, ["alien"], ["build/alien"], "alien CLI", "--cli")))(compiler(xar_resolve_tool(opts.get("compiler"), self_dir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler"))), (lambda repo_root: xar_let_ok_with(e(xar_err(e, 1)), (lib_dir(xar_resolve_lib_dir(opts.get("lib-dir"), repo_root)))(), (xar_run_no_cache(opts, cli, compiler, lib_dir) if al_truthy(opts.get("no-cache")) else xar_run_cached(opts, cli, compiler, lib_dir, repo_root))))(xar_detect_repo_root(self_dir, cli))))(xar_real_self_dir(argv0)))))(opts.get("script")))))))

