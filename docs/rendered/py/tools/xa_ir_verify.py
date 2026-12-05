# [Alien pure view (python) | 400 fns, 0 structs | 51 effectful]
# effects: sys-exec=5, spawn=1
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
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
type XaiStrList = list[str]

type XaiIntList = list[int]

type XaiStrSet = dict[str, bool]

type XaiIntSet = dict[int, bool]

type XaiStrIntMap = dict[str, int]

type XaiBlkMetaMap = dict[str, tuple[bool, bool]]

type XaiIntIntMap = dict[int, int]

type XaiIntListMap = dict[int, XaiIntList]

type XaiJtblMap = dict[str, XaiIntList]

type XaiFpMap = dict[int, Any]

type XaiDomMap = dict[int, XaiIntSet]

type XaiStrStrMap = dict[str, str]

type XaiStrPair = tuple[str, str]

type XaiStrPairList = list[XaiStrPair]

type XaiIntPair = tuple[int, int]

type XaiIntPairList = list[XaiIntPair]

type XaiRslotsMap = dict[int, Any]

type XaiInstMap = dict[int, list[Any]]

type XaiInstVec = list[Any]

type XaiStateMap = dict[int, list[Any]]

type XaiCfgMap = dict[str, Any]

type XaiSymCache = dict[str, str]

type XaiP1State = list[XaiStrSet]

type XaiP1StateMap = dict[int, XaiP1State]

type XaiRpoFrame = tuple[int, XaiIntList]

type XaiEdge = tuple[int, list[Any]]

type XaiEdgeList = list[XaiEdge]

type XaiPred[A] = Callable[[A], bool]

type XaiNegChecker = Callable[[Any], tuple[bool, str]]

type XaiNegCaseList = list[tuple[str, Any]]

# Hygienic multi-value error-chain binder.
# Each step is:
#   ((ok-var ... err-var) expr [custom-err-expr])
#   (let ((var expr) ...))
#   (guard pred-expr err-expr)
# macro
def xav_bind_ok(fail_fn, steps, *body):
    if (steps is None):
        if (body is None):
            return None
        elif (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        st = head(steps)
        if al_eq(head(st), sym("let")):
            return [sym("let*"), head(tail(st)), [sym("xav-bind-ok"), fail_fn, tail(steps), *body]]
        elif al_eq(head(st), sym("guard")):
            return [sym("if"), [sym("not"), head(tail(st))], [fail_fn, nth(2, st)], [sym("xav-bind-ok"), fail_fn, tail(steps), *body]]
        else:
            vars = head(st)
            expr = head(tail(st))
            okv = head(vars)
            err_expr = (nth(2, st) if pairp(tail(tail(st))) else head(reverse(vars)))
            return [sym("bind"), vars, expr, [sym("if"), [sym("null"), okv], [fail_fn, err_expr], [sym("xav-bind-ok"), fail_fn, tail(steps), *body]]]

# Prepend multiple (list ...) instruction specs onto acc in order.
# macro
def xav_push_insts(acc, *specs):
    if (specs is None):
        return acc
    else:
        return [sym("cons"), [sym("list"), *head(specs)], [sym("xav-push-insts"), acc, *tail(specs)]]

# Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
# macro
def xav_neg_case(name, noalloc, *insts):
    return [sym("cons"), name, [sym("list"), [sym("list"), [sym("quote"), sym("xa-ir-dump")], noalloc, None, [sym("list"), *insts]]]]

# Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
# macro
def xav_neg_framed(name, noalloc, fn_name, nslots, *body):
    return [sym("xav-neg-case"), name, noalloc, [sym("list"), 0, fn_name], [sym("list"), 18, 5], [sym("list"), 1, 5, 4], [sym("list"), 20, nslots], [sym("list"), 18, 3], [sym("list"), 18, 14], [sym("list"), 18, 15], *body, [sym("list"), 2, 15, 5, -32], [sym("list"), 2, 14, 5, -24], [sym("list"), 2, 3, 5, -16], [sym("list"), 1, 4, 5], [sym("list"), 19, 5], [sym("list"), 21]]

# Return a 3-value failure tuple for xav-bind-ok error-chaining.
def xav_fail3(msg: str) -> tuple[bool, Any, str]:
    return (None, None, msg)

# Write text to stdout without duplicating a trailing newline.
# !caps: !io
def xav_write_stdout(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, al_wrap((n - 1))), 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# Write text to stderr (falling back to stdout when /dev/stderr is absent).
# !caps: (!io !fs-ro)
def xav_write_stderr(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        if al_num_eq(al_at(s, -1), 10):
            return print_err(al_sub(s, 0, al_wrap((n - 1))))
        else:
            return print_err(s)
    else:
        return xav_write_stdout(s)

# Print a formatted CLI error to stderr and return failure exit code 1.
# !caps: (!io !fs-ro)
def xav_err(msg: str) -> int:
    xav_write_stderr(("alien-ir-verify: error: " + msg + "\n"))
    return 1

# Tail-recursively prepend reversed list elements onto a tail without stack growth.
def xav_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xav_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
def xav_append_fast[A](xs: list[A], ys: list[A]) -> list[A]:
    return xav_rev_append(reverse(xs), ys)

# Return true if every element of a list satisfies an effect-polymorphic predicate.
# !caps: !e
def xav_list_all_p[A](pred: Callable[[A], bool], xs: list[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xav_list_all_p(pred, tail(xs))
    else:
        return None

# Return true if any element of a list satisfies an effect-polymorphic predicate.
# !caps: !e
def xav_list_any_p[A](pred: Callable[[A], bool], xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_truthy(pred(head(xs))):
        return True
    else:
        return xav_list_any_p(pred, tail(xs))

# Left-fold a list using an effect-polymorphic accumulator step function.
# !caps: !e
def xav_list_fold[A, B](f: Callable[[B, A], B], acc: B, xs: list[A]) -> B:
    if (xs is None):
        return acc
    else:
        return xav_list_fold(f, f(acc, head(xs)), tail(xs))

# Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
def xav_list_len_loop(xs, acc: int) -> int:
    if (xs is None):
        return acc
    elif pairp(xs):
        return xav_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Return proper list length or -1 for dotted lists during strict instruction arity checks.
def xav_list_len(xs) -> int:
    return xav_list_len_loop(xs, 0)

# Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
# !caps: !io
def xav_ms_since(t0) -> int:
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return al_div(dt, 1000000)

# Return true if a byte is ASCII space, tab, LF, or CR.
def xav_is_ws(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Scan forward past leading ASCII whitespace and return the first non-whitespace index.
def xav_trim_left(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_truthy(xav_is_ws(al_at(s, i))):
        return xav_trim_left(s, al_wrap((i + 1)), n)
    else:
        return i

# Scan backward past trailing ASCII whitespace and return the trimmed end index.
def xav_trim_right(s: str, end: int, lo: int) -> int:
    if (end <= lo):
        return lo
    elif al_truthy(xav_is_ws(al_at(s, al_wrap((end - 1))))):
        return xav_trim_right(s, al_wrap((end - 1)), lo)
    else:
        return end

# Strip leading and trailing ASCII whitespace from a string.
def xav_trim(s: str) -> str:
    n = al_len(s)
    lo = xav_trim_left(s, 0, n)
    hi = xav_trim_right(s, n, lo)
    if (lo >= hi):
        return ""
    else:
        return al_sub(s, lo, hi)

# Tail-recursively trim trailing CR/LF bytes from command output.
def xav_rstrip_nl_loop(s: str, end: int) -> str:
    if (end <= 0):
        return ""
    else:
        cc = al_at(s, al_wrap((end - 1)))
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            return xav_rstrip_nl_loop(s, al_wrap((end - 1)))
        else:
            return al_sub(s, 0, end)

# Strip trailing CR/LF characters from a string.
def xav_rstrip_nl(s: str) -> str:
    return xav_rstrip_nl_loop(s, al_len(s))

# Cap diagnostic stdout/stderr snippets to a maximum byte length.
def xav_trunc(s: str, maxn: int) -> str:
    if (al_len(s) <= maxn):
        return s
    else:
        return al_sub(s, 0, maxn)

# Match a literal prefix without an interpreted per-byte loop.
def xav_str_starts_with_p(s: str, pfx: str) -> bool:
    return string_eq_at(s, 0, pfx)

# Match a literal suffix, rejecting shorter strings before computing the offset.
def xav_str_ends_with_p(s: str, sfx: str) -> bool:
    start = al_wrap((al_len(s) - al_len(sfx)))
    return (string_eq_at(s, start, sfx) if (start >= 0) else None)

# Return true if haystack contains the literal substring.
def xav_str_contains_p(hay: str, needle: str) -> bool:
    return al_bool((string_find(hay, needle, 0) >= 0))

# Verify that every byte in a string slice is an ASCII decimal digit (0-9).
def xav_all_digits_p(s: str, i: int, end: int) -> bool:
    if (i >= end):
        return True
    else:
        cc = al_at(s, i)
        if ((cc >= 48) and (cc <= 57)):
            return xav_all_digits_p(s, al_wrap((i + 1)), end)
        else:
            return None

# Return true if a byte is an ASCII hexadecimal digit.
def xav_is_hex_char_p(cc: int) -> bool:
    return (
        (al_bool((cc >= 48)) and al_bool((cc <= 57))) or
        (
            (al_bool((cc >= 97)) and al_bool((cc <= 102))) or
            (al_bool((cc >= 65)) and al_bool((cc <= 70)))
        )
    )

# Tail-recursive hex-character check over a string range.
def xav_all_hex_loop(s: str, i: int, end: int) -> bool:
    if (i >= end):
        return True
    elif al_truthy(xav_is_hex_char_p(al_at(s, i))):
        return xav_all_hex_loop(s, al_wrap((i + 1)), end)
    else:
        return None

# Return true if a non-empty string consists solely of hexadecimal digits.
def xav_all_hex_p(s: str) -> bool:
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    else:
        return xav_all_hex_loop(s, 0, n)

# Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
def xav_hex_val(cc: int) -> int:
    if ((cc >= 48) and (cc <= 57)):
        return al_wrap((cc - 48))
    elif ((cc >= 97) and (cc <= 102)):
        return al_wrap((cc - 87))
    elif ((cc >= 65) and (cc <= 70)):
        return al_wrap((cc - 55))
    else:
        return -1

# Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
def xav_parse_hex_loop(s: str, i: int, n: int, acc):
    if (i >= n):
        return acc
    else:
        d = xav_hex_val(al_at(s, i))
        if (d < 0):
            return None
        else:
            return xav_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))

# Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
def xav_parse_hex(s: str):
    s1 = (al_sub(s, 2, al_len(s)) if al_truthy(xav_str_starts_with_p(s, "0x")) else s)
    n = al_len(s1)
    if al_num_eq(n, 0):
        return None
    else:
        return xav_parse_hex_loop(s1, 0, n, 0)

# Join a directory path and filename with a single slash separator.
def xav_path_join(dir: str, name: str) -> str:
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, al_wrap((n - 1))), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Return true if a filesystem path exists according to sys-stat.
# !caps: !fs-ro
def xav_file_exists_p(path: str) -> bool:
    return al_bool((not (sys_stat(path) is None)))

# Return true if path is an existing non-directory file with any execute bit set.
# !caps: !fs-ro
def xav_executable_p(path: str) -> bool:
    st = sys_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
# !caps: (!fs-ro !exec)
def xav_resolve_tool(name: str) -> str | None:
    if al_truthy(xav_executable_p(("/usr/bin/" + name))):
        return ("/usr/bin/" + name)
    elif al_truthy(xav_executable_p(("/bin/" + name))):
        return ("/bin/" + name)
    elif al_truthy(xav_executable_p(("/usr/local/bin/" + name))):
        return ("/usr/local/bin/" + name)
    else:
        sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac"
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
        found = (xav_trim(nth(1, ex)) if al_num_eq(nth(0, ex), 0) else "")
        if ((al_len(found) > 0) and al_truthy(xav_executable_p(found))):
            return found
        else:
            return None

# Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
# !caps: !exec
def xav_mktemp_dir() -> tuple[bool, str]:
    ex = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_irv.XXXXXXXX\""],
        ""
    )
    rc = nth(0, ex)
    td = xav_rstrip_nl(nth(1, ex))
    if (al_num_eq(rc, 0) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47)):
        return cons(True, td)
    else:
        return cons(None, "failed to create private temporary directory")

# Recursively delete an absolute scratch directory after verification completes.
# !caps: !exec
def xav_rm_rf(td: str | None):
    if ((not (td is None)) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47)):
        return sys_exec(["/bin/rm", "-rf", "--", td], "")
    else:
        return None

# Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
# !caps: !exec
def xav_run_cmd(argv: XaiStrList, label: str) -> tuple[bool, str]:
    res = sys_exec(argv, "")
    rc = nth(0, res)
    out = nth(1, res)
    err = nth(2, res)
    if ((rc < 0) or (rc >= 128)):
        return (None, (label + " SIGNAL CRASH rc=" + str(rc) + " out=" + xav_trunc(out, 180) + " err=" + xav_trunc(err, 180)))
    elif (not al_num_eq(rc, 0)):
        return (None, (label + " failed rc=" + str(rc) + " out=" + xav_trunc(out, 180) + " err=" + xav_trunc(err, 180)))
    else:
        return (True, out)

# Tail-recursively split a buffer on LF bytes using bytes-find-byte.
def xav_split_lines_loop(s: str, i: int, n: int, acc: XaiStrList) -> XaiStrList:
    if (i >= n):
        return reverse(acc)
    else:
        nl = bytes_find_byte(s, i, 10)
        if (nl < 0):
            return reverse(cons(al_sub(s, i, n), acc))
        else:
            return xav_split_lines_loop(s, al_wrap((nl + 1)), n, cons(al_sub(s, i, nl), acc))

# Split subprocess output into a list of newline-delimited lines.
def xav_split_lines(s: str) -> XaiStrList:
    return xav_split_lines_loop(s, 0, al_len(s), None)

# Insert keys from a source map into a destination map when not already present.
def xav_map_union_keys[K, V](ks: list[K], src: dict[K, V], dst: dict[K, V]) -> dict[K, V]:
    if (ks is None):
        return dst
    else:
        key = head(ks)
        return xav_map_union_keys(tail(ks), src, (dst if (key in dst) else map_put(dst, key, src.get(key))))

# Union the P1 sets, retaining either input unchanged when they already agree.
def xav_map_union(a: XaiStrSet, b: XaiStrSet) -> XaiStrSet:
    if al_eq(a, b):
        return a
    elif al_num_eq(al_len(a), 0):
        return b
    elif al_num_eq(al_len(b), 0):
        return a
    elif (al_len(a) < al_len(b)):
        return xav_map_union_keys(map_keys(a), a, b)
    else:
        return xav_map_union_keys(map_keys(b), b, a)

# Compare boolean sets without materializing and sorting their keys.
def xav_set_eq_p[K](a: dict[K, bool], b: dict[K, bool]) -> bool:
    return al_equal(a, b)

# Join stack-slot taints. An allocation pointer survives only when both paths agree.
def xav_rslots_merge_val(va, vb):
    if (al_eq(va, True) or al_eq(vb, True)):
        return True
    elif (al_eq(va, sym("alloc")) and al_eq(vb, sym("alloc"))):
        return sym("alloc")
    elif (al_eq(va, sym("alloc")) or al_eq(vb, sym("alloc"))):
        return True
    elif (al_eq(va, sym("uninit")) or al_eq(vb, sym("uninit"))):
        return sym("uninit")
    elif (al_eq(va, sym("nfx")) or al_eq(vb, sym("nfx"))):
        return sym("nfx")
    elif (al_eq(va, sym("fx")) and al_eq(vb, sym("fx"))):
        return sym("fx")
    else:
        return None

# Update only left-hand slots whose taint changes in the join; a slot that becomes clean (nil) is removed, since every
# reader treats a present key with an unknown tag as raw.
def xav_rslots_merge_left(ks: XaiIntList, a: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap:
    if (ks is None):
        return a
    else:
        k = head(ks)
        old = a.get(k)
        v = xav_rslots_merge_val(old, b.get(k))
        return xav_rslots_merge_left(tail(ks), (a if al_eq(v, old) else (map_del(a, k) if (v is None) else map_put(a, k, v))), b)

# Add right-only slots, demoting allocation pointers that lack left-hand proof (a right-only 'fx slot joins clean).
def xav_rslots_merge_right(ks: XaiIntList, acc: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        v = (None if (k in acc) else xav_rslots_merge_val(None, b.get(k)))
        return xav_rslots_merge_right(tail(ks), (acc if (v is None) else map_put(acc, k, v)), b)

# Reuse an equal slot map, or update a persistent input only at changed slots.
def xav_rslots_merge(a: XaiRslotsMap, b: XaiRslotsMap) -> XaiRslotsMap:
    if al_equal(a, b):
        return a
    elif (al_len(a) < al_len(b)):
        return xav_rslots_merge(b, a)
    else:
        return xav_rslots_merge_right(map_keys(b), xav_rslots_merge_left(map_keys(a), a, b), b)

# Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
def xav_nfx_p(nfx: int, r: int) -> bool:
    return al_bool((not al_num_eq((nfx & xav_bit(r)), 0)))

# Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
def xav_nfx_set(nfx: int, r: int) -> int:
    return (nfx | xav_bit(r))

# Clear GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
def xav_nfx_clr(nfx: int, r: int) -> int:
    return (nfx & ((xav_bit(r) ^ 65535) & 65535))

# Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
def xav_nfx_put(nfx: int, r: int, flag) -> int:
    if al_truthy(flag):
        return xav_nfx_set(nfx, r)
    else:
        return xav_nfx_clr(nfx, r)

# Collect all .text code labels (0 lbl) across a list of instructions / functions (M2).
def xav_collect_code_lbls_insts(insts: Any, m: XaiStrSet) -> XaiStrSet:
    if (not pairp(insts)):
        return m
    else:
        ins = head(insts)
        return xav_collect_code_lbls_insts(tail(insts), (
            map_put(m, xav_lbl_key(nth(1, ins)), True)
            if (pairp(ins) and al_equal(head(ins), 0) and pairp(tail(ins)))
            else m
        ))

# Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts)`.
def xav_amir_collect_code_lbls(fents: Any, m: XaiStrSet) -> XaiStrSet:
    if (not pairp(fents)):
        return m
    else:
        fe = head(fents)
        m1 = (
            map_put(m, xav_lbl_key(str(nth(0, fe))), True)
            if (pairp(fe) and (not (nth(0, fe) is None)))
            else m
        )
        m2 = (
            xav_collect_code_lbls_insts(nth(4, fe), m1)
            if (pairp(fe) and al_num_eq(xav_list_len(fe), 5))
            else m1
        )
        return xav_amir_collect_code_lbls(tail(fents), m2)

# Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
def xav_reg_name(r: int) -> str:
    __xar_case_k = r
    if al_equal(__xar_case_k, 0):
        return "rax"
    elif al_equal(__xar_case_k, 1):
        return "rcx"
    elif al_equal(__xar_case_k, 2):
        return "rdx"
    elif al_equal(__xar_case_k, 3):
        return "rbx"
    elif al_equal(__xar_case_k, 4):
        return "rsp"
    elif al_equal(__xar_case_k, 5):
        return "rbp"
    elif al_equal(__xar_case_k, 6):
        return "rsi"
    elif al_equal(__xar_case_k, 7):
        return "rdi"
    elif al_equal(__xar_case_k, 8):
        return "r8"
    elif al_equal(__xar_case_k, 9):
        return "r9"
    elif al_equal(__xar_case_k, 10):
        return "r10"
    elif al_equal(__xar_case_k, 11):
        return "r11"
    elif al_equal(__xar_case_k, 12):
        return "r12"
    elif al_equal(__xar_case_k, 13):
        return "r13"
    elif al_equal(__xar_case_k, 14):
        return "r14"
    elif al_equal(__xar_case_k, 15):
        return "r15"
    else:
        return ("r?" + str(r))

# Normalize numeric or string IR labels into a unified map key.
def xav_lbl_key(lbl):
    if numberp(lbl):
        return (".L#" + str(lbl))
    else:
        return lbl

# Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
def xav_valid_cc_p(cc) -> bool:
    if (not stringp(cc)):
        return None
    else:
        return (
            al_equal(cc, "e") or
            (
                al_equal(cc, "ne") or
                (
                    al_equal(cc, "l") or
                    (
                        al_equal(cc, "le") or
                        (
                            al_equal(cc, "g") or
                            (
                                al_equal(cc, "ge") or
                                (
                                    al_equal(cc, "b") or
                                    (
                                        al_equal(cc, "be") or
                                        (
                                            al_equal(cc, "a") or
                                            (
                                                al_equal(cc, "ae") or
                                                (al_equal(cc, "o") or (al_equal(cc, "no") or (al_equal(cc, "s") or al_equal(cc, "ns"))))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
# NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!)
def xav_trap_label_p(lbl) -> bool:
    if (not stringp(lbl)):
        return None
    else:
        return al_or(
            xav_str_starts_with_p(lbl, "rt_err_"),
            lambda: al_or(
                xav_str_starts_with_p(lbl, "rt_sb_unwind"),
                lambda: (
                    al_equal(lbl, "rt_fatal") or
                    (
                        al_equal(lbl, "rt_b_error") or
                        (
                            al_equal(lbl, "rt_b_error_sb") or
                            (
                                al_equal(lbl, "rt_prim_oob") or
                                (
                                    al_equal(lbl, "rt_bytes_notstr") or
                                    (
                                        al_equal(lbl, "rt_io_err") or
                                        (
                                            al_equal(lbl, "rt_bad_ret") or
                                            (
                                                al_equal(lbl, "rt_unwind_return") or
                                                (
                                                    al_equal(lbl, "rt_cap_err") or
                                                    (
                                                        al_equal(lbl, "rt_contract_err") or
                                                        (
                                                            al_equal(lbl, "rt_fx_ovf") or
                                                            (
                                                                al_equal(lbl, "rt_div_zero") or
                                                                (
                                                                    al_equal(lbl, "rt_oom") or
                                                                    (
                                                                        al_equal(lbl, "rt_gc_oom") or
                                                                        (
                                                                            al_equal(lbl, "rt_oob_err") or
                                                                            (
                                                                                al_equal(lbl, "rt_type_err") or
                                                                                (
                                                                                    al_equal(lbl, "rt_sandbox_fuel_err") or
                                                                                    (
                                                                                        al_equal(lbl, "rt_sandbox_mem_err") or
                                                                                        (
                                                                                            al_equal(lbl, "rt_sandbox_stack_err") or
                                                                                            (
                                                                                                al_equal(lbl, "rt_sb_stack_err") or
                                                                                                (
                                                                                                    al_equal(lbl, "rt_sb_cap_err") or
                                                                                                    (
                                                                                                        al_equal(lbl, "rt_sb_bad_lim") or
                                                                                                        (
                                                                                                            al_equal(lbl, "rt_sb_bad_arity") or
                                                                                                            (
                                                                                                                al_equal(lbl, "rt_sb_fn_notstr") or
                                                                                                                (
                                                                                                                    al_equal(lbl, "rt_sb_nested_err") or
                                                                                                                    (
                                                                                                                        al_equal(lbl, "rt_sb_nested_sb_err") or
                                                                                                                        (al_equal(lbl, "rt_sb_nested_try_err") or al_equal(lbl, "rt_sb_do_longjmp"))
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Populate a HAMT membership set from a list of keys via checked higher-order fold.
def xav_build_set_loop[K](xs: list[K], m: dict[K, bool]) -> dict[K, bool]:
    return xav_list_fold((lambda acc, x: map_put(acc, x, True)), m, xs)

# Map a list of keys to a shared value via checked higher-order fold.
def xav_build_mask_map_loop[K, V](xs: list[K], mask: V, m: dict[K, V]) -> dict[K, V]:
    return xav_list_fold((lambda acc, x: map_put(acc, x, mask)), m, xs)

# Identifies the checked signed integer unboxers whose result stays raw in rax.
def xav_rt_i64_unbox_p(tgt):
    return (al_equal(tgt, "rt_val_to_i64") or al_equal(tgt, "rt_val_to_raw_i64"))

# Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
def xav_rt_strict_noalloc_set() -> XaiStrSet:
    return xav_build_set_loop([
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_b_null",
        "rt_b_not",
        "rt_b_pairp",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_slicep",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_i64_vecp",
        "rt_b_f64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_b_u8_vecp",
        "rt_b_functionp",
        "rt_b_futurep",
        "rt_b_string_length",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_u8_vec_len",
        "rt_b_len",
        "rt_b_length",
        "rt_b_char_code",
        "rt_b_char_code_at",
        "rt_b_string_ref",
        "rt_b_eq",
        "rt_b_equal",
        "rt_equal_bool",
        "rt_cmp",
        "rt_cmp_i",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_sub_v",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_fxand",
        "rt_b_fxor",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_bytes_skip_ws",
        "rt_b_bytes_scan_atom",
        "rt_b_bytes_find_byte",
        "rt_b_bytes_u32_at",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_find",
        "rt_b_u8_vec_sum",
        "rt_b_nth",
        "rt_b_assoc",
        "rt_b_member",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_b_map_has_sym_raw",
        "rt_map_get_str_range",
        "rt_b_string_eq_at",
        "rt_b_string_find",
        "rt_b_slice_eq",
        "rt_str_range_eq",
        "rt_b_f64_eq",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_val_to_i64",
        "rt_val_to_raw_i64",
        "rt_rem_slot",
        "rt_cell_set",
        "rt_sandbox_tick",
        "rt_sb_chk_cap",
        "rt_tail_guard_chk",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth"
    ], {})

# Leaf rt_* helpers proven to ONLY write rax(0) (preserve all other GPRs and all XMM0..15)
def xav_rt_rax_only_set() -> XaiStrSet:
    return xav_build_set_loop([
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_string_length",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_char_code",
        "rt_sandbox_tick",
        "rt_sb_chk_cap"
    ], {})

# rt_* helpers proven to clobber only (rax, rcx, rdx, rsi) and preserve r8..r11 + XMM0..15
# (rt_cmp / rt_cmp_i: the O1 branch codegen keeps chained-compare operands in r8..r11 across the call; the integer,
# BigInt and dynamic boxed-f64 slow paths touch only rax/rcx/rdx and the f64 wrappers save and restore the rest.)
def xav_rt_cca_preserve_set() -> XaiStrSet:
    return xav_build_set_loop(["rt_b_char_code_at", "rt_b_string_ref", "rt_cmp", "rt_cmp_i"], {})

# Audited allowlist of rt_* helpers proven XMM-preserving (xmm_clob == 0 across all returning
# paths in src/xa_rt_*.aln). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map
# fails closed and clobbers ALL xmm0..15 (65535)!
def xav_rt_xmm_preserve_set() -> XaiStrSet:
    return xav_build_set_loop([
        "rt_alloc",
        "rt_gc",
        "rt_alloc_cell",
        "rt_alloc_clo",
        "rt_cons_slow",
        "rt_f64_box_slow",
        "rt_f64_xmm0_to_int",
        "rt_rem_slot",
        "rt_cell_set",
        "rt_val_to_i64",
        "rt_val_to_raw_i64",
        "rt_i64_to_val",
        "rt_intern_buf",
        "rt_cstr_to_num",
        "rt_slice_chk",
        "rt_sandbox_tick",
        "rt_sb_chk_cap",
        "rt_add2",
        "rt_sub2",
        "rt_mul2",
        "rt_div2",
        "rt_mod2",
        "rt_neg",
        "rt_cmp",
        "rt_cmp_i",
        "rt_b_add",
        "rt_b_sub",
        "rt_b_mul",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_sub_v",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_fxand",
        "rt_b_fxor",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_eq",
        "rt_b_lt",
        "rt_b_gt",
        "rt_b_le",
        "rt_b_ge",
        "rt_b_num_eq",
        "rt_b_cons",
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_b_list",
        "rt_b_append",
        "rt_b_reverse",
        "rt_fbip_reverse",
        "rt_b_nth",
        "rt_b_null",
        "rt_b_not",
        "rt_b_pairp",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_slicep",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_i64_vecp",
        "rt_b_f64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_b_u8_vecp",
        "rt_b_functionp",
        "rt_b_futurep",
        "rt_b_len",
        "rt_b_length",
        "rt_b_elt",
        "rt_b_string_length",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_b_slice_len",
        "rt_b_i64_vec_len",
        "rt_b_f64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_u8_vec_len",
        "rt_b_vec",
        "rt_b_vec_ref",
        "rt_b_vec_set",
        "rt_fbip_vec_set",
        "rt_b_i64_vec_make",
        "rt_b_i64_vec_from_list",
        "rt_b_i64_vec_ref",
        "rt_b_i64_vec_set",
        "rt_fbip_i64_vec_set",
        "rt_b_i64_vec_sum",
        "rt_b_i32_vec_make",
        "rt_b_i32_vec_from_list",
        "rt_b_i32_vec_ref",
        "rt_b_i32_vec_set",
        "rt_fbip_i32_vec_set",
        "rt_b_i32_vec_sum",
        "rt_b_u8_vec_make",
        "rt_b_u8_vec_from_list",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_set",
        "rt_fbip_u8_vec_set",
        "rt_b_u8_vec_sum",
        "rt_b_f64_vec_ref",
        "rt_b_char_code",
        "rt_b_char_code_at",
        "rt_b_string_ref",
        "rt_b_string_append",
        "rt_str_append2",
        "rt_b_string_downcase",
        "rt_b_string_join",
        "rt_b_string_eq_at",
        "rt_b_string_find",
        "rt_str_range_eq",
        "rt_b_substring",
        "rt_b_sub",
        "rt_b_slice",
        "rt_b_slice_eq",
        "rt_b_slice_ref",
        "rt_b_slice_to_string",
        "rt_b_slice_to_symbol",
        "rt_str_range_to_str",
        "rt_str_range_to_sym",
        "rt_b_string_to_number",
        "rt_b_number_to_string",
        "rt_b_string_to_symbol",
        "rt_b_symbol_to_string",
        "rt_b_sym",
        "rt_b_bytes_byte",
        "rt_b_bytes_concat",
        "rt_b_bytes_scan_atom",
        "rt_b_bytes_u32",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u64",
        "rt_b_bytes_u64_at",
        "rt_b_bytes_i64_at",
        "rt_b_bytes_patch_u32",
        "rt_b_bytes_write_file",
        "rt_b_make_map",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
        "rt_map_get_str_range",
        "rt_b_read_file",
        "rt_b_read_line",
        "rt_b_write_file",
        "rt_b_write_stdout",
        "rt_b_append_file",
        "rt_b_write_elf_raw",
        "rt_b_mmap_file",
        "rt_b_sys_argv",
        "rt_b_cli_args",
        "rt_b_sys_mkdir",
        "rt_b_sys_readdir",
        "rt_b_sys_rename",
        "rt_b_sys_stat",
        "rt_b_sys_lstat",
        "rt_b_sys_readlink",
        "rt_b_sys_getcwd",
        "rt_b_sys_time_ns",
        "rt_b_sys_unlink",
        "rt_b_self",
        "rt_b_send",
        "rt_b_make_pid",
        "rt_b_monitor",
        "rt_b_node_listen",
        "rt_b_unix_accept",
        "rt_b_unix_close",
        "rt_b_unix_connect",
        "rt_b_unix_listen",
        "rt_b_unix_read_line",
        "rt_b_unix_read_line_bounded",
        "rt_b_unix_write",
        "rt_b_unix_write_bounded",
        "rt_b_proc_spawn",
        "rt_b_proc_write",
        "rt_b_proc_read_line",
        "rt_b_proc_wait"
    ], {})

# Audited partial XMM clobber masks for rt_* helpers that touch a bounded subset of XMM/YMMs
# (verified via fixed-point CFG audit of src/xa_rt_*.aln; axpy clobbers xmm0..8 = 511!)
def xav_rt_xmm_partial_map() -> XaiStrIntMap:
    m0 = {}
    m1 = xav_build_mask_map_loop([
        "rt_equal_bool",
        "rt_b_equal",
        "rt_b_assoc",
        "rt_b_member",
        "rt_b_bytes_find_byte",
        "rt_b_u8_vec_find",
        "rt_b_map_get",
        "rt_b_map_get_raw",
        "rt_b_map_has",
        "rt_b_map_has_raw",
        "rt_b_map_put",
        "rt_b_map_del",
        "rt_b_map_merge",
        "rt_b_map_from_pairs",
        "rt_fbip_map_put",
        "rt_b_recv",
        "rt_b_recv_timeout"
    ], 3, m0)
    m2 = xav_build_mask_map_loop([
        "rt_b_f64",
        "rt_b_f64_add",
        "rt_b_f64_sub",
        "rt_b_f64_mul",
        "rt_b_f64_div",
        "rt_b_f64_sqrt",
        "rt_b_f64_eq",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_b_f64_to_int",
        "rt_b_f64_to_str",
        "rt_b_int",
        "rt_b_f64_vec_add",
        "rt_b_f64_vec_mul",
        "rt_b_f64_vec_set",
        "rt_fbip_f64_vec_set",
        "rt_b_f64_vec_scale",
        "rt_b_f64_vec_from_list",
        "rt_b_print",
        "rt_b_print_err",
        "rt_b_at",
        "rt_b_put",
        "rt_b_str",
        "rt_b_format_sexp"
    ], 15, m1)
    m3 = map_put(m2, "rt_b_f64_vec_sum", 31)
    m4 = map_put(m3, "rt_b_f64_vec_dot", 63)
    m5 = map_put(m4, "rt_b_bytes_skip_ws", 255)
    m6 = map_put(m5, "rt_b_f64_vec_axpy", 511)
    m7 = map_put(m6, "rt_fbip_f64_vec_axpy", 511)
    return xav_build_mask_map_loop(["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 2047, m7)

# Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
def xav_make_rt_tables() -> list[Any]:
    return [
        xav_rt_strict_noalloc_set(),
        xav_rt_rax_only_set(),
        xav_rt_cca_preserve_set(),
        xav_rt_xmm_preserve_set(),
        xav_rt_xmm_partial_map()
    ]

# Convert a register index 0..15 into its single-bit 16-bit mask.
def xav_bit(r: int) -> int:
    return al_wrap((1 << (r & 63)))

# Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
def xav_norm_callee_fn(lbl):
    if (stringp(lbl) and al_truthy(xav_str_ends_with_p(lbl, "$u"))):
        return al_sub(lbl, 0, al_wrap((al_len(lbl) - 2)))
    else:
        return lbl

# True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
# forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
def xav_mv_user_call_p(lbl) -> bool:
    return (
        al_bool((lbl is None)) or
        (
            al_equal(lbl, "rt_call_clo") or
            (
                al_equal(lbl, "rt_b_apply") or
                (al_equal(lbl, "rt_b_funcall") or al_bool((not al_truthy(xav_str_starts_with_p(lbl, "rt_")))))
            )
        )
    )

# Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
def xav_call_clobber_masks(lbl, rt_tbls: list[Any], fn_mv_min: XaiStrIntMap) -> tuple[int, int, int, int]:
    rax_only = nth(1, rt_tbls)
    cca_set = nth(2, rt_tbls)
    xmm_pres = nth(3, rt_tbls)
    xmm_part = nth(4, rt_tbls)
    if al_truthy(xav_mv_user_call_p(lbl)):
        is_f64abi = (xav_str_ends_with_p(lbl, "$f64") if stringp(lbl) else None)
        mvn = (
            al_map_get_or(fn_mv_min, xav_norm_callee_fn(lbl), 1)
            if ((not (lbl is None)) and (not al_truthy(xav_str_starts_with_p(lbl, "rt_"))))
            else 1
        )
        gclr = (263 if (mvn >= 4) else (7 if al_num_eq(mvn, 3) else (5 if al_num_eq(mvn, 2) else 1)))
        gset = (4038 & (gclr ^ 65535))
        if al_truthy(is_f64abi):
            return (4039, 0, 65534, 1)
        else:
            return (gset, gclr, 65535, 0)
    elif al_equal(lbl, "rt_apply_tp"):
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
def xav_reg_ok_p(x) -> bool:
    return (numberp(x) and (al_bool((x >= 0)) and al_bool((x <= 15))))

# Check that a displacement or immediate fits in a signed 32-bit integer.
def xav_i32_ok_p(x) -> bool:
    return (numberp(x) and (al_bool((x >= -2147483648)) and al_bool((x <= 2147483647))))

# Check that a 64-bit immediate fits within signed/unsigned 64-bit bounds.
def xav_i64_ok_p(x) -> bool:
    return (numberp(x) and (al_bool((x >= -9223372036854775808)) and al_bool((x <= 18446744073709551615))))

# Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
def xav_lbl_operand_ok_p(x) -> bool:
    return ((stringp(x) and al_bool((al_len(x) > 0))) or numberp(x))

# Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
def xav_check_inst_bounds[V](ins, fn_name: str, idx: int, local_lbls: dict[str, V], fn_entries: XaiStrSet):
    if (not pairp(ins)):
        return (fn_name + "@" + str(idx) + ": instruction is not a list")
    else:
        op = head(ins)
        alen = xav_list_len(ins)
        if ((not numberp(op)) or (op < 0) or ((op > 139) and (not al_num_eq(op, 142)))):
            return (fn_name + "@" + str(idx) + ": opcode out of range 0..139 (or 142): " + str(op))
        else:
            __xar_case_k = op
            if al_equal(__xar_case_k, 0):
                if (not (al_num_eq(alen, 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))):
                    return (fn_name + "@" + str(idx) + ": malformed label inst")
                else:
                    lbl = nth(1, ins)
                    if (stringp(lbl) and al_truthy(xav_str_starts_with_p(lbl, "rt_"))):
                        return (fn_name + "@" + str(idx) + ": forbidden rt_* label definition in user/std IR: " + lbl)
                    elif (stringp(lbl) and
                        (al_truthy(xav_str_ends_with_p(lbl, "$u")) or
                            al_truthy(xav_str_ends_with_p(lbl, "_body")) or
                            al_truthy(xav_str_ends_with_p(lbl, "_ret")) or
                            al_truthy(xav_is_tg_sublabel_p(lbl))) and
                        (not (al_equal(lbl, (fn_name + "$u")) or
                            al_equal(lbl, (fn_name + "_body")) or
                            al_equal(lbl, (fn_name + "_ret")) or
                            al_truthy(xav_str_starts_with_p(lbl, (fn_name + "_tg")))))):
                        return (fn_name + "@" + str(idx) + ": foreign sublabel inside " + fn_name + ": " + lbl)
                    else:
                        return None
            elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 139):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid reg-reg operand in op " + str(op))
            elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 135):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    al_truthy(xav_i32_ok_p(nth(3, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid reg-mem operand/disp in op " + str(op))
            elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 136):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_i32_ok_p(nth(2, ins))) and
                    al_truthy(xav_reg_ok_p(nth(3, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid mem-reg operand/disp in op " + str(op))
            elif al_equal(__xar_case_k, 4):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_i64_ok_p(nth(2, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid mov-ri operand/imm64")
            elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
                if (not (al_num_eq(alen, 3) and
                    al_truthy(xav_valid_cc_p(nth(1, ins))) and
                    al_truthy(xav_lbl_operand_ok_p(nth(2, ins))))):
                    return (fn_name + "@" + str(idx) + ": invalid jcc condition/label in op " + str(op))
                else:
                    tgt = nth(2, ins)
                    k = xav_lbl_key(tgt)
                    if ((k in local_lbls) or al_truthy(xav_trap_label_p(tgt))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": jcc target neither local nor known trap: " + str(tgt))
            elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
                if (not (al_num_eq(alen, 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))):
                    return (fn_name + "@" + str(idx) + ": invalid jmp label in op " + str(op))
                else:
                    tgt = nth(1, ins)
                    k = xav_lbl_key(tgt)
                    if ((k in local_lbls) or
                        (k in fn_entries) or
                        (stringp(tgt) and al_truthy(xav_str_starts_with_p(tgt, "rt_")))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": jmp target neither local nor valid fn entry/rt_*: " + str(tgt))
            elif al_equal(__xar_case_k, 9):
                if (not (al_num_eq(alen, 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins))))):
                    return (fn_name + "@" + str(idx) + ": invalid call label")
                else:
                    tgt = nth(1, ins)
                    k = xav_lbl_key(tgt)
                    if ((k in fn_entries) or (stringp(tgt) and al_truthy(xav_str_starts_with_p(tgt, "rt_")))):
                        return None
                    else:
                        return (fn_name + "@" + str(idx) + ": call target not a valid fn entry or rt_* helper: " + str(tgt))
            elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 70):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_i32_ok_p(nth(2, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid alu/gs imm32 operand in op " + str(op))
            elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_lbl_operand_ok_p(nth(2, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid rip-load operand in op " + str(op))
            elif al_equal(__xar_case_k, 17):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_lbl_operand_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid mov-ripr operand")
            elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 138):
                if (al_num_eq(alen, 2) and al_truthy(xav_reg_ok_p(nth(1, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid unary reg operand in op " + str(op))
            elif al_equal(__xar_case_k, 20):
                if (al_num_eq(alen, 2) and al_truthy(xav_i32_ok_p(nth(1, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid push-i imm32")
            elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55) or al_equal(__xar_case_k, 68) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 103) or al_equal(__xar_case_k, 104) or al_equal(__xar_case_k, 105):
                if al_num_eq(alen, 1):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": unexpected operands on 0-arg op " + str(op))
            elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    numberp(nth(2, ins)) and
                    (nth(2, ins) >= 0) and
                    (nth(2, ins) <= 63)):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": shift immediate out of 0..63 in op " + str(op))
            elif al_equal(__xar_case_k, 137):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    numberp(nth(2, ins)) and
                    (nth(2, ins) >= 0) and
                    (nth(2, ins) <= 31)):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": rotate immediate out of 0..31 in op 137")
            elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120):
                if (not (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    al_truthy(xav_reg_ok_p(nth(3, ins))))):
                    return (fn_name + "@" + str(idx) + ": invalid SIB load regs in op " + str(op))
                elif al_num_eq(nth(3, ins), 4):
                    return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
                else:
                    return None
            elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45):
                if (not (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    al_truthy(xav_reg_ok_p(nth(3, ins))))):
                    return (fn_name + "@" + str(idx) + ": invalid SIB store regs in op " + str(op))
                elif al_num_eq(nth(2, ins), 4):
                    return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
                else:
                    return None
            elif al_equal(__xar_case_k, 142):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_i32_ok_p(nth(2, ins))) and
                    al_truthy(xav_i32_ok_p(nth(3, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid mov-mi64 operand")
            elif al_equal(__xar_case_k, 46):
                if (al_num_eq(alen, 2) and numberp(nth(1, ins))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid quad-data")
            elif al_equal(__xar_case_k, 47):
                if (al_num_eq(alen, 2) and al_truthy(xav_lbl_operand_ok_p(nth(1, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid quad-label")
            elif al_equal(__xar_case_k, 48):
                if (al_num_eq(alen, 2) and (stringp(nth(1, ins)) or (numberp(nth(1, ins)) and (nth(1, ins) >= 0)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid ascii pseudo")
            elif al_equal(__xar_case_k, 49):
                if (al_num_eq(alen, 2) and numberp(nth(1, ins)) and (nth(1, ins) >= 0)):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid zero-bytes pseudo")
            elif al_equal(__xar_case_k, 71):
                if (al_num_eq(alen, 3) and
                    al_truthy(xav_i32_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid mov-gsr operand")
            elif al_equal(__xar_case_k, 76):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_valid_cc_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    al_truthy(xav_reg_ok_p(nth(3, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid cmovcc operand")
            elif al_equal(__xar_case_k, 77):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    al_truthy(xav_i32_ok_p(nth(3, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid imul-rri operand")
            elif al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    al_truthy(xav_reg_ok_p(nth(3, ins)))):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid VEX yyy operand in op " + str(op))
            elif al_equal(__xar_case_k, 112):
                if (al_num_eq(alen, 4) and
                    al_truthy(xav_reg_ok_p(nth(1, ins))) and
                    al_truthy(xav_reg_ok_p(nth(2, ins))) and
                    numberp(nth(3, ins)) and
                    (nth(3, ins) >= 0) and
                    (nth(3, ins) <= 255)):
                    return None
                else:
                    return (fn_name + "@" + str(idx) + ": invalid vextractf128 operand/imm8")
            else:
                return (fn_name + "@" + str(idx) + ": unhandled opcode " + str(op))

# Recognize param-type-guard sublabel "<fn>_tg<digits>"
def xav_is_tg_sublabel_p(lbl: str) -> bool:
    pos = string_find(lbl, "_tg", 0)
    if (pos < 0):
        return None
    else:
        after = al_wrap((pos + 3))
        n = al_len(lbl)
        return (xav_all_digits_p(lbl, after, n) if (after < n) else None)

# Collect local label definitions in an instruction stream into a map
def xav_collect_labels_loop(insts: list[Any], m: XaiStrSet) -> XaiStrSet:
    if (insts is None):
        return m
    else:
        ins = head(insts)
        if (pairp(ins) and numberp(head(ins)) and al_num_eq(head(ins), 0) and pairp(tail(ins))):
            return xav_collect_labels_loop(tail(insts), map_put(m, xav_lbl_key(nth(1, ins)), True))
        else:
            return xav_collect_labels_loop(tail(insts), m)

# Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
# Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
def xav_is_term_inst_p(ins: list[Any]) -> bool:
    op = head(ins)
    return (
        True
        if al_num_eq(op, 5)
        else (
            True
            if al_num_eq(op, 6)
            else (
                True
                if al_num_eq(op, 7)
                else (
                    True
                    if al_num_eq(op, 8)
                    else (
                        True
                        if al_num_eq(op, 21)
                        else (True if al_num_eq(op, 60) else (xav_trap_label_p(nth(1, ins)) if al_num_eq(op, 9) else None))
                    )
                )
            )
        )
    )

# Index a function's label offsets and basic-block leaders in one pass (instruction map is built as an O(1) flat vector).
def xav_index_fn_loop(insts: list[Any], idx: int, l2i: XaiStrIntMap, llist: list[Any], bstarts: XaiIntSet) -> list[Any]:
    if (insts is None):
        return [idx, l2i, reverse(llist), bstarts]
    else:
        ins = head(insts)
        op = head(ins)
        bs1 = (map_put(bstarts, 0, True) if al_num_eq(idx, 0) else bstarts)
        is_lbl = al_bool(al_num_eq(op, 0))
        l2i2 = (map_put(l2i, xav_lbl_key(nth(1, ins)), idx) if al_truthy(is_lbl) else l2i)
        llist2 = (cons(nth(1, ins), llist) if al_truthy(is_lbl) else llist)
        bs2 = (map_put(bs1, idx, True) if al_truthy(is_lbl) else bs1)
        bs3 = (
            map_put(bs2, al_wrap((idx + 1)), True)
            if (al_truthy(xav_is_term_inst_p(ins)) and (not (tail(insts) is None)))
            else bs2
        )
        return xav_index_fn_loop(tail(insts), al_wrap((idx + 1)), l2i2, llist2, bs3)

# Build O(1) instruction vector, label map, label list, and block-start set for one function.
def xav_index_fn(insts: list[Any]) -> list[Any]:
    res = xav_index_fn_loop(insts, 0, {}, None, {})
    return [nth(0, res), vec(*insts), nth(1, res), nth(2, res), nth(3, res)]

# Build basic blocks from bstarts over 0..n-1
# Returns (list nb bmap idx-to-blk) where bmap[b] = (list start end)
def xav_build_blocks_loop(idx: int, n: int, bstarts: XaiIntSet, cur_start: int, nb: int, bmap: XaiIntListMap, i2b: XaiIntIntMap) -> list[Any]:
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
def xav_map_lbls_to_blks(ks: XaiStrList, l2i: XaiStrIntMap, i2b: XaiIntIntMap, out: XaiStrIntMap) -> XaiStrIntMap:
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
def xav_jtbl_label_at(imap: XaiInstVec, start_idx: int, last_idx: int, dst_reg: int):
    if (al_wrap((last_idx - start_idx)) < 2):
        return None
    else:
        i1 = al_at(imap, al_wrap((last_idx - 1)))
        i2 = al_at(imap, al_wrap((last_idx - 2)))
        if (al_num_eq(head(i1), 44) and
            al_num_eq(nth(1, i1), dst_reg) and
            al_num_eq(head(i2), 15) and
            al_num_eq(nth(1, i2), nth(2, i1)) and
            stringp(nth(2, i2)) and
            al_truthy(xav_str_contains_p(nth(2, i2), ".Lctbl_"))):
            return nth(2, i2)
        else:
            return None

# Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
def xav_collect_jtbl_succs_loop(llist: list[Any], arm_pfx: str, def_lbl: str, l2b: XaiStrIntMap, acc: XaiIntList) -> XaiIntList:
    if (llist is None):
        return acc
    else:
        lbl = head(llist)
        if (stringp(lbl) and (al_truthy(xav_str_starts_with_p(lbl, arm_pfx)) or al_equal(lbl, def_lbl))):
            b = l2b.get(xav_lbl_key(lbl))
            return xav_collect_jtbl_succs_loop(tail(llist), arm_pfx, def_lbl, l2b, cons(b, acc))
        else:
            return xav_collect_jtbl_succs_loop(tail(llist), arm_pfx, def_lbl, l2b, acc)

# Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
def xav_jtbl_succs(tlbl: str, llist: list[Any], l2b: XaiStrIntMap) -> XaiIntList:
    pos = string_find(tlbl, ".Lctbl_", 0)
    pfx = al_sub(tlbl, 0, pos)
    tid = al_sub(tlbl, al_wrap((pos + 7)), al_len(tlbl))
    arm_pfx = (pfx + ".Lcta_" + tid + "_")
    def_lbl = (pfx + ".Lctd_" + tid)
    return xav_collect_jtbl_succs_loop(llist, arm_pfx, def_lbl, l2b, None)

# Compute successors of block b: (values succs is-jtbl-p fall-err)
# Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
def xav_block_succs(b: int, nb: int, bmap: XaiIntListMap, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, fn_name: str):
    br = bmap.get(b)
    s = nth(0, br)
    e = nth(1, br)
    last_idx = al_wrap((e - 1))
    ins = al_at(imap, last_idx)
    op = head(ins)
    has_fall = al_bool((al_wrap((b + 1)) < nb))
    fall = ([al_wrap((b + 1))] if al_truthy(has_fall) else None)
    if (al_num_eq(op, 7) or al_num_eq(op, 8)):
        k = xav_lbl_key(nth(1, ins))
        if (k in l2b):
            return ([l2b.get(k)], None, None)
        else:
            return (None, None, None)
    elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
        if (not al_truthy(has_fall)):
            return (None, None, (fn_name + "@" + str(last_idx) + ": conditional branch falls off end of function without ret/jmp/trap"))
        else:
            k = xav_lbl_key(nth(2, ins))
            if (k in l2b):
                return (cons(l2b.get(k), fall), None, None)
            else:
                return (fall, None, None)
    elif al_num_eq(op, 21):
        return (None, None, None)
    elif al_num_eq(op, 60):
        tlbl = xav_jtbl_label_at(imap, s, last_idx, nth(1, ins))
        if (tlbl is None):
            return (None, None, None)
        else:
            js = xav_jtbl_succs(tlbl, llist, l2b)
            if (js is None):
                return (None, None, None)
            else:
                return (js, True, None)
    elif (al_num_eq(op, 9) and al_truthy(xav_trap_label_p(nth(1, ins)))):
        return (None, None, None)
    else:
        if (not al_truthy(has_fall)):
            return (None, None, (fn_name + "@" + str(last_idx) + ": control falls off end of function without ret/jmp/trap"))
        else:
            return (fall, None, None)

# Resolve a memory-access base register to its entry_rsp-relative offset (`i64`), `'raw` (unframed rbp or
# unknown stack offset), or `nil` when the register is not known to be rbp/rsp-derived (R2-03).
def xav_fp_base_ea(base: int, rsp: int, framed: bool, fpm: XaiFpMap):
    if al_num_eq(base, 4):
        return rsp
    elif al_num_eq(base, 5):
        if al_truthy(framed):
            return -8
        else:
            return sym("raw")
    elif (base in fpm):
        return fpm.get(base)
    else:
        return None

# Delete every register whose bit is set in `mask` from `fpm` (skipping the scan when `fpm` is empty).
def xav_fpm_del_mask_loop(fpm: XaiFpMap, mask: int, r: int) -> XaiFpMap:
    if ((r >= 16) or al_num_eq(al_len(fpm), 0)):
        return fpm
    elif ((not al_num_eq((mask & xav_bit(r)), 0)) and (r in fpm)):
        return xav_fpm_del_mask_loop(map_del(fpm, r), mask, al_wrap((r + 1)))
    else:
        return xav_fpm_del_mask_loop(fpm, mask, al_wrap((r + 1)))

# Clear every GPR in bitmask `mask` from the rbp/rsp-derived pointer map `fpm`.
def xav_fpm_del_mask(fpm: XaiFpMap, mask: int) -> XaiFpMap:
    if (al_num_eq(mask, 0) or al_num_eq(al_len(fpm), 0)):
        return fpm
    else:
        return xav_fpm_del_mask_loop(fpm, mask, 0)

# Add a bounded integer displacement `imm` to a tracked stack-pointer offset `base-ea`, yielding `'raw` on overflow or unknown base.
def xav_fpm_add_off(base_ea, imm):
    if (numberp(base_ea) and
        numberp(imm) and
        (base_ea >= -1000000000) and
        (base_ea <= 1000000000) and
        (imm >= -1000000000) and
        (imm <= 1000000000)):
        return al_wrap((base_ea + imm))
    else:
        return sym("raw")

# Advance the rbp/rsp-derived pointer-copy map across one non-call instruction: tracks `mov`, `lea`, `add`/`sub`,
# bitwise ops on stack copies, `cmovcc`, and `lea-sib`, clearing any other written register from `fpm`.
def xav_step_fpm(ins: list[Any], rsp: int, framed: bool, fpm: XaiFpMap, wmask: int) -> XaiFpMap:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1):
        d = nth(1, ins)
        s = nth(2, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5)):
            return xav_fpm_del_mask(fpm, wmask)
        else:
            src = xav_fp_base_ea(s, rsp, framed, fpm)
            if (not (src is None)):
                return map_put(fpm, d, src)
            elif (d in fpm):
                return map_del(fpm, d)
            else:
                return fpm
    elif al_equal(__xar_case_k, 14):
        d = nth(1, ins)
        base = nth(2, ins)
        disp = nth(3, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5)):
            return xav_fpm_del_mask(fpm, wmask)
        else:
            be = xav_fp_base_ea(base, rsp, framed, fpm)
            if (not (be is None)):
                return map_put(fpm, d, xav_fpm_add_off(be, disp))
            elif (d in fpm):
                return map_del(fpm, d)
            else:
                return fpm
    elif al_equal(__xar_case_k, 11):
        d = nth(1, ins)
        imm = nth(2, ins)
        if ((not al_num_eq(d, 4)) and (not al_num_eq(d, 5)) and (d in fpm)):
            return map_put(fpm, d, xav_fpm_add_off(fpm.get(d), imm))
        else:
            return xav_fpm_del_mask(fpm, wmask)
    elif al_equal(__xar_case_k, 12):
        d = nth(1, ins)
        imm = nth(2, ins)
        if ((not al_num_eq(d, 4)) and (not al_num_eq(d, 5)) and (d in fpm)):
            neg = (
                al_wrap((0 - imm))
                if (numberp(imm) and (imm >= -1000000000) and (imm <= 1000000000))
                else sym("raw")
            )
            return map_put(fpm, d, xav_fpm_add_off(fpm.get(d), neg))
        else:
            return xav_fpm_del_mask(fpm, wmask)
    elif al_equal(__xar_case_k, 23):
        d = nth(1, ins)
        s = nth(2, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5)):
            return xav_fpm_del_mask(fpm, wmask)
        elif ((d in fpm) or (not (xav_fp_base_ea(s, rsp, framed, fpm) is None))):
            return map_put(fpm, d, sym("raw"))
        else:
            return fpm
    elif al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 27):
        d = nth(1, ins)
        s = nth(2, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5)):
            return xav_fpm_del_mask(fpm, wmask)
        elif al_num_eq(d, s):
            if (d in fpm):
                return map_del(fpm, d)
            else:
                return fpm
        elif (d in fpm):
            return map_put(fpm, d, sym("raw"))
        else:
            return fpm
    elif al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
        d = nth(1, ins)
        if ((not al_num_eq(d, 4)) and (not al_num_eq(d, 5)) and (d in fpm)):
            return map_put(fpm, d, sym("raw"))
        else:
            return xav_fpm_del_mask(fpm, wmask)
    elif al_equal(__xar_case_k, 76):
        d = nth(2, ins)
        s = nth(3, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5)):
            return xav_fpm_del_mask(fpm, wmask)
        else:
            da = (fpm.get(d) if (d in fpm) else None)
            sa = xav_fp_base_ea(s, rsp, framed, fpm)
            if ((da is None) and (sa is None)):
                return fpm
            elif al_equal(da, sa):
                return map_put(fpm, d, da)
            else:
                return map_put(fpm, d, sym("raw"))
    elif al_equal(__xar_case_k, 148):
        d = nth(1, ins)
        if (al_num_eq(d, 4) or al_num_eq(d, 5)):
            return xav_fpm_del_mask(fpm, wmask)
        elif ((not (xav_fp_base_ea(nth(2, ins), rsp, framed, fpm) is None)) or
            (not (xav_fp_base_ea(nth(3, ins), rsp, framed, fpm) is None))):
            return map_put(fpm, d, sym("raw"))
        else:
            return xav_fpm_del_mask(fpm, wmask)
    else:
        return xav_fpm_del_mask(fpm, wmask)

# Join two rbp/rsp-derived pointer maps at a CFG merge: identical offsets survive, any disagreement widens to `'raw`.
def xav_fpm_merge_keys(ks: XaiIntList, a: XaiFpMap, b: XaiFpMap, acc: XaiFpMap) -> XaiFpMap:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        in_a = al_bool((k in a))
        in_b = al_bool((k in b))
        v = (
            a.get(k)
            if (al_truthy(in_a) and al_truthy(in_b) and al_equal(a.get(k), b.get(k)))
            else sym("raw")
        )
        return xav_fpm_merge_keys(tail(ks), a, b, map_put(acc, k, v))

# Merge two `fp-map` instances monotonically across a CFG join (lattice height 2 per register: absent < offset < `'raw`).
def xav_fpm_merge(a: XaiFpMap, b: XaiFpMap) -> XaiFpMap:
    if (al_num_eq(al_len(a), 0) and al_num_eq(al_len(b), 0)):
        return a
    else:
        return xav_fpm_merge_keys(map_keys(b), a, b, xav_fpm_merge_keys(map_keys(a), a, b, {}))

# Test whether a bit is set in the abstract state's frame/provenance flags word.
def xav_flag_p(flags: int, bit: int) -> bool:
    return al_bool((not al_num_eq((flags & bit), 0)))

# Set a bit in the abstract state's frame/provenance flags word.
def xav_flag_set(flags: int, bit: int) -> int:
    return (flags | bit)

# Clear bit(s) in the frame/provenance flags word (bits 0..12; bits 16.. carry the running-count HI, kept).
def xav_flag_clr(flags: int, bit: int) -> int:
    return (flags & (bit ^ -1))

# Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word.
def xav_vk_get(vk: int, r: int) -> int:
    return ((vk >> (al_wrap((r << 1)) & 63)) & 3)

# Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word.
def xav_vk_set(vk: int, r: int, v: int) -> int:
    sh = al_wrap((r << 1))
    clr = ((al_wrap((3 << (sh & 63))) ^ 4294967295) & 4294967295)
    return ((vk & clr) | al_wrap(((v & 3) << (sh & 63))))

# Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2)
def xav_vk_rank(v: int) -> int:
    __xar_case_k = v
    if al_equal(__xar_case_k, 1):
        return 0
    elif al_equal(__xar_case_k, 3):
        return 1
    elif al_equal(__xar_case_k, 0):
        return 2
    else:
        return 3

# Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw).
def xav_vk_join1(a: int, b: int) -> int:
    if al_num_eq(a, b):
        return a
    elif (xav_vk_rank(a) >= xav_vk_rank(b)):
        return a
    else:
        return b

# Pointwise join of 16 two-bit value kinds. The inverted low bit is the high rank bit;
# the original high bit is the low rank bit. Select the right lane only when its rank is larger.
def xav_vk_join(v1: int, v2: int) -> int:
    diff = (v1 ^ v2)
    hi_diff = (diff & 1431655765)
    right_hi_wins = (v1 & hi_diff)
    right_lo_wins = ((v2 >> 1) & (diff >> 1))
    right = (right_hi_wins | (right_lo_wins & (1431655765 ^ hi_diff)))
    lanes = (right | al_wrap((right << 1)))
    return (v1 ^ (lanes & diff))

# Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction
def xav_inst_rw_masks(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 105):
        return (0, 0, 0, 0)
    elif al_equal(__xar_case_k, 1):
        return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135):
        return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136):
        return ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), 0, 0, 0)
    elif al_equal(__xar_case_k, 142):
        return (xav_bit(nth(1, ins)), 0, 0, 0)
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 70):
        return (0, xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 9):
        return (0, 0, 0, 0)
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13):
        return (xav_bit(nth(1, ins)), 0, 0, 0)
    elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138):
        b = xav_bit(nth(1, ins))
        return (b, b, 0, 0)
    elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 71):
        return (xav_bit(nth(2, ins)), 0, 0, 0)
    elif al_equal(__xar_case_k, 18):
        return (xav_bit(nth(1, ins)), 0, 0, 0)
    elif al_equal(__xar_case_k, 19):
        return (0, xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
        return ((xav_bit(nth(1, ins)) | xav_bit(nth(2, ins))), 0, 0, 0)
    elif al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 163):
        d = nth(1, ins)
        s = nth(2, ins)
        if al_num_eq(d, s):
            return (0, xav_bit(d), 0, 0)
        else:
            return ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
    elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37):
        d = nth(1, ins)
        s = nth(2, ins)
        return ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120):
        return ((xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45):
        return ((xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), 0, 0, 0)
    elif al_equal(__xar_case_k, 52):
        return (1, 4, 0, 0)
    elif al_equal(__xar_case_k, 53):
        return (1, 2051, 0, 0)
    elif al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55):
        return (194, 194, 0, 0)
    elif al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139):
        return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67):
        return ((xav_bit(nth(1, ins)) | 2), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60):
        return (xav_bit(nth(1, ins)), 0, 0, 0)
    elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64):
        return ((1 | xav_bit(nth(1, ins))), 5, 0, 0)
    elif al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66):
        return ((5 | xav_bit(nth(1, ins))), 5, 0, 0)
    elif al_equal(__xar_case_k, 68):
        return (0, 5, 0, 0)
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73):
        return ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(3, ins)), 0, 0)
    elif al_equal(__xar_case_k, 74):
        return ((1 | (xav_bit(nth(1, ins)) | xav_bit(nth(3, ins)))), 1, 0, 0)
    elif al_equal(__xar_case_k, 76):
        d = nth(2, ins)
        s = nth(3, ins)
        return ((xav_bit(d) | xav_bit(s)), xav_bit(d), 0, 0)
    elif al_equal(__xar_case_k, 77):
        return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
        return (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 132):
        return (0, xav_bit(nth(1, ins)), xav_bit(nth(2, ins)), 0)
    elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134):
        return (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 179):
        d = nth(1, ins)
        s = nth(2, ins)
        return (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
    elif al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 155):
        return (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 158):
        d = nth(1, ins)
        s = nth(2, ins)
        return (0, 0, (1 | (xav_bit(d) | xav_bit(s))), xav_bit(d))
    elif al_equal(__xar_case_k, 91):
        return (0, 0, (xav_bit(nth(1, ins)) | xav_bit(nth(2, ins))), 0)
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        return (xav_bit(nth(1, ins)), 0, xav_bit(nth(3, ins)), 0)
    elif al_equal(__xar_case_k, 103):
        return (3, 15, 0, 0)
    elif al_equal(__xar_case_k, 104):
        return (2, 5, 0, 0)
    elif al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131):
        return (0, 0, (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162):
        return (0, 0, (xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 112):
        return (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 113):
        d = nth(1, ins)
        s1 = nth(2, ins)
        s2 = nth(3, ins)
        if al_num_eq(s1, s2):
            return (0, 0, 0, xav_bit(d))
        else:
            return (0, 0, (xav_bit(s1) | xav_bit(s2)), xav_bit(d))
    elif al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 173):
        return (0, 0, xav_bit(nth(2, ins)), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 168):
        d = nth(1, ins)
        s = nth(2, ins)
        if al_num_eq(d, s):
            return (0, 0, 0, xav_bit(d))
        else:
            return (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
    elif al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170):
        d = nth(1, ins)
        s = nth(2, ins)
        return (0, 0, (xav_bit(d) | xav_bit(s)), xav_bit(d))
    elif al_equal(__xar_case_k, 171):
        return (xav_bit(nth(2, ins)), 0, 0, xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 174):
        return (0, 0, (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176):
        return (0, 0, (xav_bit(nth(1, ins)) | (xav_bit(nth(2, ins)) | xav_bit(nth(3, ins)))), xav_bit(nth(1, ins)))
    elif al_equal(__xar_case_k, 177):
        return (0, xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 178):
        return (xav_bit(nth(1, ins)), 0, 0, 0)
    else:
        return (0, 0, 0, 0)

# Find first set bit index in 16-bit mask (for diagnostic reporting)
def xav_first_bit_loop(mask: int, i: int) -> int:
    if (i >= 16):
        return -1
    elif (not al_num_eq((mask & al_wrap((1 << (i & 63)))), 0)):
        return i
    else:
        return xav_first_bit_loop(mask, al_wrap((i + 1)))

# Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40]
def xav_is_gc_slot_p(framed: bool, nslots: int, off: int) -> bool:
    return (
        (
            al_bool((nslots > 3)) and
            (al_bool((off <= -40)) and al_bool((off >= al_wrap((-8 * al_wrap((nslots + 1)))))))
        )
        if al_truthy(framed)
        else None
    )

# Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask
def xav_align_down_8(x: int) -> int:
    return (x & -8)

# Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi)
def xav_taint_gc_loop(slot: int, end_slot: int, rslots: XaiRslotsMap) -> XaiRslotsMap:
    if (slot > end_slot):
        return rslots
    else:
        return xav_taint_gc_loop(al_wrap((slot + 8)), end_slot, map_put(rslots, slot, True))

# Taint 8-byte stack slots overlapped by a raw/partial/unaligned store over [lo, hi): fully covered slots become raw (t),
# while a partially covered 'uninit slot stays 'uninit so its unwritten or stale bytes remain unreadable.
def xav_taint_store_loop(slot: int, end_slot: int, lo: int, hi: int, rslots: XaiRslotsMap) -> XaiRslotsMap:
    if (slot > end_slot):
        return rslots
    else:
        return xav_taint_store_loop(al_wrap((slot + 8)), end_slot, lo, hi, (
            rslots
            if (((slot < lo) or (al_wrap((slot + 8)) > hi)) and al_eq(rslots.get(slot), sym("uninit")))
            else map_put(rslots, slot, True)
        ))

# Clip a stack store span [lo, hi) below the frame header (-32) and apply coverage-aware raw tainting at any depth: a
# raw store far below the GC window still taints its slot, so a later 8-byte reload of it is raw, never "any".
def xav_taint_store_range(lo: int, hi: int, rslots: XaiRslotsMap) -> XaiRslotsMap:
    ahi = (hi if (hi < -32) else -32)
    if (lo >= ahi):
        return rslots
    else:
        return xav_taint_store_loop(xav_align_down_8(lo), xav_align_down_8(al_wrap((ahi - 1))), lo, hi, rslots)

# Mark the 8-byte stack slots at rbp offsets from OFF down to END (step 8) 'uninit (unknown contents); with KEEP-RAW,
# slots already known to hold raw values stay raw.
def xav_uninit_range_loop(off, end, rslots, keep_raw):
    if (off < end):
        return rslots
    else:
        return xav_uninit_range_loop(al_wrap((off - 8)), end, (
            rslots
            if (al_truthy(keep_raw) and al_eq(rslots.get(off), True))
            else map_put(rslots, off, sym("uninit"))
        ), keep_raw)

# Value kind of an 8-byte load from the frame slot at rbp offset ROFF (tracked when 8-aligned and <= TOP): 'nfx is a
# tagged pointer (1) and a raw tag is raw (2). An 'uninit GC slot of the counted window (GC-P: never written, or not
# scanned by the last GC) holds garbage, never a root, so it is raw (2); an 'uninit spill slot outside the window keeps
# "any" (3), as the allocator spills only non-pointer values there (a fixnum may live across a GC call unscanned).
# Other tracked slots are "any" (3) unless GC-P marks a scanned root (1). Above TOP, the frame header words (GC count
# word [rbp-8], saved rbp [rbp+0], return address [rbp+8]) are raw machine words (2) and only the caller's stack
# arguments ([rbp+16] and up) are "any" (3). A misaligned load splices the bytes of two slots: raw (2).
def xav_frame_load_kind(roff: int, top: int, rslots: XaiRslotsMap, gc_p: bool) -> int:
    if (not al_num_eq((roff & 7), 0)):
        return 2
    elif (roff > top):
        if ((roff >= -8) and (roff < 16)):
            return 2
        else:
            return 3
    else:
        rtag = rslots.get(roff)
        if (al_eq(rtag, sym("nfx")) or al_eq(rtag, sym("fx"))):
            return 1
        elif al_eq(rtag, sym("uninit")):
            if al_truthy(gc_p):
                return 2
            else:
                return 3
        elif (not (rtag is None)):
            return 2
        elif al_truthy(gc_p):
            return 1
        else:
            return 3

# Running GC slot counts: bits 16.. of the frame flags word hold HI, the largest count any path into this point may
# have in [rbp-8], while nslots holds the smallest (xav-state-merge keeps both).
def xav_hi(flags):
    return (flags >> 16)

# Replace HI in a frame flags word.
def xav_hi_set(flags, h):
    return ((flags & 65535) | al_wrap((h << 16)))

# Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
#   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
#          5=flt/simd-store, 6=sib-load, 7=sib-store
def xav_mem_access_info(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 2):
        return (1, nth(2, ins), nth(3, ins), 8)
    elif al_equal(__xar_case_k, 135):
        return (1, nth(2, ins), nth(3, ins), 4)
    elif al_equal(__xar_case_k, 136):
        return (4, nth(1, ins), nth(2, ins), 4)
    elif al_equal(__xar_case_k, 38):
        return (1, nth(2, ins), nth(3, ins), 1)
    elif al_equal(__xar_case_k, 81):
        return (2, nth(2, ins), nth(3, ins), 16)
    elif al_equal(__xar_case_k, 95):
        return (2, nth(2, ins), nth(3, ins), 8)
    elif al_equal(__xar_case_k, 97):
        return (2, nth(2, ins), nth(3, ins), 16)
    elif al_equal(__xar_case_k, 106):
        return (2, nth(2, ins), nth(3, ins), 32)
    elif al_equal(__xar_case_k, 111):
        return (2, nth(2, ins), nth(3, ins), 8)
    elif al_equal(__xar_case_k, 114):
        return (2, nth(2, ins), nth(3, ins), 4)
    elif al_equal(__xar_case_k, 121):
        return (2, nth(2, ins), nth(3, ins), 32)
    elif al_equal(__xar_case_k, 134):
        return (2, nth(2, ins), nth(3, ins), 16)
    elif al_equal(__xar_case_k, 171):
        return (2, nth(2, ins), nth(3, ins), 16)
    elif al_equal(__xar_case_k, 126):
        return (2, nth(2, ins), nth(3, ins), 4)
    elif al_equal(__xar_case_k, 127):
        return (2, nth(2, ins), nth(3, ins), 32)
    elif al_equal(__xar_case_k, 3):
        return (3, nth(1, ins), nth(2, ins), 8)
    elif al_equal(__xar_case_k, 142):
        return (3, nth(1, ins), nth(2, ins), 8)
    elif al_equal(__xar_case_k, 39):
        return (4, nth(1, ins), nth(2, ins), 1)
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        return (4, nth(1, ins), nth(2, ins), 8)
    elif al_equal(__xar_case_k, 96):
        return (5, nth(1, ins), nth(2, ins), 8)
    elif al_equal(__xar_case_k, 98):
        return (5, nth(1, ins), nth(2, ins), 16)
    elif al_equal(__xar_case_k, 151):
        return (5, nth(1, ins), nth(2, ins), 16)
    elif al_equal(__xar_case_k, 107):
        return (5, nth(1, ins), nth(2, ins), 32)
    elif al_equal(__xar_case_k, 115):
        return (5, nth(1, ins), nth(2, ins), 4)
    elif al_equal(__xar_case_k, 122):
        return (5, nth(1, ins), nth(2, ins), 32)
    elif al_equal(__xar_case_k, 128):
        return (5, nth(1, ins), nth(2, ins), 32)
    elif al_equal(__xar_case_k, 40):
        return (6, nth(2, ins), 0, 1)
    elif al_equal(__xar_case_k, 42):
        return (6, nth(2, ins), 0, 4)
    elif al_equal(__xar_case_k, 44):
        return (6, nth(2, ins), 0, 8)
    elif al_equal(__xar_case_k, 120):
        return (6, nth(2, ins), 0, 4)
    elif al_equal(__xar_case_k, 41):
        return (7, nth(1, ins), 0, 1)
    elif al_equal(__xar_case_k, 43):
        return (7, nth(1, ins), 0, 4)
    elif al_equal(__xar_case_k, 45):
        return (7, nth(1, ins), 0, 8)
    else:
        return (0, 0, 0, 0)

# Static .rodata object labels that may be tagged immediately after (15 dst lbl) via (11 dst tag).
# Excludes all defined .text code labels (code-lbls) and xfn_* / xfn:* prefixes so raw code pointers cannot be laundered!
def xav_static_data_tag_p(lbl, tag: int, code_lbls: XaiStrSet) -> bool:
    if ((not stringp(lbl)) or
        ((not (code_lbls is None)) and (xav_lbl_key(lbl) in code_lbls)) or
        al_truthy(xav_str_starts_with_p(lbl, "xfn_")) or
        al_truthy(xav_str_starts_with_p(lbl, "xfn:")) or
        al_truthy(xav_str_contains_p(lbl, "_xfn_")) or
        al_truthy(xav_str_contains_p(lbl, "_xfn:"))):
        return None
    else:
        __xar_case_k = tag
        if al_equal(__xar_case_k, 2):
            return al_or(
                xav_str_starts_with_p(lbl, "xstr_"),
                lambda: al_or(
                    xav_str_starts_with_p(lbl, "xbx_db_"),
                    lambda: al_or(xav_str_contains_p(lbl, "_xstr_"), lambda: xav_str_contains_p(lbl, "_xbx_db_"))
                )
            )
        elif al_equal(__xar_case_k, 4):
            return al_or(
                xav_str_starts_with_p(lbl, "xclo_"),
                lambda: al_or(
                    xav_str_starts_with_p(lbl, "xclo:"),
                    lambda: al_or(
                        xav_str_starts_with_p(lbl, "rt_clo_"),
                        lambda: al_or(xav_str_contains_p(lbl, "_xclo_"), lambda: xav_str_contains_p(lbl, "_xclo:"))
                    )
                )
            )
        elif al_equal(__xar_case_k, 5):
            return al_or(
                xav_str_starts_with_p(lbl, "xbx_df64_"),
                lambda: al_or(
                    xav_str_starts_with_p(lbl, "xbx_dtv_"),
                    lambda: al_or(xav_str_contains_p(lbl, "_xbx_df64_"), lambda: xav_str_contains_p(lbl, "_xbx_dtv_"))
                )
            )
        else:
            return None

# Known non-fixnum mov-rrip data labels (symbols, empty string, bigints, quoted constants; not xg_* globals)
def xav_rrip_nonfx_lbl_p(lbl):
    return (
        (
            True
            if al_equal(lbl, "rt_val_t")
            else (
                True
                if al_equal(lbl, "rt_val_empty_str")
                else al_or(
                    xav_str_starts_with_p(lbl, "xsym_"),
                    lambda: al_or(
                        xav_str_starts_with_p(lbl, "xbig_"),
                        lambda: al_or(
                            xav_str_starts_with_p(lbl, "xq_"),
                            lambda: al_or(
                                xav_str_contains_p(lbl, "_xsym_"),
                                lambda: al_or(xav_str_contains_p(lbl, "_xbig_"), lambda: xav_str_contains_p(lbl, "_xq_"))
                            )
                        )
                    )
                )
            )
        )
        if stringp(lbl)
        else None
    )

# Runtime helpers known to return non-fixnum tagged pointers (never fixnums)
def xav_rt_nonfx_ret_p(tgt):
    return (
        stringp(tgt) and
        (
            al_equal(tgt, "rt_b_cons") or
            (
                al_equal(tgt, "rt_alloc_clo") or
                (
                    al_equal(tgt, "rt_make_clo") or
                    (
                        al_equal(tgt, "rt_b_vec") or
                        (
                            al_equal(tgt, "rt_b_cat") or
                            (
                                al_equal(tgt, "rt_b_str") or
                                (al_equal(tgt, "rt_b_list") or (al_equal(tgt, "rt_b_map") or al_equal(tgt, "rt_b_f64_box")))
                            )
                        )
                    )
                )
            )
        )
    )

# Update reg-vkind, raw-slots, and non-fixnum mask (nfx) for a non-call instruction.
# raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
# Non-fixnum tagged values (nil=7, heap/static pointers) are tracked in nfx so tag-forging ALU ops yield raw (2)!
def xav_update_vkind(ins: list[Any], prev_ins, prev_vk: int, prev_nfx: int, rsp: int, framed: bool, nslots: int, vk: int, rslots: XaiRslotsMap, r10_alloc: bool, nfx: int, code_lbls: XaiStrSet, fpm: XaiFpMap):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 139):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 53):
        return (xav_vk_set(vk, 0, 2), rslots, xav_nfx_clr(nfx, 0))
    elif al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
        dst = nth(1, ins)
        cnt = nth(2, ins)
        is_pow2_mod = (
            al_bool(al_num_eq(op, 35)) and
            (
                al_bool((not (prev_ins is None))) and
                (
                    al_bool(al_num_eq(head(prev_ins), 34)) and
                    (
                        al_bool(al_num_eq(nth(1, prev_ins), dst)) and
                        (
                            al_bool(al_num_eq(nth(2, prev_ins), cnt)) and
                            (
                                al_bool(al_num_eq(xav_vk_get(prev_vk, dst), 1)) and
                                al_bool((not al_truthy(xav_nfx_p(prev_nfx, dst))))
                            )
                        )
                    )
                )
            )
        )
        if al_num_eq(cnt, 0):
            return (vk, rslots, nfx)
        elif al_truthy(is_pow2_mod):
            return (xav_vk_set(vk, dst, 1), rslots, xav_nfx_clr(nfx, dst))
        else:
            return (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 34):
        dst = nth(1, ins)
        cnt = (nth(2, ins) & 63)
        cur = xav_vk_get(vk, dst)
        k = (cur if al_num_eq(cnt, 0) else (1 if (cnt >= 3) else (2 if (al_num_eq(cur, 2) or al_truthy(xav_nfx_p(nfx, dst))) else (1 if al_num_eq(cur, 1) else 3))))
        nnfx = (nfx if al_num_eq(cnt, 0) else xav_nfx_clr(nfx, dst))
        return (xav_vk_set(vk, dst, k), rslots, nnfx)
    elif al_equal(__xar_case_k, 52):
        return (xav_vk_set(vk, 2, 2), rslots, xav_nfx_clr(nfx, 2))
    elif al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 68):
        return (xav_vk_set(xav_vk_set(vk, 0, 2), 2, 2), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
    elif al_equal(__xar_case_k, 77):
        dst = nth(1, ins)
        src = nth(2, ins)
        imm = nth(3, ins)
        sk = xav_vk_get(vk, src)
        k = (1 if al_num_eq((imm & 7), 0) else (2 if (al_num_eq(sk, 2) or al_truthy(xav_nfx_p(nfx, src))) else (1 if al_num_eq(sk, 1) else 3)))
        return (xav_vk_set(vk, dst, k), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 4):
        dst = nth(1, ins)
        imm = nth(2, ins)
        is_nil = al_equal(imm, 7)
        k = (1 if (al_truthy(is_nil) or al_equal((imm % 8), 0)) else 2)
        return (xav_vk_set(vk, dst, k), rslots, xav_nfx_put(nfx, dst, is_nil))
    elif al_equal(__xar_case_k, 16):
        dst = nth(1, ins)
        lbl = nth(2, ins)
        return (xav_vk_set(vk, dst, 1), rslots, xav_nfx_put(nfx, dst, xav_rrip_nonfx_lbl_p(lbl)))
    elif al_equal(__xar_case_k, 15):
        dst = nth(1, ins)
        return (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 14):
        dst = nth(1, ins)
        base = nth(2, ins)
        disp = nth(3, ins)
        lo = (disp & 7)
        bk = xav_vk_get(vk, base)
        bnfx = xav_nfx_p(nfx, base)
        is_static_tag = (
            (
                (
                    xav_static_data_tag_p(nth(2, prev_ins), disp, code_lbls)
                    if al_num_eq(nth(1, prev_ins), base)
                    else None
                )
                if al_num_eq(head(prev_ins), 15)
                else None
            )
            if (not (prev_ins is None))
            else None
        )
        is_ptr_tag = (
            is_static_tag
            if al_truthy(is_static_tag)
            else (
                True
                if (al_num_eq(base, 12) and (not al_num_eq(lo, 0)))
                else ((r10_alloc if (not al_num_eq(lo, 0)) else None) if al_num_eq(base, 10) else None)
            )
        )
        k = (1 if al_truthy(is_ptr_tag) else (2 if (al_num_eq(base, 12) and al_num_eq(lo, 0)) else (2 if al_num_eq(bk, 2) else (2 if (not al_num_eq(lo, 0)) else (2 if (al_truthy(bnfx) and (not al_num_eq(disp, 0))) else (1 if al_num_eq(bk, 1) else 3))))))
        dnfx = (
            is_ptr_tag
            if al_truthy(is_ptr_tag)
            else ((al_bool(al_num_eq(disp, 0)) and al_bool((not al_num_eq(k, 2)))) if al_truthy(bnfx) else None)
        )
        return (xav_vk_set(vk, dst, k), rslots, xav_nfx_put(nfx, dst, dnfx))
    elif al_equal(__xar_case_k, 1):
        d = nth(1, ins)
        s = nth(2, ins)
        return (xav_vk_set(vk, d, xav_vk_get(vk, s)), rslots, xav_nfx_put(nfx, d, xav_nfx_p(nfx, s)))
    elif al_equal(__xar_case_k, 2):
        dst = nth(1, ins)
        base = nth(2, ins)
        off = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if al_eq(be, sym("raw")):
            return (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
        elif (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (xav_vk_set(vk, dst, xav_frame_load_kind(roff, -40, rslots, xav_is_gc_slot_p(framed, nslots, roff))), rslots, xav_nfx_put(nfx, dst, (al_bool(al_num_eq((roff & 7), 0)) and al_eq(rslots.get(roff), sym("nfx")))))
        elif numberp(be):
            return (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
        else:
            return (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 3):
        base = nth(1, ins)
        off = nth(2, ins)
        src = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            if (al_num_eq((roff & 7), 0) and (roff <= -40)):
                sk = xav_vk_get(vk, src)
                if (al_num_eq(sk, 2) or al_num_eq(sk, 0)):
                    return (vk, map_put(rslots, roff, True), nfx)
                elif al_truthy(xav_nfx_p(nfx, src)):
                    return (vk, map_put(rslots, roff, sym("nfx")), nfx)
                else:
                    return (vk, (map_del(rslots, roff) if (roff in rslots) else rslots), nfx)
            else:
                return (vk, xav_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 142):
        base = nth(1, ins)
        off = nth(2, ins)
        imm = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            if (al_num_eq((roff & 7), 0) and (roff <= -40)):
                return (vk, (map_put(rslots, roff, sym("nfx")) if al_equal(imm, 7) else ((map_del(rslots, roff) if (roff in rslots) else rslots) if al_num_eq((imm & 7), 0) else map_put(rslots, roff, True))), nfx)
            else:
                return (vk, xav_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136):
        base = nth(1, ins)
        off = nth(2, ins)
        width = (4 if al_num_eq(op, 136) else 1)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (vk, xav_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        base = nth(1, ins)
        off = nth(2, ins)
        d = (0 if al_num_eq(op, 74) else nth(3, ins))
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        fp = (numberp(be) if al_truthy(framed) else None)
        roff = (al_wrap((al_wrap((be + off)) + 8)) if al_truthy(fp) else 0)
        dk = (2 if al_eq(be, sym("raw")) else (xav_frame_load_kind(roff, -40, rslots, xav_is_gc_slot_p(framed, nslots, roff)) if al_truthy(fp) else (2 if numberp(be) else 3)))
        dnfx = (
            (al_bool(al_num_eq((roff & 7), 0)) and al_eq(rslots.get(roff), sym("nfx")))
            if al_truthy(fp)
            else None
        )
        nrslots = (xav_taint_store_range(roff, al_wrap((roff + 8)), rslots) if al_truthy(fp) else rslots)
        return (xav_vk_set(vk, d, dk), nrslots, xav_nfx_put(nfx, d, dnfx))
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        base = nth(1, ins)
        off = nth(2, ins)
        width = (lambda __xar_k: (4 if al_equal(__xar_k, 115) else (8 if al_equal(__xar_k, 96) else (16 if al_equal(__xar_k, 98) or al_equal(__xar_k, 151) else 32))))(op)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (vk, xav_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
        dst = nth(1, ins)
        imm = nth(2, ins)
        cur = xav_vk_get(vk, dst)
        dnfx = xav_nfx_p(nfx, dst)
        is_static_tag = (
            (
                (
                    (
                        xav_static_data_tag_p(nth(2, prev_ins), imm, code_lbls)
                        if al_num_eq(nth(1, prev_ins), dst)
                        else None
                    )
                    if al_num_eq(head(prev_ins), 15)
                    else None
                )
                if (not (prev_ins is None))
                else None
            )
            if al_num_eq(op, 11)
            else None
        )
        is_alloc_tag = (
            (
                ((al_bool((imm >= 1)) and al_bool((imm <= 6))) if al_truthy(r10_alloc) else None)
                if al_num_eq(dst, 10)
                else None
            )
            if al_num_eq(op, 11)
            else None
        )
        k = (1 if (al_truthy(is_static_tag) or al_truthy(is_alloc_tag)) else (2 if al_num_eq(cur, 2) else (2 if (not al_num_eq((imm & 7), 0)) else (2 if (al_truthy(dnfx) and (not al_equal(imm, 0))) else cur))))
        nnfx = (xav_nfx_set(nfx, dst) if (al_truthy(is_static_tag) or al_truthy(is_alloc_tag)) else (nfx if (al_truthy(dnfx) and al_equal(imm, 0) and (not al_num_eq(k, 2))) else xav_nfx_clr(nfx, dst)))
        return (xav_vk_set(vk, dst, k), rslots, nnfx)
    elif al_equal(__xar_case_k, 31):
        dst = nth(1, ins)
        imm = nth(2, ins)
        k = (1 if al_num_eq((imm & 7), 0) else 2)
        return (xav_vk_set(vk, dst, k), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 27):
        d = nth(1, ins)
        s = nth(2, ins)
        if al_num_eq(d, s):
            return (xav_vk_set(vk, d, 1), rslots, xav_nfx_clr(nfx, d))
        else:
            dk = xav_vk_get(vk, d)
            sk = xav_vk_get(vk, s)
            return (xav_vk_set(vk, d, (2 if (al_num_eq(dk, 2) or
                al_num_eq(sk, 2) or
                al_truthy(xav_nfx_p(nfx, d)) or
                al_truthy(xav_nfx_p(nfx, s))) else (1 if (al_num_eq(dk, 1) and al_num_eq(sk, 1)) else 3))), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 163):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, (1 if al_num_eq(d, nth(2, ins)) else 2)), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26):
        d = nth(1, ins)
        s = nth(2, ins)
        dk = xav_vk_get(vk, d)
        sk = xav_vk_get(vk, s)
        return (xav_vk_set(vk, d, (2 if (al_num_eq(dk, 2) or
            al_num_eq(sk, 2) or
            al_truthy(xav_nfx_p(nfx, d)) or
            al_truthy(xav_nfx_p(nfx, s))) else (1 if (al_num_eq(dk, 1) and al_num_eq(sk, 1)) else 3))), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 37):
        d = nth(1, ins)
        s = nth(2, ins)
        dk = xav_vk_get(vk, d)
        sk = xav_vk_get(vk, s)
        is_fx_mul = (
            (
                (
                    al_or(
                        (
                            (
                                lambda pk:
                                    (
                                        (al_bool(al_num_eq(pk, 1)) or al_bool(al_num_eq(pk, 3))) and
                                        (
                                            al_bool((not al_truthy(xav_nfx_p(prev_nfx, d)))) and
                                            (
                                                (al_bool(al_num_eq(sk, 1)) or al_bool(al_num_eq(sk, 3))) and
                                                al_bool((not al_truthy(xav_nfx_p(nfx, s))))
                                            )
                                        )
                                    )
                            )(xav_vk_get(prev_vk, d))
                            if al_num_eq(nth(1, prev_ins), d)
                            else None
                        ),
                        lambda: (
                            (
                                lambda pk:
                                    (
                                        (al_bool(al_num_eq(pk, 1)) or al_bool(al_num_eq(pk, 3))) and
                                        (
                                            al_bool((not al_truthy(xav_nfx_p(prev_nfx, s)))) and
                                            (
                                                (al_bool(al_num_eq(dk, 1)) or al_bool(al_num_eq(dk, 3))) and
                                                al_bool((not al_truthy(xav_nfx_p(nfx, d))))
                                            )
                                        )
                                    )
                            )(xav_vk_get(prev_vk, s))
                            if al_num_eq(nth(1, prev_ins), s)
                            else None
                        )
                    )
                    if al_num_eq(nth(2, prev_ins), 3)
                    else None
                )
                if al_num_eq(head(prev_ins), 36)
                else None
            )
            if (not (prev_ins is None))
            else None
        )
        return (xav_vk_set(vk, d, (1 if al_truthy(is_fx_mul) else (xav_imul_imm_kind(nth(2, prev_ins)) if al_truthy(xav_imm_mov_p(prev_ins, s, d)) else (xav_imul_imm_kind(nth(2, prev_ins)) if al_truthy(xav_imm_mov_p(prev_ins, d, s)) else (2 if (al_num_eq(dk, 2) or
            al_num_eq(sk, 2) or
            al_truthy(xav_nfx_p(nfx, d)) or
            al_truthy(xav_nfx_p(nfx, s))) else (1 if (al_num_eq(dk, 1) and al_num_eq(sk, 1)) else 3)))))), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 61):
        d = nth(1, ins)
        dk = xav_vk_get(vk, d)
        k = (2 if (al_num_eq(dk, 2) or al_truthy(xav_nfx_p(nfx, d))) else (1 if al_num_eq(dk, 1) else 3))
        return (xav_vk_set(vk, d, k), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 62):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 44):
        d = nth(1, ins)
        be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)
        return (xav_vk_set(vk, d, (2 if (not (be is None)) else 3)), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 19):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, (2 if (al_num_eq(d, 5) or (not al_truthy(framed))) else 3)), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 70):
        dst = nth(1, ins)
        off = nth(2, ins)
        return (xav_vk_set(vk, dst, (2 if (not al_truthy(xav_tc_value_off_p(off))) else (1 if ((off >= 232) and (off <= 256)) else 3))), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 76):
        d = nth(2, ins)
        s = nth(3, ins)
        return (xav_vk_set(vk, d, xav_vk_join1(xav_vk_get(vk, d), xav_vk_get(vk, s))), rslots, xav_nfx_put(nfx, d, al_or(xav_nfx_p(nfx, d), lambda: xav_nfx_p(nfx, s))))
    elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64):
        r = nth(1, ins)
        k = (
            2
            if (al_num_eq(xav_vk_get(vk, 0), 2) or
                al_num_eq(xav_vk_get(vk, r), 2) or
                al_truthy(xav_nfx_p(nfx, 0)) or
                al_truthy(xav_nfx_p(nfx, r)))
            else 3
        )
        return (xav_vk_set(xav_vk_set(vk, 0, k), 2, k), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
    elif al_equal(__xar_case_k, 104):
        return (xav_vk_set(xav_vk_set(vk, 0, 2), 2, 2), rslots, xav_nfx_clr(xav_nfx_clr(nfx, 0), 2))
    elif al_equal(__xar_case_k, 103):
        return (xav_vk_set(xav_vk_set(xav_vk_set(xav_vk_set(vk, 0, 2), 1, 2), 2, 2), 3, 2), rslots, (nfx & 65520))
    else:
        return (vk, rslots, nfx)

# True when the previous instruction loaded the integer constant multiplier into register r (`mov r, imm`) and the
# other imul operand is a different register, so `imul` multiplies by a known immediate like imul-rri (77).
def xav_imm_mov_p(prev_ins, r: int, other: int) -> bool:
    return (
        al_bool((not (prev_ins is None))) and
        (
            al_bool(al_num_eq(head(prev_ins), 4)) and
            (
                al_bool(al_num_eq(nth(1, prev_ins), r)) and
                (al_bool((not al_num_eq(r, other))) and numberp(nth(2, prev_ins)))
            )
        )
    )

# Value kind of an integer-constant product (`mov r, imm; imul`): imm % 8 == 0 always produces low 3 bits == 0
# (valid tagged fixnum; `mod` handles 64-bit BigInts without crashing). An odd immediate can forge tags on any
# non-fixnum operand (including tagged heap pointers and 'any' values), so it stays raw (2) unless AIR MIR's
# `aux.fx` already proved the other operand is a fixnum.
def xav_imul_imm_kind(imm) -> int:
    if al_equal((imm % 8), 0):
        return 1
    else:
        return 2

# Return a conservative 16-bit superset of all GPRs written by `ins`, failing closed (65535) on calls or unknown ops.
def xav_gpr_write_superset(ins: list[Any]) -> int:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 59):
        return 65535
    elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 20):
        return 16
    elif al_equal(__xar_case_k, 19):
        return (xav_bit(nth(1, ins)) | 16)
    elif al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 178) or al_equal(__xar_case_k, 179):
        return 0
    else:
        _r, wm, _xr, _xw = xav_amir_rw_masks(ins)
        if al_num_eq(wm, 0):
            return 65535
        else:
            return wm

# Assign fresh distinct value IDs to every GPR bit set in `wmask`, returning `(values new-vids new-nid)`.
def xav_vid_kill_mask(vids: XaiIntIntMap, wmask: int, r: int, nid: int):
    if (r >= 16):
        return (vids, nid)
    elif (not al_num_eq((wmask & xav_bit(r)), 0)):
        return xav_vid_kill_mask(map_put(vids, r, nid), wmask, al_wrap((r + 1)), al_wrap((nid + 1)))
    else:
        return xav_vid_kill_mask(vids, wmask, al_wrap((r + 1)), nid)

# Forward-simulate intra-block register copy equivalence over `[idx, limit)` where equal IDs guarantee bit-identical 64-bit GPR contents.
def xav_vid_sim_loop(imap: XaiInstVec, idx: int, limit: int, vids: XaiIntIntMap, nid: int) -> XaiIntIntMap:
    if (idx >= limit):
        return vids
    else:
        ins = al_at(imap, idx)
        op = head(ins)
        if al_num_eq(op, 1):
            d = nth(1, ins)
            s = nth(2, ins)
            return xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, map_put(vids, d, al_map_get_or(vids, s, s)), nid)
        else:
            wm = xav_gpr_write_superset(ins)
            if al_num_eq(wm, 0):
                return xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, vids, nid)
            elif al_num_eq(wm, 65535):
                return xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, {}, 16)
            else:
                v2, nid2 = xav_vid_kill_mask(vids, wm, 0, nid)
                return xav_vid_sim_loop(imap, al_wrap((idx + 1)), limit, v2, nid2)

# Collect the 16-bit mask of all GPRs whose simulated value ID equals `v1` or `v2`.
def xav_vid_match_mask_loop(vids: XaiIntIntMap, v1: int, v2: int, r: int, acc: int) -> int:
    if (r >= 16):
        return acc
    else:
        vr = al_map_get_or(vids, r, r)
        return xav_vid_match_mask_loop(vids, v1, v2, al_wrap((r + 1)), ((acc | xav_bit(r)) if (al_num_eq(vr, v1) or al_num_eq(vr, v2)) else acc))

# Copy-equivalence partitions: a list of 16 class representatives (the lowest-numbered GPR holding the same 64-bit
# value), so `(0 1 ... 15)` means no two registers are known equal.
def xav_eq_identity() -> list[Any]:
    return [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]

# Seed vid map for a partition (each register mapped to its representative, singletons left implicit); nil is identity.
def xav_eq_to_vids(eq0, r: int, m: XaiIntIntMap) -> XaiIntIntMap:
    if (not pairp(eq0)):
        return m
    elif al_num_eq(head(eq0), r):
        return xav_eq_to_vids(tail(eq0), al_wrap((r + 1)), m)
    else:
        return xav_eq_to_vids(tail(eq0), al_wrap((r + 1)), map_put(m, r, head(eq0)))

# Canonical partition of a simulated vid map: each register maps to the lowest register sharing its vid (`first`
# remembers the first register seen per vid), in one pass.
def xav_eq_canon(vids: XaiIntIntMap, r: int, first: XaiIntIntMap, acc: list[Any]) -> list[Any]:
    if (r >= 16):
        return reverse(acc)
    else:
        id = al_map_get_or(vids, r, r)
        f = first.get(id)
        if (f is None):
            return xav_eq_canon(vids, al_wrap((r + 1)), map_put(first, id, r), cons(r, acc))
        else:
            return xav_eq_canon(vids, al_wrap((r + 1)), first, cons(f, acc))

# One-pass meet of two partitions keyed by the representative pair `16 * a + b`: registers stay equal only when equal
# in both.
def xav_eq_meet_loop(a: list[Any], b: list[Any], r: int, first: XaiIntIntMap, acc: list[Any]) -> list[Any]:
    if ((a is None) or (b is None)):
        return reverse(acc)
    else:
        k = al_wrap((al_wrap((head(a) * 16)) + head(b)))
        f = first.get(k)
        if (f is None):
            return xav_eq_meet_loop(tail(a), tail(b), al_wrap((r + 1)), map_put(first, k, r), cons(r, acc))
        else:
            return xav_eq_meet_loop(tail(a), tail(b), al_wrap((r + 1)), first, cons(f, acc))

# Meet (intersection) of two copy partitions at a CFG join.
def xav_eq_meet(a: list[Any], b: list[Any]) -> list[Any]:
    if al_equal(a, b):
        return a
    else:
        return xav_eq_meet_loop(a, b, 0, {}, None)

# Fixnum-test implications: an alist of `(f . w)` sorted by `f`, each meaning register `f` nonzero proves register `w`
# a fixnum (the flag a `(1 t w) (31 t 7) (140 "e" f) (141 f)` test leaves for a later `test f, f` branch).
def xav_impl_kill(impl: list[Any], wm: int, acc: list[Any]) -> list[Any]:
    if (impl is None):
        return reverse(acc)
    elif ((not al_num_eq((wm & xav_bit(head(head(impl)))), 0)) or
        (not al_num_eq((wm & xav_bit(tail(head(impl)))), 0))):
        return xav_impl_kill(tail(impl), wm, acc)
    else:
        return xav_impl_kill(tail(impl), wm, cons(head(impl), acc))

# Insert implication `(f . w)` into a sorted alist that holds no entry for `f`.
def xav_impl_add(impl: list[Any], f: int, w: int, acc: list[Any]) -> list[Any]:
    if ((impl is None) or (head(head(impl)) > f)):
        return xav_append_fast(reverse(acc), cons(cons(f, w), impl))
    else:
        return xav_impl_add(tail(impl), f, w, cons(head(impl), acc))

# Witness register an implication alist records for flag `f`, or -1.
def xav_impl_get(impl: list[Any], f: int) -> int:
    if (impl is None):
        return -1
    elif al_num_eq(head(head(impl)), f):
        return tail(head(impl))
    else:
        return xav_impl_get(tail(impl), f)

# Meet of sorted implication alists at a CFG join: keep the entries both paths carry.
def xav_impl_meet(a: list[Any], b: list[Any], acc: list[Any]) -> list[Any]:
    if ((a is None) or (b is None)):
        return reverse(acc)
    elif (head(head(a)) < head(head(b))):
        return xav_impl_meet(tail(a), b, acc)
    elif (head(head(a)) > head(head(b))):
        return xav_impl_meet(a, tail(b), acc)
    elif al_num_eq(tail(head(a)), tail(head(b))):
        return xav_impl_meet(tail(a), tail(b), cons(head(a), acc))
    else:
        return xav_impl_meet(tail(a), tail(b), acc)

# Witness `w` when the `(141 f)` at `idx` completes `(1 t w) (31 t 7) (140 "e" f) (141 f)` inside the block range that
# starts at `lo` (so f = 1 exactly when `w & 7 == 0`), else -1. `w` must survive the test (w != t, w != f).
def xav_impl_idiom_w(imap: XaiInstVec, lo: int, idx: int, f: int) -> int:
    if (al_wrap((idx - 3)) < lo):
        return -1
    else:
        i1 = al_at(imap, al_wrap((idx - 1)))
        i2 = al_at(imap, al_wrap((idx - 2)))
        i3 = al_at(imap, al_wrap((idx - 3)))
        if (al_num_eq(head(i1), 140) and
            al_equal(nth(1, i1), "e") and
            al_equal(nth(2, i1), f) and
            al_num_eq(head(i2), 31) and
            al_equal(nth(2, i2), 7) and
            al_num_eq(head(i3), 1) and
            al_equal(nth(1, i3), nth(1, i2)) and
            numberp(nth(2, i3)) and
            (not al_equal(nth(2, i3), nth(1, i2))) and
            (not al_equal(nth(2, i3), f))):
            return nth(2, i3)
        else:
            return -1

# Forward-simulate copy vids and implications together over `[idx, limit)` of the block range starting at `lo`
# (copies as in xav-vid-sim-loop; every write, by the fail-closed xav-gpr-write-superset, kills the implications it
# touches before a completed fixnum test adds one), returning `(values vids impl)`.
def xav_eqi_sim_loop(imap: XaiInstVec, lo: int, idx: int, limit: int, vids: XaiIntIntMap, nid: int, impl: list[Any]):
    if (idx >= limit):
        return (vids, impl)
    else:
        ins = al_at(imap, idx)
        op = head(ins)
        if al_num_eq(op, 1):
            d = nth(1, ins)
            s = nth(2, ins)
            return xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, map_put(vids, d, al_map_get_or(vids, s, s)), nid, (impl if (impl is None) else xav_impl_kill(impl, xav_bit(d), None)))
        else:
            wm = xav_gpr_write_superset(ins)
            if al_num_eq(wm, 0):
                return xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, vids, nid, impl)
            elif al_num_eq(wm, 65535):
                return xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, {}, 16, None)
            else:
                v2, nid2 = xav_vid_kill_mask(vids, wm, 0, nid)
                k = (impl if (impl is None) else xav_impl_kill(impl, wm, None))
                w = (
                    xav_impl_idiom_w(imap, lo, idx, nth(1, ins))
                    if (al_num_eq(op, 141) and numberp(nth(1, ins)))
                    else -1
                )
                return xav_eqi_sim_loop(imap, lo, al_wrap((idx + 1)), limit, v2, nid2, (k if (w < 0) else xav_impl_add(k, nth(1, ins), w, None)))

# Entry facts of the must pre-pass: the identity copy partition paired with no implications.
def xav_eqi_identity() -> list[Any]:
    return cons(xav_eq_identity(), None)

# Meet of pre-pass facts `(partition . implications)` at a CFG join.
def xav_eqi_meet(a: list[Any], b: list[Any]) -> list[Any]:
    if al_equal(a, b):
        return a
    else:
        return cons(xav_eq_meet(head(a), head(b)), xav_impl_meet(tail(a), tail(b), None))

# Exit facts of block `[s, e)` entered with pre-pass facts `st`.
def xav_eqi_transfer(imap: XaiInstVec, s: int, e: int, st: list[Any]) -> list[Any]:
    vids, impl = xav_eqi_sim_loop(imap, s, s, e, xav_eq_to_vids(head(st), 0, {}), 16, tail(st))
    return cons((xav_eq_identity() if al_num_eq(al_len(vids), 0) else xav_eq_canon(vids, 0, {}, None)), impl)

# Edge on which the flag tested by a block-ending `(28 f f) (5|6 cc tgt)` is nonzero ("e": the fall-through, "ne": a
# local target), as `(values blk mask)` with the bit of the witness that the implications reaching the test prove a
# fixnum there; `(values -1 0)` when the block has no such test or no implication covers `f`.
def xav_impl_guard_edge(imap: XaiInstVec, s: int, e: int, l2b: XaiStrIntMap, fall_blk: int, impl0):
    i0 = al_wrap((e - 1))
    if ((not pairp(impl0)) or (al_wrap((i0 - 1)) < s)):
        return (-1, 0)
    else:
        ins0 = al_at(imap, i0)
        ins1 = al_at(imap, al_wrap((i0 - 1)))
        if (not ((al_num_eq(head(ins0), 5) or al_num_eq(head(ins0), 6)) and
            al_num_eq(head(ins1), 28) and
            numberp(nth(1, ins1)) and
            al_equal(nth(1, ins1), nth(2, ins1)))):
            return (-1, 0)
        else:
            f = nth(1, ins1)
            cc = nth(1, ins0)
            tgt = nth(2, ins0)
            tk = xav_lbl_key(tgt)
            blk = ((
                fall_blk
                if (al_truthy(xav_trap_label_p(tgt)) or ((tk in l2b) and (not al_num_eq(l2b.get(tk), fall_blk))))
                else -1
            ) if al_equal(cc, "e") else ((l2b.get(tk) if ((tk in l2b) and (not al_num_eq(l2b.get(tk), fall_blk))) else -1) if al_equal(cc, "ne") else -1))
            if (blk < 0):
                return (-1, 0)
            else:
                _vids, impl = xav_eqi_sim_loop(imap, s, s, al_wrap((i0 - 1)), {}, 16, impl0)
                w = xav_impl_get(impl, f)
                if (w < 0):
                    return (-1, 0)
                else:
                    return (blk, xav_bit(w))

# Blocks entered through lea-rip-taken local labels (catch handlers and any other address-taken target): their
# entry facts stay identity because such edges carry no register copies or tests the pre-pass can see.
def xav_eq_addr_blks(imap: XaiInstVec, i: int, n: int, l2b: XaiStrIntMap, acc: XaiIntSet) -> XaiIntSet:
    if (i >= n):
        return acc
    else:
        ins = al_at(imap, i)
        return xav_eq_addr_blks(imap, al_wrap((i + 1)), n, l2b, (
            map_put(acc, l2b.get(xav_lbl_key(nth(2, ins))), True)
            if (al_num_eq(head(ins), 15) and (xav_lbl_key(nth(2, ins)) in l2b))
            else acc
        ))

# True when the function holds a fixnum tag test (`(13 r 7)` or `(31 r 7)`), the only shapes whose guard edges read
# the pre-pass facts; other functions skip the pre-pass.
def xav_eq_has_fx_test_p(imap: XaiInstVec, i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        ins = al_at(imap, i)
        if ((al_num_eq(head(ins), 13) or al_num_eq(head(ins), 31)) and al_equal(nth(2, ins), 7)):
            return True
        else:
            return xav_eq_has_fx_test_p(imap, al_wrap((i + 1)), n)

# Propagate block exit facts `out` to successors, meeting at joins and pinning address-taken blocks to identity.
def xav_eq_prop(succs: XaiIntList, out: list[Any], addr: XaiIntSet, in_m: dict[Any, Any], wl: XaiIntList):
    if (succs is None):
        return (in_m, wl)
    else:
        sb = head(succs)
        old = in_m.get(sb)
        new = (xav_eqi_identity() if (sb in addr) else (out if (old is None) else xav_eqi_meet(old, out)))
        if al_equal(new, old):
            return xav_eq_prop(tail(succs), out, addr, in_m, wl)
        else:
            return xav_eq_prop(tail(succs), out, addr, map_put(in_m, sb, new), cons(sb, wl))

# Worklist for the must pre-pass; on a step-budget overrun it returns an empty map (every block identity).
def xav_eq_wl(wl: XaiIntList, nb: int, bmap: XaiIntListMap, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, fn_name: str, has_jtbl_meta: bool, jtbl_map: XaiJtblMap, addr: XaiIntSet, in_m: dict[Any, Any], steps: int):
    if (wl is None):
        return in_m
    elif (steps <= 0):
        return {}
    else:
        b = head(wl)
        br = bmap.get(b)
        out = xav_eqi_transfer(imap, nth(0, br), nth(1, br), in_m.get(b))
        succs, _is_jtbl, err, _disp = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map)
        if (not (err is None)):
            return xav_eq_wl(tail(wl), nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map, addr, in_m, al_wrap((steps - 1)))
        else:
            in2, wl2 = xav_eq_prop(succs, out, addr, in_m, tail(wl))
            return xav_eq_wl(wl2, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map, addr, in2, al_wrap((steps - 1)))

# Seed the pre-pass with identity facts at every block in `bs` (the address-taken roots).
def xav_eq_seed_roots(bs: XaiIntList, in_m: dict[Any, Any]) -> dict[Any, Any]:
    if (bs is None):
        return in_m
    else:
        return xav_eq_seed_roots(tail(bs), map_put(in_m, head(bs), xav_eqi_identity()))

# Must pre-pass for one MIR function: block -> `(partition . implications)`, the GPRs proven bit-identical and the
# fixnum-test flags valid on every path into the block (meet = intersection). The entry and every address-taken block
# (catch handlers, entered by unwinding rather than by a CFG edge) are roots with identity facts, so a handler's
# successors meet the handler path too. Only fixnum-guard edges consume the result.
def xav_amir_copy_eq(n: int, nb: int, bmap: XaiIntListMap, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, fn_name: str, has_jtbl_meta: bool, jtbl_map: XaiJtblMap) -> dict[Any, Any]:
    if (not al_truthy(xav_eq_has_fx_test_p(imap, 0, n))):
        return {}
    else:
        addr = xav_eq_addr_blks(imap, 0, n, l2b, {})
        roots = map_keys(addr)
        return xav_eq_wl(cons(0, roots), nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map, addr, xav_eq_seed_roots(roots, map_put({}, 0, xav_eqi_identity())), al_wrap((1000 + al_wrap((64 * nb)))))

# rbp offset of the frame slot that a fixnum guard re-tests right after reloading it, `(2 tr 5 off) (13 tr 7) (5|6 ..)`
# ending block `[s, e)`: on the guard's ZF=1 edge that slot holds the same proven fixnum as `tr` (applied only to a
# slot holding a tagged value, so raw or uninitialized words stay raw). Nil otherwise.
def xav_fx_guard_slot(imap: XaiInstVec, s: int, e: int):
    i0 = al_wrap((e - 1))
    if (al_wrap((i0 - 2)) < s):
        return None
    else:
        ins1 = al_at(imap, al_wrap((i0 - 1)))
        ins2 = al_at(imap, al_wrap((i0 - 2)))
        if (al_num_eq(head(ins1), 13) and
            al_num_eq(nth(2, ins1), 7) and
            al_num_eq(head(ins2), 2) and
            al_num_eq(nth(1, ins2), nth(1, ins1)) and
            (not al_num_eq(nth(1, ins2), 5)) and
            al_num_eq(nth(2, ins2), 5) and
            numberp(nth(3, ins2)) and
            al_num_eq((nth(3, ins2) & 7), 0) and
            (nth(3, ins2) <= -16)):
            return nth(3, ins2)
        else:
            return None

# Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
# Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
# Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none); `eq0` seeds the copy
# simulation with the registers proven equal at block entry (xav-amir-copy-eq), so copies made in predecessors count.
def xav_fx_guard_edge(imap: XaiInstVec, s: int, e: int, l2b: XaiStrIntMap, fall_blk: int, eq0):
    i0 = al_wrap((e - 1))
    if (i0 < al_wrap((s + 1))):
        return (-1, 0)
    else:
        ins0 = al_at(imap, i0)
        op0 = head(ins0)
        fx_blk = (
            -1
            if (not (al_num_eq(op0, 5) or al_num_eq(op0, 6)))
            else (
                lambda cc, tgt:
                    ((
                        fall_blk
                        if (al_truthy(xav_trap_label_p(tgt)) or
                            al_truthy((
                                lambda tk:
                                    (al_bool((tk in l2b)) and al_bool((not al_num_eq(l2b.get(tk), fall_blk))))
                            )(xav_lbl_key(tgt))))
                        else -1
                    ) if al_equal(cc, "ne") else ((
                        lambda tk:
                            (l2b.get(tk) if ((tk in l2b) and (not al_num_eq(l2b.get(tk), fall_blk))) else -1)
                    )(xav_lbl_key(tgt)) if al_equal(cc, "e") else -1))
            )(nth(1, ins0), nth(2, ins0))
        )
        if (fx_blk < 0):
            return (-1, 0)
        else:
            ins1 = al_at(imap, al_wrap((i0 - 1)))
            if (al_num_eq(head(ins1), 13) and al_num_eq(nth(2, ins1), 7)):
                tr = nth(1, ins1)
                if ((al_wrap((i0 - 2)) >= s) and
                    al_truthy((
                        lambda ins2:
                            (al_bool(al_num_eq(head(ins2), 25)) and al_bool(al_num_eq(nth(1, ins2), tr)))
                    )(al_at(imap, al_wrap((i0 - 2)))))):
                    ins2 = al_at(imap, al_wrap((i0 - 2)))
                    r2 = nth(2, ins2)
                    vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 2)), xav_eq_to_vids(eq0, 0, {}), 16)
                    v1 = al_map_get_or(vids, tr, tr)
                    v2 = al_map_get_or(vids, r2, r2)
                    return (fx_blk, xav_vid_match_mask_loop(vids, v1, v2, 0, 0))
                else:
                    vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 1)), xav_eq_to_vids(eq0, 0, {}), 16)
                    v1 = al_map_get_or(vids, tr, tr)
                    return (fx_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))
            elif ((i0 >= al_wrap((s + 2))) and
                ((al_num_eq(head(ins1), 28) and al_num_eq(nth(1, ins1), nth(2, ins1))) or
                    (al_num_eq(head(ins1), 10) and al_num_eq(nth(2, ins1), 0))) and
                al_truthy((
                    lambda ins2:
                        (
                            al_bool(al_num_eq(head(ins2), 31)) and
                            (al_bool(al_num_eq(nth(1, ins2), nth(1, ins1))) and al_bool(al_num_eq(nth(2, ins2), 7)))
                        )
                )(al_at(imap, al_wrap((i0 - 2)))))):
                tmp = nth(1, al_at(imap, al_wrap((i0 - 2))))
                if ((al_wrap((i0 - 3)) >= s) and
                    al_truthy((
                        lambda ins3:
                            (al_bool(al_num_eq(head(ins3), 25)) and al_bool(al_num_eq(nth(1, ins3), tmp)))
                    )(al_at(imap, al_wrap((i0 - 3)))))):
                    ins3 = al_at(imap, al_wrap((i0 - 3)))
                    r2 = nth(2, ins3)
                    vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 3)), xav_eq_to_vids(eq0, 0, {}), 16)
                    v1 = al_map_get_or(vids, tmp, tmp)
                    v2 = al_map_get_or(vids, r2, r2)
                    return (fx_blk, xav_vid_match_mask_loop(vids, v1, v2, 0, 0))
                else:
                    vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 2)), xav_eq_to_vids(eq0, 0, {}), 16)
                    v1 = al_map_get_or(vids, tmp, tmp)
                    return (fx_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))
            else:
                return (-1, 0)

# Identify a 64-bit fixnum-constant equality branch ending block `[s, e)`: `(28 r r)` (`testq r, r`, proving `r == 0`)
# or `(10 r imm)` (`cmpq r, imm32` with `(imm & 7) == 0`, proving `r == sign_ext(imm32)`), followed by `(5|6 "e"|"ne" tgt)`.
# On the ZF=1 successor edge (`z-blk`), `r` and every register proven equal to `r` (via `eq0` and intra-block copies)
# hold a valid tagged fixnum, returning `(values z-blk mask)` (still subject to `xav-fx-vk-mask` R2-03 filtering).
def xav_zero_guard_edge(imap: XaiInstVec, s: int, e: int, l2b: XaiStrIntMap, fall_blk: int, eq0):
    i0 = al_wrap((e - 1))
    if (i0 < al_wrap((s + 1))):
        return (-1, 0)
    else:
        ins0 = al_at(imap, i0)
        op0 = head(ins0)
        ins1 = al_at(imap, al_wrap((i0 - 1)))
        op1 = head(ins1)
        r = (nth(1, ins1) if (al_num_eq(op1, 28) and numberp(nth(1, ins1)) and al_equal(nth(1, ins1), nth(2, ins1))) else (nth(1, ins1) if (al_num_eq(op1, 10) and
            numberp(nth(1, ins1)) and
            numberp(nth(2, ins1)) and
            (not f64p(nth(2, ins1))) and
            al_truthy(xav_i32_ok_p(nth(2, ins1))) and
            al_num_eq((nth(2, ins1) & 7), 0)) else -1))
        if ((r < 0) or (r >= 16) or (not (al_num_eq(op0, 5) or al_num_eq(op0, 6)))):
            return (-1, 0)
        else:
            cc = nth(1, ins0)
            tgt = nth(2, ins0)
            tk = xav_lbl_key(tgt)
            z_blk = ((
                fall_blk
                if (al_truthy(xav_trap_label_p(tgt)) or ((tk in l2b) and (not al_num_eq(l2b.get(tk), fall_blk))))
                else -1
            ) if al_equal(cc, "ne") else ((l2b.get(tk) if ((tk in l2b) and (not al_num_eq(l2b.get(tk), fall_blk))) else -1) if al_equal(cc, "e") else -1))
            if (z_blk < 0):
                return (-1, 0)
            else:
                vids = xav_vid_sim_loop(imap, s, al_wrap((i0 - 1)), xav_eq_to_vids(eq0, 0, {}), 16)
                v1 = al_map_get_or(vids, r, r)
                return (z_blk, xav_vid_match_mask_loop(vids, v1, v1, 0, 0))

# Format a single raw IR instruction as S-expression text (tail-recursive, zero-overhead)
# Escape quotes, backslashes, and newlines when serializing IR string operands.
def xav_esc_str_loop(s: str, i: int, n: int, acc: XaiStrList) -> str:
    if (i >= n):
        return bytes_concat(cons("\"", reverse(cons("\"", acc))))
    else:
        cc = al_at(s, i)
        if al_num_eq(cc, 34):
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\\"", acc))
        elif al_num_eq(cc, 92):
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\\\", acc))
        elif al_num_eq(cc, 10):
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons("\\n", acc))
        else:
            return xav_esc_str_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))

# Format a single IR operand atom as S-expression text.
def xav_fmt_atom(x) -> str:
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
def xav_fmt_inst_args(xs: list[Any], acc: XaiStrList) -> str:
    if (xs is None):
        return bytes_concat(cons("(", reverse(cons(")\n", acc))))
    else:
        acc1 = (acc if (acc is None) else cons(" ", acc))
        return xav_fmt_inst_args(tail(xs), cons(xav_fmt_atom(head(xs)), acc1))

# Serialize a list of raw IR instructions into S-expression text for encoder testing.
def xav_fmt_ir_loop(insts: list[Any], acc: XaiStrList) -> str:
    if (insts is None):
        return bytes_concat(reverse(acc))
    else:
        return xav_fmt_ir_loop(tail(insts), cons(xav_fmt_inst_args(head(insts), None), acc))

# Exhaustive generator helpers (all 177 active opcodes in 0..179, tricky REX/ModRM/SIB/VEX edge cases!)
# Emit mov-rm, mov-mr, and lea-rm test cases across displacements for one base register.
def xav_gen_mov_rm_mr_disps(base: int, disps: XaiIntList, acc: list[Any]) -> list[Any]:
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
def xav_gen_mov_mem_bases(bases: XaiIntList, disps: XaiIntList, acc: list[Any]) -> list[Any]:
    if (bases is None):
        return acc
    else:
        return xav_gen_mov_mem_bases(tail(bases), disps, xav_gen_mov_rm_mr_disps(head(bases), disps, acc))

# Generate mov-ri encoding tests across registers and 8/32/64-bit signed/unsigned immediate classes.
def xav_gen_mov_ri_imms(regs: XaiIntList, imms: list[Any], acc: list[Any]) -> list[Any]:
    if (regs is None):
        return acc
    else:
        return xav_gen_mov_ri_imms(tail(regs), imms, xav_gen_mov_ri_for_reg(head(regs), imms, acc))

# Emit mov-ri test instructions for one destination register over all immediate values.
def xav_gen_mov_ri_for_reg(r: int, imms: list[Any], acc: list[Any]) -> list[Any]:
    if (imms is None):
        return acc
    else:
        return xav_gen_mov_ri_for_reg(r, tail(imms), cons([4, r, head(imms)], acc))

# Emit conditional jump instructions (short or near) across all 14 x86-64 condition codes.
def xav_gen_jcc_all(op: int, ccs: XaiStrList, lbl: str, acc: list[Any]) -> list[Any]:
    if (ccs is None):
        return acc
    else:
        return xav_gen_jcc_all(op, tail(ccs), lbl, cons([op, head(ccs), lbl], acc))

# Emit low- and high-register cmovcc instructions across all 14 condition codes.
def xav_gen_cmov_all(ccs: XaiStrList, acc: list[Any]) -> list[Any]:
    if (ccs is None):
        return acc
    else:
        cc = head(ccs)
        __th_1 = acc
        __th_2 = cons([76, cc, 0, 3], __th_1)
        __th_3 = cons([76, cc, 15, 8], __th_2)
        return xav_gen_cmov_all(tail(ccs), __th_3)

# Emit 1/4/8-byte SIB indexed load and store tests for one base register across valid index registers.
def xav_gen_sib_for_base(base: int, idxs: XaiIntList, acc: list[Any]) -> list[Any]:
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
def xav_gen_sib_all(bases: XaiIntList, idxs: XaiIntList, acc: list[Any]) -> list[Any]:
    if (bases is None):
        return acc
    else:
        return xav_gen_sib_all(tail(bases), idxs, xav_gen_sib_for_base(head(bases), idxs, acc))

# Generate register-immediate ALU/shift encoder tests across opcodes, registers, and immediates.
def xav_gen_aluri_ops(ops: XaiIntList, regs: XaiIntList, imms: XaiIntList, acc: list[Any]) -> list[Any]:
    if (ops is None):
        return acc
    else:
        return xav_gen_aluri_ops(tail(ops), regs, imms, xav_gen_aluri_regs(head(ops), regs, imms, acc))

# Emit register-immediate tests for one ALU opcode across a list of target registers.
def xav_gen_aluri_regs(op: int, regs: XaiIntList, imms: XaiIntList, acc: list[Any]) -> list[Any]:
    if (regs is None):
        return acc
    else:
        return xav_gen_aluri_regs(op, tail(regs), imms, xav_gen_aluri_imms(op, head(regs), imms, acc))

# Emit register-immediate tests for one opcode/register pair over all immediate classes.
def xav_gen_aluri_imms(op: int, r: int, imms: XaiIntList, acc: list[Any]) -> list[Any]:
    if (imms is None):
        return acc
    else:
        return xav_gen_aluri_imms(op, r, tail(imms), cons([op, r, head(imms)], acc))

# Generate register-register encoder tests across a list of opcodes and register pairs.
def xav_gen_rr_ops(ops: XaiIntList, pairs: XaiIntPairList, acc: list[Any]) -> list[Any]:
    if (ops is None):
        return acc
    else:
        return xav_gen_rr_ops(tail(ops), pairs, xav_gen_rr_pairs(head(ops), pairs, acc))

# Emit one register-register opcode across low/high REX-boundary register pairs.
def xav_gen_rr_pairs(op: int, pairs: XaiIntPairList, acc: list[Any]) -> list[Any]:
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        return xav_gen_rr_pairs(op, tail(pairs), cons([op, head(p), tail(p)], acc))

# Generate SSE2/AVX2/32-bit memory-operand encoder tests across registers, bases, and displacements.
def xav_gen_sse_mem(op: int, xregs: XaiIntList, bases: XaiIntList, disps: XaiIntList, acc: list[Any]) -> list[Any]:
    if (xregs is None):
        return acc
    else:
        return xav_gen_sse_mem(op, tail(xregs), bases, disps, xav_gen_sse_mem_bases(op, head(xregs), bases, disps, acc))

# Sweep one SSE/AVX memory opcode for a fixed vector/GPR register across tricky base registers.
def xav_gen_sse_mem_bases(op: int, xr: int, bases: XaiIntList, disps: XaiIntList, acc: list[Any]) -> list[Any]:
    if (bases is None):
        return acc
    else:
        return xav_gen_sse_mem_bases(op, xr, tail(bases), disps, xav_gen_sse_mem_disps(op, xr, head(bases), disps, acc))

# Emit load or store memory-operand test instructions across displacements for one reg/base pair.
def xav_gen_sse_mem_disps(op: int, xr: int, base: int, disps: XaiIntList, acc: list[Any]) -> list[Any]:
    if (disps is None):
        return acc
    else:
        d = head(disps)
        ins = (
            [op, base, d, xr]
            if (al_num_eq(op, 96) or
                al_num_eq(op, 98) or
                al_num_eq(op, 107) or
                al_num_eq(op, 136) or
                al_num_eq(op, 115) or
                al_num_eq(op, 122) or
                al_num_eq(op, 128) or
                al_num_eq(op, 151))
            else [op, xr, base, d]
        )
        return xav_gen_sse_mem_disps(op, xr, base, tail(disps), cons(ins, acc))

# Emit k 1-byte push-rax instructions to step alignment offset before testing align16 padding.
def xav_push_rax_n(k: int, acc: list[Any]) -> list[Any]:
    if (k <= 0):
        return acc
    else:
        return xav_push_rax_n(al_wrap((k - 1)), cons([18, 0], acc))

# Loop over alignment shifts 1..15 to cover every multi-byte NOP length emitted by align16.
def xav_gen_align16_shifts_loop(k: int, acc: list[Any]) -> list[Any]:
    if (k > 15):
        return acc
    else:
        __th_1 = acc
        __th_2 = xav_push_rax_n(k, __th_1)
        __th_3 = cons([51], __th_2)
        return xav_gen_align16_shifts_loop(al_wrap((k + 1)), __th_3)

# Exercise all 15 16-byte alignment residues (testing all 7 NOP lengths 1..7 in xa-push-nops-raw!)
def xav_gen_align16_shifts(acc: list[Any]) -> list[Any]:
    return xav_gen_align16_shifts_loop(1, cons([51], acc))

# Cross product helpers for the R5 opcodes 140..150 and indexed-with-displacement forms:
# (xav-gen-cross op (list vals1 vals2 ...) acc) conses (op v1 v2 ...) for every combination.
# Extend every accumulated operand prefix tuple with each candidate value for Cartesian test generation.
def xav_cross_ext(prefixes: list[list[Any]], vals: list[Any], acc: list[list[Any]]) -> list[list[Any]]:
    if (prefixes is None):
        return acc
    else:
        return xav_cross_ext(tail(prefixes), vals, xav_cross_ext_vals(head(prefixes), vals, acc))

# Append each value in a domain list onto a single operand prefix tuple.
def xav_cross_ext_vals(p: list[Any], vals: list[Any], acc: list[list[Any]]) -> list[list[Any]]:
    if (vals is None):
        return acc
    else:
        return xav_cross_ext_vals(p, tail(vals), cons(cons(head(vals), p), acc))

# Build the full Cartesian product of operand value lists for exhaustive encoder matrix tests.
def xav_cross_loop(prefixes: list[list[Any]], lists: list[Any]) -> list[list[Any]]:
    if (lists is None):
        return prefixes
    else:
        return xav_cross_loop(xav_cross_ext(prefixes, head(lists), None), tail(lists))

# Prepend an opcode onto each generated operand tuple and push onto the IR accumulator.
def xav_cross_emit(op: int, tuples: list[list[Any]], acc: list[Any]) -> list[Any]:
    if (tuples is None):
        return acc
    else:
        return xav_cross_emit(op, tail(tuples), cons(cons(op, reverse(head(tuples))), acc))

# Emit instructions for the Cartesian product of operand lists under one opcode.
def xav_gen_cross(op: int, lists: list[Any], acc: list[Any]) -> list[Any]:
    return xav_cross_emit(op, xav_cross_loop([None], lists), acc)

# Sweep extended encodings over their register, displacement, and immediate boundaries.
def xav_gen_r5_ops(ccs: XaiStrList, a0: list[Any]) -> list[Any]:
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
    __th_16 = xav_gen_cross(120, [dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], ids], __th_15)
    __th_17 = xav_gen_sse_mem(151, [0, 7, 8, 12, 15], [0, 4, 5, 12, 13], [0, 16, -16, 256], __th_16)
    __th_18 = xav_gen_rr_ops([152, 153, 154, 156, 158, 159, 160, 179], [cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)], __th_17)
    __th_19 = xav_gen_cross(155, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 14, 27, 177, 255]], __th_18)
    __th_20 = xav_gen_cross(157, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 4, 8, 12, 16, 255]], __th_19)
    __th_21 = xav_gen_cross(161, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 7, 8, 15]], __th_20)
    __th_22 = xav_gen_cross(162, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 7, 8, 15]], __th_21)
    __th_23 = xav_gen_cross(163, [regs16, regs16], __th_22)
    __th_24 = xav_gen_rr_ops([164, 165, 166, 167, 168, 169, 170, 173], [cons(0, 1), cons(0, 7), cons(7, 8), cons(8, 12), cons(12, 15), cons(15, 0)], __th_23)
    __th_25 = xav_gen_sse_mem(171, [0, 7, 8, 12, 15], [0, 4, 5, 12, 13], [0, 16, -16, 256], __th_24)
    __th_26 = xav_gen_cross(172, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], __th_25)
    __th_27 = xav_gen_cross(174, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], __th_26)
    __th_28 = xav_gen_cross(175, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], __th_27)
    __th_29 = xav_gen_cross(176, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], __th_28)
    __th_30 = xav_gen_cross(177, [regs16], __th_29)
    return xav_gen_cross(178, [regs16], __th_30)

# Build exhaustive executable IR covering all 172 executable opcodes in 0..179 (excluding data pseudos 46..50 and
# reserved 146, 147, 149) plus indexed-with-displacement forms (40..45, 120, 148).
def xav_build_enc_code_ir() -> list[Any]:
    ccs = ["e", "ne", "l", "le", "g", "ge", "b", "be", "a", "ae", "o", "no", "s", "ns"]
    tricky_bases = [0, 3, 4, 5, 8, 12, 13, 15]
    tricky_idxs = [0, 1, 5, 12, 13, 15]
    disps = [0, 1, -1, 127, -128, 128, -129, 65536, -65536]
    movri_imms = [
        0,
        1,
        -1,
        127,
        -128,
        128,
        2147483647,
        -2147483648,
        4294967295,
        -4294967296,
        1152921504606846975,
        -1152921504606846976,
        -9223372036854775808
    ]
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

# Build IR for xa-check-enc-sizes covering all 177 active opcodes in 0..179 (adds data pseudos 46..50).
def xav_build_enc_all114_ir() -> list[Any]:
    tail_2: list[Any] = [[50], [46, 123456789], [47, "_start"], [48, "hello_alien"], [49, 13], [50], [51]]
    return xav_append_fast(xav_build_enc_code_ir(), tail_2)

# Skip one horizontal whitespace run without constructing a list of individual bytes.
# local
def xav_skip_hws(s: str, i: int, n: int) -> int:
    if ((i < n) and
        al_truthy((lambda b: (al_bool(al_num_eq(b, 32)) or al_bool(al_num_eq(b, 9))))(al_at(s, i)))):
        return xav_skip_hws(s, al_wrap((i + 1)), n)
    else:
        return i

# Preserve existing single spaces and slice only at tabs or runs that actually need normalizing.
# local
def xav_collapse_ws_loop(s: str, i: int, n: int, start: int, acc: XaiStrList) -> str:
    if (i >= n):
        if (acc is None):
            return s
        else:
            return bytes_concat(reverse(cons(al_sub(s, start, n), acc)))
    else:
        b = al_at(s, i)
        if (al_num_eq(b, 32) or al_num_eq(b, 9)):
            end = xav_skip_hws(s, al_wrap((i + 1)), n)
            if (al_num_eq(b, 32) and al_num_eq(end, al_wrap((i + 1)))):
                return xav_collapse_ws_loop(s, end, n, start, acc)
            else:
                return xav_collapse_ws_loop(s, end, n, end, cons(" ", cons(al_sub(s, start, i), acc)))
        else:
            return xav_collapse_ws_loop(s, al_wrap((i + 1)), n, start, acc)

# Trim and normalize horizontal whitespace without changing instruction boundaries or operands.
def xav_collapse_ws(s: str) -> str:
    t1 = xav_trim(s)
    return xav_collapse_ws_loop(t1, 0, al_len(t1), 0, None)

# Truncate a disassembly line at the first occurrence of a delimiter byte (e.g. '#' or '<').
def xav_strip_from_char(s: str, ch_byte: int) -> str:
    p = bytes_find_byte(s, 0, ch_byte)
    if (p < 0):
        return s
    else:
        return al_sub(s, 0, p)

# Extract the resolved hex target address from an objdump '# <hex>' RIP-relative comment.
def xav_extract_comment_addr(raw: str):
    h = bytes_find_byte(raw, 0, 35)
    if (h < 0):
        return None
    else:
        after = xav_trim(al_sub(raw, al_wrap((h + 1)), al_len(raw)))
        sp = bytes_find_byte(after, 0, 32)
        tok = (after if (sp < 0) else al_sub(after, 0, sp))
        return xav_parse_hex(tok)

# Strip objdump comments, symbol tags, extra whitespace, and redundant bare 'rex ' prefixes.
def xav_pre_clean_disasm(raw: str) -> str:
    s0 = xav_strip_from_char(raw, 35)
    s1 = xav_strip_from_char(s0, 60)
    s2 = xav_collapse_ws(s1)
    if al_truthy(xav_str_starts_with_p(s2, "rex ")):
        return al_sub(s2, 4, al_len(s2))
    else:
        return s2

# Replace [rip+...] / [rip-...] with exact resolved target index TGT#<idx> or offset OFF#<off>!
def xav_norm_rip_expr(s: str, rip_tgt, a2i: XaiIntIntMap, base_addr):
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
            rep = (
                ("[rip->TGT#" + str(a2i.get(rip_tgt)) + "]")
                if (rip_tgt in a2i)
                else ("[rip->OFF#" + str((rip_tgt - base_addr)) + "]")
            )
            return (True, (al_sub(s, 0, p) + rep + al_sub(s, al_wrap((rb + 1)), al_len(s))), None)

# Canonicalize 32-bit GPR names to 64-bit names when comparing zero-extending mov-u32 encodings.
def xav_reg32_to_64(r: str) -> str:
    if al_equal(r, "eax"):
        return "rax"
    elif al_equal(r, "ecx"):
        return "rcx"
    elif al_equal(r, "edx"):
        return "rdx"
    elif al_equal(r, "ebx"):
        return "rbx"
    elif al_equal(r, "esp"):
        return "rsp"
    elif al_equal(r, "ebp"):
        return "rbp"
    elif al_equal(r, "esi"):
        return "rsi"
    elif al_equal(r, "edi"):
        return "rdi"
    elif al_equal(r, "r8d"):
        return "r8"
    elif al_equal(r, "r9d"):
        return "r9"
    elif al_equal(r, "r10d"):
        return "r10"
    elif al_equal(r, "r11d"):
        return "r11"
    elif al_equal(r, "r12d"):
        return "r12"
    elif al_equal(r, "r13d"):
        return "r13"
    elif al_equal(r, "r14d"):
        return "r14"
    elif al_equal(r, "r15d"):
        return "r15"
    else:
        return r

# Canonicalize 8-bit GPR names to 64-bit names when comparing short test-imm7 encodings.
def xav_reg8_to_64(r: str) -> str:
    if al_equal(r, "al"):
        return "rax"
    elif al_equal(r, "cl"):
        return "rcx"
    elif al_equal(r, "dl"):
        return "rdx"
    elif al_equal(r, "bl"):
        return "rbx"
    elif al_equal(r, "spl"):
        return "rsp"
    elif al_equal(r, "bpl"):
        return "rbp"
    elif al_equal(r, "sil"):
        return "rsi"
    elif al_equal(r, "dil"):
        return "rdi"
    elif al_equal(r, "r8b"):
        return "r8"
    elif al_equal(r, "r9b"):
        return "r9"
    elif al_equal(r, "r10b"):
        return "r10"
    elif al_equal(r, "r11b"):
        return "r11"
    elif al_equal(r, "r12b"):
        return "r12"
    elif al_equal(r, "r13b"):
        return "r13"
    elif al_equal(r, "r14b"):
        return "r14"
    elif al_equal(r, "r15b"):
        return "r15"
    else:
        return r

# Return true if a disassembled mnemonic is an x86-64 direct jump, call, or conditional branch.
def xav_is_branch_mnem_p(m: str) -> bool:
    return (
        al_equal(m, "jmp") or
        (
            al_equal(m, "call") or
            (
                al_equal(m, "je") or
                (
                    al_equal(m, "jne") or
                    (
                        al_equal(m, "jl") or
                        (
                            al_equal(m, "jle") or
                            (
                                al_equal(m, "jg") or
                                (
                                    al_equal(m, "jge") or
                                    (
                                        al_equal(m, "jb") or
                                        (
                                            al_equal(m, "jbe") or
                                            (
                                                al_equal(m, "ja") or
                                                (
                                                    al_equal(m, "jae") or
                                                    (al_equal(m, "jo") or (al_equal(m, "jno") or (al_equal(m, "js") or al_equal(m, "jns"))))
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Tight NOP filter: match ONLY genuine NOP encodings (never arbitrary "data16 ..." instructions!)
def xav_is_nop_line_p(s: str) -> bool:
    return (
        True
        if al_equal(s, "nop")
        else al_or(
            xav_str_starts_with_p(s, "nop "),
            lambda: al_or(
                xav_str_starts_with_p(s, "cs nop"),
                lambda: al_or(
                    xav_str_starts_with_p(s, "data16 cs nop"),
                    lambda: al_or(
                        xav_str_starts_with_p(s, "data16 nop"),
                        lambda: (al_equal(s, "data16 xchg ax,ax") or al_equal(s, "xchg ax,ax"))
                    )
                )
            )
        )
    )

# Canonicalize one objdump Intel-syntax instruction, resolving exact branch and RIP targets to indices.
def xav_norm_disasm_insn(raw: str, a2i: XaiIntIntMap, base_addr):
    rip_tgt = xav_extract_comment_addr(raw)
    s3 = xav_pre_clean_disasm(raw)
    s4 = (
        ("mov " + al_sub(s3, 7, al_len(s3)))
        if al_truthy(xav_str_starts_with_p(s3, "movabs "))
        else s3
    )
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
            if (al_truthy(xav_is_branch_mnem_p(mnem)) and
                al_truthy(xav_all_hex_p((al_sub(ops, 2, al_len(ops)) if al_truthy(xav_str_starts_with_p(ops, "0x")) else ops)))):
                btgt = xav_parse_hex(ops)
                if ((not (btgt is None)) and (btgt in a2i)):
                    return (True, (mnem + " TGT#" + str(a2i.get(btgt))), None)
                else:
                    return (None, s5, ("branch/call target address " + ops + " does not land on an instruction boundary"))
            elif ((al_equal(mnem, "shl") or
                    al_equal(mnem, "shr") or
                    al_equal(mnem, "sar") or
                    al_equal(mnem, "ror")) and
                al_truthy(xav_str_ends_with_p(ops, ",1"))):
                return (True, (mnem + " " + al_sub(ops, 0, al_wrap((al_len(ops) - 2))) + ",0x1"), None)
            elif (al_equal(mnem, "mov") and (cm > 0)):
                lhs = al_sub(ops, 0, cm)
                rhs = al_sub(ops, al_wrap((cm + 1)), al_len(ops))
                if (al_truthy(xav_str_starts_with_p(rhs, "0x")) and (al_len(rhs) <= 10)):
                    return (True, ("mov " + xav_reg32_to_64(lhs) + "," + rhs), None)
                else:
                    return (True, s5, None)
            elif (al_equal(mnem, "test") and (cm > 0)):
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
def xav_parse_objdump_p1(lines: XaiStrList, cur_idx: int, base_addr, a2i: XaiIntIntMap, acc: list[tuple[int, str]]):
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
            if (al_num_eq(plen, 0) or (not al_num_eq(al_at(pfx, al_wrap((plen - 1))), 58))):
                return xav_parse_objdump_p1(tail(lines), cur_idx, base_addr, a2i, acc)
            else:
                addr = xav_parse_hex(al_sub(pfx, 0, al_wrap((plen - 1))))
                body = xav_trim(al_sub(ln, al_wrap((tab + 1)), al_len(ln)))
                if ((addr is None) or al_num_eq(al_len(body), 0)):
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
def xav_parse_objdump_p2(raw_list: list[tuple[int, str]], a2i: XaiIntIntMap, base_addr, acc: XaiStrList):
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
def xav_parse_objdump(lines: XaiStrList):
    ok1, raw_list, a2i, base_addr, err1 = xav_parse_objdump_p1(lines, 0, None, {}, None)
    if (ok1 is None):
        return (None, None, err1)
    else:
        return xav_parse_objdump_p2(raw_list, a2i, base_addr, None)

# Compare normalized direct-ELF64 and GNU-as disassembly streams 1-to-1 and report the first divergence.
def xav_cmp_disasm_loop(xs: XaiStrList, ys: XaiStrList, idx: int):
    if ((xs is None) and (ys is None)):
        return (True, idx, None)
    elif ((xs is None) or (ys is None)):
        return (None, idx, ("instruction count mismatch at #" + str(idx) + " (ELF=" + ("<EOF>" if (xs is None) else head(xs)) + ", GAS=" + ("<EOF>" if (ys is None) else head(ys)) + ")"))
    elif (not al_equal(head(xs), head(ys))):
        return (None, idx, ("disassembly mismatch at #" + str(idx) + ": ELF='" + head(xs) + "' vs GAS='" + head(ys) + "'"))
    else:
        return xav_cmp_disasm_loop(tail(xs), tail(ys), al_wrap((idx + 1)))

# Disassemble an ELF64 binary (handles sectionless Alien ELF64 via PT_LOAD[0] p_filesz!)
# !caps: (!fs-ro !exec)
def xav_disasm_elf(objdump: str, elf_path: str):
    return xav_bind_ok(xav_fail3, (ok1(out1)(
        xav_run_cmd([objdump, "-d", "-M", "intel", "--no-show-raw-insn", elf_path], "objdump ELF"),
        out1
    ))((pok1(ins1, err1))(xav_parse_objdump(xav_split_lines(out1)))), (
        (True, ins1, None)
        if (not (ins1 is None))
        else (
            lambda raw:
                (
                    lambda rlen:
                        (
                            (None, None, "ELF binary smaller than 176 bytes")
                            if (rlen < 176)
                            else (
                                lambda code_end:
                                    (
                                        (None, None, ("invalid ELF PT_LOAD[0] filesz=" + str(code_end)))
                                        if ((code_end < 176) or (code_end > rlen))
                                        else xav_bind_ok(xav_fail3, (ok2(out2)(
                                            xav_run_cmd([
                                                objdump,
                                                "-D",
                                                "-b",
                                                "binary",
                                                "-m",
                                                "i386:x86-64",
                                                "-M",
                                                "intel",
                                                "--no-show-raw-insn",
                                                "--start-address=176",
                                                ("--stop-address=" + str(code_end)),
                                                elf_path
                                            ], "objdump binary ELF"),
                                            out2
                                        ))(), xav_parse_objdump(xav_split_lines(out2)))
                                    )
                            )(bytes_u64_at(raw, 96))
                        )
                )(al_len(raw))
        )(read_file(elf_path))
    ))

# Full Part B encoder cross-checker
# Returns (values ok-p summary-msg)
# Fallback encoder gate returning (values ok msg skip-line) without stdout I/O so workers never interleave output.
# !caps: (!fs !exec)
def xav_run_check_sizes_only_quiet(comp: str, td: str):
    p_all = xav_path_join(td, "enc_all114.ir")
    skip_msg = "[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found"
    write_file(p_all, xav_fmt_ir_loop(xav_build_enc_all114_ir(), None))
    ok_sz, out_sz = xav_run_cmd([comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", p_all], "xa-check-enc-sizes")
    if (ok_sz is None):
        return (None, out_sz, skip_msg)
    else:
        s_sz = xav_trim(out_sz)
        if (not al_truthy(xav_str_contains_p(s_sz, "OK:"))):
            return (None, ("xa-check-enc-sizes did not report OK:<N>: " + s_sz), skip_msg)
        else:
            return (True, ("sizes=" + s_sz + " elf_vs_gas=SKIPPED(objdump not found)"), skip_msg)

# Part B encoder cross-checker returning (values ok msg skip-line) for race-free worker execution.
# !caps: (!fs !exec)
def xav_run_check_encoder_quiet(comp: str, td: str):
    objdump = xav_resolve_tool("objdump")
    gas = xav_resolve_tool("as")
    if (objdump is None):
        return xav_run_check_sizes_only_quiet(comp, td)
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
        ok_sz, out_sz = xav_run_cmd([comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", p_all], "xa-check-enc-sizes")
        if (ok_sz is None):
            return (None, out_sz, None)
        else:
            s_sz = xav_trim(out_sz)
            if (not al_truthy(xav_str_contains_p(s_sz, "OK:"))):
                return (None, ("xa-check-enc-sizes did not report OK:<N>: " + s_sz), None)
            else:
                ok_elf, out_elf = xav_run_cmd([comp, "--call", "xa-assemble-raw-ir-elf", "--aln-file-arg", p_code, "--out-elf", p_elf], "xa-assemble-raw-ir-elf")
                if (ok_elf is None):
                    return (None, out_elf, None)
                else:
                    ok_de, elf_ins, err_de = xav_disasm_elf(objdump, p_elf)
                    if (ok_de is None):
                        return (None, err_de, None)
                    else:
                        n_elf = xav_list_len(elf_ins)
                        if al_num_eq(n_elf, 0):
                            return (None, "ELF disassembly produced 0 instructions", None)
                        elif (gas is None):
                            return (True, ("sizes=" + s_sz + " elf_insns=" + str(n_elf) + " elf_vs_gas=SKIPPED(as not found)"), "[SKIP] encoder ELF64-vs-GAS cross-check: as not found")
                        else:
                            ok_g, out_g = xav_run_cmd([comp, "--call", "xa-emit-raw-ir-gas-to", "--aln-file-arg", p_code, "--arg", p_gas], "xa-emit-raw-ir-gas-to")
                            if (ok_g is None):
                                return (None, out_g, None)
                            else:
                                ok_as, out_as = xav_run_cmd([gas, "--64", p_gas, "-o", p_obj], "gnu-as")
                                if (ok_as is None):
                                    return (None, out_as, None)
                                else:
                                    ok_dg, out_dg = xav_run_cmd([objdump, "-d", "-M", "intel", "--no-show-raw-insn", p_obj], "objdump GAS .o")
                                    if (ok_dg is None):
                                        return (None, out_dg, None)
                                    else:
                                        pok_g, gas_ins, err_g = xav_parse_objdump(xav_split_lines(out_dg))
                                        if (pok_g is None):
                                            return (None, err_g, None)
                                        else:
                                            ok_cmp, cnt, cerr = xav_cmp_disasm_loop(elf_ins, gas_ins, 0)
                                            if (ok_cmp is None):
                                                return (None, cerr, None)
                                            else:
                                                return (True, ("sizes=" + s_sz + " elf_vs_gas=" + str(cnt) + "/" + str(cnt) + " exact_match=100%"), None)

# Part B driver: verify opcode size predictions, direct ELF64 disassembly, and 1-to-1 ELF64 vs GNU-as parity.
# !caps: (!io !fs !exec)
def xav_run_check_encoder(comp: str, td: str):
    ok, msg, skip_msg = xav_run_check_encoder_quiet(comp, td)
    if (not (skip_msg is None)):
        print(skip_msg)
    return (ok, msg)

# Print a list of buffered diagnostic lines in canonical order.
# !caps: !io
def xav_print_lines(lines: XaiStrList):
    if (lines is None):
        return None
    else:
        print(head(lines))
        return xav_print_lines(tail(lines))

# Write the N-22 AIR multi-value `(return-val (values ...))` regression source file into `td` and return its path.
# !caps: !fs
def xav_write_n22_reg(td: str) -> str:
    lp = (td + "/reg_n22.aln")
    _w = write_file(
        lp,
        ("(def throw2 () (return-val (values 10 20)))\n" + "(def throw3 () (return-val (values 10 20 30)))\n" + "(def throw8 () (return-val (values 1 2 3 4 5 6 7 8)))\n" + "(def throw-loop ((i i64) (n i64))\n" + "  (if (>= i n)\n" + "    (return-val (values i (+ i 1) (+ i 2)))\n" + "    (if (= i 3)\n" + "      (return-val (values 100 200))\n" + "      (throw-loop (+ i 1) n))))\n" + "(def throw-arena ((x i64))\n" + "  (with-arena\n" + "    (let ((xs (list x (+ x 1))))\n" + "      (return-val (values (car xs) (car (cdr xs)))))))\n" + "(def main ()\n" + "  (list\n" + "    (mv-let (a b) (catch-return (throw2)) (list a b))\n" + "    (mv-let (a b c) (catch-return (throw3)) (list a b c))\n" + "    (mv-let (a b c d e f g h) (catch-return (throw8)) (list a b c d e f g h))\n" + "    (mv-let (a b) (catch-return (throw-loop 0 5)) (list a b))\n" + "    (mv-let (a b c) (catch-return (throw-loop 4 6)) (list a b c))\n" + "    (mv-let (a b) (catch-return (throw-arena 41)) (list a b))))\n")
    )
    return lp

# Write the Opus-3 R3 AIR MIR false-positive regression source into `td` and return its path: two case jump tables in
# one loop whose edge-copy trampolines see different register state (one table also has an `xjtd_` default and the
# outer join has no direct arm), and fixnum lengths scaled by non-multiple-of-8 immediates live across allocations.
# Each was reported as an R1 violation before per-table .data jump-table targets, referenced-only `xjta_b_` aliases,
# and immediate-multiplier imul kinds.
# !caps: !fs
def xav_write_r3_reg(td: str) -> str:
    lp = (td + "/reg_r3.aln")
    _w = write_file(
        lp,
        ("(def lp0 (i acc a b)\n" + "  (if (<= i 0) acc\n" + "    (lp0 (- i 1) (case acc ((2 7) i) (1 (len (list 0 (case b (2 b) (10 a) (5 a) (11 b) (8 a) (6 a) (else b)))))\n" + "                   (10 i) (else 0)) a b)))\n" + "(def g (y) (cons y y))\n" + "(def scaled (x y) (let ((n (* (len x) 3))) (list n (g y))))\n" + "(def scaled-neg (x y) (let ((n (* (len x) -7))) (vec n (g y) (g n))))\n" + "(def main () (list (lp0 5 1 2 3) (lp0 7 1 6 8) (scaled \"abc\" 2) (scaled-neg (list 1 2) 3)))\n")
    )
    return lp

# Write the tail-call regression source into `td` and return its path: adjacent mutually recursive typed functions,
# an AIR tail call that the x64 backend folds into a conditional tail jcc to another function's entry, and MV values
# returned through rt_b_funcall inside with-arena (re-tagged only by the gs:[224]/gs:[216] cmovle clamp).
# !caps: !fs
def xav_write_tailfall_reg(td: str) -> str:
    lp = (td + "/reg_tailfall.aln")
    _w = write_file(
        lp,
        ("(def tf-even ((n i64)) -> i64 (if (fx= n 0) 1 (tf-odd (fx- n 1))))\n" + "(def tf-odd ((n i64)) -> i64 (if (fx= n 0) 0 (tf-even (fx- n 1))))\n" + "(def tf-ping ((n i64)) -> i64 (if (= n 0) 0 (tf-pong (- n 1))))\n" + "(def tf-pong ((n i64)) -> i64 (tf-ping n))\n" + "(def tf-arena (x) (with-arena (funcall (lambda (y) (values (list y) (list y y))) x)))\n" + "(def main () (list (tf-even 10) (tf-odd 7) (tf-ping 5) (mv-let (a b) (tf-arena 3) (list a b))))\n")
    )
    return lp

# Normalize symbol/string identifier to lowercase string (nil for non-ident)
def xav_air_id(x):
    if symbolp(x):
        return str(x)
    elif stringp(x):
        return string_downcase(x)
    else:
        return None

# Recognized AIR block terminators
def xav_air_term_op_p(op) -> bool:
    return (
        stringp(op) and
        (
            al_equal(op, "jump") or
            (
                al_equal(op, "br") or
                (
                    al_equal(op, "switch") or
                    (
                        al_equal(op, "ret") or
                        (
                            al_equal(op, "tailcall") or
                            (
                                al_equal(op, "tailcall.u") or
                                (
                                    al_equal(op, "tailcall.clo") or
                                    (
                                        al_equal(op, "tailcall.rt") or
                                        (al_equal(op, "h.catch-ret") or (al_equal(op, "trap") or al_equal(op, "unreachable")))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Tail clauses emitted at end of instructions / terminators by xa-air-print-mod
def xav_air_tail_clause_p(x) -> bool:
    return (
        (
            lambda h:
                (
                    al_bool((not (h is None))) and
                    (
                        al_equal(h, "facts") or
                        (
                            al_equal(h, "src") or
                            (
                                al_equal(h, "ord") or
                                (
                                    al_equal(h, "reuse") or
                                    (al_equal(h, "cap") or (al_equal(h, "eff") or (al_equal(h, "attr") or al_equal(h, "attrs"))))
                                )
                            )
                        )
                    )
                )
        )(xav_air_id(head(x)))
        if pairp(x)
        else None
    )

# Verify every element of a list of AIR clauses or subforms is either atomic or a proper list.
def xav_air_clauses_proper_p(cls) -> bool:
    if (cls is None):
        return True
    elif (not pairp(cls)):
        return None
    elif (pairp(head(cls)) and (xav_list_len(head(cls)) < 0)):
        return None
    else:
        return xav_air_clauses_proper_p(tail(cls))

# Strip trailing (facts ...) / (src ...) / (attr ...) clauses, returning (values ok-p core-args clauses err).
def xav_air_split_clauses_loop(xs: Any, args: list[Any], cls: list[Any]):
    if (xs is None):
        return (True, reverse(args), reverse(cls), None)
    elif (not pairp(xs)):
        return (None, None, None, "malformed AIR instruction (dotted tail)")
    else:
        x = head(xs)
        if al_truthy(xav_air_tail_clause_p(x)):
            if ((xav_list_len(x) < 1) or (not al_truthy(xav_air_clauses_proper_p(tail(x))))):
                return (None, None, None, "malformed AIR tail clause (dotted tail)")
            else:
                return xav_air_split_clauses_loop(tail(xs), args, cons(x, cls))
        elif (pairp(x) and
            (al_equal(xav_air_id(head(x)), "blk") or al_equal(xav_air_id(head(x)), "default")) and
            (xav_list_len(x) < 2)):
            return (None, None, None, "malformed AIR block/default operand (dotted tail)")
        else:
            return xav_air_split_clauses_loop(tail(xs), cons(x, args), cls)

# Check whether clause list contains (attr key val) or bare key inside (attrs ...).
def xav_air_clauses_has_attr_p(cls: Any, key: str) -> bool:
    if (not pairp(cls)):
        return None
    else:
        c = head(cls)
        h = (xav_air_id(head(c)) if pairp(c) else None)
        if (al_equal(h, "attr") and pairp(tail(c)) and al_equal(xav_air_id(nth(1, c)), key)):
            if pairp(tail(tail(c))):
                return al_bool((not (nth(2, c) is None)))
            else:
                return True
        elif (al_equal(h, "attrs") and pairp(tail(c))):
            if al_truthy(xav_air_list_has_id_p(tail(c), key)):
                return True
            else:
                return xav_air_clauses_has_attr_p(tail(cls), key)
        else:
            return xav_air_clauses_has_attr_p(tail(cls), key)

# Check whether an AIR attribute list contains `key` as a bare flag or as a truthy `(key val)` pair.
def xav_air_list_has_id_p(xs: Any, key: str) -> bool:
    if (not pairp(xs)):
        return None
    elif al_equal(xav_air_id(head(xs)), key):
        return True
    elif (pairp(head(xs)) and al_equal(xav_air_id(head(head(xs))), key)):
        if pairp(tail(head(xs))):
            return al_bool((not (nth(1, head(xs)) is None)))
        else:
            return True
    else:
        return xav_air_list_has_id_p(tail(xs), key)

# Extract effect names from function attrs list ((effects ...) ...).
def xav_air_fn_has_alloc_eff_p(attrs: Any) -> bool:
    if (not pairp(attrs)):
        return None
    else:
        a = head(attrs)
        h = (xav_air_id(head(a)) if pairp(a) else None)
        if al_equal(h, "effects"):
            return al_or(
                xav_air_list_has_id_p(tail(a), "alloc"),
                lambda: al_or(xav_air_list_has_id_p(tail(a), "move"), lambda: xav_air_list_has_id_p(tail(a), "hp"))
            )
        else:
            return xav_air_fn_has_alloc_eff_p(tail(attrs))

# Parse type form -> canonical string ("ptr", "val", "i64", ..., or "vec")
def xav_air_type_str(ty) -> str:
    if symbolp(ty):
        return str(ty)
    elif stringp(ty):
        return string_downcase(ty)
    elif (pairp(ty) and (al_equal(xav_air_id(head(ty)), "v") or al_equal(xav_air_id(head(ty)), "vec"))):
        return "vec"
    else:
        return "unknown"

# Parse parameter list ((name ty ...) ...) -> (values ok-p ((name . ty-str) ...) err)
def xav_air_parse_params_loop(ps: Any, acc: XaiStrPairList):
    if (ps is None):
        return (True, reverse(acc), None)
    elif (not pairp(ps)):
        return (None, None, "malformed AIR parameter list (dotted tail)")
    else:
        p = head(ps)
        if (symbolp(p) and (not (p is None)) and (not al_eq(p, True))):
            return xav_air_parse_params_loop(tail(ps), cons(cons(str(p), "val"), acc))
        elif (pairp(p) and (xav_list_len(p) >= 2)):
            nm = xav_air_id(nth(0, p))
            if ((nm is None) or al_equal(nm, "t")):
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
        if (xav_list_len(dspec) < 2):
            return (None, None, "malformed single '=' destination")
        else:
            nm = xav_air_id(nth(0, dspec))
            if ((nm is None) or al_equal(nm, "t")):
                return (None, None, "invalid '=' destination name")
            else:
                return (True, [cons(nm, xav_air_type_str(nth(1, dspec)))], None)

# Validate the 2 leading metadata operands `(sym C_NAME) (i nfixed)` for `call.ext` and `call.ext.raw`.
def xav_air_check_call_ext_args(op, args):
    if (not (al_equal(op, "call.ext") or al_equal(op, "call.ext.raw"))):
        return None
    elif (xav_list_len(args) < 2):
        return (op + " requires at least 2 metadata operands: (sym C_NAME) (i nfixed)")
    else:
        a0 = nth(0, args)
        a1 = nth(1, args)
        if (not (pairp(a0) and
            al_equal(xav_air_id(head(a0)), "sym") and
            pairp(tail(a0)) and
            (tail(tail(a0)) is None) and
            (symbolp(nth(1, a0)) or stringp(nth(1, a0))))):
            return (op + " operand 0 must be (sym C_NAME)")
        elif (not (pairp(a1) and
            al_equal(xav_air_id(head(a1)), "i") and
            pairp(tail(a1)) and
            (tail(tail(a1)) is None) and
            numberp(nth(1, a1)) and
            (nth(1, a1) >= 0))):
            return (op + " operand 1 must be non-negative (i nfixed)")
        else:
            return None

# Parse a single AIR instruction form -> (values ok-p (list dsts op args clauses) err)
def xav_air_parse_inst(form):
    if ((not pairp(form)) or (xav_list_len(form) < 1)):
        return (None, None, "AIR instruction is not a proper list")
    else:
        hd = xav_air_id(head(form))
        if al_equal(hd, "="):
            if (xav_list_len(form) < 3):
                return (None, None, "malformed '=' instruction")
            else:
                ok_d, dsts, err_d = xav_air_parse_dsts(nth(1, form))
                if (ok_d is None):
                    return (None, None, err_d)
                else:
                    rhs = nth(2, form)
                    tcls = tail(tail(tail(form)))
                    if ((not pairp(rhs)) or (xav_list_len(rhs) < 1)):
                        return (None, None, "malformed '=' RHS")
                    elif (not al_truthy(xav_air_clauses_proper_p(tcls))):
                        return (None, None, "malformed '=' trailing clause (dotted tail)")
                    else:
                        op = xav_air_id(head(rhs))
                        if (op is None):
                            return (None, None, "missing op in '=' RHS")
                        else:
                            ok_s, args, cls0, err_s = xav_air_split_clauses_loop(tail(rhs), None, None)
                            if (ok_s is None):
                                return (None, None, err_s)
                            else:
                                ce_err = xav_air_check_call_ext_args(op, args)
                                if (not (ce_err is None)):
                                    return (None, None, ce_err)
                                else:
                                    return (True, [dsts, op, args, xav_append_fast(cls0, tcls)], None)
        elif (hd is None):
            return (None, None, "missing op in AIR instruction")
        else:
            ok_s, args, cls, err_s = xav_air_split_clauses_loop(tail(form), None, None)
            if (ok_s is None):
                return (None, None, err_s)
            else:
                ce_err = xav_air_check_call_ext_args(hd, args)
                if (not (ce_err is None)):
                    return (None, None, ce_err)
                else:
                    return (True, [None, hd, args, cls], None)

# Parse block-ref in br/switch: bare sym or (bname arg...) -> (values ok-p (cons bname args) err)
def xav_air_parse_blk_ref(x):
    if (symbolp(x) and (not (x is None)) and (not al_eq(x, True))):
        return (True, cons(str(x), None), None)
    elif (pairp(x) and (xav_list_len(x) >= 1) and (not (xav_air_id(head(x)) is None))):
        return (True, cons(xav_air_id(head(x)), tail(x)), None)
    else:
        return (None, None, "malformed block reference")

# Extract all SSA variable names (strings) referenced by a single AIR operand
def xav_air_opnd_vars(x, acc: XaiStrList) -> XaiStrList:
    if ((x is None) or al_eq(x, True) or numberp(x) or stringp(x)):
        return acc
    elif symbolp(x):
        return cons(str(x), acc)
    elif pairp(x):
        h = xav_air_id(head(x))
        if (al_equal(h, "i") or
            al_equal(h, "f") or
            al_equal(h, "sym") or
            al_equal(h, "str") or
            al_equal(h, "data") or
            al_equal(h, "type") or
            al_equal(h, "kind") or
            al_equal(h, "fact") or
            al_equal(h, "facts") or
            al_equal(h, "src") or
            al_equal(h, "ord") or
            al_equal(h, "reuse") or
            al_equal(h, "cap") or
            al_equal(h, "eff") or
            al_equal(h, "attr") or
            al_equal(h, "attrs")):
            return acc
        elif al_equal(h, "blk"):
            if (pairp(tail(x)) and pairp(tail(tail(x)))):
                return xav_air_opnds_vars_loop(tail(tail(x)), acc)
            else:
                return acc
        elif al_equal(h, "default"):
            if (pairp(tail(x)) and pairp(nth(1, x))):
                return xav_air_opnds_vars_loop(tail(nth(1, x)), acc)
            else:
                return acc
        else:
            return acc
    else:
        return acc

# Collect all SSA value-variable names referenced across a list of AIR instruction operands into `acc`.
def xav_air_opnds_vars_loop(xs: Any, acc: XaiStrList) -> XaiStrList:
    if (not pairp(xs)):
        return acc
    else:
        return xav_air_opnds_vars_loop(tail(xs), xav_air_opnd_vars(head(xs), acc))

# Extract all (blk bname arg...) handler/branch block refs embedded in instruction args
def xav_air_collect_blk_opnds_loop(args: Any, acc: list[tuple[str, list[Any]]]) -> list[tuple[str, list[Any]]]:
    if (not pairp(args)):
        return reverse(acc)
    else:
        x = head(args)
        if (pairp(x) and al_equal(xav_air_id(head(x)), "blk") and (xav_list_len(x) >= 2)):
            bn = xav_air_id(nth(1, x))
            return xav_air_collect_blk_opnds_loop(tail(args), (acc if (bn is None) else cons(cons(bn, tail(tail(x))), acc)))
        else:
            return xav_air_collect_blk_opnds_loop(tail(args), acc)

# Extract switch arm targets: ((k1 tgt1) ...) -> (values ok-p ((bname . args) ...) err)
def xav_air_parse_sw_arms(arms: Any, acc):
    if (arms is None):
        return (True, reverse(acc), None)
    elif (not pairp(arms)):
        return (None, None, "malformed switch arms list (dotted tail)")
    else:
        a = head(arms)
        if (not (pairp(a) and al_num_eq(xav_list_len(a), 2))):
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
    if al_equal(op, "jump"):
        if (args is None):
            return (None, None, None, "jump missing target block")
        else:
            bn = xav_air_id(head(args))
            bargs = tail(args)
            if (bn is None):
                return (None, None, None, "jump target must be block name")
            else:
                return (True, [cons(bn, bargs)], xav_air_opnds_vars_loop(bargs, None), None)
    elif al_equal(op, "br"):
        if (not al_num_eq(xav_list_len(args), 3)):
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
    elif al_equal(op, "switch"):
        if (xav_list_len(args) < 3):
            return (None, None, None, "switch requires val, arms, and default")
        else:
            val_op = nth(0, args)
            arms_form = nth(1, args)
            def_form = nth(2, args)
            if (not (pairp(def_form) and al_equal(xav_air_id(head(def_form)), "default") and pairp(tail(def_form)))):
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
    elif (al_equal(op, "ret") or
        al_equal(op, "tailcall") or
        al_equal(op, "tailcall.u") or
        al_equal(op, "tailcall.clo") or
        al_equal(op, "tailcall.rt") or
        al_equal(op, "h.catch-ret") or
        al_equal(op, "trap") or
        al_equal(op, "unreachable")):
        return (True, None, xav_air_opnds_vars_loop(args, None), None)
    else:
        return (None, None, None, ("invalid terminator op: " + op))

# Collect all SSA argument variables passed along a terminator's list of `(target-block . args)` jump edges.
def xav_air_collect_tgts_vars(tgts: list[tuple[str, list[Any]]], acc: XaiStrList) -> XaiStrList:
    if (tgts is None):
        return acc
    else:
        return xav_air_collect_tgts_vars(tail(tgts), xav_air_opnds_vars_loop(tail(head(tgts)), acc))

# Parse all blocks of a function:
# Returns (values ok-p blks-list bname->id bname->arity err)
# Each parsed block is: (list bid bname bparams insts-list term)
def xav_air_parse_blk_body(forms: Any, insts_acc: list[Any], fn_name: str, bname: str):
    if (forms is None):
        return (None, None, None, (fn_name + "/" + bname + ": empty block missing terminator"))
    elif (not pairp(forms)):
        return (None, None, None, (fn_name + "/" + bname + ": malformed block body (dotted tail)"))
    else:
        f = head(forms)
        rem = tail(forms)
        ok_i, pi, err_i = xav_air_parse_inst(f)
        if (ok_i is None):
            return (None, None, None, (fn_name + "/" + bname + ": " + err_i))
        else:
            op = nth(1, pi)
            has_dsts = al_bool((not (nth(0, pi) is None)))
            if (rem is None):
                if (al_truthy(has_dsts) or (not al_truthy(xav_air_term_op_p(op)))):
                    return (None, None, None, (fn_name + "/" + bname + ": block does not end in a valid terminator (got " + op + ")"))
                else:
                    return (True, reverse(insts_acc), pi, None)
            elif (not pairp(rem)):
                return (None, None, None, (fn_name + "/" + bname + ": malformed block body (dotted tail)"))
            elif ((not al_truthy(has_dsts)) and al_truthy(xav_air_term_op_p(op))):
                return (None, None, None, (fn_name + "/" + bname + ": terminator '" + op + "' in middle of block"))
            else:
                return xav_air_parse_blk_body(rem, cons(pi, insts_acc), fn_name, bname)

# Return true when a block's `(attrs ...)` clause list contains the `handler` attribute.
def xav_air_battrs_has_handler_p(xs: list[Any]) -> bool:
    if (xs is None):
        return None
    elif al_truthy((
        lambda a:
            (al_equal(xav_air_id(a), "handler") or (pairp(a) and al_equal(xav_air_id(head(a)), "handler")))
    )(head(xs))):
        return True
    else:
        return xav_air_battrs_has_handler_p(tail(xs))

# Return true when every parsed block parameter `(name . ty-str)` has type `"val"`.
def xav_air_all_val_params_p(ps: XaiStrPairList) -> bool:
    if (ps is None):
        return True
    elif al_equal(tail(head(ps)), "val"):
        return xav_air_all_val_params_p(tail(ps))
    else:
        return None

# Parse an AIR function's `(block <name> (<params>...) ...)` list, rejecting duplicate names or empty functions
# while populating block ID, arity, and `(is-handler . all-val-p)` metadata maps.
def xav_air_parse_blocks_loop(forms: Any, bid: int, blks: list[Any], b2i: XaiStrIntMap, b2a: XaiStrIntMap, b2h: XaiBlkMetaMap, fn_name: str):
    if (forms is None):
        if al_num_eq(bid, 0):
            return (None, None, None, None, None, (fn_name + ": function has zero blocks"))
        else:
            return (True, reverse(blks), b2i, b2a, b2h, None)
    elif (not pairp(forms)):
        return (None, None, None, None, None, (fn_name + ": malformed block list (dotted tail)"))
    else:
        f = head(forms)
        if (not (pairp(f) and al_equal(xav_air_id(head(f)), "block") and (xav_list_len(f) >= 3))):
            return (None, None, None, None, None, (fn_name + ": expected (block <name> (<params>...) ...)"))
        else:
            bname = xav_air_id(nth(1, f))
            pform = nth(2, f)
            body0 = tail(tail(tail(f)))
            if (bname is None):
                return (None, None, None, None, None, (fn_name + ": invalid block name"))
            elif (bname in b2i):
                return (None, None, None, None, None, (fn_name + ": duplicate block name " + bname))
            else:
                ok_p, bparams, err_p = ((True, None, None) if (pform is None) else xav_air_parse_params_loop(pform, None))
                if (ok_p is None):
                    return (None, None, None, None, None, (fn_name + "/" + bname + ": " + err_p))
                else:
                    has_battrs = (pairp(body0) and (pairp(head(body0)) and al_equal(xav_air_id(head(head(body0))), "attrs")))
                    if (al_truthy(has_battrs) and
                        ((xav_list_len(head(body0)) < 1) or
                            (not al_truthy(xav_air_clauses_proper_p(tail(head(body0))))))):
                        return (None, None, None, None, None, (fn_name + "/" + bname + ": malformed block (attrs ...)"))
                    else:
                        is_hnd = (xav_air_battrs_has_handler_p(tail(head(body0))) if al_truthy(has_battrs) else None)
                        all_val = xav_air_all_val_params_p(bparams)
                        body = (tail(body0) if al_truthy(has_battrs) else body0)
                        ok_b, insts, term, err_b = xav_air_parse_blk_body(body, None, fn_name, bname)
                        if (ok_b is None):
                            return (None, None, None, None, None, err_b)
                        else:
                            return xav_air_parse_blocks_loop(tail(forms), al_wrap((bid + 1)), cons([bid, bname, bparams, insts, term], blks), map_put(b2i, bname, bid), map_put(b2a, bname, xav_list_len(bparams)), map_put(b2h, bname, cons(is_hnd, all_val)), fn_name)

# Check all block targets in a block (terminator or embedded `(blk ...)` ops) & build succs/preds.
# When `allow-omit-p` is true (`h.catch.enter` handler targets), the target must carry `(attrs handler)`
# and an empty argument list is accepted only when every target block parameter has type `val`.
def xav_air_check_tgt_list(tgts: list[tuple[str, list[Any]]], b2i: XaiStrIntMap, b2a: XaiStrIntMap, b2h: XaiBlkMetaMap, fn_name: str, bname: str, allow_omit_p: bool, succs_acc: XaiIntList):
    if (tgts is None):
        return (True, reverse(succs_acc), None)
    else:
        t1 = head(tgts)
        tn = head(t1)
        targs = tail(t1)
        if (not (tn in b2i)):
            return (None, None, (fn_name + "/" + bname + ": branch/jump to non-existent block '" + tn + "'"))
        else:
            hm = al_map_get_or(b2h, tn, cons(None, None))
            if (al_truthy(allow_omit_p) and (not al_truthy(head(hm)))):
                return (None, None, (fn_name + "/" + bname + ": h.catch.enter target '" + tn + "' must carry (attrs handler)"))
            elif ((not (al_truthy(allow_omit_p) and (targs is None) and al_truthy(tail(hm)))) and
                (not al_num_eq(xav_list_len(targs), b2a.get(tn)))):
                return (None, None, (fn_name + "/" + bname + ": block arg arity mismatch to '" + tn + "' (got " + str(xav_list_len(targs)) + ", want " + str(b2a.get(tn)) + ")"))
            else:
                return xav_air_check_tgt_list(tail(tgts), b2i, b2a, b2h, fn_name, bname, allow_omit_p, cons(b2i.get(tn), succs_acc))

# Extract all block-reference operands (e.g. exception/catch handler targets) embedded inside a block's non-terminator instructions.
def xav_air_collect_inst_blk_refs(insts: list[Any], acc: list[tuple[str, list[Any]]]) -> list[tuple[str, list[Any]]]:
    if (insts is None):
        return acc
    else:
        return xav_air_collect_inst_blk_refs(tail(insts), xav_append_fast(xav_air_collect_blk_opnds_loop(nth(2, head(insts)), None), acc))

# Partition embedded `(blk ...)` operands in non-terminator instructions into `(catch-targets . other-targets)`.
def xav_air_partition_inst_blk_refs(insts: list[Any], hacc: list[tuple[str, list[Any]]], oacc: list[tuple[str, list[Any]]]) -> tuple[list[tuple[str, list[Any]]], list[tuple[str, list[Any]]]]:
    if (insts is None):
        return cons(hacc, oacc)
    else:
        ins = head(insts)
        op = nth(1, ins)
        refs = xav_air_collect_blk_opnds_loop(nth(2, ins), None)
        if al_equal(op, "h.catch.enter"):
            return xav_air_partition_inst_blk_refs(tail(insts), xav_append_fast(refs, hacc), oacc)
        else:
            return xav_air_partition_inst_blk_refs(tail(insts), hacc, xav_append_fast(refs, oacc))

# Validate every block's terminator and instruction block-references against `b2i`/`b2a`/`b2h` and build the CFG successor and predecessor maps.
def xav_air_build_cfg_loop(blks: list[Any], b2i: XaiStrIntMap, b2a: XaiStrIntMap, b2h: XaiBlkMetaMap, fn_name: str, succs_m: XaiIntListMap, preds_m: XaiIntListMap):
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
            irefs = xav_air_partition_inst_blk_refs(insts, None, None)
            htgts = head(irefs)
            otgts = tail(irefs)
            ok_s, sids1, err_s = xav_air_check_tgt_list(xav_append_fast(ttgts, otgts), b2i, b2a, b2h, fn_name, bname, None, None)
            if (ok_s is None):
                return (None, succs_m, preds_m, err_s)
            else:
                ok_h, sids2, err_h = xav_air_check_tgt_list(htgts, b2i, b2a, b2h, fn_name, bname, True, None)
                if (ok_h is None):
                    return (None, succs_m, preds_m, err_h)
                else:
                    sids = xav_append_fast(sids1, sids2)
                    pm2 = xav_air_add_preds(sids, bid, preds_m)
                    return xav_air_build_cfg_loop(tail(blks), b2i, b2a, b2h, fn_name, map_put(succs_m, bid, sids), pm2)

# Record `from-b` as a CFG predecessor for each successor block ID in `sids`.
def xav_air_add_preds(sids: XaiIntList, from_b: int, preds_m: XaiIntListMap) -> XaiIntListMap:
    if (sids is None):
        return preds_m
    else:
        sb = head(sids)
        cur = al_map_get_or(preds_m, sb, None)
        return xav_air_add_preds(tail(sids), from_b, map_put(preds_m, sb, cons(from_b, cur)))

# Remove keys absent from the other dominator set, reusing unchanged trie nodes.
def xav_air_inter_keys(ks: XaiIntList, b: XaiIntSet, acc: XaiIntSet) -> XaiIntSet:
    if (ks is None):
        return acc
    else:
        key = head(ks)
        return xav_air_inter_keys(tail(ks), b, (acc if (key in b) else map_del(acc, key)))

# Intersect the smaller dominator set with the larger one without rebuilding it.
def xav_air_map_inter(a: XaiIntSet, b: XaiIntSet) -> XaiIntSet:
    if al_eq(a, b):
        return a
    elif (al_len(a) <= al_len(b)):
        return xav_air_inter_keys(map_keys(a), b, a)
    else:
        return xav_air_inter_keys(map_keys(b), a, b)

# Initialize dominator sets for iterative dataflow: `{0}` for the entry block and the full reachable block set for all other blocks.
def xav_air_init_dom_loop(rblks: XaiIntList, all_reach: XaiIntSet, dom_m: XaiDomMap) -> XaiDomMap:
    if (rblks is None):
        return dom_m
    else:
        b = head(rblks)
        return xav_air_init_dom_loop(tail(rblks), all_reach, map_put(dom_m, b, (map_put({}, 0, True) if al_num_eq(b, 0) else all_reach)))

# Intersect the current dominator sets of all reachable predecessors of a block during dominator analysis.
def xav_air_inter_preds(preds: XaiIntList, reach: XaiIntSet, dom_m: XaiDomMap, acc):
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
def xav_air_dom_pass(rblks: XaiIntList, reach: XaiIntSet, preds_m: XaiIntListMap, dom_m: XaiDomMap, changed: bool):
    if (rblks is None):
        return (dom_m, changed)
    else:
        b = head(rblks)
        if al_num_eq(b, 0):
            return xav_air_dom_pass(tail(rblks), reach, preds_m, dom_m, changed)
        else:
            inter = xav_air_inter_preds(al_map_get_or(preds_m, b, None), reach, dom_m, None)
            nd = map_put(({} if (inter is None) else inter), b, True)
            od = dom_m.get(b)
            if al_truthy(xav_set_eq_p(od, nd)):
                return xav_air_dom_pass(tail(rblks), reach, preds_m, dom_m, changed)
            else:
                return xav_air_dom_pass(tail(rblks), reach, preds_m, map_put(dom_m, b, nd), True)

# Iterative DFS to compute Reverse Postorder (RPO) over reachable blocks from entry 0.
# Stack frame: (cons bid succs-rem). Returns (values rpo-list reach-map).
def xav_air_rpo_loop(stk: list[XaiRpoFrame], succs_m: XaiIntListMap, vis: XaiIntSet, po: XaiIntList):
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
                return xav_air_rpo_loop(cons(cons(s, al_map_get_or(succs_m, s, None)), stk1), succs_m, map_put(vis, s, True), po)

# Iterate `xav-air-dom-pass` until the AIR CFG dominator sets converge or fail closed if the iteration bound is exhausted.
def xav_air_dom_fixpt(rpo: XaiIntList, reach: XaiIntSet, preds_m: XaiIntListMap, dom_m: XaiDomMap, iters: int, fn_name: str):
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
def xav_air_reg_defs_loop(defs: XaiStrPairList, bid: int, pos: int, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, val_ty: XaiStrStrMap, fn_name: str, allow_dup_m: XaiStrSet):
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
def xav_air_reg_insts_defs(insts: list[Any], bid: int, idx: int, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, val_ty: XaiStrStrMap, fn_name: str):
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
def xav_air_collect_all_defs(blks: list[Any], fn_params_m: XaiStrSet, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, val_ty: XaiStrStrMap, fn_name: str):
    if (blks is None):
        return (True, def_blk, def_pos, val_ty, None)
    else:
        blk = head(blks)
        bid = nth(0, blk)
        bparams = nth(2, blk)
        insts = nth(3, blk)
        allow_m = (fn_params_m if al_num_eq(bid, 0) else {})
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
def xav_air_check_uses_list(vars: XaiStrList, bid: int, pos: int, dom_b: XaiIntSet, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, fn_name: str, bname: str):
    if (vars is None):
        return None
    else:
        v = head(vars)
        if (not (v in def_blk)):
            return (fn_name + "/" + bname + ": use of undefined SSA value '" + v + "'")
        else:
            db = def_blk.get(v)
            dp = def_pos.get(v)
            if (al_num_eq(db, bid) and (dp < pos)):
                return xav_air_check_uses_list(tail(vars), bid, pos, dom_b, def_blk, def_pos, fn_name, bname)
            elif ((not al_num_eq(db, bid)) and (db in dom_b)):
                return xav_air_check_uses_list(tail(vars), bid, pos, dom_b, def_blk, def_pos, fn_name, bname)
            else:
                return (fn_name + "/" + bname + ": non-dominating SSA use of '" + v + "' (defined in blk#" + str(db) + ")")

# Verify that every SSA variable used by each instruction in a block is strictly dominated by its definition.
def xav_air_check_blk_dom_insts(insts: list[Any], bid: int, idx: int, dom_b: XaiIntSet, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, fn_name: str, bname: str):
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
def xav_air_check_all_dom(blks: list[Any], reach: XaiIntSet, dom_m: XaiDomMap, def_blk: XaiStrIntMap, def_pos: XaiStrIntMap, fn_name: str):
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

# These operations safepoint independently of their operands, attributes and callees.
# local
def xav_air_op_always_sp_p(op: str) -> bool:
    return (
        al_equal(op, "call.clo") or
        (
            al_equal(op, "h.mv.call") or
            (
                al_equal(op, "tailcall.clo") or
                (
                    al_equal(op, "l.alloc") or
                    (
                        al_equal(op, "l.alloc.fill") or
                        (
                            al_equal(op, "h.cons") or
                            (
                                al_equal(op, "h.clo.new") or
                                (
                                    al_equal(op, "h.add") or
                                    (
                                        al_equal(op, "h.sub") or
                                        (
                                            al_equal(op, "h.mul") or
                                            (
                                                al_equal(op, "h.div") or
                                                (
                                                    al_equal(op, "h.mod") or
                                                    (
                                                        al_equal(op, "h.f64.box") or
                                                        (
                                                            al_equal(op, "h.map.put") or
                                                            (
                                                                al_equal(op, "h.map.put.reuse") or
                                                                (
                                                                    al_equal(op, "h.rev.reuse") or
                                                                    (
                                                                        al_equal(op, "h.str.cat") or
                                                                        (
                                                                            al_equal(op, "h.struct.new") or
                                                                            (
                                                                                al_equal(op, "h.vec.new") or
                                                                                (
                                                                                    al_equal(op, "h.vec.set") or
                                                                                    (
                                                                                        al_equal(op, "h.vec.set.reuse") or
                                                                                        (al_equal(op, "h.arena.exit") or al_equal(op, "h.catch.exit"))
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p).
def xav_air_inst_is_safepoint_p(ins: list[Any], fn_eff_map: XaiStrSet) -> bool:
    op = nth(1, ins)
    args = nth(2, ins)
    cls = nth(3, ins)
    if (al_equal(op, "call") or al_equal(op, "call.u")):
        c0 = al_list_head_or(args, None)
        if (pairp(c0) and al_equal(xav_air_id(head(c0)), "sym") and pairp(tail(c0))):
            cn = xav_air_id(nth(1, c0))
            if ((not (cn is None)) and (cn in fn_eff_map)):
                return al_or(fn_eff_map.get(cn), lambda: xav_air_clauses_has_attr_p(cls, "safepoint"))
            else:
                return True
        else:
            return True
    elif (al_equal(op, "call.clo") or al_equal(op, "h.mv.call") or al_equal(op, "call.ext")):
        return True
    elif al_equal(op, "call.ext.raw"):
        return None
    elif al_equal(op, "call.rt"):
        return al_bool((not (al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) and
            (not al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))))))
    else:
        return xav_air_op_always_sp_p(op)

# Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `call.ext`, `call.ext.raw`, `h.mv.call`) subject to Rule P1 call-argument checks.
def xav_air_is_any_call_p(op: str) -> bool:
    return (
        al_equal(op, "call") or
        (
            al_equal(op, "call.u") or
            (
                al_equal(op, "call.clo") or
                (
                    al_equal(op, "call.rt") or
                    (al_equal(op, "call.ext") or (al_equal(op, "call.ext.raw") or al_equal(op, "h.mv.call")))
                )
            )
        )
    )

# Rule P1 + Alloc->Init->Tag Forward CFG Dataflow
# State at each block: (list defd-ptrs poisoned-ptrs untagged-allocs)
def xav_air_p1_check_poisoned(vars: XaiStrList, pois: XaiStrSet, fn_name: str, bname: str):
    if (vars is None):
        return None
    elif (head(vars) in pois):
        return (fn_name + "/" + bname + ": Rule P1 violation: derived ptr '" + head(vars) + "' used after safepoint")
    else:
        return xav_air_p1_check_poisoned(tail(vars), pois, fn_name, bname)

# Enforce Rule P1 by rejecting any live raw heap `ptr` passed directly as an argument to a safepointing call or tailcall.
def xav_air_p1_check_call_args(vars: XaiStrList, defd: XaiStrSet, op: str, fn_name: str, bname: str):
    if (vars is None):
        return None
    elif (head(vars) in defd):
        return (fn_name + "/" + bname + ": Rule P1 violation: live heap ptr '" + head(vars) + "' passed to safepointing " + op)
    else:
        return xav_air_p1_check_call_args(tail(vars), defd, op, fn_name, bname)

# Record newly defined heap `ptr` results (excluding stack `l.alloca`) in `defd` and mark `l.alloc`/`l.alloc.fill` pointers as untagged until `l.tag`.
def xav_air_p1_add_dsts(dsts: XaiStrPairList, op: str, defd: XaiStrSet, untag: XaiStrSet) -> tuple[XaiStrSet, XaiStrSet]:
    if (dsts is None):
        return cons(defd, untag)
    else:
        d = head(dsts)
        nm = head(d)
        ty = tail(d)
        is_ptr = (al_equal(ty, "ptr") and al_bool((not al_equal(op, "l.alloca"))))
        is_alloc = (al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill"))
        return xav_air_p1_add_dsts(tail(dsts), op, (map_put(defd, nm, True) if al_truthy(is_ptr) else defd), (map_put(untag, nm, True) if (al_truthy(is_ptr) and al_truthy(is_alloc)) else untag))

# Abstractly step a block's instructions for Rule P1 and Alloc-Init-Tag: reject poisoned ptr uses, ptr call args, and untagged allocs at safepoints, poisoning live ptrs on GC.
def xav_air_p1_step_insts(insts: list[Any], defd: XaiStrSet, pois: XaiStrSet, untag: XaiStrSet, fn_eff_map: XaiStrSet, fn_name: str, bname: str):
    if (insts is None):
        return (True, [defd, pois, untag], None)
    else:
        ins = head(insts)
        dsts = nth(0, ins)
        op = nth(1, ins)
        args = nth(2, ins)
        sp_p = (
            xav_air_inst_is_safepoint_p(ins, fn_eff_map)
            if ((al_len(defd) > 0) or (al_len(untag) > 0))
            else None
        )
        check_call = (
            (al_bool((al_len(defd) > 0)) if al_truthy(xav_air_is_any_call_p(op)) else None)
            if al_truthy(sp_p)
            else None
        )
        uvs = (xav_air_opnds_vars_loop(args, None) if (al_truthy(check_call) or (al_len(pois) > 0)) else None)
        e1 = xav_air_p1_check_poisoned(uvs, pois, fn_name, bname)
        if (not (e1 is None)):
            return (None, None, e1)
        else:
            e2 = (xav_air_p1_check_call_args(uvs, defd, op, fn_name, bname) if al_truthy(check_call) else None)
            if (not (e2 is None)):
                return (None, None, e2)
            elif (al_truthy(sp_p) and (al_len(untag) > 0)):
                return (None, None, (fn_name + "/" + bname + ": Alloc-Init-Tag violation: untagged l.alloc ptr '" + head(map_keys(untag)) + "' live at safepoint " + op))
            else:
                untag1 = (
                    (lambda vn: (map_del(untag, vn) if (vn in untag) else untag))(str(head(args)))
                    if (al_equal(op, "l.tag") and pairp(args) and symbolp(head(args)))
                    else untag
                )
                pois1 = (xav_map_union(pois, defd) if al_truthy(sp_p) else pois)
                pois2 = xav_air_p1_del_dsts(dsts, pois1)
                defd1 = ({} if al_truthy(sp_p) else defd)
                du2 = xav_air_p1_add_dsts(dsts, op, defd1, untag1)
                return xav_air_p1_step_insts(tail(insts), head(du2), pois2, tail(du2), fn_eff_map, fn_name, bname)

# Clear poison bits for SSA names being freshly (re)defined by an instruction or block parameter list.
def xav_air_p1_del_dsts(dsts: XaiStrPairList, pois: XaiStrSet) -> XaiStrSet:
    if (dsts is None):
        return pois
    else:
        nm = head(head(dsts))
        return xav_air_p1_del_dsts(tail(dsts), (map_del(pois, nm) if (nm in pois) else pois))

# Join two Rule P1 abstract states at a CFG merge by unioning their live-ptr, poisoned-ptr, and untagged-alloc sets.
def xav_air_p1_st_merge(s1: XaiP1State, s2: XaiP1State) -> XaiP1State:
    return [
        xav_map_union(nth(0, s1), nth(0, s2)),
        xav_map_union(nth(1, s1), nth(1, s2)),
        xav_map_union(nth(2, s1), nth(2, s2))
    ]

# Check exact equality of two Rule P1 3-set abstract states to detect fixed-point convergence.
def xav_air_p1_st_eq_p(s1: XaiP1State, s2: XaiP1State) -> bool:
    return (
        (
            xav_set_eq_p(nth(2, s1), nth(2, s2))
            if al_truthy(xav_set_eq_p(nth(1, s1), nth(1, s2)))
            else None
        )
        if al_truthy(xav_set_eq_p(nth(0, s1), nth(0, s2)))
        else None
    )

# Insert any `ptr`-typed block parameters into the active live-heap-pointer set at block entry.
def xav_air_p1_add_param_ptrs(bparams: XaiStrPairList, defd: XaiStrSet) -> XaiStrSet:
    if (bparams is None):
        return defd
    else:
        p = head(bparams)
        return xav_air_p1_add_param_ptrs(tail(bparams), (map_put(defd, head(p), True) if al_equal(tail(p), "ptr") else defd))

# Propagate a block's Rule P1 exit state into successor blocks (poisoning live ptrs along exception-handler edges) and enqueue changed successors.
def xav_air_p1_prop_succs(sids: XaiIntList, out_st: XaiP1State, is_handler_p: bool, in_m: XaiP1StateMap, wl: XaiIntList):
    if (sids is None):
        return (in_m, wl)
    else:
        sb = head(sids)
        est = (
            [{}, xav_map_union(nth(1, out_st), nth(0, out_st)), nth(2, out_st)]
            if al_truthy(is_handler_p)
            else out_st
        )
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
def xav_air_term_is_safepoint_p(term: list[Any], fn_eff_map: XaiStrSet) -> bool:
    op = nth(1, term)
    args = nth(2, term)
    cls = nth(3, term)
    if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")):
        c0 = al_list_head_or(args, None)
        if (pairp(c0) and al_equal(xav_air_id(head(c0)), "sym") and pairp(tail(c0))):
            cn = xav_air_id(nth(1, c0))
            if ((not (cn is None)) and (cn in fn_eff_map)):
                return al_or(fn_eff_map.get(cn), lambda: xav_air_clauses_has_attr_p(cls, "safepoint"))
            else:
                return True
        else:
            return True
    elif al_equal(op, "tailcall.clo"):
        return True
    elif al_equal(op, "tailcall.rt"):
        return al_bool((not (al_truthy(xav_air_clauses_has_attr_p(cls, "nogc")) and
            (not al_truthy(xav_air_clauses_has_attr_p(cls, "safepoint"))))))
    else:
        return None

# Worklist step budget for the Rule P1 dataflow of an `nblks`-block function. The union lattice is monotone, so the
# budget only guards against runaway input; it grows with the function (a 1047-block recv-match-heavy `xa-cli-main`
# converges in about 25k block visits) instead of a flat 20000 that falsely rejected valid large functions.
def xav_air_p1_step_bound(nblks: int) -> int:
    return al_wrap((20000 + al_wrap((64 * nblks))))

# Worklist dataflow driver verifying Rule P1 and Alloc-Init-Tag across all reachable blocks, terminators, and handler edges of an AIR function.
def xav_air_p1_wl_loop(wl: XaiIntList, blk_m: XaiInstMap, b2i: XaiStrIntMap, fn_eff_map: XaiStrSet, in_m: XaiP1StateMap, fn_name: str, steps: int):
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
def xav_air_tgts_to_ids(tgts: list[tuple[str, list[Any]]], b2i: XaiStrIntMap, acc: XaiIntList) -> XaiIntList:
    if (tgts is None):
        return reverse(acc)
    else:
        return xav_air_tgts_to_ids(tail(tgts), b2i, cons(b2i.get(head(head(tgts))), acc))

# Build a block-ID-to-block-record lookup map for O(1) block access during worklist verification.
def xav_air_index_blks_m(blks: list[Any], m: XaiInstMap) -> XaiInstMap:
    if (blks is None):
        return m
    else:
        return xav_air_index_blks_m(tail(blks), map_put(m, nth(0, head(blks)), head(blks)))

# Verify a single parsed AIR (func ...) form
def xav_air_verify_fn_form(fform, fn_eff_map: XaiStrSet):
    if (not (pairp(fform) and al_equal(xav_air_id(head(fform)), "func") and (xav_list_len(fform) >= 6))):
        return (None, "malformed (func ...) form")
    else:
        fn_name = xav_air_id(nth(1, fform))
        pform = nth(2, fform)
        arr = xav_air_id(nth(3, fform))
        body0 = tail(tail(tail(tail(tail(fform)))))
        if (fn_name is None):
            return (None, "invalid AIR function name")
        elif (not al_equal(arr, "->")):
            return (None, (fn_name + ": expected '->' in func signature"))
        else:
            ok_fp, fparams, err_fp = ((True, None, None) if (pform is None) else xav_air_parse_params_loop(pform, None))
            if (ok_fp is None):
                return (None, (fn_name + ": " + err_fp))
            else:
                bforms = (
                    tail(body0)
                    if (pairp(body0) and pairp(head(body0)) and al_equal(xav_air_id(head(head(body0))), "attrs"))
                    else body0
                )
                ok_bs, blks, b2i, b2a, b2h, err_bs = xav_air_parse_blocks_loop(bforms, 0, None, {}, {}, {}, fn_name)
                if (ok_bs is None):
                    return (None, err_bs)
                else:
                    ok_cfg, succs_m, preds_m, err_cfg = xav_air_build_cfg_loop(blks, b2i, b2a, b2h, fn_name, {}, {})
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
                            rpo, reach = xav_air_rpo_loop([cons(0, al_map_get_or(succs_m, 0, None))], succs_m, map_put({}, 0, True), None)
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
                                    p1_err = xav_air_p1_wl_loop([0], blk_m, b2i, fn_eff_map, in0, fn_name, xav_air_p1_step_bound(xav_list_len(blks)))
                                    if (not (p1_err is None)):
                                        return (None, p1_err)
                                    else:
                                        return (True, "OK")

# Mark every parameter name in `ps` in a lookup set (used to identify entry function parameters).
def xav_air_p1_add_param_ptrs_all(ps: XaiStrPairList, m: XaiStrSet) -> XaiStrSet:
    return xav_list_fold((lambda acc, p: map_put(acc, head(p), True)), m, ps)

# Initialize an SSA metadata map (`def-blk` or `def-pos`) with a uniform value `val` for all function parameters.
def xav_air_init_fp_map[K, A, V](ps: list[tuple[K, A]], val: V, m: dict[K, V]) -> dict[K, V]:
    return xav_list_fold((lambda acc, p: map_put(acc, head(p), val)), m, ps)

# Seed the SSA value-type map with the declared types of all function parameters.
def xav_air_init_fp_ty(ps: XaiStrPairList, m: XaiStrStrMap) -> XaiStrStrMap:
    return xav_list_fold((lambda acc, p: map_put(acc, head(p), tail(p))), m, ps)

# Collect function effect summary map (fname -> alloc/move/hp-p) and list of func forms, rejecting dotted tails.
def xav_air_scan_mod_items(items: Any, fns: list[Any], fn_eff_map: XaiStrSet) -> tuple[bool, list[Any], XaiStrSet, str | None]:
    if (items is None):
        return (True, reverse(fns), fn_eff_map, None)
    elif (not pairp(items)):
        return (None, None, fn_eff_map, "malformed air-module item list (dotted tail)")
    else:
        it = head(items)
        if (pairp(it) and al_equal(xav_air_id(head(it)), "func")):
            if (xav_list_len(it) < 6):
                return (None, None, fn_eff_map, "malformed (func ...) form")
            else:
                fn_name = xav_air_id(nth(1, it))
                body0 = tail(tail(tail(tail(tail(it)))))
                has_attrs = (pairp(body0) and (pairp(head(body0)) and al_equal(xav_air_id(head(head(body0))), "attrs")))
                if (fn_name is None):
                    return (None, None, fn_eff_map, "invalid AIR function name")
                elif (fn_name in fn_eff_map):
                    return (None, None, fn_eff_map, ("duplicate AIR function name: " + fn_name))
                elif (al_truthy(has_attrs) and
                    ((xav_list_len(head(body0)) < 1) or
                        (not al_truthy(xav_air_clauses_proper_p(tail(head(body0))))))):
                    return (None, None, fn_eff_map, "malformed function (attrs ...) form")
                else:
                    alloc_p = (xav_air_fn_has_alloc_eff_p(tail(head(body0))) if al_truthy(has_attrs) else None)
                    return xav_air_scan_mod_items(tail(items), cons(it, fns), map_put(fn_eff_map, fn_name, alloc_p))
        else:
            return xav_air_scan_mod_items(tail(items), fns, fn_eff_map)

# Verify every AIR `(func ...)` form in a module against `fn-eff-map`, stopping on the first failure and counting verified functions.
def xav_air_verify_fns_loop(fns: list[Any], fn_eff_map: XaiStrSet, cnt: int) -> tuple[bool, str, int]:
    if (fns is None):
        return (True, "OK", cnt)
    else:
        ok, err = xav_air_verify_fn_form(head(fns), fn_eff_map)
        if (ok is None):
            return (None, err, cnt)
        else:
            return xav_air_verify_fns_loop(tail(fns), fn_eff_map, al_wrap((cnt + 1)))

# The effect pass only needs to parse operands and clauses for calls that may or may not safepoint.
# The later structural pass still parses and validates every statement, including faulting shapes here.
def xav_air_eff_raw_inst_sp_p(form, fn_eff_map: XaiStrSet) -> bool:
    if (not pairp(form)):
        return None
    else:
        head_2 = xav_air_id(head(form))
        rhs = (nth(2, form) if al_equal(head_2, "=") else None)
        op = ((xav_air_id(head(rhs)) if pairp(rhs) else None) if al_equal(head_2, "=") else head_2)
        if (op is None):
            return None
        elif al_truthy(xav_air_op_always_sp_p(op)):
            return True
        elif (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")):
            ok, ins, _e = xav_air_parse_inst(form)
            return (xav_air_inst_is_safepoint_p(ins, fn_eff_map) if al_truthy(ok) else None)
        elif (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt")):
            ok, ins, _e = xav_air_parse_inst(form)
            return (xav_air_term_is_safepoint_p(ins, fn_eff_map) if al_truthy(ok) else None)
        else:
            return None

# Scan a block's raw statements to detect whether any instruction or terminator may reach a GC safepoint under `fn-eff-map`.
def xav_air_eff_scan_stmts(stmts: Any, fn_eff_map: XaiStrSet) -> bool:
    if (not pairp(stmts)):
        return None
    elif al_truthy(xav_air_eff_raw_inst_sp_p(head(stmts), fn_eff_map)):
        return True
    else:
        return xav_air_eff_scan_stmts(tail(stmts), fn_eff_map)

# Scan all `(block ...)` forms of a function to test whether its body contains any direct or transitive safepoint.
def xav_air_eff_scan_blks(blks: Any, fn_eff_map: XaiStrSet) -> bool:
    if (not pairp(blks)):
        return None
    elif (pairp(head(blks)) and
        al_equal(xav_air_id(head(head(blks))), "block") and
        (xav_list_len(head(blks)) >= 4) and
        al_truthy(xav_air_eff_scan_stmts(tail(tail(tail(head(blks)))), fn_eff_map))):
        return True
    else:
        return xav_air_eff_scan_blks(tail(blks), fn_eff_map)

# Skip optional function `(attrs ...)` and check whether an AIR function's body can trigger a safepoint under the current effect map.
def xav_air_eff_fn_body_sp_p(fn_form, fn_eff_map: XaiStrSet) -> bool:
    if (not (pairp(fn_form) and (xav_list_len(fn_form) >= 6))):
        return None
    else:
        body0 = tail(tail(tail(tail(tail(fn_form)))))
        blks = (
            tail(body0)
            if (pairp(body0) and pairp(head(body0)) and al_equal(xav_air_id(head(head(body0))), "attrs"))
            else body0
        )
        return xav_air_eff_scan_blks(blks, fn_eff_map)

# Run one monotone pass marking AIR functions as safepointing whenever their bodies call an already-marked callee or allocating op.
def xav_air_eff_pass(fns: list[Any], fn_eff_map: XaiStrSet, changed: bool):
    if (fns is None):
        return (fn_eff_map, changed)
    else:
        fn_form = head(fns)
        fname = xav_air_id(nth(1, fn_form))
        if ((fname is None) or al_truthy(al_map_get_or(fn_eff_map, fname, None))):
            return xav_air_eff_pass(tail(fns), fn_eff_map, changed)
        elif al_truthy(xav_air_eff_fn_body_sp_p(fn_form, fn_eff_map)):
            return xav_air_eff_pass(tail(fns), map_put(fn_eff_map, fname, True), True)
        else:
            return xav_air_eff_pass(tail(fns), fn_eff_map, changed)

# Compute the transitive safepoint effect closure across all functions in an AIR module so callees cannot lie about `nogc`/purity.
def xav_air_eff_fixpt(fns: list[Any], fn_eff_map: XaiStrSet, iters: int):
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
    return xav_air_verify_mod_opts(mod_form, None)

# Verify a parsed (air-module ...) S-expression; `allow-empty` accepts a well-formed module with zero functions (a
# macro-only source whose dump has no MIR either, so nothing is left unverified) instead of rejecting it.
def xav_air_verify_mod_opts(mod_form, allow_empty: bool):
    if ((not pairp(mod_form)) or
        (not al_equal(xav_air_id(head(mod_form)), "air-module")) or
        (xav_list_len(mod_form) < 2)):
        return (None, "expected (air-module <name> ...)", 0)
    else:
        ok_s, fns, fn_eff0, err_s = xav_air_scan_mod_items(tail(tail(mod_form)), None, {})
        if (ok_s is None):
            return (None, err_s, 0)
        elif ((fns is None) and al_truthy(allow_empty)):
            return (True, "OK", 0)
        elif (fns is None):
            return (None, "air-module contains zero functions", 0)
        else:
            ok_e, fn_eff_map, err_e = xav_air_eff_fixpt(fns, fn_eff0, al_wrap((xav_list_len(fns) + 4)))
            if (ok_e is None):
                return (None, err_e, 0)
            else:
                return xav_air_verify_fns_loop(fns, fn_eff_map, 0)

# Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176, FSGSBASE 177..178, paddb 179).
def xav_amir_check_inst_bounds(ins, fn_name: str, idx: int, local_lbls: XaiStrSet, fn_entries: XaiStrSet):
    if (not pairp(ins)):
        return (fn_name + "@" + str(idx) + ": MIR instruction is not a list")
    else:
        op = head(ins)
        alen = xav_list_len(ins)
        if ((not numberp(op)) or
            (op < 0) or
            (op > 179) or
            al_num_eq(op, 146) or
            al_num_eq(op, 147) or
            al_num_eq(op, 149)):
            return (fn_name + "@" + str(idx) + ": MIR opcode out of range 0..179: " + str(op))
        elif (al_num_eq(op, 177) or al_num_eq(op, 178)):
            if (al_num_eq(alen, 2) and al_truthy(xav_reg_ok_p(nth(1, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid FSGSBASE reg operand in op " + str(op))
        elif (((op >= 164) and (op <= 170)) or al_num_eq(op, 173)):
            if (al_num_eq(alen, 3) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid SIMD reg-reg operand in op " + str(op))
        elif al_num_eq(op, 171):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_i32_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid vpmovsxdq-ym operand in op 171")
        elif (al_num_eq(op, 172) or al_num_eq(op, 174) or al_num_eq(op, 175) or al_num_eq(op, 176)):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid VEX yyy operand in op " + str(op))
        elif (al_num_eq(op, 40) or al_num_eq(op, 42) or al_num_eq(op, 44) or al_num_eq(op, 120)):
            if (not ((al_num_eq(alen, 4) or al_num_eq(alen, 5)) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins))) and
                (al_num_eq(alen, 4) or al_truthy(xav_i32_ok_p(nth(4, ins)))))):
                return (fn_name + "@" + str(idx) + ": invalid SIB load operand in op " + str(op))
            elif al_num_eq(nth(3, ins), 4):
                return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
            else:
                return None
        elif (al_num_eq(op, 41) or al_num_eq(op, 43) or al_num_eq(op, 45)):
            if (not ((al_num_eq(alen, 4) or al_num_eq(alen, 5)) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins))) and
                (al_num_eq(alen, 4) or al_truthy(xav_i32_ok_p(nth(4, ins)))))):
                return (fn_name + "@" + str(idx) + ": invalid SIB store operand in op " + str(op))
            elif al_num_eq(nth(2, ins), 4):
                return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + str(op))
            else:
                return None
        elif al_num_eq(op, 140):
            if (al_num_eq(alen, 3) and
                al_truthy(xav_valid_cc_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid setcc operand in op 140")
        elif al_num_eq(op, 141):
            if (al_num_eq(alen, 2) and al_truthy(xav_reg_ok_p(nth(1, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movzx-rb operand in op 141")
        elif al_num_eq(op, 142):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_i32_ok_p(nth(2, ins))) and
                al_truthy(xav_i32_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid mov-mi64 operand in op 142")
        elif al_num_eq(op, 143):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_i32_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movzx-rm16 operand in op 143")
        elif al_num_eq(op, 144):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_i32_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid mov-mr16 operand in op 144")
        elif al_num_eq(op, 145):
            if (al_num_eq(alen, 4) and
                numberp(nth(1, ins)) and
                (al_num_eq(nth(1, ins), 8) or al_num_eq(nth(1, ins), 16) or al_num_eq(nth(1, ins), 32)) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movsx-rr operand in op 145")
        elif al_num_eq(op, 148):
            if (not (al_num_eq(alen, 6) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins))) and
                numberp(nth(4, ins)) and
                (nth(4, ins) >= 0) and
                (nth(4, ins) <= 3) and
                al_truthy(xav_i32_ok_p(nth(5, ins))))):
                return (fn_name + "@" + str(idx) + ": invalid lea-sib operand in op 148")
            elif al_num_eq(nth(3, ins), 4):
                return (fn_name + "@" + str(idx) + ": forbidden rsp (reg 4) as lea-sib index in op 148")
            else:
                return None
        elif al_num_eq(op, 150):
            if (al_num_eq(alen, 3) and
                al_truthy(xav_i32_ok_p(nth(1, ins))) and
                al_truthy(xav_i32_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid mov-gsi64 operand in op 150")
        elif al_num_eq(op, 151):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_i32_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid movdqu-mx operand in op 151")
        elif (al_num_eq(op, 152) or
            al_num_eq(op, 153) or
            al_num_eq(op, 154) or
            al_num_eq(op, 156) or
            al_num_eq(op, 158) or
            al_num_eq(op, 159) or
            al_num_eq(op, 160) or
            al_num_eq(op, 179)):
            if (al_num_eq(alen, 3) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid SSE/SHA-NI reg-reg operand in op " + str(op))
        elif (al_num_eq(op, 155) or al_num_eq(op, 157)):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                numberp(nth(3, ins)) and
                (nth(3, ins) >= 0) and
                (nth(3, ins) <= 255)):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid SSE/SSSE3 xxi imm8 operand in op " + str(op))
        elif (al_num_eq(op, 161) or al_num_eq(op, 162)):
            if (al_num_eq(alen, 4) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins))) and
                al_truthy(xav_reg_ok_p(nth(3, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid scalar FMA operands")
        elif al_num_eq(op, 163):
            if (al_num_eq(alen, 3) and
                al_truthy(xav_reg_ok_p(nth(1, ins))) and
                al_truthy(xav_reg_ok_p(nth(2, ins)))):
                return None
            else:
                return (fn_name + "@" + str(idx) + ": invalid xor-rr32 operands")
        elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and
            al_num_eq(alen, 3) and
            al_truthy(xav_valid_cc_p(nth(1, ins))) and
            al_truthy(xav_lbl_operand_ok_p(nth(2, ins))) and
            (not (xav_lbl_key(nth(2, ins)) in local_lbls)) and
            (xav_lbl_key(nth(2, ins)) in fn_entries)):
            return None
        else:
            return xav_check_inst_bounds(ins, fn_name, idx, local_lbls, fn_entries)

# Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function.
def xav_amir_check_bounds_loop(insts: list[Any], idx: int, fn_name: str, local_lbls: XaiStrSet, fn_entries: XaiStrSet):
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
    __xar_case_k = op
    if al_equal(__xar_case_k, 140):
        return (0, xav_bit(nth(2, ins)), 0, 0)
    elif al_equal(__xar_case_k, 141):
        b = xav_bit(nth(1, ins))
        return (b, b, 0, 0)
    elif al_equal(__xar_case_k, 142):
        return (xav_bit(nth(1, ins)), 0, 0, 0)
    elif al_equal(__xar_case_k, 143):
        return (xav_bit(nth(2, ins)), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 144):
        return ((xav_bit(nth(1, ins)) | xav_bit(nth(3, ins))), 0, 0, 0)
    elif al_equal(__xar_case_k, 145):
        return (xav_bit(nth(3, ins)), xav_bit(nth(2, ins)), 0, 0)
    elif al_equal(__xar_case_k, 148):
        return ((xav_bit(nth(2, ins)) | xav_bit(nth(3, ins))), xav_bit(nth(1, ins)), 0, 0)
    elif al_equal(__xar_case_k, 150):
        return (0, 0, 0, 0)
    else:
        return xav_inst_rw_masks(ins)

# Memory access classification extending xav-mem-access-info for R5 opcodes 142..144
def xav_amir_mem_info(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 142):
        return (3, nth(1, ins), nth(2, ins), 8)
    elif al_equal(__xar_case_k, 143):
        return (1, nth(2, ins), nth(3, ins), 2)
    elif al_equal(__xar_case_k, 144):
        return (4, nth(1, ins), nth(2, ins), 2)
    else:
        return xav_mem_access_info(ins)

# AIR MIR abstract state (10-element list):
#   0: rsp           (int <= 0, multiple of 8)
#   1: nslots        (int >= 0 from prologue push-i)
#   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
#                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro, 10=running-count frame: prologue
#                     header below meta-ngc, count stores (142 rbp -8 c) before safepoints, see xa-be-x64-gcd;
#                     11=r9-catch-ptr: r9 holds a checked non-null catch-frame pointer from gs:[208];
#                     12=mv-marker-ok: gs:[224]==rsp proven; 13=r11-mv-cnt: r11==gs:[216] while bit 12 set;
#                     14=mv-regs-clean: rdx/rcx/r8 untouched since user call or catch-handler entry)
#   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
#   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
#   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
#   6: raw-slots     (HAMT map of rbp-off -> t|'nfx for raw/uninit or non-fixnum stack slots)
#   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
#   8: aux           (48-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask, bits 32..47 = untag-mask)
#   9: nfx           (16-bit mask of GPRs holding known non-fixnum tagged values: nil=7, pointers, symbols)
#  10: fp-map        (HAMT map of GPR -> entry_rsp-relative i64 offset or 'raw for rbp/rsp-derived pointer copies)
def xav_amir_mk_st(rsp: int, nslots: int, flags: int, amask: int, r12b: int, vk: int, rslots: XaiRslotsMap, soffs: XaiIntIntMap, aux: int, nfx: int, fpm: XaiFpMap) -> list[Any]:
    return [rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux, nfx, fpm]

# Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved/fp maps.
def xav_amir_entry_st() -> list[Any]:
    return xav_amir_mk_st(0, 0, 0, 4096, 0, 1515543125, {}, {}, 0, 0, {})

# Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`.
def xav_amir_hdr_has_p(aux: int, r: int) -> bool:
    return al_bool((not al_num_eq((aux & xav_bit(r)), 0)))

# Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`.
def xav_amir_fx_has_p(aux: int, r: int) -> bool:
    return al_bool((not al_num_eq(((aux >> 16) & xav_bit(r)), 0)))

# Test whether register `r` holds a proven untagged heap-object header pointer (`obj - 5|-2|-1`) in packed provenance mask `aux`.
def xav_amir_untag_has_p(aux: int, r: int) -> bool:
    return al_bool((not al_num_eq(((aux >> 32) & xav_bit(r)), 0)))

# Pack 16-bit header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) masks into one 48-bit `aux` word.
def xav_amir_pack_aux(hdr: int, fx: int, untag: int) -> int:
    return ((hdr & 65535) | (al_wrap(((fx & 65535) << 16)) | al_wrap(((untag & 65535) << 32))))

# Check whether register `r` is a valid tagged heap-object pointer base for header untagging: tagged (1) or any (3)
# kind (raw-classified non-heap words, see xav-amir-raw-load-p, never qualify) and not a stack, nursery or limit
# register, a fresh allocation, a proven fixnum, a loaded header word or an already-untagged header pointer (R2-03).
def xav_amir_tag_ptr_base_p(r: int, vk: int, amask: int, aux: int) -> bool:
    k = xav_vk_get(vk, r)
    return (
        al_bool((not al_num_eq(r, 4))) and
        (
            al_bool((not al_num_eq(r, 5))) and
            (
                al_bool((not al_num_eq(r, 12))) and
                (
                    al_bool((not al_num_eq(r, 13))) and
                    (
                        al_bool(al_num_eq((amask & xav_bit(r)), 0)) and
                        (
                            (al_bool(al_num_eq(k, 1)) or al_bool(al_num_eq(k, 3))) and
                            (
                                al_bool((not al_truthy(xav_amir_hdr_has_p(aux, r)))) and
                                (
                                    al_bool((not al_truthy(xav_amir_untag_has_p(aux, r)))) and
                                    al_bool((not al_truthy(xav_amir_fx_has_p(aux, r))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Update packed header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering.
def xav_amir_step_aux(ins: list[Any], prev_ins, prev_aux: int, aux: int, vk: int, amask: int, wmask: int) -> int:
    op = head(ins)
    notw = ((wmask ^ 65535) & 65535)
    h0 = (aux & notw)
    fx0 = ((aux >> 16) & notw)
    u0 = ((aux >> 32) & notw)
    h1 = ((h0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 2) and
        (al_num_eq(nth(3, ins), -5) or al_num_eq(nth(3, ins), -2) or al_num_eq(nth(3, ins), -1)) and
        al_truthy(xav_amir_tag_ptr_base_p(nth(2, ins), vk, amask, aux))) else ((h0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 2) and
        al_num_eq(nth(3, ins), 0) and
        al_truthy(xav_amir_untag_has_p(aux, nth(2, ins)))) else ((h0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 1) and al_truthy(xav_amir_hdr_has_p(aux, nth(2, ins)))) else h0)))
    u1 = ((u0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 11) and
        (al_num_eq(nth(2, ins), -5) or al_num_eq(nth(2, ins), -2) or al_num_eq(nth(2, ins), -1)) and
        al_truthy(xav_amir_tag_ptr_base_p(nth(1, ins), vk, amask, aux))) else ((u0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 12) and
        (al_num_eq(nth(2, ins), 5) or al_num_eq(nth(2, ins), 2) or al_num_eq(nth(2, ins), 1)) and
        al_truthy(xav_amir_tag_ptr_base_p(nth(1, ins), vk, amask, aux))) else ((u0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 14) and
        (al_num_eq(nth(3, ins), -5) or al_num_eq(nth(3, ins), -2) or al_num_eq(nth(3, ins), -1)) and
        al_truthy(xav_amir_tag_ptr_base_p(nth(2, ins), vk, amask, aux))) else ((u0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 1) and al_truthy(xav_amir_untag_has_p(aux, nth(2, ins)))) else u0))))
    fx1 = ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 34) and al_num_eq(nth(2, ins), 3)) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 4) and al_equal((nth(2, ins) % 8), 0)) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 31) and al_num_eq((nth(2, ins) & 7), 0)) else ((fx0 | xav_bit(nth(1, ins))) if ((al_num_eq(op, 24) or al_num_eq(op, 27) or al_num_eq(op, 163)) and
        al_num_eq(nth(1, ins), nth(2, ins))) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 77) and al_equal(nth(3, ins), 8)) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 1) and al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 37) and
        (al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) or
            al_truthy(xav_amir_fx_has_p(aux, nth(2, ins))))) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 26) and
        (al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) or
            al_truthy(xav_amir_fx_has_p(aux, nth(2, ins))))) else ((fx0 | xav_bit(nth(1, ins))) if ((al_num_eq(op, 23) or al_num_eq(op, 24) or al_num_eq(op, 25) or al_num_eq(op, 27)) and
        al_truthy(xav_amir_fx_has_p(aux, nth(1, ins))) and
        al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if ((al_num_eq(op, 11) or al_num_eq(op, 12)) and
        al_num_eq((nth(2, ins) & 7), 0) and
        al_truthy(xav_amir_fx_has_p(aux, nth(1, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 14) and
        al_num_eq((nth(3, ins) & 7), 0) and
        al_truthy(xav_amir_fx_has_p(aux, nth(2, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 12) and
        al_num_eq(nth(2, ins), 8) and
        (not (prev_ins is None)) and
        al_num_eq(head(prev_ins), 35) and
        al_num_eq(nth(1, prev_ins), nth(1, ins)) and
        al_num_eq(nth(2, prev_ins), 8) and
        al_truthy(xav_amir_hdr_has_p(prev_aux, nth(1, ins)))) else ((fx0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 14) and
        al_num_eq(nth(3, ins), -8) and
        (not (prev_ins is None)) and
        al_num_eq(head(prev_ins), 35) and
        al_num_eq(nth(1, prev_ins), nth(2, ins)) and
        al_num_eq(nth(2, prev_ins), 8) and
        al_truthy(xav_amir_hdr_has_p(prev_aux, nth(2, ins)))) else fx0)))))))))))))
    return xav_amir_pack_aux(h1, fx1, u1)

# Proven-fixnum provenance through the frame: an 8-byte `mov-rm` reload of an aligned slot tagged 'fx (last written
# with a proven fixnum, see the AIR mov-mr rule) sets the destination's `fx` bit in packed provenance mask `aux`.
def xav_amir_fx_slot_load(aux: int, ins: list[Any], rsp: int, framed: bool, rslots: XaiRslotsMap, fpm: XaiFpMap) -> int:
    if ((not al_truthy(framed)) or (not al_num_eq(head(ins), 2)) or al_num_eq(al_len(rslots), 0)):
        return aux
    else:
        be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)
        if (not numberp(be)):
            return aux
        else:
            roff = al_wrap((al_wrap((be + nth(3, ins))) + 8))
            if (al_num_eq((roff & 7), 0) and al_eq(rslots.get(roff), sym("fx"))):
                return (aux | al_wrap((xav_bit(nth(1, ins)) << 16)))
            else:
                return aux

# Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags.
def xav_amir_cs_saved_bit(r: int) -> int:
    __xar_case_k = r
    if al_equal(__xar_case_k, 3):
        return 8
    elif al_equal(__xar_case_k, 14):
        return 16
    elif al_equal(__xar_case_k, 15):
        return 32
    else:
        return 0

# Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags.
def xav_amir_cs_dirty_bit(r: int) -> int:
    __xar_case_k = r
    if al_equal(__xar_case_k, 3):
        return 64
    elif al_equal(__xar_case_k, 14):
        return 128
    elif al_equal(__xar_case_k, 15):
        return 256
    else:
        return 0

# AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!)
def xav_amir_is_gc_slot_p(framed: bool, has_pushi: bool, nslots: int, off: int) -> bool:
    return (
        (
            (
                al_bool((nslots > 0)) and
                (al_bool((off <= -16)) and al_bool((off >= al_wrap((-8 * al_wrap((nslots + 1)))))))
            )
            if al_truthy(has_pushi)
            else None
        )
        if al_truthy(framed)
        else None
    )

# Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data.
def xav_amir_taint_gc_range(lo: int, hi: int, gc_lo: int, rslots: XaiRslotsMap) -> XaiRslotsMap:
    alo = (lo if (lo > gc_lo) else gc_lo)
    ahi = (hi if (hi < -8) else -8)
    if (alo >= ahi):
        return rslots
    else:
        return xav_taint_gc_loop(xav_align_down_8(alo), xav_align_down_8(al_wrap((ahi - 1))), rslots)

# Clip an AIR stack store span [lo, hi) below the frame header (-8) and apply coverage-aware raw tainting at any depth
# (no floor: a raw spill far below the GC window must not leave a stale clean tag that a later 8-byte reload trusts).
def xav_amir_taint_store_range(lo: int, hi: int, rslots: XaiRslotsMap) -> XaiRslotsMap:
    ahi = (hi if (hi < -8) else -8)
    if (lo >= ahi):
        return rslots
    else:
        return xav_taint_store_loop(xav_align_down_8(lo), xav_align_down_8(al_wrap((ahi - 1))), lo, hi, rslots)

# Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
def xav_amir_rslots_has_gc_loop(ks: XaiIntList, rslots: XaiRslotsMap, framed: bool, has_pushi: bool, nslots: int) -> bool:
    if (ks is None):
        return None
    elif ((not al_eq(rslots.get(head(ks)), sym("nfx"))) and
        (not al_eq(rslots.get(head(ks)), sym("fx"))) and
        al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nslots, head(ks)))):
        return True
    else:
        return xav_amir_rslots_has_gc_loop(tail(ks), rslots, framed, has_pushi, nslots)

# Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint.
def xav_amir_rslots_has_gc_p(rslots: XaiRslotsMap, framed: bool, has_pushi: bool, nslots: int) -> bool:
    if ((not al_truthy(framed)) or
        (not al_truthy(has_pushi)) or
        (nslots <= 0) or
        al_num_eq(al_len(rslots), 0)):
        return None
    else:
        return xav_amir_rslots_has_gc_loop(map_keys(rslots), rslots, framed, has_pushi, nslots)

# Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register.
def xav_amir_soffs_overlap_p(ks: XaiIntList, soffs: XaiIntIntMap, lo: int, hi: int) -> bool:
    return xav_list_any_p((lambda k: (lambda off: (al_bool((lo < al_wrap((off + 8)))) and al_bool((hi > off))))(soffs.get(k))), ks)

# True if any saved callee-saved slot [rbp+off..off+8) lies below nrsp (i.e. off < nrsp + 8).
def xav_amir_soffs_popped_p(ks: XaiIntList, soffs: XaiIntIntMap, nrsp_rbp: int) -> bool:
    return xav_list_any_p((lambda k: al_bool((soffs.get(k) < nrsp_rbp))), ks)

# Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps.
def xav_amir_soffs_eq_loop(ks: XaiIntList, a: XaiIntIntMap, b: XaiIntIntMap) -> bool:
    return xav_list_all_p((lambda k: (al_bool((k in b)) and al_bool(al_num_eq(a.get(k), b.get(k))))), ks)

# Return true when two callee-saved register offset maps have identical entries.
def xav_amir_soffs_eq_p(a: XaiIntIntMap, b: XaiIntIntMap) -> bool:
    return (xav_amir_soffs_eq_loop(map_keys(a), a, b) if al_num_eq(al_len(a), al_len(b)) else None)

# Check structural equality of two 11-field AIR MIR abstract states to detect worklist fixed-point convergence.
def xav_amir_st_eq_p(s1: list[Any], s2: list[Any]) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            al_equal(nth(10, s1), nth(10, s2))
                                            if al_truthy(xav_amir_soffs_eq_p(nth(7, s1), nth(7, s2)))
                                            else None
                                        )
                                        if al_equal(nth(6, s1), nth(6, s2))
                                        else None
                                    )
                                    if al_num_eq(nth(9, s1), nth(9, s2))
                                    else None
                                )
                                if al_num_eq(nth(8, s1), nth(8, s2))
                                else None
                            )
                            if al_num_eq(nth(5, s1), nth(5, s2))
                            else None
                        )
                        if al_num_eq(nth(4, s1), nth(4, s2))
                        else None
                    )
                    if al_num_eq(nth(3, s1), nth(3, s2))
                    else None
                )
                if al_num_eq(nth(2, s1), nth(2, s2))
                else None
            )
            if al_num_eq(nth(1, s1), nth(1, s2))
            else None
        )
        if al_num_eq(nth(0, s1), nth(0, s2))
        else None
    )

# Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots MUST match!
def xav_amir_st_merge(old: list[Any], new: list[Any], fn_name: str, blk: int) -> tuple[bool, Any]:
    rsp1 = nth(0, old)
    rsp2 = nth(0, new)
    ns1 = nth(1, old)
    ns2 = nth(1, new)
    fl1 = nth(2, old)
    fl2 = nth(2, new)
    if (not al_num_eq(rsp1, rsp2)):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR stack depth mismatch at merge (" + str(rsp1) + " vs " + str(rsp2) + ")"))
    elif (not al_num_eq((fl1 & 1087), (fl2 & 1087))):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR frame state mismatch at merge (" + str((fl1 & 1087)) + " vs " + str((fl2 & 1087)) + ")"))
    elif (al_truthy(xav_flag_p(fl1, 2)) and
        (not al_num_eq(ns1, ns2)) and
        (not al_truthy(xav_flag_p(fl1, 1024)))):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR nslots mismatch at merge (" + str(ns1) + " vs " + str(ns2) + ")"))
    elif (not al_truthy(xav_amir_soffs_eq_p(nth(7, old), nth(7, new)))):
        return (None, (fn_name + " blk#" + str(blk) + ": MIR saved-root slot offsets mismatch at merge"))
    else:
        struct_fl = (fl1 & 1087)
        dirty_fl = ((fl1 | fl2) & 448)
        pro_fl = ((fl1 & fl2) & 31232)
        mfl = ((struct_fl | (dirty_fl | pro_fl)) | al_wrap(((xav_hi(fl1) if (xav_hi(fl1) > xav_hi(fl2)) else xav_hi(fl2)) << 16)))
        return (True, xav_amir_mk_st(rsp1, (ns2 if (ns2 < ns1) else ns1), mfl, (nth(3, old) & nth(3, new)), (nth(4, old) & nth(4, new)), xav_vk_join(nth(5, old), nth(5, new)), xav_rslots_merge(nth(6, old), nth(6, new)), nth(7, old), (nth(8, old) & nth(8, new)), (nth(9, old) | nth(9, new)), xav_fpm_merge(nth(10, old), nth(10, new))))

# Running-count AIR frames (xa-be-x64-gcd, flag bit 1024): mark the slots of rbp-offset range [lo, hi) below the
# active GC window (slots start at -16) and no deeper than -408 as 'uninit, freshly reserved or left unscanned across
# a GC-capable call; with KEEP-RAW, slots known raw stay raw.
def xav_amir_uninit_below_window(lo, hi, nslots, rslots, keep_raw):
    top = (al_wrap((-8 * al_wrap((nslots + 1)))) if (nslots > 0) else -8)
    h = (hi if (hi < top) else top)
    l = (lo if (lo > -408) else -408)
    if (l >= h):
        return rslots
    else:
        return xav_uninit_range_loop(xav_align_down_8(al_wrap((h - 1))), (al_wrap((l + 7)) & -8), rslots, keep_raw)

# True when the rbp-offset byte range [lo, lo+w) overlaps a GC slot of an n-slot AIR frame (slot i at -16-8i)
# marked 'uninit: never written since reserved, or left unscanned across a GC-capable call.
def xav_amir_uninit_gc_read_p(rslots, lo, w, n):
    s = xav_align_down_8(lo)
    if (s >= al_wrap((lo + w))):
        return None
    elif ((s <= -16) and (s >= al_wrap((-8 * al_wrap((n + 1))))) and al_eq(rslots.get(s), sym("uninit"))):
        return True
    else:
        return xav_amir_uninit_gc_read_p(rslots, al_wrap((s + 8)), al_wrap((w - al_wrap((al_wrap((s + 8)) - lo)))), n)

# AIR GC-root window check at a GC call: a raw-tagged slot below HI (scanned on some path) or an 'uninit slot below
# LO (scanned on every path) holds a value the GC must not see.
def xav_amir_rslots_bad_loop(ks, rslots, framed, has_pushi, lo, hi):
    if (ks is None):
        return None
    elif al_truthy((
        lambda v:
            (None if (al_eq(v, sym("nfx")) or al_eq(v, sym("fx"))) else (xav_amir_is_gc_slot_p(framed, has_pushi, lo, head(ks)) if al_eq(v, sym("uninit")) else xav_amir_is_gc_slot_p(framed, has_pushi, hi, head(ks))))
    )(rslots.get(head(ks)))):
        return True
    else:
        return xav_amir_rslots_bad_loop(tail(ks), rslots, framed, has_pushi, lo, hi)

# True when an AIR GC call would scan a bad slot (see xav-amir-rslots-bad-loop); HI below LO counts as LO.
def xav_amir_rslots_bad_p(rslots, framed, has_pushi, lo, hi):
    h = (hi if (hi > lo) else lo)
    if ((not al_truthy(framed)) or
        (not al_truthy(has_pushi)) or
        (h <= 0) or
        al_num_eq(al_len(rslots), 0)):
        return None
    else:
        return xav_amir_rslots_bad_loop(map_keys(rslots), rslots, framed, has_pushi, lo, h)

# AIR running GC slot count store (142 rbp -8 c): only in a running-count frame body (bit 1024, prologue done), never
# below its saved callee roots, within the allocated stack, and never covering a raw/uninit slot (all slots below the
# new count must hold GC-safe values).
def xav_amir_count_store(ins, st, fn_name, idx):
    c = nth(3, ins)
    rsp = nth(0, st)
    flags = nth(2, st)
    soffs = nth(7, st)
    framed = xav_flag_p(flags, 1)
    has_pushi = xav_flag_p(flags, 2)
    if (not (al_truthy(framed) and
        al_truthy(has_pushi) and
        al_truthy(xav_flag_p(flags, 1024)) and
        (not al_truthy(xav_flag_p(flags, 512))))):
        return (None, st, (fn_name + "@" + str(idx) + ": GC slot count store outside a running-count frame body"))
    elif (c < al_len(soffs)):
        return (None, st, (fn_name + "@" + str(idx) + ": GC slot count " + str(c) + " below the saved callee roots"))
    elif (c > 50):
        return (None, st, (fn_name + "@" + str(idx) + ": GC slot count " + str(c) + " above the running-count limit 50"))
    elif (rsp > al_wrap((-8 * al_wrap((c + 2))))):
        return (None, st, (fn_name + "@" + str(idx) + ": GC slot count " + str(c) + " exceeds allocated stack rsp=" + str(rsp)))
    elif al_truthy(xav_amir_rslots_has_gc_p(nth(6, st), framed, has_pushi, c)):
        return (None, st, (fn_name + "@" + str(idx) + ": GC slot count " + str(c) + " covers a raw/uninit slot"))
    else:
        return (True, xav_amir_mk_st(rsp, c, xav_hi_set(flags, c), nth(3, st), nth(4, st), nth(5, st), nth(6, st), soffs, nth(8, st), nth(9, st), nth(10, st)), None)

# Thread-context words that hold Alien values: aligned 8-byte slots in the GC-scanned mv-roots (232..263), root-stash
# (65480) and JEV/parse cache (69744..69799) regions plus the extra-args buffer (512..8703). Every unaligned offset
# and every other gs: word (TC base, nursery/old-space bounds, stack limit, catch chain, MV count/marker, JIT root
# table pointers, sandbox state, counters) is a raw machine word (R2-03).
def xav_tc_value_off_p(off: int) -> bool:
    return (
        al_bool(al_num_eq((off & 7), 0)) and
        (
            (al_bool((off >= 232)) and al_bool((off < 264))) or
            (
                (al_bool((off >= 512)) and al_bool((off < 8704))) or
                (
                    (al_bool((off >= 65480)) and al_bool((off < 65488))) or
                    (al_bool((off >= 69744)) and al_bool((off < 69800)))
                )
            )
        )
    )

# True when an AIR MIR load leaves a word that is never an Alien value in its destination, which must then be raw (2)
# rather than "any" (3), so it can neither enter a GC root nor serve as a header-untag base (R2-03): a frame header or
# caller-frame word (the [rbp-8] slot count, saved rbp, return address, anything above, an unaligned frame word, or any
# unframed rbp/rsp/fp-copy stack load), a frame slot still marked 'uninit since `sub rsp` reserved it (`rc-frame` nil:
# outside running-count frames, where 'uninit only ever means never written; a running-count frame also marks slots
# left unscanned across a GC call 'uninit, and the compiler legitimately keeps fixnums there), a loaded heap-object
# header word (`aux1`: provenance after the load), or a thread-context word outside xav-tc-value-off-p, the TC base
# gs:[0] and unaligned offsets included. Covers mov-rm (2), mov-rgs (70), SIB loads (44) and lock xadd / xchg / cmpxchg
# (72..74) on the frame. A load through any other raw base stays "any": the backend addresses heap fields through raw
# `lea r, [obj + off - tag]` pointers.
def xav_amir_raw_load_p(ins: list[Any], rsp: int, framed: bool, rc_frame: bool, rslots: XaiRslotsMap, aux1: int, fpm: XaiFpMap) -> bool:
    op = head(ins)
    if al_num_eq(op, 70):
        return al_bool((not al_truthy(xav_tc_value_off_p(nth(2, ins)))))
    elif al_num_eq(op, 2):
        base = nth(2, ins)
        off = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if al_eq(be, sym("raw")):
            return True
        elif (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (
                al_bool((not al_num_eq((roff & 7), 0))) or
                (
                    al_bool((roff > -16)) or
                    (al_bool((not al_truthy(rc_frame))) and al_eq(rslots.get(roff), sym("uninit")))
                )
            )
        elif numberp(be):
            return True
        else:
            return xav_amir_hdr_has_p(aux1, nth(1, ins))
    elif al_num_eq(op, 44):
        return al_bool((not (xav_fp_base_ea(nth(2, ins), rsp, framed, fpm) is None)))
    elif (al_num_eq(op, 72) or al_num_eq(op, 73) or al_num_eq(op, 74)):
        return al_bool((not (xav_fp_base_ea(nth(1, ins), rsp, framed, fpm) is None)))
    else:
        return None

# Runtime helpers proven to always return a tagged 61-bit fixnum (low 3 bits == 0, never nil, pointer, or BigInt),
# so AIR MIR sets `aux.fx` on `rax` after calling them (allowing `imul` by an odd immediate to stay tagged).
def xav_rt_fx_ret_p(tgt) -> bool:
    return (
        stringp(tgt) and
        (
            al_equal(tgt, "rt_b_len") or
            (
                al_equal(tgt, "rt_b_length") or
                (
                    al_equal(tgt, "rt_b_string_length") or
                    (
                        al_equal(tgt, "rt_b_vec_len") or
                        (
                            al_equal(tgt, "rt_b_map_len") or
                            (
                                al_equal(tgt, "rt_b_pvec_len") or
                                (
                                    al_equal(tgt, "rt_b_slice_len") or
                                    (
                                        al_equal(tgt, "rt_b_f64_vec_len") or
                                        (
                                            al_equal(tgt, "rt_b_i64_vec_len") or
                                            (
                                                al_equal(tgt, "rt_b_f32_vec_len") or
                                                (
                                                    al_equal(tgt, "rt_b_i32_vec_len") or
                                                    (
                                                        al_equal(tgt, "rt_b_u8_vec_len") or
                                                        (
                                                            al_equal(tgt, "rt_b_char_code_at") or
                                                            (
                                                                al_equal(tgt, "rt_b_slice_ref") or
                                                                (
                                                                    al_equal(tgt, "rt_b_u8_vec_ref") or
                                                                    (
                                                                        al_equal(tgt, "rt_b_i32_vec_ref") or
                                                                        (
                                                                            al_equal(tgt, "rt_b_fx_add") or
                                                                            (
                                                                                al_equal(tgt, "rt_b_fx_sub") or
                                                                                (
                                                                                    al_equal(tgt, "rt_b_fx_mul") or
                                                                                    (
                                                                                        al_equal(tgt, "rt_b_fx_div") or
                                                                                        (
                                                                                            al_equal(tgt, "rt_b_fx_mod") or
                                                                                            (
                                                                                                al_equal(tgt, "rt_b_fxand") or
                                                                                                (
                                                                                                    al_equal(tgt, "rt_b_fxor") or
                                                                                                    (al_equal(tgt, "rt_b_fxxor") or (al_equal(tgt, "rt_b_fxshl") or al_equal(tgt, "rt_b_fxshr")))
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Destination register of an xav-amir-raw-load-p load: cmpxchg (74) leaves the old value in rax.
def xav_amir_load_dst(ins: list[Any]) -> int:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 74):
        return 0
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73):
        return nth(3, ins)
    else:
        return nth(1, ins)

# Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
def xav_amir_update_vkind(ins: list[Any], prev_ins, prev_vk: int, prev_aux: int, prev_nfx: int, rsp: int, framed: bool, has_pushi: bool, nslots: int, amask: int, aux: int, vk: int, rslots: XaiRslotsMap, nfx: int, code_lbls: XaiStrSet, fpm: XaiFpMap):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 140):
        d = nth(2, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 145):
        d = nth(2, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 142):
        base = nth(1, ins)
        off = nth(2, ins)
        imm = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            if (al_num_eq((roff & 7), 0) and (roff <= -16)):
                if al_equal(imm, 7):
                    return (vk, map_put(rslots, roff, sym("nfx")), nfx)
                elif al_equal((imm % 8), 0):
                    return (vk, map_put(rslots, roff, sym("fx")), nfx)
                else:
                    return (vk, map_put(rslots, roff, True), nfx)
            else:
                return (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 144):
        base = nth(1, ins)
        off = nth(2, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 2)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 148):
        dst = nth(1, ins)
        base = nth(2, ins)
        idx = nth(3, ins)
        disp = nth(5, ins)
        bk = xav_vk_get(vk, base)
        ik = xav_vk_get(vk, idx)
        k = (2 if (al_num_eq(bk, 2) or
            al_num_eq(ik, 2) or
            al_truthy(xav_nfx_p(nfx, base)) or
            al_truthy(xav_nfx_p(nfx, idx)) or
            (not al_num_eq((disp & 7), 0))) else (1 if (al_num_eq(bk, 1) and al_num_eq(ik, 1)) else 3))
        return (xav_vk_set(vk, dst, k), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 150):
        return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 177):
        d = nth(1, ins)
        return (xav_vk_set(vk, d, 2), rslots, xav_nfx_clr(nfx, d))
    elif al_equal(__xar_case_k, 12):
        dst = nth(1, ins)
        imm = nth(2, ins)
        if (al_num_eq(imm, 8) and
            (not (prev_ins is None)) and
            al_num_eq(head(prev_ins), 35) and
            al_num_eq(nth(1, prev_ins), dst) and
            al_num_eq(nth(2, prev_ins), 8) and
            al_truthy(xav_amir_hdr_has_p(prev_aux, dst))):
            return (xav_vk_set(vk, dst, 1), rslots, xav_nfx_clr(nfx, dst))
        else:
            return xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
    elif al_equal(__xar_case_k, 37):
        d = nth(1, ins)
        s = nth(2, ins)
        is_fx_prod = al_or(xav_amir_fx_has_p(aux, d), lambda: xav_amir_fx_has_p(aux, s))
        if al_truthy(is_fx_prod):
            return (xav_vk_set(vk, d, 1), rslots, xav_nfx_clr(nfx, d))
        else:
            return xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
    elif al_equal(__xar_case_k, 11):
        dst = nth(1, ins)
        imm = nth(2, ins)
        if ((not al_num_eq((amask & xav_bit(dst)), 0)) and (imm >= 1) and (imm <= 6)):
            return (xav_vk_set(vk, dst, 1), rslots, xav_nfx_set(nfx, dst))
        else:
            return xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
    elif al_equal(__xar_case_k, 14):
        dst = nth(1, ins)
        base = nth(2, ins)
        disp = nth(3, ins)
        if ((not al_num_eq((amask & xav_bit(base)), 0)) and (not al_num_eq((disp & 7), 0))):
            return (xav_vk_set(vk, dst, 1), rslots, xav_nfx_set(nfx, dst))
        elif (al_num_eq(disp, -8) and
            (not (prev_ins is None)) and
            al_num_eq(head(prev_ins), 35) and
            al_num_eq(nth(1, prev_ins), base) and
            al_num_eq(nth(2, prev_ins), 8) and
            al_truthy(xav_amir_hdr_has_p(prev_aux, base))):
            return (xav_vk_set(vk, dst, 1), rslots, xav_nfx_clr(nfx, dst))
        else:
            return xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)
    elif al_equal(__xar_case_k, 2):
        dst = nth(1, ins)
        base = nth(2, ins)
        off = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if al_eq(be, sym("raw")):
            return (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
        elif (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (xav_vk_set(vk, dst, xav_frame_load_kind(roff, -16, rslots, xav_amir_is_gc_slot_p(framed, has_pushi, nslots, roff))), rslots, xav_nfx_put(nfx, dst, (al_bool(al_num_eq((roff & 7), 0)) and al_eq(rslots.get(roff), sym("nfx")))))
        elif numberp(be):
            return (xav_vk_set(vk, dst, 2), rslots, xav_nfx_clr(nfx, dst))
        else:
            return (xav_vk_set(vk, dst, 3), rslots, xav_nfx_clr(nfx, dst))
    elif al_equal(__xar_case_k, 3):
        base = nth(1, ins)
        off = nth(2, ins)
        src = nth(3, ins)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            if (al_num_eq((roff & 7), 0) and (roff <= -16)):
                sk = xav_vk_get(vk, src)
                if (al_num_eq(sk, 1) and al_truthy(xav_amir_fx_has_p(aux, src))):
                    return (vk, map_put(rslots, roff, sym("fx")), nfx)
                elif (al_num_eq(sk, 2) or al_num_eq(sk, 0)):
                    return (vk, map_put(rslots, roff, True), nfx)
                elif al_truthy(xav_nfx_p(nfx, src)):
                    return (vk, map_put(rslots, roff, sym("nfx")), nfx)
                else:
                    return (vk, (map_del(rslots, roff) if (roff in rslots) else rslots), nfx)
            else:
                return (vk, xav_amir_taint_store_range(roff, al_wrap((roff + 8)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136):
        base = nth(1, ins)
        off = nth(2, ins)
        width = (4 if al_num_eq(op, 136) else 1)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (vk, xav_amir_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        base = nth(1, ins)
        off = nth(2, ins)
        d = (0 if al_num_eq(op, 74) else nth(3, ins))
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        fp = (numberp(be) if al_truthy(framed) else None)
        roff = (al_wrap((al_wrap((be + off)) + 8)) if al_truthy(fp) else 0)
        dk = (2 if al_eq(be, sym("raw")) else (xav_frame_load_kind(roff, -16, rslots, xav_amir_is_gc_slot_p(framed, has_pushi, nslots, roff)) if al_truthy(fp) else (2 if numberp(be) else 3)))
        dnfx = (
            (al_bool(al_num_eq((roff & 7), 0)) and al_eq(rslots.get(roff), sym("nfx")))
            if al_truthy(fp)
            else None
        )
        nrslots = (xav_amir_taint_store_range(roff, al_wrap((roff + 8)), rslots) if al_truthy(fp) else rslots)
        return (xav_vk_set(vk, d, dk), nrslots, xav_nfx_put(nfx, d, dnfx))
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        base = nth(1, ins)
        off = nth(2, ins)
        width = (lambda __xar_k: (4 if al_equal(__xar_k, 115) else (8 if al_equal(__xar_k, 96) else (16 if al_equal(__xar_k, 98) or al_equal(__xar_k, 151) else 32))))(op)
        be = xav_fp_base_ea(base, rsp, framed, fpm)
        if (al_truthy(framed) and numberp(be)):
            roff = al_wrap((al_wrap((be + off)) + 8))
            return (vk, xav_amir_taint_store_range(roff, al_wrap((roff + width)), rslots), nfx)
        else:
            return (vk, rslots, nfx)
    else:
        return xav_update_vkind(ins, prev_ins, prev_vk, prev_nfx, rsp, framed, nslots, vk, rslots, None, nfx, code_lbls, fpm)

# Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
def xav_amir_step_inst(ins: list[Any], prev_ins, prev_vk: int, prev_aux: int, prev_nfx: int, st: list[Any], fn_name: str, idx: int, meta_ngc, is_jtbl_last: bool, l2b: XaiStrIntMap, rt_tbls: list[Any], code_lbls: XaiStrSet):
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
    nfx = nth(9, st)
    fpm = nth(10, st)
    framed = xav_flag_p(flags, 1)
    has_pushi = xav_flag_p(flags, 2)
    rbp_saved = xav_flag_p(flags, 4)
    in_gc_pro = xav_flag_p(flags, 512)
    strict_noalloc = nth(0, rt_tbls)
    _rmask, wmask, _xrm, _xwm = xav_amir_rw_masks(ins)
    mkind, base, disp, width = xav_amir_mem_info(ins)
    is_wr = (al_bool(al_num_eq(mkind, 3)) or (al_bool(al_num_eq(mkind, 4)) or al_bool(al_num_eq(mkind, 5))))
    is_flt = al_bool(al_num_eq(mkind, 5))
    is_sib_wr = al_bool(al_num_eq(mkind, 7))
    is_bd = (al_bool((mkind >= 1)) and al_bool((mkind <= 5)))
    rbp_off = (disp if al_num_eq(base, 5) else al_wrap((al_wrap((rsp + 8)) + disp)))
    rbp_end = al_wrap((rbp_off + width))
    gc_lo = al_wrap((-8 * al_wrap((nslots + 1))))
    nhi = (xav_hi(flags) if (xav_hi(flags) > nslots) else nslots)
    gc_hi = al_wrap((-8 * al_wrap((nhi + 1))))
    is_uncounted_cs_save = (
        (
            (
                al_bool(al_num_eq(nslots, 0)) and
                (
                    al_bool(al_num_eq(op, 3)) and
                    (
                        al_bool(al_num_eq(base, 5)) and
                        (
                            al_bool((not al_num_eq(xav_amir_cs_saved_bit(nth(3, ins)), 0))) and
                            (
                                al_bool((not al_truthy(xav_flag_p(flags, xav_amir_cs_saved_bit(nth(3, ins)))))) and
                                al_bool((not al_truthy(xav_flag_p(flags, xav_amir_cs_dirty_bit(nth(3, ins))))))
                            )
                        )
                    )
                )
            )
            if al_truthy(has_pushi)
            else None
        )
        if al_truthy(framed)
        else None
    )
    if (al_num_eq(op, 142) and al_eq(nth(1, ins), 5) and al_eq(nth(2, ins), -8)):
        return xav_amir_count_store(ins, st, fn_name, idx)
    elif (al_truthy(xav_flag_p(flags, 1024)) and
        al_truthy(framed) and
        (al_num_eq(mkind, 1) or
            al_num_eq(mkind, 2) or
            al_num_eq(op, 72) or
            al_num_eq(op, 73) or
            al_num_eq(op, 74)) and
        al_truthy((
            lambda be:
                (
                    (
                        xav_amir_uninit_gc_read_p(rslots, al_wrap((al_wrap((be + disp)) + 8)), width, meta_ngc)
                        if (meta_ngc > 0)
                        else None
                    )
                    if numberp(be)
                    else None
                )
        )(xav_fp_base_ea(base, rsp, framed, fpm)))):
        return (None, st, (fn_name + "@" + str(idx) + ": read of a GC slot never written or left unscanned across a GC call"))
    elif (al_truthy(xav_flag_p(flags, 1024)) and
        al_truthy(framed) and
        al_num_eq(op, 19) and
        (meta_ngc > 0) and
        al_truthy(xav_amir_uninit_gc_read_p(rslots, al_wrap((rsp + 8)), 8, meta_ngc))):
        return (None, st, (fn_name + "@" + str(idx) + ": read of a GC slot never written or left unscanned across a GC call"))
    elif (al_truthy(xav_flag_p(flags, 1024)) and
        al_truthy(framed) and
        al_num_eq(op, 14) and
        (meta_ngc > 0) and
        al_truthy((
            lambda be:
                (
                    (
                        lambda loff:
                            (
                                al_bool((loff <= -16)) and
                                (al_bool((loff >= al_wrap((-8 * al_wrap((meta_ngc + 1)))))) and al_bool((loff < gc_lo)))
                            )
                    )(al_wrap((al_wrap((be + nth(3, ins))) + 8)))
                    if numberp(be)
                    else None
                )
        )(xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)))):
        be = xav_fp_base_ea(nth(2, ins), rsp, framed, fpm)
        loff = al_wrap((al_wrap((be + nth(3, ins))) + 8))
        return (None, st, (fn_name + "@" + str(idx) + ": address of GC slot [rbp" + str(loff) + "] escapes outside the counted window (nslots=" + str(nslots) + ")"))
    elif (al_truthy(is_sib_wr) and (al_num_eq(base, 5) or al_num_eq(base, 4))):
        return (None, st, (fn_name + "@" + str(idx) + ": forbidden SIB store via " + xav_reg_name(base)))
    elif (al_truthy(is_bd) and (not al_truthy(framed)) and al_num_eq(base, 4) and (disp < 0)):
        return (None, st, (fn_name + "@" + str(idx) + ": unframed access [rsp+" + str(disp) + "] below rsp"))
    elif (al_truthy(is_bd) and
        (not al_truthy(framed)) and
        al_truthy(is_wr) and
        al_num_eq(base, 4) and
        al_truthy((
            al_bool((al_wrap((al_wrap((rsp + disp)) + width)) > -8))
            if al_truthy(rbp_saved)
            else al_bool((al_wrap((al_wrap((rsp + disp)) + width)) > 0))
        ))):
        return (None, st, (fn_name + "@" + str(idx) + ": unframed write overlaps saved rbp/caller frame"))
    elif (al_truthy(is_bd) and (not al_truthy(framed)) and al_truthy(is_wr) and al_num_eq(base, 5)):
        return (None, st, (fn_name + "@" + str(idx) + ": unframed write through caller [rbp+" + str(disp) + "]"))
    elif (al_truthy(is_bd) and
        al_truthy(framed) and
        (al_num_eq(base, 5) or al_num_eq(base, 4)) and
        (rbp_off < al_wrap((rsp + 8)))):
        return (None, st, (fn_name + "@" + str(idx) + ": frame access below current rsp"))
    elif (al_truthy(is_bd) and
        al_truthy(framed) and
        al_truthy(is_wr) and
        (al_num_eq(base, 5) or al_num_eq(base, 4)) and
        (rbp_end > -8)):
        return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)"))
    elif (al_truthy(is_bd) and
        al_truthy(framed) and
        al_truthy(is_wr) and
        (al_num_eq(base, 5) or al_num_eq(base, 4)) and
        (not al_truthy(is_uncounted_cs_save)) and
        al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, rbp_off, rbp_end))):
        return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 write overwrites saved callee-saved register slot"))
    elif (al_truthy(is_bd) and
        al_truthy(framed) and
        al_truthy(has_pushi) and
        al_truthy(is_flt) and
        (al_num_eq(base, 5) or al_num_eq(base, 4)) and
        (nhi > 0) and
        (rbp_off < -8) and
        (rbp_end > gc_hi)):
        return (None, st, (fn_name + "@" + str(idx) + ": R2 violation: unboxed float/SIMD write overlaps GC-root slots"))
    elif (not al_num_eq((wmask & 8192), 0)):
        return (None, st, (fn_name + "@" + str(idx) + ": forbidden write to nursery limit reg r13"))
    elif ((not al_num_eq((wmask & 4096), 0)) and
        (not ((al_num_eq(op, 11) and
                al_num_eq(nth(1, ins), 12) and
                (nth(2, ins) > 0) and
                al_num_eq((nth(2, ins) & 7), 0)) or
            (al_num_eq(op, 14) and
                al_num_eq(nth(1, ins), 12) and
                (not al_num_eq((amask & xav_bit(nth(2, ins))), 0)) and
                (nth(3, ins) > 0) and
                al_num_eq((nth(3, ins) & 7), 0)) or
            (al_num_eq(op, 1) and
                al_num_eq(nth(1, ins), 12) and
                (not al_num_eq((r12b & xav_bit(nth(2, ins))), 0)))))):
        return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to nursery pointer r12"))
    elif ((not al_num_eq((wmask & 32), 0)) and
        (not ((al_num_eq(op, 1) and
                al_num_eq(nth(1, ins), 5) and
                al_num_eq(nth(2, ins), 4) and
                (not al_truthy(framed)) and
                al_num_eq(rsp, -8) and
                al_truthy(rbp_saved)) or
            (al_num_eq(op, 19) and
                al_num_eq(nth(1, ins), 5) and
                al_truthy(rbp_saved) and
                al_num_eq(rsp, -8))))):
        return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to frame pointer rbp"))
    else:
        w_cs = (wmask & 49160)
        saved_cs_regs = ((8 if al_truthy(xav_flag_p(flags, 8)) else 0) | ((16384 if al_truthy(xav_flag_p(flags, 16)) else 0) | (32768 if al_truthy(xav_flag_p(flags, 32)) else 0)))
        unsaved_w = (w_cs & (saved_cs_regs ^ 65535))
        if (not al_num_eq(unsaved_w, 0)):
            return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 violation: write to unsaved callee-saved reg " + xav_reg_name(xav_first_bit_loop(unsaved_w, 0))))
        else:
            is_rest_3 = (
                al_bool(al_num_eq(op, 2)) and
                (
                    al_bool(al_num_eq(nth(1, ins), 3)) and
                    (
                        al_bool(al_num_eq(nth(2, ins), 5)) and
                        (al_bool((3 in soffs)) and al_bool(al_num_eq(nth(3, ins), soffs.get(3))))
                    )
                )
            )
            is_rest_14 = (
                al_bool(al_num_eq(op, 2)) and
                (
                    al_bool(al_num_eq(nth(1, ins), 14)) and
                    (
                        al_bool(al_num_eq(nth(2, ins), 5)) and
                        (al_bool((14 in soffs)) and al_bool(al_num_eq(nth(3, ins), soffs.get(14))))
                    )
                )
            )
            is_rest_15 = (
                al_bool(al_num_eq(op, 2)) and
                (
                    al_bool(al_num_eq(nth(1, ins), 15)) and
                    (
                        al_bool(al_num_eq(nth(2, ins), 5)) and
                        (al_bool((15 in soffs)) and al_bool(al_num_eq(nth(3, ins), soffs.get(15))))
                    )
                )
            )
            f1 = (xav_flag_clr(flags, 64) if al_truthy(is_rest_3) else (xav_flag_set(flags, 64) if (not al_num_eq((wmask & 8), 0)) else flags))
            f2 = (xav_flag_clr(f1, 128) if al_truthy(is_rest_14) else (xav_flag_set(f1, 128) if (not al_num_eq((wmask & 16384), 0)) else f1))
            f3 = (xav_flag_clr(f2, 256) if al_truthy(is_rest_15) else (xav_flag_set(f2, 256) if (not al_num_eq((wmask & 32768), 0)) else f2))
            f3b = (xav_flag_clr(f3, 2048) if (not al_num_eq((wmask & 512), 0)) else f3)
            mv_cmov_p = xav_amir_mv_cmov_ok_p(prev_ins, ins, (
                (xav_flag_p(f3b, 16384) if al_truthy(xav_flag_p(f3b, 8192)) else None)
                if al_truthy(xav_flag_p(f3b, 4096))
                else None
            ), vk)
            f3c = (xav_flag_clr(f3b, 28672) if (al_num_eq(op, 18) or
                al_num_eq(op, 19) or
                al_num_eq(op, 20) or
                (not al_num_eq((wmask & 16), 0)) or
                ((al_num_eq(op, 71) or al_num_eq(op, 150)) and
                    (al_num_eq(nth(1, ins), 224) or al_num_eq(nth(1, ins), 216)))) else (xav_flag_set(f3b, 8192) if (al_num_eq(op, 70) and
                al_num_eq(nth(1, ins), 11) and
                al_num_eq(nth(2, ins), 216) and
                al_truthy(xav_flag_p(f3b, 4096))) else (
                lambda fc0:
                    (
                        xav_flag_clr(fc0, 16384)
                        if ((not al_truthy(mv_cmov_p)) and (not al_num_eq((wmask & 262), 0)))
                        else fc0
                    )
            )((xav_flag_clr(f3b, 8192) if (not al_num_eq((wmask & 2048), 0)) else f3b))))
            f4 = (
                xav_flag_set(f3c, xav_amir_cs_saved_bit(nth(3, ins)))
                if al_truthy(is_uncounted_cs_save)
                else f3c
            )
            soffs1 = (map_put(soffs, nth(3, ins), disp) if al_truthy(is_uncounted_cs_save) else soffs)
            w12 = al_bool((not al_num_eq((wmask & 4096), 0)))
            notw = ((wmask ^ 65535) & 65535)
            am1 = (
                lambda a0:
                    ((a0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 1) and (not al_num_eq((amask & xav_bit(nth(2, ins))), 0))) else ((a0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 14) and
                        (not al_num_eq((amask & xav_bit(nth(2, ins))), 0)) and
                        (nth(3, ins) >= 0) and
                        al_num_eq((nth(3, ins) & 7), 0)) else a0))
            )(((amask & notw) | 4096))
            b1 = (
                0
                if al_truthy(w12)
                else (
                    lambda b0:
                        ((b0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 14) and
                            (not al_num_eq((amask & xav_bit(nth(2, ins))), 0)) and
                            (nth(3, ins) > 0) and
                            al_num_eq((nth(3, ins) & 7), 0)) else ((b0 | xav_bit(nth(1, ins))) if (al_num_eq(op, 11) and
                            (nth(2, ins) > 0) and
                            al_num_eq((nth(2, ins) & 7), 0) and
                            ((not al_num_eq((amask & xav_bit(nth(1, ins))), 0)) or
                                (not al_num_eq((r12b & xav_bit(nth(1, ins))), 0)))) else b0))
                )((r12b & notw))
            )
            aux1 = xav_amir_fx_slot_load(xav_amir_step_aux(ins, prev_ins, prev_aux, aux, vk, amask, wmask), ins, rsp, framed, rslots, fpm)
            fpm1 = xav_step_fpm(ins, rsp, framed, fpm, wmask)
            if al_num_eq(op, 18):
                r = nth(1, ins)
                nrsp = al_wrap((rsp - 8))
                poff = al_wrap((nrsp + 8))
                if (al_num_eq(r, 5) and (al_truthy(framed) or (not al_num_eq(rsp, 0)) or al_truthy(rbp_saved))):
                    return (None, st, (fn_name + "@" + str(idx) + ": non-canonical push rbp"))
                elif (al_truthy(framed) and (not al_truthy(has_pushi)) and al_num_eq(rsp, -8)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: framed prologue must start with push-i nslots"))
                elif (al_truthy(framed) and
                    al_truthy(has_pushi) and
                    ((poff > -16) or
                        al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs1), soffs1, poff, al_wrap((poff + 8)))))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 violation: push overwrites protected frame slot"))
                else:
                    csb = xav_amir_cs_saved_bit(r)
                    is_pro_save = (
                        (
                            (
                                (
                                    (
                                        (
                                            xav_amir_is_gc_slot_p(framed, has_pushi, nslots, poff)
                                            if (not al_truthy(xav_flag_p(f4, csb)))
                                            else None
                                        )
                                        if (not al_num_eq(csb, 0))
                                        else None
                                    )
                                    if (nslots > 0)
                                    else None
                                )
                                if al_truthy(in_gc_pro)
                                else None
                            )
                            if al_truthy(has_pushi)
                            else None
                        )
                        if al_truthy(framed)
                        else None
                    )
                    nfl = (xav_flag_set(f4, 4) if (al_num_eq(r, 5) and
                        (not al_truthy(framed)) and
                        al_num_eq(rsp, 0) and
                        (not al_truthy(rbp_saved))) else (xav_flag_set(f4, csb) if al_truthy(is_pro_save) else xav_flag_clr(f4, 512)))
                    soffs2 = (map_put(soffs1, r, poff) if al_truthy(is_pro_save) else soffs1)
                    nrslots = (
                        (
                            lambda rk:
                                (map_put(rslots, poff, True) if (al_num_eq(rk, 2) or al_num_eq(rk, 0)) else (map_put(rslots, poff, sym("nfx")) if al_truthy(xav_nfx_p(nfx, r)) else (map_del(rslots, poff) if (poff in rslots) else rslots)))
                        )(xav_vk_get(vk, r))
                        if (al_truthy(framed) and (not al_truthy(is_pro_save)) and (poff <= -16))
                        else rslots
                    )
                    return (True, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx, fpm1), None)
            elif al_num_eq(op, 20):
                imm = nth(1, ins)
                nrsp = al_wrap((rsp - 8))
                poff = al_wrap((nrsp + 8))
                if (al_truthy(framed) and (not al_truthy(has_pushi)) and al_num_eq(rsp, -8)):
                    if (imm < 0):
                        return (None, st, (fn_name + "@" + str(idx) + ": negative prologue nslots " + str(imm)))
                    else:
                        pfl = xav_hi_set(xav_flag_set(xav_flag_set(f4, 2), 512), imm)
                        return (True, xav_amir_mk_st(nrsp, imm, (xav_flag_set(pfl, 1024) if ((meta_ngc > 0) and (imm < meta_ngc)) else pfl), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                elif (al_truthy(framed) and
                    al_truthy(has_pushi) and
                    ((poff > -16) or
                        al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs1), soffs1, poff, al_wrap((poff + 8)))))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 violation: push-i overwrites protected frame slot"))
                else:
                    nfl = xav_flag_clr(f4, 512)
                    nrslots = (
                        (map_put(rslots, poff, sym("nfx")) if al_equal(imm, 7) else ((map_del(rslots, poff) if (poff in rslots) else rslots) if al_equal((imm % 8), 0) else map_put(rslots, poff, True)))
                        if (al_truthy(framed) and (poff <= -16))
                        else rslots
                    )
                    return (True, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), None)
            elif al_num_eq(op, 19):
                r = nth(1, ins)
                nrsp = al_wrap((rsp + 8))
                if al_num_eq(r, 4):
                    return (None, st, (fn_name + "@" + str(idx) + ": forbidden pop rsp"))
                elif (nrsp > 0):
                    return (None, st, (fn_name + "@" + str(idx) + ": pop underflow (rsp > 0)"))
                elif (al_num_eq(r, 5) and ((not al_truthy(rbp_saved)) or (not al_num_eq(rsp, -8)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": non-canonical pop rbp"))
                elif (al_truthy(framed) and
                    al_truthy((
                        (
                            True
                            if (nrsp > -16)
                            else xav_amir_soffs_popped_p(map_keys(soffs1), soffs1, al_wrap((nrsp + 8)))
                        )
                        if al_truthy(has_pushi)
                        else al_bool((nrsp > -8))
                    ))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 violation: pop rises into protected frame slot"))
                elif (al_truthy(rbp_saved) and (not al_num_eq(r, 5)) and (nrsp > -8)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3/R4 violation: pop rises above saved rbp slot"))
                else:
                    poff = al_wrap((rsp + 8))
                    rtag = (rslots.get(poff) if (al_truthy(framed) and (poff <= -16)) else None)
                    nfl = (xav_flag_clr(f4, 2623) if al_num_eq(r, 5) else xav_flag_clr(f4, 512))
                    nsoffs = ({} if al_num_eq(r, 5) else soffs1)
                    nrslots = (map_del(rslots, poff) if (al_truthy(framed) and (poff in rslots)) else rslots)
                    pop_vk = (2 if (al_num_eq(r, 5) or (not al_truthy(framed))) else (2 if (poff > -16) else (1 if (al_eq(rtag, sym("nfx")) or al_eq(rtag, sym("fx"))) else ((
                        2
                        if ((not al_truthy(xav_flag_p(f4, 1024))) or
                            al_truthy(xav_amir_is_gc_slot_p(framed, has_pushi, nhi, poff)))
                        else 3
                    ) if al_eq(rtag, sym("uninit")) else (2 if (not (rtag is None)) else 3)))))
                    nnfx = xav_nfx_put(nfx, r, (
                        (al_bool((not al_num_eq(r, 5))) and (al_bool((poff <= -16)) and al_eq(rtag, sym("nfx"))))
                        if al_truthy(framed)
                        else None
                    ))
                    return (True, xav_amir_mk_st(nrsp, nslots, nfl, am1, b1, xav_vk_set(vk, r, pop_vk), nrslots, nsoffs, aux1, nnfx, fpm1), None)
            elif (al_num_eq(op, 1) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), 4)):
                return (True, xav_amir_mk_st(rsp, nslots, xav_flag_set(f4, 1), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
            elif (al_num_eq(op, 1) and al_num_eq(nth(1, ins), 4) and al_num_eq(nth(2, ins), 5)):
                if (not (al_truthy(framed) and al_truthy(rbp_saved))):
                    return (None, st, (fn_name + "@" + str(idx) + ": illegal mov rsp, rbp"))
                else:
                    return (True, xav_amir_mk_st(-8, nslots, xav_flag_clr(f4, 2619), am1, b1, vk, {}, {}, aux1, nfx, fpm1), None)
            elif (al_num_eq(op, 12) and al_num_eq(nth(1, ins), 4)):
                k = nth(2, ins)
                if (al_truthy(framed) and (not al_truthy(has_pushi)) and al_num_eq(rsp, -8)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: framed prologue missing push-i nslots"))
                elif ((k < 0) or (not al_num_eq((k & 7), 0))):
                    return (None, st, (fn_name + "@" + str(idx) + ": invalid sub rsp, " + str(k)))
                else:
                    nrsp = al_wrap((rsp - k))
                    nrslots0 = (
                        xav_amir_taint_gc_range(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), gc_lo, rslots)
                        if (al_truthy(framed) and al_truthy(has_pushi) and (nslots > 0))
                        else rslots
                    )
                    nrslots = (
                        xav_amir_uninit_below_window(al_wrap((nrsp + 8)), al_wrap((rsp + 8)), nslots, nrslots0, None)
                        if al_truthy(framed)
                        else nrslots0
                    )
                    return (True, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), None)
            elif (al_num_eq(op, 11) and al_num_eq(nth(1, ins), 4)):
                k = nth(2, ins)
                nrsp = al_wrap((rsp + k))
                if ((k < 0) or
                    (not al_num_eq((k & 7), 0)) or
                    (nrsp > 0) or
                    (al_truthy(rbp_saved) and (nrsp > -8)) or
                    (al_truthy(framed) and
                        al_truthy((
                            (
                                True
                                if (nrsp > -16)
                                else xav_amir_soffs_popped_p(map_keys(soffs1), soffs1, al_wrap((nrsp + 8)))
                            )
                            if al_truthy(has_pushi)
                            else al_bool((nrsp > -8))
                        )))):
                    return (None, st, (fn_name + "@" + str(idx) + ": invalid add rsp, " + str(k)))
                else:
                    return (True, xav_amir_mk_st(nrsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
            elif (al_num_eq(op, 9) or al_num_eq(op, 59)):
                tgt = (nth(1, ins) if al_num_eq(op, 9) else None)
                is_trap = (xav_trap_label_p(tgt) if (not (tgt is None)) else None)
                is_gc_call = (
                    al_bool((not al_truthy(is_trap))) and
                    (al_bool((tgt is None)) or al_bool((not (tgt in strict_noalloc))))
                )
                if ((rsp > 0) or (not al_num_eq((rsp & 7), 0))):
                    return (None, st, (fn_name + "@" + str(idx) + ": unaligned/positive rsp=" + str(rsp) + " at call"))
                elif al_truthy(is_trap):
                    return (True, st, None)
                elif (al_truthy(is_gc_call) and (not (al_truthy(framed) and al_truthy(has_pushi)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: GC-capable call " + ("<indirect>" if (tgt is None) else tgt) + " without counted frame header"))
                elif (al_truthy(is_gc_call) and
                    (meta_ngc > 0) and
                    (nslots < meta_ngc) and
                    (not al_truthy(xav_flag_p(f4, 1024)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: push-i nslots=" + str(nslots) + " smaller than required GC slots " + str(meta_ngc)))
                elif (al_truthy(is_gc_call) and (nslots > 0) and (rsp > al_wrap((-8 * al_wrap((nslots + 2)))))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R4 violation: nslots=" + str(nslots) + " exceeds allocated stack rsp=" + str(rsp)))
                elif (al_truthy(is_gc_call) and
                    (nhi > 0) and
                    al_truthy(xav_amir_rslots_bad_p(rslots, framed, has_pushi, nslots, nhi))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R1 violation: raw/uninit value live in GC-root slot at call " + ("<indirect>" if (tgt is None) else tgt)))
                elif (al_truthy(is_gc_call) and
                    (nslots > 0) and
                    ((al_truthy(xav_flag_p(f4, 8)) and al_num_eq(xav_vk_get(vk, 3), 2)) or
                        (al_truthy(xav_flag_p(f4, 16)) and al_num_eq(xav_vk_get(vk, 14), 2)) or
                        (al_truthy(xav_flag_p(f4, 32)) and al_num_eq(xav_vk_get(vk, 15), 2)))):
                    return (None, st, (fn_name + "@" + str(idx) + ": R1 violation: raw unboxed value in callee-saved GC root reg at call " + ("<indirect>" if (tgt is None) else tgt)))
                else:
                    gset, _gclr, _xset, _xclr = xav_call_clobber_masks(tgt, rt_tbls, {})
                    is_alloc_call = (al_equal(tgt, "rt_alloc") or al_equal(tgt, "rt_alloc_slow"))
                    is_f64abi_tgt = (xav_str_ends_with_p(tgt, "$f64") if stringp(tgt) else None)
                    is_user_call = (xav_mv_user_call_p(tgt) if (not al_truthy(is_f64abi_tgt)) else None)
                    ret_vk = (
                        2
                        if (al_truthy(is_f64abi_tgt) or al_truthy(is_alloc_call) or al_truthy(xav_rt_i64_unbox_p(tgt)))
                        else 1
                    )
                    vk0 = xav_vk_clobber_mask_loop(vk, gset, 0)
                    vk1a = xav_vk_set(vk0, 0, ret_vk)
                    vk1 = (
                        xav_vk_set(xav_vk_set(xav_vk_set(vk1a, 2, 1), 1, 1), 8, 1)
                        if (al_truthy(is_user_call) and (not al_equal(tgt, "rt_b_funcall")))
                        else vk1a
                    )
                    nam = (
                        (4097 if al_truthy(is_alloc_call) else 4096)
                        if al_truthy(is_gc_call)
                        else ((am1 & 53256) | 4096)
                    )
                    nb1 = (0 if al_truthy(is_gc_call) else (b1 & 53256))
                    naux_fx = (
                        lambda cs_fx:
                            ((cs_fx | 1) if al_truthy(xav_rt_fx_ret_p(tgt)) else cs_fx)
                    )(((aux1 >> 16) & 49160))
                    naux = xav_amir_pack_aux(0, naux_fx, 0)
                    nnfx0 = (nfx & ((gset ^ 65535) & 65535))
                    nnfx = xav_nfx_put(nnfx0, 0, xav_rt_nonfx_ret_p(tgt))
                    nfpm = xav_fpm_del_mask(fpm, (gset | 1))
                    nfl_call = (
                        lambda fc:
                            (xav_flag_set(fc, 16384) if al_truthy(is_user_call) else fc)
                    )(xav_flag_clr(f4, 31232))
                    return (True, xav_amir_mk_st(rsp, nslots, nfl_call, nam, nb1, vk1, (
                        xav_amir_uninit_below_window(al_wrap((rsp + 8)), -8, nslots, rslots, True)
                        if (al_truthy(is_gc_call) and al_truthy(framed) and al_truthy(xav_flag_p(f4, 1024)))
                        else rslots
                    ), soffs1, naux, nnfx, nfpm), None)
            elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and
                (not (xav_lbl_key(nth(2, ins)) in l2b)) and
                (not al_truthy(xav_trap_label_p(nth(2, ins)))) and
                ((not al_num_eq(rsp, 0)) or
                    al_truthy(framed) or
                    al_truthy(rbp_saved) or
                    (not al_num_eq((f4 & 448), 0)))):
                return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: conditional tail jcc to " + str(nth(2, ins)) + ((" with rsp=" + str(rsp)) if (not al_num_eq(rsp, 0)) else (" with unpopped frame" if (al_truthy(framed) or al_truthy(rbp_saved)) else " with dirty callee-saved reg"))))
            elif al_num_eq(op, 21):
                if (not al_num_eq(rsp, 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: ret with non-zero rsp=" + str(rsp)))
                elif (al_truthy(framed) or al_truthy(rbp_saved)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: ret with unpopped frame"))
                elif (not al_num_eq((f4 & 448), 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: ret with unrestored callee-saved reg"))
                else:
                    return (True, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
            elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
                tgt = nth(1, ins)
                if ((xav_lbl_key(tgt) in l2b) or al_truthy(xav_trap_label_p(tgt))):
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                elif (not al_num_eq(rsp, 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: tail jmp to " + str(tgt) + " with rsp=" + str(rsp)))
                elif (al_truthy(framed) or al_truthy(rbp_saved)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: tail jmp to " + str(tgt) + " with unpopped frame"))
                elif (not al_num_eq((f4 & 448), 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: tail jmp to " + str(tgt) + " with dirty callee-saved reg"))
                else:
                    return (True, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
            elif al_num_eq(op, 60):
                if al_truthy(is_jtbl_last):
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
                elif (not al_num_eq(rsp, 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: indirect tail jmp-r with rsp=" + str(rsp)))
                elif (al_truthy(framed) or al_truthy(rbp_saved)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: indirect tail jmp-r with unpopped frame"))
                elif (not al_num_eq((f4 & 448), 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": R3 violation: indirect tail jmp-r with dirty callee-saved reg"))
                else:
                    return (True, xav_amir_mk_st(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), None)
            else:
                if (not al_num_eq((wmask & 16), 0)):
                    return (None, st, (fn_name + "@" + str(idx) + ": unauthorized write to rsp"))
                elif al_truthy(mv_cmov_p):
                    d = nth(2, ins)
                    s = nth(3, ins)
                    nvk = xav_vk_set(vk, d, 1)
                    nnfx = xav_nfx_put(nfx, d, al_or(xav_nfx_p(nfx, d), lambda: xav_nfx_p(nfx, s)))
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, rslots, soffs1, aux1, nnfx, fpm1), None)
                else:
                    nvk0, nrslots, nnfx0 = xav_amir_update_vkind(ins, prev_ins, prev_vk, prev_aux, prev_nfx, rsp, framed, has_pushi, nhi, amask, aux, vk, rslots, nfx, code_lbls, fpm)
                    raw_ld = xav_amir_raw_load_p(ins, rsp, framed, xav_flag_p(f4, 1024), rslots, aux1, fpm)
                    nvk = (xav_vk_set(nvk0, xav_amir_load_dst(ins), 2) if al_truthy(raw_ld) else nvk0)
                    nnfx = (xav_nfx_clr(nnfx0, xav_amir_load_dst(ins)) if al_truthy(raw_ld) else nnfx0)
                    return (True, xav_amir_mk_st(rsp, nslots, xav_flag_clr(f4, 512), am1, b1, nvk, nrslots, soffs1, aux1, nnfx, fpm1), None)

# Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
# value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
# operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
def xav_vk_fx_mask_loop(vk: int, mask: int, r: int) -> int:
    if (r >= 16):
        return vk
    else:
        return xav_vk_fx_mask_loop((vk if al_num_eq((mask & xav_bit(r)), 0) else xav_vk_set(vk, r, 1)), mask, al_wrap((r + 1)))

# Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
# frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), and untagged heap-object
# pointers (`aux >> 32`, field 8) of state `st`.
def xav_fx_vk_mask(mask: int, st: list[Any]) -> int:
    deny = (12336 | ((nth(3, st) & 65535) | ((nth(8, st) >> 32) & 65535)))
    return xav_fx_vk_mask_loop((mask & (deny ^ 65535)), nth(10, st), 0)

# Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`.
def xav_fx_vk_mask_loop(mask: int, fpm: XaiFpMap, r: int) -> int:
    if ((r >= 16) or al_num_eq(al_len(fpm), 0)):
        return mask
    elif ((not al_num_eq((mask & xav_bit(r)), 0)) and (r in fpm)):
        return xav_fx_vk_mask_loop((mask ^ xav_bit(r)), fpm, al_wrap((r + 1)))
    else:
        return xav_fx_vk_mask_loop(mask, fpm, al_wrap((r + 1)))

# Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
def xav_vk_clobber_mask_loop(vk: int, mask: int, r: int) -> int:
    if (r >= 16):
        return vk
    else:
        vk1 = (xav_vk_set(vk, r, 2) if (not al_num_eq((mask & xav_bit(r)), 0)) else vk)
        return xav_vk_clobber_mask_loop(vk1, mask, al_wrap((r + 1)))

# Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
# with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
def xav_amir_mv_cmov_ok_p(prev_ins, ins: list[Any], mv_cnt_ok: bool, vk: int) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    lambda k, d:
                                        (
                                            (al_bool(al_num_eq(k, 1)) and al_bool(al_num_eq(d, 2))) or
                                            (
                                                (al_bool(al_num_eq(k, 2)) and al_bool(al_num_eq(d, 1))) or
                                                (al_bool(al_num_eq(k, 3)) and al_bool(al_num_eq(d, 8)))
                                            )
                                        )
                                )(nth(2, prev_ins), nth(2, ins))
                                if al_num_eq(xav_vk_get(vk, nth(3, ins)), 1)
                                else None
                            )
                            if al_equal(nth(1, ins), "le")
                            else None
                        )
                        if al_num_eq(head(ins), 76)
                        else None
                    )
                    if al_num_eq(nth(1, prev_ins), 11)
                    else None
                )
                if al_num_eq(head(prev_ins), 10)
                else None
            )
            if (not (prev_ins is None))
            else None
        )
        if al_truthy(mv_cnt_ok)
        else None
    )

# Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
# proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
def xav_amir_fallthrough_mv_marker_p(imap: XaiInstVec, s: int, e: int, l2b: XaiStrIntMap, fall_blk: int) -> bool:
    return (
        (
            lambda i2, i1, i0:
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                lambda tgt:
                                                    al_or(
                                                        xav_trap_label_p(tgt),
                                                        lambda: (
                                                            lambda tk:
                                                                (al_bool((tk in l2b)) and al_bool((not al_num_eq(l2b.get(tk), fall_blk))))
                                                        )(xav_lbl_key(tgt))
                                                    )
                                            )(nth(2, i0))
                                            if al_equal(nth(1, i0), "ne")
                                            else None
                                        )
                                        if (al_num_eq(head(i0), 5) or al_num_eq(head(i0), 6))
                                        else None
                                    )
                                    if al_num_eq(nth(2, i1), 4)
                                    else None
                                )
                                if al_num_eq(nth(1, i1), nth(1, i2))
                                else None
                            )
                            if al_num_eq(head(i1), 22)
                            else None
                        )
                        if al_num_eq(nth(2, i2), 224)
                        else None
                    )
                    if al_num_eq(head(i2), 70)
                    else None
                )
        )(al_at(imap, al_wrap((e - 3))), al_at(imap, al_wrap((e - 2))), al_at(imap, al_wrap((e - 1))))
        if (al_wrap((e - s)) >= 3)
        else None
    )

# Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
# proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
def xav_amir_fallthrough_catch_ptr_p(imap: XaiInstVec, s: int, e: int) -> bool:
    return (
        al_bool((al_wrap((e - s)) >= 3)) and
        (
            al_equal(al_at(imap, al_wrap((e - 3))), [70, 9, 208]) and
            (
                al_equal(al_at(imap, al_wrap((e - 2))), [10, 9, 0]) and
                al_equal(al_at(imap, al_wrap((e - 1))), [5, "e", "rt_unwind_return"])
            )
        )
    )

# Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
# that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
def xav_amir_catch_arena_unwind_p(imap: XaiInstVec, idx: int, end: int) -> bool:
    return (
        al_bool(al_num_eq(al_wrap((idx + 20)), end)) and
        (
            al_equal(al_at(imap, idx), [18, 7]) and
            (
                al_equal(al_at(imap, al_wrap((idx + 1))), [18, 2]) and
                (
                    al_equal(al_at(imap, al_wrap((idx + 2))), [18, 1]) and
                    (
                        al_equal(al_at(imap, al_wrap((idx + 3))), [18, 8]) and
                        (
                            al_equal(al_at(imap, al_wrap((idx + 4))), [18, 9]) and
                            (
                                al_equal(al_at(imap, al_wrap((idx + 5))), [1, 10, 4]) and
                                (
                                    al_equal(al_at(imap, al_wrap((idx + 6))), [31, 4, -16]) and
                                    (
                                        al_equal(al_at(imap, al_wrap((idx + 7))), [18, 10]) and
                                        (
                                            al_equal(al_at(imap, al_wrap((idx + 8))), [12, 4, 8]) and
                                            (
                                                al_equal(al_at(imap, al_wrap((idx + 9))), [2, 7, 9, 8]) and
                                                (
                                                    al_equal(al_at(imap, al_wrap((idx + 10))), [1, 6, 9]) and
                                                    (
                                                        al_equal(al_at(imap, al_wrap((idx + 11))), [9, "rt_arena_unwind_to"]) and
                                                        (
                                                            al_equal(al_at(imap, al_wrap((idx + 12))), [11, 4, 8]) and
                                                            (
                                                                al_equal(al_at(imap, al_wrap((idx + 13))), [19, 10]) and
                                                                (
                                                                    al_equal(al_at(imap, al_wrap((idx + 14))), [1, 4, 10]) and
                                                                    (
                                                                        al_equal(al_at(imap, al_wrap((idx + 15))), [19, 9]) and
                                                                        (
                                                                            al_equal(al_at(imap, al_wrap((idx + 16))), [19, 8]) and
                                                                            (
                                                                                al_equal(al_at(imap, al_wrap((idx + 17))), [19, 1]) and
                                                                                (
                                                                                    al_equal(al_at(imap, al_wrap((idx + 18))), [19, 2]) and
                                                                                    al_equal(al_at(imap, al_wrap((idx + 19))), [19, 7])
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
# publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
def xav_amir_catch_ret_tail_p(imap: XaiInstVec, idx: int, end: int) -> bool:
    return (
        (
            (
                al_equal(al_at(imap, al_wrap((idx + 1))), [71, 216, 11]) and
                (
                    al_equal(al_at(imap, al_wrap((idx + 2))), [2, 10, 9, 16]) and
                    (
                        al_equal(al_at(imap, al_wrap((idx + 3))), [71, 224, 10]) and
                        (
                            al_equal(al_at(imap, al_wrap((idx + 4))), [2, 10, 9, 0]) and
                            (
                                al_equal(al_at(imap, al_wrap((idx + 5))), [71, 208, 10]) and
                                (
                                    al_equal(al_at(imap, al_wrap((idx + 6))), [2, 5, 9, 8]) and
                                    (
                                        al_equal(al_at(imap, al_wrap((idx + 7))), [2, 4, 9, 16]) and
                                        (
                                            al_equal(al_at(imap, al_wrap((idx + 8))), [2, 11, 9, 24]) and
                                            (
                                                al_equal(al_at(imap, al_wrap((idx + 9))), [1, 0, 7]) and
                                                al_equal(al_at(imap, al_wrap((idx + 10))), [60, 11])
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy((
                lambda i0:
                    (
                        pairp(i0) and
                        (
                            al_bool(al_num_eq(xav_list_len(i0), 3)) and
                            (
                                al_bool(al_num_eq(head(i0), 4)) and
                                (
                                    al_bool(al_num_eq(nth(1, i0), 11)) and
                                    (numberp(nth(2, i0)) and (al_bool((nth(2, i0) >= 2)) and al_bool((nth(2, i0) <= 8))))
                                )
                            )
                        )
                    )
            )(al_at(imap, idx)))
            else None
        )
        if al_num_eq(al_wrap((idx + 11)), end)
        else None
    )

# Raw-slot map without its 'fx proofs (they become clean, i.e. tagged): a catch handler sees the frame as it is at the
# throw, not at the lea that registered it, so it gets no fixnum proof a later store in the region could have voided.
def xav_rslots_drop_fx(rslots: XaiRslotsMap) -> XaiRslotsMap:
    if al_num_eq(al_len(rslots), 0):
        return rslots
    else:
        return xav_rslots_drop_fx_loop(map_keys(rslots), rslots)

# Delete the 'fx entries among keys `ks` of `rslots`.
def xav_rslots_drop_fx_loop(ks: XaiIntList, rslots: XaiRslotsMap) -> XaiRslotsMap:
    if (ks is None):
        return rslots
    elif al_eq(rslots.get(head(ks)), sym("fx")):
        return xav_rslots_drop_fx_loop(tail(ks), map_del(rslots, head(ks)))
    else:
        return xav_rslots_drop_fx_loop(tail(ks), rslots)

# Static data label whose raw address register `r` still holds from an earlier same-block `lea-rip`, or nil.
def xav_amir_lrip_get(lrip: list[Any], r: int):
    if (lrip is None):
        return None
    elif al_num_eq(head(head(lrip)), r):
        return tail(head(lrip))
    else:
        return xav_amir_lrip_get(tail(lrip), r)

# Keep the lea-rip provenance entries whose register is outside the write mask `wm`.
def xav_amir_lrip_kill(lrip: list[Any], wm: int, acc: list[Any]) -> list[Any]:
    if (lrip is None):
        return reverse(acc)
    elif al_num_eq((wm & xav_bit(head(head(lrip)))), 0):
        return xav_amir_lrip_kill(tail(lrip), wm, cons(head(lrip), acc))
    else:
        return xav_amir_lrip_kill(tail(lrip), wm, acc)

# Advance same-block lea-rip provenance across `ins`: drop every register `ins` may write (fail-closed superset, all
# registers on calls and unknown ops), then record `(15 r L)` as `r` holding label L's raw address.
def xav_amir_lrip_step(ins: list[Any], lrip: list[Any]) -> list[Any]:
    wm = xav_gpr_write_superset(ins)
    kept = (lrip if ((lrip is None) or al_num_eq(wm, 0)) else xav_amir_lrip_kill(lrip, wm, None))
    if (al_num_eq(head(ins), 15) and numberp(nth(1, ins)) and stringp(nth(2, ins))):
        return cons(cons(nth(1, ins), nth(2, ins)), kept)
    else:
        return kept

# Previous instruction handed to the static-object tagging rules: when `ins` tags (lea-rm 14 / add-ri 11) a register
# that still holds a lea-rip raw address from earlier in the block (a scheduler or the Rule-5d move commute may slot
# independent instructions in between), the synthetic adjacent `(15 r L)`; otherwise the real previous instruction.
def xav_amir_lrip_prev(ins: list[Any], prev_ins, lrip: list[Any]):
    if (lrip is None):
        return prev_ins
    else:
        op = head(ins)
        r = (nth(2, ins) if al_num_eq(op, 14) else (nth(1, ins) if al_num_eq(op, 11) else -1))
        lbl = (None if (r < 0) else xav_amir_lrip_get(lrip, r))
        if (lbl is None):
            return prev_ins
        else:
            return [15, r, lbl]

# Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
# `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
def xav_amir_exec_blk(idx: int, end: int, imap: XaiInstVec, st: list[Any], fn_name: str, meta_ngc, is_jtbl: bool, l2b: XaiStrIntMap, rt_tbls: list[Any], code_lbls: XaiStrSet, catch_edges: XaiEdgeList, prev_ins, prev_vk: int, prev_aux: int, prev_nfx: int, lrip: list[Any]):
    if (idx >= end):
        return (True, st, catch_edges, None)
    elif (al_truthy(xav_amir_catch_arena_unwind_p(imap, idx, end)) and
        al_truthy((
            lambda rsp, fl, soffs:
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xav_flag_p(fl, 512)))) and
                                (
                                    al_bool((rsp <= -16)) and
                                    (
                                        al_bool(al_num_eq((rsp & 7), 0)) and
                                        al_bool((not al_truthy(xav_amir_soffs_overlap_p(map_keys(soffs), soffs, al_wrap((rsp - 32)), al_wrap((rsp + 8))))))
                                    )
                                )
                            )
                            if al_truthy(xav_flag_p(fl, 2))
                            else None
                        )
                        if al_truthy(xav_flag_p(fl, 1))
                        else None
                    )
                    if al_truthy(xav_flag_p(fl, 2048))
                    else None
                )
        )(nth(0, st), nth(2, st), nth(7, st)))):
        nst = xav_amir_mk_st(nth(0, st), nth(1, st), xav_flag_clr(nth(2, st), 29184), ((nth(3, st) & 53256) | 4096), (nth(4, st) & 53256), xav_vk_clobber_mask_loop(nth(5, st), 3137, 0), nth(6, st), nth(7, st), xav_amir_pack_aux(0, ((nth(8, st) >> 16) & 49160), 0), (nth(9, st) & 62398), xav_fpm_del_mask(nth(10, st), 3137))
        return (True, nst, catch_edges, None)
    elif (al_truthy(xav_amir_catch_ret_tail_p(imap, idx, end)) and
        al_truthy((
            lambda rsp, fl:
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xav_flag_p(fl, 512)))) and
                                (al_bool((rsp <= 0)) and al_bool(al_num_eq((rsp & 7), 0)))
                            )
                            if al_truthy(xav_flag_p(fl, 2))
                            else None
                        )
                        if al_truthy(xav_flag_p(fl, 1))
                        else None
                    )
                    if al_truthy(xav_flag_p(fl, 2048))
                    else None
                )
        )(nth(0, st), nth(2, st)))):
        return (True, st, catch_edges, None)
    else:
        ins = al_at(imap, idx)
        is_last = al_bool(al_num_eq(idx, al_wrap((end - 1))))
        cur_vk = nth(5, st)
        cur_aux = nth(8, st)
        cur_nfx = nth(9, st)
        ok, nst, err = xav_amir_step_inst(ins, xav_amir_lrip_prev(ins, prev_ins, lrip), prev_vk, prev_aux, prev_nfx, st, fn_name, idx, meta_ngc, (is_jtbl if al_truthy(is_last) else None), l2b, rt_tbls, code_lbls)
        if (ok is None):
            return (None, st, catch_edges, err)
        else:
            ce2 = (
                (
                    lambda hblk:
                        (
                            lambda hvk:
                                (
                                    lambda hst:
                                        cons(cons(hblk, hst), catch_edges)
                                )(xav_amir_mk_st(nth(0, nst), nth(1, nst), xav_flag_set(xav_flag_clr(nth(2, nst), 14848), 16384), 4096, 0, hvk, xav_rslots_drop_fx(nth(6, nst)), nth(7, nst), xav_amir_pack_aux(0, ((nth(8, nst) >> 16) & 49160), 0), (nth(9, nst) & 53256), xav_fpm_del_mask(nth(10, nst), 4039)))
                        )(xav_vk_set(xav_vk_clobber_mask_loop(nth(5, nst), 4038, 0), 0, 1))
                )(l2b.get(xav_lbl_key(nth(2, ins))))
                if (al_num_eq(head(ins), 15) and (xav_lbl_key(nth(2, ins)) in l2b))
                else catch_edges
            )
            return xav_amir_exec_blk(al_wrap((idx + 1)), end, imap, nst, fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, code_lbls, ce2, ins, cur_vk, cur_aux, cur_nfx, xav_amir_lrip_step(ins, lrip))

# Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
def xav_amir_prop_edges(edges: XaiEdgeList, in_states: XaiStateMap, wl: XaiIntList, fn_name: str):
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

# Recognize AIR switch jump-table dispatch:
#   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
# Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!).
def xav_amir_jtbl_find_mov(imap: XaiInstVec, start_idx: int, cur_idx: int, dst_reg: int, rem: int):
    if ((cur_idx < start_idx) or (rem < 0)):
        return None
    else:
        ins = al_at(imap, cur_idx)
        if (al_num_eq(head(ins), 44) and al_num_eq(nth(1, ins), dst_reg)):
            if (cur_idx > start_idx):
                i2 = al_at(imap, al_wrap((cur_idx - 1)))
                if (al_num_eq(head(i2), 15) and
                    al_num_eq(nth(1, i2), nth(2, ins)) and
                    stringp(nth(2, i2)) and
                    al_truthy(xav_str_starts_with_p(nth(2, i2), "xjtbl_"))):
                    return nth(2, i2)
                else:
                    return None
            else:
                return None
        else:
            _r, wm, _xr, _xw = xav_amir_rw_masks(ins)
            if (not al_num_eq((wm & xav_bit(dst_reg)), 0)):
                return None
            else:
                return xav_amir_jtbl_find_mov(imap, start_idx, al_wrap((cur_idx - 1)), dst_reg, al_wrap((rem - 1)))

# Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
def xav_amir_collect_xjta_loop(llist: list[Any], l2b: XaiStrIntMap, acc: XaiIntList) -> XaiIntList:
    if (llist is None):
        return acc
    else:
        lbl = head(llist)
        if (stringp(lbl) and
            (al_truthy(xav_str_starts_with_p(lbl, "xjta_")) or
                al_truthy(xav_str_starts_with_p(lbl, "xjtd_")))):
            return xav_amir_collect_xjta_loop(tail(llist), l2b, cons(l2b.get(xav_lbl_key(lbl)), acc))
        else:
            return xav_amir_collect_xjta_loop(tail(llist), l2b, acc)

# Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
# if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
def xav_amir_resolve_jtbl_tgts(tgts, tlbl: str, l2b: XaiStrIntMap, fn_name: str, bseen: XaiIntSet, bids: XaiIntList, claimed: XaiStrSet):
    if (tgts is None):
        return (True, None, reverse(bids), claimed)
    else:
        tgt = head(tgts)
        k = xav_lbl_key(tgt)
        if (not (k in l2b)):
            return (None, (fn_name + ": jump table " + tlbl + " references unknown local label " + tgt), None, claimed)
        else:
            bid = l2b.get(k)
            claimed1 = map_put(claimed, k, True)
            if (bid in bseen):
                return xav_amir_resolve_jtbl_tgts(tail(tgts), tlbl, l2b, fn_name, bseen, bids, claimed1)
            else:
                return xav_amir_resolve_jtbl_tgts(tail(tgts), tlbl, l2b, fn_name, map_put(bseen, bid, True), cons(bid, bids), claimed1)

# Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
# 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
def xav_amir_build_jtbl_map(jtbls, l2b: XaiStrIntMap, fn_name: str, jmap: XaiJtblMap, claimed: XaiStrSet):
    if (jtbls is None):
        return (True, None, jmap, claimed)
    else:
        jt = head(jtbls)
        tlbl = head(jt)
        if (tlbl in jmap):
            return (None, (fn_name + ": duplicate jump-table metadata for " + tlbl), jmap, claimed)
        else:
            ok, err, bids, claimed1 = xav_amir_resolve_jtbl_tgts(tail(jt), tlbl, l2b, fn_name, {}, None, claimed)
            if (ok is None):
                return (None, err, jmap, claimed1)
            else:
                return xav_amir_build_jtbl_map(tail(jtbls), l2b, fn_name, map_put(jmap, tlbl, bids), claimed1)

# Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata.
def xav_amir_check_unclaimed_jtbl_lbls(llist: list[Any], claimed: XaiStrSet, fn_name: str):
    if (llist is None):
        return None
    else:
        lbl = head(llist)
        if (stringp(lbl) and
            (al_truthy(xav_str_starts_with_p(lbl, "xjta_")) or
                al_truthy(xav_str_starts_with_p(lbl, "xjtd_"))) and
            (not (xav_lbl_key(lbl) in claimed))):
            return (fn_name + ": jump-table target label " + lbl + " is unaccounted for in jump-table metadata")
        else:
            return xav_amir_check_unclaimed_jtbl_lbls(tail(llist), claimed, fn_name)

# Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG.
def xav_amir_check_unreached_jtbls(keys: XaiStrList, seen_jtbls: XaiStrSet, fn_name: str):
    if (keys is None):
        return None
    elif (not (head(keys) in seen_jtbls)):
        return (fn_name + ": jump table " + head(keys) + " in metadata is never reached by any verified dispatch")
    else:
        return xav_amir_check_unreached_jtbls(tail(keys), seen_jtbls, fn_name)

# Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
# verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
# `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
def xav_amir_block_succs(b: int, nb: int, bmap: XaiIntListMap, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, fn_name: str, has_jtbl_meta: bool, jtbl_map: XaiJtblMap):
    br = bmap.get(b)
    s = nth(0, br)
    e = nth(1, br)
    last_idx = al_wrap((e - 1))
    ins = al_at(imap, last_idx)
    op = head(ins)
    if al_num_eq(op, 60):
        tlbl = xav_amir_jtbl_find_mov(imap, s, al_wrap((last_idx - 1)), nth(1, ins), 3)
        if (not (tlbl is None)):
            if al_truthy(has_jtbl_meta):
                if (not (tlbl in jtbl_map)):
                    return (None, None, (fn_name + "@" + str(last_idx) + ": jump-table dispatch " + tlbl + " missing from jump-table metadata"), None)
                else:
                    js = jtbl_map.get(tlbl)
                    if (js is None):
                        return (None, None, (fn_name + "@" + str(last_idx) + ": empty jump-table target list for " + tlbl), None)
                    else:
                        return (js, True, None, tlbl)
            else:
                js = xav_amir_collect_xjta_loop(llist, l2b, None)
                if (js is None):
                    return (None, None, None, None)
                else:
                    return (js, True, None, None)
        else:
            succs, is_jtbl, fall_err = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
            return (succs, is_jtbl, fall_err, None)
    else:
        succs, is_jtbl, fall_err = xav_block_succs(b, nb, bmap, imap, llist, l2b, fn_name)
        return (succs, is_jtbl, fall_err, None)

# Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
# slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
# / `mv-marker-ok` (4096) along `fall-blk`.
def xav_amir_make_edges_fx(succs: XaiIntList, st: list[Any], fall_blk: int, fx_blk: int, fx_mask: int, fx_slot, z_blk: int, z_mask: int, catch_fall_p: bool, mv_fall_p: bool, acc: XaiEdgeList) -> XaiEdgeList:
    if (succs is None):
        return acc
    else:
        sb = head(succs)
        do_fx1 = (al_bool((not al_num_eq(fx_mask, 0))) and al_bool(al_num_eq(sb, fx_blk)))
        do_z = (
            al_bool((not al_truthy(do_fx1))) and
            (al_bool((not al_num_eq(z_mask, 0))) and al_bool(al_num_eq(sb, z_blk)))
        )
        do_fx = (do_fx1 if al_truthy(do_fx1) else do_z)
        em = (fx_mask if al_truthy(do_fx1) else (z_mask if al_truthy(do_z) else 0))
        do_cp = (al_bool(al_num_eq(sb, fall_blk)) if al_truthy(catch_fall_p) else None)
        do_mv = (al_bool(al_num_eq(sb, fall_blk)) if al_truthy(mv_fall_p) else None)
        est = (
            (
                lambda fl0:
                    (
                        lambda fl1:
                            (
                                lambda nfl:
                                    (
                                        lambda aux:
                                            (
                                                lambda fvm:
                                                    (
                                                        lambda nfxm:
                                                            (
                                                                lambda naux:
                                                                    (
                                                                        lambda nnfx:
                                                                            (
                                                                                lambda nvk:
                                                                                    (
                                                                                        lambda rtag:
                                                                                            (
                                                                                                lambda nrs:
                                                                                                    xav_amir_mk_st(nth(0, st), nth(1, st), nfl, nth(3, st), nth(4, st), nvk, nrs, nth(7, st), naux, nnfx, nth(10, st))
                                                                                            )((
                                                                                                    map_put(nth(6, st), fx_slot, sym("fx"))
                                                                                                    if (al_truthy(do_fx1) and
                                                                                                        (not al_num_eq(fvm, 0)) and
                                                                                                        (not (fx_slot is None)) and
                                                                                                        al_truthy(xav_flag_p(fl0, 1)) and
                                                                                                        ((rtag is None) or al_eq(rtag, sym("nfx")) or al_eq(rtag, sym("fx"))))
                                                                                                    else nth(6, st)
                                                                                                ))
                                                                                    )((
                                                                                            (nth(6, st)).get(fx_slot)
                                                                                            if (al_truthy(do_fx1) and (not al_num_eq(fvm, 0)) and (not (fx_slot is None)))
                                                                                            else True
                                                                                        ))
                                                                            )((xav_vk_fx_mask_loop(nth(5, st), fvm, 0) if al_truthy(do_fx) else nth(5, st)))
                                                                    )(((nth(9, st) & nfxm) if al_truthy(do_fx) else nth(9, st)))
                                                            )((
                                                                    xav_amir_pack_aux((aux & 65535), (((aux >> 16) & 65535) | fvm), (((aux >> 32) & 65535) & nfxm))
                                                                    if al_truthy(do_fx)
                                                                    else aux
                                                                ))
                                                    )(((fvm ^ 65535) & 65535))
                                            )((xav_fx_vk_mask(em, st) if al_truthy(do_fx) else 0))
                                    )(nth(8, st))
                            )((xav_flag_set(fl1, 4096) if al_truthy(do_mv) else fl1))
                    )((xav_flag_set(fl0, 2048) if al_truthy(do_cp) else fl0))
            )(nth(2, st))
            if (al_truthy(do_fx) or al_truthy(do_cp) or al_truthy(do_mv))
            else st
        )
        return xav_amir_make_edges_fx(tail(succs), st, fall_blk, fx_blk, fx_mask, fx_slot, z_blk, z_mask, catch_fall_p, mv_fall_p, cons(cons(sb, est), acc))

# Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, catch-ret unwinds, and catch edges.
def xav_amir_wl_loop(wl: XaiIntList, nb: int, bmap: XaiIntListMap, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, in_states: XaiStateMap, fn_name: str, meta_ngc, rt_tbls: list[Any], code_lbls: XaiStrSet, has_jtbl_meta: bool, jtbl_map: XaiJtblMap, seen_jtbls: XaiStrSet, steps: int, eq_m: dict[Any, Any]):
    if (wl is None):
        if al_truthy(has_jtbl_meta):
            uerr = xav_amir_check_unreached_jtbls(map_keys(jtbl_map), seen_jtbls, fn_name)
            if (uerr is None):
                return (True, "OK")
            else:
                return (None, uerr)
        else:
            return (True, "OK")
    elif (steps <= 0):
        return (None, (fn_name + ": AIR MIR CFG verifier exceeded iteration bound"))
    else:
        b = head(wl)
        rem = tail(wl)
        br = bmap.get(b)
        s = nth(0, br)
        e = nth(1, br)
        succs, is_jtbl, fall_err, disp_tlbl = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl_meta, jtbl_map)
        if (not (fall_err is None)):
            return (None, fall_err)
        else:
            seen2 = (seen_jtbls if (disp_tlbl is None) else map_put(seen_jtbls, disp_tlbl, True))
            ok_b, out_st, cedges, err_b = xav_amir_exec_blk(s, e, imap, in_states.get(b), fn_name, meta_ngc, is_jtbl, l2b, rt_tbls, code_lbls, None, None, 0, 0, 0, None)
            if (ok_b is None):
                return (None, err_b)
            else:
                fx_blk, fx_mask, z_blk, z_mask = (
    lambda pre:
        (
            lambda gb, gm:
                (
                    (gb, gm, -1, 0)
                    if (gb >= 0)
                    else (
                        lambda ib, im:
                            (
                                lambda zb, zm:
                                    ((ib, im, zb, zm) if (ib >= 0) else (zb, zm, -1, 0))
                            )(*(xav_zero_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (head(pre) if pairp(pre) else None))))
                    )(*(xav_impl_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (tail(pre) if pairp(pre) else None))))
                )
        )(*(xav_fx_guard_edge(imap, s, e, l2b, al_wrap((b + 1)), (head(pre) if pairp(pre) else None))))
)(eq_m.get(b))
                catch_fall_p = xav_amir_fallthrough_catch_ptr_p(imap, s, e)
                mv_fall_p = xav_amir_fallthrough_mv_marker_p(imap, s, e, l2b, al_wrap((b + 1)))
                fx_slot = (None if (fx_blk < 0) else xav_fx_guard_slot(imap, s, e))
                all_edges = xav_append_fast(xav_amir_make_edges_fx(succs, out_st, al_wrap((b + 1)), fx_blk, fx_mask, fx_slot, z_blk, z_mask, catch_fall_p, mv_fall_p, None), cedges)
                ok_p, is2, wl2, err_p = xav_amir_prop_edges(all_edges, in_states, rem, fn_name)
                if (ok_p is None):
                    return (None, err_p)
                else:
                    return xav_amir_wl_loop(wl2, nb, bmap, imap, llist, l2b, is2, fn_name, meta_ngc, rt_tbls, code_lbls, has_jtbl_meta, jtbl_map, seen2, al_wrap((steps - 1)), eq_m)

# Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
# or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
def xav_amir_has_guard_p(insts: list[Any], min_frame) -> bool:
    if (insts is None):
        return None
    elif (pairp(tail(insts)) and
        pairp(tail(tail(insts))) and
        al_equal(head(insts), [70, 11, 504]) and
        (((min_frame <= 4096) and
                al_equal(nth(1, insts), [22, 4, 11]) and
                al_equal(nth(2, insts), [5, "be", "rt_sb_stack_err"])) or
            (al_equal(nth(1, insts), [28, 11, 11]) and
                pairp(nth(2, insts)) and
                al_equal(head(nth(2, insts)), 5) and
                al_equal(nth(1, nth(2, insts)), "e") and
                pairp(tail(tail(tail(insts)))) and
                al_truthy((
                    lambda lok, r3:
                        (
                            True
                            if (al_equal(head(r3), [7, "rt_sb_stack_err"]) and
                                pairp(tail(r3)) and
                                al_equal(nth(1, r3), [0, lok]))
                            else (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                al_equal(nth(1, r3), [5, "b", "rt_sb_stack_err"]) and
                                                                (
                                                                    al_equal(nth(2, r3), [22, 4, 11]) and
                                                                    (al_equal(nth(3, r3), [5, "be", "rt_sb_stack_err"]) and al_equal(nth(4, r3), [0, lok]))
                                                                )
                                                            )
                                                            if al_truthy((
                                                                lambda imm:
                                                                    (
                                                                        numberp(imm) and
                                                                        (al_bool((not f64p(imm))) and (al_bool((imm > 4096)) and al_bool((imm >= min_frame))))
                                                                    )
                                                            )(nth(2, head(r3))))
                                                            else None
                                                        )
                                                        if al_equal(nth(1, head(r3)), 11)
                                                        else None
                                                    )
                                                    if al_equal(head(head(r3)), 11)
                                                    else None
                                                )
                                                if pairp(head(r3))
                                                else None
                                            )
                                            if pairp(tail(tail(tail(tail(r3)))))
                                            else None
                                        )
                                        if pairp(tail(tail(tail(r3))))
                                        else None
                                    )
                                    if pairp(tail(tail(r3)))
                                    else None
                                )
                                if pairp(tail(r3))
                                else None
                            )
                        )
                )(nth(2, nth(2, insts)), tail(tail(tail(insts)))))))):
        return True
    else:
        return xav_amir_has_guard_p(tail(insts), min_frame)

# Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls])
def xav_amir_verify_fn(fent, fn_entries: XaiStrSet, rt_tbls: list[Any], code_lbls: XaiStrSet):
    flen = (xav_list_len(fent) if pairp(fent) else -1)
    if (not (al_num_eq(flen, 5) or al_num_eq(flen, 6))):
        return (None, "malformed AIR MIR function entry", 0)
    else:
        fn_name = str(nth(0, fent))
        meta_ngc = nth(1, fent)
        tot_bytes = nth(2, fent)
        noguard_p = nth(3, fent)
        insts = nth(4, fent)
        has_jtbl_meta = al_bool(al_num_eq(flen, 6))
        req_frame = ((tot_bytes + 16) if (numberp(tot_bytes) and (not f64p(tot_bytes)) and (tot_bytes > 0)) else 0)
        if ((insts is None) or
            (xav_list_len(insts) < 1) or
            (not pairp(head(insts))) or
            (not al_equal(head(head(insts)), 0))):
            return (None, (fn_name + ": AIR MIR function must start with (0 fn-lbl)"), 0)
        elif ((noguard_p is None) and (not al_truthy(xav_amir_has_guard_p(insts, req_frame)))):
            return (None, (fn_name + ": missing entry stack guard (gs:[504])"), 0)
        else:
            local_lbls = xav_collect_labels_loop(insts, {})
            berr = xav_amir_check_bounds_loop(insts, 0, fn_name, local_lbls, fn_entries)
            if (not (berr is None)):
                return (None, berr, 0)
            else:
                idx_res = xav_index_fn(insts)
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
                if al_truthy(has_jtbl_meta):
                    jok, jerr, jtbl_map, claimed = xav_amir_build_jtbl_map(nth(5, fent), l2b, fn_name, {}, {})
                    if (jok is None):
                        return (None, jerr, n)
                    else:
                        cerr = xav_amir_check_unclaimed_jtbl_lbls(llist, claimed, fn_name)
                        if (not (cerr is None)):
                            return (None, cerr, n)
                        else:
                            ok, msg = xav_amir_wl_loop([0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, True, jtbl_map, {}, 40000, xav_amir_copy_eq(n, nb, bmap, imap, llist, l2b, fn_name, True, jtbl_map))
                            if al_truthy(ok):
                                return (True, "OK", n)
                            else:
                                return (None, msg, n)
                else:
                    ok, msg = xav_amir_wl_loop([0], nb, bmap, imap, llist, l2b, in0, fn_name, meta_ngc, rt_tbls, code_lbls, None, {}, {}, 40000, xav_amir_copy_eq(n, nb, bmap, imap, llist, l2b, fn_name, None, {}))
                    if al_truthy(ok):
                        return (True, "OK", n)
                    else:
                        return (None, msg, n)

# Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
def xav_amir_collect_entries(fents: list[Any], m: XaiStrSet) -> XaiStrSet:
    if (fents is None):
        return m
    else:
        fe = head(fents)
        nm = (str(nth(0, fe)) if pairp(fe) else None)
        return xav_amir_collect_entries(tail(fents), (m if (nm is None) else map_put(m, xav_lbl_key(nm), True)))

# Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
def xav_amir_verify_fns_loop(fents: list[Any], fn_entries: XaiStrSet, rt_tbls: list[Any], code_lbls: XaiStrSet, nf: int, ni: int):
    if (fents is None):
        return (True, "OK", nf, ni)
    else:
        ok, msg, cnt = xav_amir_verify_fn(head(fents), fn_entries, rt_tbls, code_lbls)
        if (ok is None):
            return (None, msg, nf, ni)
        else:
            return xav_amir_verify_fns_loop(tail(fents), fn_entries, rt_tbls, code_lbls, al_wrap((nf + 1)), al_wrap((ni + cnt)))

# Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
# AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
# non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
def xav_ir_shape_err(insts, idx: int, what: str, max_op: int):
    if (insts is None):
        return None
    elif (not pairp(insts)):
        return (what + ": instruction stream is not a proper list")
    elif al_truthy((
        lambda ins:
            al_bool((not (pairp(ins) and
                (xav_list_len(ins) > 0) and
                numberp(head(ins)) and
                (head(ins) >= 0) and
                (head(ins) <= max_op))))
    )(head(insts))):
        return (what + "@" + str(idx) + ": malformed IR instruction (expected a proper list headed by an opcode 0.." + str(max_op) + "): " + str(head(insts)))
    else:
        return xav_ir_shape_err(tail(insts), al_wrap((idx + 1)), what, max_op)

# True when `xs` is a proper list of label strings.
def xav_amir_jtbl_strs_ok_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif (not stringp(head(xs))):
        return None
    else:
        return xav_amir_jtbl_strs_ok_p(tail(xs))

# Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
# `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
def xav_amir_jtbls_shape_err(jtbls, fn_name: str):
    if (jtbls is None):
        return None
    elif (not pairp(jtbls)):
        return (fn_name + ": malformed AIR MIR jump-table metadata (expected proper list)")
    else:
        jt = head(jtbls)
        if (pairp(jt) and
            (xav_list_len(jt) >= 2) and
            stringp(head(jt)) and
            al_truthy(xav_str_starts_with_p(head(jt), "xjtbl_")) and
            al_truthy(xav_amir_jtbl_strs_ok_p(tail(jt)))):
            return xav_amir_jtbls_shape_err(tail(jtbls), fn_name)
        else:
            return (fn_name + ": malformed AIR MIR jump-table entry: " + str(jt))

# AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
# nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
# instruction (opcodes in 0..179), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
def xav_amir_shape_err(fents):
    if (not pairp(fents)):
        return None
    else:
        fe = head(fents)
        flen = (xav_list_len(fe) if pairp(fe) else -1)
        ok_ent = (al_bool(al_num_eq(flen, 5)) or al_bool(al_num_eq(flen, 6)))
        ngc = (nth(1, fe) if al_truthy(ok_ent) else 0)
        e = (None if (not al_truthy(ok_ent)) else ((str(nth(0, fe)) + ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): " + str(ngc)) if (not (numberp(ngc) and (ngc >= 0) and (ngc <= 2147483647))) else (
            lambda ie:
                (ie if (not (ie is None)) else (xav_amir_jtbls_shape_err(nth(5, fe), str(nth(0, fe))) if al_num_eq(flen, 6) else None))
        )(xav_ir_shape_err(nth(4, fe), 0, str(nth(0, fe)), 179))))
        if (e is None):
            return xav_amir_shape_err(tail(fents))
        else:
            return e

# Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
# diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
def xav_amir_dump_shape_err(form):
    if (not al_num_eq(xav_list_len(form), 5)):
        return "malformed xa-air-mir-dump (expected 5 elements)"
    elif ((nth(2, form) is None) and (nth(3, form) is None) and (nth(4, form) is None)):
        return "empty xa-air-mir-dump (no AIR or MIR input)"
    else:
        e = xav_amir_shape_err(nth(4, form))
        if (e is None):
            return None
        else:
            return ("[" + str(nth(1, form)) + " MIR] " + e)

# Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
def xav_verify_air_form_rt(form, rt_tbls: list[Any]):
    if (not pairp(form)):
        return (None, "AIR dump root must be a list", 0, 0, 0)
    elif al_equal(xav_air_id(head(form)), "air-module"):
        ok, msg, nf = xav_air_verify_mod(form)
        return (ok, msg, nf, 0, 0)
    elif al_equal(xav_air_id(head(form)), "xa-air-mir-dump"):
        serr = xav_amir_dump_shape_err(form)
        if (not (serr is None)):
            return (None, serr, 0, 0, 0)
        else:
            mode = nth(1, form)
            hmod = nth(2, form)
            lmod = nth(3, form)
            mir_fns = nth(4, form)
            ok_h, msg_h, nf_h = (
    (True, "OK", 0)
    if (hmod is None)
    else xav_air_verify_mod_opts(hmod, al_bool((mir_fns is None)))
)
            if (ok_h is None):
                return (None, ("[" + str(mode) + " AIR-H] " + msg_h), 0, 0, 0)
            else:
                ok_l, msg_l, nf_l = (
    (True, "OK", 0)
    if (lmod is None)
    else xav_air_verify_mod_opts(lmod, al_bool((mir_fns is None)))
)
                if (ok_l is None):
                    return (None, ("[" + str(mode) + " AIR-L] " + msg_l), nf_h, 0, 0)
                elif ((not (mir_fns is None)) and (xav_list_len(mir_fns) < 0)):
                    return (None, ("[" + str(mode) + " MIR] malformed mir-fns list (dotted tail)"), al_wrap((nf_h + nf_l)), 0, 0)
                else:
                    fn_entries = xav_amir_collect_entries(mir_fns, {})
                    code_lbls = xav_amir_collect_code_lbls(mir_fns, {})
                    ok_m, msg_m, m_fns, m_insts = (
    (True, "OK", 0, 0)
    if (mir_fns is None)
    else xav_amir_verify_fns_loop(mir_fns, fn_entries, rt_tbls, code_lbls, 0, 0)
)
                    if (ok_m is None):
                        return (None, ("[" + str(mode) + " MIR] " + msg_m), al_wrap((nf_h + nf_l)), m_fns, m_insts)
                    else:
                        return (True, "OK", al_wrap((nf_h + nf_l)), m_fns, m_insts)
    else:
        return (None, ("unknown AIR dump head: " + str(head(form))), 0, 0, 0)

# Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
# runtime tables (trailing forms are rejected rather than silently left unverified).
# !caps: (!fs-ro !try)
def xav_verify_air_file_rt(air_path: str, rt_tbls: list[Any]) -> tuple[bool, str, int, int, int]:
    if (not al_truthy(xav_file_exists_p(air_path))):
        return (None, ("AIR file not found: " + air_path), 0, 0, 0)
    else:
        rf = xa_try((lambda : read_file(air_path)))
        if (not (vecp(rf) and al_eq(al_at(rf, 0), sym("ok")))):
            return (None, ("AIR parse error in " + air_path + ": " + str(al_at(rf, 1))), 0, 0, 0)
        else:
            pr = xa_try((lambda : parse_lisp(al_at(rf, 1))))
            if (not (vecp(pr) and al_eq(al_at(pr, 0), sym("ok")))):
                return (None, ("AIR parse error in " + air_path + ": " + str(al_at(pr, 1))), 0, 0, 0)
            else:
                forms = al_at(pr, 1)
                if (forms is None):
                    return (None, ("empty AIR file: " + air_path), 0, 0, 0)
                elif (not (tail(forms) is None)):
                    return (None, ("unexpected top-level forms after the AIR dump in " + air_path), 0, 0, 0)
                else:
                    return xav_verify_air_form_rt(head(forms), rt_tbls)

# Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
# !caps: (!fs-ro !try)
def xav_verify_air_file(air_path: str) -> tuple[bool, str, int, int, int]:
    return xav_verify_air_file_rt(air_path, xav_make_rt_tables())

# Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
# runtime tables, like xav-verify-lisp-air-rt.
# !caps: (!fs-ro !exec !try)
def xav_verify_lisp_air_o2_rt(comp: str, lisp_path: str, td: str, tag: str, rt_tbls: list[Any]):
    ap = xav_path_join(td, (tag + ".airdump"))
    ok_d, msg_d = xav_run_cmd([comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lisp_path, "--arg", ap], ("dump-air-o2 " + tag))
    if (ok_d is None):
        return (None, msg_d, 0, 0, 0)
    else:
        return xav_verify_air_file_rt(ap, rt_tbls)

# Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
# !caps: (!fs-ro !exec !try)
def xav_verify_lisp_air_rt(comp: str, lisp_path: str, td: str, tag: str, m4b_p: bool, rt_tbls: list[Any]):
    ap = xav_path_join(td, (tag + ".airdump"))
    fn_name = ("xa-dump-air-m4b-mir-to" if al_truthy(m4b_p) else "xa-dump-air-mir-to")
    ok_d, msg_d = xav_run_cmd([comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ap], ("dump-air " + tag))
    if (ok_d is None):
        return (None, msg_d, 0, 0, 0)
    else:
        return xav_verify_air_file_rt(ap, rt_tbls)

# Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
# macro
def xav_amir_neg(name, fn_lbl, meta_ngc, noguard, *insts):
    return [sym("cons"), name, [sym("list"), [sym("quote"), sym("xa-air-mir-dump")], "neg", None, None, [sym("list"), [sym("list"), fn_lbl, meta_ngc, 80, noguard, [sym("list"), *insts]]]]]

# Helper for AIR negative MIR cases carrying explicit 6th-element jump-table target metadata.
# macro
def xav_amir_neg_jtbl(name, fn_lbl, meta_ngc, noguard, jtbls, *insts):
    return [sym("cons"), name, [sym("list"), [sym("quote"), sym("xa-air-mir-dump")], "neg", None, None, [sym("list"), [sym("list"), fn_lbl, meta_ngc, 80, noguard, [sym("list"), *insts], jtbls]]]]

# Return the built-in suite of fault-injected AIR-H/AIR-L (CFG, dominance, Rule P1) and lowered x86-64 MIR (R1-R4, laundering, jump-table) negative test cases.
def xav_air_negative_tests():
    return [
        cons(
            "air-neg-missing-term",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-mid-block-term",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("ret"), sym("x")],
                        [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]],
                        [sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-bad-jump-target",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("jump"), sym("nonexistent_blk")]]
                ]
            ]
        ),
        cons(
            "air-neg-bad-br-target",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("c"), sym("b1")], [sym("l.eq"), [sym("i"), 1], [sym("i"), 1]]],
                        [sym("br"), sym("c"), sym("ok_blk"), sym("missing_else")]
                    ],
                    [sym("block"), sym("ok_blk"), None, [sym("ret"), sym("x")]]
                ]
            ]
        ),
        cons(
            "air-neg-bad-block-arity",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("jump"), sym("join"), sym("x"), sym("x")]
                    ],
                    [sym("block"), sym("join"), [[sym("y"), sym("val")]], [sym("ret"), sym("y")]]
                ]
            ]
        ),
        cons(
            "air-neg-dup-ssa-def",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]],
                        [sym("="), [sym("v0"), sym("i64")], [sym("l.add"), sym("v0"), [sym("i"), 1]]],
                        [sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-undef-ssa-use",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("v0"), sym("i64")], [sym("l.add"), sym("ghost_var"), [sym("i"), 1]]],
                        [sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-non-dom-use",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("c"), sym("b1")], [sym("l.eq"), [sym("i"), 1], [sym("i"), 1]]],
                        [sym("br"), sym("c"), sym("left"), sym("right")]
                    ],
                    [
                        sym("block"),
                        sym("left"),
                        None,
                        [sym("="), [sym("lv"), sym("i64")], [sym("l.val.bits"), sym("x")]],
                        [sym("jump"), sym("merge")]
                    ],
                    [sym("block"), sym("right"), None, [sym("jump"), sym("merge")]],
                    [
                        sym("block"),
                        sym("merge"),
                        None,
                        [sym("="), [sym("bad"), sym("i64")], [sym("l.add"), sym("lv"), [sym("i"), 1]]],
                        [sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-ptr-across-safepoint",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
                        [
                            sym("="),
                            [sym("r"), sym("val")],
                            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                        ],
                        [
                            sym("="),
                            [sym("w"), sym("i64")],
                            [sym("l.load"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 0]]
                        ],
                        [sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-untagged-alloc",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("p"), sym("ptr")], [sym("l.alloc"), [sym("i"), 24], [sym("i"), 0]]],
                        [
                            sym("="),
                            [sym("r"), sym("val")],
                            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                        ],
                        [sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-ptr-passed-to-call",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
                        [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_b_print")], sym("p")]],
                        [sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-ptr-tailcall",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
                        [sym("tailcall.rt"), [sym("sym"), sym("rt_b_print")], sym("p")]
                    ]
                ]
            ]
        ),
        cons(
            "air-neg-p1-lying-callee-attrs",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("g"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("c"), sym("val")], [sym("h.cons"), sym("x"), sym("x")]],
                        [sym("ret"), sym("c")]
                    ]
                ],
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
                        [sym("="), [sym("r"), sym("val")], [sym("call"), [sym("sym"), sym("g")], sym("x")]],
                        [
                            sym("="),
                            [sym("w"), sym("i64")],
                            [sym("l.load"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 0]]
                        ],
                        [sym("ret"), sym("r")]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-fallthrough-eof", "xfn_aneg12", 0, True, [0, "xfn_aneg12"], [4, 0, 8]),
        xav_amir_neg("air-mir-neg-bad-jmp-target", "xfn_aneg13", 0, True, [0, "xfn_aneg13"], [7, 9999], [21]),
        xav_amir_neg("air-mir-neg-missing-guard", "xfn_aneg14", 0, None, [0, "xfn_aneg14"], [4, 0, 8], [21]),
        xav_amir_neg("air-mir-neg-stack-merge", "xfn_aneg15", 0, True, [0, "xfn_aneg15"], [10, 7, 0], [5, "e", 1], [18, 0], [0, 1], [21]),
        xav_amir_neg("air-mir-neg-r1-raw-gc-slot", "xfn_aneg16", 2, True, [0, "xfn_aneg16"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [92, 0, 7], [93, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r1-raw-root-reg", "xfn_aneg17", 1, True, [0, "xfn_aneg17"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [140, "e", 3], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r2-float-in-gc", "xfn_aneg18", 2, True, [0, "xfn_aneg18"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [92, 0, 7], [96, 5, -24, 0], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r3-dirty-rbx", "xfn_aneg19", 1, True, [0, "xfn_aneg19"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 3, 16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r3-write-retaddr", "xfn_aneg20", 1, True, [0, "xfn_aneg20"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 0, 0], [3, 5, 8, 0], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r4-unframed-gc", "xfn_aneg21", 0, True, [0, "xfn_aneg21"], [12, 4, 8], [9, "rt_b_cons"], [11, 4, 8], [21]),
        xav_amir_neg("air-mir-neg-r4-nslots-oob", "xfn_aneg22", 40, True, [0, "xfn_aneg22"], [18, 5], [1, 5, 4], [20, 40], [18, 3], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-launder-shr8-sub8", "xfn_aneg23", 2, True, [0, "xfn_aneg23"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-launder-nil-imul", "xfn_aneg24", 2, True, [0, "xfn_aneg24"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [4, 11, 2], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-launder-or-fx-nil", "xfn_aneg24b", 2, True, [0, "xfn_aneg24b"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [4, 1, 7], [25, 0, 1], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-launder-lea-fx-disp", "xfn_aneg24c", 2, True, [0, "xfn_aneg24c"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [14, 0, 0, 3], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-jtbl-clobber-spoof", "xfn_aneg25", 1, True, [0, "xfn_aneg25"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [15, 11, "xjtbl_0"], [44, 11, 11, 0], [4, 11, 12345], [60, 11], [0, "xjta_0"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-self-fallthrough", "xfn_aneg26", 2, True, [0, "xfn_aneg26"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [1, 11, 0], [31, 11, 7], [28, 11, 11], [5, "ne", 1], [0, 1], [4, 11, 2], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r1-atomic-gc-slot", "xfn_aneg27", 2, True, [0, "xfn_aneg27"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 1], [72, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-hdr-mask-rbp-launder", "xfn_aneg28", 2, True, [0, "xfn_aneg28"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -1], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-nongc-call-clobbers-r12b", "xfn_aneg29", 2, True, [0, "xfn_aneg29"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 10, 12, 16], [9, "rt_b_equal"], [1, 12, 10], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-nongc-call-clobbers-amask", "xfn_aneg30", 2, True, [0, "xfn_aneg30"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 10, 12], [9, "rt_b_equal"], [11, 10, 1], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-call-clobbered-rcx-gc-slot", "xfn_aneg31", 2, True, [0, "xfn_aneg31"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [9, "rt_b_cons"], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32", 2, True, [0, "xfn_aneg32"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 10, 12, -4096], [14, 12, 10, 8], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r5-8-add-rsp-smash", "xfn_aneg33", 2, True, [0, "xfn_aneg33"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [11, 4, 88], [20, 999999], [12, 4, 80], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r5-9-corrupt-gc-ptr", "xfn_aneg34", 2, True, [0, "xfn_aneg34"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [11, 0, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r5-9-codeptr-gc", "xfn_aneg35", 2, True, [0, "xfn_aneg35"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [15, 0, "xfn_aneg35"], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-h1-epilogue-add-rsp-rbp", "xfn_aneg36", 1, True, [0, "xfn_aneg36"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [2, 3, 5, -16], [1, 4, 5], [11, 4, 8], [18, 0], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-h1-preframe-pop-rbp", "xfn_aneg37", 0, True, [0, "xfn_aneg37"], [18, 5], [19, 0], [18, 0], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-h3-and-ri-tag-forge", "xfn_aneg38", 2, True, [0, "xfn_aneg38"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [31, 0, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-h3-not-r-tag-forge", "xfn_aneg39", 2, True, [0, "xfn_aneg39"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [62, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-h3-neg-nil-tag-forge", "xfn_aneg40", 2, True, [0, "xfn_aneg40"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [61, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-h3-lea-sib-nil-forge", "xfn_aneg41", 2, True, [0, "xfn_aneg41"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [148, 0, 0, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rev-m2-xstr-code-lbl", "xfn_aneg42", 2, True, [0, "xfn_aneg42"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [0, "xstr_mir_code"], [15, 0, "xstr_mir_code"], [11, 0, 2], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-count-covers-uninit", "xfn_aneg43", 4, True, [0, "xfn_aneg43"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -8, 4], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-count-covers-stale", "xfn_aneg44", 4, True, [0, "xfn_aneg44"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 0, 8], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [142, 5, -8, 4], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-count-below-roots", "xfn_aneg45", 4, True, [0, "xfn_aneg45"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -8, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-live-slot-uncounted", "xfn_aneg46", 4, True, [0, "xfn_aneg46"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-read-never-written", "xfn_aneg47", 4, True, [0, "xfn_aneg47"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-merge-raw-in-scanned-slot", "xfn_aneg48", 4, True, [0, "xfn_aneg48"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -40, 7], [10, 7, 0], [5, "e", 1], [142, 5, -8, 4], [0, 1], [4, 0, 1], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-staged-outside-window", "xfn_aneg49", 4, True, [0, "xfn_aneg49"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -40, 7], [14, 6, 5, -40], [4, 7, 1], [9, "rt_b_list"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-count-above-limit", "xfn_aneg50", 60, True, [0, "xfn_aneg50"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 512], [142, 5, -8, 55], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-stale-movss-launder", "xfn_aneg51", 4, True, [0, "xfn_aneg51"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [92, 0, 0], [115, 5, -40, 0], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-unaligned-movsd-stale", "xfn_aneg52", 5, True, [0, "xfn_aneg52"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -48, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [92, 0, 0], [96, 5, -44, 0], [2, 0, 5, -48], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-partial-gpr-below-window", "xfn_aneg53", 5, True, [0, "xfn_aneg53"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 0, 8], [3, 5, -40, 0], [3, 5, -48, 0], [142, 5, -8, 4], [4, 1, 12345], [136, 5, -48, 1], [142, 5, -8, 5], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [4, 0, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        cons(
            "air-neg-catch-nonhandler",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("h.catch.enter"), [sym("blk"), sym("hnd")]],
                        [sym("h.catch.exit")],
                        [sym("ret"), sym("x")]
                    ],
                    [sym("block"), sym("hnd"), [[sym("y"), sym("val")]], [sym("ret"), sym("y")]]
                ]
            ]
        ),
        cons(
            "air-neg-catch-ptr-param",
            [
                sym("air-module"),
                sym("m"),
                [
                    sym("func"),
                    sym("f"),
                    [[sym("x"), sym("val")]],
                    sym("->"),
                    [sym("val")],
                    [
                        sym("block"),
                        sym("entry"),
                        [[sym("x"), sym("val")]],
                        [sym("h.catch.enter"), [sym("blk"), sym("hnd")]],
                        [sym("h.catch.exit")],
                        [sym("ret"), sym("x")]
                    ],
                    [
                        sym("block"),
                        sym("hnd"),
                        [[sym("p"), sym("ptr")]],
                        [sym("attrs"), sym("handler")],
                        [sym("ret"), sym("x")]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-untag-rbp-launder", "xfn_aneg55", 2, True, [0, "xfn_aneg55"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 11, 5, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-untag-raw-launder", "xfn_aneg56", 2, True, [0, "xfn_aneg56"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 11, 12345], [11, 11, -5], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-untag-fx-launder", "xfn_aneg57", 2, True, [0, "xfn_aneg57"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 11, 16], [11, 11, -5], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-untag-rbp-copy", "xfn_aneg58", 2, True, [0, "xfn_aneg58"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 11, 5], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-untag-r13-copy", "xfn_aneg59", 2, True, [0, "xfn_aneg59"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 11, 13], [11, 11, -5], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-fallthrough", "xfn_aneg60", 3, True, [0, "xfn_aneg60"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [2, 5, 9, 8], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-no-catch-prov", "xfn_aneg61", 3, True, [0, "xfn_aneg61"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 9, 0], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [60, 11]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-r9-clobbered", "xfn_aneg62", 3, True, [0, "xfn_aneg62"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [4, 9, 123], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [60, 11]),
        xav_amir_neg("air-mir-neg-n22-rbp-write-bad-merge", "xfn_aneg63", 3, True, [0, "xfn_aneg63"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [10, 7, 0], [5, "e", ".Ln22_bad"], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [7, ".Ln22_join"], [0, ".Ln22_bad"], [4, 9, 0], [0, ".Ln22_join"], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [60, 11]),
        xav_amir_neg("air-mir-neg-n22-tail-missing-jmp", "xfn_aneg64", 3, True, [0, "xfn_aneg64"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [21]),
        xav_amir_neg("air-mir-neg-n22-arena-and-rsp-no-prov", "xfn_aneg65", 3, True, [0, "xfn_aneg65"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 9, 0], [18, 7], [18, 2], [18, 1], [18, 8], [18, 9], [1, 10, 4], [31, 4, -16], [18, 10], [12, 4, 8], [2, 7, 9, 8], [1, 6, 9], [9, "rt_arena_unwind_to"], [11, 4, 8], [19, 10], [1, 4, 10], [19, 9], [19, 8], [19, 1], [19, 2], [19, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-n22-arena-wrong-callee", "xfn_aneg66", 3, True, [0, "xfn_aneg66"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [18, 7], [18, 2], [18, 1], [18, 8], [18, 9], [1, 10, 4], [31, 4, -16], [18, 10], [12, 4, 8], [2, 7, 9, 8], [1, 6, 9], [9, "rt_b_cons"], [11, 4, 8], [19, 10], [1, 4, 10], [19, 9], [19, 8], [19, 1], [19, 2], [19, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-n22-mv-recv-unguarded-rdx", "xfn_aneg67", 3, True, [0, "xfn_aneg67"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [15, 0, ".Lh58"], [7, ".Lend58"], [0, ".Lh58"], [1, 3, 2], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [0, ".Lend58"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-n22-mv-cmov-raw-launder", "xfn_aneg68", 3, True, [0, "xfn_aneg68"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [15, 0, ".Lh59"], [7, ".Lend59"], [0, ".Lh59"], [70, 11, 224], [22, 11, 4], [5, "ne", ".Lend59"], [70, 11, 216], [4, 2, 1], [4, 0, 7], [10, 11, 1], [76, "le", 2, 0], [1, 3, 2], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [0, ".Lend59"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-own-arm-raw", "xfn_aneg69", 2, True, [["xjtbl_3", "xjtd_1", "xjta_2"], ["xjtbl_6", "xjtd_4", "xjta_5"]], [0, "xfn_aneg69"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjtd_1"], [7, ".Lj69"], [0, "xjta_2"], [7, ".Lj69"], [0, ".Lj69"], [4, 0, 13], [15, 11, "xjtbl_6"], [44, 11, 11, 0], [60, 11], [0, "xjtd_4"], [7, ".Le69"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le69"], [0, ".Le69"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-alias-raw", "xfn_aneg70", 2, True, [["xjtbl_4", "xjtd_2", "xjta_3", "xjta_b_1"]], [0, "xfn_aneg70"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [15, 11, "xjtbl_4"], [44, 11, 11, 0], [4, 0, 13], [60, 11], [0, "xjtd_2"], [7, ".Le70"], [0, "xjta_3"], [7, ".Le70"], [0, "xjta_b_1"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le70"], [0, ".Le70"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        cons(
            "air-mir-neg-cond-tail-framed",
            [
                sym("xa-air-mir-dump"),
                "neg",
                None,
                None,
                [
                    ["xfn_actgt71", 0, 80, True, [[0, "xfn_actgt71"], [4, 0, 8], [21]]],
                    [
                        "xfn_aneg71",
                        3,
                        80,
                        True,
                        [
                            [0, "xfn_aneg71"],
                            [18, 5],
                            [1, 5, 4],
                            [20, 3],
                            [18, 3],
                            [18, 14],
                            [18, 15],
                            [13, 7, 7],
                            [5, "e", "xfn_actgt71"],
                            [2, 15, 5, -32],
                            [2, 14, 5, -24],
                            [2, 3, 5, -16],
                            [1, 4, 5],
                            [19, 5],
                            [21]
                        ]
                    ]
                ]
            ]
        ),
        cons(
            "air-mir-neg-cond-tail-rbp-saved",
            [
                sym("xa-air-mir-dump"),
                "neg",
                None,
                None,
                [
                    ["xfn_actgt72", 0, 80, True, [[0, "xfn_actgt72"], [4, 0, 8], [21]]],
                    [
                        "xfn_aneg72",
                        0,
                        80,
                        True,
                        [[0, "xfn_aneg72"], [18, 5], [13, 7, 7], [5, "e", "xfn_actgt72"], [19, 5], [4, 0, 8], [21]]
                    ]
                ]
            ]
        ),
        cons(
            "air-mir-neg-cond-tail-dirty-rbx",
            [
                sym("xa-air-mir-dump"),
                "neg",
                None,
                None,
                [
                    ["xfn_actgt73", 0, 80, True, [[0, "xfn_actgt73"], [4, 0, 8], [21]]],
                    [
                        "xfn_aneg73",
                        1,
                        80,
                        True,
                        [
                            [0, "xfn_aneg73"],
                            [18, 5],
                            [1, 5, 4],
                            [20, 1],
                            [18, 3],
                            [12, 4, 64],
                            [4, 3, 16],
                            [1, 4, 5],
                            [19, 5],
                            [13, 7, 7],
                            [5, "e", "xfn_actgt73"],
                            [4, 0, 8],
                            [21]
                        ]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-cond-tail-not-entry", "xfn_aneg74", 0, True, [0, "xfn_aneg74"], [13, 7, 7], [5, "e", "xfn_nowhere74"], [4, 0, 8], [21]),
        xav_amir_neg("air-mir-neg-funcall-mv-unclamped-rdx", "xfn_aneg75", 4, True, [0, "xfn_aneg75"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [4, 7, 8], [14, 6, 5, -40], [9, "rt_b_funcall"], [3, 5, -40, 2], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp0-launder", "xfn_aneg76", 2, True, [0, "xfn_aneg76"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 11, 5, 0], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-tls16-launder", "xfn_aneg77", 2, True, [0, "xfn_aneg77"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [70, 11, 16], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-uninit-launder", "xfn_aneg78", 2, True, [0, "xfn_aneg78"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 11, 5, -40], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-hdr-word-launder", "xfn_aneg79", 2, True, [0, "xfn_aneg79"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, -5], [14, 11, 0, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-retaddr-gc-slot", "xfn_aneg80", 2, True, [0, "xfn_aneg80"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-sib-frame-retaddr", "xfn_aneg81", 2, True, [0, "xfn_aneg81"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 1], [44, 0, 5, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-hdr-gc-slot", "xfn_aneg82", 2, True, [0, "xfn_aneg82"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, -5], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-pop-uninit", "xfn_aneg83", 2, True, [0, "xfn_aneg83"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [19, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-shape-bigint-opcode", "xfn_aneg84", 0, True, [0, "xfn_aneg84"], [99999999999999999999999999999999, 1], [21]),
        xav_amir_neg("air-mir-neg-shape-bigint-meta-ngc", "xfn_aneg85", 99999999999999999999999999999999, True, [0, "xfn_aneg85"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-jtbl-nometa-unnumbered-arm", "xfn_aneg86", 2, True, [0, "xfn_aneg86"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le86"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le86"], [0, ".Le86"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-jtbl-nometa-cross-table", "xfn_aneg87", 2, True, [0, "xfn_aneg87"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Lj87"], [0, ".Lj87"], [4, 0, 8], [15, 11, "xjtbl_6"], [44, 11, 11, 0], [60, 11], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le87"], [0, ".Le87"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-unaccounted-arm", "xfn_aneg88", 2, True, [["xjtbl_3", "xjta_2"]], [0, "xfn_aneg88"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le88"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le88"], [0, ".Le88"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-missing-table", "xfn_aneg89", 2, True, None, [0, "xfn_aneg89"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le89"], [0, ".Le89"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-unreached-table", "xfn_aneg90", 2, True, [["xjtbl_3", "xjta_2"], ["xjtbl_99", "xjta_5"]], [0, "xfn_aneg90"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le90"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le90"], [0, ".Le90"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg_jtbl("air-mir-neg-jtbl-meta-unknown-target", "xfn_aneg91", 2, True, [["xjtbl_3", "xjta_2", "xjta_999"]], [0, "xfn_aneg91"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le91"], [0, ".Le91"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-imul-mov-imm-param", "xfn_aneg92", 2, True, [0, "xfn_aneg92"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 3], [37, 7, 1], [3, 5, -24, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-imul-mov-imm-any", "xfn_aneg93b", 2, True, [0, "xfn_aneg93b"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 7, 6, 0], [4, 1, 3], [37, 7, 1], [3, 5, -24, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-imul-mov-imm-bigint-odd", "xfn_aneg93", 2, True, [0, "xfn_aneg93"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 4611686018427387905], [37, 7, 1], [3, 5, -24, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-tc-unaligned-233", "xfn_aneg94", 2, True, [0, "xfn_aneg94"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [70, 0, 233], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-tc-unaligned-260-launder", "xfn_aneg95", 2, True, [0, "xfn_aneg95"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [70, 11, 260], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-overlap-launder", "xfn_aneg96", 2, True, [0, "xfn_aneg96"], [18, 0], [2, 11, 4, 1], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [19, 1], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-overlap-direct", "xfn_aneg97", 2, True, [0, "xfn_aneg97"], [18, 0], [2, 0, 4, 1], [19, 1], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-copy-retaddr", "xfn_aneg98", 2, True, [0, "xfn_aneg98"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [2, 0, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-lea-retaddr", "xfn_aneg99", 2, True, [0, "xfn_aneg99"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 0, 5, 8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-add-retaddr", "xfn_aneg100", 2, True, [0, "xfn_aneg100"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [11, 0, 8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-sub-retaddr", "xfn_aneg101", 2, True, [0, "xfn_aneg101"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [12, 0, -8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-copy", "xfn_aneg102", 2, True, [0, "xfn_aneg102"], [1, 0, 4], [2, 0, 0, 0], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-copy-launder", "xfn_aneg103", 2, True, [0, "xfn_aneg103"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 11, 5], [2, 11, 11, 8], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rsp-copy-across-frame", "xfn_aneg104", 2, True, [0, "xfn_aneg104"], [1, 0, 4], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-chain-saved-rbp", "xfn_aneg105", 2, True, [0, "xfn_aneg105"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [1, 1, 0], [2, 0, 1, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-cmov-copy", "xfn_aneg106", 2, True, [0, "xfn_aneg106"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [13, 7, 7], [76, "e", 0, 5], [2, 0, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-add-rr", "xfn_aneg107", 2, True, [0, "xfn_aneg107"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [23, 0, 7], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-and-raw", "xfn_aneg108", 2, True, [0, "xfn_aneg108"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [31, 0, -8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-rbp-lea-sib", "xfn_aneg109", 2, True, [0, "xfn_aneg109"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [148, 0, 5, 7, 3, 0], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-r203-unframed-rsp-unaligned", "xfn_aneg110", 2, True, [0, "xfn_aneg110"], [18, 0], [18, 0], [2, 0, 4, 1], [19, 1], [19, 1], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-deep-movsd-reload", "xfn_aneg112", 2, True, [0, "xfn_aneg112"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 512], [4, 0, 8], [3, 5, -424, 0], [92, 0, 0], [96, 5, -424, 0], [2, 0, 5, -424], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-deep-partial-reload", "xfn_aneg113", 2, True, [0, "xfn_aneg113"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 512], [4, 0, 8], [3, 5, -424, 0], [4, 1, 12345], [136, 5, -424, 1], [2, 0, 5, -424], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-misaligned-load-launder", "xfn_aneg114", 2, True, [0, "xfn_aneg114"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [3, 5, -64, 1], [2, 0, 5, -60], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-xchg-dest-launder", "xfn_aneg115", 2, True, [0, "xfn_aneg115"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [4, 2, 8], [73, 5, -56, 2], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-xadd-dest-launder", "xfn_aneg116", 2, True, [0, "xfn_aneg116"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [4, 2, 8], [72, 5, -56, 2], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-cmpxchg-dest-launder", "xfn_aneg117", 2, True, [0, "xfn_aneg117"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [4, 0, 8], [4, 2, 16], [74, 5, -56, 2], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-xchg-read-never-written", "xfn_aneg118", 4, True, [0, "xfn_aneg118"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 1, 8], [73, 5, -40, 1], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-xchg-read-partial-uninit", "xfn_aneg119", 4, True, [0, "xfn_aneg119"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 1, 12345], [136, 5, -40, 1], [4, 1, 8], [73, 5, -40, 1], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-count-word-launder", "xfn_aneg120", 2, True, [0, "xfn_aneg120"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 2, 5, -8], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-uninit-gc-load-launder", "xfn_aneg121", 3, True, [0, "xfn_aneg121"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [20, 7], [12, 4, 64], [2, 2, 5, -32], [4, 0, 7], [3, 5, -32, 0], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-uninit-gc-xchg-launder", "xfn_aneg122", 3, True, [0, "xfn_aneg122"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [20, 7], [12, 4, 64], [4, 1, 8], [73, 5, -32, 1], [4, 0, 7], [3, 5, -32, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-unframed-saved-rbp-launder", "xfn_aneg126", 2, True, [0, "xfn_aneg126"], [18, 5], [2, 10, 4, 0], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-unframed-stack-launder", "xfn_aneg127", 2, True, [0, "xfn_aneg127"], [12, 4, 16], [4, 1, 12345], [3, 4, 0, 1], [2, 10, 4, 0], [11, 4, 16], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-unframed-push-pop-raw", "xfn_aneg128", 2, True, [0, "xfn_aneg128"], [4, 1, 12345], [18, 1], [19, 2], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-pop-uninit", "xfn_aneg129", 4, True, [0, "xfn_aneg129"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 8], [19, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-gcd-lea-rsp-outside-window", "xfn_aneg130", 4, True, [0, "xfn_aneg130"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 0, 7], [3, 5, -40, 0], [14, 7, 4, 8], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-xgetbv-launder", "xfn_aneg131", 2, True, [0, "xfn_aneg131"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [104], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-cpuid-launder", "xfn_aneg132", 2, True, [0, "xfn_aneg132"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [103], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rdtsc-launder", "xfn_aneg133", 2, True, [0, "xfn_aneg133"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [68], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-pop-rbp-launder", "xfn_aneg134", 2, True, [0, "xfn_aneg134"], [18, 5], [1, 5, 4], [1, 4, 5], [19, 5], [1, 10, 5], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-unframed-caller-arg-launder", "xfn_aneg135", 2, True, [0, "xfn_aneg135"], [2, 10, 4, 8], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-vk-other-reg", "xfn_aneg123", 2, True, [0, "xfn_aneg123"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [4, 11, 3], [37, 0, 11], [13, 1, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-lea-rip-base-overwritten", "xfn_aneg124", 2, True, [0, "xfn_aneg124"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [15, 1, "xstr_pos2"], [4, 1, 328], [14, 6, 1, 2], [3, 5, -24, 6], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-copy-eq-one-pred", "xfn_aneg125", 2, True, [0, "xfn_aneg125"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [10, 6, 0], [5, "e", 1], [1, 0, 2], [7, 2], [0, 1], [1, 0, 1], [0, 2], [13, 2, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-slot-overwritten-raw", "xfn_aneg126", 2, True, [0, "xfn_aneg126"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [3, 5, -56, 2], [1, 1, 7], [4, 11, 3], [37, 1, 11], [3, 5, -56, 1], [9, "rt_b_cons"], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-slot-merge-tagged", "xfn_aneg127", 2, True, [0, "xfn_aneg127"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [10, 6, 0], [5, "e", 1], [3, 5, -56, 2], [7, 2], [0, 1], [3, 5, -56, 7], [0, 2], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-slot-other-slot", "xfn_aneg128", 2, True, [0, "xfn_aneg128"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -56, 7], [2, 1, 5, -64], [13, 1, 7], [5, "ne", 9], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-flag-polarity", "xfn_aneg129", 2, True, [0, "xfn_aneg129"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 8, 9], [0, 2], [28, 2, 2], [5, "ne", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-flag-witness-killed", "xfn_aneg130", 2, True, [0, "xfn_aneg130"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [1, 0, 6], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-flag-sete-ne", "xfn_aneg131", 2, True, [0, "xfn_aneg131"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "ne", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 8, 9], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-flag-redefined", "xfn_aneg132", 2, True, [0, "xfn_aneg132"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 2, 1], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        cons(
            "air-mir-neg-empty-air-with-mir",
            [
                sym("xa-air-mir-dump"),
                "neg",
                [sym("air-module"), sym("m")],
                None,
                [
                    [
                        "xfn_aneg133",
                        2,
                        80,
                        True,
                        [
                            [0, "xfn_aneg133"],
                            [18, 5],
                            [1, 5, 4],
                            [20, 2],
                            [18, 3],
                            [20, 7],
                            [12, 4, 64],
                            [9, "rt_b_cons"],
                            [2, 3, 5, -16],
                            [1, 4, 5],
                            [19, 5],
                            [21]
                        ]
                    ]
                ]
            ]
        ),
        xav_amir_neg("air-mir-neg-fx-guard-rbp-copy", "xfn_aneg134", 2, True, [0, "xfn_aneg134"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-alloc-copy", "xfn_aneg135", 2, True, [0, "xfn_aneg135"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 12], [13, 0, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-slot-rbp-copy", "xfn_aneg136", 2, True, [0, "xfn_aneg136"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [3, 5, -56, 0], [2, 1, 5, -56], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-slot-raw-slot", "xfn_aneg137", 2, True, [0, "xfn_aneg137"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 1, 7], [4, 11, 3], [37, 1, 11], [3, 5, -56, 1], [2, 1, 5, -56], [13, 1, 7], [5, "ne", 9], [2, 0, 5, -56], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-copy-eq-handler-path", "xfn_aneg138", 2, True, [0, "xfn_aneg138"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [15, 1, 77], [1, 0, 2], [7, 2], [0, 77], [4, 11, 3], [37, 0, 11], [7, 2], [0, 2], [13, 2, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-flag-handler-path", "xfn_aneg139", 2, True, [0, "xfn_aneg139"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [15, 1, 77], [7, 2], [0, 77], [4, 11, 3], [37, 0, 11], [7, 2], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-slot-stale-at-handler", "xfn_aneg140", 2, True, [0, "xfn_aneg140"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [3, 5, -56, 2], [15, 1, 77], [3, 5, -56, 7], [9, "rt_b_cons"], [7, 9], [0, 77], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-rbp-imul-launder", "xfn_aneg141", 2, True, [0, "xfn_aneg141"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-alloc-imul-launder", "xfn_aneg142", 2, True, [0, "xfn_aneg142"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 12], [13, 0, 7], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-slot-rbp-imul-launder", "xfn_aneg143", 2, True, [0, "xfn_aneg143"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -56, 0], [2, 1, 5, -56], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-zero-guard-polarity", "xfn_aneg144", 2, True, [0, "xfn_aneg144"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [10, 7, 7], [140, "e", 0], [141, 0], [28, 0, 0], [5, "e", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-zero-guard-rbp-copy", "xfn_aneg145", 2, True, [0, "xfn_aneg145"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [28, 0, 0], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fixconst-guard-nontag0", "xfn_aneg146", 2, True, [0, "xfn_aneg146"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [10, 0, 7], [5, "ne", 9], [148, 1, 0, 0, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fixconst-guard-polarity", "xfn_aneg147", 2, True, [0, "xfn_aneg147"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [10, 0, 64], [5, "e", 9], [148, 1, 0, 0, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-zero-guard-copy-clobbered", "xfn_aneg148", 2, True, [0, "xfn_aneg148"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [4, 0, 7], [28, 7, 7], [5, "ne", 9], [148, 1, 0, 7, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-untag-ptr", "xfn_aneg149", 2, True, [0, "xfn_aneg149"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -24], [14, 1, 0, -1], [13, 1, 7], [5, "ne", 9], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 1, 5, -24], [2, 2, 1, 8], [3, 5, -24, 2], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-fx-guard-untag-imul-launder", "xfn_aneg150", 2, True, [0, "xfn_aneg150"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -24], [14, 1, 0, -1], [13, 1, 7], [5, "ne", 9], [4, 11, 1], [37, 1, 11], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-rdgsbase-launder", "xfn_aneg151", 2, True, [0, "xfn_aneg151"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [177, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_neg("air-mir-neg-wrgsbase-bad-reg", "xfn_aneg152", 2, True, [0, "xfn_aneg152"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [178, 99], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21])
    ]

# Helper for AIR positive MIR cases: a one-function (xa-air-mir-dump "pos" ...) like xav-amir-neg that must verify.
# macro
def xav_amir_pos(name, fn_lbl, meta_ngc, noguard, *insts):
    return [sym("cons"), name, [sym("list"), [sym("quote"), sym("xa-air-mir-dump")], "pos", None, None, [sym("list"), [sym("list"), fn_lbl, meta_ngc, 80, noguard, [sym("list"), *insts]]]]]

# Hand-written MIR shapes of compiler output that earlier verifiers falsely rejected (opus-4 R13 `alien-ir-verify
# --file` triage), each paired with the negative mutants named in its comment so the suite pins both sides.
def xav_air_mir_positive_tests():
    return [
        xav_amir_pos("air-mir-pos-fx-guard-raw-producer", "xfn_apos1", 2, True, [0, "xfn_apos1"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [4, 11, 3], [37, 0, 11], [13, 0, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-lea-rip-commuted", "xfn_apos2", 2, True, [0, "xfn_apos2"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [15, 1, "xstr_pos2"], [4, 2, 328], [14, 6, 1, 2], [3, 5, -24, 6], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-copy-eq-join", "xfn_apos3", 2, True, [0, "xfn_apos3"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [10, 6, 0], [5, "e", 1], [1, 0, 2], [7, 2], [0, 1], [1, 0, 2], [0, 2], [13, 2, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-fx-slot-roundtrip", "xfn_apos4", 2, True, [0, "xfn_apos4"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [3, 5, -56, 2], [9, "rt_b_cons"], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-fx-guard-slot-retest", "xfn_apos5", 2, True, [0, "xfn_apos5"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -56, 7], [2, 1, 5, -56], [13, 1, 7], [5, "ne", 9], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-fx-flag-join", "xfn_apos6", 2, True, [0, "xfn_apos6"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 8, 9], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        cons(
            "air-mir-pos-empty-dump",
            [sym("xa-air-mir-dump"), "m4b", [sym("air-module"), sym("m")], [sym("air-module"), sym("m")], None]
        ),
        xav_amir_pos("air-mir-pos-zero-guard-reuse", "xfn_apos8", 2, True, [0, "xfn_apos8"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [10, 7, 7], [140, "e", 0], [141, 0], [28, 0, 0], [5, "e", 1], [7, 9], [0, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-fixconst-guard", "xfn_apos9", 2, True, [0, "xfn_apos9"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [10, 0, 64], [5, "ne", 9], [148, 1, 0, 0, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]),
        xav_amir_pos("air-mir-pos-zero-guard-copy", "xfn_apos10", 2, True, [0, "xfn_apos10"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 2, 7], [1, 0, 2], [28, 2, 2], [5, "ne", 9], [148, 1, 0, 2, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21])
    ]

# Verify every positive MIR fixture, failing on the first false rejection.
def xav_run_air_pos_rt_loop(tests: XaiNegCaseList, rt_tbls: list[Any], verbose, logs_rev: XaiStrList):
    if (tests is None):
        return (True, reverse(logs_rev), None)
    else:
        name = head(head(tests))
        ok, msg, _af, _mf, _mi = xav_verify_air_form_rt(tail(head(tests)), rt_tbls)
        if (ok is None):
            return (None, reverse(logs_rev), ("AIR positive MIR test falsely rejected: " + name + " (" + msg + ")"))
        else:
            return xav_run_air_pos_rt_loop(tail(tests), rt_tbls, verbose, (cons(("  [ACCEPT OK] " + name), logs_rev) if al_truthy(verbose) else logs_rev))

# Expected rejection reason (a substring of the verifier message, with the MIR instruction index) for every negative
# case, so a fault that is rejected for an unrelated reason (a malformed fixture, a moved check) fails the suite.
def xav_air_neg_expected() -> XaiStrPairList:
    return [
        cons("air-neg-missing-term", "f/entry: block does not end in a valid terminator"),
        cons("air-neg-mid-block-term", "f/entry: terminator 'ret' in middle of block"),
        cons("air-neg-bad-jump-target", "branch/jump to non-existent block 'nonexistent_blk'"),
        cons("air-neg-bad-br-target", "branch/jump to non-existent block 'missing_else'"),
        cons("air-neg-bad-block-arity", "block arg arity mismatch to 'join' (got 2, want 1)"),
        cons("air-neg-dup-ssa-def", "duplicate SSA definition of 'v0'"),
        cons("air-neg-undef-ssa-use", "use of undefined SSA value 'ghost_var'"),
        cons("air-neg-non-dom-use", "non-dominating SSA use of 'lv'"),
        cons("air-neg-p1-ptr-across-safepoint", "Rule P1 violation: derived ptr 'p' used after safepoint"),
        cons(
            "air-neg-p1-untagged-alloc",
            "Alloc-Init-Tag violation: untagged l.alloc ptr 'p' live at safepoint"
        ),
        cons(
            "air-neg-p1-ptr-passed-to-call",
            "Rule P1 violation: live heap ptr 'p' passed to safepointing call.rt"
        ),
        cons(
            "air-neg-p1-ptr-tailcall",
            "Rule P1 violation: live heap ptr 'p' passed to safepointing tailcall.rt"
        ),
        cons("air-neg-p1-lying-callee-attrs", "Rule P1 violation: derived ptr 'p' used after safepoint"),
        cons("air-mir-neg-fallthrough-eof", "xfn_aneg12@1: control falls off end of function"),
        cons("air-mir-neg-bad-jmp-target", "xfn_aneg13@1: jmp target neither local nor valid fn entry"),
        cons("air-mir-neg-missing-guard", "xfn_aneg14: missing entry stack guard"),
        cons("air-mir-neg-stack-merge", "xfn_aneg15 blk#2: MIR stack depth mismatch at merge"),
        cons(
            "air-mir-neg-r1-raw-gc-slot",
            "xfn_aneg16@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r1-raw-root-reg",
            "xfn_aneg17@7: R1 violation: raw unboxed value in callee-saved GC root reg"
        ),
        cons(
            "air-mir-neg-r2-float-in-gc",
            "xfn_aneg18@8: R2 violation: unboxed float/SIMD write overlaps GC-root slots"
        ),
        cons("air-mir-neg-r3-dirty-rbx", "xfn_aneg19@9: R3 violation: ret with unrestored callee-saved reg"),
        cons("air-mir-neg-r3-write-retaddr", "xfn_aneg20@7: R3/R4 write overlaps protected frame header"),
        cons(
            "air-mir-neg-r4-unframed-gc",
            "xfn_aneg21@2: R4 violation: GC-capable call rt_b_cons without counted frame header"
        ),
        cons("air-mir-neg-r4-nslots-oob", "xfn_aneg22@5: R4 violation: nslots=40 exceeds allocated stack"),
        cons(
            "air-mir-neg-launder-shr8-sub8",
            "xfn_aneg23@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-launder-nil-imul",
            "xfn_aneg24@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-launder-or-fx-nil",
            "xfn_aneg24b@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-launder-lea-fx-disp",
            "xfn_aneg24c@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-jtbl-clobber-spoof",
            "xfn_aneg25@9: R3 violation: indirect tail jmp-r with rsp=-88"
        ),
        cons(
            "air-mir-neg-fx-guard-self-fallthrough",
            "xfn_aneg26@16: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r1-atomic-gc-slot",
            "xfn_aneg27@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-hdr-mask-rbp-launder",
            "xfn_aneg28@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-nongc-call-clobbers-r12b",
            "xfn_aneg29@9: unauthorized write to nursery pointer r12"
        ),
        cons(
            "air-mir-neg-nongc-call-clobbers-amask",
            "xfn_aneg30@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-call-clobbered-rcx-gc-slot",
            "xfn_aneg31@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32@8: unauthorized write to nursery pointer r12"),
        cons("air-mir-neg-r5-8-add-rsp-smash", "xfn_aneg33@7: invalid add rsp, 88"),
        cons(
            "air-mir-neg-r5-9-corrupt-gc-ptr",
            "xfn_aneg34@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r5-9-codeptr-gc",
            "xfn_aneg35@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-rev-h1-epilogue-add-rsp-rbp", "xfn_aneg36@8: invalid add rsp, 8"),
        cons(
            "air-mir-neg-rev-h1-preframe-pop-rbp",
            "xfn_aneg37@2: R3/R4 violation: pop rises above saved rbp slot"
        ),
        cons(
            "air-mir-neg-rev-h3-and-ri-tag-forge",
            "xfn_aneg38@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-h3-not-r-tag-forge",
            "xfn_aneg39@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-h3-neg-nil-tag-forge",
            "xfn_aneg40@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-h3-lea-sib-nil-forge",
            "xfn_aneg41@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rev-m2-xstr-code-lbl",
            "xfn_aneg42@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-count-covers-uninit",
            "xfn_aneg43@8: GC slot count 4 covers a raw/uninit slot"
        ),
        cons(
            "air-mir-neg-gcd-count-covers-stale",
            "xfn_aneg44@13: GC slot count 4 covers a raw/uninit slot"
        ),
        cons(
            "air-mir-neg-gcd-count-below-roots",
            "xfn_aneg45@8: GC slot count 2 below the saved callee roots"
        ),
        cons(
            "air-mir-neg-gcd-live-slot-uncounted",
            "xfn_aneg46@15: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-read-never-written",
            "xfn_aneg47@8: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-merge-raw-in-scanned-slot",
            "xfn_aneg48@17: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-staged-outside-window",
            "xfn_aneg49@9: address of GC slot [rbp-40] escapes outside the counted window"
        ),
        cons(
            "air-mir-neg-gcd-count-above-limit",
            "xfn_aneg50@8: GC slot count 55 above the running-count limit 50"
        ),
        cons(
            "air-mir-neg-gcd-stale-movss-launder",
            "xfn_aneg51@17: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-unaligned-movsd-stale",
            "xfn_aneg52@17: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-partial-gpr-below-window",
            "xfn_aneg53@14: GC slot count 5 covers a raw/uninit slot"
        ),
        cons("air-neg-catch-nonhandler", "h.catch.enter target 'hnd' must carry (attrs handler)"),
        cons("air-neg-catch-ptr-param", "block arg arity mismatch to 'hnd' (got 0, want 1)"),
        cons(
            "air-mir-neg-untag-rbp-launder",
            "xfn_aneg55@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-raw-launder",
            "xfn_aneg56@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-fx-launder",
            "xfn_aneg57@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-rbp-copy",
            "xfn_aneg58@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-untag-r13-copy",
            "xfn_aneg59@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-fallthrough",
            "xfn_aneg60@10: unauthorized write to frame pointer rbp"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-no-catch-prov",
            "xfn_aneg61@14: unauthorized write to frame pointer rbp"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-r9-clobbered",
            "xfn_aneg62@17: unauthorized write to frame pointer rbp"
        ),
        cons(
            "air-mir-neg-n22-rbp-write-bad-merge",
            "xfn_aneg63@22: unauthorized write to frame pointer rbp"
        ),
        cons("air-mir-neg-n22-tail-missing-jmp", "xfn_aneg64@16: unauthorized write to frame pointer rbp"),
        cons("air-mir-neg-n22-arena-and-rsp-no-prov", "xfn_aneg65@14: unauthorized write to rsp"),
        cons("air-mir-neg-n22-arena-wrong-callee", "xfn_aneg66@16: unauthorized write to rsp"),
        cons(
            "air-mir-neg-n22-mv-recv-unguarded-rdx",
            "xfn_aneg67@13: R1 violation: raw unboxed value in callee-saved GC root reg"
        ),
        cons(
            "air-mir-neg-n22-mv-cmov-raw-launder",
            "xfn_aneg68@21: R1 violation: raw unboxed value in callee-saved GC root reg"
        ),
        cons("air-mir-neg-jtbl-own-arm-raw", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-jtbl-alias-raw", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-cond-tail-framed", "R3 violation: conditional tail jcc to xfn_actgt71"),
        cons("air-mir-neg-cond-tail-rbp-saved", "R3 violation: conditional tail jcc to xfn_actgt72"),
        cons("air-mir-neg-cond-tail-dirty-rbx", "R3 violation: conditional tail jcc to xfn_actgt73"),
        cons("air-mir-neg-cond-tail-not-entry", "xfn_aneg74@2: jcc target"),
        cons("air-mir-neg-funcall-mv-unclamped-rdx", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp0-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-tls16-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-uninit-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-hdr-word-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-retaddr-gc-slot", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-sib-frame-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-hdr-gc-slot", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-pop-uninit", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-shape-bigint-opcode", "xfn_aneg84"),
        cons("air-mir-neg-shape-bigint-meta-ngc", "xfn_aneg85"),
        cons(
            "air-mir-neg-jtbl-nometa-unnumbered-arm",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-jtbl-nometa-cross-table", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-jtbl-meta-unaccounted-arm", "xfn_aneg88"),
        cons("air-mir-neg-jtbl-meta-missing-table", "xfn_aneg89"),
        cons("air-mir-neg-jtbl-meta-unreached-table", "xfn_aneg90"),
        cons("air-mir-neg-jtbl-meta-unknown-target", "xfn_aneg91"),
        cons("air-mir-neg-imul-mov-imm-param", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-imul-mov-imm-any", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-imul-mov-imm-bigint-odd", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-tc-unaligned-233", "R1 violation: raw/uninit value live in GC-root slot"),
        cons(
            "air-mir-neg-r203-tc-unaligned-260-launder",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r203-unframed-rsp-overlap-launder",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-r203-unframed-rsp-overlap-direct",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-r203-rbp-copy-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-lea-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-add-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-sub-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-unframed-rsp-copy", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-copy-launder", "R1 violation: raw/uninit value live in GC-root slot"),
        cons(
            "air-mir-neg-r203-rsp-copy-across-frame",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-r203-rbp-chain-saved-rbp", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-cmov-copy", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-add-rr", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-and-raw", "R1 violation: raw/uninit value live in GC-root slot"),
        cons("air-mir-neg-r203-rbp-lea-sib", "R1 violation: raw/uninit value live in GC-root slot"),
        cons(
            "air-mir-neg-r203-unframed-rsp-unaligned",
            "R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-deep-movsd-reload",
            "xfn_aneg112@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-deep-partial-reload",
            "xfn_aneg113@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-misaligned-load-launder",
            "xfn_aneg114@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-xchg-dest-launder",
            "xfn_aneg115@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-xadd-dest-launder",
            "xfn_aneg116@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-cmpxchg-dest-launder",
            "xfn_aneg117@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-xchg-read-never-written",
            "xfn_aneg118@9: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-xchg-read-partial-uninit",
            "xfn_aneg119@11: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-count-word-launder",
            "xfn_aneg120@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-uninit-gc-load-launder",
            "xfn_aneg121@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-uninit-gc-xchg-launder",
            "xfn_aneg122@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-saved-rbp-launder",
            "xfn_aneg126@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-stack-launder",
            "xfn_aneg127@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-push-pop-raw",
            "xfn_aneg128@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-gcd-pop-uninit",
            "xfn_aneg129@8: read of a GC slot never written or left unscanned"
        ),
        cons(
            "air-mir-neg-gcd-lea-rsp-outside-window",
            "xfn_aneg130@10: address of GC slot [rbp-40] escapes outside the counted window"
        ),
        cons(
            "air-mir-neg-xgetbv-launder",
            "xfn_aneg131@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-cpuid-launder",
            "xfn_aneg132@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rdtsc-launder",
            "xfn_aneg133@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-pop-rbp-launder",
            "xfn_aneg134@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-unframed-caller-arg-launder",
            "xfn_aneg135@9: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-vk-other-reg",
            "xfn_aneg123@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-lea-rip-base-overwritten",
            "xfn_aneg124@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-copy-eq-one-pred",
            "xfn_aneg125@20: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-overwritten-raw",
            "xfn_aneg126@22: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-merge-tagged",
            "xfn_aneg127@23: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-slot-other-slot",
            "xfn_aneg128@15: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-polarity",
            "xfn_aneg129@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-witness-killed",
            "xfn_aneg130@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-sete-ne",
            "xfn_aneg131@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-redefined",
            "xfn_aneg132@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-empty-air-with-mir", "[neg AIR-H] air-module contains zero functions"),
        cons(
            "air-mir-neg-fx-guard-rbp-copy",
            "xfn_aneg134@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-alloc-copy",
            "xfn_aneg135@11: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-rbp-copy",
            "xfn_aneg136@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-slot-raw-slot",
            "xfn_aneg137@16: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-copy-eq-handler-path",
            "xfn_aneg138@21: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-flag-handler-path",
            "xfn_aneg139@24: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-stale-at-handler",
            "xfn_aneg140@22: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-rbp-imul-launder",
            "xfn_aneg141@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-alloc-imul-launder",
            "xfn_aneg142@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-slot-rbp-imul-launder",
            "xfn_aneg143@15: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-zero-guard-polarity",
            "xfn_aneg144@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-zero-guard-rbp-copy",
            "xfn_aneg145@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fixconst-guard-nontag0",
            "xfn_aneg146@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fixconst-guard-polarity",
            "xfn_aneg147@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-zero-guard-copy-clobbered",
            "xfn_aneg148@13: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-untag-ptr",
            "xfn_aneg149@12: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-fx-guard-untag-imul-launder",
            "xfn_aneg150@14: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons(
            "air-mir-neg-rdgsbase-launder",
            "xfn_aneg151@10: R1 violation: raw/uninit value live in GC-root slot"
        ),
        cons("air-mir-neg-wrgsbase-bad-reg", "xfn_aneg152@7: invalid FSGSBASE reg operand in op 178")
    ]

# Look up the value paired with string key K in a (str . str) alist, or nil.
def xav_alist_str_get(xs: XaiStrPairList, k: str):
    if (xs is None):
        return None
    elif al_equal(head(head(xs)), k):
        return tail(head(xs))
    else:
        return xav_alist_str_get(tail(xs), k)

# Run every AIR/MIR negative fault-injection test via the shared checked negative-case runner.
# Run AIR-H/AIR-L/MIR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
def xav_run_air_neg_rt_loop(tests: XaiNegCaseList, rt_tbls: list[Any], cnt: int, verbose, logs_rev: XaiStrList):
    if (tests is None):
        return (True, cnt, reverse(logs_rev), None)
    else:
        tc = head(tests)
        name = head(tc)
        form = tail(tc)
        ok, msg, _af, _mf, _mi = xav_verify_air_form_rt(form, rt_tbls)
        want = xav_alist_str_get(xav_air_neg_expected(), name)
        if al_truthy(ok):
            return (None, cnt, reverse(logs_rev), ("AIR negative test FAILED to reject: " + name))
        elif (want is None):
            return (None, cnt, reverse(logs_rev), ("AIR negative test has no expected rejection reason: " + name))
        elif (string_find(msg, want, 0) < 0):
            return (None, cnt, reverse(logs_rev), ("AIR negative test rejected for the wrong reason: " + name + " (want \"" + want + "\", got \"" + msg + "\")"))
        else:
            nlogs = (cons(("  [REJECT OK] " + name + ": " + msg), logs_rev) if al_truthy(verbose) else logs_rev)
            return xav_run_air_neg_rt_loop(tail(tests), rt_tbls, al_wrap((cnt + 1)), verbose, nlogs)

# Run all AIR-H/AIR-L and lowered x86-64 MIR negative fault-injection tests, failing if any faulty case passes.
# !caps: !io
def xav_run_air_neg_loop(tests: XaiNegCaseList, cnt: int, verbose):
    ok, ncnt, logs, err = xav_run_air_neg_rt_loop(tests, xav_make_rt_tables(), cnt, verbose, None)
    xav_print_lines(logs)
    return (ok, ncnt, err)

# Source fixture shared by the runtime regression corpus and the AIR verifier suites.
def xav_air_funcall_mv_path() -> str:
    return "tests/regress/sol1_r5_funcall_mv.aln"

# Regression source shared with the runtime corpus: generic `*` by a constant against fact-trusted fixnums (typed call
# results, closed-world parameters) kept live across allocating calls must stay R1-clean at -O1, M4b and -O2.
def xav_air_mulfx_path() -> str:
    return "tests/regress/sol4_r28_mul_const_trusted_ok.aln"

# Run AIR and AIR-M4b verification on representative programs, including the funcall MV regression.
def xav_air_self_test_targets() -> XaiStrPairList:
    return [
        cons("hello_pure", "examples/hello_pure.aln"),
        cons("multicore_actors", "examples/multicore_actors.aln"),
        cons("verif_targets", "bench/verify/verif_targets.aln"),
        cons("mini_alien", "bench/mini_alien.aln"),
        cons("funcall_mv", xav_air_funcall_mv_path())
    ]

# Construct a kind-matched failure result vector when a self-test worker throws or crashes on a job.
def xav_st_crash_res(kind, msg: str):
    if (al_eq(kind, sym("neg-air")) or al_eq(kind, sym("gcd")) or al_eq(kind, sym("sh"))):
        return [None, 0, 0, None, msg]
    elif al_eq(kind, sym("enc")):
        return [None, msg, None]
    else:
        return [None, msg, 0, 0, 0]

# Check malformed module boundaries without changing the numbered negative corpus or its manifest.
# local
def xav_st_shape_errors(rt_tbls: list[Any]) -> str | None:
    ok1, err1, _a1, _f1, _i1 = xav_verify_air_form_rt([
    sym("air-module"),
    sym("r12"),
    [
        sym("func"),
        sym("same"),
        None,
        sym("->"),
        [sym("val")],
        [sym("block"), sym("entry"), None, [sym("ret"), None]]
    ],
    [
        sym("func"),
        sym("same"),
        None,
        sym("->"),
        [sym("val")],
        [sym("block"), sym("entry"), None, [sym("ret"), None]]
    ]
], rt_tbls)
    ok2, err2, _a2, _f2, _i2 = xav_verify_air_form_rt([sym("xa-air-mir-dump"), sym("air"), None, None, None], rt_tbls)
    if (al_truthy(ok1) or (not al_equal(err1, "duplicate AIR function name: same"))):
        return "duplicate AIR function was not rejected"
    elif (al_truthy(ok2) or (not al_equal(err2, "empty xa-air-mir-dump (no AIR or MIR input)"))):
        return "empty AIR/MIR dump was not rejected"
    else:
        return None

# Execute one parallel self-test work unit (`'air`, `'air-o2`, `'gcd`, `'sh`, `'enc`, or `'neg-air`: the fault
# injections, then the positive MIR fixtures and module-shape checks) using shared runtime tables.
# !caps: (!fs !exec !try)
def xav_st_run_one_raw(job, comp: str, td: str, rt_tbls: list[Any], verbose):
    kind = al_at(job, 0)
    if al_eq(kind, sym("air")):
        path = al_at(job, 2)
        tag = al_at(job, 3)
        m4b_p = al_at(job, 4)
        if (not al_truthy(xav_file_exists_p(path))):
            return [None, ("AIR self-test target missing: " + path), 0, 0, 0]
        else:
            ok, msg, af, mf, mi = xav_verify_lisp_air_rt(comp, path, td, tag, m4b_p, rt_tbls)
            return [ok, msg, af, mf, mi]
    elif al_eq(kind, sym("air-o2")):
        path = al_at(job, 2)
        tag = al_at(job, 3)
        if (not al_truthy(xav_file_exists_p(path))):
            return [None, ("AIR -O2 self-test target missing: " + path), 0, 0, 0]
        else:
            ok, msg, af, mf, mi = xav_verify_lisp_air_o2_rt(comp, path, td, tag, rt_tbls)
            return [ok, msg, af, mf, mi]
    elif al_eq(kind, sym("gcd")):
        cases = xav_gcd_unit_cases()
        ok, ncnt, logs, err = xav_run_gcd_units_rt_loop(cases, comp, 0, verbose, None)
        return [ok, ncnt, xav_list_len(cases), logs, err]
    elif al_eq(kind, sym("sh")):
        cases = xav_sh_unit_cases()
        ok, ncnt, logs, err = xav_run_sh_units_rt_loop(cases, comp, rt_tbls, 0, verbose, None)
        return [ok, ncnt, xav_list_len(cases), logs, err]
    elif al_eq(kind, sym("enc")):
        ok, msg, skip_msg = xav_run_check_encoder_quiet(comp, td)
        return [ok, msg, skip_msg]
    elif al_eq(kind, sym("neg-air")):
        negs = xav_air_negative_tests()
        ok, ncnt, logs, err = xav_run_air_neg_rt_loop(negs, rt_tbls, 0, verbose, None)
        if (ok is None):
            return [ok, ncnt, xav_list_len(negs), logs, err]
        else:
            shape_error = xav_st_shape_errors(rt_tbls)
            if (not (shape_error is None)):
                return [None, ncnt, xav_list_len(negs), logs, shape_error]
            else:
                pok, plogs, perr = xav_run_air_pos_rt_loop(xav_air_mir_positive_tests(), rt_tbls, verbose, None)
                return [pok, ncnt, xav_list_len(negs), xav_append_fast(logs, plogs), perr]
    else:
        return [None, ("unknown self-test job kind: " + str(kind))]

# Execute one parallel self-test work unit under `xa-try`, converting exceptions into kind-matched failure vectors.
# !caps: (!fs !exec !try)
def xav_st_run_one(job, comp: str, td: str, rt_tbls: list[Any], verbose) -> list[Any]:
    kind = al_at(job, 0)
    tr = xa_try((lambda : xav_st_run_one_raw(job, comp, td, rt_tbls, verbose)))
    if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok"))):
        return al_at(tr, 1)
    else:
        return xav_st_crash_res(kind, ("verifier exception: " + str(al_at(tr, 1))))

# OS-thread worker actor executing self-test verification jobs until receiving nil, isolating job exceptions via `xa-try`.
# !caps: (!actors !fs !exec !try)
def xav_st_worker(parent, comp: str, td: str, rt_tbls: list[Any], verbose):
    job = recv()
    if (job is None):
        return None
    else:
        jkey = al_at(job, 1)
        res = xav_st_run_one(job, comp, td, rt_tbls, verbose)
        send(parent, [sym("xav-ok"), self(), jkey, res])
        return xav_st_worker(parent, comp, td, rt_tbls, verbose)

# Spawn and monitor `n` OS-thread worker actors for parallel verifier self-test execution.
# !caps: (!actors !fs !exec !try)
def xav_st_spawn_workers(parent, comp: str, td: str, rt_tbls: list[Any], verbose, n: int, acc):
    if (n <= 0):
        return acc
    else:
        pid = spawn(xav_st_worker, [parent, comp, td, rt_tbls, verbose])
        monitor(pid)
        return xav_st_spawn_workers(parent, comp, td, rt_tbls, verbose, al_wrap((n - 1)), cons(pid, acc))

# Build initial live-worker PID membership set for filtering monitor `down` notices.
def xav_st_init_live(pids, m):
    if (pids is None):
        return m
    else:
        return xav_st_init_live(tail(pids), map_put(m, head(pids), True))

# Deal the initial wave of self-test jobs to spawned worker actors, recording active job vectors and shutting down excess workers.
# !caps: !actors
def xav_st_dispatch_init(pids: list[Pid], jobs: list[Any], pend: int, active: dict[Pid, list[Any]]) -> tuple[list[Any], int, dict[Pid, list[Any]]]:
    if (pids is None):
        return (jobs, pend, active)
    elif (jobs is None):
        send(head(pids), None)
        return xav_st_dispatch_init(tail(pids), None, pend, active)
    else:
        wpid = head(pids)
        job = head(jobs)
        send(wpid, job)
        return xav_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pend + 1)), map_put(active, wpid, job))

# Mark remaining queued jobs with kind-matched crash failure vectors if all monitored workers die before draining the queue.
def xav_st_fail_queued(rem_jobs, reason, res_map):
    if (rem_jobs is None):
        return res_map
    else:
        job = head(rem_jobs)
        kind = al_at(job, 0)
        jkey = al_at(job, 1)
        return xav_st_fail_queued(tail(rem_jobs), reason, map_put(res_map, jkey, xav_st_crash_res(kind, ("verifier worker crashed: " + str(reason)))))

# Coordinator loop collecting worker completions and draining monitored `down` notices until all live workers exit.
# !caps: !actors
def xav_st_pool_loop(rem_jobs, pending: int, alive: int, res_map, active, live):
    if ((pending <= 0) and (alive <= 0)):
        return res_map
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("down")) and (nth(1, msg) in live)):
            wpid = nth(1, msg)
            reason = nth(2, msg)
            job = active.get(wpid)
            nlive = map_del(live, wpid)
            nalive = al_wrap((alive - 1))
            if (job is None):
                return xav_st_pool_loop(rem_jobs, pending, nalive, res_map, active, nlive)
            else:
                nactive = map_del(active, wpid)
                kind = al_at(job, 0)
                jkey = al_at(job, 1)
                nrmap = map_put(res_map, jkey, xav_st_crash_res(kind, ("verifier worker crashed: " + str(reason))))
                npend = al_wrap((pending - 1))
                if ((npend <= 0) and pairp(rem_jobs)):
                    return xav_st_pool_loop(None, 0, nalive, xav_st_fail_queued(rem_jobs, reason, nrmap), nactive, nlive)
                else:
                    return xav_st_pool_loop(rem_jobs, npend, nalive, nrmap, nactive, nlive)
        elif (vecp(msg) and
            al_num_eq(al_len(msg), 4) and
            al_eq(al_at(msg, 0), sym("xav-ok")) and
            (al_at(msg, 1) in live)):
            wpid = al_at(msg, 1)
            jkey = al_at(msg, 2)
            nrmap = map_put(res_map, jkey, al_at(msg, 3))
            nactive = (map_del(active, wpid) if (wpid in active) else active)
            if (rem_jobs is None):
                send(wpid, None)
                return xav_st_pool_loop(None, al_wrap((pending - 1)), alive, nrmap, nactive, live)
            else:
                njob = head(rem_jobs)
                send(wpid, njob)
                return xav_st_pool_loop(tail(rem_jobs), pending, alive, nrmap, map_put(nactive, wpid, njob), live)
        else:
            return xav_st_pool_loop(rem_jobs, pending, alive, res_map, active, live)

# Execute a list of self-test jobs sequentially into a key-indexed result map (used when `--jobs 1`).
# !caps: (!fs !exec !try)
def xav_st_run_serial(job_list, comp: str, td: str, rt_tbls: list[Any], verbose, res_map):
    if (job_list is None):
        return res_map
    else:
        job = head(job_list)
        res = xav_st_run_one(job, comp, td, rt_tbls, verbose)
        return xav_st_run_serial(tail(job_list), comp, td, rt_tbls, verbose, map_put(res_map, al_at(job, 1), res))

# Run a list of self-test jobs serially (when `jobs <= 1`) or across up to `jobs` monitored worker actors.
# !caps: (!fs !exec !actors !try)
def xav_st_run_pool(job_list, comp: str, td: str, rt_tbls: list[Any], verbose, jobs: int):
    nj = xav_list_len(job_list)
    if al_num_eq(nj, 0):
        return {}
    elif (jobs <= 1):
        return xav_st_run_serial(job_list, comp, td, rt_tbls, verbose, {})
    else:
        nw = (jobs if (jobs < nj) else nj)
        pids = xav_st_spawn_workers(self(), comp, td, rt_tbls, verbose, nw, None)
        live0 = xav_st_init_live(pids, {})
        rem, pend, active = xav_st_dispatch_init(pids, job_list, 0, {})
        return xav_st_pool_loop(rem, pend, nw, {}, active, live0)

# Aggregate AIR positive target results (AIR and AIR m4b) from the parallel result map in canonical order.
# !caps: !io
def xav_collect_air_pos(targets: XaiStrPairList, rmap, tot_af: int, tot_mf: int, tot_mi: int, verbose):
    if (targets is None):
        return (True, tot_af, tot_mf, tot_mi, None)
    else:
        ent = head(targets)
        tag = head(ent)
        path = tail(ent)
        r1 = rmap.get(("air:" + tag + ":air"))
        r2 = rmap.get(("air:" + tag + ":m4b"))
        if ((r1 is None) or (al_at(r1, 0) is None)):
            return (None, tot_af, tot_mf, tot_mi, (path + " (AIR): " + ("missing worker result" if (r1 is None) else al_at(r1, 1))))
        else:
            if al_truthy(verbose):
                print(("  [OK] " + path + " AIR: air_fns=" + str(al_at(r1, 2)) + " mir_fns=" + str(al_at(r1, 3)) + " mir_insts=" + str(al_at(r1, 4))))
            if ((r2 is None) or (al_at(r2, 0) is None)):
                return (None, tot_af, tot_mf, tot_mi, (path + " (AIR m4b): " + ("missing worker result" if (r2 is None) else al_at(r2, 1))))
            else:
                if al_truthy(verbose):
                    print(("  [OK] " + path + " AIR m4b: air_fns=" + str(al_at(r2, 2)) + " mir_fns=" + str(al_at(r2, 3)) + " mir_insts=" + str(al_at(r2, 4))))
                return xav_collect_air_pos(tail(targets), rmap, al_wrap((tot_af + al_wrap((al_at(r1, 2) + al_at(r2, 2))))), al_wrap((tot_mf + al_wrap((al_at(r1, 3) + al_at(r2, 3))))), al_wrap((tot_mi + al_wrap((al_at(r1, 4) + al_at(r2, 4))))), verbose)

# The positive AIR targets whose `-O2` MIR (running GC slot counts) is within the verifier's model
# (bench/mini_alien.aln's `-O2` MIR has cross-function conditional tail jumps the MIR verifier does not model).
def xav_air_o2_self_test_targets() -> XaiStrPairList:
    return [
        cons("hello_pure", "examples/hello_pure.aln"),
        cons("multicore_actors", "examples/multicore_actors.aln"),
        cons("verif_targets", "bench/verify/verif_targets.aln"),
        cons("funcall_mv", xav_air_funcall_mv_path())
    ]

# Collect the positive AIR, M4b and -O2 target results, totaling the verified AIR and MIR counts.
# !caps: !io
def xav_collect_air_o2(targets: XaiStrPairList, rmap, tot_af: int, tot_mf: int, tot_mi: int, verbose):
    ok_p, af, mf, mi, err_p = xav_collect_air_pos(xav_air_self_test_targets(), rmap, tot_af, tot_mf, tot_mi, verbose)
    if (ok_p is None):
        return (None, af, mf, mi, err_p)
    else:
        return xav_collect_air_o2_loop(targets, rmap, af, mf, mi, verbose)

# Fold the `-O2` AIR target results into the running totals, failing on the first missing or failed result.
# !caps: !io
def xav_collect_air_o2_loop(targets: XaiStrPairList, rmap, tot_af: int, tot_mf: int, tot_mi: int, verbose):
    if (targets is None):
        return (True, tot_af, tot_mf, tot_mi, None)
    else:
        ent = head(targets)
        r = rmap.get(("air:" + head(ent) + ":o2"))
        if ((r is None) or (al_at(r, 0) is None)):
            return (None, tot_af, tot_mf, tot_mi, (tail(ent) + " (AIR -O2): " + ("missing worker result" if (r is None) else al_at(r, 1))))
        else:
            if al_truthy(verbose):
                print(("  [OK] " + tail(ent) + " AIR -O2: air_fns=" + str(al_at(r, 2)) + " mir_fns=" + str(al_at(r, 3)) + " mir_insts=" + str(al_at(r, 4))))
            return xav_collect_air_o2_loop(tail(targets), rmap, al_wrap((tot_af + al_at(r, 2))), al_wrap((tot_mf + al_at(r, 3))), al_wrap((tot_mi + al_at(r, 4))), verbose)

# Final self-test summary: fail when the xa-gcd-run unit job `rg` or the stub-hoist pass unit job `rs` failed
# (printing their logs), else join the AIR part HEAD, both unit counts and the encoder part REST.
# !caps: !io
def xav_st_gcd_summary(rg, rs, head_2: str, rest: str):
    if (rg is None):
        return (None, "xa-gcd-run unit checks: missing worker result")
    elif (rs is None):
        return (None, "stub-hoist unit checks: missing worker result")
    else:
        if pairp(al_at(rg, 3)):
            xav_print_lines(al_at(rg, 3))
        if pairp(al_at(rs, 3)):
            xav_print_lines(al_at(rs, 3))
        if (al_at(rg, 0) is None):
            return (None, str(al_at(rg, 4)))
        elif (al_at(rs, 0) is None):
            return (None, str(al_at(rs, 4)))
        else:
            return (True, (head_2 + " gcd_units=" + str(al_at(rg, 1)) + "/" + str(al_at(rg, 2)) + " sh_units=" + str(al_at(rs, 1)) + "/" + str(al_at(rs, 2)) + " " + rest))

# Collect one positive AIR regression source's (`tag`: reg_n22, reg_r3) AIR/M4b/AIR-O2 results from `rmap` and add
# them to the running totals.
# !caps: !io
def xav_collect_air_reg(rmap, tag: str, af: int, mf: int, mi: int, verbose):
    r1 = rmap.get(("air:" + tag + ":air"))
    r2 = rmap.get(("air:" + tag + ":m4b"))
    r3 = rmap.get(("air:" + tag + ":o2"))
    if ((r1 is None) or (al_at(r1, 0) is None)):
        return (None, af, mf, mi, (tag + " (AIR): " + ("missing worker result" if (r1 is None) else al_at(r1, 1))))
    elif ((r2 is None) or (al_at(r2, 0) is None)):
        return (None, af, mf, mi, (tag + " (AIR m4b): " + ("missing worker result" if (r2 is None) else al_at(r2, 1))))
    elif ((r3 is None) or (al_at(r3, 0) is None)):
        return (None, af, mf, mi, (tag + " (AIR -O2): " + ("missing worker result" if (r3 is None) else al_at(r3, 1))))
    else:
        if al_truthy(verbose):
            print(("  [OK] " + tag + " AIR: air_fns=" + str(al_at(r1, 2)) + " mir_fns=" + str(al_at(r1, 3)) + " mir_insts=" + str(al_at(r1, 4))))
            print(("  [OK] " + tag + " AIR m4b: air_fns=" + str(al_at(r2, 2)) + " mir_fns=" + str(al_at(r2, 3)) + " mir_insts=" + str(al_at(r2, 4))))
            print(("  [OK] " + tag + " AIR -O2: air_fns=" + str(al_at(r3, 2)) + " mir_fns=" + str(al_at(r3, 3)) + " mir_insts=" + str(al_at(r3, 4))))
        return (True, al_wrap((af + al_wrap((al_at(r1, 2) + al_wrap((al_at(r2, 2) + al_at(r3, 2))))))), al_wrap((mf + al_wrap((al_at(r1, 3) + al_wrap((al_at(r2, 3) + al_at(r3, 3))))))), al_wrap((mi + al_wrap((al_at(r1, 4) + al_wrap((al_at(r2, 4) + al_at(r3, 4))))))), None)

# Collect the reg_tailfall AIR / AIR-M4b results (conditional tail jcc to another function's entry) into the totals.
# !caps: !io
def xav_collect_air_reg_tailfall(rmap, af: int, mf: int, mi: int, verbose):
    r1 = rmap.get("air:reg_tailfall:air")
    r2 = rmap.get("air:reg_tailfall:m4b")
    if ((r1 is None) or (al_at(r1, 0) is None)):
        return (None, af, mf, mi, ("reg_tailfall (AIR): " + ("missing worker result" if (r1 is None) else al_at(r1, 1))))
    elif ((r2 is None) or (al_at(r2, 0) is None)):
        return (None, af, mf, mi, ("reg_tailfall (AIR m4b): " + ("missing worker result" if (r2 is None) else al_at(r2, 1))))
    else:
        if al_truthy(verbose):
            print(("  [OK] reg_tailfall AIR: air_fns=" + str(al_at(r1, 2)) + " mir_fns=" + str(al_at(r1, 3)) + " mir_insts=" + str(al_at(r1, 4))))
            print(("  [OK] reg_tailfall AIR m4b: air_fns=" + str(al_at(r2, 2)) + " mir_fns=" + str(al_at(r2, 3)) + " mir_insts=" + str(al_at(r2, 4))))
        return (True, al_wrap((af + al_wrap((al_at(r1, 2) + al_at(r2, 2))))), al_wrap((mf + al_wrap((al_at(r1, 3) + al_at(r2, 3))))), al_wrap((mi + al_wrap((al_at(r1, 4) + al_at(r2, 4))))), None)

# Collect all positive AIR regression sources (reg_n22, reg_r3, reg_mulfx, reg_tailfall) into the running AIR totals.
# !caps: !io
def xav_collect_air_regs(rmap, af: int, mf: int, mi: int, verbose):
    ok1, af1, mf1, mi1, err1 = xav_collect_air_reg(rmap, "reg_n22", af, mf, mi, verbose)
    if (ok1 is None):
        return (None, af1, mf1, mi1, err1)
    else:
        ok2, af2, mf2, mi2, err2 = xav_collect_air_reg(rmap, "reg_r3", af1, mf1, mi1, verbose)
        if (ok2 is None):
            return (None, af2, mf2, mi2, err2)
        else:
            ok3, af3, mf3, mi3, err3 = xav_collect_air_reg(rmap, "reg_mulfx", af2, mf2, mi2, verbose)
            if (ok3 is None):
                return (None, af3, mf3, mi3, err3)
            else:
                return xav_collect_air_reg_tailfall(rmap, af3, mf3, mi3, verbose)

# Direct unit checks of the compiler's running GC slot count pass (xa-gcd-run): (name args expected), ARGS the
# --args list (chunks ns base dnew dold nogc cold) and EXPECTED its printed (initmask plan count) result.
def xav_gcd_unit_cases():
    return [
        [
            "gcd-jt-unrelated-jmpr",
            "((((3 5 -40 0) (9 \"rt_b_cons\") (15 10 \"jtbl\") (0 \"L_ind\") (60 11) (0 \"L_a\") (4 0 8) (7 \"L_end\") (0 \"L_b\") (2 0 5 -40) (0 \"L_end\") (2 15 5 -32) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\")) nil nil 1000)",
            "(0 ((1 0 4)) 3)"
        ],
        [
            "gcd-jt-exact",
            "((((4 0 8) (9 \"rt_b_cons\") (15 1 \"jtbl\") (44 2 1 0) (60 2) (0 \"L_a\") (2 0 5 -40) (1 4 5) (19 5) (21) (0 \"L_b\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\") (47 \"L_b\")) nil nil 1000)",
            "(8 ((1 0 4) (12 0 4)) 3)"
        ],
        [
            "gcd-simd-store-width",
            "((((98 5 -48 0) (9 \"rt_b_cons\") (1 4 5) (19 5) (21))) 4 3 nil nil nil 1000)",
            "nil"
        ],
        [
            "gcd-raw-immediate-store",
            "((((142 5 -40 1) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "nil"
        ],
        [
            "gcd-staged-window",
            "((((3 5 -48 0) (3 5 -40 0) (4 7 2) (14 6 5 -48) (9 \"rt_b_list\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "(0 ((3 0 5)) 3)"
        ],
        [
            "gcd-loop-floor",
            "((((0 \"L\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "(8 nil 4)"
        ],
        [
            "gcd-cold-path-store",
            "((((0 \"L\") (3 5 -40 0) (5 \"ne\" \"C\") (0 \"K\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21) (0 \"C\") (9 \"rt_b_cons\") (7 \"K\"))) 5 3 nil nil nil 9)",
            "(0 ((10 0 4)) 3)"
        ],
        [
            "gcd-staged-window-gc-rw",
            "((((3 5 -56 10) (14 7 5 -40) (2 9 5 -56) (3 5 -64 9) (9 \"rt_b_list\") (2 0 5 -64) (1 4 5) (19 5) (21))) 7 3 nil nil nil 1000)",
            "nil"
        ],
        [
            "gcd-active-lea-rsp",
            "((((3 5 -40 0) (14 6 4 8) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "nil"
        ]
    ]

# Run every xa-gcd-run unit check against the compiler, collecting log lines instead of printing (worker-safe):
# (values ok-p passed logs err), failing on the first mismatch.
# !caps: !exec
def xav_run_gcd_units_rt_loop(cases, comp: str, cnt: int, verbose, logs_rev):
    if (cases is None):
        return (True, cnt, reverse(logs_rev), None)
    else:
        c = head(cases)
        name = nth(0, c)
        ok, out = xav_run_cmd([comp, "--call", "xa-gcd-run", "--args", nth(1, c)], name)
        if (ok is None):
            return (None, cnt, reverse(logs_rev), ("gcd unit check " + name + ": " + out))
        elif (not al_equal(xav_trim(out), nth(2, c))):
            return (None, cnt, reverse(logs_rev), ("gcd unit check " + name + ": expected " + nth(2, c) + " got " + xav_trim(out)))
        else:
            return xav_run_gcd_units_rt_loop(tail(cases), comp, al_wrap((cnt + 1)), verbose, (
                cons(("  [OK] " + name + " -> " + xav_trim(out)), logs_rev)
                if al_truthy(verbose)
                else logs_rev
            ))

# Counted two-slot frame prologue shared by the stub-hoist pass units: `push-i 2` and two nil-initialized GC slots.
def xav_sh_pro2() -> list[Any]:
    return [[0, "xfn_p"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [12, 4, 16]]

# Stub-hoist pass units `(name gc-count mir hoisted-p)` over verifier-clean functions. The six fixnum-guard hazards
# (a GC-root or raw-area store above `test r, 7`, an `or`/`and`/reload guard split, a copy across an implied
# `test f, f` guard) must stay unrewritten, and two `sete`-function copies whose implied proof an in-block write
# kills (a `cmov` of the flag, a reload of the copied register) must still hoist.
def xav_sh_unit_cases() -> list[Any]:
    return [
        [
            "sh-fx-groot",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [1, 0, 7],
                [4, 11, 3],
                [37, 0, 11],
                [13, 0, 7],
                [5, "e", ".Ls"],
                [142, 5, -24, 7],
                [9, "rt_b_cons"],
                [7, ".Lt"],
                [0, ".Ls"],
                [3, 5, -24, 0],
                [7, ".Lt"],
                [0, ".Lt"],
                [9, "rt_b_cons"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            None
        ],
        [
            "sh-fx-or",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [1, 6, 7],
                [4, 11, 3],
                [37, 6, 11],
                [1, 0, 7],
                [25, 0, 6],
                [13, 0, 7],
                [5, "e", ".Ls"],
                [4, 8, 7],
                [9, "rt_b_cons"],
                [7, ".Lend"],
                [0, ".Ls"],
                [4, 8, 16],
                [7, ".Lt"],
                [0, ".Lt"],
                [3, 5, -24, 6],
                [9, "rt_b_cons"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            None
        ],
        [
            "sh-fx-and",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [1, 6, 7],
                [4, 11, 3],
                [37, 6, 11],
                [1, 0, 6],
                [31, 0, 7],
                [28, 0, 0],
                [5, "ne", ".Ls"],
                [3, 5, -24, 6],
                [9, "rt_b_cons"],
                [7, ".Lend"],
                [0, ".Ls"],
                [4, 8, 16],
                [7, ".Lt"],
                [0, ".Lt"],
                [9, "rt_b_cons"],
                [7, ".Lend"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            None
        ],
        [
            "sh-fx-rld",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [3, 5, -24, 7],
                [2, 1, 5, -24],
                [13, 1, 7],
                [5, "e", ".Ls"],
                [4, 8, 7],
                [9, "rt_b_cons"],
                [7, ".Lend"],
                [0, ".Ls"],
                [4, 8, 16],
                [7, ".Lt"],
                [0, ".Lt"],
                [2, 0, 5, -24],
                [4, 11, 3],
                [37, 0, 11],
                [3, 5, -16, 0],
                [9, "rt_b_cons"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            None
        ],
        [
            "sh-fx-impl2",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [1, 6, 7],
                [4, 11, 3],
                [37, 6, 11],
                [1, 1, 6],
                [31, 1, 7],
                [140, "e", 2],
                [141, 2],
                [7, ".L2"],
                [0, ".L2"],
                [28, 2, 2],
                [5, "ne", ".Ls"],
                [4, 8, 7],
                [7, ".Lend"],
                [0, ".Ls"],
                [1, 8, 6],
                [7, ".Lt"],
                [0, ".Lt"],
                [3, 5, -24, 8],
                [9, "rt_b_cons"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            None
        ],
        [
            "sh-fx-rawslot",
            4,
            [
                [0, "xfn_p"],
                [18, 5],
                [1, 5, 4],
                [20, 4],
                [20, 7],
                [20, 7],
                [20, 7],
                [20, 7],
                [12, 4, 16],
                [0, ".L1"],
                [1, 0, 7],
                [4, 11, 3],
                [37, 0, 11],
                [13, 0, 7],
                [5, "e", ".Ls"],
                [3, 5, -56, 6],
                [9, "rt_b_cons"],
                [7, ".Lend"],
                [0, ".Ls"],
                [3, 5, -56, 0],
                [7, ".Lt"],
                [0, ".Lt"],
                [4, 2, 8],
                [2, 1, 5, -56],
                [3, 5, -40, 1],
                [9, "rt_b_cons"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ],
            None
        ],
        [
            "sh-sete-cmov",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [1, 6, 7],
                [4, 11, 3],
                [37, 6, 11],
                [1, 1, 6],
                [31, 1, 7],
                [140, "e", 2],
                [141, 2],
                [7, ".L2"],
                [0, ".L2"],
                [76, "ne", 2, 7],
                [28, 2, 2],
                [5, "ne", ".Ls"],
                [4, 8, 7],
                [7, ".Lend"],
                [0, ".Ls"],
                [1, 8, 7],
                [7, ".Lt"],
                [0, ".Lt"],
                [3, 5, -24, 8],
                [9, "rt_b_cons"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            True
        ],
        [
            "sh-sete-reload",
            2,
            xav_append_fast(xav_sh_pro2(), [
                [0, ".L1"],
                [1, 6, 7],
                [4, 11, 3],
                [37, 6, 11],
                [1, 1, 6],
                [31, 1, 7],
                [140, "e", 2],
                [141, 2],
                [7, ".L2"],
                [0, ".L2"],
                [2, 6, 5, -16],
                [28, 2, 2],
                [5, "ne", ".Ls"],
                [4, 8, 7],
                [7, ".Lend"],
                [0, ".Ls"],
                [1, 8, 6],
                [7, ".Lt"],
                [0, ".Lt"],
                [3, 5, -24, 8],
                [9, "rt_b_cons"],
                [0, ".Lend"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            True
        ]
    ]

# One MIR function wrapped as the xa-air-mir-dump form the verifier checks (frame metadata `gc-count`, 80, guarded).
def xav_sh_dump(mir: list[Any], ngc: int) -> list[Any]:
    return [sym("xa-air-mir-dump"), "sh", None, None, [["xfn_p", ngc, 80, True, mir, None]]]

# Check one stub-hoist pass unit end to end: the fixture verifies, the live compiler's `xa-be-x64-stub-hoist` output
# still verifies, and the pass rewrote the fixture exactly when expected. Returns nil or an error message.
# !caps: (!exec !try)
def xav_sh_unit_err(c, comp: str, rt_tbls: list[Any]) -> str | None:
    name = nth(0, c)
    ngc = nth(1, c)
    mir = nth(2, c)
    ok0, msg0, _a0, _f0, _i0 = xav_verify_air_form_rt(xav_sh_dump(mir, ngc), rt_tbls)
    if (ok0 is None):
        return (name + ": fixture is not verifier-clean (" + msg0 + ")")
    else:
        okc, out = xav_run_cmd([comp, "--call", "xa-be-x64-stub-hoist", "--args", ("(" + str(mir) + " nil nil -1000000000)")], name)
        if (okc is None):
            return (name + ": " + out)
        else:
            pr = xa_try((lambda : parse_lisp(out)))
            if (not (vecp(pr) and
                al_eq(al_at(pr, 0), sym("ok")) and
                pairp(al_at(pr, 1)) and
                pairp(head(al_at(pr, 1))))):
                return (name + ": unreadable stub-hoist output " + xav_trunc(out, 120))
            else:
                res = head(al_at(pr, 1))
                hoisted = al_bool((not al_equal(res, mir)))
                ok1, msg1, _a1, _f1, _i1 = xav_verify_air_form_rt(xav_sh_dump(res, ngc), rt_tbls)
                if (ok1 is None):
                    return (name + ": stub-hoist output fails verification: " + msg1)
                elif (not al_eq(hoisted, nth(3, c))):
                    return (name + ": stub-hoist " + ("rewrote" if al_truthy(hoisted) else "refused") + " the fixture (expected " + ("a hoist" if al_truthy(nth(3, c)) else "no rewrite") + ")")
                else:
                    return None

# Run every stub-hoist pass unit against the compiler, collecting log lines instead of printing (worker-safe):
# (values ok-p passed logs err), failing on the first mismatch.
# !caps: (!exec !try)
def xav_run_sh_units_rt_loop(cases, comp: str, rt_tbls: list[Any], cnt: int, verbose, logs_rev):
    if (cases is None):
        return (True, cnt, reverse(logs_rev), None)
    else:
        e = xav_sh_unit_err(head(cases), comp, rt_tbls)
        if (not (e is None)):
            return (None, cnt, reverse(logs_rev), ("stub-hoist unit " + e))
        else:
            return xav_run_sh_units_rt_loop(tail(cases), comp, rt_tbls, al_wrap((cnt + 1)), verbose, (
                cons(("  [OK] " + nth(0, head(cases)) + " -> output verifies"), logs_rev)
                if al_truthy(verbose)
                else logs_rev
            ))

# Self-test driver: run the AIR/MIR positive targets (5x2 + 4x `-O2` + the N-22/R3/mul-fx/tailfall regressions), the
# AIR fault-injection negative tests, the xa-gcd-run unit checks, the stub-hoist pass units, and the encoder
# cross-check in parallel LPT order.
# !caps: (!io !fs !exec !actors !try)
def xav_run_self_test(comp: str, td: str, verbose, jobs: int):
    rt_tbls = xav_make_rt_tables()
    n22_lp = xav_write_n22_reg(td)
    r3_lp = xav_write_r3_reg(td)
    tf_lp = xav_write_tailfall_reg(td)
    all_jobs = [
        [sym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", None],
        [sym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", True],
        [sym("enc"), "enc"],
        [sym("air"), "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", None],
        [
            sym("air"),
            "air:multicore_actors:air",
            "examples/multicore_actors.aln",
            "multicore_actors_air",
            None
        ],
        [sym("air"), "air:verif_targets:air", "bench/verify/verif_targets.aln", "verif_targets_air", None],
        [sym("air"), "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", True],
        [
            sym("air"),
            "air:multicore_actors:m4b",
            "examples/multicore_actors.aln",
            "multicore_actors_m4b",
            True
        ],
        [sym("air"), "air:verif_targets:m4b", "bench/verify/verif_targets.aln", "verif_targets_m4b", True],
        [sym("air-o2"), "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"],
        [
            sym("air-o2"),
            "air:multicore_actors:o2",
            "examples/multicore_actors.aln",
            "multicore_actors_air_o2"
        ],
        [sym("air-o2"), "air:verif_targets:o2", "bench/verify/verif_targets.aln", "verif_targets_air_o2"],
        [sym("air"), "air:reg_n22:air", n22_lp, "reg_n22_air", None],
        [sym("air"), "air:reg_n22:m4b", n22_lp, "reg_n22_m4b", True],
        [sym("air-o2"), "air:reg_n22:o2", n22_lp, "reg_n22_air_o2"],
        [sym("air"), "air:reg_r3:air", r3_lp, "reg_r3_air", None],
        [sym("air"), "air:reg_r3:m4b", r3_lp, "reg_r3_m4b", True],
        [sym("air-o2"), "air:reg_r3:o2", r3_lp, "reg_r3_air_o2"],
        [sym("air"), "air:reg_tailfall:air", tf_lp, "reg_tailfall_air", None],
        [sym("air"), "air:reg_tailfall:m4b", tf_lp, "reg_tailfall_m4b", True],
        [sym("air"), "air:reg_mulfx:air", xav_air_mulfx_path(), "reg_mulfx_air", None],
        [sym("air"), "air:reg_mulfx:m4b", xav_air_mulfx_path(), "reg_mulfx_m4b", True],
        [sym("air-o2"), "air:reg_mulfx:o2", xav_air_mulfx_path(), "reg_mulfx_air_o2"],
        [sym("air"), "air:funcall_mv:air", xav_air_funcall_mv_path(), "funcall_mv_air", None],
        [sym("air"), "air:funcall_mv:m4b", xav_air_funcall_mv_path(), "funcall_mv_m4b", True],
        [sym("air-o2"), "air:funcall_mv:o2", xav_air_funcall_mv_path(), "funcall_mv_air_o2"],
        [sym("gcd"), "gcd"],
        [sym("sh"), "sh"],
        [sym("neg-air"), "neg:air"]
    ]
    rmap = xav_st_run_pool(all_jobs, comp, td, rt_tbls, verbose, jobs)
    ok_ap0, af0, mf0, mi0, err_ap0 = xav_collect_air_o2(xav_air_o2_self_test_targets(), rmap, 0, 0, 0, verbose)
    if (ok_ap0 is None):
        return (None, ("AIR verification failed: " + err_ap0))
    else:
        ok_ap, af, mf, mi, err_ap = xav_collect_air_regs(rmap, af0, mf0, mi0, verbose)
        if (ok_ap is None):
            return (None, ("AIR verification failed: " + err_ap))
        else:
            rn_air = rmap.get("neg:air")
            if (rn_air is None):
                return (None, "AIR verification failed: missing negative test worker result")
            else:
                if pairp(al_at(rn_air, 3)):
                    xav_print_lines(al_at(rn_air, 3))
                if (al_at(rn_air, 0) is None):
                    return (None, ("AIR verification failed: " + str(al_at(rn_air, 4))))
                else:
                    renc = rmap.get("enc")
                    if (renc is None):
                        return (None, "encoder cross-check failed: missing worker result")
                    else:
                        if stringp(al_at(renc, 2)):
                            print(al_at(renc, 2))
                        if (al_at(renc, 0) is None):
                            return (None, ("encoder cross-check failed: " + al_at(renc, 1)))
                        else:
                            return xav_st_gcd_summary(rmap.get("gcd"), rmap.get("sh"), ("targets=5x2+4xO2 air_fns=" + str(af) + " mir_fns=" + str(mf) + " mir_insts=" + str(mi) + " neg_rejected=" + str(al_at(rn_air, 1)) + "/" + str(al_at(rn_air, 2))), al_at(renc, 1))

# The --self-test usage line, counted from the live suites so it cannot drift: AIR/M4b targets, -O2 AIR targets,
# the AIR regress jobs (reg_n22, reg_r3 and reg_mulfx air/m4b/-O2, reg_tailfall air/m4b), AIR negatives, gcd units
# and stub-hoist pass units.
def xav_self_test_usage() -> str:
    return ("  --self-test         Run AIR/MIR (" + str(xav_list_len(xav_air_self_test_targets())) + "x2+" + str(xav_list_len(xav_air_o2_self_test_targets())) + "xO2 + 11 regress + " + str(xav_list_len(xav_air_negative_tests())) + " neg), " + str(xav_list_len(xav_gcd_unit_cases())) + " gcd + " + str(xav_list_len(xav_sh_unit_cases())) + " stub-hoist units & encoder cross-check")

# Print CLI usage and option descriptions for alien-ir-verify.
# !caps: !io
def xav_print_help():
    print("Alien Pure Native AIR/MIR CFG Verifier & 0..179 (177-Opcode) Encoder Cross-Checker")
    print("")
    print("Usage: alien-ir-verify [options]")
    print("  --file <aln>        Dump & verify AIR-H/AIR-L CFG/SSA/P1 and x86-64 MIR CFG/R1-R4 at -O1 and -O2")
    print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file")
    print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check")
    print(xav_self_test_usage())
    print("  --jobs <N>          Parallel worker threads for --self-test (1..16, default: 8)")
    print("  --compiler <path>   Compiler binary (default: next to this executable)")
    print("  --verbose, -v       Print per-target verification details")
    print("  --help, -h          Show this help message")
    return 0

# Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
# resolved), never CWD-relative: running a tool inside an untrusted checkout must not
# execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
# Find the index of the final '/' separator in a path string, or -1 if none.
def xav_last_slash(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xav_last_slash(s, al_wrap((i - 1)))

# Resolve the directory containing the running verifier binary via /proc/$PPID/exe.
# !caps: !exec
def xav_self_dir():
    ex = sys_exec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "")
    raw = nth(1, ex)
    n0 = al_len(raw)
    out = (
        al_sub(raw, 0, al_wrap((n0 - 1)))
        if ((n0 > 0) and al_num_eq(al_at(raw, al_wrap((n0 - 1))), 10))
        else raw
    )
    n = al_len(out)
    if (al_num_eq(nth(0, ex), 0) and (n > 1) and al_num_eq(al_at(out, 0), 47)):
        i = xav_last_slash(out, al_wrap((n - 1)))
        if (i > 0):
            return al_sub(out, 0, i)
        else:
            return "/"
    else:
        return None

# Build a sibling binary path under the verifier's own install directory.
def xav_default_path(dir, name: str) -> str:
    if (dir is None):
        return ""
    elif al_equal(dir, "/"):
        return ("/" + name)
    else:
        return (dir + "/" + name)

# Populate the default sibling alien-compiler path when --compiler was not supplied.
# !caps: !exec
def xav_fill_defaults(cfg: XaiCfgMap) -> XaiCfgMap:
    if (cfg.get("compiler") is None):
        return map_put(cfg, "compiler", xav_default_path(xav_self_dir(), "alien-compiler"))
    else:
        return cfg

# Construct the default CLI configuration map before argument parsing.
def xav_default_cfg() -> XaiCfgMap:
    m = {}
    m_2 = map_put(m, "file", None)
    m_3 = map_put(m_2, "air-file", None)
    m_4 = map_put(m_3, "check-encoder", None)
    m_5 = map_put(m_4, "self-test", None)
    m_6 = map_put(m_5, "compiler", None)
    m_7 = map_put(m_6, "jobs", 8)
    m_8 = map_put(m_7, "verbose", None)
    m_9 = map_put(m_8, "help", None)
    return m_9

# Parse a strictly positive decimal integer string for --jobs, returning nil on non-digits.
def xav_parse_pos_int_loop(s: str, i: int, n: int, acc: int):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xav_parse_pos_int_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        else:
            return None

# Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags.
def xav_parse_args_loop(args: XaiStrList, cfg: XaiCfgMap) -> tuple[bool, Any]:
    if (args is None):
        return cons(True, cfg)
    else:
        a = head(args)
        rem = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xav_parse_args_loop(rem, map_put(cfg, "help", True))
        elif (al_equal(a, "--verbose") or al_equal(a, "-v")):
            return xav_parse_args_loop(rem, map_put(cfg, "verbose", True))
        elif al_equal(a, "--check-encoder"):
            return xav_parse_args_loop(rem, map_put(cfg, "check-encoder", True))
        elif al_equal(a, "--self-test"):
            return xav_parse_args_loop(rem, map_put(cfg, "self-test", True))
        elif al_equal(a, "--jobs"):
            if (rem is None):
                return cons(None, "missing value for --jobs")
            else:
                sv = head(rem)
                jv = (None if al_num_eq(al_len(sv), 0) else xav_parse_pos_int_loop(sv, 0, al_len(sv), 0))
                if ((jv is None) or (jv < 1) or (jv > 16)):
                    return cons(None, ("invalid --jobs value (expected 1..16): " + sv))
                else:
                    return xav_parse_args_loop(tail(rem), map_put(cfg, "jobs", jv))
        elif al_equal(a, "--file"):
            if (rem is None):
                return cons(None, "missing value for --file")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "file", head(rem)))
        elif al_equal(a, "--air-file"):
            if (rem is None):
                return cons(None, "missing value for --air-file")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "air-file", head(rem)))
        elif al_equal(a, "--compiler"):
            if (rem is None):
                return cons(None, "missing value for --compiler")
            else:
                return xav_parse_args_loop(tail(rem), map_put(cfg, "compiler", head(rem)))
        else:
            return cons(None, ("unknown argument: " + a))

# Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1.
# !caps: (!io !fs-ro !exec)
def xav_finish(td, t0, ok_p: bool, msg: str) -> int:
    _rm = xav_rm_rf(td)
    ms = xav_ms_since(t0)
    if al_truthy(ok_p):
        print(("IR-VERIFY PASS (" + str(ms) + " ms): " + msg))
        return 0
    else:
        xav_write_stderr(("IR-VERIFY FAIL (" + str(ms) + " ms): " + msg + "\n"))
        return 1

# Verify a single .aln source file's AIR-H/AIR-L/MIR under AIR, AIR m4b, and AIR -O2.
# !caps: (!io !fs-ro !exec !try)
def xav_run_file_mode(cfg: XaiCfgMap, td: str, t0) -> int:
    comp = cfg.get("compiler")
    lp = cfg.get("file")
    if (not al_truthy(xav_file_exists_p(lp))):
        return xav_finish(td, t0, None, ("source file not found: " + lp))
    else:
        rt_tbls = xav_make_rt_tables()
        ok1, m1, af1, mf1, mi1 = xav_verify_lisp_air_rt(comp, lp, td, "file_air", None, rt_tbls)
        if (ok1 is None):
            return xav_finish(td, t0, None, (lp + " (AIR): " + m1))
        else:
            ok2, m2, af2, mf2, mi2 = xav_verify_lisp_air_rt(comp, lp, td, "file_m4b", True, rt_tbls)
            if (ok2 is None):
                return xav_finish(td, t0, None, (lp + " (AIR m4b): " + m2))
            else:
                ok3, m3, af3, mf3, mi3 = xav_verify_lisp_air_o2_rt(comp, lp, td, "file_air_o2", rt_tbls)
                if (ok3 is None):
                    return xav_finish(td, t0, None, (lp + " (AIR -O2): " + m3))
                else:
                    return xav_finish(td, t0, True, ("file=" + lp + " air(air_fns=" + str(af1) + ",mir_fns=" + str(mf1) + ",mir_insts=" + str(mi1) + ")" + " air-m4b(air_fns=" + str(af2) + ",mir_fns=" + str(mf2) + ",mir_insts=" + str(mi2) + ")" + " air-o2(air_fns=" + str(af3) + ",mir_fns=" + str(mf3) + ",mir_insts=" + str(mi3) + ")"))

# Exported CLI entrypoint dispatching --air-file, --file, --check-encoder, and --self-test modes.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main():
    t0 = sys_time_ns()
    pres = xav_parse_args_loop(tail(sys_argv()), xav_default_cfg())
    if (head(pres) is None):
        return xav_err(tail(pres))
    else:
        cfg = xav_fill_defaults(tail(pres))
        if al_truthy(cfg.get("help")):
            return xav_print_help()
        elif (not (cfg.get("air-file") is None)):
            ap = cfg.get("air-file")
            ok, msg, af, mf, mi = xav_verify_air_file(ap)
            if al_truthy(ok):
                return xav_finish(None, t0, True, ("air-file=" + ap + " air_fns=" + str(af) + " mir_fns=" + str(mf) + " mir_insts=" + str(mi)))
            else:
                return xav_finish(None, t0, None, (ap + ": " + msg))
        elif (al_truthy(cfg.get("self-test")) or
            al_truthy(cfg.get("check-encoder")) or
            (not (cfg.get("file") is None))):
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
                        ok, msg = xav_run_self_test(comp, td, cfg.get("verbose"), cfg.get("jobs"))
                        return xav_finish(td, t0, ok, msg)
                    elif al_truthy(cfg.get("check-encoder")):
                        ok, msg = xav_run_check_encoder(comp, td)
                        return xav_finish(td, t0, ok, msg)
                    else:
                        return xav_run_file_mode(cfg, td, t0)
        else:
            xav_print_help()
            return 1

