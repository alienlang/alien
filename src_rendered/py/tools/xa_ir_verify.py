# [Alien pure view (python) | 313 fns, 0 structs | 30 effectful]
# effects: sys-exec=5
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b): return a is b or (isinstance(a, int) and isinstance(b, int) and a == b)  # eq: identity (numbers by value)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Hygienic multi-value error-chain binder.
# Each step is:
#   ((ok-var ... err-var) expr [custom-err-expr])
#   (let ((var expr) ...))
#   (guard pred-expr err-expr)
defmacro(xav_bind_ok, fail_fn(steps, _rest, body), ((None if (body is None) else (head(body) if (tail(body) is None) else quasiquote(unquote_splicing(body)))) if (steps is None) else (lambda st: (quasiquote((lambda unquote: (lambda cadr: xav_bind_ok(unquote(fail_fn), unquote(tail(steps)), unquote_splicing(body)))(st))(None)) if al_eq(head(st), sym("let")) else (quasiquote((unquote(fail_fn)(unquote(nth(2, st))) if (not al_truthy(unquote(head(tail(st))))) else xav_bind_ok(unquote(fail_fn), unquote(tail(steps)), unquote_splicing(body)))) if al_eq(head(st), sym("guard")) else (lambda vars: (lambda expr: (lambda okv: (lambda err_expr: quasiquote((lambda unquote, vars_2: (unquote(fail_fn)(unquote(err_expr)) if (unquote(okv) is None) else xav_bind_ok(unquote(fail_fn), unquote(tail(steps)), unquote_splicing(body))))(*(unquote(expr)))))((nth(2, st) if pairp(tail(tail(st))) else head(reverse(vars)))))(head(vars)))(head(tail(st))))(head(st)))))(head(steps))))

# Prepend multiple (list ...) instruction specs onto acc in order.
defmacro(xav_push_insts, acc(_rest, specs), (acc if (specs is None) else quasiquote(cons([unquote_splicing(head(specs))], xav_push_insts(unquote(acc), unquote_splicing(tail(specs)))))))

# Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
defmacro(xav_neg_case, name(noalloc, _rest, insts), quasiquote(cons(unquote(name), [[sym("xa-ir-dump"), unquote(noalloc), None, [unquote_splicing(insts)]]])))

# Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
defmacro(xav_neg_framed, name(noalloc, fn_name, nslots, _rest, body), quasiquote(xav_neg_case(unquote(name), unquote(noalloc), [0, unquote(fn_name)], [18, 5], [1, 5, 4], [20, unquote(nslots)], [18, 3], [18, 14], [18, 15], unquote_splicing(body), [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21])))

# Return a 2-value failure tuple for xav-bind-ok error-chaining.
def xav_fail2(msg):
    return (None, msg)

# Return a 3-value failure tuple for xav-bind-ok error-chaining.
def xav_fail3(msg):
    return (None, None, msg)

# Write text to stdout without duplicating a trailing newline.
# !caps: !io
def xav_write_stdout(s):
    n = al_len(s)
    if (n == 0):
        return None
    elif (al_at(s, al_wrap((n - 1))) == 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# Write text to stderr (falling back to stdout when /dev/stderr is absent).
# !caps: (!io !fs-ro)
def xav_write_stderr(s):
    n = al_len(s)
    if (n == 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        if (al_at(s, -1) == 10):
            return print_err(al_sub(s, 0, al_wrap((n - 1))))
        else:
            return print_err(s)
    else:
        return xav_write_stdout(s)

# Print a formatted CLI error to stderr and return failure exit code 1.
# !caps: (!io !fs-ro)
def xav_err(msg):
    xav_write_stderr(("alien-ir-verify: error: " + msg + "\n"))
    return 1

# Tail-recursively prepend reversed list elements onto a tail without stack growth.
def xav_rev_append(rxs, tail_2):
    if (rxs is None):
        return tail_2
    else:
        return xav_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
def xav_append_fast(a, b):
    return xav_rev_append(reverse(a), b)

# Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
def xav_list_len_loop(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xav_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Return proper list length or -1 for dotted lists during strict instruction arity checks.
def xav_list_len(xs):
    return xav_list_len_loop(xs, 0)

# Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
# !caps: !io
def xav_ms_since(t0):
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return (dt // 1000000)

# Return true if a byte is ASCII space, tab, LF, or CR.
def xav_is_ws(cc):
    return ((cc == 32) or ((cc == 9) or ((cc == 10) or (cc == 13))))

# Scan forward past leading ASCII whitespace and return the first non-whitespace index.
def xav_trim_left(s, i, n):
    if (i >= n):
        return n
    elif al_truthy(xav_is_ws(al_at(s, i))):
        return xav_trim_left(s, al_wrap((i + 1)), n)
    else:
        return i

# Scan backward past trailing ASCII whitespace and return the trimmed end index.
def xav_trim_right(s, end, lo):
    if (end <= lo):
        return lo
    elif al_truthy(xav_is_ws(al_at(s, al_wrap((end - 1))))):
        return xav_trim_right(s, al_wrap((end - 1)), lo)
    else:
        return end

# Strip leading and trailing ASCII whitespace from a string.
def xav_trim(s):
    n = al_len(s)
    lo = xav_trim_left(s, 0, n)
    hi = xav_trim_right(s, n, lo)
    if (lo >= hi):
        return ""
    else:
        return al_sub(s, lo, hi)

# Tail-recursively trim trailing CR/LF bytes from command output.
def xav_rstrip_nl_loop(s, end):
    if (end <= 0):
        return ""
    else:
        cc = al_at(s, al_wrap((end - 1)))
        if ((cc == 10) or (cc == 13)):
            return xav_rstrip_nl_loop(s, al_wrap((end - 1)))
        else:
            return al_sub(s, 0, end)

# Strip trailing CR/LF characters from a string.
def xav_rstrip_nl(s):
    return xav_rstrip_nl_loop(s, al_len(s))

# Cap diagnostic stdout/stderr snippets to a maximum byte length.
def xav_trunc(s, maxn):
    if (al_len(s) <= maxn):
        return s
    else:
        return al_sub(s, 0, maxn)

# Byte-by-byte equality loop backing prefix and suffix predicates.
def xav_match_at_loop(hay, pos, needle, j, nlen):
    if (j >= nlen):
        return True
    elif (al_at(hay, al_wrap((pos + j))) == al_at(needle, j)):
        return xav_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    else:
        return None

# Return true if string starts with the given literal prefix.
def xav_str_starts_with_p(s, pfx):
    slen = al_len(s)
    plen = al_len(pfx)
    if (slen < plen):
        return None
    else:
        return xav_match_at_loop(s, 0, pfx, 0, plen)

# Return true if string ends with the given literal suffix.
def xav_str_ends_with_p(s, sfx):
    slen = al_len(s)
    xlen = al_len(sfx)
    if (slen < xlen):
        return None
    else:
        return xav_match_at_loop(s, al_wrap((slen - xlen)), sfx, 0, xlen)

# Return true if haystack contains the literal substring.
def xav_str_contains_p(hay, needle):
    return (string_find(hay, needle, 0) >= 0)

# Verify that every byte in a string slice is an ASCII decimal digit (0-9).
def xav_all_digits_p(s, i, end):
    if (i >= end):
        return True
    else:
        cc = al_at(s, i)
        if ((cc >= 48) and (cc <= 57)):
            return xav_all_digits_p(s, al_wrap((i + 1)), end)
        else:
            return None

# Return true if a byte is an ASCII hexadecimal digit.
def xav_is_hex_char_p(cc):
    return (((cc >= 48) and (cc <= 57)) or (((cc >= 97) and (cc <= 102)) or ((cc >= 65) and (cc <= 70))))

# Tail-recursive hex-character check over a string range.
def xav_all_hex_loop(s, i, end):
    if (i >= end):
        return True
    elif al_truthy(xav_is_hex_char_p(al_at(s, i))):
        return xav_all_hex_loop(s, al_wrap((i + 1)), end)
    else:
        return None

# Return true if a non-empty string consists solely of hexadecimal digits.
def xav_all_hex_p(s):
    n = al_len(s)
    if (n == 0):
        return None
    else:
        return xav_all_hex_loop(s, 0, n)

# Accumulate an unsigned decimal integer from ASCII digits, returning nil on invalid bytes.
def xav_parse_uint_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xav_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        else:
            return None

# Parse a non-empty unsigned decimal digit string, or return nil if malformed.
def xav_parse_uint(s):
    n = al_len(s)
    if (n == 0):
        return None
    else:
        return xav_parse_uint_loop(s, 0, n, 0)

# Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
def xav_hex_val(cc):
    if ((cc >= 48) and (cc <= 57)):
        return al_wrap((cc - 48))
    elif ((cc >= 97) and (cc <= 102)):
        return al_wrap((cc - 87))
    elif ((cc >= 65) and (cc <= 70)):
        return al_wrap((cc - 55))
    else:
        return -1

# Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
def xav_parse_hex_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        d = xav_hex_val(al_at(s, i))
        if (d < 0):
            return None
        else:
            return xav_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))

# Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
def xav_parse_hex(s):
    s1 = (al_sub(s, 2, al_len(s)) if al_truthy(xav_str_starts_with_p(s, "0x")) else s)
    n = al_len(s1)
    if (n == 0):
        return None
    else:
        return xav_parse_hex_loop(s1, 0, n, 0)

# Join a directory path and filename with a single slash separator.
def xav_path_join(dir, name):
    n = al_len(dir)
    if (n == 0):
        return name
    elif (al_at(dir, al_wrap((n - 1))) == 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Return true if a filesystem path exists according to sys-stat.
# !caps: !fs-ro
def xav_file_exists_p(path):
    return (not (sys_stat(path) is None))

# Return true if path is an existing non-directory file with any execute bit set.
# !caps: !fs-ro
def xav_executable_p(path):
    st = sys_stat(path)
    return ((not (st is None)) and ((not al_truthy(nth(3, st))) and (not ((nth(2, st) & 73) == 0))))

# Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
# !caps: (!fs-ro !exec)
def xav_resolve_tool(name):
    if al_truthy(xav_executable_p(("/usr/bin/" + name))):
        return ("/usr/bin/" + name)
    elif al_truthy(xav_executable_p(("/bin/" + name))):
        return ("/bin/" + name)
    elif al_truthy(xav_executable_p(("/usr/local/bin/" + name))):
        return ("/usr/local/bin/" + name)
    else:
        sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac"
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
        found = (xav_trim(nth(1, ex)) if (nth(0, ex) == 0) else "")
        if ((al_len(found) > 0) and al_truthy(xav_executable_p(found))):
            return found
        else:
            return None

# Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
# !caps: !exec
def xav_mktemp_dir():
    ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_irv.XXXXXXXX\""], "")
    rc = nth(0, ex)
    td = xav_rstrip_nl(nth(1, ex))
    if ((rc == 0) and (al_len(td) > 0) and (al_at(td, 0) == 47)):
        return cons(True, td)
    else:
        return cons(None, "failed to create private temporary directory")

# Recursively delete an absolute scratch directory after verification completes.
# !caps: !exec
def xav_rm_rf(td):
    if ((not (td is None)) and (al_len(td) > 0) and (al_at(td, 0) == 47)):
        return sys_exec(["/bin/rm", "-rf", "--", td], "")
    else:
        return None

# Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
# !caps: !exec
def xav_run_cmd(argv, label):
    res = sys_exec(argv, "")
    rc = nth(0, res)
    out = nth(1, res)
    err = nth(2, res)
    if ((rc < 0) or (rc >= 128)):
        return (None, (label + " SIGNAL CRASH rc=" + str(rc) + " out=" + xav_trunc(out, 180) + " err=" + xav_trunc(err, 180)))
    elif (not (rc == 0)):
        return (None, (label + " failed rc=" + str(rc) + " out=" + xav_trunc(out, 180) + " err=" + xav_trunc(err, 180)))
    else:
        return (True, out)

# Tail-recursively split a buffer on LF bytes using bytes-find-byte.
def xav_split_lines_loop(s, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        nl = bytes_find_byte(s, i, 10)
        if (nl < 0):
            return reverse(cons(al_sub(s, i, n), acc))
        else:
            return xav_split_lines_loop(s, al_wrap((nl + 1)), n, cons(al_sub(s, i, nl), acc))

# Split subprocess output into a list of newline-delimited lines.
def xav_split_lines(s):
    return xav_split_lines_loop(s, 0, al_len(s), None)

# Insert keys from a source map into a destination map when not already present.
def xav_map_union_keys(ks, src, dst):
    if (ks is None):
        return dst
    else:
        k = head(ks)
        return xav_map_union_keys(tail(ks), src, (dst if (k in dst) else map_put(dst, k, src.get(k))))

# Compute the functional key-union of two maps, iterating the smaller map for CFG merges.
def xav_map_union(a, b):
    if (al_len(a) == 0):
        return b
    elif (al_len(b) == 0):
        return a
    elif (al_len(a) < al_len(b)):
        return xav_map_union_keys(map_keys(a), a, b)
    else:
        return xav_map_union_keys(map_keys(b), b, a)

# Check that every key in a list exists in the comparison map.
def xav_map_keys_eq_loop(ks, b):
    if (ks is None):
        return True
    elif (head(ks) in b):
        return xav_map_keys_eq_loop(tail(ks), b)
    else:
        return None

# Test exact key-set equality between two HAMT maps for CFG fixed-point convergence.
def xav_set_eq_p(a, b):
    la = al_len(a)
    lb = al_len(b)
    if (not (la == lb)):
        return None
    elif (la == 0):
        return True
    else:
        return xav_map_keys_eq_loop(map_keys(a), b)

# Advance past SSE2-scanned whitespace and semicolon line comments in S-expression input.
def xav_skip_ws(s, idx, n):
    p = bytes_skip_ws(s, idx)
    if (p >= n):
        return n
    elif (al_at(s, p) == 59):
        nl = bytes_find_byte(s, al_wrap((p + 1)), 10)
        if (nl < 0):
            return n
        else:
            return xav_skip_ws(s, al_wrap((nl + 1)), n)
    else:
        return p

# Translate a backslash-escaped character inside an S-expression string literal.
def xav_unesc_char(ncc, s, idx1):
    match ncc:
        case 110:
            return "\n"
        case 116:
            return "\t"
        case 114:
            return "\r"
        case 34:
            return "\""
        case 92:
            return "\\"
        case _:
            return string_ref(s, idx1)

# Slow-path string literal scanner handling backslash escapes via chunked byte slices.
def xav_scan_str_esc(s, idx, n, seg_start, acc):
    if (idx >= n):
        return cons(None, "unterminated string literal")
    else:
        cc = al_at(s, idx)
        if (cc == 34):
            acc2 = (cons(al_sub(s, seg_start, idx), acc) if (idx > seg_start) else acc)
            return cons(True, cons(al_wrap((idx + 1)), bytes_concat(reverse(acc2))))
        elif ((cc == 92) and (al_wrap((idx + 1)) < n)):
            acc2 = (cons(al_sub(s, seg_start, idx), acc) if (idx > seg_start) else acc)
            idx1 = al_wrap((idx + 1))
            rep = xav_unesc_char(al_at(s, idx1), s, idx1)
            nxt = al_wrap((idx + 2))
            return xav_scan_str_esc(s, nxt, n, nxt, cons(rep, acc2))
        else:
            return xav_scan_str_esc(s, al_wrap((idx + 1)), n, seg_start, acc)

# Find the first backslash before a closing quote to choose fast-slice vs escape scanning.
def xav_find_bs_before(s, idx, end):
    if (idx >= end):
        return -1
    elif (al_at(s, idx) == 92):
        return idx
    else:
        return xav_find_bs_before(s, al_wrap((idx + 1)), end)

# Scan a double-quoted string literal, slicing directly when no escapes are present.
def xav_scan_str_fast(s, start, n):
    q = bytes_find_byte(s, start, 34)
    if (q < 0):
        return cons(None, "unterminated string literal")
    else:
        bs = xav_find_bs_before(s, start, q)
        if (bs < 0):
            return cons(True, cons(al_wrap((q + 1)), al_sub(s, start, q)))
        else:
            return xav_scan_str_esc(s, bs, n, start, None)

# Parse a short decimal integer slice directly into a fixnum without intermediate substrings.
def xav_scan_fixnum(s, idx, end, acc):
    if (idx >= end):
        return acc
    else:
        cc = al_at(s, idx)
        if ((cc >= 48) and (cc <= 57)):
            return xav_scan_fixnum(s, al_wrap((idx + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((cc - 48)))))
        else:
            return None

# Intern a symbol slice case-insensitively using a slice-keyed cache to avoid duplicate allocations.
def xav_intern_sym(s, idx, end, symtab):
    sl = al_sub(s, idx, end)
    hit = symtab.get(sl)
    if al_truthy(hit):
        return (hit, symtab)
    else:
        low = string_downcase(str(sl))
        sy = string_to_symbol(low)
        return (sy, map_put(symtab, sl, sy))

# Decode an unquoted S-expression atom slice into a fixnum, bigint, nil, t, or interned symbol.
def xav_parse_atom_slice(s, idx, end, symtab):
    nlen = al_wrap((end - idx))
    c0 = al_at(s, idx)
    if ((c0 >= 48) and (c0 <= 57)):
        if (nlen <= 17):
            v = xav_scan_fixnum(s, al_wrap((idx + 1)), end, al_wrap((c0 - 48)))
            if (v is None):
                return xav_intern_sym(s, idx, end, symtab)
            else:
                return (v, symtab)
        elif al_truthy(xav_all_digits_p(s, al_wrap((idx + 1)), end)):
            return (int(al_sub(s, idx, end)), symtab)
        else:
            return xav_intern_sym(s, idx, end, symtab)
    elif ((nlen == 3) and ((c0 == 110) or (c0 == 78)) and al_truthy((lambda c1: ((c1 == 105) or (c1 == 73)))(al_at(s, al_wrap((idx + 1))))) and al_truthy((lambda c2: ((c2 == 108) or (c2 == 76)))(al_at(s, al_wrap((idx + 2)))))):
        return (None, symtab)
    elif ((nlen == 1) and ((c0 == 116) or (c0 == 84))):
        return (True, symtab)
    elif ((c0 == 45) and (nlen > 1) and al_truthy((lambda c1: ((c1 >= 48) and (c1 <= 57)))(al_at(s, al_wrap((idx + 1)))))):
        if (nlen <= 18):
            v = xav_scan_fixnum(s, al_wrap((idx + 1)), end, 0)
            if (v is None):
                return xav_intern_sym(s, idx, end, symtab)
            else:
                return (al_wrap((0 - v)), symtab)
        elif al_truthy(xav_all_digits_p(s, al_wrap((idx + 1)), end)):
            return (int(al_sub(s, idx, end)), symtab)
        else:
            return xav_intern_sym(s, idx, end, symtab)
    else:
        return xav_intern_sym(s, idx, end, symtab)

# Wrap a parsed S-expression in the pending count of (quote ...) forms.
def xav_wrap_quotes(val, cnt):
    if (cnt <= 0):
        return val
    else:
        return xav_wrap_quotes([sym("quote"), val], al_wrap((cnt - 1)))

# Iterative explicit-stack S-expression parser for dumped IR files without recursion-depth limits.
def xav_parse_loop(s, idx, n, stk, qstk, symtab):
    i = xav_skip_ws(s, idx, n)
    if (i >= n):
        if (pairp(tail(stk)) or (head(qstk) > 0)):
            return cons(None, "unclosed '(' or dangling quote")
        else:
            return cons(True, reverse(head(stk)))
    else:
        cc = al_at(s, i)
        if (cc > 41):
            end = bytes_scan_atom(s, al_wrap((i + 1)))
            val, symtab2 = xav_parse_atom_slice(s, i, end, symtab)
            q = head(qstk)
            if (q == 0):
                return xav_parse_loop(s, end, n, cons(cons(val, head(stk)), tail(stk)), qstk, symtab2)
            else:
                return xav_parse_loop(s, end, n, cons(cons(xav_wrap_quotes(val, q), head(stk)), tail(stk)), cons(0, tail(qstk)), symtab2)
        elif (cc == 40):
            return xav_parse_loop(s, al_wrap((i + 1)), n, cons(None, stk), cons(0, qstk), symtab)
        elif (cc == 41):
            if (tail(stk) is None):
                return cons(None, "unexpected ')'")
            elif (head(qstk) > 0):
                return cons(None, "dangling quote before ')'")
            else:
                closed = reverse(head(stk))
                pstk = tail(stk)
                pqstk = tail(qstk)
                pq = head(pqstk)
                if (pq == 0):
                    return xav_parse_loop(s, al_wrap((i + 1)), n, cons(cons(closed, head(pstk)), tail(pstk)), pqstk, symtab)
                else:
                    return xav_parse_loop(s, al_wrap((i + 1)), n, cons(cons(xav_wrap_quotes(closed, pq), head(pstk)), tail(pstk)), cons(0, tail(pqstk)), symtab)
        elif (cc == 34):
            sres = xav_scan_str_fast(s, al_wrap((i + 1)), n)
            if (head(sres) is None):
                return sres
            else:
                pair = tail(sres)
                nidx = head(pair)
                sv = tail(pair)
                q = head(qstk)
                if (q == 0):
                    return xav_parse_loop(s, nidx, n, cons(cons(sv, head(stk)), tail(stk)), qstk, symtab)
                else:
                    return xav_parse_loop(s, nidx, n, cons(cons(xav_wrap_quotes(sv, q), head(stk)), tail(stk)), cons(0, tail(qstk)), symtab)
        elif (cc == 39):
            return xav_parse_loop(s, al_wrap((i + 1)), n, stk, cons(al_wrap((head(qstk) + 1)), tail(qstk)), symtab)
        else:
            end = bytes_scan_atom(s, al_wrap((i + 1)))
            val, symtab2 = xav_parse_atom_slice(s, i, end, symtab)
            q = head(qstk)
            if (q == 0):
                return xav_parse_loop(s, end, n, cons(cons(val, head(stk)), tail(stk)), qstk, symtab2)
            else:
                return xav_parse_loop(s, end, n, cons(cons(xav_wrap_quotes(val, q), head(stk)), tail(stk)), cons(0, tail(qstk)), symtab2)

# Parse an IR dump source string into a list of S-expression forms or an error pair.
def xav_parse_sexps(src):
    return xav_parse_loop(src, 0, al_len(src), [None], [0], {})

# Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
def xav_reg_name(r):
    match r:
        case 0:
            return "rax"
        case 1:
            return "rcx"
        case 2:
            return "rdx"
        case 3:
            return "rbx"
        case 4:
            return "rsp"
        case 5:
            return "rbp"
        case 6:
            return "rsi"
        case 7:
            return "rdi"
        case 8:
            return "r8"
        case 9:
            return "r9"
        case 10:
            return "r10"
        case 11:
            return "r11"
        case 12:
            return "r12"
        case 13:
            return "r13"
        case 14:
            return "r14"
        case 15:
            return "r15"
        case _:
            return ("r?" + str(r))

# Normalize numeric or string IR labels into a unified map key.
def xav_lbl_key(lbl):
    if numberp(lbl):
        return (".L#" + str(lbl))
    else:
        return lbl

# Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
def xav_valid_cc_p(cc):
    if (not stringp(cc)):
        return None
    else:
        return ((cc == "e") or ((cc == "ne") or ((cc == "l") or ((cc == "le") or ((cc == "g") or ((cc == "ge") or ((cc == "b") or ((cc == "be") or ((cc == "a") or ((cc == "ae") or ((cc == "o") or ((cc == "no") or ((cc == "s") or (cc == "ns"))))))))))))))

# Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
# NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!)
def xav_trap_label_p(lbl):
    if (not stringp(lbl)):
        return None
    else:
        return al_or(xav_str_starts_with_p(lbl, "rt_err_"), lambda: al_or(xav_str_starts_with_p(lbl, "rt_sb_unwind"), lambda: ((lbl == "rt_fatal") or ((lbl == "rt_b_error") or ((lbl == "rt_b_error_sb") or ((lbl == "rt_prim_oob") or ((lbl == "rt_bytes_notstr") or ((lbl == "rt_io_err") or ((lbl == "rt_bad_ret") or ((lbl == "rt_unwind_return") or ((lbl == "rt_cap_err") or ((lbl == "rt_contract_err") or ((lbl == "rt_fx_ovf") or ((lbl == "rt_div_zero") or ((lbl == "rt_oom") or ((lbl == "rt_gc_oom") or ((lbl == "rt_oob_err") or ((lbl == "rt_type_err") or ((lbl == "rt_sandbox_fuel_err") or ((lbl == "rt_sandbox_mem_err") or ((lbl == "rt_sandbox_stack_err") or ((lbl == "rt_sb_stack_err") or ((lbl == "rt_sb_cap_err") or ((lbl == "rt_sb_bad_lim") or ((lbl == "rt_sb_bad_arity") or ((lbl == "rt_sb_fn_notstr") or ((lbl == "rt_sb_nested_err") or ((lbl == "rt_sb_nested_sb_err") or ((lbl == "rt_sb_nested_try_err") or (lbl == "rt_sb_do_longjmp"))))))))))))))))))))))))))))))

# Populate a HAMT membership set from a list of runtime symbol names.
def xav_build_set_loop(xs, m):
    if (xs is None):
        return m
    else:
        return xav_build_set_loop(tail(xs), map_put(m, head(xs), True))

# Map a list of runtime helper names to a shared register-clobber bitmask.
def xav_build_mask_map_loop(xs, mask, m):
    if (xs is None):
        return m
    else:
        return xav_build_mask_map_loop(tail(xs), mask, map_put(m, head(xs), mask))

# Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
def xav_rt_strict_noalloc_set():
    return xav_build_set_loop(["rt_b_car", "rt_b_cdr", "rt_b_cadr", "rt_b_cddr", "rt_b_caar", "rt_b_cdar", "rt_b_null", "rt_b_not", "rt_b_pairp", "rt_b_symbolp", "rt_b_stringp", "rt_b_numberp", "rt_b_vecp", "rt_b_mapp", "rt_b_slicep", "rt_b_pidp", "rt_b_f64p", "rt_b_i64_vecp", "rt_b_f64_vecp", "rt_b_f32_vecp", "rt_b_i32_vecp", "rt_b_u8_vecp", "rt_b_functionp", "rt_b_futurep", "rt_b_string_length", "rt_b_vec_len", "rt_b_map_len", "rt_b_slice_len", "rt_b_i64_vec_len", "rt_b_f64_vec_len", "rt_b_f32_vec_len", "rt_b_i32_vec_len", "rt_b_u8_vec_len", "rt_b_len", "rt_b_length", "rt_b_char_code", "rt_b_char_code_at", "rt_b_string_ref", "rt_b_eq", "rt_b_equal", "rt_equal_bool", "rt_cmp", "rt_cmp_i", "rt_b_fx_add", "rt_b_fx_sub", "rt_b_fx_sub_v", "rt_b_fx_mul", "rt_b_fx_div", "rt_b_fx_mod", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge", "rt_b_fx_eq", "rt_b_fxand", "rt_b_fxor", "rt_b_fxxor", "rt_b_fxshl", "rt_b_fxshr", "rt_b_bytes_skip_ws", "rt_b_bytes_scan_atom", "rt_b_bytes_find_byte", "rt_b_bytes_u32_at", "rt_b_i64_vec_ref", "rt_b_i32_vec_ref", "rt_b_u8_vec_ref", "rt_b_u8_vec_find", "rt_b_u8_vec_sum", "rt_b_nth", "rt_b_assoc", "rt_b_member", "rt_b_map_get_raw", "rt_b_map_has_raw", "rt_b_map_has_sym_raw", "rt_map_get_str_range", "rt_b_string_eq_at", "rt_b_string_find", "rt_b_slice_eq", "rt_str_range_eq", "rt_b_f64_eq", "rt_b_f64_lt", "rt_b_f64_gt", "rt_val_to_i64", "rt_rem_slot", "rt_cell_set", "rt_sandbox_tick", "rt_sb_chk_cap"], {})

# Leaf rt_* helpers proven to ONLY write rax(0) (preserve all other GPRs and all XMM0..15)
def xav_rt_rax_only_set():
    return xav_build_set_loop(["rt_b_car", "rt_b_cdr", "rt_b_vec_len", "rt_b_map_len", "rt_b_slice_len", "rt_b_string_length", "rt_b_i64_vec_len", "rt_b_f64_vec_len", "rt_b_char_code", "rt_sandbox_tick", "rt_sb_chk_cap"], {})

# rt_* helpers proven to clobber only (rax, rcx, rdx, rsi) and preserve r8..r11 + XMM0..15
# (rt_cmp / rt_cmp_i: the O1 branch codegen keeps chained-compare operands in r8..r11 across the call; the integer,
# BigInt and dynamic boxed-f64 slow paths touch only rax/rcx/rdx and the f64 wrappers save and restore the rest.)
def xav_rt_cca_preserve_set():
    return xav_build_set_loop(["rt_b_char_code_at", "rt_b_string_ref", "rt_cmp", "rt_cmp_i"], {})

# Audited allowlist of rt_* helpers proven XMM-preserving (xmm_clob == 0 across all returning
# paths in src/xa_rt_*.aln). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map
# fails closed and clobbers ALL xmm0..15 (65535)!
def xav_rt_xmm_preserve_set():
    return xav_build_set_loop(["rt_alloc", "rt_gc", "rt_alloc_cell", "rt_alloc_clo", "rt_cons_slow", "rt_f64_box_slow", "rt_f64_xmm0_to_int", "rt_rem_slot", "rt_cell_set", "rt_val_to_i64", "rt_i64_to_val", "rt_intern_buf", "rt_cstr_to_num", "rt_slice_chk", "rt_sandbox_tick", "rt_sb_chk_cap", "rt_add2", "rt_sub2", "rt_mul2", "rt_div2", "rt_mod2", "rt_neg", "rt_cmp", "rt_cmp_i", "rt_b_add", "rt_b_sub", "rt_b_mul", "rt_b_fx_add", "rt_b_fx_sub", "rt_b_fx_sub_v", "rt_b_fx_mul", "rt_b_fx_div", "rt_b_fx_mod", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge", "rt_b_fx_eq", "rt_b_fxand", "rt_b_fxor", "rt_b_fxxor", "rt_b_fxshl", "rt_b_fxshr", "rt_b_eq", "rt_b_lt", "rt_b_gt", "rt_b_le", "rt_b_ge", "rt_b_num_eq", "rt_b_cons", "rt_b_car", "rt_b_cdr", "rt_b_cadr", "rt_b_cddr", "rt_b_caar", "rt_b_cdar", "rt_b_list", "rt_b_append", "rt_b_reverse", "rt_fbip_reverse", "rt_b_nth", "rt_b_null", "rt_b_not", "rt_b_pairp", "rt_b_symbolp", "rt_b_stringp", "rt_b_numberp", "rt_b_vecp", "rt_b_mapp", "rt_b_slicep", "rt_b_pidp", "rt_b_f64p", "rt_b_i64_vecp", "rt_b_f64_vecp", "rt_b_f32_vecp", "rt_b_i32_vecp", "rt_b_u8_vecp", "rt_b_functionp", "rt_b_futurep", "rt_b_len", "rt_b_length", "rt_b_elt", "rt_b_string_length", "rt_b_vec_len", "rt_b_map_len", "rt_b_slice_len", "rt_b_i64_vec_len", "rt_b_f64_vec_len", "rt_b_f32_vec_len", "rt_b_i32_vec_len", "rt_b_u8_vec_len", "rt_b_vec", "rt_b_vec_ref", "rt_b_vec_set", "rt_fbip_vec_set", "rt_b_i64_vec_make", "rt_b_i64_vec_from_list", "rt_b_i64_vec_ref", "rt_b_i64_vec_set", "rt_fbip_i64_vec_set", "rt_b_i64_vec_sum", "rt_b_i32_vec_make", "rt_b_i32_vec_from_list", "rt_b_i32_vec_ref", "rt_b_i32_vec_set", "rt_fbip_i32_vec_set", "rt_b_i32_vec_sum", "rt_b_u8_vec_make", "rt_b_u8_vec_from_list", "rt_b_u8_vec_ref", "rt_b_u8_vec_set", "rt_fbip_u8_vec_set", "rt_b_u8_vec_sum", "rt_b_f64_vec_ref", "rt_b_char_code", "rt_b_char_code_at", "rt_b_string_ref", "rt_b_string_append", "rt_str_append2", "rt_b_string_downcase", "rt_b_string_join", "rt_b_string_eq_at", "rt_b_string_find", "rt_str_range_eq", "rt_b_substring", "rt_b_sub", "rt_b_slice", "rt_b_slice_eq", "rt_b_slice_ref", "rt_b_slice_to_string", "rt_b_slice_to_symbol", "rt_str_range_to_str", "rt_str_range_to_sym", "rt_b_string_to_number", "rt_b_number_to_string", "rt_b_string_to_symbol", "rt_b_symbol_to_string", "rt_b_sym", "rt_b_bytes_byte", "rt_b_bytes_concat", "rt_b_bytes_scan_atom", "rt_b_bytes_u32", "rt_b_bytes_u32_at", "rt_b_bytes_u64", "rt_b_bytes_u64_at", "rt_b_bytes_i64_at", "rt_b_bytes_patch_u32", "rt_b_bytes_write_file", "rt_b_make_map", "rt_b_map_get_sym_raw", "rt_b_map_has_sym_raw", "rt_map_get_str_range", "rt_b_read_file", "rt_b_read_line", "rt_b_write_file", "rt_b_append_file", "rt_b_write_elf_raw", "rt_b_mmap_file", "rt_b_sys_argv", "rt_b_cli_args", "rt_b_sys_mkdir", "rt_b_sys_readdir", "rt_b_sys_rename", "rt_b_sys_stat", "rt_b_sys_lstat", "rt_b_sys_readlink", "rt_b_sys_getcwd", "rt_b_sys_time_ns", "rt_b_sys_unlink", "rt_b_sha256", "rt_b_hmac_sha256", "rt_b_self", "rt_b_send", "rt_b_make_pid", "rt_b_monitor", "rt_b_node_connect", "rt_b_node_listen", "rt_b_unix_accept", "rt_b_unix_close", "rt_b_unix_connect", "rt_b_unix_listen", "rt_b_unix_read_line", "rt_b_unix_read_line_bounded", "rt_b_unix_write", "rt_b_unix_write_bounded"], {})

# Audited partial XMM clobber masks for rt_* helpers that touch a bounded subset of XMM/YMMs
# (verified via fixed-point CFG audit of src/xa_rt_*.aln; axpy clobbers xmm0..8 = 511!)
def xav_rt_xmm_partial_map():
    m0 = {}
    m1 = xav_build_mask_map_loop(["rt_equal_bool", "rt_b_equal", "rt_b_assoc", "rt_b_member", "rt_b_bytes_find_byte", "rt_b_u8_vec_find", "rt_b_map_get", "rt_b_map_get_raw", "rt_b_map_has", "rt_b_map_has_raw", "rt_b_map_put", "rt_b_map_del", "rt_b_map_merge", "rt_b_map_from_pairs", "rt_fbip_map_put", "rt_b_recv", "rt_b_recv_timeout"], 3, m0)
    m2 = xav_build_mask_map_loop(["rt_b_f64", "rt_b_f64_add", "rt_b_f64_sub", "rt_b_f64_mul", "rt_b_f64_div", "rt_b_f64_sqrt", "rt_b_f64_eq", "rt_b_f64_lt", "rt_b_f64_gt", "rt_b_f64_to_int", "rt_b_f64_to_str", "rt_b_int", "rt_b_f64_vec_add", "rt_b_f64_vec_mul", "rt_b_f64_vec_set", "rt_fbip_f64_vec_set", "rt_b_f64_vec_scale", "rt_b_f64_vec_from_list", "rt_b_print", "rt_b_print_err", "rt_b_at", "rt_b_put", "rt_b_str", "rt_b_format_sexp"], 15, m1)
    m3 = map_put(m2, "rt_b_f64_vec_sum", 31)
    m4 = map_put(m3, "rt_b_f64_vec_dot", 63)
    m5 = map_put(m4, "rt_b_bytes_skip_ws", 255)
    m6 = map_put(m5, "rt_b_f64_vec_axpy", 511)
    return map_put(m6, "rt_fbip_f64_vec_axpy", 511)

# Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
def xav_make_rt_tables():
    return [xav_rt_strict_noalloc_set(), xav_rt_rax_only_set(), xav_rt_cca_preserve_set(), xav_rt_xmm_preserve_set(), xav_rt_xmm_partial_map()]

# Convert a register index 0..15 into its single-bit 16-bit mask.
def xav_bit(r):
    return al_wrap((1 << r))

# Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
def xav_norm_callee_fn(lbl):
    if (stringp(lbl) and al_truthy(xav_str_ends_with_p(lbl, "$u"))):
        return al_sub(lbl, 0, al_wrap((al_len(lbl) - 2)))
    else:
        return lbl

# Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
def xav_call_clobber_masks(lbl, rt_tbls, fn_mv_min):
    rax_only = nth(1, rt_tbls)
    cca_set = nth(2, rt_tbls)
    xmm_pres = nth(3, rt_tbls)
    xmm_part = nth(4, rt_tbls)
    if ((lbl is None) or (lbl == "rt_call_clo") or (lbl == "rt_b_apply") or (not al_truthy(xav_str_starts_with_p(lbl, "rt_")))):
        is_f64abi = (xav_str_ends_with_p(lbl, "$f64") if stringp(lbl) else None)
        mvn = ((lambda hit: (1 if (hit is None) else hit))(fn_mv_min.get(xav_norm_callee_fn(lbl))) if ((not (lbl is None)) and (not al_truthy(xav_str_starts_with_p(lbl, "rt_")))) else 1)
        gclr = (263 if (mvn >= 4) else (7 if (mvn == 3) else (5 if (mvn == 2) else 1)))
        gset = (4038 & (gclr ^ 65535))
        if al_truthy(is_f64abi):
            return (4039, 0, 65534, 1)
        else:
            return (gset, gclr, 65535, 0)
    elif (lbl == "rt_apply_tp"):
        return (3014, 1025, 65535, 0)
    elif (lbl in rax_only):
        return (0, 1, 0, 0)
    elif (lbl in cca_set):
        return (70, 1, 0, 0)
    elif (lbl in xmm_pres):
        return (4038, 1, 0, 0)
    elif (lbl in xmm_part):
        return (4038, 1, xmm_part.get(lbl), 0)
    else:
        return (4038, 1, 65535, 0)

# Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15.
def xav_reg_ok_p(x):
    return (numberp(x) and ((x >= 0) and (x <= 15)))

# Check that a displacement or immediate fits in a signed 32-bit integer.
def xav_i32_ok_p(x):
    return (numberp(x) and ((x >= -2147483648) and (x <= 2147483647)))

# Check that a 64-bit immediate fits within signed/unsigned 64-bit bounds.
def xav_i64_ok_p(x):
    return (numberp(x) and ((x >= -9223372036854775808) and (x <= 18446744073709551615)))

# Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
def xav_lbl_operand_ok_p(x):
    return ((stringp(x) and (al_len(x) > 0)) or numberp(x))

# Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
def xav_check_inst_bounds(ins, fn_name, idx, local_lbls, fn_entries):
    if (not pairp(ins)):
        return (fn_name + "@" + str(idx) + ": instruction is not a list")
    else:
        op = head(ins)
        alen = xav_list_len(ins)
        if ((not numberp(op)) or (op < 0) or (op > 139)):
            return (fn_name + "@" + str(idx) + ": opcode out of range 0..139: " + str(op))
        else:
            match op:
                case 0:
                    if (not ((alen == 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))):
                        return (fn_name + "@" + str(idx) + ": malformed label inst")
                    else:
                        lbl = nth(1, ins)
                        if (stringp(lbl) and al_truthy(xav_str_starts_with_p(lbl, "rt_"))):
                            return (fn_name + "@" + str(idx) + ": forbidden rt_* label definition in user/std IR: " + lbl)
                        elif (stringp(lbl) and (al_truthy(xav_str_ends_with_p(lbl, "$u")) or al_truthy(xav_str_ends_with_p(lbl, "_body")) or al_truthy(xav_str_ends_with_p(lbl, "_ret")) or al_truthy(xav_is_tg_sublabel_p(lbl))) and (not ((lbl == (fn_name + "$u")) or (lbl == (fn_name + "_body")) or (lbl == (fn_name + "_ret")) or al_truthy(xav_str_starts_with_p(lbl, (fn_name + "_tg")))))):
                            return (fn_name + "@" + str(idx) + ": foreign sublabel inside " + fn_name + ": " + lbl)
                        else:
                            return None
                case 1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 78 | 79 | 80 | 82 | 83 | 84 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 93 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 | 132 | 133 | 139:
                    if ((alen == 3) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid reg-reg operand in op " + str(op))
                case 2 | 14 | 38 | 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 135:
                    if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_i32_ok_p(nth(3, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid reg-mem operand/disp in op " + str(op))
                case 3 | 39 | 72 | 73 | 74 | 96 | 98 | 107 | 115 | 122 | 128 | 136:
                    if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_i32_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid mem-reg operand/disp in op " + str(op))
                case 4:
                    if ((alen == 3) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_i64_ok_p(nth(2, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid mov-ri operand/imm64")
                case 5 | 6:
                    if (not ((alen == 3) and al_truthy(xav_valid_cc_p(nth(1, ins))) and al_truthy(xav_lbl_operand_ok_p(nth(2, ins))))):
                        return (fn_name + "@" + str(idx) + ": invalid jcc condition/label in op " + str(op))
                    else:
                        tgt = nth(2, ins)
                        k = xav_lbl_key(tgt)
                        if ((k in local_lbls) or al_truthy(xav_trap_label_p(tgt))):
                            return None
                        else:
                            return (fn_name + "@" + str(idx) + ": jcc target neither local nor known trap: " + str(tgt))
                case 7 | 8:
                    if (not ((alen == 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))):
                        return (fn_name + "@" + str(idx) + ": invalid jmp label in op " + str(op))
                    else:
                        tgt = nth(1, ins)
                        k = xav_lbl_key(tgt)
                        if ((k in local_lbls) or (k in fn_entries) or (stringp(tgt) and al_truthy(xav_str_starts_with_p(tgt, "rt_")))):
                            return None
                        else:
                            return (fn_name + "@" + str(idx) + ": jmp target neither local nor valid fn entry/rt_*: " + str(tgt))
                case 9:
                    if (not ((alen == 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))):
                        return (fn_name + "@" + str(idx) + ": invalid call label")
                    else:
                        tgt = nth(1, ins)
                        k = xav_lbl_key(tgt)
                        if ((k in fn_entries) or (stringp(tgt) and al_truthy(xav_str_starts_with_p(tgt, "rt_")))):
                            return None
                        else:
                            return (fn_name + "@" + str(idx) + ": call target not a valid fn entry or rt_* helper: " + str(tgt))
                case 10 | 11 | 12 | 13 | 31 | 32 | 33 | 70:
                    if ((alen == 3) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_i32_ok_p(nth(2, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid alu/gs imm32 operand in op " + str(op))
                case 15 | 16:
                    if ((alen == 3) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_lbl_operand_ok_p(nth(2, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid rip-load operand in op " + str(op))
                case 17:
                    if ((alen == 3) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid mov-ripr operand")
                case 18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 | 138:
                    if ((alen == 2) and al_truthy(xav_reg_ok_p(nth(1, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid unary reg operand in op " + str(op))
                case 20:
                    if ((alen == 2) and al_truthy(xav_i32_ok_p(nth(1, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid push-i imm32")
                case 21 | 50 | 51 | 52 | 53 | 54 | 55 | 68 | 75 | 103 | 104 | 105:
                    if (alen == 1):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": unexpected operands on 0-arg op " + str(op))
                case 34 | 35 | 36:
                    if ((alen == 3) and al_truthy(xav_reg_ok_p(nth(1, ins))) and numberp(nth(2, ins)) and (nth(2, ins) >= 0) and (nth(2, ins) <= 63)):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": shift immediate out of 0..63 in op " + str(op))
                case 137:
                    if ((alen == 3) and al_truthy(xav_reg_ok_p(nth(1, ins))) and numberp(nth(2, ins)) and (nth(2, ins) >= 0) and (nth(2, ins) <= 31)):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": rotate immediate out of 0..31 in op 137")
                case 40 | 42 | 44 | 120:
                    if (not ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins))))):
                        return (fn_name + "@" + str(idx) + ": invalid SIB load regs in op " + str(op))
                    elif (nth(3, ins) == 4):
                        return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
                    else:
                        return None
                case 41 | 43 | 45:
                    if (not ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins))))):
                        return (fn_name + "@" + str(idx) + ": invalid SIB store regs in op " + str(op))
                    elif (nth(2, ins) == 4):
                        return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
                    else:
                        return None
                case 46:
                    if ((alen == 2) and numberp(nth(1, ins))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid quad-data")
                case 47:
                    if ((alen == 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid quad-label")
                case 48:
                    if ((alen == 2) and (stringp(nth(1, ins)) or (numberp(nth(1, ins)) and (nth(1, ins) >= 0)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid ascii pseudo")
                case 49:
                    if ((alen == 2) and numberp(nth(1, ins)) and (nth(1, ins) >= 0)):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid zero-bytes pseudo")
                case 71:
                    if ((alen == 3) and al_truthy(xav_i32_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid mov-gsr operand")
                case 76:
                    if ((alen == 4) and al_truthy(xav_valid_cc_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid cmovcc operand")
                case 77:
                    if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_i32_ok_p(nth(3, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid imul-rri operand")
                case 108 | 109 | 110 | 113 | 123 | 124 | 125 | 129 | 130 | 131:
                    if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins)))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid VEX yyy operand in op " + str(op))
                case 112:
                    if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and numberp(nth(3, ins)) and (nth(3, ins) >= 0) and (nth(3, ins) <= 255)):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": invalid vextractf128 operand/imm8")
                case _:
                    return (fn_name + "@" + str(idx) + ": unhandled opcode " + str(op))

# Recognize param-type-guard sublabel "<fn>_tg<digits>"
def xav_is_tg_sublabel_p(lbl):
    pos = string_find(lbl, "_tg", 0)
    if (pos < 0):
        return None
    else:
        after = al_wrap((pos + 3))
        n = al_len(lbl)
        return (xav_all_digits_p(lbl, after, n) if (after < n) else None)

# Top-level function boundary label (keeps ONLY cur-fn's own $u, _body, _ret, and _tgN inside owning fn!)
def xav_fn_start_label_p(lbl, cur_fn):
    if (not stringp(lbl)):
        return None
    elif ((not (cur_fn is None)) and ((lbl == (cur_fn + "$u")) or (lbl == (cur_fn + "_body")) or (lbl == (cur_fn + "_ret")) or al_truthy(xav_str_starts_with_p(lbl, (cur_fn + "_tg"))))):
        return None
    else:
        return (True if (lbl == "xa_init_program") else al_or(xav_str_starts_with_p(lbl, "xa_init_"), lambda: al_or(xav_str_starts_with_p(lbl, "xfn_"), lambda: al_or(xav_str_starts_with_p(lbl, "xfn:"), lambda: al_or(xav_str_starts_with_p(lbl, "xlam_"), lambda: (lbl == "_start"))))))

# Collect local label definitions in an instruction stream into a map
def xav_collect_labels_loop(insts, m):
    if (insts is None):
        return m
    else:
        ins = head(insts)
        if (pairp(ins) and numberp(head(ins)) and (head(ins) == 0) and pairp(tail(ins))):
            return xav_collect_labels_loop(tail(insts), map_put(m, xav_lbl_key(nth(1, ins)), True))
        else:
            return xav_collect_labels_loop(tail(insts), m)

# Collect ONLY valid callable function entry labels (top-level fn name + optional "$u" entry)
# Check whether a function's instruction list defines a specific label key (e.g. its $u entry).
def xav_fn_has_lbl_loop(insts, key):
    if (insts is None):
        return None
    else:
        ins = head(insts)
        if (pairp(ins) and numberp(head(ins)) and (head(ins) == 0) and pairp(tail(ins)) and (xav_lbl_key(nth(1, ins)) == key)):
            return True
        else:
            return xav_fn_has_lbl_loop(tail(insts), key)

# Record every callable function entry label and its optional $u unchecked entry in a lookup map.
def xav_collect_fn_entries_loop(fns, m):
    if (fns is None):
        return m
    else:
        ent = head(fns)
        fname = head(ent)
        finsts = tail(ent)
        m1 = map_put(m, xav_lbl_key(fname), True)
        ukey = xav_lbl_key((fname + "$u"))
        m2 = (map_put(m1, ukey, True) if al_truthy(xav_fn_has_lbl_loop(finsts, ukey)) else m1)
        return xav_collect_fn_entries_loop(tail(fns), m2)

# Split instruction stream into list of (cons fn-name fn-insts)
def xav_split_fns_loop(insts, cur_fn, cur_acc, out):
    if (insts is None):
        out2 = (out if (cur_fn is None) else cons(cons(cur_fn, reverse(cur_acc)), out))
        return reverse(out2)
    else:
        ins = head(insts)
        if (pairp(ins) and numberp(head(ins)) and (head(ins) == 0) and pairp(tail(ins)) and al_truthy(xav_fn_start_label_p(nth(1, ins), cur_fn))):
            lbl = nth(1, ins)
            out2 = (out if (cur_fn is None) else cons(cons(cur_fn, reverse(cur_acc)), out))
            return xav_split_fns_loop(tail(insts), lbl, [ins], out2)
        elif (cur_fn is None):
            if (pairp(ins) and numberp(head(ins)) and ((head(ins) == 50) or (head(ins) == 51))):
                return xav_split_fns_loop(tail(insts), cur_fn, cur_acc, out)
            else:
                return xav_split_fns_loop(tail(insts), "_anon", [ins], out)
        else:
            return xav_split_fns_loop(tail(insts), cur_fn, cons(ins, cur_acc), out)

# Partition a flat IR instruction stream into per-function (name . insts) entries.
def xav_split_fns(insts):
    return xav_split_fns_loop(insts, None, None, None)

# Pure alias trampoline: only labels / align + single unconditional jmp to an EXTERNAL fn entry or rt_*
def xav_alias_target_loop(insts, local_lbls, fn_entries, seen_jmp):
    if (insts is None):
        if (seen_jmp is None):
            return None
        else:
            k = xav_lbl_key(seen_jmp)
            if ((not (k in local_lbls)) and ((k in fn_entries) or (stringp(seen_jmp) and al_truthy(xav_str_starts_with_p(seen_jmp, "rt_"))))):
                return seen_jmp
            else:
                return None
    else:
        ins = head(insts)
        op = head(ins)
        if ((op == 0) or (op == 50) or (op == 51)):
            return xav_alias_target_loop(tail(insts), local_lbls, fn_entries, seen_jmp)
        elif ((seen_jmp is None) and ((op == 7) or (op == 8))):
            return xav_alias_target_loop(tail(insts), local_lbls, fn_entries, nth(1, ins))
        else:
            return None

# Pre-pass for H2: compute guaranteed minimum MV return count (1..4) per function
def xav_scan_fn_mv_loop(insts, local_lbls, prev2, prev1, min_ret, tail_cals, dead):
    if (insts is None):
        return cons(min_ret, tail_cals)
    else:
        ins = head(insts)
        op = (head(ins) if (pairp(ins) and numberp(head(ins))) else -1)
        if (op == 0):
            return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, None)
        elif al_truthy(dead):
            return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, True)
        elif ((op == 9) and pairp(tail(ins)) and al_truthy(xav_trap_label_p(nth(1, ins)))):
            return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, True)
        elif (op == 21):
            is_mv = ((not (prev1 is None)) and (pairp(prev1) and ((head(prev1) == 71) and ((xav_list_len(prev1) == 3) and ((nth(1, prev1) == 216) and ((nth(2, prev1) == 9) and ((not (prev2 is None)) and (pairp(prev2) and ((head(prev2) == 4) and ((xav_list_len(prev2) == 3) and ((nth(1, prev2) == 9) and (numberp(nth(2, prev2)) and (nth(2, prev2) >= 2)))))))))))))
            rv = ((lambda nv: (4 if (nv > 4) else nv))(nth(2, prev2)) if al_truthy(is_mv) else 1)
            mr2 = (rv if (rv < min_ret) else min_ret)
            return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, mr2, tail_cals, True)
        elif ((op == 7) or (op == 8)):
            tgt = (nth(1, ins) if pairp(tail(ins)) else None)
            k = ("" if (tgt is None) else xav_lbl_key(tgt))
            if ((tgt is None) or (k in local_lbls) or al_truthy(xav_trap_label_p(tgt))):
                return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, tail_cals, True)
            elif (stringp(tgt) and al_truthy(xav_str_starts_with_p(tgt, "rt_"))):
                return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, 1, tail_cals, True)
            else:
                return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, min_ret, cons(xav_norm_callee_fn(tgt), tail_cals), True)
        elif (op == 60):
            is_jtbl = (((((((((((xav_str_contains_p(nth(2, prev2), ".Lctbl_") if stringp(nth(2, prev2)) else None) if (nth(1, prev2) == nth(2, prev1)) else None) if (xav_list_len(prev2) == 3) else None) if (head(prev2) == 15) else None) if pairp(prev2) else None) if (not (prev2 is None)) else None) if (nth(1, prev1) == nth(1, ins)) else None) if (xav_list_len(prev1) == 4) else None) if (head(prev1) == 44) else None) if pairp(prev1) else None) if (not (prev1 is None)) else None)
            return xav_scan_fn_mv_loop(tail(insts), local_lbls, None, None, (min_ret if al_truthy(is_jtbl) else 1), tail_cals, True)
        else:
            return xav_scan_fn_mv_loop(tail(insts), local_lbls, prev1, ins, min_ret, tail_cals, None)

# Seed per-function minimum MV return counts and tail-call edges for the H2 MV fixed-point pass.
def xav_seed_mv_info_loop(fns, info, cur, names):
    if (fns is None):
        return [info, cur, reverse(names)]
    else:
        ent = head(fns)
        fname = head(ent)
        finsts = tail(ent)
        loc = xav_collect_labels_loop(finsts, {})
        res = xav_scan_fn_mv_loop(finsts, loc, None, None, 5, None, None)
        mr = head(res)
        tcs = tail(res)
        init_v = ((1 if (tcs is None) else 4) if (mr == 5) else mr)
        return xav_seed_mv_info_loop(tail(fns), map_put(info, fname, res), map_put(cur, fname, init_v), cons(fname, names))

# Lower a function's guaranteed MV return count by the minimum across all of its tail callees.
def xav_min_tail_mv_loop(tcs, cur, acc):
    if (tcs is None):
        return acc
    else:
        h = cur.get(head(tcs))
        tv = (1 if (h is None) else h)
        acc2 = (tv if (tv < acc) else acc)
        return xav_min_tail_mv_loop(tail(tcs), cur, acc2)

# Run one relaxation pass propagating minimum MV return counts across interprocedural tail calls.
def xav_mv_fixpt_pass(names, info, cur, changed):
    if (names is None):
        return (cur, changed)
    else:
        fn = head(names)
        v0 = cur.get(fn)
        tcs = tail(info.get(fn))
        v1 = xav_min_tail_mv_loop(tcs, cur, v0)
        if (v1 < v0):
            return xav_mv_fixpt_pass(tail(names), info, map_put(cur, fn, v1), True)
        else:
            return xav_mv_fixpt_pass(tail(names), info, cur, changed)

# Iterate MV return-count relaxation until fixed point or iteration cap.
def xav_mv_fixpt_loop(names, info, cur, iters):
    if (iters <= 0):
        return cur
    else:
        cur2, ch = xav_mv_fixpt_pass(names, info, cur, None)
        if (ch is None):
            return cur2
        else:
            return xav_mv_fixpt_loop(names, info, cur2, al_wrap((iters - 1)))

# Compute each function's statically guaranteed minimum MV return count (1..4) for Analysis 5.
def xav_compute_fn_mv_min(all_fns):
    seeded = xav_seed_mv_info_loop(all_fns, {}, {}, None)
    info = nth(0, seeded)
    cur0 = nth(1, seeded)
    names = nth(2, seeded)
    return xav_mv_fixpt_loop(names, info, cur0, 12)

# Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
# Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
def xav_is_term_inst_p(ins):
    op = head(ins)
    return (True if (op == 5) else (True if (op == 6) else (True if (op == 7) else (True if (op == 8) else (True if (op == 21) else (True if (op == 60) else (xav_trap_label_p(nth(1, ins)) if (op == 9) else None)))))))

# Index a function's instructions by offset, mapping labels and marking basic-block leader indices.
def xav_index_fn_loop(insts, idx, imap, l2i, llist, bstarts):
    if (insts is None):
        return [idx, imap, l2i, reverse(llist), bstarts]
    else:
        ins = head(insts)
        op = head(ins)
        imap2 = map_put(imap, idx, ins)
        bs1 = (map_put(bstarts, 0, True) if (idx == 0) else bstarts)
        is_lbl = (op == 0)
        l2i2 = (map_put(l2i, xav_lbl_key(nth(1, ins)), idx) if al_truthy(is_lbl) else l2i)
        llist2 = (cons(nth(1, ins), llist) if al_truthy(is_lbl) else llist)
        bs2 = (map_put(bs1, idx, True) if al_truthy(is_lbl) else bs1)
        bs3 = (map_put(bs2, al_wrap((idx + 1)), True) if (al_truthy(xav_is_term_inst_p(ins)) and (not (tail(insts) is None))) else bs2)
        return xav_index_fn_loop(tail(insts), al_wrap((idx + 1)), imap2, l2i2, llist2, bs3)

# Build basic blocks from bstarts over 0..n-1
# Returns (list nb bmap idx-to-blk) where bmap[b] = (list start end)
def xav_build_blocks_loop(idx, n, bstarts, cur_start, nb, bmap, i2b):
    if (idx >= n):
        if (cur_start < n):
            return [al_wrap((nb + 1)), map_put(bmap, nb, [cur_start, n]), map_put(i2b, cur_start, nb)]
        else:
            return [nb, bmap, i2b]
    elif ((idx > cur_start) and (idx in bstarts)):
        return xav_build_blocks_loop(al_wrap((idx + 1)), n, bstarts, idx, al_wrap((nb + 1)), map_put(bmap, nb, [cur_start, idx]), map_put(i2b, cur_start, nb))
    else:
        return xav_build_blocks_loop(al_wrap((idx + 1)), n, bstarts, cur_start, nb, bmap, i2b)

# Map every label key in l2i to its block id
def xav_map_lbls_to_blks(ks, l2i, i2b, out):
    if (ks is None):
        return out
    else:
        k = head(ks)
        idx = l2i.get(k)
        blk = i2b.get(idx)
        return xav_map_lbls_to_blks(tail(ks), l2i, i2b, map_put(out, k, blk))

# Check if jmp-r at last-idx is a case jump-table dispatch:
# Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
# Returns jump-table label string or nil
def xav_jtbl_label_at(imap, start_idx, last_idx, dst_reg):
    if (al_wrap((last_idx - start_idx)) < 2):
        return None
    else:
        i1 = imap.get(al_wrap((last_idx - 1)))
        i2 = imap.get(al_wrap((last_idx - 2)))
        if ((head(i1) == 44) and (nth(1, i1) == dst_reg) and (head(i2) == 15) and (nth(1, i2) == nth(2, i1)) and stringp(nth(2, i2)) and al_truthy(xav_str_contains_p(nth(2, i2), ".Lctbl_"))):
            return nth(2, i2)
        else:
            return None

# Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
def xav_collect_jtbl_succs_loop(llist, arm_pfx, def_lbl, l2b, acc):
    if (llist is None):
        return acc
    else:
        lbl = head(llist)
        if (stringp(lbl) and (al_truthy(xav_str_starts_with_p(lbl, arm_pfx)) or (lbl == def_lbl))):
            b = l2b.get(xav_lbl_key(lbl))
            return xav_collect_jtbl_succs_loop(tail(llist), arm_pfx, def_lbl, l2b, cons(b, acc))
        else:
            return xav_collect_jtbl_succs_loop(tail(llist), arm_pfx, def_lbl, l2b, acc)

# Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
def xav_jtbl_succs(tlbl, llist, l2b):
    pos = string_find(tlbl, ".Lctbl_", 0)
    pfx = al_sub(tlbl, 0, pos)
    tid = al_sub(tlbl, al_wrap((pos + 7)), al_len(tlbl))
    arm_pfx = (pfx + ".Lcta_" + tid + "_")
    def_lbl = (pfx + ".Lctd_" + tid)
    return xav_collect_jtbl_succs_loop(llist, arm_pfx, def_lbl, l2b, None)

# Compute successors of block b: (values succs is-jtbl-p fall-err)
# Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
def xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name):
    br = bmap.get(b)
    s = nth(0, br)
    e = nth(1, br)
    last_idx = al_wrap((e - 1))
    ins = imap.get(last_idx)
    op = head(ins)
    has_fall = (al_wrap((b + 1)) < nb)
    fall = ([al_wrap((b + 1))] if al_truthy(has_fall) else None)
    if ((op == 7) or (op == 8)):
        k = xav_lbl_key(nth(1, ins))
        if (k in l2b):
            return ([l2b.get(k)], None, None)
        else:
            return (None, None, None)
    elif ((op == 5) or (op == 6)):
        if (not al_truthy(has_fall)):
            return (None, None, (fn_name + "@" + str(last_idx) + ": conditional branch falls off end of function without ret/jmp/trap"))
        else:
            k = xav_lbl_key(nth(2, ins))
            if (k in l2b):
                return (cons(l2b.get(k), fall), None, None)
            else:
                return (fall, None, None)
    elif (op == 21):
        return (None, None, None)
    elif (op == 60):
        tlbl = xav_jtbl_label_at(imap, s, last_idx, nth(1, ins))
        if (tlbl is None):
            return (None, None, None)
        else:
            js = xav_jtbl_succs(tlbl, llist, l2b)
            if (js is None):
                return (None, None, None)
            else:
                return (js, True, None)
    elif ((op == 9) and al_truthy(xav_trap_label_p(nth(1, ins)))):
        return (None, None, None)
    else:
        if (not al_truthy(has_fall)):
            return (None, None, (fn_name + "@" + str(last_idx) + ": control falls off end of function without ret/jmp/trap"))
        else:
            return (fall, None, None)

# Pack the 9 components of the unified CFG abstract state into a fixed-layout list.
def xav_mk_st(rsp, nslots, flags, r12c, r12b, vk, rslots, gcl, xcl):
    return [rsp, nslots, flags, r12c, r12b, vk, rslots, gcl, xcl]

# Initial reg-vkind: all 16 GPRs start tagged (1 = 0b01 -> 0x55555555 = 1431655765)
def xav_entry_state():
    return xav_mk_st(0, 0, 0, 4096, 0, 1431655765, {}, 0, 0)

# Test whether a bit is set in the abstract state's frame/provenance flags word.
def xav_flag_p(flags, bit):
    return (not ((flags & bit) == 0))

# Set a bit in the abstract state's frame/provenance flags word.
def xav_flag_set(flags, bit):
    return (flags | bit)

# Clear bit(s) in the 13-bit frame/provenance flags word.
def xav_flag_clr(flags, bit):
    return (flags & (bit ^ 8191))

# Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word.
def xav_vk_get(vk, r):
    return ((vk >> al_wrap((r << 1))) & 3)

# Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word.
def xav_vk_set(vk, r, v):
    sh = al_wrap((r << 1))
    clr = ((al_wrap((3 << sh)) ^ 4294967295) & 4294967295)
    return ((vk & clr) | al_wrap(((v & 3) << sh)))

# Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2)
def xav_vk_rank(v):
    match v:
        case 1:
            return 0
        case 3:
            return 1
        case 0:
            return 2
        case _:
            return 3

# Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw).
def xav_vk_join1(a, b):
    if (a == b):
        return a
    elif (xav_vk_rank(a) >= xav_vk_rank(b)):
        return a
    else:
        return b

# Pointwise-join packed 2-bit value kinds across all 16 GPRs at a CFG merge.
def xav_vk_join_loop(v1, v2, r, acc):
    if (r >= 16):
        return acc
    else:
        a = xav_vk_get(v1, r)
        b = xav_vk_get(v2, r)
        j = xav_vk_join1(a, b)
        return xav_vk_join_loop(v1, v2, al_wrap((r + 1)), (acc | al_wrap((j << al_wrap((r << 1))))))

# Join two packed 16-GPR value-kind words, short-circuiting when equal.
def xav_vk_join(v1, v2):
    if (v1 == v2):
        return v1
    else:
        return xav_vk_join_loop(v1, v2, 0, 0)

# Test exact equality of two CFG abstract states to detect worklist fixed-point convergence.
def xav_state_eq_p(s1, s2):
    return ((((((((xav_set_eq_p(nth(6, s1), nth(6, s2)) if (nth(8, s1) == nth(8, s2)) else None) if (nth(7, s1) == nth(7, s2)) else None) if (nth(5, s1) == nth(5, s2)) else None) if (nth(4, s1) == nth(4, s2)) else None) if (nth(3, s1) == nth(3, s2)) else None) if (nth(2, s1) == nth(2, s2)) else None) if (nth(1, s1) == nth(1, s2)) else None) if (nth(0, s1) == nth(0, s2)) else None)

# Merge two abstract states at a CFG join point.
# Structural frame bits (0..5, 9 = 575) and nslots MUST match EXACTLY across incoming edges!
# Returns (values ok-p merged-or-err)
def xav_state_merge(old, new, fn_name, blk):
    rsp1 = nth(0, old)
    rsp2 = nth(0, new)
    ns1 = nth(1, old)
    ns2 = nth(1, new)
    fl1 = nth(2, old)
    fl2 = nth(2, new)
    if (not (rsp1 == rsp2)):
        return (None, (fn_name + " blk#" + str(blk) + ": stack depth mismatch at merge (" + str(rsp1) + " vs " + str(rsp2) + ")"))
    elif (not ((fl1 & 575) == (fl2 & 575))):
        return (None, (fn_name + " blk#" + str(blk) + ": frame structural state mismatch at merge (" + str((fl1 & 575)) + " vs " + str((fl2 & 575)) + ")"))
    elif (al_truthy(xav_flag_p(fl1, 1)) and (not (ns1 == ns2))):
        return (None, (fn_name + " blk#" + str(blk) + ": frame nslots mismatch at merge (" + str(ns1) + " vs " + str(ns2) + ")"))
    else:
        struct_fl = (fl1 & 575)
        dirty_fl = ((fl1 | fl2) & 448)
        and_fl = ((fl1 & fl2) & 7168)
        mfl = (struct_fl | (dirty_fl | and_fl))
        mr12c = (nth(3, old) & nth(3, new))
        mr12b = (nth(4, old) & nth(4, new))
        mvk = xav_vk_join(nth(5, old), nth(5, new))
        mrslots = xav_map_union(nth(6, old), nth(6, new))
        mgcl = (nth(7, old) | nth(7, new))
        mxcl = (nth(8, old) | nth(8, new))
        return (True, xav_mk_st(rsp1, ns1, mfl, mr12c, mr12b, mvk, mrslots, mgcl, mxcl))

# Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction
def xav_inst_rw_masks(ins):
    op = head(ins)
    match op:
        case 0 | 5 | 6 | 7 | 8 | 20 | 21 | 46 | 47 | 48 | 49 | 50 | 51 | 75 | 105:
            return (0, 0, 0, 0)
        case 1:
            return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        case 2 | 14 | 38 | 135:
            return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        case 3 | 39 | 136:
            return ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), 0, 0, 0)
        case 4 | 15 | 16 | 70:
            return (0, xav_bit(nth(1, ins)), 0, 0)
        case 9:
            return (0, 0, 0, 0)
        case 10 | 13:
            return (xav_bit(nth(1, ins)), 0, 0, 0)
        case 11 | 12 | 31 | 32 | 33 | 34 | 35 | 36 | 61 | 62 | 137 | 138:
            b = xav_bit(nth(1, ins))
            return (b, b, 0, 0)
        case 17 | 71:
            return (xav_bit(nth(2, ins)), 0, 0, 0)
        case 18:
            return (xav_bit(nth(1, ins)), 0, 0, 0)
        case 19:
            return (0, xav_bit(nth(1, ins)), 0, 0)
        case 22 | 28:
            return ((xav_bit(nth(1, ins)) | xav_bit(nth(2, ins))), 0, 0, 0)
        case 24 | 27:
            d = nth(1, ins)
            s = nth(2, ins)
            if (d == s):
                return (0, xav_bit(d), 0, 0)
            else:
                return ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
        case 23 | 25 | 26 | 29 | 30 | 37:
            d = nth(1, ins)
            s = nth(2, ins)
            return ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
        case 40 | 42 | 44 | 120:
            return ((xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)), 0, 0)
        case 41 | 43 | 45:
            return ((xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), 0, 0, 0)
        case 52:
            return (1, 4, 0, 0)
        case 53:
            return (1, 2051, 0, 0)
        case 54 | 55:
            return (194, 194, 0, 0)
        case 56 | 69 | 78 | 139:
            return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        case 57 | 58 | 67:
            return ((xav_bit(nth(1, ins)) | 2), xav_bit(nth(1, ins)), 0, 0)
        case 59 | 60:
            return (xav_bit(nth(1, ins)), 0, 0, 0)
        case 63 | 64:
            return ((1 | xav_bit(nth(1, ins))), 5, 0, 0)
        case 65 | 66:
            return ((5 | xav_bit(nth(1, ins))), 5, 0, 0)
        case 68:
            return (0, 5, 0, 0)
        case 72 | 73:
            return ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(3, ins)), 0, 0)
        case 74:
            return ((1 | (xav_bit(nth(1, ins)) | xav_bit(nth(3, ins)))), 1, 0, 0)
        case 76:
            d = nth(2, ins)
            s = nth(3, ins)
            return ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
        case 77:
            return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        case 79 | 92:
            return (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
        case 80 | 84 | 93 | 132:
            return (0, xav_bit(nth(1, ins)), xav_bit(nth(2, ins)), 0)
        case 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134:
            return (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
        case 82 | 83 | 85 | 86 | 87 | 88 | 89 | 99 | 100 | 101 | 102 | 118 | 119:
            d = nth(1, ins)
            s = nth(2, ins)
            return (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
        case 90 | 94 | 116 | 117 | 133:
            return (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
        case 91:
            return (0, 0, (xav_bit(nth(1, ins)) | xav_bit(nth(2, ins))), 0)
        case 96 | 98 | 107 | 115 | 122 | 128:
            return (xav_bit(nth(1, ins)), 0, xav_bit(nth(3, ins)), 0)
        case 103:
            return (3, 15, 0, 0)
        case 104:
            return (2, 5, 0, 0)
        case 108 | 109 | 123 | 124 | 129 | 130 | 131:
            return (0, 0, (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)))
        case 110 | 125:
            return (0, 0, (xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), xav_bit(nth(1, ins)))
        case 112:
            return (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
        case 113:
            d = nth(1, ins)
            s1 = nth(2, ins)
            s2 = nth(3, ins)
            if (s1 == s2):
                return (0, 0, 0, xav_bit(d))
            else:
                return (0, 0, (xav_bit(s1) | xav_bit(s2)), xav_bit(d))
        case _:
            return (0, 0, 0, 0)

# Find first set bit index in 16-bit mask (for diagnostic reporting)
def xav_first_bit_loop(mask, i):
    if (i >= 16):
        return -1
    elif (not ((mask & al_wrap((1 << i))) == 0)):
        return i
    else:
        return xav_first_bit_loop(mask, al_wrap((i + 1)))

# Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40]
def xav_is_gc_slot_p(framed, nslots, off):
    return (((nslots > 3) and ((off <= -40) and (off >= al_wrap((-8 * al_wrap((nslots + 1))))))) if al_truthy(framed) else None)

# Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask
def xav_align_down_8(x):
    return (x & -8)

# Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi)
def xav_taint_gc_loop(slot, end_slot, rslots):
    if (slot > end_slot):
        return rslots
    else:
        return xav_taint_gc_loop(al_wrap((slot + 8)), end_slot, map_put(rslots, slot, True))

# Clamp a stack write byte span to the GC-root window and taint every overlapped 8-byte GC slot.
def xav_taint_gc_range(lo, hi, gc_lo, rslots):
    alo = (lo if (lo > gc_lo) else gc_lo)
    ahi = (hi if (hi < -32) else -32)
    if (alo >= ahi):
        return rslots
    else:
        s0 = xav_align_down_8(alo)
        s1 = xav_align_down_8(al_wrap((ahi - 1)))
        return xav_taint_gc_loop(s0, s1, rslots)

# Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
#   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
#          5=flt/simd-store, 6=sib-load, 7=sib-store
def xav_mem_access_info(ins):
    op = head(ins)
    match op:
        case 2:
            return (1, nth(2, ins), nth(3, ins), 8)
        case 135:
            return (1, nth(2, ins), nth(3, ins), 4)
        case 136:
            return (4, nth(1, ins), nth(2, ins), 4)
        case 38:
            return (1, nth(2, ins), nth(3, ins), 1)
        case 81:
            return (2, nth(2, ins), nth(3, ins), 16)
        case 95:
            return (2, nth(2, ins), nth(3, ins), 8)
        case 97:
            return (2, nth(2, ins), nth(3, ins), 16)
        case 106:
            return (2, nth(2, ins), nth(3, ins), 32)
        case 111:
            return (2, nth(2, ins), nth(3, ins), 8)
        case 114:
            return (2, nth(2, ins), nth(3, ins), 4)
        case 121:
            return (2, nth(2, ins), nth(3, ins), 32)
        case 134:
            return (2, nth(2, ins), nth(3, ins), 16)
        case 126:
            return (2, nth(2, ins), nth(3, ins), 4)
        case 127:
            return (2, nth(2, ins), nth(3, ins), 32)
        case 3:
            return (3, nth(1, ins), nth(2, ins), 8)
        case 39:
            return (4, nth(1, ins), nth(2, ins), 1)
        case 72 | 73 | 74:
            return (4, nth(1, ins), nth(2, ins), 8)
        case 96:
            return (5, nth(1, ins), nth(2, ins), 8)
        case 98:
            return (5, nth(1, ins), nth(2, ins), 16)
        case 107:
            return (5, nth(1, ins), nth(2, ins), 32)
        case 115:
            return (5, nth(1, ins), nth(2, ins), 4)
        case 122:
            return (5, nth(1, ins), nth(2, ins), 32)
        case 128:
            return (5, nth(1, ins), nth(2, ins), 32)
        case 40:
            return (6, nth(2, ins), 0, 1)
        case 42:
            return (6, nth(2, ins), 0, 4)
        case 44:
            return (6, nth(2, ins), 0, 8)
        case 120:
            return (6, nth(2, ins), 0, 4)
        case 41:
            return (7, nth(1, ins), 0, 1)
        case 43:
            return (7, nth(1, ins), 0, 4)
        case 45:
            return (7, nth(1, ins), 0, 8)
        case _:
            return (0, 0, 0, 0)

# Check callee-saved (rbp/rbx/r14/r15) / r12 / r13 write rules and update dirty flags + r12 tracking
# Returns (values ok-p new-flags new-r12c new-r12b err-msg)
def xav_check_reg_writes(ins, wmask, rsp, framed, rbp_saved, flags, r12c, r12b, fn_name, idx):
    op = head(ins)
    if (not ((wmask & 8192) == 0)):
        return (None, flags, r12c, r12b, (fn_name + "@" + str(idx) + ": forbidden write to nursery limit reg r13"))
    else:
        w12 = (not ((wmask & 4096) == 0))
        r12_ok = (True if (not al_truthy(w12)) else (((op == 11) and ((nth(1, ins) == 12) and ((nth(2, ins) > 0) and ((nth(2, ins) & 7) == 0)))) or (((op == 14) and ((nth(1, ins) == 12) and ((nth(2, ins) == 12) and ((nth(3, ins) > 0) and ((nth(3, ins) & 7) == 0))))) or ((op == 1) and ((nth(1, ins) == 12) and (not ((r12b & xav_bit(nth(2, ins))) == 0)))))))
        if (not al_truthy(r12_ok)):
            return (None, flags, r12c, r12b, (fn_name + "@" + str(idx) + ": unauthorized write to nursery pointer r12"))
        else:
            w_rbp = (not ((wmask & 32) == 0))
            rbp_ok = (True if (not al_truthy(w_rbp)) else al_or((((((rbp_saved if (rsp == -8) else None) if (not al_truthy(framed)) else None) if (nth(2, ins) == 4) else None) if (nth(1, ins) == 5) else None) if (op == 1) else None), lambda: ((((rsp == -8) if al_truthy(rbp_saved) else None) if (nth(1, ins) == 5) else None) if (op == 19) else None)))
            if (not al_truthy(rbp_ok)):
                return (None, flags, r12c, r12b, (fn_name + "@" + str(idx) + ": unauthorized write to callee-saved frame pointer rbp"))
            else:
                w_cs = (wmask & 49160)
                if ((not al_truthy(framed)) and (not (w_cs == 0))):
                    return (None, flags, r12c, r12b, (fn_name + "@" + str(idx) + ": unframed path clobbers callee-saved reg " + xav_reg_name(xav_first_bit_loop(w_cs, 0))))
                else:
                    is_rest_rbx = ((((xav_flag_p(flags, 8) if (nth(3, ins) == -16) else None) if (nth(2, ins) == 5) else None) if (nth(1, ins) == 3) else None) if (op == 2) else None)
                    is_rest_r14 = ((((xav_flag_p(flags, 16) if (nth(3, ins) == -24) else None) if (nth(2, ins) == 5) else None) if (nth(1, ins) == 14) else None) if (op == 2) else None)
                    is_rest_r15 = ((((xav_flag_p(flags, 32) if (nth(3, ins) == -32) else None) if (nth(2, ins) == 5) else None) if (nth(1, ins) == 15) else None) if (op == 2) else None)
                    f1 = (xav_flag_clr(flags, 64) if al_truthy(is_rest_rbx) else (xav_flag_set(flags, 64) if (not ((wmask & 8) == 0)) else flags))
                    f2 = (xav_flag_clr(f1, 128) if al_truthy(is_rest_r14) else (xav_flag_set(f1, 128) if (not ((wmask & 16384) == 0)) else f1))
                    f3 = (xav_flag_clr(f2, 256) if al_truthy(is_rest_r15) else (xav_flag_set(f2, 256) if (not ((wmask & 32768) == 0)) else f2))
                    f4a = (xav_flag_set(f3, 1024) if (((op == 4) and (nth(1, ins) == 10) and (nth(2, ins) == 1)) or ((op == 70) and (nth(1, ins) == 10) and (nth(2, ins) == 216))) else (xav_flag_clr(f3, 1024) if (not ((wmask & 1024) == 0)) else f3))
                    f4b = (xav_flag_set(f4a, 2048) if ((op == 1) and (nth(1, ins) == 10) and ((nth(2, ins) == 12) or ((nth(2, ins) == 0) and al_truthy(xav_flag_p(f4a, 4096))))) else (xav_flag_clr(f4a, 2048) if (not ((wmask & 1024) == 0)) else f4a))
                    f4 = (xav_flag_clr(f4b, 4096) if (not ((wmask & 1) == 0)) else f4b)
                    notw = ((wmask ^ 65535) & 65535)
                    c1 = (4096 if al_truthy(w12) else (lambda c0: ((c0 | xav_bit(nth(1, ins))) if ((op == 1) and (nth(2, ins) == 12)) else c0))(((r12c & notw) | 4096)))
                    b1 = (0 if al_truthy(w12) else (lambda b0: ((b0 | xav_bit(nth(1, ins))) if ((op == 14) and (nth(2, ins) == 12) and (nth(3, ins) > 0) and ((nth(3, ins) & 7) == 0)) else ((b0 | xav_bit(nth(1, ins))) if ((op == 11) and (nth(2, ins) > 0) and ((nth(2, ins) & 7) == 0) and ((not ((r12c & xav_bit(nth(1, ins))) == 0)) or (not ((r12b & xav_bit(nth(1, ins))) == 0)))) else b0)))((r12b & notw)))
                    return (True, f4, c1, b1, None)

# Downgrade any 'alloc stack markers to plain raw (t) across GC-capable calls (GC may move nursery!)
def xav_rslots_clear_alloc_loop(ks, src, dst):
    if (ks is None):
        return dst
    else:
        k = head(ks)
        return xav_rslots_clear_alloc_loop(tail(ks), src, (map_put(dst, k, True) if al_eq(src.get(k), sym("alloc")) else dst))

# Invalidate nursery-pointer 'alloc stack slot markers across GC-capable calls.
def xav_rslots_clear_alloc(rslots):
    if (al_len(rslots) == 0):
        return rslots
    else:
        return xav_rslots_clear_alloc_loop(map_keys(rslots), rslots, rslots)

# Check whether rslots contains any tainted offset inside GC-root window [-8*(nslots+1), -40]
def xav_rslots_has_gc_loop(ks, framed, nslots):
    if (ks is None):
        return None
    elif al_truthy(xav_is_gc_slot_p(framed, nslots, head(ks))):
        return True
    else:
        return xav_rslots_has_gc_loop(tail(ks), framed, nslots)

# Return true if any tainted raw/uninit slot currently lies within the active GC-root window.
def xav_rslots_has_gc_p(rslots, framed, nslots):
    if ((not al_truthy(framed)) or (nslots <= 3) or (al_len(rslots) == 0)):
        return None
    else:
        return xav_rslots_has_gc_loop(map_keys(rslots), framed, nslots)

# Update reg-vkind and raw-slots for a non-call instruction.
# raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
def xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, r10_alloc):
    op = head(ins)
    gc_lo = al_wrap((-8 * al_wrap((nslots + 1))))
    match op:
        case 38 | 40 | 42 | 56 | 69 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 139:
            return (xav_vk_set(vk, nth(1, ins), 2), rslots)
        case 53:
            return (xav_vk_set(vk, 0, 2), rslots)
        case 35 | 36:
            dst = nth(1, ins)
            cnt = nth(2, ins)
            is_pow2_mod = ((op == 35) and ((not (prev_ins is None)) and ((head(prev_ins) == 34) and ((nth(1, prev_ins) == dst) and ((nth(2, prev_ins) == cnt) and (xav_vk_get(prev_vk, dst) == 1))))))
            if (cnt == 0):
                return (vk, rslots)
            elif al_truthy(is_pow2_mod):
                return (xav_vk_set(vk, dst, 1), rslots)
            else:
                return (xav_vk_set(vk, dst, 2), rslots)
        case 58 | 67:
            return (xav_vk_set(vk, nth(1, ins), 2), rslots)
        case 34:
            dst = nth(1, ins)
            cnt = nth(2, ins)
            cur = xav_vk_get(vk, dst)
            k = (1 if (cnt == 3) else (2 if (cur == 2) else (1 if (cur == 1) else 3)))
            return (xav_vk_set(vk, dst, k), rslots)
        case 52:
            return (xav_vk_set(vk, 2, 2), rslots)
        case 65 | 66 | 68:
            return (xav_vk_set(xav_vk_set(vk, 0, 2), 2, 2), rslots)
        case 77:
            dst = nth(1, ins)
            src = nth(2, ins)
            imm = nth(3, ins)
            sk = xav_vk_get(vk, src)
            k = (1 if (imm == 8) else (2 if (sk == 2) else (1 if (sk == 1) else 3)))
            return (xav_vk_set(vk, dst, k), rslots)
        case 4:
            dst = nth(1, ins)
            imm = nth(2, ins)
            k = (1 if ((imm == 7) or ((imm % 8) == 0)) else 2)
            return (xav_vk_set(vk, dst, k), rslots)
        case 16:
            return (xav_vk_set(vk, nth(1, ins), 1), rslots)
        case 15:
            return (xav_vk_set(vk, nth(1, ins), 3), rslots)
        case 14:
            dst = nth(1, ins)
            base = nth(2, ins)
            disp = nth(3, ins)
            lo = (disp & 7)
            bk = xav_vk_get(vk, base)
            k = (1 if ((base == 12) and (not (lo == 0))) else (2 if ((base == 12) and (lo == 0)) else (1 if ((base == 10) and (not (lo == 0)) and al_truthy(r10_alloc)) else (2 if (bk == 2) else (1 if ((bk == 1) and (lo == 0)) else 3)))))
            return (xav_vk_set(vk, dst, k), rslots)
        case 1:
            return (xav_vk_set(vk, nth(1, ins), xav_vk_get(vk, nth(2, ins))), rslots)
        case 2:
            dst = nth(1, ins)
            base = nth(2, ins)
            off = nth(3, ins)
            if (al_truthy(framed) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                if (((roff & 7) == 0) and (roff <= -40)):
                    return (xav_vk_set(vk, dst, (2 if (roff in rslots) else (1 if al_truthy(xav_is_gc_slot_p(framed, nslots, roff)) else 3))), rslots)
                else:
                    return (xav_vk_set(vk, dst, 3), rslots)
            else:
                return (xav_vk_set(vk, dst, 3), rslots)
        case 3:
            base = nth(1, ins)
            off = nth(2, ins)
            src = nth(3, ins)
            if (al_truthy(framed) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                if (((roff & 7) == 0) and (roff <= -40)):
                    sk = xav_vk_get(vk, src)
                    if ((sk == 2) or (sk == 0)):
                        return (vk, map_put(rslots, roff, True))
                    else:
                        return (vk, (map_del(rslots, roff) if (roff in rslots) else rslots))
                elif (nslots > 3):
                    return (vk, xav_taint_gc_range(roff, al_wrap((roff + 8)), gc_lo, rslots))
                else:
                    return (vk, rslots)
            else:
                return (vk, rslots)
        case 39 | 136:
            base = nth(1, ins)
            off = nth(2, ins)
            width = (4 if (op == 136) else 1)
            if (al_truthy(framed) and (nslots > 3) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                return (vk, xav_taint_gc_range(roff, al_wrap((roff + width)), gc_lo, rslots))
            else:
                return (vk, rslots)
        case 72 | 73 | 74:
            base = nth(1, ins)
            off = nth(2, ins)
            d = (0 if (op == 74) else nth(3, ins))
            nrslots = ((lambda roff: xav_taint_gc_range(roff, al_wrap((roff + 8)), gc_lo, rslots))((off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))) if (al_truthy(framed) and (nslots > 3) and ((base == 5) or (base == 4))) else rslots)
            return (xav_vk_set(vk, d, 3), nrslots)
        case 11 | 12 | 32 | 33:
            dst = nth(1, ins)
            imm = nth(2, ins)
            cur = xav_vk_get(vk, dst)
            k = (2 if (cur == 2) else (cur if ((imm & 7) == 0) else 3))
            return (xav_vk_set(vk, dst, k), rslots)
        case 31:
            dst = nth(1, ins)
            imm = nth(2, ins)
            cur = xav_vk_get(vk, dst)
            k = (1 if ((imm & 7) == 0) else (2 if (cur == 2) else 3))
            return (xav_vk_set(vk, dst, k), rslots)
        case 24 | 27:
            d = nth(1, ins)
            s = nth(2, ins)
            if (d == s):
                return (xav_vk_set(vk, d, 1), rslots)
            else:
                dk = xav_vk_get(vk, d)
                sk = xav_vk_get(vk, s)
                return (xav_vk_set(vk, d, (2 if ((dk == 2) or (sk == 2)) else (1 if ((dk == 1) and (sk == 1)) else 3))), rslots)
        case 23 | 25 | 26 | 29 | 30:
            d = nth(1, ins)
            s = nth(2, ins)
            dk = xav_vk_get(vk, d)
            sk = xav_vk_get(vk, s)
            return (xav_vk_set(vk, d, (2 if ((dk == 2) or (sk == 2)) else (1 if ((dk == 1) and (sk == 1)) else 3))), rslots)
        case 37:
            d = nth(1, ins)
            s = nth(2, ins)
            dk = xav_vk_get(vk, d)
            sk = xav_vk_get(vk, s)
            is_fx_mul = (((al_or(((lambda pk: (((pk == 1) or (pk == 3)) and ((sk == 1) or (sk == 3))))(xav_vk_get(prev_vk, d)) if (nth(1, prev_ins) == d) else None), lambda: ((lambda pk: (((pk == 1) or (pk == 3)) and ((dk == 1) or (dk == 3))))(xav_vk_get(prev_vk, s)) if (nth(1, prev_ins) == s) else None)) if (nth(2, prev_ins) == 3) else None) if (head(prev_ins) == 36) else None) if (not (prev_ins is None)) else None)
            return (xav_vk_set(vk, d, (1 if al_truthy(is_fx_mul) else (2 if ((dk == 2) or (sk == 2)) else (1 if ((dk == 1) and (sk == 1)) else 3)))), rslots)
        case 57 | 61 | 62:
            d = nth(1, ins)
            dk = xav_vk_get(vk, d)
            k = (2 if (dk == 2) else (1 if (((op == 57) or (op == 61)) and (dk == 1)) else 3))
            return (xav_vk_set(vk, d, k), rslots)
        case 44:
            return (xav_vk_set(vk, nth(1, ins), 3), rslots)
        case 19:
            return (xav_vk_set(vk, nth(1, ins), 3), rslots)
        case 70:
            dst = nth(1, ins)
            off = nth(2, ins)
            return (xav_vk_set(vk, dst, (1 if ((off >= 232) and (off <= 256)) else 3)), rslots)
        case 76:
            d = nth(2, ins)
            s = nth(3, ins)
            return (xav_vk_set(vk, d, xav_vk_join1(xav_vk_get(vk, d), xav_vk_get(vk, s))), rslots)
        case 63 | 64:
            r = nth(1, ins)
            k = (2 if ((xav_vk_get(vk, 0) == 2) or (xav_vk_get(vk, r) == 2)) else 3)
            return (xav_vk_set(xav_vk_set(vk, 0, k), 2, k), rslots)
        case 104:
            return (xav_vk_set(xav_vk_set(vk, 0, 3), 2, 3), rslots)
        case 103:
            return (xav_vk_set(xav_vk_set(xav_vk_set(xav_vk_set(vk, 0, 3), 1, 3), 2, 3), 3, 3), rslots)
        case _:
            return (vk, rslots)

# Detect mv-let guarded cmovge: r10-mv-cnt set AND exact (10 10 K) immediately before (76 "ge" dst src)
def xav_is_mv_guarded_cmov_p(prev_ins, ins, flags):
    return (((((((lambda k, src: (((k == 2) and (src == 2)) or (((k == 3) and (src == 1)) or ((k == 4) and (src == 8)))))(nth(2, prev_ins), nth(3, ins)) if (nth(1, ins) == "ge") else None) if (head(ins) == 76) else None) if (nth(1, prev_ins) == 10) else None) if (head(prev_ins) == 10) else None) if (not (prev_ins is None)) else None) if al_truthy(xav_flag_p(flags, 1024)) else None)

# Step a single instruction on abstract state st.
# Returns (values ok-p next-st err-msg)
def xav_step_inst(ins, prev_ins, prev_vk, st, fn_name, idx, is_jtbl_last, l2b, rt_tbls, fn_mv_min):
    op = head(ins)
    rsp = nth(0, st)
    nslots = nth(1, st)
    flags = nth(2, st)
    r12c = nth(3, st)
    r12b = nth(4, st)
    vk = nth(5, st)
    rslots = nth(6, st)
    gcl = nth(7, st)
    xcl = nth(8, st)
    framed = xav_flag_p(flags, 1)
    pro_done = xav_flag_p(flags, 2)
    rbp_saved = xav_flag_p(flags, 4)
    strict_noalloc = nth(0, rt_tbls)
    rmask, wmask, xrmask, xwmask = xav_inst_rw_masks(ins)
    eff_rmask = (xav_bit(nth(2, ins)) if al_truthy(xav_is_mv_guarded_cmov_p(prev_ins, ins, flags)) else rmask)
    bad_gpr = (gcl & eff_rmask)
    bad_xmm = (xcl & xrmask)
    if (not (bad_gpr == 0)):
        return (None, st, (fn_name + "@" + str(idx) + ": read of caller-saved GPR " + xav_reg_name(xav_first_bit_loop(bad_gpr, 0)) + " clobbered by prior call"))
    elif (not (bad_xmm == 0)):
        return (None, st, (fn_name + "@" + str(idx) + ": read of caller-saved xmm" + str(xav_first_bit_loop(bad_xmm, 0)) + " clobbered by prior call"))
    else:
        mkind, base, disp, width = xav_mem_access_info(ins)
        is_wr = ((mkind == 3) or ((mkind == 4) or (mkind == 5)))
        is_flt = (mkind == 5)
        is_sib_wr = (mkind == 7)
        is_bd = ((mkind >= 1) and (mkind <= 5))
        rbp_off = (disp if (base == 5) else al_wrap((al_wrap((rsp + 8)) + disp)))
        rbp_end = al_wrap((rbp_off + width))
        gc_lo = al_wrap((-8 * al_wrap((nslots + 1))))
        if (al_truthy(is_sib_wr) and ((base == 5) or (base == 4))):
            return (None, st, (fn_name + "@" + str(idx) + ": forbidden SIB store with stack/frame pointer base " + xav_reg_name(base)))
        elif (al_truthy(is_bd) and (not al_truthy(framed)) and (base == 4) and (disp < 0)):
            return (None, st, (fn_name + "@" + str(idx) + ": unframed stack access [rsp+" + str(disp) + "] below rsp"))
        elif (al_truthy(is_bd) and (not al_truthy(framed)) and al_truthy(is_wr) and (base == 4) and al_truthy(((al_wrap((al_wrap((rsp + disp)) + width)) > -8) if al_truthy(rbp_saved) else (al_wrap((al_wrap((rsp + disp)) + width)) > 0)))):
            return (None, st, (fn_name + "@" + str(idx) + ": unframed write [rsp+" + str(disp) + "] overlaps saved rbp or caller return address/frame"))
        elif (al_truthy(is_bd) and (not al_truthy(framed)) and al_truthy(is_wr) and (base == 5)):
            return (None, st, (fn_name + "@" + str(idx) + ": unframed write through caller frame pointer [rbp+" + str(disp) + "]"))
        elif (al_truthy(is_bd) and al_truthy(framed) and ((base == 5) or (base == 4)) and (rbp_off < al_wrap((rsp + 8)))):
            return (None, st, (fn_name + "@" + str(idx) + ": frame/stack access [" + xav_reg_name(base) + "+" + str(disp) + "] (rbp" + str(rbp_off) + ") below current rsp (min " + str(al_wrap((rsp + 8))) + ")"))
        elif (al_truthy(is_bd) and al_truthy(framed) and al_truthy(is_wr) and ((base == 5) or (base == 4)) and (rbp_end > -32)):
            return (None, st, (fn_name + "@" + str(idx) + ": write [" + xav_reg_name(base) + "+" + str(disp) + "] (width=" + str(width) + ", rbp" + str(rbp_off) + ".." + str(rbp_end) + ") overlaps protected frame slot [rbp-32..+inf)"))
        elif (al_truthy(is_bd) and al_truthy(framed) and al_truthy(is_flt) and ((base == 5) or (base == 4)) and (nslots > 3) and (rbp_off < -32) and (rbp_end > gc_lo)):
            return (None, st, (fn_name + "@" + str(idx) + ": unboxed float/SIMD write [" + xav_reg_name(base) + "+" + str(disp) + "] (width=" + str(width) + ") overlaps GC-root slots"))
        else:
            w_ok, fl_w, r12c_w, r12b_w, w_err = xav_check_reg_writes(ins, wmask, rsp, framed, rbp_saved, flags, r12c, r12b, fn_name, idx)
            if (w_ok is None):
                return (None, st, w_err)
            else:
                gcl1 = (gcl & ((wmask ^ 65535) & 65535))
                xcl1 = (xcl & ((xwmask ^ 65535) & 65535))
                if (op == 18):
                    r = nth(1, ins)
                    if ((r == 5) and (al_truthy(framed) or (not (rsp == 0)) or al_truthy(rbp_saved))):
                        return (None, st, (fn_name + "@" + str(idx) + ": non-canonical push rbp (must occur unframed at rsp_delta=0)"))
                    elif (al_truthy(framed) and (not al_truthy(pro_done)) and (rsp == -8)):
                        return (None, st, (fn_name + "@" + str(idx) + ": framed prologue must initialize [rbp-8] nslots via push-i"))
                    else:
                        nrsp = al_wrap((rsp - 8))
                        nfl = (xav_flag_set(fl_w, 4) if ((r == 5) and (not al_truthy(framed)) and (rsp == 0) and (not al_truthy(rbp_saved))) else (xav_flag_set(fl_w, 8) if (al_truthy(framed) and (not al_truthy(pro_done)) and (r == 3) and (rsp == -16)) else (xav_flag_set(fl_w, 16) if (al_truthy(framed) and (not al_truthy(pro_done)) and (r == 14) and (rsp == -24)) else (xav_flag_set(xav_flag_set(fl_w, 32), 2) if (al_truthy(framed) and (not al_truthy(pro_done)) and (r == 15) and (rsp == -32)) else fl_w))))
                        poff = al_wrap((nrsp + 8))
                        nrslots = ((lambda rk: (map_put(rslots, poff, sym("alloc")) if ((r == 10) and al_truthy(xav_flag_p(fl_w, 2048))) else (map_put(rslots, poff, True) if ((rk == 2) or (rk == 0)) else (map_del(rslots, poff) if (poff in rslots) else rslots))))(xav_vk_get(vk, r)) if (al_truthy(framed) and (poff <= -40)) else rslots)
                        return (True, xav_mk_st(nrsp, nslots, nfl, r12c_w, r12b_w, vk, nrslots, gcl1, xcl1), None)
                elif (op == 20):
                    imm = nth(1, ins)
                    nrsp = al_wrap((rsp - 8))
                    if (al_truthy(framed) and (not al_truthy(pro_done)) and (rsp == -8)):
                        if (imm < 0):
                            return (None, st, (fn_name + "@" + str(idx) + ": negative prologue nslots " + str(imm)))
                        else:
                            nfl = (xav_flag_set(fl_w, 512) if (imm == 0) else fl_w)
                            return (True, xav_mk_st(nrsp, imm, nfl, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                    else:
                        poff = al_wrap((nrsp + 8))
                        nrslots = (((map_del(rslots, poff) if (poff in rslots) else rslots) if ((imm == 7) or ((imm % 8) == 0)) else map_put(rslots, poff, True)) if al_truthy(xav_is_gc_slot_p(framed, nslots, poff)) else rslots)
                        return (True, xav_mk_st(nrsp, nslots, fl_w, r12c_w, r12b_w, vk, nrslots, gcl1, xcl1), None)
                elif (op == 19):
                    r = nth(1, ins)
                    nrsp = al_wrap((rsp + 8))
                    if (r == 4):
                        return (None, st, (fn_name + "@" + str(idx) + ": forbidden pop into rsp"))
                    elif (nrsp > 0):
                        return (None, st, (fn_name + "@" + str(idx) + ": pop underflow (rsp_delta > 0)"))
                    elif ((r == 5) and ((not al_truthy(rbp_saved)) or (not (rsp == -8)))):
                        return (None, st, (fn_name + "@" + str(idx) + ": non-canonical pop rbp"))
                    else:
                        poff = al_wrap((rsp + 8))
                        rtag = (rslots.get(poff) if (al_truthy(framed) and (poff <= -40)) else None)
                        nfl0 = (xav_flag_clr(fl_w, 63) if (r == 5) else fl_w)
                        nfl = (xav_flag_set(nfl0, 2048) if ((r == 10) and al_eq(rtag, sym("alloc"))) else nfl0)
                        pop_vk = (2 if (not (rtag is None)) else 3)
                        nrslots = (map_del(rslots, poff) if (al_truthy(framed) and (poff in rslots)) else rslots)
                        nvk = xav_vk_set(vk, r, pop_vk)
                        return (True, xav_mk_st(nrsp, nslots, nfl, r12c_w, r12b_w, nvk, nrslots, gcl1, xcl1), None)
                elif ((op == 1) and (nth(1, ins) == 5) and (nth(2, ins) == 4)):
                    return (True, xav_mk_st(rsp, nslots, xav_flag_set(fl_w, 1), r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                elif ((op == 1) and (nth(1, ins) == 4) and (nth(2, ins) == 5)):
                    if (not (al_truthy(framed) and al_truthy(rbp_saved))):
                        return (None, st, (fn_name + "@" + str(idx) + ": illegal mov rsp, rbp (requires framed & rbp-saved)"))
                    else:
                        nfl = xav_flag_clr(fl_w, 59)
                        return (True, xav_mk_st(-8, nslots, nfl, r12c_w, r12b_w, vk, {}, gcl1, xcl1), None)
                elif ((op == 12) and (nth(1, ins) == 4)):
                    k = nth(2, ins)
                    if (al_truthy(framed) and (not al_truthy(pro_done)) and (rsp == -8)):
                        return (None, st, (fn_name + "@" + str(idx) + ": framed prologue must initialize [rbp-8] nslots via push-i"))
                    elif ((k < 0) or (not ((k & 7) == 0))):
                        return (None, st, (fn_name + "@" + str(idx) + ": invalid sub rsp, " + str(k)))
                    else:
                        nrsp = al_wrap((rsp - k))
                        nrslots = (xav_taint_gc_range(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), gc_lo, rslots) if (al_truthy(framed) and (nslots > 3)) else rslots)
                        return (True, xav_mk_st(nrsp, nslots, fl_w, r12c_w, r12b_w, vk, nrslots, gcl1, xcl1), None)
                elif ((op == 11) and (nth(1, ins) == 4)):
                    k = nth(2, ins)
                    nrsp = al_wrap((rsp + k))
                    if ((k < 0) or (not ((k & 7) == 0)) or (nrsp > 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": invalid add rsp, " + str(k)))
                    else:
                        return (True, xav_mk_st(nrsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                elif ((op == 9) or (op == 59)):
                    tgt = (nth(1, ins) if (op == 9) else None)
                    if ((rsp > 0) or (not ((rsp & 7) == 0))):
                        return (None, st, (fn_name + "@" + str(idx) + ": unaligned/positive rsp_delta=" + str(rsp) + " at call"))
                    elif ((not (tgt is None)) and al_truthy(xav_trap_label_p(tgt))):
                        return (True, st, None)
                    elif ((al_truthy(framed) or al_truthy(rbp_saved)) and (not al_truthy(pro_done))):
                        return (None, st, (fn_name + "@" + str(idx) + ": call inside incomplete/torn-down frame prologue"))
                    else:
                        is_f64abi_tgt = (xav_str_ends_with_p(tgt, "$f64") if (not (tgt is None)) else None)
                        is_gc_call = ((not al_truthy(is_f64abi_tgt)) and ((tgt is None) or (not (tgt in strict_noalloc))))
                        if (al_truthy(is_gc_call) and (not al_truthy(framed))):
                            return (None, st, (fn_name + "@" + str(idx) + ": GC-capable call " + ("<indirect>" if (tgt is None) else tgt) + " inside unframed function"))
                        elif (al_truthy(is_gc_call) and al_truthy(framed) and (nslots > 0) and ((nslots < 3) or (rsp > al_wrap((-8 * al_wrap((nslots + 2))))))):
                            return (None, st, (fn_name + "@" + str(idx) + ": frame nslots=" + str(nslots) + " exceeds allocated stack rsp_delta=" + str(rsp) + " at GC call " + ("<indirect>" if (tgt is None) else tgt)))
                        elif (al_truthy(is_gc_call) and al_truthy(framed) and (nslots > 0) and al_truthy(xav_rslots_has_gc_p(rslots, framed, nslots))):
                            return (None, st, (fn_name + "@" + str(idx) + ": raw/uninit value live in GC-root slot at GC call " + ("<indirect>" if (tgt is None) else tgt)))
                        elif (al_truthy(is_gc_call) and al_truthy(framed) and (nslots > 0) and ((xav_vk_get(vk, 3) == 2) or (xav_vk_get(vk, 14) == 2) or (xav_vk_get(vk, 15) == 2))):
                            return (None, st, (fn_name + "@" + str(idx) + ": raw unboxed value live in callee-saved GC root at GC call " + ("<indirect>" if (tgt is None) else tgt)))
                        else:
                            gset, gclr, xset, xclr = xav_call_clobber_masks(tgt, rt_tbls, fn_mv_min)
                            ngcl = ((gcl1 | gset) & ((gclr ^ 65535) & 65535))
                            nxcl = ((xcl1 | xset) & ((xclr ^ 65535) & 65535))
                            nfl0 = xav_flag_clr(fl_w, 7168)
                            nfl = (xav_flag_set(nfl0, 4096) if (tgt == "rt_alloc") else nfl0)
                            ret_vk = (2 if (al_truthy(is_f64abi_tgt) or (tgt == "rt_val_to_i64") or (tgt == "rt_alloc")) else 1)
                            vk1 = xav_vk_set(vk, 0, ret_vk)
                            is_user_call = ((not al_truthy(is_f64abi_tgt)) and ((tgt is None) or ((tgt == "rt_call_clo") or ((tgt == "rt_b_apply") or (not al_truthy(xav_str_starts_with_p(tgt, "rt_")))))))
                            vk2 = (xav_vk_set(xav_vk_set(xav_vk_set(vk1, 2, 1), 1, 1), 8, 1) if al_truthy(is_user_call) else vk1)
                            nr12c = (4096 if al_truthy(is_gc_call) else ((r12c_w & 53256) | 4096))
                            nr12b = (0 if al_truthy(is_gc_call) else (r12b_w & 53256))
                            nrslots = (xav_rslots_clear_alloc(rslots) if al_truthy(is_gc_call) else rslots)
                            return (True, xav_mk_st(rsp, nslots, nfl, nr12c, nr12b, vk2, nrslots, ngcl, nxcl), None)
                elif (op == 21):
                    if (not (rsp == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": ret with non-zero rsp_delta=" + str(rsp)))
                    elif al_truthy(xav_flag_p(fl_w, 4)):
                        return (None, st, (fn_name + "@" + str(idx) + ": ret with saved rbp not popped"))
                    elif (not ((fl_w & 448) == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": ret with dirty callee-saved reg not restored"))
                    elif (al_truthy(xav_str_ends_with_p(fn_name, "$f64")) and (not ((xcl1 & 1) == 0))):
                        return (None, st, (fn_name + "@" + str(idx) + ": ret from $f64 with clobbered xmm0"))
                    elif ((not al_truthy(xav_str_ends_with_p(fn_name, "$f64"))) and (not ((gcl1 & 1) == 0))):
                        return (None, st, (fn_name + "@" + str(idx) + ": ret with clobbered rax"))
                    else:
                        return (True, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                elif ((op == 7) or (op == 8)):
                    tgt = nth(1, ins)
                    if ((xav_lbl_key(tgt) in l2b) or al_truthy(xav_trap_label_p(tgt))):
                        return (True, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                    elif (not (rsp == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": tail jmp to " + str(tgt) + " with non-zero rsp_delta=" + str(rsp)))
                    elif al_truthy(xav_flag_p(fl_w, 4)):
                        return (None, st, (fn_name + "@" + str(idx) + ": tail jmp to " + str(tgt) + " with saved rbp not popped"))
                    elif (not ((fl_w & 448) == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": tail jmp to " + str(tgt) + " with dirty callee-saved reg not restored"))
                    else:
                        return (True, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                elif (op == 60):
                    if al_truthy(is_jtbl_last):
                        return (True, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                    elif (not (rsp == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": indirect tail jmp-r with non-zero rsp_delta=" + str(rsp)))
                    elif al_truthy(xav_flag_p(fl_w, 4)):
                        return (None, st, (fn_name + "@" + str(idx) + ": indirect tail jmp-r with saved rbp not popped"))
                    elif (not ((fl_w & 448) == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": indirect tail jmp-r with dirty callee-saved reg not restored"))
                    else:
                        return (True, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, vk, rslots, gcl1, xcl1), None)
                else:
                    if (not ((wmask & 16) == 0)):
                        return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to stack pointer rsp"))
                    else:
                        nvk, nrslots = xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, xav_flag_p(fl_w, 2048))
                        return (True, xav_mk_st(rsp, nslots, fl_w, r12c_w, r12b_w, nvk, nrslots, gcl1, xcl1), None)

# Execute all instructions in block b from start..end-1, collecting any catch-handler edges from lea-rip (15)
# Returns (values ok-p out-st catch-edges err-msg)
def xav_exec_block_loop(idx, end, imap, st, fn_name, is_jtbl, l2b, rt_tbls, fn_mv_min, catch_edges, prev_ins, prev_vk):
    if (idx >= end):
        return (True, st, catch_edges, None)
    else:
        ins = imap.get(idx)
        is_last = (idx == al_wrap((end - 1)))
        cur_vk = nth(5, st)
        ok, nst, err = xav_step_inst(ins, prev_ins, prev_vk, st, fn_name, idx, (is_jtbl if al_truthy(is_last) else None), l2b, rt_tbls, fn_mv_min)
        if (ok is None):
            return (None, st, catch_edges, err)
        else:
            ce2 = ((lambda hblk: (lambda hst: cons(cons(hblk, hst), catch_edges))(xav_mk_st(nth(0, nst), nth(1, nst), xav_flag_clr(nth(2, nst), 1024), 4096, 0, xav_vk_set(nth(5, nst), 0, 1), nth(6, nst), 4038, 65535)))(l2b.get(xav_lbl_key(nth(2, ins)))) if ((head(ins) == 15) and (xav_lbl_key(nth(2, ins)) in l2b)) else catch_edges)
            return xav_exec_block_loop(al_wrap((idx + 1)), end, imap, nst, fn_name, is_jtbl, l2b, rt_tbls, fn_mv_min, ce2, ins, cur_vk)

# Propagate state into a list of (blk . st) targets
# Returns (values ok-p new-in-states new-wl err-msg)
def xav_propagate_edges(edges, in_states, wl, fn_name):
    if (edges is None):
        return (True, in_states, wl, None)
    else:
        e = head(edges)
        tgt = head(e)
        st = tail(e)
        if (not (tgt in in_states)):
            return xav_propagate_edges(tail(edges), map_put(in_states, tgt, st), cons(tgt, wl), fn_name)
        else:
            prev = in_states.get(tgt)
            ok, merged = xav_state_merge(prev, st, fn_name, tgt)
            if (ok is None):
                return (None, in_states, wl, merged)
            elif al_truthy(xav_state_eq_p(prev, merged)):
                return xav_propagate_edges(tail(edges), in_states, wl, fn_name)
            else:
                return xav_propagate_edges(tail(edges), map_put(in_states, tgt, merged), cons(tgt, wl), fn_name)

# Pair a block's outgoing abstract state with each CFG successor block for edge propagation.
def xav_pair_succs(succs, st, acc):
    if (succs is None):
        return acc
    else:
        return xav_pair_succs(tail(succs), st, cons(cons(head(succs), st), acc))

# Worklist fixed-point loop over CFG blocks
# Returns (values ok-p in-states fn-is-noalloc err-msg)
def xav_cfg_worklist(wl, in_states, nb, bmap, imap, llist, l2b, fn_name, rt_tbls, fn_mv_min, fn_noalloc):
    if (wl is None):
        return (True, in_states, fn_noalloc, None)
    else:
        b = head(wl)
        rem = tail(wl)
        st0 = in_states.get(b)
        br = bmap.get(b)
        s = nth(0, br)
        e = nth(1, br)
        succs, is_jtbl, fall_err = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
        if (not (fall_err is None)):
            return (None, in_states, fn_noalloc, fall_err)
        else:
            ok, out_st, catch_edges, err = xav_exec_block_loop(s, e, imap, st0, fn_name, is_jtbl, l2b, rt_tbls, fn_mv_min, None, None, nth(5, st0))
            if (ok is None):
                return (None, in_states, fn_noalloc, err)
            else:
                na2 = (fn_noalloc if al_truthy(fn_noalloc) else xav_flag_p(nth(2, out_st), 512))
                all_edges = xav_pair_succs(succs, out_st, catch_edges)
                pok, in2, wl2, perr = xav_propagate_edges(all_edges, in_states, rem, fn_name)
                if (pok is None):
                    return (None, in2, na2, perr)
                else:
                    return xav_cfg_worklist(wl2, in2, nb, bmap, imap, llist, l2b, fn_name, rt_tbls, fn_mv_min, na2)

# Extract function metadata for Analysis 4c (noalloc call-graph soundness):
# is-noalloc is derived DIRECTLY from CFG state (fn-noalloc), never pattern-matched!
# Returns (list is-noalloc is-framed has-inline-alloc has-indirect callees)
def xav_scan_fn_summary_loop(idx, n, imap, l2b, bstarts, is_noalloc, is_framed, has_alloc, has_ind, callees):
    if (idx >= n):
        return [is_noalloc, is_framed, has_alloc, has_ind, callees]
    else:
        ins = imap.get(idx)
        op = head(ins)
        prev = (imap.get(al_wrap((idx - 1))) if ((idx > 0) and (not (idx in bstarts))) else None)
        fr2 = (True if ((op == 1) and (nth(1, ins) == 5) and (nth(2, ins) == 4)) else is_framed)
        alloc2 = (True if ((((op == 11) or (op == 12) or (op == 1) or (op == 14)) and (nth(1, ins) == 12)) or ((op == 9) and (nth(1, ins) == "rt_alloc"))) else has_alloc)
        ind2 = (True if (op == 59) else ((True if (xav_jtbl_label_at(imap, 0, idx, nth(1, ins)) is None) else has_ind) if (op == 60) else has_ind))
        is_vref0 = ((not (prev is None)) and ((head(prev) == 4) and ((nth(1, prev) == 6) and (nth(2, prev) == 0))))
        cal2 = ((lambda tgt0: (lambda tgt: (callees if al_truthy(xav_trap_label_p(tgt)) else cons(tgt, callees)))(("rt_b_vec_ref_idx0" if ((tgt0 == "rt_b_vec_ref") and al_truthy(is_vref0)) else tgt0)))(nth(1, ins)) if (op == 9) else ((lambda tgt0: (lambda tgt: (callees if ((xav_lbl_key(tgt) in l2b) or al_truthy(xav_trap_label_p(tgt))) else cons(tgt, callees)))(("rt_b_vec_ref_idx0" if ((tgt0 == "rt_b_vec_ref") and al_truthy(is_vref0)) else tgt0)))(nth(1, ins)) if ((op == 7) or (op == 8)) else callees))
        return xav_scan_fn_summary_loop(al_wrap((idx + 1)), n, imap, l2b, bstarts, is_noalloc, fr2, alloc2, ind2, cal2)

# Run Analysis 1 on every instruction of a function
def xav_check_fn_bounds_loop(idx, n, imap, fn_name, l2i, fn_entries):
    if (idx >= n):
        return None
    else:
        err = xav_check_inst_bounds(imap.get(idx), fn_name, idx, l2i, fn_entries)
        if (not (err is None)):
            return err
        else:
            return xav_check_fn_bounds_loop(al_wrap((idx + 1)), n, imap, fn_name, l2i, fn_entries)

# Verify a single function (Analyses 1, 2, 3, 4a/4b, 5) and return summary for 4c
# Returns (values ok-p summary-or-err inst-count)
def xav_verify_fn(fn_name, insts, fn_entries, rt_tbls, fn_mv_min):
    idxed = xav_index_fn_loop(insts, 0, {}, {}, None, {})
    n = nth(0, idxed)
    imap = nth(1, idxed)
    l2i = nth(2, idxed)
    llist = nth(3, idxed)
    bstarts = nth(4, idxed)
    b_err = xav_check_fn_bounds_loop(0, n, imap, fn_name, l2i, fn_entries)
    if (not (b_err is None)):
        return (None, b_err, n)
    else:
        alias_tgt = xav_alias_target_loop(insts, l2i, fn_entries, None)
        if (not (alias_tgt is None)):
            return (True, [None, None, None, None, [alias_tgt]], n)
        else:
            bres = xav_build_blocks_loop(0, n, bstarts, 0, 0, {}, {})
            nb = nth(0, bres)
            bmap = nth(1, bres)
            i2b = nth(2, bres)
            l2b = xav_map_lbls_to_blks(map_keys(l2i), l2i, i2b, {})
            est = xav_entry_state()
            u_key = xav_lbl_key((fn_name + "$u"))
            has_u = (u_key in l2b)
            u_blk = (l2b.get(u_key) if al_truthy(has_u) else -1)
            in0 = map_put({}, 0, est)
            in1 = (map_put(in0, u_blk, est) if (al_truthy(has_u) and (not (u_blk == 0))) else in0)
            wl0 = ([0, u_blk] if (al_truthy(has_u) and (not (u_blk == 0))) else [0])
            ok, _in_final, fn_noalloc, err = xav_cfg_worklist(wl0, in1, nb, bmap, imap, llist, l2b, fn_name, rt_tbls, fn_mv_min, None)
            if (ok is None):
                return (None, err, n)
            else:
                summ = xav_scan_fn_summary_loop(0, n, imap, l2b, bstarts, fn_noalloc, None, None, None, None)
                return (True, summ, n)

# BFS from a noalloc root function checking that no reachable callee allocates
# (sound rule: ONLY allow strictly non-allocating rt_* or provably idx==0 rt_b_vec_ref_idx0!)
def xav_noalloc_bfs(root, wl, vis, summaries, strict_noalloc):
    if (wl is None):
        return None
    else:
        cur = head(wl)
        rem = tail(wl)
        if (cur in vis):
            return xav_noalloc_bfs(root, rem, vis, summaries, strict_noalloc)
        else:
            vis2 = map_put(vis, cur, True)
            if al_truthy(xav_trap_label_p(cur)):
                return xav_noalloc_bfs(root, rem, vis2, summaries, strict_noalloc)
            elif (stringp(cur) and al_truthy(xav_str_starts_with_p(cur, "rt_"))):
                if ((cur in strict_noalloc) or (cur == "rt_b_vec_ref_idx0")):
                    return xav_noalloc_bfs(root, rem, vis2, summaries, strict_noalloc)
                else:
                    return (root + ": noalloc function transitively calls allocating runtime helper " + cur)
            else:
                fnk = xav_norm_callee_fn(cur)
                summ = summaries.get(fnk)
                if (summ is None):
                    return (root + ": noalloc function calls unknown/external symbol " + cur)
                else:
                    has_alloc = nth(2, summ)
                    has_ind = nth(3, summ)
                    callees = nth(4, summ)
                    if al_truthy(has_alloc):
                        return (root + ": noalloc function transitively performs inline allocation in " + fnk)
                    elif al_truthy(has_ind):
                        return (root + ": noalloc function transitively makes indirect call in " + fnk)
                    else:
                        return xav_noalloc_bfs(root, xav_rev_append(callees, rem), vis2, summaries, strict_noalloc)

# Analysis 4c driver: verify every noalloc and $f64-ABI function never transitively allocates.
def xav_check_all_noalloc_loop(fn_names, summaries, strict_noalloc):
    if (fn_names is None):
        return None
    else:
        fn = head(fn_names)
        summ = summaries.get(fn)
        if ((not (summ is None)) and (al_truthy(nth(0, summ)) or al_truthy(xav_str_ends_with_p(fn, "$f64")))):
            err = xav_noalloc_bfs(fn, [fn], {}, summaries, strict_noalloc)
            if (not (err is None)):
                return err
            else:
                return xav_check_all_noalloc_loop(tail(fn_names), summaries, strict_noalloc)
        else:
            return xav_check_all_noalloc_loop(tail(fn_names), summaries, strict_noalloc)

# Run intraprocedural Analyses 1..5 over every function in a module and accumulate call-graph summaries.
def xav_verify_fn_list_loop(fns, fn_entries, rt_tbls, fn_mv_min, summaries, fn_names, tot_insts):
    if (fns is None):
        return (True, summaries, reverse(fn_names), tot_insts, None)
    else:
        ent = head(fns)
        fname = head(ent)
        finsts = tail(ent)
        ok, res, cnt = xav_verify_fn(fname, finsts, fn_entries, rt_tbls, fn_mv_min)
        if (ok is None):
            return (None, summaries, fn_names, tot_insts, res)
        else:
            return xav_verify_fn_list_loop(tail(fns), fn_entries, rt_tbls, fn_mv_min, map_put(summaries, fname, res), cons(fname, fn_names), al_wrap((tot_insts + cnt)))

# Verify an already-parsed IR dump: (xa-ir-dump o2 std-insts user-insts)
# OR a raw list of instructions ((0 "xfn_...") ...)
# Returns (values ok-p msg fn-count inst-count)
def xav_verify_ir_forms(forms):
    if (forms is None):
        return (None, "empty IR input", 0, 0)
    else:
        f0 = head(forms)
        is_dump = (pairp(f0) and (symbolp(head(f0)) and (str(head(f0)) == "xa-ir-dump")))
        std_insts = (nth(2, f0) if al_truthy(is_dump) else None)
        usr_insts = (nth(3, f0) if al_truthy(is_dump) else forms)
        std_fns = xav_split_fns(std_insts)
        usr_fns = xav_split_fns(usr_insts)
        all_fns = xav_append_fast(std_fns, usr_fns)
        fn_entries = xav_collect_fn_entries_loop(all_fns, {})
        fn_mv_min = xav_compute_fn_mv_min(all_fns)
        rt_tbls = xav_make_rt_tables()
        if (all_fns is None):
            return (None, "no functions found in IR", 0, 0)
        else:
            ok, summaries, fn_names, tot_insts, err = xav_verify_fn_list_loop(all_fns, fn_entries, rt_tbls, fn_mv_min, {}, None, 0)
            if (ok is None):
                return (None, err, xav_list_len(all_fns), tot_insts)
            else:
                na_err = xav_check_all_noalloc_loop(fn_names, summaries, nth(0, rt_tbls))
                if (not (na_err is None)):
                    return (None, na_err, xav_list_len(all_fns), tot_insts)
                else:
                    return (True, "OK", xav_list_len(all_fns), tot_insts)

# Read, parse, and verify a dumped IR S-expression file.
# !caps: !fs-ro
def xav_verify_ir_file(ir_path):
    if (not al_truthy(xav_file_exists_p(ir_path))):
        return (None, ("IR file not found: " + ir_path), 0, 0)
    else:
        pres = xav_parse_sexps(read_file(ir_path))
        if (head(pres) is None):
            return (None, ("IR parse error in " + ir_path + ": " + tail(pres)), 0, 0)
        else:
            return xav_verify_ir_forms(tail(pres))

# Invoke the compiler to dump -O1 or -O2 IR for a .aln source file and verify the resulting dump.
# !caps: (!fs-ro !exec)
def xav_verify_lisp_opt(comp, lisp_path, td, tag, o2_p):
    ir_path = xav_path_join(td, (tag + ".ir"))
    fn_name = ("xa-dump-ir-sexp-o2-to" if al_truthy(o2_p) else "xa-dump-ir-sexp-to")
    ok_d, msg_d = xav_run_cmd([comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ir_path], ("dump-ir " + tag))
    if (ok_d is None):
        return (None, msg_d, 0, 0)
    else:
        return xav_verify_ir_file(ir_path)

# Format a single raw IR instruction as S-expression text (tail-recursive, zero-overhead)
# Escape quotes, backslashes, and newlines when serializing IR string operands.
def xav_esc_str_loop(s, i, n, acc):
    if (i >= n):
        return bytes_concat(cons("\"", reverse(cons("\"", acc))))
    else:
        cc = al_at(s, i)
        if (cc == 34):
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\\"", acc))
        elif (cc == 92):
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\\\", acc))
        elif (cc == 10):
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\n", acc))
        else:
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))

# Format a single IR operand atom as S-expression text.
def xav_fmt_atom(x):
    if stringp(x):
        return xav_esc_str_loop(x, 0, al_len(x), None)
    elif numberp(x):
        return str(x)
    elif (x is None):
        return "nil"
    elif al_eq(x, True):
        return "t"
    else:
        return str(x)

# Format one raw IR instruction list as a parenthesized S-expression line.
def xav_fmt_inst_args(xs, acc):
    if (xs is None):
        return bytes_concat(cons("(", reverse(cons(")\n", acc))))
    else:
        acc1 = (acc if (acc is None) else cons(" ", acc))
        return xav_fmt_inst_args(tail(xs), cons(xav_fmt_atom(head(xs)), acc1))

# Serialize a list of raw IR instructions into S-expression text for encoder testing.
def xav_fmt_ir_loop(insts, acc):
    if (insts is None):
        return bytes_concat(reverse(acc))
    else:
        return xav_fmt_ir_loop(tail(insts), cons(xav_fmt_inst_args(head(insts), None), acc))

# Exhaustive generator helpers (all 139 opcodes, tricky REX/ModRM/SIB/VEX edge cases!)
# Emit mov-rm, mov-mr, and lea-rm test cases across displacements for one base register.
def xav_gen_mov_rm_mr_disps(base, disps, acc):
    if (disps is None):
        return acc
    else:
        d = head(disps)
        __th_1 = acc
        __th_2 = cons([2, 0, base, d], __th_1)
        __th_3 = cons([2, 15, base, d], __th_2)
        __th_4 = cons([3, base, d, 0], __th_3)
        __th_5 = cons([3, base, d, 15], __th_4)
        __th_6 = cons([14, 8, base, d], __th_5)
        return xav_gen_mov_rm_mr_disps(base, tail(disps), __th_6)

# Sweep mov/lea memory encodings across all tricky base registers (rsp/rbp/r12/r13) and displacements.
def xav_gen_mov_mem_bases(bases, disps, acc):
    if (bases is None):
        return acc
    else:
        return xav_gen_mov_mem_bases(tail(bases), disps, xav_gen_mov_rm_mr_disps(head(bases), disps, acc))

# Generate mov-ri encoding tests across registers and 8/32/64-bit signed/unsigned immediate classes.
def xav_gen_mov_ri_imms(regs, imms, acc):
    if (regs is None):
        return acc
    else:
        return xav_gen_mov_ri_imms(tail(regs), imms, xav_gen_mov_ri_for_reg(head(regs), imms, acc))

# Emit mov-ri test instructions for one destination register over all immediate values.
def xav_gen_mov_ri_for_reg(r, imms, acc):
    if (imms is None):
        return acc
    else:
        return xav_gen_mov_ri_for_reg(r, tail(imms), cons([4, r, head(imms)], acc))

# Emit conditional jump instructions (short or near) across all 14 x86-64 condition codes.
def xav_gen_jcc_all(op, ccs, lbl, acc):
    if (ccs is None):
        return acc
    else:
        return xav_gen_jcc_all(op, tail(ccs), lbl, cons([op, head(ccs), lbl], acc))

# Emit low- and high-register cmovcc instructions across all 14 condition codes.
def xav_gen_cmov_all(ccs, acc):
    if (ccs is None):
        return acc
    else:
        cc = head(ccs)
        __th_1 = acc
        __th_2 = cons([76, cc, 0, 3], __th_1)
        __th_3 = cons([76, cc, 15, 8], __th_2)
        return xav_gen_cmov_all(tail(ccs), __th_3)

# Emit 1/4/8-byte SIB indexed load and store tests for one base register across valid index registers.
def xav_gen_sib_for_base(base, idxs, acc):
    if (idxs is None):
        return acc
    else:
        idx = head(idxs)
        __th_1 = acc
        __th_2 = cons([40, 0, base, idx], __th_1)
        __th_3 = cons([40, 15, base, idx], __th_2)
        __th_4 = cons([41, base, idx, 7], __th_3)
        __th_5 = cons([41, base, idx, 15], __th_4)
        __th_6 = cons([42, 0, base, idx], __th_5)
        __th_7 = cons([42, 12, base, idx], __th_6)
        __th_8 = cons([43, base, idx, 1], __th_7)
        __th_9 = cons([43, base, idx, 14], __th_8)
        __th_10 = cons([44, 0, base, idx], __th_9)
        __th_11 = cons([44, 13, base, idx], __th_10)
        __th_12 = cons([45, base, idx, 2], __th_11)
        __th_13 = cons([45, base, idx, 15], __th_12)
        return xav_gen_sib_for_base(base, tail(idxs), __th_13)

# Sweep all SIB indexed load/store opcodes (40..45) across tricky bases and non-rsp indices.
def xav_gen_sib_all(bases, idxs, acc):
    if (bases is None):
        return acc
    else:
        return xav_gen_sib_all(tail(bases), idxs, xav_gen_sib_for_base(head(bases), idxs, acc))

# Generate register-immediate ALU/shift encoder tests across opcodes, registers, and immediates.
def xav_gen_aluri_ops(ops, regs, imms, acc):
    if (ops is None):
        return acc
    else:
        return xav_gen_aluri_ops(tail(ops), regs, imms, xav_gen_aluri_regs(head(ops), regs, imms, acc))

# Emit register-immediate tests for one ALU opcode across a list of target registers.
def xav_gen_aluri_regs(op, regs, imms, acc):
    if (regs is None):
        return acc
    else:
        return xav_gen_aluri_regs(op, tail(regs), imms, xav_gen_aluri_imms(op, head(regs), imms, acc))

# Emit register-immediate tests for one opcode/register pair over all immediate classes.
def xav_gen_aluri_imms(op, r, imms, acc):
    if (imms is None):
        return acc
    else:
        return xav_gen_aluri_imms(op, r, tail(imms), cons([op, r, head(imms)], acc))

# Generate register-register encoder tests across a list of opcodes and register pairs.
def xav_gen_rr_ops(ops, pairs, acc):
    if (ops is None):
        return acc
    else:
        return xav_gen_rr_ops(tail(ops), pairs, xav_gen_rr_pairs(head(ops), pairs, acc))

# Emit one register-register opcode across low/high REX-boundary register pairs.
def xav_gen_rr_pairs(op, pairs, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        return xav_gen_rr_pairs(op, tail(pairs), cons([op, head(p), tail(p)], acc))

# Generate SSE2/AVX2/32-bit memory-operand encoder tests across registers, bases, and displacements.
def xav_gen_sse_mem(op, xregs, bases, disps, acc):
    if (xregs is None):
        return acc
    else:
        return xav_gen_sse_mem(op, tail(xregs), bases, disps, xav_gen_sse_mem_bases(op, head(xregs), bases, disps, acc))

# Sweep one SSE/AVX memory opcode for a fixed vector/GPR register across tricky base registers.
def xav_gen_sse_mem_bases(op, xr, bases, disps, acc):
    if (bases is None):
        return acc
    else:
        return xav_gen_sse_mem_bases(op, xr, tail(bases), disps, xav_gen_sse_mem_disps(op, xr, head(bases), disps, acc))

# Emit load or store memory-operand test instructions across displacements for one reg/base pair.
def xav_gen_sse_mem_disps(op, xr, base, disps, acc):
    if (disps is None):
        return acc
    else:
        d = head(disps)
        ins = ([op, base, d, xr] if ((op == 96) or (op == 98) or (op == 107) or (op == 136) or (op == 115) or (op == 122) or (op == 128)) else [op, xr, base, d])
        return xav_gen_sse_mem_disps(op, xr, base, tail(disps), cons(ins, acc))

# Emit k 1-byte push-rax instructions to step alignment offset before testing align16 padding.
def xav_push_rax_n(k, acc):
    if (k <= 0):
        return acc
    else:
        return xav_push_rax_n(al_wrap((k - 1)), cons([18, 0], acc))

# Loop over alignment shifts 1..15 to cover every multi-byte NOP length emitted by align16.
def xav_gen_align16_shifts_loop(k, acc):
    if (k > 15):
        return acc
    else:
        __th_1 = acc
        __th_2 = xav_push_rax_n(k, __th_1)
        __th_3 = cons([51], __th_2)
        return xav_gen_align16_shifts_loop(al_wrap((k + 1)), __th_3)

# Exercise all 15 16-byte alignment residues (testing all 7 NOP lengths 1..7 in xa-push-nops-raw!)
def xav_gen_align16_shifts(acc):
    return xav_gen_align16_shifts_loop(1, cons([51], acc))

# Cross product helpers for the R5 opcodes 140..150 and indexed-with-displacement forms:
# (xav-gen-cross op (list vals1 vals2 ...) acc) conses (op v1 v2 ...) for every combination.
# Extend every accumulated operand prefix tuple with each candidate value for Cartesian test generation.
def xav_cross_ext(prefixes, vals, acc):
    if (prefixes is None):
        return acc
    else:
        return xav_cross_ext(tail(prefixes), vals, xav_cross_ext_vals(head(prefixes), vals, acc))

# Append each value in a domain list onto a single operand prefix tuple.
def xav_cross_ext_vals(p, vals, acc):
    if (vals is None):
        return acc
    else:
        return xav_cross_ext_vals(p, tail(vals), cons(cons(head(vals), p), acc))

# Build the full Cartesian product of operand value lists for exhaustive encoder matrix tests.
def xav_cross_loop(prefixes, lists):
    if (lists is None):
        return prefixes
    else:
        return xav_cross_loop(xav_cross_ext(prefixes, head(lists), None), tail(lists))

# Prepend an opcode onto each generated operand tuple and push onto the IR accumulator.
def xav_cross_emit(op, tuples, acc):
    if (tuples is None):
        return acc
    else:
        return xav_cross_emit(op, tail(tuples), cons(cons(op, reverse(head(tuples))), acc))

# Emit instructions for the Cartesian product of operand lists under one opcode.
def xav_gen_cross(op, lists, acc):
    return xav_cross_emit(op, xav_cross_loop([None], lists), acc)

# Generate exhaustive encoder tests for R5 opcodes (140..145, 148, 150) and 5-operand displaced SIB ops.
def xav_gen_r5_ops(ccs, a0):
    regs16 = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
    dst = [0, 15]
    tb = [0, 3, 4, 5, 8, 12, 13, 15]
    ti = [0, 1, 5, 12, 13, 15]
    ds = [0, 1, -1, 127, -128, 128, -129, 65536, -65536]
    ids = [0, -128, 127, 128, -129, 70000]
    __th_1 = a0
    __th_2 = xav_gen_cross(140, [ccs, regs16], __th_1)
    __th_3 = xav_gen_cross(141, [regs16], __th_2)
    __th_4 = xav_gen_cross(142, [tb, ds, [-1, -2147483648, 0, 127, 2147483647]], __th_3)
    __th_5 = xav_gen_cross(143, [[0, 8, 15], tb, ds], __th_4)
    __th_6 = xav_gen_cross(144, [tb, ds, [0, 3, 4, 5, 8, 12, 15]], __th_5)
    __th_7 = xav_gen_cross(145, [[8, 16, 32], [0, 5, 8, 15], regs16], __th_6)
    __th_8 = xav_gen_cross(148, [dst, [0, 3, 4, 5, 12, 13], ti, [0, 1, 2, 3], ids], __th_7)
    __th_9 = xav_gen_cross(150, [[0, 8, 4096, 65496, 63424, 2147483647], [-1, -2147483648, 0, 2147483647, 7]], __th_8)
    __th_10 = xav_gen_cross(40, [dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], ids], __th_9)
    __th_11 = xav_gen_cross(41, [[0, 4, 5, 12, 13], [1, 5, 12, 15], dst, ids], __th_10)
    __th_12 = xav_gen_cross(42, [dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], ids], __th_11)
    __th_13 = xav_gen_cross(43, [[0, 4, 5, 12, 13], [1, 5, 12, 15], dst, ids], __th_12)
    __th_14 = xav_gen_cross(44, [dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], ids], __th_13)
    __th_15 = xav_gen_cross(45, [[0, 4, 5, 12, 13], [1, 5, 12, 15], dst, ids], __th_14)
    return xav_gen_cross(120, [dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], ids], __th_15)

# Build exhaustive executable IR covering ALL 109 executable opcodes (0..45, 51..113)
# plus the R5 opcodes 140..150 and indexed-with-displacement forms (40..45, 120, 148)
def xav_build_enc_code_ir():
    ccs = ["e", "ne", "l", "le", "g", "ge", "b", "be", "a", "ae", "o", "no", "s", "ns"]
    tricky_bases = [0, 3, 4, 5, 8, 12, 13, 15]
    tricky_idxs = [0, 1, 5, 12, 13, 15]
    disps = [0, 1, -1, 127, -128, 128, -129, 65536, -65536]
    movri_imms = [0, 1, -1, 127, -128, 128, 2147483647, -2147483648, 4294967295, -4294967296, 1152921504606846975, -1152921504606846976, -9223372036854775808]
    rr_pairs = [cons(0, 1), cons(3, 4), cons(5, 12), cons(8, 13), cons(14, 15), cons(15, 0)]
    x_pairs = [cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)]
    xregs = [0, 7, 8, 12, 15]
    m_bases = [0, 4, 5, 12, 13]
    m_disps = [0, 16, -16, 256]
    a = xav_push_insts(None, 0(".Lstart"), 0("_start"))
    a_2 = xav_gen_rr_pairs(1, rr_pairs, a)
    a_3 = xav_gen_mov_mem_bases(tricky_bases, disps, a_2)
    a_4 = xav_gen_mov_ri_imms([0, 3, 4, 5, 8, 12, 13, 15], movri_imms, a_3)
    a_5 = xav_gen_jcc_all(5, ccs, ".Lfar", a_4)
    a_6 = xav_push_insts(a_5, 7(".Lfar"))
    a_7 = xav_push_insts(a_6, 9(".Lfar"))
    a_8 = xav_push_insts(a_7, 0(".Lsh_bwd"))
    a_9 = xav_gen_jcc_all(6, ccs, ".Lsh_fwd", a_8)
    a_10 = xav_push_insts(a_9, 8(".Lsh_fwd"))
    a_11 = xav_push_insts(a_10, 6("e", ".Lsh_bwd"))
    a_12 = xav_push_insts(a_11, 8(".Lsh_bwd"))
    a_13 = xav_push_insts(a_12, 0(".Lsh_fwd"))
    a_14 = xav_gen_aluri_ops([10, 11, 12, 31, 32, 33], [0, 4, 5, 8, 12, 15], [0, 1, -1, 127, -128, 128, -1000, 100000], a_13)
    a_15 = xav_gen_aluri_regs(13, [0, 1, 3, 4, 5, 7, 8, 12, 15], [0, 7, 127, 128, 65535, -1], a_14)
    a_16 = xav_push_insts(a_15, 15(0, ".Lfar"), 15(12, ".Lfar"), 15(15, ".Lstart"))
    a_17 = xav_push_insts(a_16, 16(0, ".Lfar"), 16(13, ".Lfar"), 16(15, ".Lstart"))
    a_18 = xav_push_insts(a_17, 17(".Lfar", 0), 17(".Lfar", 12), 17(".Lstart", 15))
    a_19 = xav_push_insts(a_18, 18(0), 18(5), 18(8), 18(15))
    a_20 = xav_push_insts(a_19, 19(15), 19(8), 19(5), 19(0))
    a_21 = xav_push_insts(a_20, 20(0), 20(7), 20(-128), 20(127), 20(128), 20(100000), 20(-100000))
    a_22 = xav_gen_rr_ops([22, 23, 24, 25, 26, 27, 28, 29, 30, 37], rr_pairs, a_21)
    a_23 = xav_gen_aluri_ops([34, 35, 36], [0, 1, 8, 12, 15], [1, 3, 7, 31, 63], a_22)
    a_24 = xav_push_insts(a_23, 57(0), 57(12), 58(1), 58(15), 67(8), 67(13))
    a_25 = xav_push_insts(a_24, 38(0, 0, 0), 38(15, 4, 0), 38(8, 5, 0), 38(12, 12, 16), 38(13, 13, 128))
    a_26 = xav_push_insts(a_25, 39(0, 0, 0), 39(4, 0, 4), 39(5, 0, 7), 39(12, 16, 12), 39(13, 128, 15))
    a_27 = xav_gen_sib_all([0, 4, 5, 12, 13], tricky_idxs, a_26)
    a_28 = xav_gen_align16_shifts(a_27)
    a_29 = xav_push_insts(a_28, 52(), 53(), 54(), 55())
    a_30 = xav_gen_rr_pairs(56, rr_pairs, a_29)
    a_31 = xav_push_insts(a_30, 59(0), 59(11), 59(15), 60(2), 60(11), 60(12))
    a_32 = xav_push_insts(a_31, 61(0), 61(12), 62(3), 62(15), 63(1), 63(13), 64(2), 64(14), 65(6), 65(11), 66(7), 66(15))
    a_33 = xav_push_insts(a_32, 68(), 75())
    a_34 = xav_gen_rr_ops([69, 78, 139], rr_pairs, a_33)
    a_35 = xav_push_insts(a_34, 70(0, 0), 70(9, 224), 70(15, 65496), 71(0, 0), 71(216, 9), 71(65496, 15))
    a_36 = xav_push_insts(a_35, 72(3, 0, 0), 72(4, 8, 12), 72(13, 0, 15), 73(0, 0, 1), 73(12, 16, 14), 73(5, 0, 9), 74(3, 0, 2), 74(12, 128, 15), 74(13, 0, 8))
    a_37 = xav_gen_cmov_all(ccs, a_36)
    a_38 = xav_push_insts(a_37, 77(0, 3, 8), 77(8, 15, -128), 77(12, 13, 100000))
    a_39 = xav_gen_rr_ops([79, 80, 84, 92, 93], x_pairs, a_38)
    a_40 = xav_gen_sse_mem(81, xregs, m_bases, m_disps, a_39)
    a_41 = xav_gen_rr_ops([82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102], x_pairs, a_40)
    a_42 = xav_gen_sse_mem(95, xregs, m_bases, m_disps, a_41)
    a_43 = xav_gen_sse_mem(96, xregs, m_bases, m_disps, a_42)
    a_44 = xav_gen_sse_mem(97, xregs, m_bases, m_disps, a_43)
    a_45 = xav_gen_sse_mem(98, xregs, m_bases, m_disps, a_44)
    a_46 = xav_push_insts(a_45, 103(), 104(), 105())
    a_47 = xav_gen_sse_mem(106, xregs, m_bases, m_disps, a_46)
    a_48 = xav_gen_sse_mem(107, xregs, m_bases, m_disps, a_47)
    a_49 = xav_push_insts(a_48, 108(0, 7, 8), 108(8, 12, 15), 108(15, 0, 12))
    a_50 = xav_push_insts(a_49, 109(0, 7, 8), 109(12, 15, 0), 109(8, 8, 15))
    a_51 = xav_push_insts(a_50, 110(0, 7, 8), 110(8, 12, 15), 110(15, 8, 0))
    a_52 = xav_gen_sse_mem(111, xregs, m_bases, m_disps, a_51)
    a_53 = xav_push_insts(a_52, 112(0, 7, 0), 112(0, 7, 1), 112(8, 15, 0), 112(15, 12, 1))
    a_54 = xav_push_insts(a_53, 113(0, 0, 0), 113(8, 12, 15), 113(15, 15, 15))
    a_55 = xav_gen_sse_mem(114, xregs, m_bases, m_disps, a_54)
    a_56 = xav_gen_sse_mem(115, xregs, m_bases, m_disps, a_55)
    a_57 = xav_gen_rr_ops([116, 117, 118, 119, 132, 133], x_pairs, a_56)
    a_58 = xav_push_insts(a_57, 132(4, 0), 132(5, 8), 132(13, 15))
    a_59 = xav_push_insts(a_58, 120(0, 0, 1), 120(15, 4, 5), 120(8, 5, 12), 120(12, 12, 13), 120(14, 13, 15))
    a_60 = xav_gen_sse_mem(121, xregs, m_bases, m_disps, a_59)
    a_61 = xav_gen_sse_mem(134, xregs, m_bases, m_disps, a_60)
    a_62 = xav_gen_sse_mem(135, xregs, m_bases, m_disps, a_61)
    a_63 = xav_gen_sse_mem(136, xregs, m_bases, m_disps, a_62)
    a_64 = xav_gen_aluri_ops([137], [0, 1, 3, 8, 12, 15], [0, 1, 7, 13, 16, 31], a_63)
    a_65 = xav_push_insts(a_64, 138(0), 138(1), 138(3), 138(7), 138(8), 138(12), 138(15))
    a_66 = xav_gen_sse_mem(122, xregs, m_bases, m_disps, a_65)
    a_67 = xav_push_insts(a_66, 123(0, 7, 8), 123(8, 12, 15), 123(15, 0, 12))
    a_68 = xav_push_insts(a_67, 124(0, 7, 8), 124(12, 15, 0), 124(8, 8, 15))
    a_69 = xav_push_insts(a_68, 125(0, 7, 8), 125(8, 12, 15), 125(15, 8, 0))
    a_70 = xav_gen_sse_mem(126, xregs, m_bases, m_disps, a_69)
    a_71 = xav_gen_sse_mem(127, xregs, m_bases, m_disps, a_70)
    a_72 = xav_gen_sse_mem(128, xregs, m_bases, m_disps, a_71)
    a_73 = xav_push_insts(a_72, 129(0, 7, 8), 129(8, 12, 15), 129(15, 0, 12))
    a_74 = xav_push_insts(a_73, 130(0, 7, 8), 130(12, 15, 0), 130(8, 8, 15))
    a_75 = xav_push_insts(a_74, 131(0, 7, 8), 131(8, 12, 15), 131(15, 8, 0))
    a_76 = xav_gen_r5_ops(ccs, a_75)
    a_77 = xav_push_insts(a_76, 21(), 0(".Lfar"))
    return reverse(a_77)

# Build IR for xa-check-enc-sizes covering ALL 139 opcodes 0..138 (adds data pseudos 46..50!)
def xav_build_enc_all114_ir():
    return xav_append_fast(xav_build_enc_code_ir(), [[50], [46, 123456789], [47, "_start"], [48, "hello_alien"], [49, 13], [50], [51]])

# Collapse runs of spaces and tabs into single spaces for deterministic objdump comparison.
def xav_collapse_ws_loop(s, i, n, prev_sp, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        cc = al_at(s, i)
        if ((cc == 32) or (cc == 9)):
            if al_truthy(prev_sp):
                return xav_collapse_ws_loop(s, al_wrap((i + 1)), n, True, acc)
            else:
                return xav_collapse_ws_loop(s, al_wrap((i + 1)), n, True, cons(" ", acc))
        else:
            return xav_collapse_ws_loop(s, al_wrap((i + 1)), n, None, cons(bytes_byte(cc), acc))

# Trim and normalize internal horizontal whitespace in a disassembled instruction line.
def xav_collapse_ws(s):
    t1 = xav_trim(s)
    return xav_collapse_ws_loop(t1, 0, al_len(t1), None, None)

# Truncate a disassembly line at the first occurrence of a delimiter byte (e.g. '#' or '<').
def xav_strip_from_char(s, ch_byte):
    p = bytes_find_byte(s, 0, ch_byte)
    if (p < 0):
        return s
    else:
        return al_sub(s, 0, p)

# Extract the resolved hex target address from an objdump '# <hex>' RIP-relative comment.
def xav_extract_comment_addr(raw):
    h = bytes_find_byte(raw, 0, 35)
    if (h < 0):
        return None
    else:
        after = xav_trim(al_sub(raw, al_wrap((h + 1)), al_len(raw)))
        sp = bytes_find_byte(after, 0, 32)
        tok = (after if (sp < 0) else al_sub(after, 0, sp))
        return xav_parse_hex(tok)

# Strip objdump comments, symbol tags, extra whitespace, and redundant bare 'rex ' prefixes.
def xav_pre_clean_disasm(raw):
    s0 = xav_strip_from_char(raw, 35)
    s1 = xav_strip_from_char(s0, 60)
    s2 = xav_collapse_ws(s1)
    if al_truthy(xav_str_starts_with_p(s2, "rex ")):
        return al_sub(s2, 4, al_len(s2))
    else:
        return s2

# Replace [rip+...] / [rip-...] with exact resolved target index TGT#<idx> or offset OFF#<off>!
def xav_norm_rip_expr(s, rip_tgt, a2i, base_addr):
    p0 = string_find(s, "[rip+", 0)
    p = (p0 if (p0 >= 0) else string_find(s, "[rip-", 0))
    if (p < 0):
        return (True, s, None)
    else:
        rb = bytes_find_byte(s, p, 93)
        if (rb < 0):
            return (None, s, "malformed [rip...] operand")
        elif (rip_tgt is None):
            return (None, s, ("missing resolved target address for RIP-relative insn: " + s))
        else:
            rep = (("[rip->TGT#" + str(a2i.get(rip_tgt)) + "]") if (rip_tgt in a2i) else ("[rip->OFF#" + str((rip_tgt - base_addr)) + "]"))
            return (True, (al_sub(s, 0, p) + rep + al_sub(s, al_wrap((rb + 1)), al_len(s))), None)

# Canonicalize 32-bit GPR names to 64-bit names when comparing zero-extending mov-u32 encodings.
def xav_reg32_to_64(r):
    if (r == "eax"):
        return "rax"
    elif (r == "ecx"):
        return "rcx"
    elif (r == "edx"):
        return "rdx"
    elif (r == "ebx"):
        return "rbx"
    elif (r == "esp"):
        return "rsp"
    elif (r == "ebp"):
        return "rbp"
    elif (r == "esi"):
        return "rsi"
    elif (r == "edi"):
        return "rdi"
    elif (r == "r8d"):
        return "r8"
    elif (r == "r9d"):
        return "r9"
    elif (r == "r10d"):
        return "r10"
    elif (r == "r11d"):
        return "r11"
    elif (r == "r12d"):
        return "r12"
    elif (r == "r13d"):
        return "r13"
    elif (r == "r14d"):
        return "r14"
    elif (r == "r15d"):
        return "r15"
    else:
        return r

# Canonicalize 8-bit GPR names to 64-bit names when comparing short test-imm7 encodings.
def xav_reg8_to_64(r):
    if (r == "al"):
        return "rax"
    elif (r == "cl"):
        return "rcx"
    elif (r == "dl"):
        return "rdx"
    elif (r == "bl"):
        return "rbx"
    elif (r == "spl"):
        return "rsp"
    elif (r == "bpl"):
        return "rbp"
    elif (r == "sil"):
        return "rsi"
    elif (r == "dil"):
        return "rdi"
    elif (r == "r8b"):
        return "r8"
    elif (r == "r9b"):
        return "r9"
    elif (r == "r10b"):
        return "r10"
    elif (r == "r11b"):
        return "r11"
    elif (r == "r12b"):
        return "r12"
    elif (r == "r13b"):
        return "r13"
    elif (r == "r14b"):
        return "r14"
    elif (r == "r15b"):
        return "r15"
    else:
        return r

# Return true if a disassembled mnemonic is an x86-64 direct jump, call, or conditional branch.
def xav_is_branch_mnem_p(m):
    return ((m == "jmp") or ((m == "call") or ((m == "je") or ((m == "jne") or ((m == "jl") or ((m == "jle") or ((m == "jg") or ((m == "jge") or ((m == "jb") or ((m == "jbe") or ((m == "ja") or ((m == "jae") or ((m == "jo") or ((m == "jno") or ((m == "js") or (m == "jns"))))))))))))))))

# Tight NOP filter: match ONLY genuine NOP encodings (never arbitrary "data16 ..." instructions!)
def xav_is_nop_line_p(s):
    return (True if (s == "nop") else al_or(xav_str_starts_with_p(s, "nop "), lambda: al_or(xav_str_starts_with_p(s, "cs nop"), lambda: al_or(xav_str_starts_with_p(s, "data16 cs nop"), lambda: al_or(xav_str_starts_with_p(s, "data16 nop"), lambda: ((s == "data16 xchg ax,ax") or (s == "xchg ax,ax")))))))

# Canonicalize one objdump Intel-syntax instruction, resolving exact branch and RIP targets to indices.
def xav_norm_disasm_insn(raw, a2i, base_addr):
    rip_tgt = xav_extract_comment_addr(raw)
    s3 = xav_pre_clean_disasm(raw)
    s4 = (("mov " + al_sub(s3, 7, al_len(s3))) if al_truthy(xav_str_starts_with_p(s3, "movabs ")) else s3)
    ok_r, s5, err_r = xav_norm_rip_expr(s4, rip_tgt, a2i, base_addr)
    if (ok_r is None):
        return (None, s5, err_r)
    else:
        sp = bytes_find_byte(s5, 0, 32)
        if (sp < 0):
            return (True, s5, None)
        else:
            mnem = al_sub(s5, 0, sp)
            ops = al_sub(s5, al_wrap((sp + 1)), al_len(s5))
            cm = bytes_find_byte(ops, 0, 44)
            if (al_truthy(xav_is_branch_mnem_p(mnem)) and al_truthy(xav_all_hex_p((al_sub(ops, 2, al_len(ops)) if al_truthy(xav_str_starts_with_p(ops, "0x")) else ops)))):
                btgt = xav_parse_hex(ops)
                if ((not (btgt is None)) and (btgt in a2i)):
                    return (True, (mnem + " TGT#" + str(a2i.get(btgt))), None)
                else:
                    return (None, s5, ("branch/call target address " + ops + " does not land on an instruction boundary"))
            elif (((mnem == "shl") or (mnem == "shr") or (mnem == "sar") or (mnem == "ror")) and al_truthy(xav_str_ends_with_p(ops, ",1"))):
                return (True, (mnem + " " + al_sub(ops, 0, al_wrap((al_len(ops) - 2))) + ",0x1"), None)
            elif ((mnem == "mov") and (cm > 0)):
                lhs = al_sub(ops, 0, cm)
                rhs = al_sub(ops, al_wrap((cm + 1)), al_len(ops))
                if (al_truthy(xav_str_starts_with_p(rhs, "0x")) and (al_len(rhs) <= 10)):
                    return (True, ("mov " + xav_reg32_to_64(lhs) + "," + rhs), None)
                else:
                    return (True, s5, None)
            elif ((mnem == "test") and (cm > 0)):
                lhs = al_sub(ops, 0, cm)
                rhs = al_sub(ops, al_wrap((cm + 1)), al_len(ops))
                if al_truthy(xav_str_starts_with_p(rhs, "0x")):
                    v = xav_parse_hex(rhs)
                    if ((not (v is None)) and (v >= 0) and (v <= 127)):
                        return (True, ("test " + xav_reg8_to_64(lhs) + "," + rhs), None)
                    else:
                        return (True, s5, None)
                else:
                    return (True, s5, None)
            else:
                return (True, s5, None)

# Pass 1: collect (addr . body) for non-NOP insns, build addr->next-real-idx map, reject "(bad)"!
def xav_parse_objdump_p1(lines, cur_idx, base_addr, a2i, acc):
    if (lines is None):
        return (True, reverse(acc), a2i, base_addr, None)
    else:
        ln = head(lines)
        tab = bytes_find_byte(ln, 0, 9)
        if (tab < 0):
            return xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
        else:
            pfx = xav_trim(al_sub(ln, 0, tab))
            plen = al_len(pfx)
            if ((plen == 0) or (not (al_at(pfx, al_wrap((plen - 1))) == 58))):
                return xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
            else:
                addr = xav_parse_hex(al_sub(pfx, 0, al_wrap((plen - 1))))
                body = xav_trim(al_sub(ln, al_wrap((tab + 1)), al_len(ln)))
                if ((addr is None) or (al_len(body) == 0)):
                    return xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
                elif al_truthy(xav_str_contains_p(body, "(bad)")):
                    return (None, None, a2i, base_addr, ("illegal/bad x86-64 encoding at " + pfx + " " + body))
                else:
                    base2 = (addr if (base_addr is None) else base_addr)
                    a2i2 = map_put(a2i, addr, cur_idx)
                    clean = xav_pre_clean_disasm(body)
                    if al_truthy(xav_is_nop_line_p(clean)):
                        return xav_parse_objdump_p1(tail(lines), cur_idx, base2, a2i2, acc)
                    else:
                        return xav_parse_objdump_p1(tail(lines), al_wrap((cur_idx + 1)), base2, a2i2, cons(cons(addr, body), acc))

# Pass 2: normalize every instruction resolving exact branch & RIP target indices!
def xav_parse_objdump_p2(raw_list, a2i, base_addr, acc):
    if (raw_list is None):
        return (True, reverse(acc), None)
    else:
        body = tail(head(raw_list))
        ok, norm, err = xav_norm_disasm_insn(body, a2i, base_addr)
        if (ok is None):
            return (None, None, err)
        else:
            return xav_parse_objdump_p2(tail(raw_list), a2i, base_addr, cons(norm, acc))

# Parse objdump output into normalized instruction list with exact branch/RIP target verification!
# Returns (values ok-p norm-insts err-msg)
def xav_parse_objdump(lines):
    ok1, raw_list, a2i, base_addr, err1 = xav_parse_objdump_p1(lines, 0, None, {}, None)
    if (ok1 is None):
        return (None, None, err1)
    else:
        return xav_parse_objdump_p2(raw_list, a2i, base_addr, None)

# Compare normalized direct-ELF64 and GNU-as disassembly streams 1-to-1 and report the first divergence.
def xav_cmp_disasm_loop(xs, ys, idx):
    if ((xs is None) and (ys is None)):
        return (True, idx, None)
    elif ((xs is None) or (ys is None)):
        return (None, idx, ("instruction count mismatch at #" + str(idx) + " (ELF=" + ("<EOF>" if (xs is None) else head(xs)) + ", GAS=" + ("<EOF>" if (ys is None) else head(ys)) + ")"))
    elif (not (head(xs) == head(ys))):
        return (None, idx, ("disassembly mismatch at #" + str(idx) + ": ELF='" + head(xs) + "' vs GAS='" + head(ys) + "'"))
    else:
        return xav_cmp_disasm_loop(tail(xs), tail(ys), al_wrap((idx + 1)))

# Disassemble an ELF64 binary (handles sectionless Alien ELF64 via PT_LOAD[0] p_filesz!)
# !caps: (!fs-ro !exec)
def xav_disasm_elf(objdump, elf_path):
    return xav_bind_ok(xav_fail3, (ok1(out1)(xav_run_cmd([objdump, "-d", "-M", "intel", "--no-show-raw-insn", elf_path], "objdump ELF"), out1))((pok1(ins1, err1))(xav_parse_objdump(xav_split_lines(out1)))), ((True, ins1, None) if (not (ins1 is None)) else (lambda raw: (lambda rlen: ((None, None, "ELF binary smaller than 176 bytes") if (rlen < 176) else (lambda code_end: ((None, None, ("invalid ELF PT_LOAD[0] filesz=" + str(code_end))) if ((code_end < 176) or (code_end > rlen)) else xav_bind_ok(xav_fail3, (ok2(out2)(xav_run_cmd([objdump, "-D", "-b", "binary", "-m", "i386:x86-64", "-M", "intel", "--no-show-raw-insn", "--start-address=176", ("--stop-address=" + str(code_end)), elf_path], "objdump binary ELF"), out2))(), xav_parse_objdump(xav_split_lines(out2)))))(bytes_u64_at(raw, 96))))(al_len(raw)))(read_file(elf_path))))

# Full Part B encoder cross-checker
# Returns (values ok-p summary-msg)
# Fallback encoder gate when objdump is unavailable: verify exact instruction size predictions via xa-check-enc-sizes.
# !caps: (!io !fs !exec)
def xav_run_check_sizes_only(comp, td):
    p_all = xav_path_join(td, "enc_all114.ir")
    print("[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found")
    write_file(p_all, xav_fmt_ir_loop(xav_build_enc_all114_ir(), None))
    ok_sz, out_sz = xav_run_cmd([comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", p_all], "xa-check-enc-sizes")
    if (ok_sz is None):
        return (None, out_sz)
    else:
        s_sz = xav_trim(out_sz)
        if (not al_truthy(xav_str_contains_p(s_sz, "OK:"))):
            return (None, ("xa-check-enc-sizes did not report OK:<N>: " + s_sz))
        else:
            return (True, ("sizes=" + s_sz + " elf_vs_gas=SKIPPED(objdump not found)"))

# Part B driver: verify opcode size predictions, direct ELF64 disassembly, and 1-to-1 ELF64 vs GNU-as parity.
# !caps: (!io !fs !exec)
def xav_run_check_encoder(comp, td):
    objdump = xav_resolve_tool("objdump")
    gas = xav_resolve_tool("as")
    if (objdump is None):
        return xav_run_check_sizes_only(comp, td)
    else:
        ir114 = xav_build_enc_all114_ir()
        ircode = xav_build_enc_code_ir()
        p_all = xav_path_join(td, "enc_all114.ir")
        p_code = xav_path_join(td, "enc_code.ir")
        p_elf = xav_path_join(td, "enc_direct.elf")
        p_gas = xav_path_join(td, "enc_gas.s")
        p_obj = xav_path_join(td, "enc_gas.o")
        write_file(p_all, xav_fmt_ir_loop(ir114, None))
        write_file(p_code, xav_fmt_ir_loop(ircode, None))
        return xav_bind_ok(xav_fail2, (ok_sz(out_sz)(xav_run_cmd([comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", p_all], "xa-check-enc-sizes")))((lambda s_sz: None)(xav_trim(out_sz)), guard(xav_str_contains_p(s_sz, "OK:"), ("xa-check-enc-sizes did not report OK:<N>: " + s_sz)), ok_elf(out_elf)(xav_run_cmd([comp, "--call", "xa-assemble-raw-ir-elf", "--aln-file-arg", p_code, "--out-elf", p_elf], "xa-assemble-raw-ir-elf")), (ok_de(elf_ins, err_de))(xav_disasm_elf(objdump, p_elf)), (lambda n_elf: None)(xav_list_len(elf_ins)), guard((not (n_elf == 0)), "ELF disassembly produced 0 instructions")), ((print("[SKIP] encoder ELF64-vs-GAS cross-check: as not found"), (True, ("sizes=" + s_sz + " elf_insns=" + str(n_elf) + " elf_vs_gas=SKIPPED(as not found)")))[-1] if (gas is None) else xav_bind_ok(xav_fail2, (ok_g(_out_g)(xav_run_cmd([comp, "--call", "xa-emit-raw-ir-gas-to", "--aln-file-arg", p_code, "--arg", p_gas], "xa-emit-raw-ir-gas-to")))(ok_as(_out_as)(xav_run_cmd([gas, "--64", p_gas, "-o", p_obj], "gnu-as")), ok_dg(out_dg)(xav_run_cmd([objdump, "-d", "-M", "intel", "--no-show-raw-insn", p_obj], "objdump GAS .o")), (pok_g(gas_ins, err_g))(xav_parse_objdump(xav_split_lines(out_dg))), (ok_cmp(cnt, cerr))(xav_cmp_disasm_loop(elf_ins, gas_ins, 0))), (True, ("sizes=" + s_sz + " elf_vs_gas=" + str(cnt) + "/" + str(cnt) + " exact_match=100%")))))

# Return the built-in suite of fault-injection IR cases that the CFG/GC/clobber verifier must reject.
def xav_negative_tests():
    return [xav_neg_case("neg-stack-unbalanced", None, [0, "xfn_neg1"], [10, 7, 0], [5, "e", ".L1"], [18, 0], [0, ".L1"], [21]), xav_neg_case("neg-stack-ret-non0", None, [0, "xfn_neg2"], [18, 0], [21]), xav_neg_case("neg-leaf-clobber-rbx", None, [0, "xfn_neg3"], [4, 3, 8], [21]), xav_neg_case("neg-framed-missing-r14-restore", None, [0, "xfn_neg4"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 14, 16], [2, 15, 5, -32], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_framed("neg-float-in-gc-slot", None, "xfn_neg5", 4, [20, 7], [92, 0, 7], [96, 5, -40, 0]), xav_neg_framed("neg-raw-gpr-in-gc-slot-at-call", None, "xfn_neg6", 4, [20, 7], [92, 0, 7], [93, 0, 0], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-load32-raw-in-gc-slot-at-call", None, "xfn_neg6b", 4, [20, 7], [135, 0, 7, 0], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-ror32-raw-in-gc-slot-at-call", None, "xfn_neg6c", 4, [20, 7], [4, 0, 8], [137, 0, 3], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-bswap32-raw-in-gc-slot-at-call", None, "xfn_neg6d", 4, [20, 7], [4, 0, 8], [138, 0], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-store32-taints-gc-slot-at-call", None, "xfn_neg6e", 4, [20, 7], [4, 0, 8], [3, 5, -40, 0], [136, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-noalloc-calls-alloc", True, "xfn_neg7", 0, [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_case("neg-caller-saved-r9-clobber", None, [0, "xfn_foo"], [4, 0, 8], [21], [0, "xfn_neg8"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 9, 8], [9, "xfn_foo"], [23, 0, 9], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_case("neg-caller-saved-xmm12-clobber", None, [0, "xfn_foo"], [4, 0, 8], [21], [0, "xfn_neg9"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [92, 12, 7], [9, "xfn_foo"], [92, 0, 0], [86, 0, 12], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_case("neg-sib-idx-rsp", None, [0, "xfn_neg10"], [44, 0, 3, 4], [21]), xav_neg_framed("neg-write-retaddr", None, "xfn_neg11", 3, [4, 0, 0], [3, 5, 8, 0]), xav_neg_framed("neg-c1-sandbox-tick-dead", None, "xfn_neg12", 3, [9, "rt_sandbox_tick"], [4, 13, 0]), xav_neg_case("neg-c2-leaf-rbp-clobber", None, [0, "xfn_neg13"], [4, 5, 8], [21]), xav_neg_case("neg-c2-unsaved-rbx-restore", None, [0, "xfn_neg14"], [18, 5], [1, 5, 4], [20, 3], [18, 0], [18, 14], [18, 15], [4, 3, 16], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_case("neg-c2-push-before-rbp", None, [0, "xfn_neg15"], [18, 0], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_case("neg-c3-pre-prodone-retaddr", None, [0, "xfn_neg16"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [4, 0, 0], [3, 5, 8, 0], [18, 15], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_framed("neg-c3-sib-retaddr", None, "xfn_neg17", 3, [4, 1, 1], [4, 0, 0], [45, 5, 1, 0]), xav_neg_framed("neg-c3-rsp-retaddr", None, "xfn_neg18", 3, [4, 0, 0], [3, 4, 40, 0]), xav_neg_framed("neg-c3-32b-overflow", None, "xfn_neg19", 3, [12, 4, 8], [113, 0, 0, 0], [107, 5, -40, 0]), xav_neg_framed("neg-c4-nslots-too-big", None, "xfn_neg20", 100, [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-c4-push-raw-gc", None, "xfn_neg21", 4, [92, 0, 7], [93, 0, 0], [18, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_framed("neg-c4-launder-raw-add", None, "xfn_neg22", 4, [20, 7], [92, 0, 7], [93, 0, 0], [11, 0, 1], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"]), xav_neg_case("neg-c5-noalloc-gap", True, [0, "xfn_neg23"], [18, 5], [1, 5, 4], [4, 0, 0], [20, 0], [18, 3], [18, 14], [18, 15], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_case("neg-c6-fallthrough-eof", None, [0, "xfn_neg24"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 0, 8]), xav_neg_case("neg-c6-call-dead-label", None, [0, "xfn_victim"], [4, 0, 8], [21], [0, ".Lsecret"], [4, 13, 0], [21], [0, "xfn_neg25"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [9, ".Lsecret"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_framed("neg-h1-axpy-xmm8", None, "xfn_neg26", 3, [92, 8, 7], [9, "rt_b_f64_vec_axpy"], [92, 0, 0], [86, 0, 8]), xav_neg_case("neg-h2-user-call-rdx", None, [0, "xfn_foo"], [4, 0, 8], [21], [0, "xfn_neg27"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 2, 16], [9, "xfn_foo"], [23, 0, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_neg_case("neg-h3-r12-rewind", None, [0, "xfn_neg28"], [12, 12, 65536], [21]), xav_neg_framed("neg-h3-r12-stale-gc", None, "xfn_neg29", 3, [1, 3, 12], [11, 3, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [1, 12, 3]), xav_neg_case("neg-f1-unframed-gc-call", None, [0, "xfn_neg30"], [12, 4, 8], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [11, 4, 8], [21]), xav_neg_case("neg-f1-f64-at-call", True, [0, "xfn_neg31$f64"], [12, 4, 8], [9, "rt_b_at"], [11, 4, 8], [21]), xav_neg_framed("neg-f2-rt-at-xmm0", None, "xfn_neg32", 3, [92, 0, 7], [9, "rt_b_at"], [86, 0, 0]), xav_neg_framed("neg-f3-raw-imm-gc-slot", None, "xfn_neg33", 4, [20, 7], [4, 0, 5], [3, 5, -40, 0], [9, "rt_gc"]), xav_neg_framed("neg-f3-push-pop-raw-rbx", None, "xfn_neg34", 4, [20, 7], [36, 3, 1], [18, 3], [19, 3], [9, "rt_gc"]), xav_neg_framed("neg-f3-syscall-raw-gc", None, "xfn_neg35", 4, [20, 7], [4, 0, 24], [53], [3, 5, -40, 0], [9, "rt_gc"]), xav_neg_case("neg-f4-rt-gadget-lbl", None, [0, "xfn_neg36"], [4, 0, 8], [21], [0, "rt_evil"], [4, 13, 0], [21]), xav_neg_case("neg-f4-empty-jtbl-spoof", None, [0, "xfn_neg37"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [15, 10, "xfn_other.Lctbl_0"], [44, 0, 10, 1], [60, 0]), xav_neg_framed("neg-f3-lea-r10-raw", None, "xfn_neg38", 4, [20, 7], [36, 10, 3], [14, 3, 10, 1], [9, "rt_gc"]), xav_neg_framed("neg-f3-imul-raw-imm", None, "xfn_neg39", 4, [20, 7], [4, 0, 13], [4, 1, 5], [36, 0, 3], [37, 0, 1], [3, 5, -40, 0], [9, "rt_gc"]), xav_neg_framed("neg-map-keys-xmm-clobber", None, "xfn_neg40", 3, [92, 0, 7], [9, "rt_b_map_keys"], [86, 0, 0])]

# Execute every negative fault-injection case and fail if any malformed IR is accepted.
# !caps: !io
def xav_run_neg_tests_loop(tests, cnt, verbose):
    if (tests is None):
        return (True, cnt, None)
    else:
        tc = head(tests)
        tname = head(tc)
        forms = tail(tc)
        ok, msg, _nf, _ni = xav_verify_ir_forms(forms)
        if al_truthy(ok):
            return (None, cnt, ("negative test FAILED to reject: " + tname))
        else:
            if al_truthy(verbose):
                print(("  [OK-REJECT] " + tname + " -> " + msg))
            return xav_run_neg_tests_loop(tail(tests), al_wrap((cnt + 1)), verbose)

# Return the 4 real Alien programs verified at both -O1 and -O2 during --self-test.
def xav_self_test_targets():
    return [cons("verif_targets", "bench/verify/verif_targets.aln"), cons("mini_alien", "bench/mini_alien.aln"), cons("xa_fuzz", "tools/xa_fuzz.aln"), cons("xa_stdlib", "src/xa_stdlib.aln")]

# Dump and verify -O1 and -O2 live IR for each positive self-test target program.
# !caps: (!io !fs-ro !exec)
def xav_run_pos_targets_loop(targets, comp, td, tot_fns, tot_insts, verbose):
    if (targets is None):
        return (True, tot_fns, tot_insts, None)
    else:
        ent = head(targets)
        tag = head(ent)
        path = tail(ent)
        if (not al_truthy(xav_file_exists_p(path))):
            return (None, tot_fns, tot_insts, ("self-test target missing: " + path))
        else:
            ok1, msg1, nf1, ni1 = xav_verify_lisp_opt(comp, path, td, (tag + "_o1"), None)
            if (ok1 is None):
                return (None, tot_fns, tot_insts, (path + " (-O1): " + msg1))
            else:
                if al_truthy(verbose):
                    print(("  [OK] " + path + " -O1: fns=" + str(nf1) + " insts=" + str(ni1)))
                ok2, msg2, nf2, ni2 = xav_verify_lisp_opt(comp, path, td, (tag + "_o2"), True)
                if (ok2 is None):
                    return (None, tot_fns, tot_insts, (path + " (-O2): " + msg2))
                else:
                    if al_truthy(verbose):
                        print(("  [OK] " + path + " -O2: fns=" + str(nf2) + " insts=" + str(ni2)))
                    return xav_run_pos_targets_loop(tail(targets), comp, td, al_wrap((tot_fns + al_wrap((nf1 + nf2)))), al_wrap((tot_insts + al_wrap((ni1 + ni2)))), verbose)

# Regression check ensuring rt_cmp_i register-preservation paths verify cleanly at -O1 and -O2.
# !caps: (!io !fs !exec)
def xav_run_cmp_i_reg(comp, td):
    lp = (td + "/reg_cmp_i.aln")
    _w = write_file(lp, ("(def leaf-le (a b) (<= a b))\n" + "(def leaf-ge (a b) (>= a b))\n" + "(def- f64-branch-priv ((x f64) a b) -> f64 (if (<= a b) x (f64+ x (f64 1))))\n" + "(def f64-branch ((x f64) a b) -> f64 (f64-branch-priv x a b))\n"))
    ok1, m1, nf1, ni1 = xav_verify_lisp_opt(comp, lp, td, "reg_cmp_i_o1", None)
    if (ok1 is None):
        return (None, ("reg_cmp_i -O1: " + m1), 0, 0)
    else:
        ok2, m2, nf2, ni2 = xav_verify_lisp_opt(comp, lp, td, "reg_cmp_i_o2", True)
        if (ok2 is None):
            return (None, ("reg_cmp_i -O2: " + m2), 0, 0)
        else:
            return (True, "OK", al_wrap((nf1 + nf2)), al_wrap((ni1 + ni2)))

# Normalize symbol/string identifier to lowercase string (nil for non-ident)
def xav_air_id(x):
    if symbolp(x):
        return str(x)
    elif stringp(x):
        return string_downcase(x)
    else:
        return None

# Recognized AIR block terminators
def xav_air_term_op_p(op):
    return (stringp(op) and ((op == "jump") or ((op == "br") or ((op == "switch") or ((op == "ret") or ((op == "tailcall") or ((op == "tailcall.u") or ((op == "tailcall.clo") or ((op == "tailcall.rt") or ((op == "h.catch-ret") or ((op == "trap") or (op == "unreachable"))))))))))))

# Tail clauses emitted at end of instructions / terminators by xa-air-print-mod
def xav_air_tail_clause_p(x):
    return ((lambda h: ((not (h is None)) and ((h == "facts") or ((h == "src") or ((h == "ord") or ((h == "reuse") or ((h == "cap") or ((h == "eff") or ((h == "attr") or (h == "attrs"))))))))))(xav_air_id(head(x))) if pairp(x) else None)

# Strip trailing (facts ...) / (src ...) / (attr ...) clauses, returning (cons core-args clauses)
def xav_air_split_clauses_loop(xs, args, cls):
    if (xs is None):
        return cons(reverse(args), reverse(cls))
    else:
        x = head(xs)
        if al_truthy(xav_air_tail_clause_p(x)):
            return xav_air_split_clauses_loop(tail(xs), args, cons(x, cls))
        else:
            return xav_air_split_clauses_loop(tail(xs), cons(x, args), cls)

# Check whether clause list contains (attr key val) or bare key inside (attrs ...)
def xav_air_clauses_has_attr_p(cls, key):
    if (cls is None):
        return None
    else:
        c = head(cls)
        h = (xav_air_id(head(c)) if pairp(c) else None)
        if ((h == "attr") and pairp(tail(c)) and (xav_air_id(nth(1, c)) == key)):
            if pairp(tail(tail(c))):
                return (not (nth(2, c) is None))
            else:
                return True
        elif ((h == "attrs") and pairp(tail(c))):
            if al_truthy(xav_air_list_has_id_p(tail(c), key)):
                return True
            else:
                return xav_air_clauses_has_attr_p(tail(cls), key)
        else:
            return xav_air_clauses_has_attr_p(tail(cls), key)

# Check whether an AIR attribute list contains `key` as a bare flag or as a truthy `(key val)` pair.
def xav_air_list_has_id_p(xs, key):
    if (xs is None):
        return None
    elif (xav_air_id(head(xs)) == key):
        return True
    elif (pairp(head(xs)) and (xav_air_id(head(head(xs))) == key)):
        if pairp(tail(head(xs))):
            return (not (nth(1, head(xs)) is None))
        else:
            return True
    else:
        return xav_air_list_has_id_p(tail(xs), key)

# Extract effect names from function attrs list ((effects ...) ...)
def xav_air_fn_has_alloc_eff_p(attrs):
    if (attrs is None):
        return None
    else:
        a = head(attrs)
        h = (xav_air_id(head(a)) if pairp(a) else None)
        if (h == "effects"):
            return al_or(xav_air_list_has_id_p(tail(a), "alloc"), lambda: al_or(xav_air_list_has_id_p(tail(a), "move"), lambda: xav_air_list_has_id_p(tail(a), "hp")))
        else:
            return xav_air_fn_has_alloc_eff_p(tail(attrs))

# Parse type form -> canonical string ("ptr", "val", "i64", ..., or "vec")
def xav_air_type_str(ty):
    if symbolp(ty):
        return str(ty)
    elif stringp(ty):
        return string_downcase(ty)
    elif (pairp(ty) and ((xav_air_id(head(ty)) == "v") or (xav_air_id(head(ty)) == "vec"))):
        return "vec"
    else:
        return "unknown"

# Parse parameter list ((name ty ...) ...) -> (values ok-p ((name . ty-str) ...) err)
def xav_air_parse_params_loop(ps, acc):
    if (ps is None):
        return (True, reverse(acc), None)
    else:
        p = head(ps)
        if (symbolp(p) and (not (p is None)) and (not al_eq(p, True))):
            return xav_air_parse_params_loop(tail(ps), cons(cons(str(p), "val"), acc))
        elif (pairp(p) and pairp(tail(p))):
            nm = xav_air_id(nth(0, p))
            if ((nm is None) or (nm == "t")):
                return (None, None, "invalid AIR parameter name")
            else:
                return xav_air_parse_params_loop(tail(ps), cons(cons(nm, xav_air_type_str(nth(1, p))), acc))
        else:
            return (None, None, "malformed AIR parameter")

# Parse instruction destination spec: either (v ty ...) or ((v1 t1 ...) (v2 t2 ...) ...)
def xav_air_parse_dsts(dspec):
    if (not pairp(dspec)):
        return (None, None, "malformed '=' destination")
    elif pairp(head(dspec)):
        return xav_air_parse_params_loop(dspec, None)
    else:
        if (not pairp(tail(dspec))):
            return (None, None, "malformed single '=' destination")
        else:
            nm = xav_air_id(nth(0, dspec))
            if ((nm is None) or (nm == "t")):
                return (None, None, "invalid '=' destination name")
            else:
                return (True, [cons(nm, xav_air_type_str(nth(1, dspec)))], None)

# Parse a single AIR instruction form -> (values ok-p (list dsts op args clauses) err)
def xav_air_parse_inst(form):
    if (not pairp(form)):
        return (None, None, "AIR instruction is not a list")
    else:
        hd = xav_air_id(head(form))
        if (hd == "="):
            if (xav_list_len(form) < 3):
                return (None, None, "malformed '=' instruction")
            else:
                ok_d, dsts, err_d = xav_air_parse_dsts(nth(1, form))
                if (ok_d is None):
                    return (None, None, err_d)
                else:
                    rhs = nth(2, form)
                    tcls = tail(tail(tail(form)))
                    if (not pairp(rhs)):
                        return (None, None, "malformed '=' RHS")
                    else:
                        op = xav_air_id(head(rhs))
                        sp = xav_air_split_clauses_loop(tail(rhs), None, None)
                        args = head(sp)
                        cls = xav_append_fast(tail(sp), tcls)
                        if (op is None):
                            return (None, None, "missing op in '=' RHS")
                        else:
                            return (True, [dsts, op, args, cls], None)
        elif (hd is None):
            return (None, None, "missing op in AIR instruction")
        else:
            sp = xav_air_split_clauses_loop(tail(form), None, None)
            return (True, [None, hd, head(sp), tail(sp)], None)

# Parse block-ref in br/switch: bare sym or (bname arg...) -> (values ok-p (cons bname args) err)
def xav_air_parse_blk_ref(x):
    if (symbolp(x) and (not (x is None)) and (not al_eq(x, True))):
        return (True, cons(str(x), None), None)
    elif (pairp(x) and (not (xav_air_id(head(x)) is None))):
        return (True, cons(xav_air_id(head(x)), tail(x)), None)
    else:
        return (None, None, "malformed block reference")

# Extract all SSA variable names (strings) referenced by a single AIR operand
def xav_air_opnd_vars(x, acc):
    if ((x is None) or al_eq(x, True) or numberp(x) or stringp(x)):
        return acc
    elif symbolp(x):
        return cons(str(x), acc)
    elif pairp(x):
        h = xav_air_id(head(x))
        if ((h == "i") or (h == "f") or (h == "sym") or (h == "str") or (h == "data") or (h == "type") or (h == "kind") or (h == "fact") or (h == "facts") or (h == "src") or (h == "ord") or (h == "reuse") or (h == "cap") or (h == "eff") or (h == "attr") or (h == "attrs")):
            return acc
        elif (h == "blk"):
            if (pairp(tail(x)) and pairp(tail(tail(x)))):
                return xav_air_opnds_vars_loop(tail(tail(x)), acc)
            else:
                return acc
        elif (h == "default"):
            if (pairp(tail(x)) and pairp(nth(1, x))):
                return xav_air_opnds_vars_loop(tail(nth(1, x)), acc)
            else:
                return acc
        else:
            return acc
    else:
        return acc

# Collect all SSA value-variable names referenced across a list of AIR instruction operands into `acc`.
def xav_air_opnds_vars_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xav_air_opnds_vars_loop(tail(xs), xav_air_opnd_vars(head(xs), acc))

# Extract all (blk bname arg...) handler/branch block refs embedded in instruction args
def xav_air_collect_blk_opnds_loop(args, acc):
    if (args is None):
        return reverse(acc)
    else:
        x = head(args)
        if (pairp(x) and (xav_air_id(head(x)) == "blk") and pairp(tail(x))):
            bn = xav_air_id(nth(1, x))
            return xav_air_collect_blk_opnds_loop(tail(args), (acc if (bn is None) else cons(cons(bn, tail(tail(x))), acc)))
        else:
            return xav_air_collect_blk_opnds_loop(tail(args), acc)

# Extract switch arm targets: ((k1 tgt1) ...) -> (values ok-p ((bname . args) ...) err)
def xav_air_parse_sw_arms(arms, acc):
    if (arms is None):
        return (True, reverse(acc), None)
    else:
        a = head(arms)
        if (not (pairp(a) and (xav_list_len(a) == 2))):
            return (None, None, "malformed switch arm")
        else:
            ok_r, bref, err_r = xav_air_parse_blk_ref(nth(1, a))
            if (ok_r is None):
                return (None, None, err_r)
            else:
                return xav_air_parse_sw_arms(tail(arms), cons(bref, acc))

# Extract terminator CFG targets and value operands:
# Returns (values ok-p targets-list val-vars err)
# where targets-list is list of (cons bname arg-list)
def xav_air_term_info(term):
    op = nth(1, term)
    args = nth(2, term)
    if (op == "jump"):
        if (args is None):
            return (None, None, None, "jump missing target block")
        else:
            bn = xav_air_id(head(args))
            bargs = tail(args)
            if (bn is None):
                return (None, None, None, "jump target must be block name")
            else:
                return (True, [cons(bn, bargs)], xav_air_opnds_vars_loop(bargs, None), None)
    elif (op == "br"):
        if (not (xav_list_len(args) == 3)):
            return (None, None, None, "br requires (br cond then-tgt else-tgt)")
        else:
            ok1, r1, e1 = xav_air_parse_blk_ref(nth(1, args))
            if (ok1 is None):
                return (None, None, None, ("br then target: " + e1))
            else:
                ok2, r2, e2 = xav_air_parse_blk_ref(nth(2, args))
                if (ok2 is None):
                    return (None, None, None, ("br else target: " + e2))
                else:
                    v0 = xav_air_opnd_vars(nth(0, args), None)
                    v1 = xav_air_opnds_vars_loop(tail(r1), v0)
                    v2 = xav_air_opnds_vars_loop(tail(r2), v1)
                    return (True, [r1, r2], v2, None)
    elif (op == "switch"):
        if (xav_list_len(args) < 3):
            return (None, None, None, "switch requires val, arms, and default")
        else:
            val_op = nth(0, args)
            arms_form = nth(1, args)
            def_form = nth(2, args)
            if (not (pairp(def_form) and (xav_air_id(head(def_form)) == "default") and pairp(tail(def_form)))):
                return (None, None, None, "switch missing (default <blk>)")
            else:
                ok_a, arefs, err_a = ((True, None, None) if (arms_form is None) else xav_air_parse_sw_arms(arms_form, None))
                if (ok_a is None):
                    return (None, None, None, err_a)
                else:
                    ok_d, dref, err_d = xav_air_parse_blk_ref(nth(1, def_form))
                    if (ok_d is None):
                        return (None, None, None, ("switch default target: " + err_d))
                    else:
                        tgts = cons(dref, arefs)
                        v0 = xav_air_opnd_vars(val_op, None)
                        vs = xav_air_collect_tgts_vars(tgts, v0)
                        return (True, tgts, vs, None)
    elif ((op == "ret") or (op == "tailcall") or (op == "tailcall.u") or (op == "tailcall.clo") or (op == "tailcall.rt") or (op == "h.catch-ret") or (op == "trap") or (op == "unreachable")):
        return (True, None, xav_air_opnds_vars_loop(args, None), None)
    else:
        return (None, None, None, ("invalid terminator op: " + op))

# Collect all SSA argument variables passed along a terminator's list of `(target-block . args)` jump edges.
def xav_air_collect_tgts_vars(tgts, acc):
    if (tgts is None):
        return acc
    else:
        return xav_air_collect_tgts_vars(tail(tgts), xav_air_opnds_vars_loop(tail(head(tgts)), acc))

# Parse all blocks of a function:
# Returns (values ok-p blks-list bname->id bname->arity err)
# Each parsed block is: (list bid bname bparams insts-list term)
def xav_air_parse_blk_body(forms, insts_acc, fn_name, bname):
    if (forms is None):
        return (None, None, None, (fn_name + "/" + bname + ": empty block missing terminator"))
    else:
        f = head(forms)
        rem = tail(forms)
        ok_i, pi, err_i = xav_air_parse_inst(f)
        if (ok_i is None):
            return (None, None, None, (fn_name + "/" + bname + ": " + err_i))
        else:
            op = nth(1, pi)
            has_dsts = (not (nth(0, pi) is None))
            if (rem is None):
                if (al_truthy(has_dsts) or (not al_truthy(xav_air_term_op_p(op)))):
                    return (None, None, None, (fn_name + "/" + bname + ": block does not end in a valid terminator (got " + op + ")"))
                else:
                    return (True, reverse(insts_acc), pi, None)
            elif ((not al_truthy(has_dsts)) and al_truthy(xav_air_term_op_p(op))):
                return (None, None, None, (fn_name + "/" + bname + ": terminator '" + op + "' in middle of block"))
            else:
                return xav_air_parse_blk_body(rem, cons(pi, insts_acc), fn_name, bname)

# Parse an AIR function's `(block <name> (<params>...) ...)` list, rejecting duplicate names or empty functions while populating block ID and arity maps.
def xav_air_parse_blocks_loop(forms, bid, blks, b2i, b2a, fn_name):
    if (forms is None):
        if (bid == 0):
            return (None, None, None, None, (fn_name + ": function has zero blocks"))
        else:
            return (True, reverse(blks), b2i, b2a, None)
    else:
        f = head(forms)
        if (not (pairp(f) and (xav_air_id(head(f)) == "block") and (xav_list_len(f) >= 3))):
            return (None, None, None, None, (fn_name + ": expected (block <name> (<params>...) ...)"))
        else:
            bname = xav_air_id(nth(1, f))
            pform = nth(2, f)
            body0 = tail(tail(tail(f)))
            if (bname is None):
                return (None, None, None, None, (fn_name + ": invalid block name"))
            elif (bname in b2i):
                return (None, None, None, None, (fn_name + ": duplicate block name " + bname))
            else:
                ok_p, bparams, err_p = ((True, None, None) if (pform is None) else xav_air_parse_params_loop(pform, None))
                if (ok_p is None):
                    return (None, None, None, None, (fn_name + "/" + bname + ": " + err_p))
                else:
                    body = (tail(body0) if (pairp(body0) and pairp(head(body0)) and (xav_air_id(head(head(body0))) == "attrs")) else body0)
                    ok_b, insts, term, err_b = xav_air_parse_blk_body(body, None, fn_name, bname)
                    if (ok_b is None):
                        return (None, None, None, None, err_b)
                    else:
                        return xav_air_parse_blocks_loop(tail(forms), al_wrap((bid + 1)), cons([bid, bname, bparams, insts, term], blks), map_put(b2i, bname, bid), map_put(b2a, bname, xav_list_len(bparams)), fn_name)

# Check all block targets in a block (terminator + embedded (blk ...) ops) & build succs/preds
def xav_air_check_tgt_list(tgts, b2i, b2a, fn_name, bname, succs_acc):
    if (tgts is None):
        return (True, reverse(succs_acc), None)
    else:
        t1 = head(tgts)
        tn = head(t1)
        targs = tail(t1)
        if (not (tn in b2i)):
            return (None, None, (fn_name + "/" + bname + ": branch/jump to non-existent block '" + tn + "'"))
        elif (not (xav_list_len(targs) == b2a.get(tn))):
            return (None, None, (fn_name + "/" + bname + ": block arg arity mismatch to '" + tn + "' (got " + str(xav_list_len(targs)) + ", want " + str(b2a.get(tn)) + ")"))
        else:
            return xav_air_check_tgt_list(tail(tgts), b2i, b2a, fn_name, bname, cons(b2i.get(tn), succs_acc))

# Extract all block-reference operands (e.g. exception/catch handler targets) embedded inside a block's non-terminator instructions.
def xav_air_collect_inst_blk_refs(insts, acc):
    if (insts is None):
        return acc
    else:
        return xav_air_collect_inst_blk_refs(tail(insts), xav_append_fast(xav_air_collect_blk_opnds_loop(nth(2, head(insts)), None), acc))

# Validate every block's terminator and instruction block-references against `b2i`/`b2a` and build the CFG successor and predecessor maps.
def xav_air_build_cfg_loop(blks, b2i, b2a, fn_name, succs_m, preds_m):
    if (blks is None):
        return (True, succs_m, preds_m, None)
    else:
        blk = head(blks)
        bid = nth(0, blk)
        bname = nth(1, blk)
        insts = nth(3, blk)
        term = nth(4, blk)
        ok_t, ttgts, _tv, err_t = xav_air_term_info(term)
        if (ok_t is None):
            return (None, succs_m, preds_m, (fn_name + "/" + bname + ": " + err_t))
        else:
            htgts = xav_air_collect_inst_blk_refs(insts, None)
            ok_s, sids, err_s = xav_air_check_tgt_list(xav_append_fast(ttgts, htgts), b2i, b2a, fn_name, bname, None)
            if (ok_s is None):
                return (None, succs_m, preds_m, err_s)
            else:
                pm2 = xav_air_add_preds(sids, bid, preds_m)
                return xav_air_build_cfg_loop(tail(blks), b2i, b2a, fn_name, map_put(succs_m, bid, sids), pm2)

# Record `from-b` as a CFG predecessor for each successor block ID in `sids`.
def xav_air_add_preds(sids, from_b, preds_m):
    if (sids is None):
        return preds_m
    else:
        sb = head(sids)
        cur = preds_m.get(sb)
        return xav_air_add_preds(tail(sids), from_b, map_put(preds_m, sb, cons(from_b, cur)))

# Reachability BFS/DFS from entry block 0
def xav_air_reach_loop(wl, succs_m, seen):
    if (wl is None):
        return seen
    else:
        b = head(wl)
        rem = tail(wl)
        if (b in seen):
            return xav_air_reach_loop(rem, succs_m, seen)
        else:
            return xav_air_reach_loop(xav_append_fast(succs_m.get(b), rem), succs_m, map_put(seen, b, True))

# Iterative Dominator Computation on Reachable Blocks (map-set intersection)
def xav_air_map_inter_keys(ks, b, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xav_air_map_inter_keys(tail(ks), b, (map_put(acc, k, True) if (k in b) else acc))

# Compute the set intersection of two block-ID maps, iterating over the smaller map for speed.
def xav_air_map_inter(a, b):
    if (al_len(a) <= al_len(b)):
        return xav_air_map_inter_keys(map_keys(a), b, {})
    else:
        return xav_air_map_inter_keys(map_keys(b), a, {})

# Initialize dominator sets for iterative dataflow: `{0}` for the entry block and the full reachable block set for all other blocks.
def xav_air_init_dom_loop(rblks, all_reach, dom_m):
    if (rblks is None):
        return dom_m
    else:
        b = head(rblks)
        return xav_air_init_dom_loop(tail(rblks), all_reach, map_put(dom_m, b, (map_put({}, 0, True) if (b == 0) else all_reach)))

# Intersect the current dominator sets of all reachable predecessors of a block during dominator analysis.
def xav_air_inter_preds(preds, reach, dom_m, acc):
    if (preds is None):
        return acc
    else:
        p = head(preds)
        if (not (p in reach)):
            return xav_air_inter_preds(tail(preds), reach, dom_m, acc)
        else:
            dp = dom_m.get(p)
            return xav_air_inter_preds(tail(preds), reach, dom_m, (dp if (acc is None) else xav_air_map_inter(acc, dp)))

# Run one iterative dominator update pass over reachable blocks in RPO order and report whether any block's dominator set shrank.
def xav_air_dom_pass(rblks, reach, preds_m, dom_m, changed):
    if (rblks is None):
        return (dom_m, changed)
    else:
        b = head(rblks)
        if (b == 0):
            return xav_air_dom_pass(tail(rblks), reach, preds_m, dom_m, changed)
        else:
            inter = xav_air_inter_preds(preds_m.get(b), reach, dom_m, None)
            nd = map_put(({} if (inter is None) else inter), b, True)
            od = dom_m.get(b)
            if al_truthy(xav_set_eq_p(od, nd)):
                return xav_air_dom_pass(tail(rblks), reach, preds_m, dom_m, changed)
            else:
                return xav_air_dom_pass(tail(rblks), reach, preds_m, map_put(dom_m, b, nd), True)

# Iterative DFS to compute Reverse Postorder (RPO) over reachable blocks from entry 0.
# Stack frame: (cons bid succs-rem). Returns (values rpo-list reach-map).
def xav_air_rpo_loop(stk, succs_m, vis, po):
    if (stk is None):
        return (po, vis)
    else:
        top = head(stk)
        b = head(top)
        srem = tail(top)
        if (srem is None):
            return xav_air_rpo_loop(tail(stk), succs_m, vis, cons(b, po))
        else:
            s = head(srem)
            stk1 = cons(cons(b, tail(srem)), tail(stk))
            if (s in vis):
                return xav_air_rpo_loop(stk1, succs_m, vis, po)
            else:
                return xav_air_rpo_loop(cons(cons(s, (succs_m.get(s) if (s in succs_m) else None)), stk1), succs_m, map_put(vis, s, True), po)

# Iterate `xav-air-dom-pass` until the AIR CFG dominator sets converge or fail closed if the iteration bound is exhausted.
def xav_air_dom_fixpt(rpo, reach, preds_m, dom_m, iters, fn_name):
    if (iters <= 0):
        return (None, dom_m, (fn_name + ": AIR dominator fixed-point did not converge"))
    else:
        dm2, ch = xav_air_dom_pass(rpo, reach, preds_m, dom_m, None)
        if (ch is None):
            return (True, dm2, None)
        else:
            return xav_air_dom_fixpt(rpo, reach, preds_m, dm2, al_wrap((iters - 1)), fn_name)

# Collect SSA defs across the function & reject duplicate defs.
# Entry block params may mirror function params (exact same names).
# Returns (values ok-p def-blk def-pos val-ty err)
def xav_air_reg_defs_loop(defs, bid, pos, def_blk, def_pos, val_ty, fn_name, allow_dup_m):
    if (defs is None):
        return (True, def_blk, def_pos, val_ty, None)
    else:
        d = head(defs)
        nm = head(d)
        ty = tail(d)
        if ((nm in def_blk) and (not (nm in allow_dup_m))):
            return (None, def_blk, def_pos, val_ty, (fn_name + ": duplicate SSA definition of '" + nm + "'"))
        else:
            return xav_air_reg_defs_loop(tail(defs), bid, pos, map_put(def_blk, nm, bid), map_put(def_pos, nm, pos), map_put(val_ty, nm, ty), fn_name, allow_dup_m)

# Register every instruction destination in a block into the SSA definition block/position/type maps, rejecting duplicate SSA definitions.
def xav_air_reg_insts_defs(insts, bid, idx, def_blk, def_pos, val_ty, fn_name):
    if (insts is None):
        return (True, def_blk, def_pos, val_ty, None)
    else:
        dsts = nth(0, head(insts))
        ok, db, dp, vt, err = xav_air_reg_defs_loop(dsts, bid, idx, def_blk, def_pos, val_ty, fn_name, {})
        if (ok is None):
            return (None, db, dp, vt, err)
        else:
            return xav_air_reg_insts_defs(tail(insts), bid, al_wrap((idx + 1)), db, dp, vt, fn_name)

# Register all block-parameter and instruction SSA definitions across a function (allowing entry block params to match function params).
def xav_air_collect_all_defs(blks, fn_params_m, def_blk, def_pos, val_ty, fn_name):
    if (blks is None):
        return (True, def_blk, def_pos, val_ty, None)
    else:
        blk = head(blks)
        bid = nth(0, blk)
        bparams = nth(2, blk)
        insts = nth(3, blk)
        allow_m = (fn_params_m if (bid == 0) else {})
        ok1, db1, dp1, vt1, e1 = xav_air_reg_defs_loop(bparams, bid, -1, def_blk, def_pos, val_ty, fn_name, allow_m)
        if (ok1 is None):
            return (None, db1, dp1, vt1, e1)
        else:
            ok2, db2, dp2, vt2, e2 = xav_air_reg_insts_defs(insts, bid, 0, db1, dp1, vt1, fn_name)
            if (ok2 is None):
                return (None, db2, dp2, vt2, e2)
            else:
                return xav_air_collect_all_defs(tail(blks), fn_params_m, db2, dp2, vt2, fn_name)

# Check strict dominance of every SSA variable use in reachable blocks
def xav_air_check_uses_list(vars, bid, pos, dom_b, def_blk, def_pos, fn_name, bname):
    if (vars is None):
        return None
    else:
        v = head(vars)
        if (not (v in def_blk)):
            return (fn_name + "/" + bname + ": use of undefined SSA value '" + v + "'")
        else:
            db = def_blk.get(v)
            dp = def_pos.get(v)
            if ((db == bid) and (dp < pos)):
                return xav_air_check_uses_list(tail(vars), bid, pos, dom_b, def_blk, def_pos, fn_name, bname)
            elif ((not (db == bid)) and (db in dom_b)):
                return xav_air_check_uses_list(tail(vars), bid, pos, dom_b, def_blk, def_pos, fn_name, bname)
            else:
                return (fn_name + "/" + bname + ": non-dominating SSA use of '" + v + "' (defined in blk#" + str(db) + ")")

# Verify that every SSA variable used by each instruction in a block is strictly dominated by its definition.
def xav_air_check_blk_dom_insts(insts, bid, idx, dom_b, def_blk, def_pos, fn_name, bname):
    if (insts is None):
        return None
    else:
        ins = head(insts)
        uvs = xav_air_opnds_vars_loop(nth(2, ins), None)
        e1 = xav_air_check_uses_list(uvs, bid, idx, dom_b, def_blk, def_pos, fn_name, bname)
        if (not (e1 is None)):
            return e1
        else:
            return xav_air_check_blk_dom_insts(tail(insts), bid, al_wrap((idx + 1)), dom_b, def_blk, def_pos, fn_name, bname)

# Verify strict SSA dominance for all instruction and terminator uses across every reachable block in an AIR function.
def xav_air_check_all_dom(blks, reach, dom_m, def_blk, def_pos, fn_name):
    if (blks is None):
        return None
    else:
        blk = head(blks)
        bid = nth(0, blk)
        bname = nth(1, blk)
        insts = nth(3, blk)
        term = nth(4, blk)
        if (not (bid in reach)):
            return xav_air_check_all_dom(tail(blks), reach, dom_m, def_blk, def_pos, fn_name)
        else:
            dom_b = dom_m.get(bid)
            e1 = xav_air_check_blk_dom_insts(insts, bid, 0, dom_b, def_blk, def_pos, fn_name, bname)
            if (not (e1 is None)):
                return e1
            else:
                _ok, _tgts, tvs, _et = xav_air_term_info(term)
                e2 = xav_air_check_uses_list(tvs, bid, 1000000, dom_b, def_blk, def_pos, fn_name, bname)
                if (not (e2 is None)):
                    return e2
                else:
                    return xav_air_check_all_dom(tail(blks), reach, dom_m, def_blk, def_pos, fn_name)

# Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p)
def xav_air_inst_is_safepoint_p(ins, fn_eff_map):
    op = nth(1, ins)
    args = nth(2, ins)
    cls = nth(3, ins)
    if ((op == "call") or (op == "call.u")):
        c0 = (head(args) if pairp(args) else None)
        if (pairp(c0) and (xav_air_id(head(c0)) == "sym") and pairp(tail(c0))):
            cn = xav_air_id(nth(1, c0))
            if ((not (cn is None)) and (cn in fn_eff_map)):
                return al_or(fn_eff_map.get(cn), lambda: xav_air_clauses_has_attr_p(cls, "safepoint"))
            else:
                return True
        else:
            return True
    elif ((op == "call.clo") or (op == "h.mv.call")):
        return True
    elif (op == "call.rt"):
        return (not (al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) and (not al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint")))))
    elif ((op == "l.alloc") or (op == "l.alloc.fill") or (op == "h.cons") or (op == "h.clo.new") or (op == "h.add") or (op == "h.sub") or (op == "h.mul") or (op == "h.div") or (op == "h.mod") or (op == "h.f64.box") or (op == "h.map.put") or (op == "h.map.put.reuse") or (op == "h.rev.reuse") or (op == "h.str.cat") or (op == "h.struct.new") or (op == "h.vec.new") or (op == "h.vec.set") or (op == "h.vec.set.reuse") or (op == "h.arena.exit") or (op == "h.catch.exit")):
        return True
    else:
        return None

# Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `h.mv.call`) subject to Rule P1 call-argument checks.
def xav_air_is_any_call_p(op):
    return ((op == "call") or ((op == "call.u") or ((op == "call.clo") or ((op == "call.rt") or (op == "h.mv.call")))))

# Rule P1 + Alloc->Init->Tag Forward CFG Dataflow
# State at each block: (list defd-ptrs poisoned-ptrs untagged-allocs)
def xav_air_p1_check_poisoned(vars, pois, fn_name, bname):
    if (vars is None):
        return None
    elif (head(vars) in pois):
        return (fn_name + "/" + bname + ": Rule P1 violation: derived ptr '" + head(vars) + "' used after safepoint")
    else:
        return xav_air_p1_check_poisoned(tail(vars), pois, fn_name, bname)

# Enforce Rule P1 by rejecting any live raw heap `ptr` passed directly as an argument to a safepointing call or tailcall.
def xav_air_p1_check_call_args(vars, defd, op, fn_name, bname):
    if (vars is None):
        return None
    elif (head(vars) in defd):
        return (fn_name + "/" + bname + ": Rule P1 violation: live heap ptr '" + head(vars) + "' passed to safepointing " + op)
    else:
        return xav_air_p1_check_call_args(tail(vars), defd, op, fn_name, bname)

# Record newly defined heap `ptr` results (excluding stack `l.alloca`) in `defd` and mark `l.alloc`/`l.alloc.fill` pointers as untagged until `l.tag`.
def xav_air_p1_add_dsts(dsts, op, defd, untag):
    if (dsts is None):
        return cons(defd, untag)
    else:
        d = head(dsts)
        nm = head(d)
        ty = tail(d)
        is_ptr = ((ty == "ptr") and (not (op == "l.alloca")))
        is_alloc = ((op == "l.alloc") or (op == "l.alloc.fill"))
        return xav_air_p1_add_dsts(tail(dsts), op, (map_put(defd, nm, True) if al_truthy(is_ptr) else defd), (map_put(untag, nm, True) if (al_truthy(is_ptr) and al_truthy(is_alloc)) else untag))

# Abstractly step a block's instructions for Rule P1 and Alloc-Init-Tag: reject poisoned ptr uses, ptr call args, and untagged allocs at safepoints, poisoning live ptrs on GC.
def xav_air_p1_step_insts(insts, defd, pois, untag, fn_eff_map, fn_name, bname):
    if (insts is None):
        return (True, [defd, pois, untag], None)
    else:
        ins = head(insts)
        dsts = nth(0, ins)
        op = nth(1, ins)
        args = nth(2, ins)
        uvs = xav_air_opnds_vars_loop(args, None)
        e1 = xav_air_p1_check_poisoned(uvs, pois, fn_name, bname)
        if (not (e1 is None)):
            return (None, None, e1)
        else:
            sp_p = xav_air_inst_is_safepoint_p(ins, fn_eff_map)
            e2 = (xav_air_p1_check_call_args(uvs, defd, op, fn_name, bname) if (al_truthy(sp_p) and al_truthy(xav_air_is_any_call_p(op))) else None)
            if (not (e2 is None)):
                return (None, None, e2)
            elif (al_truthy(sp_p) and (al_len(untag) > 0)):
                return (None, None, (fn_name + "/" + bname + ": Alloc-Init-Tag violation: untagged l.alloc ptr '" + head(map_keys(untag)) + "' live at safepoint " + op))
            else:
                untag1 = ((lambda vn: (map_del(untag, vn) if (vn in untag) else untag))(str(head(args))) if ((op == "l.tag") and pairp(args) and symbolp(head(args))) else untag)
                pois1 = (xav_map_union(pois, defd) if al_truthy(sp_p) else pois)
                pois2 = xav_air_p1_del_dsts(dsts, pois1)
                defd1 = ({} if al_truthy(sp_p) else defd)
                du2 = xav_air_p1_add_dsts(dsts, op, defd1, untag1)
                return xav_air_p1_step_insts(tail(insts), head(du2), pois2, tail(du2), fn_eff_map, fn_name, bname)

# Clear poison bits for SSA names being freshly (re)defined by an instruction or block parameter list.
def xav_air_p1_del_dsts(dsts, pois):
    if (dsts is None):
        return pois
    else:
        nm = head(head(dsts))
        return xav_air_p1_del_dsts(tail(dsts), (map_del(pois, nm) if (nm in pois) else pois))

# Join two Rule P1 abstract states at a CFG merge by unioning their live-ptr, poisoned-ptr, and untagged-alloc sets.
def xav_air_p1_st_merge(s1, s2):
    return [xav_map_union(nth(0, s1), nth(0, s2)), xav_map_union(nth(1, s1), nth(1, s2)), xav_map_union(nth(2, s1), nth(2, s2))]

# Check exact equality of two Rule P1 3-set abstract states to detect fixed-point convergence.
def xav_air_p1_st_eq_p(s1, s2):
    return ((xav_set_eq_p(nth(2, s1), nth(2, s2)) if al_truthy(xav_set_eq_p(nth(1, s1), nth(1, s2))) else None) if al_truthy(xav_set_eq_p(nth(0, s1), nth(0, s2))) else None)

# Insert any `ptr`-typed block parameters into the active live-heap-pointer set at block entry.
def xav_air_p1_add_param_ptrs(bparams, defd):
    if (bparams is None):
        return defd
    else:
        p = head(bparams)
        return xav_air_p1_add_param_ptrs(tail(bparams), (map_put(defd, head(p), True) if (tail(p) == "ptr") else defd))

# Propagate a block's Rule P1 exit state into successor blocks (poisoning live ptrs along exception-handler edges) and enqueue changed successors.
def xav_air_p1_prop_succs(sids, out_st, is_handler_p, in_m, wl):
    if (sids is None):
        return (in_m, wl)
    else:
        sb = head(sids)
        est = ([{}, xav_map_union(nth(1, out_st), nth(0, out_st)), nth(2, out_st)] if al_truthy(is_handler_p) else out_st)
        if (not (sb in in_m)):
            return xav_air_p1_prop_succs(tail(sids), out_st, is_handler_p, map_put(in_m, sb, est), cons(sb, wl))
        else:
            old = in_m.get(sb)
            mrg = xav_air_p1_st_merge(old, est)
            if al_truthy(xav_air_p1_st_eq_p(old, mrg)):
                return xav_air_p1_prop_succs(tail(sids), out_st, is_handler_p, in_m, wl)
            else:
                return xav_air_p1_prop_succs(tail(sids), out_st, is_handler_p, map_put(in_m, sb, mrg), cons(sb, wl))

# Determine whether an AIR terminator (`tailcall*`) can trigger GC using transitive callee effects and explicit `nogc`/`safepoint` attributes.
def xav_air_term_is_safepoint_p(term, fn_eff_map):
    op = nth(1, term)
    args = nth(2, term)
    cls = nth(3, term)
    if ((op == "tailcall") or (op == "tailcall.u")):
        c0 = (head(args) if pairp(args) else None)
        if (pairp(c0) and (xav_air_id(head(c0)) == "sym") and pairp(tail(c0))):
            cn = xav_air_id(nth(1, c0))
            if ((not (cn is None)) and (cn in fn_eff_map)):
                return al_or(fn_eff_map.get(cn), lambda: xav_air_clauses_has_attr_p(cls, "safepoint"))
            else:
                return True
        else:
            return True
    elif (op == "tailcall.clo"):
        return True
    elif (op == "tailcall.rt"):
        return (not (al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) and (not al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint")))))
    else:
        return None

# Worklist dataflow driver verifying Rule P1 and Alloc-Init-Tag across all reachable blocks, terminators, and handler edges of an AIR function.
def xav_air_p1_wl_loop(wl, blk_m, b2i, fn_eff_map, in_m, fn_name, steps):
    if (wl is None):
        return None
    elif (steps <= 0):
        return (fn_name + ": AIR P1 fixed-point exceeded iteration bound")
    else:
        bid = head(wl)
        rem = tail(wl)
        blk = blk_m.get(bid)
        bname = nth(1, blk)
        bparams = nth(2, blk)
        insts = nth(3, blk)
        term = nth(4, blk)
        ist = in_m.get(bid)
        defd0 = xav_air_p1_add_param_ptrs(bparams, nth(0, ist))
        pois0 = xav_air_p1_del_dsts(bparams, nth(1, ist))
        ok_s, out_st, err_s = xav_air_p1_step_insts(insts, defd0, pois0, nth(2, ist), fn_eff_map, fn_name, bname)
        if (ok_s is None):
            return err_s
        else:
            _ok, ttgts, tvs, _et = xav_air_term_info(term)
            e_tv = xav_air_p1_check_poisoned(tvs, nth(1, out_st), fn_name, bname)
            t_sp = xav_air_term_is_safepoint_p(term, fn_eff_map)
            e_tc = (e_tv if (not (e_tv is None)) else (None if (not al_truthy(t_sp)) else (xav_air_p1_check_call_args(tvs, nth(0, out_st), nth(1, term), fn_name, bname) if (not (xav_air_p1_check_call_args(tvs, nth(0, out_st), nth(1, term), fn_name, bname) is None)) else ((fn_name + "/" + bname + ": Alloc-Init-Tag violation: untagged l.alloc ptr '" + head(map_keys(nth(2, out_st))) + "' live at safepointing " + nth(1, term)) if (al_len(nth(2, out_st)) > 0) else None))))
            if (not (e_tc is None)):
                return e_tc
            else:
                tsids = xav_air_tgts_to_ids(ttgts, b2i, None)
                hsids = xav_air_tgts_to_ids(xav_air_collect_inst_blk_refs(insts, None), b2i, None)
                im1, wl1 = xav_air_p1_prop_succs(tsids, out_st, None, in_m, rem)
                im2, wl2 = xav_air_p1_prop_succs(hsids, out_st, True, im1, wl1)
                return xav_air_p1_wl_loop(wl2, blk_m, b2i, fn_eff_map, im2, fn_name, al_wrap((steps - 1)))

# Map a list of `(block-name . args)` edge targets to their numeric block IDs via `b2i`.
def xav_air_tgts_to_ids(tgts, b2i, acc):
    if (tgts is None):
        return reverse(acc)
    else:
        return xav_air_tgts_to_ids(tail(tgts), b2i, cons(b2i.get(head(head(tgts))), acc))

# Build a block-ID-to-block-record lookup map for O(1) block access during worklist verification.
def xav_air_index_blks_m(blks, m):
    if (blks is None):
        return m
    else:
        return xav_air_index_blks_m(tail(blks), map_put(m, nth(0, head(blks)), head(blks)))

# Verify a single parsed AIR (func ...) form
def xav_air_verify_fn_form(fform, fn_eff_map):
    if (not (pairp(fform) and (xav_air_id(head(fform)) == "func") and (xav_list_len(fform) >= 6))):
        return (None, "malformed (func ...) form")
    else:
        fn_name = xav_air_id(nth(1, fform))
        pform = nth(2, fform)
        arr = xav_air_id(nth(3, fform))
        body0 = tail(tail(tail(tail(tail(fform)))))
        if (fn_name is None):
            return (None, "invalid AIR function name")
        elif (not (arr == "->")):
            return (None, (fn_name + ": expected '->' in func signature"))
        else:
            ok_fp, fparams, err_fp = ((True, None, None) if (pform is None) else xav_air_parse_params_loop(pform, None))
            if (ok_fp is None):
                return (None, (fn_name + ": " + err_fp))
            else:
                bforms = (tail(body0) if (pairp(body0) and pairp(head(body0)) and (xav_air_id(head(head(body0))) == "attrs")) else body0)
                ok_bs, blks, b2i, b2a, err_bs = xav_air_parse_blocks_loop(bforms, 0, None, {}, {}, fn_name)
                if (ok_bs is None):
                    return (None, err_bs)
                else:
                    ok_cfg, succs_m, preds_m, err_cfg = xav_air_build_cfg_loop(blks, b2i, b2a, fn_name, {}, {})
                    if (ok_cfg is None):
                        return (None, err_cfg)
                    else:
                        fp_m = xav_air_p1_add_param_ptrs_all(fparams, {})
                        init_db = xav_air_init_fp_map(fparams, 0, {})
                        init_dp = xav_air_init_fp_map(fparams, -1, {})
                        init_vt = xav_air_init_fp_ty(fparams, {})
                        ok_d, def_blk, def_pos, val_ty, err_d = xav_air_collect_all_defs(blks, fp_m, init_db, init_dp, init_vt, fn_name)
                        if (ok_d is None):
                            return (None, err_d)
                        else:
                            rpo, reach = xav_air_rpo_loop([cons(0, (succs_m.get(0) if (0 in succs_m) else None))], succs_m, map_put({}, 0, True), None)
                            dom0 = xav_air_init_dom_loop(rpo, reach, {})
                            max_it = al_wrap((al_wrap((4 * xav_list_len(rpo))) + 64))
                            ok_dom, dom_m, dom_conv_err = xav_air_dom_fixpt(rpo, reach, preds_m, dom0, max_it, fn_name)
                            if (ok_dom is None):
                                return (None, dom_conv_err)
                            else:
                                dom_err = xav_air_check_all_dom(blks, reach, dom_m, def_blk, def_pos, fn_name)
                                if (not (dom_err is None)):
                                    return (None, dom_err)
                                else:
                                    blk_m = xav_air_index_blks_m(blks, {})
                                    e_defd = xav_air_p1_add_param_ptrs(fparams, {})
                                    in0 = map_put({}, 0, [e_defd, {}, {}])
                                    p1_err = xav_air_p1_wl_loop([0], blk_m, b2i, fn_eff_map, in0, fn_name, 20000)
                                    if (not (p1_err is None)):
                                        return (None, p1_err)
                                    else:
                                        return (True, "OK")

# Mark every parameter name in `ps` in a lookup set (used to identify entry function parameters).
def xav_air_p1_add_param_ptrs_all(ps, m):
    if (ps is None):
        return m
    else:
        return xav_air_p1_add_param_ptrs_all(tail(ps), map_put(m, head(head(ps)), True))

# Initialize an SSA metadata map (`def-blk` or `def-pos`) with a uniform value `v` for all function parameters.
def xav_air_init_fp_map(ps, v, m):
    if (ps is None):
        return m
    else:
        return xav_air_init_fp_map(tail(ps), v, map_put(m, head(head(ps)), v))

# Seed the SSA value-type map with the declared types of all function parameters.
def xav_air_init_fp_ty(ps, m):
    if (ps is None):
        return m
    else:
        return xav_air_init_fp_ty(tail(ps), map_put(m, head(head(ps)), tail(head(ps))))

# Collect function effect summary map (fname -> alloc/move/hp-p) and list of func forms
def xav_air_scan_mod_items(items, fns, fn_eff_map):
    if (items is None):
        return (reverse(fns), fn_eff_map)
    else:
        it = head(items)
        if (pairp(it) and (xav_air_id(head(it)) == "func") and (xav_list_len(it) >= 6)):
            fn_name = xav_air_id(nth(1, it))
            body0 = tail(tail(tail(tail(tail(it)))))
            has_attrs = (pairp(body0) and (pairp(head(body0)) and (xav_air_id(head(head(body0))) == "attrs")))
            alloc_p = (xav_air_fn_has_alloc_eff_p(tail(head(body0))) if al_truthy(has_attrs) else None)
            return xav_air_scan_mod_items(tail(items), cons(it, fns), (fn_eff_map if (fn_name is None) else map_put(fn_eff_map, fn_name, alloc_p)))
        else:
            return xav_air_scan_mod_items(tail(items), fns, fn_eff_map)

# Verify every AIR `(func ...)` form in a module against `fn-eff-map`, stopping on the first failure and counting verified functions.
def xav_air_verify_fns_loop(fns, fn_eff_map, cnt):
    if (fns is None):
        return (True, "OK", cnt)
    else:
        ok, err = xav_air_verify_fn_form(head(fns), fn_eff_map)
        if (ok is None):
            return (None, err, cnt)
        else:
            return xav_air_verify_fns_loop(tail(fns), fn_eff_map, al_wrap((cnt + 1)))

# Compute actual transitive safepointing effects from function bodies (never blindly trust attrs!)
def xav_air_eff_raw_inst_sp_p(form, fn_eff_map):
    if (not pairp(form)):
        return None
    else:
        ok, ins, _e = xav_air_parse_inst(form)
        if (ok is None):
            return None
        else:
            return al_or(xav_air_inst_is_safepoint_p(ins, fn_eff_map), lambda: xav_air_term_is_safepoint_p(ins, fn_eff_map))

# Scan a block's raw statements to detect whether any instruction or terminator may reach a GC safepoint under `fn-eff-map`.
def xav_air_eff_scan_stmts(stmts, fn_eff_map):
    if (stmts is None):
        return None
    elif al_truthy(xav_air_eff_raw_inst_sp_p(head(stmts), fn_eff_map)):
        return True
    else:
        return xav_air_eff_scan_stmts(tail(stmts), fn_eff_map)

# Scan all `(block ...)` forms of a function to test whether its body contains any direct or transitive safepoint.
def xav_air_eff_scan_blks(blks, fn_eff_map):
    if (blks is None):
        return None
    elif (pairp(head(blks)) and (xav_air_id(head(head(blks))) == "block") and (xav_list_len(head(blks)) >= 4) and al_truthy(xav_air_eff_scan_stmts(tail(tail(tail(head(blks)))), fn_eff_map))):
        return True
    else:
        return xav_air_eff_scan_blks(tail(blks), fn_eff_map)

# Skip optional function `(attrs ...)` and check whether an AIR function's body can trigger a safepoint under the current effect map.
def xav_air_eff_fn_body_sp_p(fn_form, fn_eff_map):
    if (not (pairp(fn_form) and (xav_list_len(fn_form) >= 6))):
        return None
    else:
        body0 = tail(tail(tail(tail(tail(fn_form)))))
        blks = (tail(body0) if (pairp(body0) and pairp(head(body0)) and (xav_air_id(head(head(body0))) == "attrs")) else body0)
        return xav_air_eff_scan_blks(blks, fn_eff_map)

# Run one monotone pass marking AIR functions as safepointing whenever their bodies call an already-marked callee or allocating op.
def xav_air_eff_pass(fns, fn_eff_map, changed):
    if (fns is None):
        return (fn_eff_map, changed)
    else:
        fn_form = head(fns)
        fname = xav_air_id(nth(1, fn_form))
        if ((fname is None) or ((fname in fn_eff_map) and al_truthy(fn_eff_map.get(fname)))):
            return xav_air_eff_pass(tail(fns), fn_eff_map, changed)
        elif al_truthy(xav_air_eff_fn_body_sp_p(fn_form, fn_eff_map)):
            return xav_air_eff_pass(tail(fns), map_put(fn_eff_map, fname, True), True)
        else:
            return xav_air_eff_pass(tail(fns), fn_eff_map, changed)

# Compute the transitive safepoint effect closure across all functions in an AIR module so callees cannot lie about `nogc`/purity.
def xav_air_eff_fixpt(fns, fn_eff_map, iters):
    if (iters <= 0):
        return (None, fn_eff_map, "AIR transitive safepoint effect closure did not converge")
    else:
        m2, ch = xav_air_eff_pass(fns, fn_eff_map, None)
        if (ch is None):
            return (True, m2, None)
        else:
            return xav_air_eff_fixpt(fns, m2, al_wrap((iters - 1)))

# Verify a parsed (air-module ...) S-expression
def xav_air_verify_mod(mod_form):
    if (not (pairp(mod_form) and (xav_air_id(head(mod_form)) == "air-module") and pairp(tail(mod_form)))):
        return (None, "expected (air-module <name> ...)", 0)
    else:
        fns, fn_eff0 = xav_air_scan_mod_items(tail(tail(mod_form)), None, {})
        if (fns is None):
            return (None, "air-module contains zero functions", 0)
        else:
            ok_e, fn_eff_map, err_e = xav_air_eff_fixpt(fns, fn_eff0, al_wrap((xav_list_len(fns) + 4)))
            if (ok_e is None):
                return (None, err_e, 0)
            else:
                return xav_air_verify_fns_loop(fns, fn_eff_map, 0)

# Structural & operand bounds check for ALL 0..150 AIR-emitted x86-64 opcodes (incl. R5 140..150 & 5-arg SIB!)
def xav_amir_check_inst_bounds(ins, fn_name, idx, local_lbls, fn_entries):
    if (not pairp(ins)):
        return (fn_name + "@" + str(idx) + ": MIR instruction is not a list")
    else:
        op = head(ins)
        alen = xav_list_len(ins)
        if ((not numberp(op)) or (op < 0) or (op > 150) or (op == 146) or (op == 147) or (op == 149)):
            return (fn_name + "@" + str(idx) + ": MIR opcode out of range 0..150: " + str(op))
        elif ((op == 40) or (op == 42) or (op == 44) or (op == 120)):
            if (not (((alen == 4) or (alen == 5)) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins))) and ((alen == 4) or al_truthy(xav_i32_ok_p(nth(4, ins)))))):
                return (fn_name + "@" + str(idx) + ": invalid SIB load operand in op " + str(op))
            elif (nth(3, ins) == 4):
                return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
            else:
                return None
        elif ((op == 41) or (op == 43) or (op == 45)):
            if (not (((alen == 4) or (alen == 5)) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins))) and ((alen == 4) or al_truthy(xav_i32_ok_p(nth(4, ins)))))):
                return (fn_name + "@" + str(idx) + ": invalid SIB store operand in op " + str(op))
            elif (nth(2, ins) == 4):
                return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
            else:
                return None
        elif (op == 140):
            if ((alen == 3) and al_truthy(xav_valid_cc_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid setcc operand in op 140")
        elif (op == 141):
            if ((alen == 2) and al_truthy(xav_reg_ok_p(nth(1, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movzx-rb operand in op 141")
        elif (op == 142):
            if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_i32_ok_p(nth(2, ins))) and al_truthy(xav_i32_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid mov-mi64 operand in op 142")
        elif (op == 143):
            if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_i32_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movzx-rm16 operand in op 143")
        elif (op == 144):
            if ((alen == 4) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_i32_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid mov-mr16 operand in op 144")
        elif (op == 145):
            if ((alen == 4) and numberp(nth(1, ins)) and ((nth(1, ins) == 8) or (nth(1, ins) == 16) or (nth(1, ins) == 32)) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movsx-rr operand in op 145")
        elif (op == 148):
            if (not ((alen == 6) and al_truthy(xav_reg_ok_p(nth(1, ins))) and al_truthy(xav_reg_ok_p(nth(2, ins))) and al_truthy(xav_reg_ok_p(nth(3, ins))) and numberp(nth(4, ins)) and (nth(4, ins) >= 0) and (nth(4, ins) <= 3) and al_truthy(xav_i32_ok_p(nth(5, ins))))):
                return (fn_name + "@" + str(idx) + ": invalid lea-sib operand in op 148")
            elif (nth(3, ins) == 4):
                return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as lea-sib index in op 148")
            else:
                return None
        elif (op == 150):
            if ((alen == 3) and al_truthy(xav_i32_ok_p(nth(1, ins))) and al_truthy(xav_i32_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid mov-gsi64 operand in op 150")
        else:
            return xav_check_inst_bounds(ins, fn_name, idx, local_lbls, fn_entries)

# Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function.
def xav_amir_check_bounds_loop(insts, idx, fn_name, local_lbls, fn_entries):
    if (insts is None):
        return None
    else:
        e = xav_amir_check_inst_bounds(head(insts), fn_name, idx, local_lbls, fn_entries)
        if (not (e is None)):
            return e
        else:
            return xav_amir_check_bounds_loop(tail(insts), al_wrap((idx + 1)), fn_name, local_lbls, fn_entries)

# RW masks extending xav-inst-rw-masks for R5 opcodes 140..150
def xav_amir_rw_masks(ins):
    op = head(ins)
    match op:
        case 140:
            return (0, xav_bit(nth(2, ins)), 0, 0)
        case 141:
            b = xav_bit(nth(1, ins))
            return (b, b, 0, 0)
        case 142:
            return (xav_bit(nth(1, ins)), 0, 0, 0)
        case 143:
            return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
        case 144:
            return ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), 0, 0, 0)
        case 145:
            return (xav_bit(nth(3, ins)), xav_bit(nth(2, ins)), 0, 0)
        case 148:
            return ((xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)), 0, 0)
        case 150:
            return (0, 0, 0, 0)
        case _:
            return xav_inst_rw_masks(ins)

# Memory access classification extending xav-mem-access-info for R5 opcodes 142..144
def xav_amir_mem_info(ins):
    op = head(ins)
    match op:
        case 142:
            return (3, nth(1, ins), nth(2, ins), 8)
        case 143:
            return (1, nth(2, ins), nth(3, ins), 2)
        case 144:
            return (4, nth(1, ins), nth(2, ins), 2)
        case _:
            return xav_mem_access_info(ins)

# AIR MIR abstract state (8-element list):
#   0: rsp           (int <= 0, multiple of 8)
#   1: nslots        (int >= 0 from prologue push-i)
#   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
#                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro)
#   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
#   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
#   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
#   6: raw-slots     (HAMT map of rbp-off -> t for raw/uninit stack slots)
#   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
#   8: aux           (32-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask)
def xav_amir_mk_st(rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux):
    return [rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux]

# Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, all GPRs tagged, and empty raw/saved slot maps.
def xav_amir_entry_st():
    return xav_amir_mk_st(0, 0, 0, 4096, 0, 1431655765, {}, {}, 0)

# Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`.
def xav_amir_hdr_has_p(aux, r):
    return (not ((aux & xav_bit(r)) == 0))

# Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`.
def xav_amir_fx_has_p(aux, r):
    return (not (((aux >> 16) & xav_bit(r)) == 0))

# Pack the 16-bit header-word provenance mask and 16-bit proven-fixnum mask into a single 32-bit `aux` word.
def xav_amir_pack_aux(hdr, fx):
    return ((hdr & 65535) | al_wrap(((fx & 65535) << 16)))

# Update packed header-word (`hdr`) and proven-fixnum (`fx`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering.
def xav_amir_step_aux(ins, prev_ins, prev_aux, aux, vk, wmask):
    op = head(ins)
    notw = ((wmask ^ 65535) & 65535)
    h0 = (aux & notw)
    fx0 = ((aux >> 16) & notw)
    h1 = ((h0 | xav_bit(nth(1, ins))) if ((op == 2) and ((nth(3, ins) == -5) or (nth(3, ins) == -2) or (nth(3, ins) == -1)) and (not (nth(2, ins) == 4)) and (not (nth(2, ins) == 5)) and (not (xav_vk_get(vk, nth(2, ins)) == 2))) else ((h0 | xav_bit(nth(1, ins))) if ((op == 1) and al_truthy(xav_amir_hdr_has_p(aux, nth(2, ins)))) else h0))
    fx1 = ((fx0 | xav_bit(nth(1, ins))) if ((op == 34) and (nth(2, ins) == 3)) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 4) and ((nth(2, ins) % 8) == 0)) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 31) and ((nth(2, ins) & 7) == 0)) else ((fx0 | xav_bit(nth(1, ins))) if (((op == 24) or (op == 27)) and (nth(1, ins) == nth(2, ins))) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 77) and (nth(3, ins) == 8)) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 1) and al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 37) and (al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) or al_truthy(xav_amir_fx_has_p(aux, nth(2, ins))))) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 12) and (nth(2, ins) == 8) and (not (prev_ins is None)) and (head(prev_ins) == 35) and (nth(1, prev_ins) == nth(1, ins)) and (nth(2, prev_ins) == 8) and al_truthy(xav_amir_hdr_has_p(prev_aux, nth(1, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if ((op == 14) and (nth(3, ins) == -8) and (not (prev_ins is None)) and (head(prev_ins) == 35) and (nth(1, prev_ins) == nth(2, ins)) and (nth(2, prev_ins) == 8) and al_truthy(xav_amir_hdr_has_p(prev_aux, nth(2, ins)))) else fx0)))))))))
    return xav_amir_pack_aux(h1, fx1)

# Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags.
def xav_amir_cs_saved_bit(r):
    match r:
        case 3:
            return 8
        case 14:
            return 16
        case 15:
            return 32
        case _:
            return 0

# Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags.
def xav_amir_cs_dirty_bit(r):
    match r:
        case 3:
            return 64
        case 14:
            return 128
        case 15:
            return 256
        case _:
            return 0

# AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!)
def xav_amir_is_gc_slot_p(framed, has_pushi, nslots, off):
    return ((((nslots > 0) and ((off <= -16) and (off >= al_wrap((-8 * al_wrap((nslots + 1))))))) if al_truthy(has_pushi) else None) if al_truthy(framed) else None)

# Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data.
def xav_amir_taint_gc_range(lo, hi, gc_lo, rslots):
    alo = (lo if (lo > gc_lo) else gc_lo)
    ahi = (hi if (hi < -8) else -8)
    if (alo >= ahi):
        return rslots
    else:
        return xav_taint_gc_loop(xav_align_down_8(alo), xav_align_down_8(al_wrap((ahi - 1))), rslots)

# Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
def xav_amir_rslots_has_gc_loop(ks, framed, has_pushi, nslots):
    if (ks is None):
        return None
    elif al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nslots, head(ks))):
        return True
    else:
        return xav_amir_rslots_has_gc_loop(tail(ks), framed, has_pushi, nslots)

# Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint.
def xav_amir_rslots_has_gc_p(rslots, framed, has_pushi, nslots):
    if ((not al_truthy(framed)) or (not al_truthy(has_pushi)) or (nslots <= 0) or (al_len(rslots) == 0)):
        return None
    else:
        return xav_amir_rslots_has_gc_loop(map_keys(rslots), framed, has_pushi, nslots)

# Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register.
def xav_amir_soffs_overlap_p(ks, soffs, lo, hi):
    if (ks is None):
        return None
    else:
        off = soffs.get(head(ks))
        if ((lo < al_wrap((off + 8))) and (hi > off)):
            return True
        else:
            return xav_amir_soffs_overlap_p(tail(ks), soffs, lo, hi)

# Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps.
def xav_amir_soffs_eq_loop(ks, a, b):
    if (ks is None):
        return True
    elif ((head(ks) in b) and (a.get(head(ks)) == b.get(head(ks)))):
        return xav_amir_soffs_eq_loop(tail(ks), a, b)
    else:
        return None

# Return true when two callee-saved register offset maps have identical entries.
def xav_amir_soffs_eq_p(a, b):
    return (xav_amir_soffs_eq_loop(map_keys(a), a, b) if (al_len(a) == al_len(b)) else None)

# Check structural equality of two 9-field AIR MIR abstract states to detect worklist fixed-point convergence.
def xav_amir_st_eq_p(s1, s2):
    return ((((((((xav_amir_soffs_eq_p(nth(7, s1), nth(7, s2)) if al_truthy(xav_set_eq_p(nth(6, s1), nth(6, s2))) else None) if (nth(8, s1) == nth(8, s2)) else None) if (nth(5, s1) == nth(5, s2)) else None) if (nth(4, s1) == nth(4, s2)) else None) if (nth(3, s1) == nth(3, s2)) else None) if (nth(2, s1) == nth(2, s2)) else None) if (nth(1, s1) == nth(1, s2)) else None) if (nth(0, s1) == nth(0, s2)) else None)

# Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots MUST match!
def xav_amir_st_merge(old, new, fn_name, blk):
    rsp1 = nth(0, old)
    rsp2 = nth(0, new)
    ns1 = nth(1, old)
    ns2 = nth(1, new)
    fl1 = nth(2, old)
    fl2 = nth(2, new)
    if (not (rsp1 == rsp2)):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR stack depth mismatch at merge (" + str(rsp1) + " vs " + str(rsp2) + ")"))
    elif (not ((fl1 & 63) == (fl2 & 63))):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR frame state mismatch at merge (" + str((fl1 & 63)) + " vs " + str((fl2 & 63)) + ")"))
    elif (al_truthy(xav_flag_p(fl1, 2)) and (not (ns1 == ns2))):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR nslots mismatch at merge (" + str(ns1) + " vs " + str(ns2) + ")"))
    elif (not al_truthy(xav_amir_soffs_eq_p(nth(7, old), nth(7, new)))):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR saved-root slot offsets mismatch at merge"))
    else:
        struct_fl = (fl1 & 63)
        dirty_fl = ((fl1 | fl2) & 448)
        pro_fl = ((fl1 & fl2) & 512)
        mfl = (struct_fl | (dirty_fl | pro_fl))
        return (True, xav_amir_mk_st(rsp1, ns1, mfl, (nth(3, old) & nth(3, new)), (nth(4, old) & nth(4, new)), xav_vk_join(nth(5, old), nth(5, new)), xav_map_union(nth(6, old), nth(6, new)), nth(7, old), (nth(8, old) & nth(8, new))))

# Update value-kind & raw-slots for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
def xav_amir_update_vkind(ins, prev_ins, prev_vk, prev_aux, rsp, framed, has_pushi, nslots, amask, aux, vk, rslots):
    op = head(ins)
    gc_lo = al_wrap((-8 * al_wrap((nslots + 1))))
    match op:
        case 140:
            return (xav_vk_set(vk, nth(2, ins), 2), rslots)
        case 141 | 143:
            return (xav_vk_set(vk, nth(1, ins), 2), rslots)
        case 145:
            return (xav_vk_set(vk, nth(2, ins), 2), rslots)
        case 142:
            base = nth(1, ins)
            off = nth(2, ins)
            imm = nth(3, ins)
            if (al_truthy(framed) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                if (((roff & 7) == 0) and (roff <= -16)):
                    if ((imm == 7) or ((imm % 8) == 0)):
                        return (vk, (map_del(rslots, roff) if (roff in rslots) else rslots))
                    else:
                        return (vk, map_put(rslots, roff, True))
                elif (al_truthy(has_pushi) and (nslots > 0)):
                    return (vk, xav_amir_taint_gc_range(roff, al_wrap((roff + 8)), gc_lo, rslots))
                else:
                    return (vk, rslots)
            else:
                return (vk, rslots)
        case 144:
            base = nth(1, ins)
            off = nth(2, ins)
            if (al_truthy(framed) and al_truthy(has_pushi) and (nslots > 0) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                return (vk, xav_amir_taint_gc_range(roff, al_wrap((roff + 2)), gc_lo, rslots))
            else:
                return (vk, rslots)
        case 148:
            return (xav_vk_set(vk, nth(1, ins), 3), rslots)
        case 150:
            return (vk, rslots)
        case 12:
            dst = nth(1, ins)
            imm = nth(2, ins)
            if ((imm == 8) and (not (prev_ins is None)) and (head(prev_ins) == 35) and (nth(1, prev_ins) == dst) and (nth(2, prev_ins) == 8) and al_truthy(xav_amir_hdr_has_p(prev_aux, dst))):
                return (xav_vk_set(vk, dst, 1), rslots)
            else:
                return xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, None)
        case 37:
            d = nth(1, ins)
            s = nth(2, ins)
            is_const_fx = ((al_or((xav_amir_fx_has_p(aux, d) if (nth(1, prev_ins) == s) else None), lambda: (xav_amir_fx_has_p(aux, s) if (nth(1, prev_ins) == d) else None)) if (head(prev_ins) == 4) else None) if (not (prev_ins is None)) else None)
            if al_truthy(is_const_fx):
                return (xav_vk_set(vk, d, 1), rslots)
            else:
                return xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, None)
        case 11:
            dst = nth(1, ins)
            imm = nth(2, ins)
            if ((not ((amask & xav_bit(dst)) == 0)) and (imm >= 1) and (imm <= 6)):
                return (xav_vk_set(vk, dst, 1), rslots)
            else:
                return xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, None)
        case 14:
            dst = nth(1, ins)
            base = nth(2, ins)
            disp = nth(3, ins)
            if (((not ((amask & xav_bit(base)) == 0)) and (not ((disp & 7) == 0))) or ((disp == -8) and (not (prev_ins is None)) and (head(prev_ins) == 35) and (nth(1, prev_ins) == base) and (nth(2, prev_ins) == 8) and al_truthy(xav_amir_hdr_has_p(prev_aux, base)))):
                return (xav_vk_set(vk, dst, 1), rslots)
            else:
                return xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, None)
        case 2:
            dst = nth(1, ins)
            base = nth(2, ins)
            off = nth(3, ins)
            if (al_truthy(framed) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                if (((roff & 7) == 0) and (roff <= -16)):
                    return (xav_vk_set(vk, dst, (2 if (roff in rslots) else (1 if al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nslots, roff)) else 3))), rslots)
                else:
                    return (xav_vk_set(vk, dst, 3), rslots)
            else:
                return (xav_vk_set(vk, dst, 3), rslots)
        case 3:
            base = nth(1, ins)
            off = nth(2, ins)
            src = nth(3, ins)
            if (al_truthy(framed) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                if (((roff & 7) == 0) and (roff <= -16)):
                    sk = xav_vk_get(vk, src)
                    if ((sk == 2) or (sk == 0)):
                        return (vk, map_put(rslots, roff, True))
                    else:
                        return (vk, (map_del(rslots, roff) if (roff in rslots) else rslots))
                elif (al_truthy(has_pushi) and (nslots > 0)):
                    return (vk, xav_amir_taint_gc_range(roff, al_wrap((roff + 8)), gc_lo, rslots))
                else:
                    return (vk, rslots)
            else:
                return (vk, rslots)
        case 39 | 136:
            base = nth(1, ins)
            off = nth(2, ins)
            width = (4 if (op == 136) else 1)
            if (al_truthy(framed) and al_truthy(has_pushi) and (nslots > 0) and ((base == 5) or (base == 4))):
                roff = (off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))
                return (vk, xav_amir_taint_gc_range(roff, al_wrap((roff + width)), gc_lo, rslots))
            else:
                return (vk, rslots)
        case 72 | 73 | 74:
            base = nth(1, ins)
            off = nth(2, ins)
            d = (0 if (op == 74) else nth(3, ins))
            nrslots = ((lambda roff: xav_amir_taint_gc_range(roff, al_wrap((roff + 8)), gc_lo, rslots))((off if (base == 5) else al_wrap((al_wrap((rsp + 8)) + off)))) if (al_truthy(framed) and al_truthy(has_pushi) and (nslots > 0) and ((base == 5) or (base == 4))) else rslots)
            return (xav_vk_set(vk, d, 3), nrslots)
        case _:
            return xav_update_vkind(ins, prev_ins, prev_vk, rsp, framed, nslots, vk, rslots, None)

# Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
def xav_amir_step_inst(ins, prev_ins, prev_vk, prev_aux, st, fn_name, idx, meta_ngc, is_jtbl_last, l2b, rt_tbls):
    op = head(ins)
    rsp = nth(0, st)
    nslots = nth(1, st)
    flags = nth(2, st)
    amask = nth(3, st)
    r12b = nth(4, st)
    vk = nth(5, st)
    rslots = nth(6, st)
    soffs = nth(7, st)
    aux = nth(8, st)
    framed = xav_flag_p(flags, 1)
    has_pushi = xav_flag_p(flags, 2)
    rbp_saved = xav_flag_p(flags, 4)
    in_gc_pro = xav_flag_p(flags, 512)
    strict_noalloc = nth(0, rt_tbls)
    _rmask, wmask, _xrm, _xwm = xav_amir_rw_masks(ins)
    mkind, base, disp, width = xav_amir_mem_info(ins)
    is_wr = ((mkind == 3) or ((mkind == 4) or (mkind == 5)))
    is_flt = (mkind == 5)
    is_sib_wr = (mkind == 7)
    is_bd = ((mkind >= 1) and (mkind <= 5))
    rbp_off = (disp if (base == 5) else al_wrap((al_wrap((rsp + 8)) + disp)))
    rbp_end = al_wrap((rbp_off + width))
    gc_lo = al_wrap((-8 * al_wrap((nslots + 1))))
    is_uncounted_cs_save = ((((nslots == 0) and ((op == 3) and ((base == 5) and ((not (xav_amir_cs_saved_bit(nth(3, ins)) == 0)) and ((not al_truthy(xav_flag_p(flags, xav_amir_cs_saved_bit(nth(3, ins))))) and (not al_truthy(xav_flag_p(flags, xav_amir_cs_dirty_bit(nth(3, ins)))))))))) if al_truthy(has_pushi) else None) if al_truthy(framed) else None)
    if (al_truthy(is_sib_wr) and ((base == 5) or (base == 4))):
        return (None, st, (fn_name + "@" + str(idx) + ": forbidden SIB store via " + xav_reg_name(base)))
    elif (al_truthy(is_bd) and (not al_truthy(framed)) and (base == 4) and (disp < 0)):
        return (None, st, (fn_name + "@" + str(idx) + ": unframed access [rsp+" + str(disp) + "] below rsp"))
    elif (al_truthy(is_bd) and (not al_truthy(framed)) and al_truthy(is_wr) and (base == 4) and al_truthy(((al_wrap((al_wrap((rsp + disp)) + width)) > -8) if al_truthy(rbp_saved) else (al_wrap((al_wrap((rsp + disp)) + width)) > 0)))):
        return (None, st, (fn_name + "@" + str(idx) + ": unframed write overlaps saved rbp/caller frame"))
    elif (al_truthy(is_bd) and (not al_truthy(framed)) and al_truthy(is_wr) and (base == 5)):
        return (None, st, (fn_name + "@" + str(idx) + ": unframed write through caller [rbp+" + str(disp) + "]"))
    elif (al_truthy(is_bd) and al_truthy(framed) and ((base == 5) or (base == 4)) and (rbp_off < al_wrap((rsp + 8)))):
        return (None, st, (fn_name + "@" + str(idx) + ": frame access below current rsp"))
    elif (al_truthy(is_bd) and al_truthy(framed) and al_truthy(is_wr) and ((base == 5) or (base == 4)) and (rbp_end > -8)):
        return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)"))
    elif (al_truthy(is_bd) and al_truthy(framed) and al_truthy(is_wr) and ((base == 5) or (base == 4)) and (not al_truthy(is_uncounted_cs_save)) and al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, rbp_off, rbp_end))):
        return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 write overwrites saved callee-saved register slot"))
    elif (al_truthy(is_bd) and al_truthy(framed) and al_truthy(has_pushi) and al_truthy(is_flt) and ((base == 5) or (base == 4)) and (nslots > 0) and (rbp_off < -8) and (rbp_end > gc_lo)):
        return (None, st, (fn_name + "@" + str(idx) + ": R2 violation: unboxed float/SIMD write overlaps GC-root slots"))
    elif (not ((wmask & 8192) == 0)):
        return (None, st, (fn_name + "@" + str(idx) + ": forbidden write to nursery limit reg r13"))
    elif ((not ((wmask & 4096) == 0)) and (not (((op == 11) and (nth(1, ins) == 12) and (nth(2, ins) > 0) and ((nth(2, ins) & 7) == 0)) or ((op == 14) and (nth(1, ins) == 12) and (not ((amask & xav_bit(nth(2, ins))) == 0)) and (nth(3, ins) > 0) and ((nth(3, ins) & 7) == 0)) or ((op == 1) and (nth(1, ins) == 12) and (not ((r12b & xav_bit(nth(2, ins))) == 0)))))):
        return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to nursery pointer r12"))
    elif ((not ((wmask & 32) == 0)) and (not (((op == 1) and (nth(1, ins) == 5) and (nth(2, ins) == 4) and (not al_truthy(framed)) and (rsp == -8) and al_truthy(rbp_saved)) or ((op == 19) and (nth(1, ins) == 5) and al_truthy(rbp_saved) and (rsp == -8))))):
        return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to frame pointer rbp"))
    else:
        w_cs = (wmask & 49160)
        saved_cs_regs = ((8 if al_truthy(xav_flag_p(flags, 8)) else 0) | ((16384 if al_truthy(xav_flag_p(flags, 16)) else 0) | (32768 if al_truthy(xav_flag_p(flags, 32)) else 0)))
        unsaved_w = (w_cs & (saved_cs_regs ^ 65535))
        if (not (unsaved_w == 0)):
            return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 violation: write to unsaved callee-saved reg " + xav_reg_name(xav_first_bit_loop(unsaved_w, 0))))
        else:
            is_rest_3 = ((op == 2) and ((nth(1, ins) == 3) and ((nth(2, ins) == 5) and ((3 in soffs) and (nth(3, ins) == soffs.get(3))))))
            is_rest_14 = ((op == 2) and ((nth(1, ins) == 14) and ((nth(2, ins) == 5) and ((14 in soffs) and (nth(3, ins) == soffs.get(14))))))
            is_rest_15 = ((op == 2) and ((nth(1, ins) == 15) and ((nth(2, ins) == 5) and ((15 in soffs) and (nth(3, ins) == soffs.get(15))))))
            f1 = (xav_flag_clr(flags, 64) if al_truthy(is_rest_3) else (xav_flag_set(flags, 64) if (not ((wmask & 8) == 0)) else flags))
            f2 = (xav_flag_clr(f1, 128) if al_truthy(is_rest_14) else (xav_flag_set(f1, 128) if (not ((wmask & 16384) == 0)) else f1))
            f3 = (xav_flag_clr(f2, 256) if al_truthy(is_rest_15) else (xav_flag_set(f2, 256) if (not ((wmask & 32768) == 0)) else f2))
            f4 = (xav_flag_set(f3, xav_amir_cs_saved_bit(nth(3, ins))) if al_truthy(is_uncounted_cs_save) else f3)
            soffs1 = (map_put(soffs, nth(3, ins), disp) if al_truthy(is_uncounted_cs_save) else soffs)
            w12 = (not ((wmask & 4096) == 0))
            notw = ((wmask ^ 65535) & 65535)
            am1 = (lambda a0: ((a0 | xav_bit(nth(1, ins))) if ((op == 1) and (not ((amask & xav_bit(nth(2, ins))) == 0))) else ((a0 | xav_bit(nth(1, ins))) if ((op == 14) and (not ((amask & xav_bit(nth(2, ins))) == 0)) and (nth(3, ins) >= 0) and ((nth(3, ins) & 7) == 0)) else a0)))(((amask & notw) | 4096))
            b1 = (0 if al_truthy(w12) else (lambda b0: ((b0 | xav_bit(nth(1, ins))) if ((op == 14) and (not ((amask & xav_bit(nth(2, ins))) == 0)) and (nth(3, ins) > 0) and ((nth(3, ins) & 7) == 0)) else ((b0 | xav_bit(nth(1, ins))) if ((op == 11) and (nth(2, ins) > 0) and ((nth(2, ins) & 7) == 0) and ((not ((amask & xav_bit(nth(1, ins))) == 0)) or (not ((r12b & xav_bit(nth(1, ins))) == 0)))) else b0)))((r12b & notw)))
            aux1 = xav_amir_step_aux(ins, prev_ins, prev_aux, aux, vk, wmask)
            if (op == 18):
                r = nth(1, ins)
                nrsp = al_wrap((rsp - 8))
                if ((r == 5) and (al_truthy(framed) or (not (rsp == 0)) or al_truthy(rbp_saved))):
                    return (None, st, (fn_name + "@" + str(idx) + ": non-canonical push rbp"))
                elif (al_truthy(framed) and (not al_truthy(has_pushi)) and (rsp == -8)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: framed prologue must start with push-i nslots"))
                else:
                    poff = al_wrap((nrsp + 8))
                    csb = xav_amir_cs_saved_bit(r)
                    is_pro_save = ((((((xav_amir_is_gc_slot_p(framed, has_pushi, nslots, poff) if (not al_truthy(xav_flag_p(f4, csb))) else None) if (not (csb == 0)) else None) if (nslots > 0) else None) if al_truthy(in_gc_pro) else None) if al_truthy(has_pushi) else None) if al_truthy(framed) else None)
                    nfl = (xav_flag_set(f4, 4) if ((r == 5) and (not al_truthy(framed)) and (rsp == 0) and (not al_truthy(rbp_saved))) else (xav_flag_set(f4, csb) if al_truthy(is_pro_save) else xav_flag_clr(f4, 512)))
                    soffs2 = (map_put(soffs1, r, poff) if al_truthy(is_pro_save) else soffs1)
                    nrslots = ((lambda rk: (map_put(rslots, poff, True) if ((rk == 2) or (rk == 0)) else (map_del(rslots, poff) if (poff in rslots) else rslots)))(xav_vk_get(vk, r)) if (al_truthy(framed) and (not al_truthy(is_pro_save)) and (poff <= -16)) else rslots)
                    return (True, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1), None)
            elif (op == 20):
                imm = nth(1, ins)
                nrsp = al_wrap((rsp - 8))
                if (al_truthy(framed) and (not al_truthy(has_pushi)) and (rsp == -8)):
                    if (imm < 0):
                        return (None, st, (fn_name + "@" + str(idx) + ": negative prologue nslots " + str(imm)))
                    else:
                        return (True, xav_amir_mk_st(nrsp, imm, xav_flag_set(xav_flag_set(f4, 2), 512), am1, b1, vk, rslots, soffs1, aux1), None)
                else:
                    poff = al_wrap((nrsp + 8))
                    nfl = xav_flag_clr(f4, 512)
                    nrslots = (((map_del(rslots, poff) if (poff in rslots) else rslots) if ((imm == 7) or ((imm % 8) == 0)) else map_put(rslots, poff, True)) if al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nslots, poff)) else rslots)
                    return (True, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1), None)
            elif (op == 19):
                r = nth(1, ins)
                nrsp = al_wrap((rsp + 8))
                if (r == 4):
                    return (None, st, (fn_name + "@" + str(idx) + ": forbidden pop rsp"))
                elif (nrsp > 0):
                    return (None, st, (fn_name + "@" + str(idx) + ": pop underflow (rsp > 0)"))
                elif ((r == 5) and ((not al_truthy(rbp_saved)) or (not (rsp == -8)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": non-canonical pop rbp"))
                else:
                    poff = al_wrap((rsp + 8))
                    nfl = (xav_flag_clr(f4, 575) if (r == 5) else xav_flag_clr(f4, 512))
                    nsoffs = ({} if (r == 5) else soffs1)
                    nrslots = (map_del(rslots, poff) if (al_truthy(framed) and (poff in rslots)) else rslots)
                    pop_vk = (2 if (al_truthy(framed) and (poff in rslots)) else 3)
                    return (True, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, xav_vk_set(vk, r, pop_vk), nrslots, nsoffs, aux1), None)
            elif ((op == 1) and (nth(1, ins) == 5) and (nth(2, ins) == 4)):
                return (True, xav_amir_mk_st(rsp, nslots, xav_flag_set(f4, 1), am1, b1, vk, rslots, soffs1, aux1), None)
            elif ((op == 1) and (nth(1, ins) == 4) and (nth(2, ins) == 5)):
                if (not (al_truthy(framed) and al_truthy(rbp_saved))):
                    return (None, st, (fn_name + "@" + str(idx) + ": illegal mov rsp, rbp"))
                else:
                    return (True, xav_amir_mk_st(-8, nslots, xav_flag_clr(f4, 571), am1, b1, vk, {}, {}, aux1), None)
            elif ((op == 12) and (nth(1, ins) == 4)):
                k = nth(2, ins)
                if (al_truthy(framed) and (not al_truthy(has_pushi)) and (rsp == -8)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: framed prologue missing push-i nslots"))
                elif ((k < 0) or (not ((k & 7) == 0))):
                    return (None, st, (fn_name + "@" + str(idx) + ": invalid sub rsp, " + str(k)))
                else:
                    nrsp = al_wrap((rsp - k))
                    nrslots = (xav_amir_taint_gc_range(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), gc_lo, rslots) if (al_truthy(framed) and al_truthy(has_pushi) and (nslots > 0)) else rslots)
                    return (True, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1), None)
            elif ((op == 11) and (nth(1, ins) == 4)):
                k = nth(2, ins)
                nrsp = al_wrap((rsp + k))
                if ((k < 0) or (not ((k & 7) == 0)) or (nrsp > 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": invalid add rsp, " + str(k)))
                else:
                    return (True, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1), None)
            elif ((op == 9) or (op == 59)):
                tgt = (nth(1, ins) if (op == 9) else None)
                is_trap = (xav_trap_label_p(tgt) if (not (tgt is None)) else None)
                is_gc_call = ((not al_truthy(is_trap)) and ((tgt is None) or (not (tgt in strict_noalloc))))
                if ((rsp > 0) or (not ((rsp & 7) == 0))):
                    return (None, st, (fn_name + "@" + str(idx) + ": unaligned/positive rsp=" + str(rsp) + " at call"))
                elif al_truthy(is_trap):
                    return (True, st, None)
                elif (al_truthy(is_gc_call) and (not (al_truthy(framed) and al_truthy(has_pushi)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: GC-capable call " + ("<indirect>" if (tgt is None) else tgt) + " without counted frame header"))
                elif (al_truthy(is_gc_call) and (meta_ngc > 0) and (nslots < meta_ngc)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: push-i nslots=" + str(nslots) + " smaller than required GC slots " + str(meta_ngc)))
                elif (al_truthy(is_gc_call) and (nslots > 0) and (rsp > al_wrap((-8 * al_wrap((nslots + 2)))))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: nslots=" + str(nslots) + " exceeds allocated stack rsp=" + str(rsp)))
                elif (al_truthy(is_gc_call) and (nslots > 0) and al_truthy(xav_amir_rslots_has_gc_p(rslots, framed, has_pushi, nslots))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R1 violation: raw/uninit value live in GC-root slot at call " + ("<indirect>" if (tgt is None) else tgt)))
                elif (al_truthy(is_gc_call) and (nslots > 0) and ((al_truthy(xav_flag_p(f4, 8)) and (xav_vk_get(vk, 3) == 2)) or (al_truthy(xav_flag_p(f4, 16)) and (xav_vk_get(vk, 14) == 2)) or (al_truthy(xav_flag_p(f4, 32)) and (xav_vk_get(vk, 15) == 2)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R1 violation: raw unboxed value in callee-saved GC root reg at call " + ("<indirect>" if (tgt is None) else tgt)))
                else:
                    gset, _gclr, _xset, _xclr = xav_call_clobber_masks(tgt, rt_tbls, {})
                    is_alloc_call = ((tgt == "rt_alloc") or (tgt == "rt_alloc_slow"))
                    is_f64abi_tgt = (xav_str_ends_with_p(tgt, "$f64") if stringp(tgt) else None)
                    is_user_call = ((not al_truthy(is_f64abi_tgt)) and ((tgt is None) or ((tgt == "rt_call_clo") or ((tgt == "rt_b_apply") or (not al_truthy(xav_str_starts_with_p(tgt, "rt_")))))))
                    ret_vk = (2 if (al_truthy(is_f64abi_tgt) or al_truthy(is_alloc_call) or (tgt == "rt_val_to_i64")) else 1)
                    vk0 = xav_vk_clobber_mask_loop(vk, gset, 0)
                    vk1a = xav_vk_set(vk0, 0, ret_vk)
                    vk1 = (xav_vk_set(xav_vk_set(xav_vk_set(vk1a, 2, 1), 1, 1), 8, 1) if al_truthy(is_user_call) else vk1a)
                    nam = ((4097 if al_truthy(is_alloc_call) else 4096) if al_truthy(is_gc_call) else ((am1 & 53256) | 4096))
                    nb1 = (0 if al_truthy(is_gc_call) else (b1 & 53256))
                    naux = xav_amir_pack_aux(0, ((aux1 >> 16) & 49160))
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), nam, nb1, vk1, rslots, soffs1, naux), None)
            elif (op == 21):
                if (not (rsp == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: ret with non-zero rsp=" + str(rsp)))
                elif (al_truthy(framed) or al_truthy(rbp_saved)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: ret with unpopped frame"))
                elif (not ((f4 & 448) == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: ret with unrestored callee-saved reg"))
                else:
                    return (True, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1), None)
            elif ((op == 7) or (op == 8)):
                tgt = nth(1, ins)
                if ((xav_lbl_key(tgt) in l2b) or al_truthy(xav_trap_label_p(tgt))):
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1), None)
                elif (not (rsp == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: tail jmp to " + str(tgt) + " with rsp=" + str(rsp)))
                elif (al_truthy(framed) or al_truthy(rbp_saved)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: tail jmp to " + str(tgt) + " with unpopped frame"))
                elif (not ((f4 & 448) == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: tail jmp to " + str(tgt) + " with dirty callee-saved reg"))
                else:
                    return (True, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1), None)
            elif (op == 60):
                if al_truthy(is_jtbl_last):
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1), None)
                elif (not (rsp == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: indirect tail jmp-r with rsp=" + str(rsp)))
                elif (al_truthy(framed) or al_truthy(rbp_saved)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: indirect tail jmp-r with unpopped frame"))
                elif (not ((f4 & 448) == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
                else:
                    return (True, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1), None)
            else:
                if (not ((wmask & 16) == 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to rsp"))
                else:
                    nvk, nrslots = xav_amir_update_vkind(ins, prev_ins, prev_vk, prev_aux, rsp, framed, has_pushi, nslots, amask, aux, vk, rslots)
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1), None)

# Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
def xav_vk_clobber_mask_loop(vk, mask, r):
    if (r >= 16):
        return vk
    else:
        vk1 = (xav_vk_set(vk, r, 2) if (not ((mask & xav_bit(r)) == 0)) else vk)
        return xav_vk_clobber_mask_loop(vk1, mask, al_wrap((r + 1)))

# Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
def xav_amir_exec_blk(idx, end, imap, st, fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, catch_edges, prev_ins, prev_vk, prev_aux):
    if (idx >= end):
        return (True, st, catch_edges, None)
    else:
        ins = imap.get(idx)
        is_last = (idx == al_wrap((end - 1)))
        cur_vk = nth(5, st)
        cur_aux = nth(8, st)
        ok, nst, err = xav_amir_step_inst(ins, prev_ins, prev_vk, prev_aux, st, fn_name, idx, meta_ngc, (is_jtbl if al_truthy(is_last) else None), l2b, rt_tbls)
        if (ok is None):
            return (None, st, catch_edges, err)
        else:
            ce2 = ((lambda hblk: (lambda hvk: (lambda hst: cons(cons(hblk, hst), catch_edges))(xav_amir_mk_st(nth(0, nst), nth(1, nst), xav_flag_clr(nth(2, nst), 512), 4096, 0, hvk, nth(6, nst), nth(7, nst), xav_amir_pack_aux(0, ((nth(8, nst) >> 16) & 49160)))))(xav_vk_set(xav_vk_clobber_mask_loop(nth(5, nst), 4038, 0), 0, 1)))(l2b.get(xav_lbl_key(nth(2, ins)))) if ((head(ins) == 15) and (xav_lbl_key(nth(2, ins)) in l2b)) else catch_edges)
            return xav_amir_exec_blk(al_wrap((idx + 1)), end, imap, nst, fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, ce2, ins, cur_vk, cur_aux)

# Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
def xav_amir_prop_edges(edges, in_states, wl, fn_name):
    if (edges is None):
        return (True, in_states, wl, None)
    else:
        e = head(edges)
        tgt = head(e)
        st = tail(e)
        if (not (tgt in in_states)):
            return xav_amir_prop_edges(tail(edges), map_put(in_states, tgt, st), cons(tgt, wl), fn_name)
        else:
            ok, mrg = xav_amir_st_merge(in_states.get(tgt), st, fn_name, tgt)
            if (ok is None):
                return (None, in_states, wl, mrg)
            elif al_truthy(xav_amir_st_eq_p(in_states.get(tgt), mrg)):
                return xav_amir_prop_edges(tail(edges), in_states, wl, fn_name)
            else:
                return xav_amir_prop_edges(tail(edges), map_put(in_states, tgt, mrg), cons(tgt, wl), fn_name)

# Pair each successor block ID in `succs` with the same outgoing MIR state `st`.
def xav_amir_make_edges(succs, st, acc):
    if (succs is None):
        return acc
    else:
        return xav_amir_make_edges(tail(succs), st, cons(cons(head(succs), st), acc))

# Recognize AIR switch jump-table dispatch:
#   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
# Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!).
def xav_amir_jtbl_find_mov(imap, start_idx, cur_idx, dst_reg, rem):
    if ((cur_idx < start_idx) or (rem < 0)):
        return None
    else:
        ins = imap.get(cur_idx)
        if ((head(ins) == 44) and (nth(1, ins) == dst_reg)):
            if (cur_idx > start_idx):
                i2 = imap.get(al_wrap((cur_idx - 1)))
                if ((head(i2) == 15) and (nth(1, i2) == nth(2, ins)) and stringp(nth(2, i2)) and al_truthy(xav_str_starts_with_p(nth(2, i2), "xjtbl_"))):
                    return nth(2, i2)
                else:
                    return None
            else:
                return None
        else:
            _r, wm, _xr, _xw = xav_amir_rw_masks(ins)
            if (not ((wm & xav_bit(dst_reg)) == 0)):
                return None
            else:
                return xav_amir_jtbl_find_mov(imap, start_idx, al_wrap((cur_idx - 1)), dst_reg, al_wrap((rem - 1)))

# Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
def xav_amir_collect_xjta_loop(llist, l2b, acc):
    if (llist is None):
        return acc
    else:
        lbl = head(llist)
        if (stringp(lbl) and (al_truthy(xav_str_starts_with_p(lbl, "xjta_")) or al_truthy(xav_str_starts_with_p(lbl, "xjtd_")))):
            return xav_amir_collect_xjta_loop(tail(llist), l2b, cons(l2b.get(xav_lbl_key(lbl)), acc))
        else:
            return xav_amir_collect_xjta_loop(tail(llist), l2b, acc)

# Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) to all `xjta_*`/`xjtd_*` arms.
def xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name):
    br = bmap.get(b)
    s = nth(0, br)
    e = nth(1, br)
    last_idx = al_wrap((e - 1))
    ins = imap.get(last_idx)
    op = head(ins)
    if (op == 60):
        tlbl = xav_amir_jtbl_find_mov(imap, s, al_wrap((last_idx - 1)), nth(1, ins), 3)
        if (not (tlbl is None)):
            js = xav_amir_collect_xjta_loop(llist, l2b, None)
            if (js is None):
                return (None, None, None)
            else:
                return (js, True, None)
        else:
            return xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
    else:
        return xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)

# Path-sensitive fixnum tag-guard check: if block ends in
#   (13 r 7) (5 "ne" slow)
#   OR [(1 tmp r)] (31 tmp 7) (28 tmp tmp | 10 tmp 0) (5 "ne" slow)
# AND the taken target block `slow` is strictly distinct from `fall-blk` (b+1),
# then on the fallthrough successor (b+1), (r & 7) == 0 is proven (r is a fixnum!).
def xav_amir_fallthrough_fx_reg(imap, s, e, l2b, fall_blk):
    i0 = al_wrap((e - 1))
    if (i0 < al_wrap((s + 1))):
        return -1
    else:
        ins0 = imap.get(i0)
        ins1 = imap.get(al_wrap((i0 - 1)))
        ne_ok = (((lambda tk: ((tk in l2b) and (not (l2b.get(tk) == fall_blk))))(xav_lbl_key(nth(2, ins0))) if (nth(1, ins0) == "ne") else None) if (head(ins0) == 5) else None)
        if (not al_truthy(ne_ok)):
            return -1
        elif ((head(ins1) == 13) and (nth(2, ins1) == 7)):
            return nth(1, ins1)
        elif (i0 >= al_wrap((s + 2))):
            ins2 = imap.get(al_wrap((i0 - 2)))
            if ((((head(ins1) == 28) and (nth(1, ins1) == nth(2, ins1))) or ((head(ins1) == 10) and (nth(2, ins1) == 0))) and (head(ins2) == 31) and (nth(1, ins2) == nth(1, ins1)) and (nth(2, ins2) == 7)):
                tmp = nth(1, ins2)
                if (al_wrap((i0 - 3)) >= s):
                    ins3 = imap.get(al_wrap((i0 - 3)))
                    if ((head(ins3) == 1) and (nth(1, ins3) == tmp)):
                        return nth(2, ins3)
                    else:
                        return tmp
                else:
                    return tmp
            else:
                return -1
        else:
            return -1

# Build successor state edges for a block while marking `fx-reg` as a proven fixnum on the fallthrough edge after a validated fixnum tag guard.
def xav_amir_make_edges_fx(succs, st, fall_blk, fx_reg, acc):
    if (succs is None):
        return acc
    else:
        sb = head(succs)
        est = ((lambda aux: (lambda naux: xav_amir_mk_st(nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st), nth(6, st), nth(7, st), naux))(xav_amir_pack_aux((aux & 65535), ((aux >> 16) | xav_bit(fx_reg)))))(nth(8, st)) if ((fx_reg >= 0) and (sb == fall_blk)) else st)
        return xav_amir_make_edges_fx(tail(succs), st, fall_blk, fx_reg, cons(cons(sb, est), acc))

# Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum fallthroughs, and catch edges.
def xav_amir_wl_loop(wl, nb, bmap, imap, llist, l2b, in_states, fn_name, meta_ngc, rt_tbls, steps):
    if (wl is None):
        return (True, "OK")
    elif (steps <= 0):
        return (None, (fn_name + ": AIR MIR CFG verifier exceeded iteration bound"))
    else:
        b = head(wl)
        rem = tail(wl)
        br = bmap.get(b)
        s = nth(0, br)
        e = nth(1, br)
        succs, is_jtbl, fall_err = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
        if (not (fall_err is None)):
            return (None, fall_err)
        else:
            ok_b, out_st, cedges, err_b = xav_amir_exec_blk(s, e, imap, in_states.get(b), fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, None, None, 0, 0)
            if (ok_b is None):
                return (None, err_b)
            else:
                fx_reg = xav_amir_fallthrough_fx_reg(imap, s, e, l2b, al_wrap((b + 1)))
                all_edges = xav_append_fast(xav_amir_make_edges_fx(succs, out_st, al_wrap((b + 1)), fx_reg, None), cedges)
                ok_p, is2, wl2, err_p = xav_amir_prop_edges(all_edges, in_states, rem, fn_name)
                if (ok_p is None):
                    return (None, err_p)
                else:
                    return xav_amir_wl_loop(wl2, nb, bmap, imap, llist, l2b, is2, fn_name, meta_ngc, rt_tbls, al_wrap((steps - 1)))

# Check entry stack guard (70 11 504) (22 4 11) (5 "be" "rt_sb_stack_err")
def xav_amir_has_guard_p(insts):
    if (insts is None):
        return None
    elif (pairp(tail(insts)) and pairp(tail(tail(insts))) and (head(insts) == [70, 11, 504]) and (nth(1, insts) == [22, 4, 11]) and (nth(2, insts) == [5, "be", "rt_sb_stack_err"])):
        return True
    else:
        return xav_amir_has_guard_p(tail(insts))

# Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts)
def xav_amir_verify_fn(fent, fn_entries, rt_tbls):
    if (not (pairp(fent) and (xav_list_len(fent) == 5))):
        return (None, "malformed AIR MIR function entry", 0)
    else:
        fn_name = str(nth(0, fent))
        meta_ngc = nth(1, fent)
        noguard_p = nth(3, fent)
        insts = nth(4, fent)
        if ((insts is None) or (not pairp(head(insts))) or (not (head(head(insts)) == 0))):
            return (None, (fn_name + ": AIR MIR function must start with (0 fn-lbl)"), 0)
        elif ((noguard_p is None) and (not al_truthy(xav_amir_has_guard_p(insts)))):
            return (None, (fn_name + ": missing entry stack guard (gs:[504])"), 0)
        else:
            local_lbls = xav_collect_labels_loop(insts, {})
            berr = xav_amir_check_bounds_loop(insts, 0, fn_name, local_lbls, fn_entries)
            if (not (berr is None)):
                return (None, berr, 0)
            else:
                idx_res = xav_index_fn_loop(insts, 0, {}, {}, None, {})
                n = nth(0, idx_res)
                imap = nth(1, idx_res)
                l2i = nth(2, idx_res)
                llist = nth(3, idx_res)
                bstarts = nth(4, idx_res)
                blk_res = xav_build_blocks_loop(0, n, bstarts, 0, 0, {}, {})
                nb = nth(0, blk_res)
                bmap = nth(1, blk_res)
                i2b = nth(2, blk_res)
                l2b = xav_map_lbls_to_blks(map_keys(l2i), l2i, i2b, {})
                in0 = map_put({}, 0, xav_amir_entry_st())
                ok, msg = xav_amir_wl_loop([0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, 40000)
                if al_truthy(ok):
                    return (True, "OK", n)
                else:
                    return (None, msg, n)

# Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
def xav_amir_collect_entries(fents, m):
    if (fents is None):
        return m
    else:
        fe = head(fents)
        nm = (str(nth(0, fe)) if pairp(fe) else None)
        return xav_amir_collect_entries(tail(fents), (m if (nm is None) else map_put(m, xav_lbl_key(nm), True)))

# Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
def xav_amir_verify_fns_loop(fents, fn_entries, rt_tbls, nf, ni):
    if (fents is None):
        return (True, "OK", nf, ni)
    else:
        ok, msg, cnt = xav_amir_verify_fn(head(fents), fn_entries, rt_tbls)
        if (ok is None):
            return (None, msg, nf, ni)
        else:
            return xav_amir_verify_fns_loop(tail(fents), fn_entries, rt_tbls, al_wrap((nf + 1)), al_wrap((ni + cnt)))

# Verify either an (air-module ...) OR a full (xa-air-mir-dump mode air-h air-l mir-fns)
# Returns (values ok-p msg air-fns mir-fns mir-insts)
def xav_verify_air_form(form):
    if (not pairp(form)):
        return (None, "AIR dump root must be a list", 0, 0, 0)
    elif (xav_air_id(head(form)) == "air-module"):
        ok, msg, nf = xav_air_verify_mod(form)
        return (ok, msg, nf, 0, 0)
    elif (xav_air_id(head(form)) == "xa-air-mir-dump"):
        if (not (xav_list_len(form) == 5)):
            return (None, "malformed xa-air-mir-dump (expected 5 elements)", 0, 0, 0)
        else:
            mode = nth(1, form)
            hmod = nth(2, form)
            lmod = nth(3, form)
            mir_fns = nth(4, form)
            ok_h, msg_h, nf_h = ((True, "OK", 0) if (hmod is None) else xav_air_verify_mod(hmod))
            if (ok_h is None):
                return (None, ("[" + str(mode) + " AIR-H] " + msg_h), 0, 0, 0)
            else:
                ok_l, msg_l, nf_l = ((True, "OK", 0) if (lmod is None) else xav_air_verify_mod(lmod))
                if (ok_l is None):
                    return (None, ("[" + str(mode) + " AIR-L] " + msg_l), nf_h, 0, 0)
                else:
                    fn_entries = xav_amir_collect_entries(mir_fns, {})
                    rt_tbls = xav_make_rt_tables()
                    ok_m, msg_m, m_fns, m_insts = ((True, "OK", 0, 0) if (mir_fns is None) else xav_amir_verify_fns_loop(mir_fns, fn_entries, rt_tbls, 0, 0))
                    if (ok_m is None):
                        return (None, ("[" + str(mode) + " MIR] " + msg_m), al_wrap((nf_h + nf_l)), m_fns, m_insts)
                    else:
                        return (True, "OK", al_wrap((nf_h + nf_l)), m_fns, m_insts)
    else:
        return (None, ("unknown AIR dump head: " + str(head(form))), 0, 0, 0)

# Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
# !caps: (!fs-ro !try)
def xav_verify_air_file(air_path):
    if (not al_truthy(xav_file_exists_p(air_path))):
        return (None, ("AIR file not found: " + air_path), 0, 0, 0)
    else:
        tr = xa_try((lambda : parse_lisp(read_file(air_path))))
        if (not (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))):
            return (None, ("AIR parse error in " + air_path + ": " + str(al_at(tr, 1))), 0, 0, 0)
        else:
            forms = al_at(tr, 1)
            if (forms is None):
                return (None, ("empty AIR file: " + air_path), 0, 0, 0)
            else:
                return xav_verify_air_form(head(forms))

# Compile a `.aln` source file through the compiler's AIR or M4b dump entrypoint into a temporary `.airdump` and run the full AIR+MIR verifier on it.
# !caps: (!fs-ro !exec !try)
def xav_verify_lisp_air(comp, lisp_path, td, tag, m4b_p):
    ap = xav_path_join(td, (tag + ".airdump"))
    fn_name = ("xa-dump-air-m4b-mir-to" if al_truthy(m4b_p) else "xa-dump-air-mir-to")
    ok_d, msg_d = xav_run_cmd([comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ap], ("dump-air " + tag))
    if (ok_d is None):
        return (None, msg_d, 0, 0, 0)
    else:
        return xav_verify_air_file(ap)

# Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
defmacro(xav_amir_neg, name(fn_lbl, meta_ngc, noguard, _rest, insts), quasiquote(cons(unquote(name), [sym("xa-air-mir-dump"), "neg", None, None, [[unquote(fn_lbl), unquote(meta_ngc), 80, unquote(noguard), [unquote_splicing(insts)]]]])))

# Return the built-in suite of fault-injected AIR-H/AIR-L (CFG, dominance, Rule P1) and lowered x86-64 MIR (R1-R4, laundering, jump-table) negative test cases.
def xav_air_negative_tests():
    return [cons("air-neg-missing-term", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]]]]]), cons("air-neg-mid-block-term", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("ret"), sym("x")], [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]], [sym("ret"), sym("x")]]]]), cons("air-neg-bad-jump-target", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("jump"), sym("nonexistent_blk")]]]]), cons("air-neg-bad-br-target", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("c"), sym("b1")], [sym("l.eq"), [sym("i"), 1], [sym("i"), 1]]], [sym("br"), sym("c"), sym("ok_blk"), sym("missing_else")]], [sym("block"), sym("ok_blk"), None, [sym("ret"), sym("x")]]]]), cons("air-neg-bad-block-arity", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("jump"), sym("join"), sym("x"), sym("x")]], [sym("block"), sym("join"), [[sym("y"), sym("val")]], [sym("ret"), sym("y")]]]]), cons("air-neg-dup-ssa-def", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]], [sym("="), [sym("v0"), sym("i64")], [sym("l.add"), sym("v0"), [sym("i"), 1]]], [sym("ret"), sym("x")]]]]), cons("air-neg-undef-ssa-use", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("v0"), sym("i64")], [sym("l.add"), sym("ghost_var"), [sym("i"), 1]]], [sym("ret"), sym("x")]]]]), cons("air-neg-non-dom-use", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("c"), sym("b1")], [sym("l.eq"), [sym("i"), 1], [sym("i"), 1]]], [sym("br"), sym("c"), sym("left"), sym("right")]], [sym("block"), sym("left"), None, [sym("="), [sym("lv"), sym("i64")], [sym("l.val.bits"), sym("x")]], [sym("jump"), sym("merge")]], [sym("block"), sym("right"), None, [sym("jump"), sym("merge")]], [sym("block"), sym("merge"), None, [sym("="), [sym("bad"), sym("i64")], [sym("l.add"), sym("lv"), [sym("i"), 1]]], [sym("ret"), sym("x")]]]]), cons("air-neg-p1-ptr-across-safepoint", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]], [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]], [sym("="), [sym("w"), sym("i64")], [sym("l.load"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 0]]], [sym("ret"), sym("r")]]]]), cons("air-neg-p1-untagged-alloc", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("p"), sym("ptr")], [sym("l.alloc"), [sym("i"), 24], [sym("i"), 0]]], [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]], [sym("ret"), sym("r")]]]]), cons("air-neg-p1-ptr-passed-to-call", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]], [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_b_print")], sym("p")]], [sym("ret"), sym("r")]]]]), cons("air-neg-p1-ptr-tailcall", [sym("air-module"), sym("m"), [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]], [sym("tailcall.rt"), [sym("sym"), sym("rt_b_print")], sym("p")]]]]), cons("air-neg-p1-lying-callee-attrs", [sym("air-module"), sym("m"), [sym("func"), sym("g"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("c"), sym("val")], [sym("h.cons"), sym("x"), sym("x")]], [sym("ret"), sym("c")]]], [sym("func"), sym("f"), [[sym("x"), sym("val")]], sym("->"), [sym("val")], [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]], [sym("="), [sym("r"), sym("val")], [sym("call"), [sym("sym"), sym("g")], sym("x")]], [sym("="), [sym("w"), sym("i64")], [sym("l.load"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 0]]], [sym("ret"), sym("r")]]]]), xav_amir_neg("air-mir-neg-fallthrough-eof", "xfn_aneg12", 0, True, [0, "xfn_aneg12"], [4, 0, 8]), xav_amir_neg("air-mir-neg-bad-jmp-target", "xfn_aneg13", 0, True, [0, "xfn_aneg13"], [7, 9999], [21]), xav_amir_neg("air-mir-neg-missing-guard", "xfn_aneg14", 0, None, [0, "xfn_aneg14"], [4, 0, 8], [21]), xav_amir_neg("air-mir-neg-stack-merge", "xfn_aneg15", 0, True, [0, "xfn_aneg15"], [10, 7, 0], [5, "e", 1], [18, 0], [0, 1], [21]), xav_amir_neg("air-mir-neg-r1-raw-gc-slot", "xfn_aneg16", 2, True, [0, "xfn_aneg16"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [92, 0, 7], [93, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-r1-raw-root-reg", "xfn_aneg17", 1, True, [0, "xfn_aneg17"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [140, "e", 3], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-r2-float-in-gc", "xfn_aneg18", 2, True, [0, "xfn_aneg18"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [92, 0, 7], [96, 5, -24, 0], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-r3-dirty-rbx", "xfn_aneg19", 1, True, [0, "xfn_aneg19"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 3, 16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-r3-write-retaddr", "xfn_aneg20", 1, True, [0, "xfn_aneg20"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 0, 0], [3, 5, 8, 0], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-r4-unframed-gc", "xfn_aneg21", 0, True, [0, "xfn_aneg21"], [12, 4, 8], [9, "rt_b_cons"], [11, 4, 8], [21]), xav_amir_neg("air-mir-neg-r4-nslots-oob", "xfn_aneg22", 40, True, [0, "xfn_aneg22"], [18, 5], [1, 5, 4], [20, 40], [18, 3], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-launder-shr8-sub8", "xfn_aneg23", 2, True, [0, "xfn_aneg23"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-launder-nil-imul", "xfn_aneg24", 2, True, [0, "xfn_aneg24"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [4, 11, 2], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-jtbl-clobber-spoof", "xfn_aneg25", 1, True, [0, "xfn_aneg25"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [15, 11, "xjtbl_0"], [44, 11, 11, 0], [4, 11, 12345], [60, 11], [0, "xjta_0"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-fx-guard-self-fallthrough", "xfn_aneg26", 2, True, [0, "xfn_aneg26"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [1, 11, 0], [31, 11, 7], [28, 11, 11], [5, "ne", 1], [0, 1], [4, 11, 2], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-r1-atomic-gc-slot", "xfn_aneg27", 2, True, [0, "xfn_aneg27"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 1], [72, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-hdr-mask-rbp-launder", "xfn_aneg28", 2, True, [0, "xfn_aneg28"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -1], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-nongc-call-clobbers-r12b", "xfn_aneg29", 2, True, [0, "xfn_aneg29"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 10, 12, 16], [9, "rt_b_equal"], [1, 12, 10], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-nongc-call-clobbers-amask", "xfn_aneg30", 2, True, [0, "xfn_aneg30"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 10, 12], [9, "rt_b_equal"], [11, 10, 1], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-call-clobbered-rcx-gc-slot", "xfn_aneg31", 2, True, [0, "xfn_aneg31"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [9, "rt_b_cons"], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]), xav_amir_neg("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32", 2, True, [0, "xfn_aneg32"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 10, 12, -4096], [14, 12, 10, 8], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21])]

# Run every AIR/MIR negative fault-injection test and fail if any malformed module is erroneously accepted.
# !caps: !io
def xav_run_air_neg_loop(tests, cnt, verbose):
    if (tests is None):
        return (True, cnt, None)
    else:
        tc = head(tests)
        tname = head(tc)
        form = tail(tc)
        ok, msg, _af, _mf, _mi = xav_verify_air_form(form)
        if al_truthy(ok):
            return (None, cnt, ("AIR negative test FAILED to reject: " + tname))
        else:
            if al_truthy(verbose):
                print(("  [OK-REJECT] " + tname + " -> " + msg))
            return xav_run_air_neg_loop(tail(tests), al_wrap((cnt + 1)), verbose)

# Return the four real `.aln` benchmark/example programs used for positive end-to-end AIR and AIR-M4b verifier self-tests.
def xav_air_self_test_targets():
    return [cons("hello_pure", "examples/hello_pure.aln"), cons("multicore_actors", "examples/multicore_actors.aln"), cons("verif_targets", "bench/verify/verif_targets.aln"), cons("mini_alien", "bench/mini_alien.aln")]

# Dump and verify every positive self-test target under both `--backend air` and `--backend air-m4b`, totaling verified AIR and MIR counts.
# !caps: (!io !fs-ro !exec !try)
def xav_run_air_pos_loop(targets, comp, td, tot_af, tot_mf, tot_mi, verbose):
    if (targets is None):
        return (True, tot_af, tot_mf, tot_mi, None)
    else:
        ent = head(targets)
        tag = head(ent)
        path = tail(ent)
        if (not al_truthy(xav_file_exists_p(path))):
            return (None, tot_af, tot_mf, tot_mi, ("AIR self-test target missing: " + path))
        else:
            ok1, m1, af1, mf1, mi1 = xav_verify_lisp_air(comp, path, td, (tag + "_air"), None)
            if (ok1 is None):
                return (None, tot_af, tot_mf, tot_mi, (path + " (--backend air): " + m1))
            else:
                if al_truthy(verbose):
                    print(("  [OK] " + path + " --backend air: air_fns=" + str(af1) + " mir_fns=" + str(mf1) + " mir_insts=" + str(mi1)))
                ok2, m2, af2, mf2, mi2 = xav_verify_lisp_air(comp, path, td, (tag + "_m4b"), True)
                if (ok2 is None):
                    return (None, tot_af, tot_mf, tot_mi, (path + " (--backend air-m4b): " + m2))
                else:
                    if al_truthy(verbose):
                        print(("  [OK] " + path + " --backend air-m4b: air_fns=" + str(af2) + " mir_fns=" + str(mf2) + " mir_insts=" + str(mi2)))
                    return xav_run_air_pos_loop(tail(targets), comp, td, al_wrap((tot_af + al_wrap((af1 + af2)))), al_wrap((tot_mf + al_wrap((mf1 + mf2)))), al_wrap((tot_mi + al_wrap((mi1 + mi2)))), verbose)

# Run the complete AIR+MIR verifier self-test suite (4x2 positive targets plus all fault-injection negative tests) and return a summary string.
# !caps: (!io !fs-ro !exec !try)
def xav_run_air_suite(comp, td, verbose):
    ok_p, af, mf, mi, err_p = xav_run_air_pos_loop(xav_air_self_test_targets(), comp, td, 0, 0, 0, verbose)
    if (ok_p is None):
        return (None, err_p)
    else:
        negs = xav_air_negative_tests()
        ok_n, ncnt, err_n = xav_run_air_neg_loop(negs, 0, verbose)
        if (ok_n is None):
            return (None, err_n)
        else:
            return (True, ("air_targets=4x2 air_fns=" + str(af) + " air_mir_fns=" + str(mf) + " air_mir_insts=" + str(mi) + " air_faults=" + str(ncnt) + "/" + str(xav_list_len(negs))))

# Part C driver: run positive 4x2 targets, rt_cmp_i regression, all negative fault tests, and encoder cross-check.
# !caps: (!io !fs !exec !try)
def xav_run_self_test(comp, td, verbose):
    return xav_bind_ok(xav_fail2, (ok_pos(tot_fns0, tot_insts0, err_pos))(xav_run_pos_targets_loop(xav_self_test_targets(), comp, td, 0, 0, verbose))((ok_ci(err_ci, ci_fns, ci_insts))(xav_run_cmp_i_reg(comp, td), err_ci), (lambda tot_fns, tot_insts, neg_all: None)(al_wrap((tot_fns0 + ci_fns)), al_wrap((tot_insts0 + ci_insts)), xav_negative_tests()), (ok_neg(neg_cnt, err_neg))(xav_run_neg_tests_loop(neg_all, 0, verbose)), ok_air(air_msg)(xav_run_air_suite(comp, td, verbose), ("AIR verification failed: " + air_msg)), ok_enc(enc_msg)(xav_run_check_encoder(comp, td), ("encoder cross-check failed: " + enc_msg))), (True, ("targets=4x2 fns=" + str(tot_fns) + " insts=" + str(tot_insts) + " neg_rejected=" + str(neg_cnt) + "/" + str(xav_list_len(neg_all)) + " " + air_msg + " " + enc_msg)))

# Print CLI usage and option descriptions for alien-ir-verify.
# !caps: !io
def xav_print_help():
    print("Alien Pure Native Live IR + AIR/MIR CFG Verifier & 139+R5-Opcode Encoder Cross-Checker")
    print("")
    print("Usage: alien-ir-verify [options]")
    print("  --file <aln>        Dump & verify live IR (-O1 & -O2; or AIR/MIR with --air) of a .aln file")
    print("  --o1                With --file, verify -O1 only")
    print("  --o2                With --file, verify -O2 only")
    print("  --air               Verify AIR-H/AIR-L CFG/SSA/P1 + AIR x86-64 MIR CFG/R1-R4 (with --file or full AIR suite)")
    print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file")
    print("  --ir-file <ir>      Directly verify a dumped legacy IR S-expression file")
    print("  --check-encoder     Run exhaustive opcode (0..139 + R5 140..150) size + ELF64 vs GAS cross-check")
    print("  --self-test         Run legacy (4x2 + 44 neg), AIR/MIR (4x2 + 22 neg) & encoder cross-check")
    print("  --compiler <path>   Compiler binary (default: next to this executable)")
    print("  --verbose, -v       Print per-target verification details")
    print("  --help, -h          Show this help message")
    return 0

# Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
# resolved), never CWD-relative: running a tool inside an untrusted checkout must not
# execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
# Find the index of the final '/' separator in a path string, or -1 if none.
def xav_last_slash(s, i):
    if (i < 0):
        return -1
    elif (al_at(s, i) == 47):
        return i
    else:
        return xav_last_slash(s, al_wrap((i - 1)))

# Resolve the directory containing the running verifier binary via /proc/$PPID/exe.
# !caps: !exec
def xav_self_dir():
    ex = sys_exec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "")
    raw = nth(1, ex)
    n0 = al_len(raw)
    out = (al_sub(raw, 0, al_wrap((n0 - 1))) if ((n0 > 0) and (al_at(raw, al_wrap((n0 - 1))) == 10)) else raw)
    n = al_len(out)
    if ((nth(0, ex) == 0) and (n > 1) and (al_at(out, 0) == 47)):
        i = xav_last_slash(out, al_wrap((n - 1)))
        if (i > 0):
            return al_sub(out, 0, i)
        else:
            return "/"
    else:
        return None

# Build a sibling binary path under the verifier's own install directory.
def xav_default_path(dir, name):
    if (dir is None):
        return ""
    elif (dir == "/"):
        return ("/" + name)
    else:
        return (dir + "/" + name)

# Populate the default sibling alien-compiler path when --compiler was not supplied.
# !caps: !exec
def xav_fill_defaults(cfg):
    if (cfg.get("compiler") is None):
        return map_put(cfg, "compiler", xav_default_path(xav_self_dir(), "alien-compiler"))
    else:
        return cfg

# Construct the default CLI configuration map before argument parsing.
def xav_default_cfg():
    m = {}
    m_2 = map_put(m, "file", None)
    m_3 = map_put(m_2, "ir-file", None)
    m_4 = map_put(m_3, "air-file", None)
    m_5 = map_put(m_4, "air", None)
    m_6 = map_put(m_5, "o1-only", None)
    m_7 = map_put(m_6, "o2-only", None)
    m_8 = map_put(m_7, "check-encoder", None)
    m_9 = map_put(m_8, "self-test", None)
    m_10 = map_put(m_9, "compiler", None)
    m_11 = map_put(m_10, "verbose", None)
    m_12 = map_put(m_11, "help", None)
    return m_12

# Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags.
def xav_parse_args_loop(args, cfg):
    if (args is None):
        return cons(True, cfg)
    else:
        a = head(args)
        rem = tail(args)
        if ((a == "--help") or (a == "-h")):
            return xav_parse_args_loop(rem, map_put(cfg, "help", True))
        elif ((a == "--verbose") or (a == "-v")):
            return xav_parse_args_loop(rem, map_put(cfg, "verbose", True))
        elif (a == "--o1"):
            return xav_parse_args_loop(rem, map_put(cfg, "o1-only", True))
        elif (a == "--o2"):
            return xav_parse_args_loop(rem, map_put(cfg, "o2-only", True))
        elif (a == "--air"):
            return xav_parse_args_loop(rem, map_put(cfg, "air", True))
        elif (a == "--check-encoder"):
            return xav_parse_args_loop(rem, map_put(cfg, "check-encoder", True))
        elif (a == "--self-test"):
            return xav_parse_args_loop(rem, map_put(cfg, "self-test", True))
        elif (a == "--file"):
            if (rem is None):
                return cons(None, "missing value for --file")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "file", head(rem)))
        elif (a == "--ir-file"):
            if (rem is None):
                return cons(None, "missing value for --ir-file")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "ir-file", head(rem)))
        elif (a == "--air-file"):
            if (rem is None):
                return cons(None, "missing value for --air-file")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "air-file", head(rem)))
        elif (a == "--compiler"):
            if (rem is None):
                return cons(None, "missing value for --compiler")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "compiler", head(rem)))
        else:
            return cons(None, ("unknown argument: " + a))

# Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1.
# !caps: (!io !fs-ro !exec)
def xav_finish(td, t0, ok_p, msg):
    _rm = xav_rm_rf(td)
    ms = xav_ms_since(t0)
    if al_truthy(ok_p):
        print(("IR-VERIFY PASS (" + str(ms) + " ms): " + msg))
        return 0
    else:
        xav_write_stderr(("IR-VERIFY FAIL (" + str(ms) + " ms): " + msg + "\n"))
        return 1

# Verify a single .aln source file under -O1, -O2, or both according to CLI flags.
# !caps: (!io !fs-ro !exec !try)
def xav_run_file_mode(cfg, td, t0):
    comp = cfg.get("compiler")
    lp = cfg.get("file")
    air_p = cfg.get("air")
    o1_only = cfg.get("o1-only")
    o2_only = cfg.get("o2-only")
    do_o1 = (True if (not al_truthy(o2_only)) else o1_only)
    do_o2 = (True if (not al_truthy(o1_only)) else o2_only)
    if (not al_truthy(xav_file_exists_p(lp))):
        return xav_finish(td, t0, None, ("source file not found: " + lp))
    elif al_truthy(air_p):
        ok1, m1, af1, mf1, mi1 = xav_verify_lisp_air(comp, lp, td, "file_air", None)
        if (ok1 is None):
            return xav_finish(td, t0, None, (lp + " (--backend air): " + m1))
        else:
            ok2, m2, af2, mf2, mi2 = xav_verify_lisp_air(comp, lp, td, "file_m4b", True)
            if (ok2 is None):
                return xav_finish(td, t0, None, (lp + " (--backend air-m4b): " + m2))
            else:
                return xav_finish(td, t0, True, ("air-file=" + lp + " air(air_fns=" + str(af1) + ",mir_fns=" + str(mf1) + ",mir_insts=" + str(mi1) + ")" + " air-m4b(air_fns=" + str(af2) + ",mir_fns=" + str(mf2) + ",mir_insts=" + str(mi2) + ")"))
    else:
        ok1, msg1, nf1, ni1 = (xav_verify_lisp_opt(comp, lp, td, "file_o1", None) if al_truthy(do_o1) else (True, "OK", 0, 0))
        if (ok1 is None):
            return xav_finish(td, t0, None, (lp + " (-O1): " + msg1))
        else:
            ok2, msg2, nf2, ni2 = (xav_verify_lisp_opt(comp, lp, td, "file_o2", True) if al_truthy(do_o2) else (True, "OK", 0, 0))
            if (ok2 is None):
                return xav_finish(td, t0, None, (lp + " (-O2): " + msg2))
            else:
                return xav_finish(td, t0, True, ("file=" + lp + ((" -O1(fns=" + str(nf1) + ",insts=" + str(ni1) + ")") if al_truthy(do_o1) else "") + ((" -O2(fns=" + str(nf2) + ",insts=" + str(ni2) + ")") if al_truthy(do_o2) else "")))

# Exported CLI entrypoint dispatching --ir-file, --file, --check-encoder, and --self-test modes.
# !caps: (!io !fs !exec !try)
def xa_cli_main():
    t0 = sys_time_ns()
    pres = xav_parse_args_loop(tail(sys_argv()), xav_default_cfg())
    if (head(pres) is None):
        return xav_err(tail(pres))
    else:
        cfg = xav_fill_defaults(tail(pres))
        if al_truthy(cfg.get("help")):
            return xav_print_help()
        elif (not (cfg.get("ir-file") is None)):
            irp = cfg.get("ir-file")
            ok, msg, nf, ni = xav_verify_ir_file(irp)
            if al_truthy(ok):
                return xav_finish(None, t0, True, ("ir-file=" + irp + " fns=" + str(nf) + " insts=" + str(ni)))
            else:
                return xav_finish(None, t0, None, (irp + ": " + msg))
        elif (not (cfg.get("air-file") is None)):
            ap = cfg.get("air-file")
            ok, msg, af, mf, mi = xav_verify_air_file(ap)
            if al_truthy(ok):
                return xav_finish(None, t0, True, ("air-file=" + ap + " air_fns=" + str(af) + " mir_fns=" + str(mf) + " mir_insts=" + str(mi)))
            else:
                return xav_finish(None, t0, None, (ap + ": " + msg))
        elif (al_truthy(cfg.get("self-test")) or al_truthy(cfg.get("check-encoder")) or al_truthy(cfg.get("air")) or (not (cfg.get("file") is None))):
            comp = cfg.get("compiler")
            if (not al_truthy(xav_file_exists_p(comp))):
                return xav_err(("compiler not found: " + comp))
            else:
                td_res = xav_mktemp_dir()
                if (head(td_res) is None):
                    return xav_err(tail(td_res))
                else:
                    td = tail(td_res)
                    if al_truthy(cfg.get("self-test")):
                        ok, msg = xav_run_self_test(comp, td, cfg.get("verbose"))
                        return xav_finish(td, t0, ok, msg)
                    elif al_truthy(cfg.get("check-encoder")):
                        ok, msg = xav_run_check_encoder(comp, td)
                        return xav_finish(td, t0, ok, msg)
                    elif (al_truthy(cfg.get("air")) and (cfg.get("file") is None)):
                        ok, msg = xav_run_air_suite(comp, td, cfg.get("verbose"))
                        return xav_finish(td, t0, ok, msg)
                    else:
                        return xav_run_file_mode(cfg, td, t0)
        else:
            xav_print_help()
            return 1

