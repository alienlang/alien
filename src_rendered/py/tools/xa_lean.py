# [Alien pure view (python) | 827 fns, 0 structs | 58 effectful]
# effects: sys-exec=6, spawn=1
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Hygienic Result short-circuiting binders for (cons t val) / (cons nil err)
# macro
def xal_let_ok(bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xal-let-ok"), tail(bnds), *body]]]]

# Short-circuiting Result binder that maps the first error through err-fn before aborting.
# macro
def xal_let_ok_or(err_fn, bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [err_fn, [sym("cdr"), sym("res#")]], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xal-let-ok-or"), err_fn, tail(bnds), *body]]]]

# Short-circuiting Result binder that collapses any error pair into nil for optional parsers.
# macro
def xal_let_ok_nil(bnds, *body):
    if (bnds is None):
        if (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], None, [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xal-let-ok-nil"), tail(bnds), *body]]]]

# Discovered pure macros (via alien-fmt --discover-macros)
# Checks whether an AST/IR node pair starts with the given tag symbol.
# macro
def xaln_tag_p(node, tag):
    return [sym("eq"), [sym("car"), node], tag]

# Emits a typed Lean binary-operator application when both operands match expected scalar types.
# macro
def xaln_emit_binop(e0, e1, t0, t1, ret_ty, pfx):
    return [sym("let*"), [[sym("v0#"), e0], [sym("v1#"), e1]], [sym("if"), [sym("and"), [sym("not"), [sym("null"), sym("v0#")]], [sym("not"), [sym("null"), sym("v1#")]], [sym("xaln-tag-p"), sym("v0#"), t0], [sym("xaln-tag-p"), sym("v1#"), t1]], [sym("cons"), ret_ty, [sym("cat"), pfx, [sym("cdr"), sym("v0#")], " ", [sym("cdr"), sym("v1#")], ")"]], None]]

# Type aliases for common Alien-to-Lean extractor container, result, and predicate shapes.
type XalStrList = list[str]

type XalSymList = list[str]

type XalStrMap = dict[str, str]

type XalStrSet = dict[str, bool]

type XalSymSet = dict[str, bool]

type XalSymUSet = dict[str, bool]

type XalSymIntUMap = dict[str, int]

type XalSymAnyUMap = dict[str, Any]

type XalSymListUMap = dict[str, list[str]]

type XalStrPair = tuple[str, str]

type XalResPair = tuple[bool, Any]

type XalRes[A] = tuple[bool, A]

type XalPred[A] = Callable[[A], bool]

# Discards an error message and returns the empty failure sentinel (nil . nil).
def xal_fail_cons(_msg) -> tuple[bool, Any]:
    return cons(None, None)

# Packs an extraction failure message into a 3-slot result vector for callers expecting a triple.
def xal_fail_vec3(msg: str) -> list[Any]:
    return [None, msg, None]

# Writes a string to stdout, stripping a trailing newline because Alien's print appends one.
# !caps: !io
def xal_write_stdout(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, -1), 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# Writes diagnostics to stderr when /dev/stderr exists, falling back to stdout otherwise.
# !caps: (!io !fs)
def xal_write_stderr(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        if al_num_eq(al_at(s, -1), 10):
            return print_err(al_sub(s, 0, al_wrap((n - 1))))
        else:
            return print_err(s)
    else:
        return xal_write_stdout(s)

# Prints a prefixed alien-lean error diagnostic to stderr and returns the specified exit status.
# !caps: (!io !fs)
def xal_err_code(msg: str, code: int) -> int:
    xal_write_stderr(("alien-lean: error: " + msg + "\n"))
    return code

# Prints a prefixed alien-lean error diagnostic to stderr and returns exit code 1.
# !caps: (!io !fs)
def xal_err(msg: str) -> int:
    return xal_err_code(msg, 1)

# Returns the smaller of two fixnums.
def xal_min2(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Tail-recursively prepends a reversed list onto a tail list without stack growth.
def xal_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xal_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Concatenates two lists in linear time using tail-recursive reversal.
def xal_append_fast[A](xs: list[A], ys: list[A]) -> list[A]:
    return xal_rev_append(reverse(xs), ys)

# Tail-recursively checks that every element of a list satisfies a predicate function.
def xal_list_all_p[A](pred: XalPred[A], xs: list[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xal_list_all_p(pred, tail(xs))
    else:
        return None

# Tail-recursively maps a function over a list into a reversed accumulator.
def xal_list_map_rev[A, B](f: Callable[[A], B], xs: list[A], acc: list[B]) -> list[B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xal_list_map_rev(f, tail(xs), cons(f(head(xs)), acc))

# Maps a pure function over a list in linear time preserving element order.
def xal_list_map[A, B](f: Callable[[A], B], xs: list[A]) -> list[B]:
    return xal_list_map_rev(f, xs, None)

# Tail-recursively counts elements of a proper list, returning -1 if an improper tail is encountered.
def xal_proper_list_len_loop(xs: Any, acc: int) -> int:
    if (xs is None):
        return acc
    elif pairp(xs):
        return xal_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Returns the length of a proper list, or -1 for dotted/non-list values.
def xal_proper_list_len(xs: Any) -> int:
    return xal_proper_list_len_loop(xs, 0)

# Tests whether a value is a nil-terminated proper list.
def xal_proper_list_p(xs: Any) -> bool:
    return al_bool((xal_proper_list_len(xs) >= 0))

# Validates that a value is a proper list whose elements are all symbols (e.g. law binder lists).
def xal_all_symbols_p(xs: Any) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and symbolp(head(xs))):
        return xal_all_symbols_p(tail(xs))
    else:
        return None

# Checks the 5-element syntactic shape of law/bidi-law/verify-theorem forms before purity checking.
def xal_law_form_valid_p(f):
    return (
        (
            (
                (xal_all_symbols_p(nth(2, f)) if (not al_eq(head(tail(f)), True)) else None)
                if (not (head(tail(f)) is None))
                else None
            )
            if symbolp(head(tail(f)))
            else None
        )
        if al_num_eq(xal_proper_list_len(f), 5)
        else None
    )

# Builds a uniform error result for syntactically invalid law or verify-theorem declarations.
def xal_malformed_law(f):
    return cons(None, ("Malformed " + str(head(f)) + ": expected (name (vars...) lhs rhs)"))

# Computes non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
# !caps: !io
def xal_ms_since(t0):
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return al_div(dt, 1000000)

# Formats a nanosecond duration as rounded milliseconds with one decimal digit for CLI timing logs.
def xal_format_ms(dt_ns):
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Checks via sys-stat that a path exists and is not a directory.
# !caps: !fs-ro
def xal_regular_file_p(path: str) -> bool:
    st = sys_stat(path)
    return (al_bool((not (st is None))) and al_bool((not al_truthy(nth(3, st)))))

# Checks that a path is a regular file with any POSIX execute permission bit (0o111) set.
# !caps: !fs-ro
def xal_executable_p(path: str) -> bool:
    st = sys_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Scans backwards to strip trailing ASCII space, tab, CR, and LF bytes from a string.
def xal_trim_ws_right(s: str, i: int) -> str:
    if (i <= 0):
        return ""
    else:
        c = al_at(s, al_wrap((i - 1)))
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 13) or al_num_eq(c, 9)):
            return xal_trim_ws_right(s, al_wrap((i - 1)))
        else:
            return al_sub(s, 0, i)

# Trims trailing ASCII whitespace from a string.
def xal_trim_right(s: str) -> str:
    return xal_trim_ws_right(s, al_len(s))

# Tail-recursively counts newline bytes in a string using fast byte-search scans.
def xal_count_lines_loop(s: str, i: int, n: int, acc: int) -> int:
    hit = bytes_find_byte(s, i, 10)
    if (hit < 0):
        return acc
    else:
        return xal_count_lines_loop(s, al_wrap((hit + 1)), n, al_wrap((acc + 1)))

# Counts display lines in emitted Lean source, counting a non-newline-terminated final line.
def xal_count_lines(s: str) -> int:
    n = al_len(s)
    if al_num_eq(n, 0):
        return 0
    else:
        nls = xal_count_lines_loop(s, 0, n, 0)
        if al_num_eq(al_at(s, al_wrap((n - 1))), 10):
            return nls
        else:
            return al_wrap((nls + 1))

# Reports whether a string contains a literal byte substring.
def xal_str_contains_p(hay: str, needle: str) -> bool:
    return al_bool((string_find(hay, needle, 0) >= 0))

# Reports whether a string starts with a given literal byte prefix.
def xal_str_starts_with_p(s: str, pfx: str) -> bool:
    return string_eq_at(s, 0, pfx)

# Joins Lean source fragments in one allocation without building an interleaved list.
def xal_join(items: XalStrList, sep: str) -> str:
    return string_join(items, sep)

# Walks a vector backwards to construct its element list in original order.
def xal_vec_to_list_loop[A](v: list[A], i: int, acc: list[A]) -> list[A]:
    if (i < 0):
        return acc
    else:
        return xal_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_at(v, i), acc))

# Converts a vector into a proper list for uniform AST traversal.
def xal_vec_to_list[A](v: list[A]) -> list[A]:
    return xal_vec_to_list_loop(v, al_wrap((al_len(v) - 1)), None)

# Source reader.  The extractor MUST read a program exactly as the compiler does, so it uses the builtin `parse-lisp`
# (the compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, dotted tails,
# ASCII case folding of symbols) instead of a private re-implementation; a re-implementation drifted (it did not know
# `|"|`, so `(quote |"|)` read as two atoms and a one-argument `eq` was extracted).  Guarded parsing uses pure `try-parse-lisp`.
# f64 values have no faithful Lean model (a Lean Float is not the runtime's IEEE double under every operation and the
# printed form is only opaque), so a float literal anywhere in a program -- code or quoted data -- is rejected here
# rather than modelled as exact.  (`|1.5|` is a symbol, not a float literal, and is accepted.)
# Checks that every byte in a string slice is an ASCII decimal digit.
def xal_all_digits(s: str, idx: int, n: int) -> bool:
    if (idx >= n):
        return True
    else:
        cc = al_at(s, idx)
        if ((cc < 48) or (cc > 57)):
            return None
        else:
            return xal_all_digits(s, al_wrap((idx + 1)), n)

# Recognizes signed or unsigned base-10 integer spellings to distinguish exact ints from floats.
def xal_is_int_str(s: str) -> bool:
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    else:
        c0 = al_at(s, 0)
        if (al_num_eq(c0, 45) and (n > 1)):
            return xal_all_digits(s, 1, n)
        else:
            return xal_all_digits(s, 0, n)

# Iteratively walks parsed S-expressions and vectors to detect any unmodelled f64 literal.
def xal_has_f64_p(stk: list[Any]) -> bool:
    if (stk is None):
        return None
    else:
        x = head(stk)
        rest = tail(stk)
        if f64p(x):
            return True
        elif pairp(x):
            return xal_has_f64_p(cons(head(x), cons(tail(x), rest)))
        elif vecp(x):
            return xal_has_f64_p(xal_rev_append(reverse(xal_vec_to_list(x)), rest))
        else:
            return xal_has_f64_p(rest)

# Parses Alien source via the compiler's own parse-lisp reader and fails closed on any f64 literal.
def xal_parse_lisp(src: str) -> XalResPair:
    forms = parse_lisp(src)
    if al_truthy(xal_has_f64_p([forms])):
        return cons(
            None,
            "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
        )
    else:
        return cons(True, forms)

# Parses Alien source with pure `try-parse-lisp`, returning `(t . forms)` or `(nil . msg)` without `!try`.
def xal_parse_lisp_guarded(src: str) -> XalResPair:
    r = try_parse_lisp(src)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return cons(None, ("parse error: " + str(al_at(r, 1))))
    elif al_truthy(xal_has_f64_p([al_at(r, 1)])):
        return cons(
            None,
            "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
        )
    else:
        return cons(True, al_at(r, 1))

# Pushes right-hand-side expressions of let-style bindings onto a traversal worklist.
def xal_push_bind_vals(binds, stk):
    if (binds is None):
        return stk
    else:
        b = head(binds)
        if (pairp(b) and pairp(tail(b))):
            return xal_push_bind_vals(tail(binds), cons(head(tail(b)), stk))
        else:
            return xal_push_bind_vals(tail(binds), stk)

# Pushes all test and body expressions from cond clauses onto a traversal worklist.
def xal_push_cond_clauses(clauses, stk):
    if (clauses is None):
        return stk
    else:
        cl = head(clauses)
        if pairp(cl):
            return xal_push_cond_clauses(tail(clauses), xal_rev_append(cl, stk))
        else:
            return xal_push_cond_clauses(tail(clauses), stk)

# Recognizes the case-insensitive :when guard keyword inside match clauses.
def xal_when_kw_p(x):
    return (symbolp(x) and al_equal(string_downcase(str(x)), ":when"))

# Returns (vec ok pat has-guard guard body-list)
def xal_split_match_clause(cl):
    if ((not pairp(cl)) or (not al_truthy(xal_proper_list_p(cl)))):
        return [None, None, None, None, None]
    else:
        pat = head(cl)
        rest = tail(cl)
        if (pairp(rest) and al_truthy(xal_when_kw_p(head(rest)))):
            if (pairp(tail(rest)) and pairp(tail(tail(rest)))):
                return [True, pat, True, nth(1, rest), tail(tail(rest))]
            else:
                return [None, None, None, None, None]
        else:
            return [True, pat, None, True, rest]

# Pushes body expressions of case clauses (skipping datum key lists) onto a traversal worklist.
def xal_push_case_clauses(clauses, stk):
    if (clauses is None):
        return stk
    else:
        cl = head(clauses)
        if (pairp(cl) and pairp(tail(cl))):
            return xal_push_case_clauses(tail(clauses), xal_rev_append(tail(cl), stk))
        else:
            return xal_push_case_clauses(tail(clauses), stk)

# Validates match clause structure and pushes each arm's optional :when guard and body onto the stack.
def xal_push_match_clauses(clauses, stk):
    if (clauses is None):
        return cons(True, stk)
    else:
        sr = xal_split_match_clause(head(clauses))
        if (al_at(sr, 0) is None):
            return cons(None, None)
        else:
            hasg = al_at(sr, 2)
            guard = al_at(sr, 3)
            body = al_at(sr, 4)
            __th_1 = (cons(guard, stk) if al_truthy(hasg) else stk)
            __th_2 = xal_rev_append(body, __th_1)
            return xal_push_match_clauses(tail(clauses), __th_2)

# Identifies stateful, I/O, actor, FFI, JIT, or unmodelled float-vector primitives forbidden in pure code.
def xal_impure_op_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        s = string_downcase(str(sym_2))
        return (
            True
            if al_equal(s, "defvar")
            else (
                True
                if al_equal(s, "setq")
                else (
                    True
                    if al_equal(s, "while")
                    else (
                        True
                        if al_equal(s, "print")
                        else (
                            True
                            if al_equal(s, "print-err")
                            else (
                                True
                                if al_equal(s, "write-stdout")
                                else (
                                    True
                                    if al_equal(s, "read-file")
                                    else (
                                        True
                                        if al_equal(s, "write-file")
                                        else (
                                            True
                                            if al_equal(s, "append-file")
                                            else (
                                                True
                                                if al_equal(s, "bytes-write-file")
                                                else (
                                                    True
                                                    if al_equal(s, "bytes-patch-u32")
                                                    else (
                                                        True
                                                        if al_equal(s, "read-line")
                                                        else (
                                                            True
                                                            if al_equal(s, "mmap-file")
                                                            else (
                                                                True
                                                                if al_equal(s, "cli-args")
                                                                else (
                                                                    True
                                                                    if al_equal(s, "spawn")
                                                                    else (
                                                                        True
                                                                        if al_equal(s, "pmap")
                                                                        else (
                                                                            True
                                                                            if al_equal(s, "pmap-vec")
                                                                            else (
                                                                                True
                                                                                if al_equal(s, "pfold")
                                                                                else (
                                                                                    True
                                                                                    if al_equal(s, "future")
                                                                                    else (
                                                                                        True
                                                                                        if al_equal(s, "force")
                                                                                        else (
                                                                                            True
                                                                                            if al_equal(s, "futurep")
                                                                                            else (
                                                                                                True
                                                                                                if al_equal(s, "self")
                                                                                                else (
                                                                                                    True
                                                                                                    if al_equal(s, "send")
                                                                                                    else (
                                                                                                        True
                                                                                                        if al_equal(s, "recv")
                                                                                                        else (
                                                                                                            True
                                                                                                            if al_equal(s, "recv-timeout")
                                                                                                            else (
                                                                                                                True
                                                                                                                if al_equal(s, "monitor")
                                                                                                                else (
                                                                                                                    True
                                                                                                                    if al_equal(s, "make-pid")
                                                                                                                    else (
                                                                                                                        True
                                                                                                                        if al_equal(s, "xa-write-elf-raw")
                                                                                                                        else (
                                                                                                                            True
                                                                                                                            if al_equal(s, "xa-try")
                                                                                                                            else (
                                                                                                                                True
                                                                                                                                if al_equal(s, "error")
                                                                                                                                else (
                                                                                                                                    True
                                                                                                                                    if al_equal(s, "return-val")
                                                                                                                                    else (
                                                                                                                                        True
                                                                                                                                        if al_equal(s, "catch-return")
                                                                                                                                        else (
                                                                                                                                            True
                                                                                                                                            if al_equal(s, "apply")
                                                                                                                                            else (
                                                                                                                                                True
                                                                                                                                                if al_equal(s, "funcall")
                                                                                                                                                else al_or(
                                                                                                                                                    xal_str_starts_with_p(s, "sys-"),
                                                                                                                                                    lambda: (
                                                                                                                                                        True
                                                                                                                                                        if al_equal(s, "proc-spawn")
                                                                                                                                                        else (
                                                                                                                                                            True
                                                                                                                                                            if al_equal(s, "proc-write")
                                                                                                                                                            else (
                                                                                                                                                                True
                                                                                                                                                                if al_equal(s, "proc-read-line")
                                                                                                                                                                else (
                                                                                                                                                                    True
                                                                                                                                                                    if al_equal(s, "proc-wait")
                                                                                                                                                                    else al_or(
                                                                                                                                                                        xal_str_starts_with_p(s, "unix-"),
                                                                                                                                                                        lambda: al_or(
                                                                                                                                                                            xal_str_starts_with_p(s, "node-"),
                                                                                                                                                                            lambda: al_or(
                                                                                                                                                                                xal_str_starts_with_p(s, "xa-jit-"),
                                                                                                                                                                                lambda: al_or(
                                                                                                                                                                                    xal_str_starts_with_p(s, "f64-vec-"),
                                                                                                                                                                                    lambda: (al_equal(s, "f32-vec-dot") or al_equal(s, "f32-vec-sum"))
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Recognizes pure core special forms accepted by the Lean extractor.
def xal_pure_special_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("quote")):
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
    else:
        return None

# Builtin argument-count ranges, mirrored from the compiler (xa-builtin-info / xa-builtin-arity-range in
# src/xa_comp_analysis.aln): (min . max), max -1 = unbounded; nil = not checked here (+ * list append vec cat
# string-append and map accept any count).
def xal_builtin_arity_range(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("/")) or al_equal(__xar_case_k, sym("mod")) or al_equal(__xar_case_k, sym("fx+")) or al_equal(__xar_case_k, sym("fx*")) or al_equal(__xar_case_k, sym("fx/")) or al_equal(__xar_case_k, sym("fxmod")) or al_equal(__xar_case_k, sym("fxand")) or al_equal(__xar_case_k, sym("fxor")) or al_equal(__xar_case_k, sym("fxxor")) or al_equal(__xar_case_k, sym("fxshl")) or al_equal(__xar_case_k, sym("fxshr")) or al_equal(__xar_case_k, sym("<")) or al_equal(__xar_case_k, sym(">")) or al_equal(__xar_case_k, sym("<=")) or al_equal(__xar_case_k, sym(">=")) or al_equal(__xar_case_k, sym("=")) or al_equal(__xar_case_k, sym("fx<")) or al_equal(__xar_case_k, sym("fx>")) or al_equal(__xar_case_k, sym("fx<=")) or al_equal(__xar_case_k, sym("fx>=")) or al_equal(__xar_case_k, sym("fx=")) or al_equal(__xar_case_k, sym("eq")) or al_equal(__xar_case_k, sym("equal")) or al_equal(__xar_case_k, sym("cons")) or al_equal(__xar_case_k, sym("nth")) or al_equal(__xar_case_k, sym("assoc")) or al_equal(__xar_case_k, sym("member")) or al_equal(__xar_case_k, sym("vec-ref")) or al_equal(__xar_case_k, sym("i64-vec-make")) or al_equal(__xar_case_k, sym("i64-vec-ref")) or al_equal(__xar_case_k, sym("f32-vec-make")) or al_equal(__xar_case_k, sym("f32-vec-ref")) or al_equal(__xar_case_k, sym("f32-vec-add")) or al_equal(__xar_case_k, sym("f32-vec-scale")) or al_equal(__xar_case_k, sym("i32-vec-make")) or al_equal(__xar_case_k, sym("i32-vec-ref")) or al_equal(__xar_case_k, sym("i32-vec-add")) or al_equal(__xar_case_k, sym("i32-vec-dot")) or al_equal(__xar_case_k, sym("u8-vec-make")) or al_equal(__xar_case_k, sym("u8-vec-ref")) or al_equal(__xar_case_k, sym("map-get")) or al_equal(__xar_case_k, sym("map-has")) or al_equal(__xar_case_k, sym("map-del")) or al_equal(__xar_case_k, sym("get")) or al_equal(__xar_case_k, sym("has")) or al_equal(__xar_case_k, sym("del")) or al_equal(__xar_case_k, sym("char-code-at")) or al_equal(__xar_case_k, sym("byte")) or al_equal(__xar_case_k, sym("at")) or al_equal(__xar_case_k, sym("list-head-or")):
        return cons(2, 2)
    elif al_equal(__xar_case_k, sym("car")) or al_equal(__xar_case_k, sym("cdr")) or al_equal(__xar_case_k, sym("cadr")) or al_equal(__xar_case_k, sym("cddr")) or al_equal(__xar_case_k, sym("caar")) or al_equal(__xar_case_k, sym("cdar")) or al_equal(__xar_case_k, sym("reverse")) or al_equal(__xar_case_k, sym("length")) or al_equal(__xar_case_k, sym("null")) or al_equal(__xar_case_k, sym("not")) or al_equal(__xar_case_k, sym("pairp")) or al_equal(__xar_case_k, sym("numberp")) or al_equal(__xar_case_k, sym("symbolp")) or al_equal(__xar_case_k, sym("stringp")) or al_equal(__xar_case_k, sym("vecp")) or al_equal(__xar_case_k, sym("mapp")) or al_equal(__xar_case_k, sym("i64-vecp")) or al_equal(__xar_case_k, sym("f64-vecp")) or al_equal(__xar_case_k, sym("f32-vecp")) or al_equal(__xar_case_k, sym("i32-vecp")) or al_equal(__xar_case_k, sym("u8-vecp")) or al_equal(__xar_case_k, sym("vec-len")) or al_equal(__xar_case_k, sym("i64-vec-from-list")) or al_equal(__xar_case_k, sym("i64-vec-len")) or al_equal(__xar_case_k, sym("i64-vec-sum")) or al_equal(__xar_case_k, sym("f32-vec-from-list")) or al_equal(__xar_case_k, sym("f32-vec-len")) or al_equal(__xar_case_k, sym("i32-vec-from-list")) or al_equal(__xar_case_k, sym("i32-vec-len")) or al_equal(__xar_case_k, sym("i32-vec-sum")) or al_equal(__xar_case_k, sym("u8-vec-from-list")) or al_equal(__xar_case_k, sym("u8-vec-len")) or al_equal(__xar_case_k, sym("u8-vec-sum")) or al_equal(__xar_case_k, sym("map-len")) or al_equal(__xar_case_k, sym("string-length")) or al_equal(__xar_case_k, sym("symbol-to-string")) or al_equal(__xar_case_k, sym("string-to-symbol")) or al_equal(__xar_case_k, sym("sym")) or al_equal(__xar_case_k, sym("number-to-string")) or al_equal(__xar_case_k, sym("str")) or al_equal(__xar_case_k, sym("string-to-number")) or al_equal(__xar_case_k, sym("int")) or al_equal(__xar_case_k, sym("len")):
        return cons(1, 1)
    elif al_equal(__xar_case_k, sym("vec-set")) or al_equal(__xar_case_k, sym("i64-vec-set")) or al_equal(__xar_case_k, sym("f32-vec-set")) or al_equal(__xar_case_k, sym("i32-vec-set")) or al_equal(__xar_case_k, sym("u8-vec-set")) or al_equal(__xar_case_k, sym("u8-vec-find")) or al_equal(__xar_case_k, sym("map-put")) or al_equal(__xar_case_k, sym("put")) or al_equal(__xar_case_k, sym("substring")) or al_equal(__xar_case_k, sym("sub")) or al_equal(__xar_case_k, sym("map-get-or")) or al_equal(__xar_case_k, sym("get-or")) or al_equal(__xar_case_k, sym("vec-get-or")):
        return cons(3, 3)
    elif al_equal(__xar_case_k, sym("make-map")):
        return cons(0, 0)
    elif al_equal(__xar_case_k, sym("-")):
        return cons(1, -1)
    elif al_equal(__xar_case_k, sym("fx-")):
        return cons(1, 2)
    else:
        return None

# Formats a compiler-compatible arity mismatch diagnostic from a builtin's (min . max) range.
def xal_arity_error_text(name: str, rng: tuple[int, int], argc: int) -> str:
    return ("Arity mismatch: " + name + " expects " + ((str(head(rng)) + (" argument" if al_num_eq(head(rng), 1) else " arguments")) if al_num_eq(head(rng), tail(rng)) else (("at least " + str(head(rng)) + (" argument" if al_num_eq(head(rng), 1) else " arguments")) if (tail(rng) < 0) else (str(head(rng)) + " to " + str(tail(rng)) + " arguments"))) + ", got " + str(argc))

# nil when the call is fine (or not a checked builtin), else the compiler's error text
def xal_builtin_arity_problem(hd, args):
    rng = xal_builtin_arity_range(hd)
    if (rng is None):
        return None
    else:
        n = xal_proper_list_len(args)
        if ((n >= head(rng)) and ((tail(rng) < 0) or (n <= tail(rng)))):
            return None
        else:
            return xal_arity_error_text(str(hd), rng, n)

# Whitelists every pure Alien builtin that has a faithful definition in the Lean AVal prelude.
def xal_pure_builtin_p(op):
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
    elif al_equal(__xar_case_k, sym("list-head-or")):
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
    elif al_equal(__xar_case_k, sym("len")):
        return True
    elif al_equal(__xar_case_k, sym("at")):
        return True
    else:
        return None

# Parses a let binding target (either bare sym or typed (sym type)) while rejecting nil/t rebinding.
def xal_let_lhs_parts(lhs):
    if (symbolp(lhs) and (not (lhs is None)) and (not al_eq(lhs, True))):
        return cons(lhs, None)
    elif (pairp(lhs) and
        al_num_eq(xal_proper_list_len(lhs), 2) and
        symbolp(head(lhs)) and
        (not (head(lhs) is None)) and
        (not al_truthy(xaln_tag_p(lhs, True)))):
        return cons(head(lhs), head(tail(lhs)))
    else:
        return None

# Extracts the bound variable symbol from a possibly type-annotated let binding target.
def xal_let_lhs_sym(lhs):
    lp = xal_let_lhs_parts(lhs)
    if (lp is None):
        return None
    else:
        return head(lp)

# Rejects duplicate binding names (case-insensitively) within parallel let/par-let headers.
def xal_let_binds_no_dup_p(binds, seen):
    if (binds is None):
        return True
    else:
        b = head(binds)
        vs = (xal_let_lhs_sym(head(b)) if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)) else None)
        if (vs is None):
            return None
        else:
            key = string_downcase(str(vs))
            if (key in seen):
                return None
            else:
                return xal_let_binds_no_dup_p(tail(binds), map_put(seen, key, True))

# Validates the shape and optional type annotations of all bindings in a let/let*/par-let form.
def xal_valid_let_binds_p(binds, tmap):
    if (binds is None):
        return True
    elif (not pairp(binds)):
        return None
    else:
        b = head(binds)
        if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)):
            lp = xal_let_lhs_parts(head(b))
            if ((not (lp is None)) and ((tail(lp) is None) or al_truthy(xal_type_expr_p(tail(lp), tmap)))):
                return xal_valid_let_binds_p(tail(binds), tmap)
            else:
                return None
        else:
            return None

# Ensures every clause in a cond form is a non-empty proper list.
def xal_valid_clauses_p(clauses):
    if (clauses is None):
        return True
    elif (not pairp(clauses)):
        return None
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xal_proper_list_p(cl))):
            return xal_valid_clauses_p(tail(clauses))
        else:
            return None

# Records a bindable symbol in the lexical-scope map while ignoring nil and t constants.
def xal_pure_add_sym(s: Any, bnd: XalSymSet) -> XalSymSet:
    if (symbolp(s) and (not (s is None)) and (not al_eq(s, True))):
        return map_put(bnd, s, True)
    else:
        return bnd

# Inserts a list of parameter or binder symbols into the purity checker's lexical environment.
def xal_pure_add_syms(syms: list[Any], bnd: XalSymSet) -> XalSymSet:
    if (syms is None):
        return bnd
    else:
        return xal_pure_add_syms(tail(syms), xal_pure_add_sym(head(syms), bnd))

# Extends the lexical environment with pattern variables from a list of match sub-patterns.
def xal_pure_add_pat_vars_list(pats, bnd, vmap):
    if (pats is None):
        return bnd
    else:
        return xal_pure_add_pat_vars_list(tail(pats), xal_pure_add_pat_vars(head(pats), bnd, vmap), vmap)

# Adds variables bound by a match pattern (excluding wildcards, quotes, and nullary data ctors) to scope; patterns
# are pre-normalized by `xal-mnorm-pat`, so any `else` left in a pattern is an ordinary binder.
def xal_pure_add_pat_vars(pat, bnd, vmap):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return bnd
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or
            ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return bnd
        else:
            return map_put(bnd, pat, True)
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        if (al_truthy(xaln_tag_p(pat, sym("quote"))) or al_eq(head(pat), sym("__xa_vec_lit"))):
            return bnd
        else:
            return xal_pure_add_pat_vars_list(tail(pat), bnd, vmap)
    else:
        return bnd

# Pushes a list of expressions paired with a shared lexical environment onto the purity worklist.
def xal_pure_push(exprs, bnd, stk):
    if (exprs is None):
        return stk
    else:
        return xal_pure_push(tail(exprs), bnd, cons(cons(head(exprs), bnd), stk))

# The native comparator first checks object identity and raises on deep trees.
# A bounded query with only exact scalar leaves is independent of either case.
# Store a size bound in lexical bindings. Ordinary bindings carry the symbol t.
# Sums bounded structural sizes across compound key constructor arguments, aborting if budget runs out.
def xal_key_parts_size(args, bnd, budget):
    if (args is None):
        return 0
    elif ((budget <= 0) or (not pairp(args))):
        return None
    else:
        n = xal_key_size(head(args), bnd, budget)
        if (n is None):
            return None
        else:
            rest = xal_key_parts_size(tail(args), bnd, al_wrap((budget - n)))
            if (rest is None):
                return None
            else:
                return al_wrap((n + rest))

# Bounds the structural size of a map/member/assoc key expression to guarantee identity-independent equality.
def xal_key_size(expr, bnd, budget):
    if (budget <= 0):
        return None
    elif ((expr is None) or al_eq(expr, True) or stringp(expr)):
        return 1
    elif numberp(expr):
        if al_truthy(xal_is_int_str(str(expr))):
            return 1
        else:
            return None
    elif symbolp(expr):
        n = bnd.get(expr)
        if (numberp(n) and (n <= budget)):
            return n
        else:
            return None
    elif (not pairp(expr)):
        return None
    elif (al_truthy(xaln_tag_p(expr, sym("quote"))) and
        al_num_eq(xal_proper_list_len(expr), 2) and
        (symbolp(head(tail(expr))) or stringp(head(tail(expr))) or (head(tail(expr)) is None))):
        return 1
    elif ((not (head(expr) in bnd)) and
        al_truthy(member(head(expr), [sym("map"), sym("vec"), sym("list"), sym("cons")]))):
        n = xal_key_parts_size(tail(expr), bnd, al_wrap((budget - 1)))
        if (n is None):
            return None
        else:
            return al_wrap((n + 1))
    else:
        return None

# Verifies that every key position in a (map k v ...) literal satisfies the bounded scalar-leaf key check.
def xal_map_literal_keys_ok(args, bnd):
    if (args is None):
        return True
    else:
        return (
            (
                (
                    xal_map_literal_keys_ok(tail(tail(args)), bnd)
                    if al_truthy(xal_key_size(head(args), bnd, 64))
                    else None
                )
                if pairp(tail(args))
                else None
            )
            if pairp(args)
            else None
        )

# Enforces bounded, identity-independent keys on map, member, and assoc calls so Lean and runtime agree.
def xal_verified_keys_p(expr, bnd):
    hd = head(expr)
    if al_eq(hd, sym("map")):
        return xal_map_literal_keys_ok(tail(expr), bnd)
    elif al_truthy(member(
        hd,
        [
            sym("get"),
            sym("map-get"),
            sym("get-or"),
            sym("map-get-or"),
            sym("put"),
            sym("map-put"),
            sym("has"),
            sym("map-has"),
            sym("del"),
            sym("map-del")
        ]
    )):
        return (xal_key_size(nth(2, expr), bnd, 64) if pairp(tail(tail(expr))) else None)
    elif al_truthy(member(hd, [sym("member"), sym("assoc")])):
        return (xal_key_size(head(tail(expr)), bnd, 64) if pairp(tail(expr)) else None)
    else:
        return True

# Refines a lexical variable's key size to 1 in the then-branch of (symbolp x) or (stringp x) guards.
def xal_key_refine_then(test, bnd):
    if (pairp(test) and
        al_num_eq(xal_proper_list_len(test), 2) and
        al_truthy(member(head(test), [sym("symbolp"), sym("stringp")])) and
        (not (head(test) in bnd)) and
        symbolp(head(tail(test))) and
        (head(tail(test)) in bnd)):
        return map_put(bnd, head(tail(test)), 1)
    else:
        return bnd

# Queues let/let* initializer expressions and propagates bounded key sizes into the body scope.
def xal_pure_push_let_loop(binds, eval_bnd, body_bnd, seq_p, rvals):
    if (binds is None):
        return cons(rvals, body_bnd)
    else:
        b = head(binds)
        vsym = xal_let_lhs_sym(head(b))
        rvals1 = cons(cons(head(tail(b)), eval_bnd), rvals)
        size = xal_key_size(head(tail(b)), eval_bnd, 64)
        body_bnd1 = (
            map_put(body_bnd, vsym, (size if al_truthy(size) else True))
            if (symbolp(vsym) and (not (vsym is None)) and (not al_eq(vsym, True)))
            else body_bnd
        )
        return xal_pure_push_let_loop(tail(binds), (body_bnd1 if al_truthy(seq_p) else eval_bnd), body_bnd1, seq_p, rvals1)

# Schedules let/let*/par-let initializers and body forms in evaluation order for the purity verifier.
def xal_pure_push_let(binds, body, bnd, seq_p, rem):
    lr = xal_pure_push_let_loop(binds, bnd, bnd, seq_p, None)
    rvals = head(lr)
    body_bnd = tail(lr)
    stk1 = xal_pure_push(reverse(body), body_bnd, rem)
    return xal_rev_append(rvals, stk1)

# Pushes reversed cond clauses onto the purity stack so clauses are checked left-to-right.
def xal_pure_push_cond_clauses_rev(rclauses, bnd, stk):
    if (rclauses is None):
        return stk
    else:
        cl = head(rclauses)
        return xal_pure_push_cond_clauses_rev(tail(rclauses), bnd, (xal_pure_push(reverse(cl), bnd, stk) if pairp(cl) else stk))

# Pushes reversed case clause bodies onto the purity stack without treating key datums as expressions.
def xal_pure_push_case_clauses_rev(rclauses, bnd, stk):
    if (rclauses is None):
        return stk
    else:
        cl = head(rclauses)
        return xal_pure_push_case_clauses_rev(tail(rclauses), bnd, (xal_pure_push(reverse(tail(cl)), bnd, stk) if (pairp(cl) and pairp(tail(cl))) else stk))

# Validates reversed match arms and queues each arm's :when guard and body under its pattern bindings.
def xal_pure_push_match_clauses_rev(rclauses, bnd, vmap, stk):
    if (rclauses is None):
        return cons(True, stk)
    else:
        sr = xal_split_match_clause(head(rclauses))
        if (al_at(sr, 0) is None):
            return cons(None, None)
        else:
            arm_bnd = xal_pure_add_pat_vars(al_at(sr, 1), bnd, vmap)
            stk1 = xal_pure_push(reverse(al_at(sr, 4)), arm_bnd, stk)
            stk2 = (cons(cons(al_at(sr, 3), arm_bnd), stk1) if al_truthy(al_at(sr, 2)) else stk1)
            return xal_pure_push_match_clauses_rev(tail(rclauses), bnd, vmap, stk2)

# Tail-recursive static purity, arity, key-safety, and model-coverage verifier over an expression worklist.
def xal_check_expr_pure_loop(stk, ctx, allowed, effects, vmap, tmap):
    if (stk is None):
        return cons(True, None)
    else:
        item = head(stk)
        expr = head(item)
        bnd = tail(item)
        rem = tail(stk)
        if vecp(expr):
            return xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
        elif (not pairp(expr)):
            if ((not symbolp(expr)) or (expr is None) or al_eq(expr, True) or (expr in bnd)):
                return xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
            elif ((not (vmap is None)) and (expr in vmap) and (al_at(vmap.get(expr), 2) is None)):
                return cons(
                    None,
                    ("Lean verify error: bare nullary constructor " + str(expr) + " is a function value at runtime (write (" + str(expr) + ") to construct it)")
                )
            elif (al_truthy(xal_impure_op_p(expr)) or ((not (effects is None)) and (expr in effects))):
                return cons(None, ("Lean verify error: effectful op/function cannot be used as value: " + str(expr)))
            elif al_truthy(xal_pure_special_p(expr)):
                return cons(None, ("Lean verify error: special form cannot be used as value: " + str(expr)))
            elif ((((not (allowed is None)) and (expr in allowed)) or al_truthy(xal_pure_builtin_p(expr))) and
                (not ((not (vmap is None)) and (expr in vmap) and (al_at(vmap.get(expr), 2) is None)))):
                return cons(None, ("Lean verify error: first-class function value is unsupported: " + str(expr)))
            elif al_truthy(xal_known_type_sym_p(expr)):
                return cons(
                    None,
                    ("Lean verify error: unbound variable " + str(expr) + " in " + ctx + " (a type name used as a value, e.g. a return type written after the parameter list; the compiler rejects it with Unbound variable)")
                )
            else:
                return xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
        else:
            hd = head(expr)
            if (not symbolp(hd)):
                return cons(None, ("purity violation in " + ctx + ": non-symbol call head"))
            elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
                return xal_check_expr_pure_loop(rem, ctx, allowed, effects, vmap, tmap)
            elif al_truthy(xal_impure_op_p(hd)):
                return cons(None, ("purity violation in " + ctx + ": forbidden impure form (" + str(hd) + " ...)"))
            elif (al_eq(hd, sym("if")) and al_num_eq(xal_proper_list_len(expr), 4)):
                test = head(tail(expr))
                return xal_check_expr_pure_loop(cons(
                    cons(test, bnd),
                    cons(cons(nth(2, expr), xal_key_refine_then(test, bnd)), cons(cons(nth(3, expr), bnd), rem))
                ), ctx, allowed, effects, vmap, tmap)
            elif (al_eq(hd, sym("map")) and
                ((sym("make-map") in bnd) or
                    (sym("map-put") in bnd) or
                    ((not (effects is None)) and (sym("make-map") in effects)) or
                    ((not (effects is None)) and (sym("map-put") in effects)))):
                return cons(None, ("Lean verify error: shadowed map constructor in " + ctx))
            elif (not al_truthy(xal_verified_keys_p(expr, bnd))):
                return cons(
                    None,
                    ("Lean verify error: unbounded or identity-sensitive key in " + ctx + " (" + str(hd) + ")")
                )
            elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))):
                if (al_truthy(xal_proper_list_p(expr)) and
                    (xal_proper_list_len(expr) >= 3) and
                    al_truthy(xal_valid_let_binds_p(head(tail(expr)), tmap)) and
                    (al_eq(hd, sym("let*")) or al_truthy(xal_let_binds_no_dup_p(head(tail(expr)), {})))):
                    return xal_check_expr_pure_loop(xal_pure_push_let(head(tail(expr)), tail(tail(expr)), bnd, al_eq(hd, sym("let*")), rem), ctx, allowed, effects, vmap, tmap)
                else:
                    return cons(None, ("purity violation in " + ctx + ": malformed or duplicate " + str(hd) + " bindings"))
            elif (al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))):
                if (al_truthy(xal_proper_list_p(expr)) and
                    (xal_proper_list_len(expr) >= 4) and
                    al_truthy(xal_proper_list_p(head(tail(expr)))) and
                    al_truthy(xal_all_symbols_p(head(tail(expr)))) and
                    (not al_truthy(member(None, head(tail(expr))))) and
                    (not al_truthy(member(True, head(tail(expr)))))):
                    prod = nth(2, expr)
                    body_bnd = xal_pure_add_syms(head(tail(expr)), bnd)
                    stk1 = xal_pure_push(reverse(tail(tail(tail(expr)))), body_bnd, rem)
                    stk2 = (
                        xal_pure_push(reverse(tail(prod)), bnd, stk1)
                        if (pairp(prod) and
                            al_truthy(xaln_tag_p(prod, sym("values"))) and
                            al_truthy(xal_proper_list_p(prod)))
                        else cons(cons(prod, bnd), stk1)
                    )
                    return xal_check_expr_pure_loop(stk2, ctx, allowed, effects, vmap, tmap)
                else:
                    return cons(None, ("purity violation in " + ctx + ": malformed " + str(hd) + " form"))
            elif (al_eq(hd, sym("values")) and (not al_num_eq(xal_proper_list_len(tail(expr)), 1))):
                return cons(
                    None,
                    ("unsupported in verified model in " + ctx + ": (values ...) with " + str(xal_proper_list_len(tail(expr))) + " value(s) is only modelled as the direct producer of bind/mv-let (the runtime returns only the first value in every other context)")
                )
            elif al_eq(hd, sym("cond")):
                if (al_truthy(xal_proper_list_p(expr)) and al_truthy(xal_valid_clauses_p(tail(expr)))):
                    return xal_check_expr_pure_loop(xal_pure_push_cond_clauses_rev(reverse(tail(expr)), bnd, rem), ctx, allowed, effects, vmap, tmap)
                else:
                    return cons(None, ("purity violation in " + ctx + ": malformed cond clauses"))
            elif al_eq(hd, sym("case")):
                if (al_truthy(xal_proper_list_p(expr)) and
                    (xal_proper_list_len(expr) >= 2) and
                    al_truthy(xal_valid_case_clauses_p(tail(tail(expr)), None))):
                    scrut = head(tail(expr))
                    stk1 = xal_pure_push_case_clauses_rev(reverse(tail(tail(expr))), bnd, rem)
                    return xal_check_expr_pure_loop(cons(cons(scrut, bnd), stk1), ctx, allowed, effects, vmap, tmap)
                else:
                    return cons(None, ("purity violation in " + ctx + ": malformed case form"))
            elif al_eq(hd, sym("match")):
                if (al_truthy(xal_proper_list_p(expr)) and
                    (xal_proper_list_len(expr) >= 2) and
                    al_truthy(xal_proper_list_p(tail(tail(expr))))):
                    scrut = head(tail(expr))
                    mr = xal_pure_push_match_clauses_rev(reverse(tail(tail(expr))), bnd, vmap, rem)
                    if (head(mr) is None):
                        return cons(None, ("purity violation in " + ctx + ": malformed match clause (check :when guard and body)"))
                    else:
                        return xal_check_expr_pure_loop(cons(cons(scrut, bnd), tail(mr)), ctx, allowed, effects, vmap, tmap)
                else:
                    return cons(None, ("purity violation in " + ctx + ": malformed match form"))
            elif ((not (effects is None)) and (hd in effects)):
                return cons(
                    None,
                    ("purity violation in " + ctx + ": pure code cannot call effectful function " + str(hd) + " (" + effects.get(hd) + ")")
                )
            elif (al_truthy(xal_proper_list_p(tail(expr))) and
                al_truthy(xal_pure_builtin_p(hd)) and
                (not (hd in bnd)) and
                (not ((not (allowed is None)) and (hd in allowed))) and
                al_truthy(xal_builtin_arity_problem(hd, tail(expr)))):
                return cons(None, xal_builtin_arity_problem(hd, tail(expr)))
            elif (al_truthy(xal_pure_special_p(hd)) or
                al_truthy(xal_pure_builtin_p(hd)) or
                ((not (allowed is None)) and (hd in allowed))):
                if al_truthy(xal_proper_list_p(tail(expr))):
                    return xal_check_expr_pure_loop(xal_pure_push(reverse(tail(expr)), bnd, rem), ctx, allowed, effects, vmap, tmap)
                else:
                    return cons(None, ("purity violation in " + ctx + ": improper call form (" + str(hd) + " ...)"))
            else:
                return cons(None, ("purity violation in " + ctx + ": disallowed or unmodeled op (" + str(hd) + " ...)"))

# Lists collection type names that permit Alien's linear-ownership '!' prefix (e.g. !map, !vec).
def xal_bang_base_p(s):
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

# Lowercases a type name and strips a valid leading linear-ownership '!' sigil.
def xal_unbang_type_str(sym_2):
    s = string_downcase((str(sym_2) if symbolp(sym_2) else sym_2))
    if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
        base = al_sub(s, 1, al_len(s))
        if al_truthy(xal_bang_base_p(base)):
            return base
        else:
            return s
    else:
        return s

# Recognizes built-in Alien type keywords (scalars, vectors, maps, lists, pairs, pids).
def xal_known_type_sym_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        s = xal_unbang_type_str(sym_2)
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
                                                                                                        (al_equal(s, "list") or (al_equal(s, "pair") or (al_equal(s, "fn") or al_equal(s, "function"))))
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )

# Typed-i64 guards of the AVal model (see the SOUNDNESS POLICY): the runtime checks every typed i64 parameter and
# every `-> i64` return against the 61-bit fixnum range (type error for a non-integer, "i64 overflow" outside it).
# Tests whether a type annotation denotes a 61-bit fixnum-checked integer (i64, int, or fixnum).
def xal_i64_type_p(ty):
    if ((ty is None) or (not symbolp(ty))):
        return None
    else:
        s = xal_unbang_type_str(ty)
        return (al_equal(s, "i64") or (al_equal(s, "int") or al_equal(s, "fixnum")))

# Collects Lean `aIn61` guard conjuncts for every typed i64 parameter of a function.
def xal_i64_param_conds(params, ptypes, acc):
    if ((params is None) or (not pairp(ptypes))):
        return reverse(acc)
    else:
        return xal_i64_param_conds(tail(params), tail(ptypes), (
            cons(("aIn61 " + xal_lean_var(head(params))), acc)
            if al_truthy(xal_i64_type_p(head(ptypes)))
            else acc
        ))

# Wraps an emitted AVal function body with `aIn61` parameter checks and `aRet61` return check when typed i64.
def xal_fn_i64_guard(d, bstr):
    conds = xal_i64_param_conds(al_at(d, 1), al_at(d, 3), None)
    body = (("(aRet61 " + bstr + ")") if al_truthy(xal_i64_type_p(al_at(d, 4))) else bstr)
    if (conds is None):
        return body
    else:
        return ("(aGuard (" + xal_join(conds, " && ") + ") " + body + ")")

# Field guards of a constructor: raw (all-i64) structs accept the full 64-bit range, every other typed i64 field the 61-bit range.
# Detects all-i64 ('raw') structs whose fields allow full signed 64-bit integers instead of 61-bit fixnums.
def xal_all_i64_types_p(ftypes: list[Any]) -> bool:
    return xal_list_all_p((lambda ty: xal_i64_type_p(ty)), ftypes)

# Builds `aIn61` or `aIn64` guard predicates for all i64-typed fields of a struct or data constructor.
def xal_field_conds(ftypes: list[Any], names: XalStrList, guard_fn: str, acc: XalStrList) -> XalStrList:
    if ((names is None) or (not pairp(ftypes))):
        return reverse(acc)
    else:
        return xal_field_conds(tail(ftypes), tail(names), guard_fn, (cons((guard_fn + " " + head(names)), acc) if al_truthy(xal_i64_type_p(head(ftypes))) else acc))

# data-constructor application: bind the already-emitted arguments so the guard and the value share one evaluation.
def xal_data_ctor_wrap(tag: str, ftypes: list[Any], es: XalStrList) -> str:
    names = xal_data_ctor_names(xal_proper_list_len(es), 1, None)
    conds = xal_field_conds(ftypes, names, "aIn61", None)
    elems = cons(("AVal.err " + xal_lean_str(tag)), names)
    vecs = ("AVal.vec [" + xal_join(elems, ", ") + "]")
    inner = (vecs if (conds is None) else ("aGuard (" + xal_join(conds, " && ") + ") (" + vecs + ")"))
    return ("(" + xal_data_ctor_lets(names, es) + inner + ")")

# Generates temporary Lean let-binder names (__xg1, __xg2, ...) to evaluate constructor args once.
def xal_data_ctor_names(n: int, i: int, acc: XalStrList) -> XalStrList:
    if (i > n):
        return reverse(acc)
    else:
        return xal_data_ctor_names(n, al_wrap((i + 1)), cons(("__xg" + str(i)), acc))

# Formats chained Lean `let __xgN := expr;` bindings preceding a guarded data constructor vector.
def xal_data_ctor_lets(names: XalStrList, es: XalStrList) -> str:
    if (names is None):
        return ""
    else:
        return ("let " + head(names) + " := " + head(es) + "; " + xal_data_ctor_lets(tail(names), tail(es)))

# Tail-recursively parses bare, typed (x ty), and refined (x ty pred) parameter declarations.
def xal_parse_param_list_loop(ps, names, types, has_t, preqs):
    if (ps is None):
        return cons(True, [reverse(names), reverse(types), has_t, reverse(preqs)])
    elif (not pairp(ps)):
        return cons(None, None)
    else:
        p = head(ps)
        if symbolp(p):
            return xal_parse_param_list_loop(tail(ps), cons(p, names), cons(None, types), has_t, preqs)
        elif (pairp(p) and
            al_num_eq(xal_proper_list_len(p), 2) and
            symbolp(head(p)) and
            (not (head(p) is None))):
            return xal_parse_param_list_loop(tail(ps), cons(head(p), names), cons(head(tail(p)), types), True, preqs)
        elif (pairp(p) and
            al_num_eq(xal_proper_list_len(p), 3) and
            symbolp(head(p)) and
            (not (head(p) is None))):
            return xal_parse_param_list_loop(tail(ps), cons(head(p), names), cons(head(tail(p)), types), True, cons(nth(2, p), preqs))
        else:
            return cons(None, None)

# Parses a function/struct/variant parameter list into names, type annotations, typed-flag, and preconditions.
def xal_parse_param_list(ps):
    return xal_parse_param_list_loop(ps, None, None, None, None)

# Recognizes the `->` return-type delimiter symbol in function headers.
def xal_arrow_sym_p(x):
    return (symbolp(x) and al_equal(str(x), "->"))

# Checks whether a form is a symbol starting with `!`, identifying capability annotations.
def xal_sym_bang_p(x):
    return (
        (lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Validates a normalized capability name against Alien's supported effect capabilities.
def xal_cap_name_valid_p(low):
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

# Tests whether a header token is a single `!cap` symbol or a `(!cap1 !cap2 ...)` capability list.
def xal_cap_form_p(c0):
    return al_or(xal_sym_bang_p(c0), lambda: (xal_sym_bang_p(head(c0)) if pairp(c0) else None))

# Parses and validates one `!cap` annotation, rejecting the deprecated `!pure` annotation.
def xal_parse_one_cap(sym_2):
    if (not symbolp(sym_2)):
        return cons(None, ("Unknown capability annotation: " + str(sym_2)))
    else:
        raw = str(sym_2)
        if ((al_len(raw) < 2) or (not al_num_eq(al_at(raw, 0), 33))):
            return cons(None, ("Unknown capability annotation: " + raw))
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            if al_equal(low, "pure"):
                return cons(None, "Capability error: functions are pure by default; !pure is removed")
            elif al_truthy(xal_cap_name_valid_p(low)):
                return cons(True, low)
            else:
                return cons(None, ("Unknown capability annotation: " + raw))

# Validates every capability in a parenthesized capability list and formats the normalized spec string.
def xal_parse_cap_list_loop(xs, hasother, acc):
    if (xs is None):
        if (hasother is None):
            return cons(None, "Unknown capability annotation: empty capability list")
        else:
            return cons(True, [sym("effect"), None, bytes_concat(reverse(cons(")", acc)))])
    elif (not pairp(xs)):
        return cons(None, "Unknown capability annotation: invalid capability list")
    else:
        return xal_let_ok(pr(xal_parse_one_cap(head(xs)))(), (
            lambda sep:
                (
                    lambda nacc:
                        xal_parse_cap_list_loop(tail(xs), True, nacc)
                )(cons(str(head(xs)), cons(sep, acc)))
        )(("" if (tail(acc) is None) else " ")))

# Returns (vec cap-mode cap-err cap-spec)
def xal_parse_fn_cap_spec(c0):
    if symbolp(c0):
        pr = xal_parse_one_cap(c0)
        if (head(pr) is None):
            return [sym("effect"), tail(pr), str(c0)]
        else:
            return [sym("effect"), None, str(c0)]
    elif (pairp(c0) and al_truthy(xal_proper_list_p(c0))):
        res = xal_parse_cap_list_loop(c0, None, ["("])
        if (head(res) is None):
            return [sym("effect"), tail(res), ""]
        else:
            return tail(res)
    else:
        return [sym("effect"), "Unknown capability annotation: invalid capability spec", ""]

# Validates that every element of a type-argument list is a well-formed Alien type expression.
def xal_type_expr_list_p(xs, tmap, allow_bang):
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xal_type_expr_p_with(head(xs), tmap, allow_bang, True))):
        return xal_type_expr_list_p(tail(xs), tmap, allow_bang)
    else:
        return None

# Recognizes valid built-in, parameterized, function, and user-declared Alien type expressions with `!` and type-arg rules.
def xal_type_expr_p_with(expr, tmap, allow_bang, in_arg):
    if (expr is None):
        return al_bool((in_arg is None))
    elif symbolp(expr):
        if (al_eq(expr, True) or al_eq(expr, sym("_"))):
            return al_bool((in_arg is None))
        elif al_truthy(xal_sym_bang_p(expr)):
            return (xal_known_type_sym_p(expr) if al_truthy(allow_bang) else None)
        else:
            return al_or(
                xal_known_type_sym_p(expr),
                lambda: (
                    al_bool((not (tmap is None))) and
                    (al_bool((expr in tmap)) and al_bool(al_num_eq(tmap.get(expr), 0)))
                )
            )
    elif (pairp(expr) and
        al_truthy(xal_proper_list_p(expr)) and
        symbolp(head(expr)) and
        (not (head(expr) is None)) and
        (not al_truthy(xaln_tag_p(expr, True)))):
        hd = head(expr)
        args = tail(expr)
        has_bang = xal_sym_bang_p(hd)
        s = xal_unbang_type_str(hd)
        n = xal_proper_list_len(args)
        if al_truthy(has_bang):
            return (
                ((xal_type_expr_p_with(head(args), tmap, None, True) if al_num_eq(n, 1) else None) if al_equal(s, "vec") else ((xal_type_expr_list_p(args, tmap, None) if al_num_eq(n, 2) else None) if al_equal(s, "map") else None))
                if al_truthy(allow_bang)
                else None
            )
        elif (al_equal(s, "list") or al_equal(s, "vec") or al_equal(s, "pvec")):
            return (xal_type_expr_p_with(head(args), tmap, None, True) if al_num_eq(n, 1) else None)
        elif (al_equal(s, "map") or al_equal(s, "pair")):
            return (xal_type_expr_list_p(args, tmap, None) if al_num_eq(n, 2) else None)
        elif al_equal(s, "values"):
            return (xal_type_expr_list_p(args, tmap, None) if (n >= 1) else None)
        elif al_equal(s, "struct"):
            return (
                (
                    (
                        (xal_type_expr_p_with(head(args), tmap, None, True) if (not al_eq(head(args), True)) else None)
                        if (not (head(args) is None))
                        else None
                    )
                    if symbolp(head(args))
                    else None
                )
                if al_num_eq(n, 1)
                else None
            )
        elif (al_equal(s, "fn") or al_equal(s, "function")):
            return (
                (
                    (
                        xal_type_expr_p_with(head(tail(args)), tmap, None, True)
                        if al_truthy(xal_type_expr_list_p(head(args), tmap, None))
                        else None
                    )
                    if al_truthy(xal_proper_list_p(head(args)))
                    else None
                )
                if al_num_eq(n, 2)
                else None
            )
        else:
            nt = (0 if (tmap is None) else al_map_get_or(tmap, hd, 0))
            return ((xal_type_expr_list_p(args, tmap, None) if al_num_eq(n, nt) else None) if (nt > 0) else None)
    else:
        return None

# Recognizes valid top-level Alien type expressions (allowing top-level `!` uniqueness annotations).
def xal_type_expr_p(expr, tmap):
    return xal_type_expr_p_with(expr, tmap, True, None)

# Alias delegating type-expression recognition during signature parsing.
def xal_type_expr_head_p(expr, tmap):
    return xal_type_expr_p(expr, tmap)

# Tail-recursive worklist mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` occur
# anywhere in a return-refinement candidate, call heads included (V-03: the compiler splits on any mention)?
def xal_ret_mentions_result_loop(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if symbolp(expr):
            if al_equal(string_downcase(str(expr)), "result"):
                return True
            else:
                return xal_ret_mentions_result_loop(rem)
        elif pairp(expr):
            hd = head(expr)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xal_ret_mentions_result_loop(rem)
            else:
                return xal_ret_mentions_result_loop(cons(hd, cons(tail(expr), rem)))
        else:
            return xal_ret_mentions_result_loop(rem)

# Detects whether a candidate return refinement mentions `result` (skipping quoted datums).
def xal_ret_mentions_result_p(expr):
    return xal_ret_mentions_result_loop([expr])

# Checks whether a 2-element return spec's second item starts with a known refinement predicate head.
def xal_ret_pred_head_p(p0):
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
                                                                            al_equal(s, "f64<=") or
                                                                            (
                                                                                al_equal(s, "f64>=") or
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
                        )
                    )
            )(string_downcase(str(head(p0))))
            if symbolp(head(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Checks whether a list of type-parameter symbols contains a given lowercased name (e.g. `"result"`).
def xal_tparams_has_name_p(tps, name):
    if (tps is None):
        return None
    elif al_equal(string_downcase(str(head(tps))), name):
        return True
    else:
        return xal_tparams_has_name_p(tail(tps), name)

# Splits a return type `(ty pred)` into base type and postcondition exactly like the compiler's return splitter
# (xa-split-ret-refinement-tp), so a refinement the compiler checks at runtime is never read as a type (V-03).
def xal_split_ret_refinement_in(rawret, tmap, res_is_tp):
    if (pairp(rawret) and al_num_eq(xal_proper_list_len(rawret), 2)):
        t0 = head(rawret)
        p0 = nth(1, rawret)
        mres = (xal_ret_mentions_result_p(p0) if (not al_truthy(res_is_tp)) else None)
        if (not pairp(p0)):
            return cons(rawret, None)
        elif (not symbolp(t0)):
            return cons(t0, p0)
        else:
            ts = string_downcase(str(t0))
            nt = (0 if ((tmap is None) or (not (t0 in tmap))) else tmap.get(t0))
            if (al_equal(ts, "values") or al_equal(ts, "fn") or al_equal(ts, "struct")):
                return cons(rawret, None)
            elif (nt > 0):
                if (al_num_eq(nt, 1) and
                    (not al_truthy(mres)) and
                    al_truthy(xal_type_expr_p_with(p0, tmap, None, True))):
                    return cons(rawret, None)
                elif al_truthy(mres):
                    return cons(t0, p0)
                else:
                    return cons(rawret, None)
            elif (al_equal(ts, "list") or al_equal(ts, "vec") or al_equal(ts, "pvec") or al_equal(ts, "!vec")):
                if (al_truthy(mres) or al_truthy(xal_ret_pred_head_p(p0))):
                    return cons(t0, p0)
                else:
                    return cons(rawret, None)
            else:
                return cons(t0, p0)
    else:
        return cons(rawret, None)

# Splits a return type `(ty pred)` when `result` is not shadowed by a generic type parameter.
def xal_split_ret_refinement_with(rawret, tmap):
    return xal_split_ret_refinement_in(rawret, tmap, None)

# Strips leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` clauses from a function body.
def xal_split_contracts_loop(forms, reqs_rev, ens_rev, decs_rev):
    if (pairp(forms) and pairp(tail(forms)) and pairp(head(forms)) and symbolp(head(head(forms)))):
        hd = string_downcase(str(head(head(forms))))
        if al_equal(hd, "requires"):
            return xal_split_contracts_loop(tail(forms), xal_rev_append(tail(head(forms)), reqs_rev), ens_rev, decs_rev)
        elif al_equal(hd, "ensures"):
            return xal_split_contracts_loop(tail(forms), reqs_rev, xal_rev_append(tail(head(forms)), ens_rev), decs_rev)
        elif al_equal(hd, "decreases"):
            return xal_split_contracts_loop(tail(forms), reqs_rev, ens_rev, xal_rev_append(tail(head(forms)), decs_rev))
        else:
            return [reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]
    else:
        return [reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]

# Recognizes reserved type/declaration names forbidden as generic type parameters or type alias names.
def xal_reserved_type_name_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        s = xal_unbang_type_str(sym_2)
        return al_or(
            xal_known_type_sym_p(sym_2),
            lambda: (
                al_equal(s, "values") or
                (
                    al_equal(s, "struct") or
                    (
                        al_equal(s, "data") or
                        (al_equal(s, "type") or (al_equal(s, "module") or al_equal(s, "import")))
                    )
                )
            )
        )

# Validates a generic type parameter symbol, rejecting constants, wildcards, capabilities, slashes, and builtin types.
def xal_tparam_sym_valid_p(tp):
    return (
        (
            (
                (
                    (
                        lambda s:
                            (
                                al_bool((al_len(s) > 0)) and
                                (
                                    al_bool((not al_num_eq(al_at(s, 0), 33))) and
                                    (
                                        al_bool((xal_last_slash_loop(s, 0, -1) < 0)) and
                                        al_bool((not al_truthy(xal_reserved_type_name_p(tp))))
                                    )
                                )
                            )
                    )(string_downcase(str(tp)))
                    if (not al_eq(tp, sym("_")))
                    else None
                )
                if (not al_eq(tp, True))
                else None
            )
            if (not (tp is None))
            else None
        )
        if symbolp(tp)
        else None
    )

# Validates a list of generic type parameters, returning `(t . tps)` or `(nil . "Type error: ...")`.
def xal_parse_tparams_checked(tps, nstr, seen, acc):
    if (tps is None):
        return cons(True, reverse(acc))
    elif (not pairp(tps)):
        return cons(None, ("Type error: malformed type parameter list in " + nstr))
    else:
        tp = head(tps)
        if (not al_truthy(xal_tparam_sym_valid_p(tp))):
            return cons(None, ("Type error: invalid type parameter " + str(tp) + " in " + nstr))
        else:
            low = string_downcase(str(tp))
            if (low in seen):
                return cons(None, ("Type error: duplicate type parameter " + low + " in " + nstr))
            else:
                return xal_parse_tparams_checked(tail(tps), nstr, map_put(seen, low, True), cons(tp, acc))

# Parses a plain `name` or generic `(name tp1 tp2 ...)` function header into `(t . (name . tparams))` or `(nil . "Type error: ...")`.
def xal_parse_defun_header_checked(hdr):
    if (symbolp(hdr) and (not (hdr is None)) and (not al_eq(hdr, True))):
        return cons(True, cons(hdr, None))
    elif pairp(hdr):
        if (not al_truthy(xal_proper_list_p(hdr))):
            return cons(None, ("Type error: malformed function header " + format_sexp(hdr)))
        else:
            fn = head(hdr)
            if ((not symbolp(fn)) or (fn is None) or al_eq(fn, True)):
                return cons(None, ("Type error: invalid function name in header " + format_sexp(hdr)))
            elif (tail(hdr) is None):
                return cons(None, ("Type error: generic function " + str(fn) + " expects at least 1 type parameter"))
            else:
                return xal_let_ok((tps(xal_parse_tparams_checked(tail(hdr), str(fn), {}, None)))(), cons(True, cons(fn, tps)))
    else:
        return cons(None, ("Type error: invalid function name " + format_sexp(hdr)))

# Parses a plain `Alias` or generic `(Alias tp1 tp2 ...)` type alias header, rejecting reserved/builtin names and bad tparams.
def xal_parse_type_alias_header_checked(hdr):
    if (symbolp(hdr) and (not (hdr is None)) and (not al_eq(hdr, True)) and (not al_eq(hdr, sym("_")))):
        s = string_downcase(str(hdr))
        if (al_num_eq(al_len(s), 0) or
            al_num_eq(al_at(s, 0), 33) or
            al_truthy(xal_reserved_type_name_p(hdr))):
            return cons(None, ("Type error: invalid type alias name " + str(hdr)))
        else:
            return cons(True, cons(hdr, None))
    elif pairp(hdr):
        if (not al_truthy(xal_proper_list_p(hdr))):
            return cons(None, ("Type error: malformed type alias header " + format_sexp(hdr)))
        else:
            nm = head(hdr)
            if ((not symbolp(nm)) or
                (nm is None) or
                al_eq(nm, True) or
                al_eq(nm, sym("_")) or
                al_truthy((
                    lambda s:
                        (
                            True
                            if al_num_eq(al_len(s), 0)
                            else (True if al_num_eq(al_at(s, 0), 33) else xal_reserved_type_name_p(nm))
                        )
                )(string_downcase(str(nm))))):
                return cons(None, ("Type error: invalid type alias name " + format_sexp(nm)))
            elif (tail(hdr) is None):
                return cons(None, ("Type error: generic type alias " + str(nm) + " expects at least 1 type parameter"))
            else:
                return xal_let_ok((tps(xal_parse_tparams_checked(tail(hdr), str(nm), {}, None)))(), cons(True, cons(nm, tps)))
    else:
        return cons(None, ("Type error: invalid type alias header " + format_sexp(hdr)))

# Returns nil or (vec nm params body ptypes ret-ty has-t reqs ens decs cap-mode cap-err cap-spec tparams)
def xal_parse_defun_form_with(f, tmap):
    if (pairp(f) and
        (al_truthy(xaln_tag_p(f, sym("defun"))) or
            al_truthy(xaln_tag_p(f, sym("defun-local"))) or
            al_truthy(xaln_tag_p(f, sym("def"))) or
            al_truthy(xaln_tag_p(f, sym("def-")))) and
        (xal_proper_list_len(f) >= 4)):
        return xal_let_ok_nil(hdr(xal_parse_defun_header_checked(head(tail(f))))(info(xal_parse_param_list(nth(2, f)))), (
            lambda fnm:
                (
                    lambda tparams:
                        (
                            lambda tmap2:
                                (
                                    lambda params:
                                        (
                                            lambda ptypes:
                                                (
                                                    lambda has_pt:
                                                        (
                                                            lambda preqs:
                                                                (
                                                                    lambda after:
                                                                        (
                                                                            (
                                                                                (
                                                                                    lambda rr:
                                                                                        (
                                                                                            lambda ret_ty:
                                                                                                (
                                                                                                    lambda ret_pred:
                                                                                                        (
                                                                                                            lambda rest1:
                                                                                                                (
                                                                                                                    lambda hascap:
                                                                                                                        (
                                                                                                                            None
                                                                                                                            if (al_truthy(hascap) and (tail(rest1) is None))
                                                                                                                            else (
                                                                                                                                lambda cvec:
                                                                                                                                    (
                                                                                                                                        lambda bforms:
                                                                                                                                            (
                                                                                                                                                lambda cinfo:
                                                                                                                                                    (
                                                                                                                                                        lambda reqs:
                                                                                                                                                            (
                                                                                                                                                                lambda ens:
                                                                                                                                                                    [
                                                                                                                                                                        fnm,
                                                                                                                                                                        params,
                                                                                                                                                                        al_at(cinfo, 3),
                                                                                                                                                                        ptypes,
                                                                                                                                                                        ret_ty,
                                                                                                                                                                        True,
                                                                                                                                                                        reqs,
                                                                                                                                                                        ens,
                                                                                                                                                                        al_at(cinfo, 2),
                                                                                                                                                                        al_at(cvec, 0),
                                                                                                                                                                        al_at(cvec, 1),
                                                                                                                                                                        al_at(cvec, 2),
                                                                                                                                                                        tparams
                                                                                                                                                                    ]
                                                                                                                                                            )((al_at(cinfo, 1) if (ret_pred is None) else cons(ret_pred, al_at(cinfo, 1))))
                                                                                                                                                    )(xal_append_fast(preqs, al_at(cinfo, 0)))
                                                                                                                                            )(xal_split_contracts_loop(bforms, None, None, None))
                                                                                                                                    )((tail(rest1) if al_truthy(hascap) else rest1))
                                                                                                                            )((xal_parse_fn_cap_spec(head(rest1)) if al_truthy(hascap) else [sym("pure"), None, ""]))
                                                                                                                        )
                                                                                                                )((xal_cap_form_p(head(rest1)) if pairp(rest1) else None))
                                                                                                        )(tail(tail(after)))
                                                                                                )(tail(rr))
                                                                                        )(head(rr))
                                                                                )(xal_split_ret_refinement_in(head(tail(after)), tmap2, xal_tparams_has_name_p(tparams, "result")))
                                                                                if (xal_proper_list_len(after) >= 3)
                                                                                else None
                                                                            )
                                                                            if (pairp(after) and al_truthy(xal_arrow_sym_p(head(after))))
                                                                            else (
                                                                                lambda hascap:
                                                                                    (
                                                                                        None
                                                                                        if (al_truthy(hascap) and (tail(after) is None))
                                                                                        else (
                                                                                            lambda cvec:
                                                                                                (
                                                                                                    lambda bforms:
                                                                                                        (
                                                                                                            lambda cinfo:
                                                                                                                (
                                                                                                                    lambda reqs:
                                                                                                                        [
                                                                                                                            fnm,
                                                                                                                            params,
                                                                                                                            al_at(cinfo, 3),
                                                                                                                            ptypes,
                                                                                                                            None,
                                                                                                                            has_pt,
                                                                                                                            reqs,
                                                                                                                            al_at(cinfo, 1),
                                                                                                                            al_at(cinfo, 2),
                                                                                                                            al_at(cvec, 0),
                                                                                                                            al_at(cvec, 1),
                                                                                                                            al_at(cvec, 2),
                                                                                                                            tparams
                                                                                                                        ]
                                                                                                                )(xal_append_fast(preqs, al_at(cinfo, 0)))
                                                                                                        )(xal_split_contracts_loop(bforms, None, None, None))
                                                                                                )((tail(after) if al_truthy(hascap) else after))
                                                                                        )((xal_parse_fn_cap_spec(head(after)) if al_truthy(hascap) else [sym("pure"), None, ""]))
                                                                                    )
                                                                            )((xal_cap_form_p(head(after)) if pairp(after) else None))
                                                                        )
                                                                )(tail(tail(tail(f))))
                                                        )(al_at(info, 3))
                                                )(al_at(info, 2))
                                        )(al_at(info, 1))
                                )(al_at(info, 0))
                        )((
                                tmap
                                if (tparams is None)
                                else xal_tmap_with_tparams(({} if (tmap is None) else tmap), tparams)
                            ))
                )(tail(hdr))
        )(head(hdr)))
    else:
        return None

# Parses a def/defun form without a user-defined type map (builtin types only).
def xal_parse_defun_form(f):
    return xal_parse_defun_form_with(f, None)

# Ensures all generic type parameters on a struct/data declaration are valid and pairwise distinct.
def xal_check_tparams_loop(tps, seen):
    if (tps is None):
        return True
    else:
        tp = head(tps)
        if al_truthy(xal_tparam_sym_valid_p(tp)):
            low = string_downcase(str(tp))
            if (not (low in seen)):
                return xal_check_tparams_loop(tail(tps), map_put(seen, low, True))
            else:
                return None
        else:
            return None

# Parses a struct or data header (`Name` or `(Name T1 T2 ...)`) into (type-name . type-params).
def xal_parse_type_header(hdr):
    if (symbolp(hdr) and (not (hdr is None)) and (not al_eq(hdr, True))):
        return cons(hdr, None)
    elif (pairp(hdr) and
        al_truthy(xal_proper_list_p(hdr)) and
        (xal_proper_list_len(hdr) >= 2) and
        symbolp(head(hdr)) and
        (not (head(hdr) is None)) and
        (not al_truthy(xaln_tag_p(hdr, True))) and
        al_truthy(xal_check_tparams_loop(tail(hdr), {}))):
        return cons(head(hdr), tail(hdr))
    else:
        return None

# Pre-scans top-level struct/data forms to map each user type name to its generic arity.
def xal_collect_type_names_loop(forms: list[Any], tmap: XalSymIntUMap) -> XalSymIntUMap:
    if (forms is None):
        return tmap
    else:
        f = head(forms)
        if (pairp(f) and
            (al_truthy(xaln_tag_p(f, sym("defstruct"))) or
                al_truthy(xaln_tag_p(f, sym("struct"))) or
                al_truthy(xaln_tag_p(f, sym("data")))) and
            (xal_proper_list_len(f) >= 2)):
            hdr = xal_parse_type_header(head(tail(f)))
            if (not (hdr is None)):
                return xal_collect_type_names_loop(tail(forms), map_put(tmap, head(hdr), xal_proper_list_len(tail(hdr))))
            else:
                return xal_collect_type_names_loop(tail(forms), tmap)
        else:
            return xal_collect_type_names_loop(tail(forms), tmap)

# Normalizes both parenthesized `((x i64) (y i64))` and flat `(x i64) (y i64)` defstruct field lists.
def xal_defstruct_raw_fields_with(r2, tmap, tparams):
    if (r2 is None):
        return None
    elif ((tail(r2) is None) and ((head(r2) is None) or pairp(head(r2)))):
        f0 = head(r2)
        if (f0 is None):
            return None
        elif (symbolp(head(f0)) and
            pairp(tail(f0)) and
            (tail(tail(f0)) is None) and
            (al_truthy(xal_known_type_sym_p(head(tail(f0)))) or
                pairp(head(tail(f0))) or
                (symbolp(head(tail(f0))) and (xal_last_slash_loop(str(head(tail(f0))), 0, -1) >= 0)) or
                ((not (tparams is None)) and (not (member(head(tail(f0)), tparams) is None))) or
                ((not (tmap is None)) and (head(tail(f0)) in tmap)))):
            return [f0]
        else:
            return f0
    else:
        return r2

# Returns nil or (vec sname fields ftypes has-t tparams)
def xal_parse_defstruct_form_with(f, tmap):
    if (pairp(f) and
        (al_truthy(xaln_tag_p(f, sym("defstruct"))) or al_truthy(xaln_tag_p(f, sym("struct")))) and
        (xal_proper_list_len(f) >= 2)):
        hdr = xal_parse_type_header(head(tail(f)))
        if (hdr is None):
            return None
        else:
            sn = head(hdr)
            tparams = tail(hdr)
            r2 = tail(tail(f))
            raw = xal_defstruct_raw_fields_with(r2, tmap, tparams)
            pres = xal_parse_param_list(raw)
            if ((head(pres) is None) or (not (al_at(tail(pres), 3) is None))):
                return None
            else:
                info = tail(pres)
                has_t = al_or(al_at(info, 2), lambda: al_bool((not (tparams is None))))
                return [sn, al_at(info, 0), al_at(info, 1), has_t, tparams]
    else:
        return None

# Parses a defstruct/struct declaration without an external user-type map.
def xal_parse_defstruct_form(f):
    return xal_parse_defstruct_form_with(f, None)

# Returns nil or (vec vname fields ftypes)
def xal_parse_data_variant(v):
    if (symbolp(v) and (not al_eq(v, True))):
        return [v, None, None]
    elif (pairp(v) and al_truthy(xal_proper_list_p(v)) and symbolp(head(v))):
        pres = xal_parse_param_list(tail(v))
        if ((head(pres) is None) or (not (al_at(tail(pres), 3) is None))):
            return None
        else:
            info = tail(pres)
            return [head(v), al_at(info, 0), al_at(info, 1)]
    else:
        return None

# Parses all variant clauses of a `data` ADT declaration into variant descriptor vectors.
def xal_parse_data_variants_loop(vs, acc):
    if (vs is None):
        return cons(True, reverse(acc))
    else:
        vr = xal_parse_data_variant(head(vs))
        if (vr is None):
            return cons(None, None)
        else:
            return xal_parse_data_variants_loop(tail(vs), cons(vr, acc))

# Returns nil or (vec tname variants tparams) where each variant is (vec vname fields ftypes)
def xal_parse_data_form(f):
    if (pairp(f) and al_truthy(xaln_tag_p(f, sym("data"))) and (xal_proper_list_len(f) >= 2)):
        hdr = xal_parse_type_header(head(tail(f)))
        if (hdr is None):
            return None
        else:
            return xal_let_ok_nil((vres(xal_parse_data_variants_loop(tail(tail(f)), None)))(), [head(hdr), vres, tail(hdr)])
    else:
        return None

# Finds the index of the final `/` byte in a module-qualified identifier string.
def xal_last_slash_loop(s: str, i: int, last: int) -> int:
    if (i >= al_len(s)):
        return last
    else:
        return xal_last_slash_loop(s, al_wrap((i + 1)), (i if al_num_eq(al_at(s, i), 47) else last))

# Splits 'mod/name -> (cons "mod/" "name"), 'name -> (cons "" "name")
def xal_mod_split_prefix(sym_2: Any) -> XalStrPair:
    s = str(sym_2)
    sl = xal_last_slash_loop(s, 0, -1)
    if (sl < 0):
        return cons("", s)
    else:
        return cons(al_sub(s, 0, al_wrap((sl + 1))), al_sub(s, al_wrap((sl + 1)), al_len(s)))

# Interns a freshly sliced copy of a string as a permanent symbol safe across arena lifetimes.
def xal_sym_perm(s: str) -> str:
    return string_to_symbol(al_sub(s, 0, al_len(s)))

# Synthesizes the module-preserving constructor symbol `mod/make-Name` for a struct.
def xal_struct_op_sym_make(sn):
    sp = xal_mod_split_prefix(sn)
    return xal_sym_perm((head(sp) + "make-" + tail(sp)))

# Synthesizes the module-preserving predicate symbol `mod/Name-p` for a struct.
def xal_struct_op_sym_pred(sn):
    sp = xal_mod_split_prefix(sn)
    return xal_sym_perm((head(sp) + tail(sp) + "-p"))

# Synthesizes the module-preserving field accessor symbol `mod/Name-field` for a struct.
def xal_struct_op_sym_get(sn, fn):
    sp = xal_mod_split_prefix(sn)
    return xal_sym_perm((head(sp) + tail(sp) + "-" + str(fn)))

# Synthesizes the module-preserving functional updater symbol `mod/Name-with-field` for a struct.
def xal_struct_op_sym_set(sn, fn):
    sp = xal_mod_split_prefix(sn)
    return xal_sym_perm((head(sp) + tail(sp) + "-with-" + str(fn)))

# Registers all generated field getter and `-with-` setter symbols of a struct as allowed pure ops.
def xal_allow_struct_fields(sn, fields, allowed):
    if (fields is None):
        return allowed
    else:
        fn = head(fields)
        m1 = map_put(allowed, xal_struct_op_sym_get(sn, fn), True)
        m2 = map_put(m1, xal_struct_op_sym_set(sn, fn), True)
        return xal_allow_struct_fields(sn, tail(fields), m2)

# Registers all constructor symbols of a `data` declaration as allowed pure ops.
def xal_allow_data_variants(vs, allowed):
    if (vs is None):
        return allowed
    else:
        return xal_allow_data_variants(tail(vs), map_put(allowed, al_at(head(vs), 0), True))

# Partitions top-level declarations into pure callable symbols (functions/structs/variants) and effectful fns.
def xal_collect_allowed_ops_loop(forms, tmap, allowed, effects, parsed):
    if (forms is None):
        return [allowed, effects, reverse(parsed)]
    else:
        f = head(forms)
        drec = xal_parse_defun_form_with(f, tmap)
        srec = (xal_parse_defstruct_form_with(f, tmap) if (drec is None) else None)
        darec = (xal_parse_data_form(f) if ((drec is None) and (srec is None)) else None)
        if (not (drec is None)):
            pitem = [sym("defun"), f, drec]
            if al_eq(al_at(drec, 9), sym("effect")):
                return xal_collect_allowed_ops_loop(tail(forms), tmap, allowed, map_put(effects, al_at(drec, 0), al_at(drec, 11)), cons(pitem, parsed))
            else:
                return xal_collect_allowed_ops_loop(tail(forms), tmap, map_put(allowed, al_at(drec, 0), True), effects, cons(pitem, parsed))
        elif (not (srec is None)):
            sn = al_at(srec, 0)
            m1 = map_put(allowed, xal_struct_op_sym_make(sn), True)
            m2 = map_put(m1, xal_struct_op_sym_pred(sn), True)
            m3 = xal_allow_struct_fields(sn, al_at(srec, 1), m2)
            return xal_collect_allowed_ops_loop(tail(forms), tmap, m3, effects, cons([sym("struct"), f, srec], parsed))
        elif (not (darec is None)):
            return xal_collect_allowed_ops_loop(tail(forms), tmap, xal_allow_data_variants(al_at(darec, 1), allowed), effects, cons([sym("data"), f, darec], parsed))
        else:
            return xal_collect_allowed_ops_loop(tail(forms), tmap, allowed, effects, cons([sym("other"), f, None], parsed))

# Populate the ADT variant-constructor map from already-parsed `'data` entries so purity checks recognize constructors without re-parsing.
def xal_collect_vmap_from_parsed(parsed: list[Any], acc: XalSymAnyUMap) -> XalSymAnyUMap:
    if (parsed is None):
        return acc
    else:
        it = head(parsed)
        if al_eq(al_at(it, 0), sym("data")):
            darec = al_at(it, 2)
            return xal_collect_vmap_from_parsed(tail(parsed), xal_reg_variants_loop(al_at(darec, 0), al_at(darec, 1), al_at(darec, 2), acc))
        else:
            return xal_collect_vmap_from_parsed(tail(parsed), acc)

# Extends a type-arity map with generic type parameter symbols bound at arity 0.
def xal_tmap_with_tparams(tmap, tps):
    if (tps is None):
        return tmap
    else:
        return xal_tmap_with_tparams(map_put(tmap, head(tps), 0), tail(tps))

# Validates a list of optional type expressions with explicit control over top-level `!` uniqueness annotations.
def xal_check_opt_types_valid_with_p(tys, tmap, allow_bang):
    if (tys is None):
        return True
    elif ((head(tys) is None) or al_truthy(xal_type_expr_p_with(head(tys), tmap, allow_bang, None))):
        return xal_check_opt_types_valid_with_p(tail(tys), tmap, allow_bang)
    else:
        return None

# Validates a list of optional type expressions (nil entries are untyped and accepted; top-level `!` allowed).
def xal_check_opt_types_valid_p(tys, tmap):
    return xal_check_opt_types_valid_with_p(tys, tmap, True)

# Validates all field type annotations across every variant of a parsed data declaration (rejecting `!` fields).
def xal_check_variants_types_valid_p(vs, tmap):
    if (vs is None):
        return True
    elif al_truthy(xal_check_opt_types_valid_with_p(al_at(head(vs), 2), tmap, None)):
        return xal_check_variants_types_valid_p(tail(vs), tmap)
    else:
        return None

# Collects all type parameters declared by generic structs and data types into tmap for defun signature validation.
def xal_collect_all_tparams_tmap(parsed, tmap):
    if (parsed is None):
        return tmap
    else:
        it = head(parsed)
        tag = al_at(it, 0)
        if al_eq(tag, sym("struct")):
            return xal_collect_all_tparams_tmap(tail(parsed), xal_tmap_with_tparams(tmap, al_at(al_at(it, 2), 4)))
        elif al_eq(tag, sym("data")):
            return xal_collect_all_tparams_tmap(tail(parsed), xal_tmap_with_tparams(tmap, al_at(al_at(it, 2), 2)))
        else:
            return xal_collect_all_tparams_tmap(tail(parsed), tmap)

# Builds an identity substitution map `{tp -> tp}` so active generic type parameters shadow global aliases.
def xal_ta_id_subst(tps, acc):
    if (tps is None):
        return acc
    else:
        return xal_ta_id_subst(tail(tps), map_put(acc, head(tps), head(tps)))

# Zips alias type parameters with expanded argument types into a substitution map for alias body instantiation.
def xal_ta_bind_subst(tps, args, acc):
    if ((tps is None) or (args is None)):
        return acc
    else:
        return xal_ta_bind_subst(tail(tps), tail(args), map_put(acc, head(tps), head(args)))

# Charges the node count of a substituted type tree against the expansion budget, returning -1 on exhaustion.
def xal_ta_charge_size(stk, budget):
    if (budget < 0):
        return -1
    elif (stk is None):
        return budget
    else:
        x = head(stk)
        rem = tail(stk)
        if pairp(x):
            return xal_ta_charge_size(cons(head(x), cons(tail(x), rem)), al_wrap((budget - 1)))
        else:
            return xal_ta_charge_size(rem, al_wrap((budget - 1)))

# Expands type aliases across a list of type expressions while threading the remaining expansion budget.
def xal_ta_expand_type_list_budget(xs, amap, subst, active, depth, budget, acc):
    if (xs is None):
        return cons(True, cons(reverse(acc), budget))
    else:
        return xal_let_ok((er(xal_ta_expand_type_budget(head(xs), amap, subst, active, depth, budget)))(), xal_ta_expand_type_list_budget(tail(xs), amap, subst, active, depth, tail(er), cons(head(er), acc)))

# Expands type aliases in one type expression with a shared step/node budget, rejecting cycles, arity errors, and DoS blowups.
def xal_ta_expand_type_budget(ty, amap, subst, active, depth, budget):
    if (budget <= 0):
        return cons(None, "Type error: type alias expansion limit exceeded")
    elif (depth <= 0):
        return cons(None, "Type error: type alias expansion depth exceeded")
    elif (ty is None):
        return cons(True, cons(None, al_wrap((budget - 1))))
    elif symbolp(ty):
        b1 = al_wrap((budget - 1))
        if ((not (subst is None)) and (ty in subst)):
            val = subst.get(ty)
            b2 = xal_ta_charge_size([val], b1)
            if (b2 < 0):
                return cons(None, "Type error: type alias expansion limit exceeded")
            else:
                return cons(True, cons(val, b2))
        elif ((not (amap is None)) and (ty in amap)):
            arec = amap.get(ty)
            atps = al_at(arec, 1)
            atarget = al_at(arec, 2)
            if (not (atps is None)):
                return cons(
                    None,
                    ("Type error: type alias " + str(ty) + " expects " + str(xal_proper_list_len(atps)) + " type arguments, got 0")
                )
            elif (ty in active):
                return cons(None, ("Type error: cyclic type alias involving " + str(ty)))
            else:
                return xal_ta_expand_type_budget(atarget, amap, {}, map_put(active, ty, True), al_wrap((depth - 1)), b1)
        else:
            return cons(True, cons(ty, b1))
    elif (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        (not al_truthy(xaln_tag_p(ty, True)))):
        hd = head(ty)
        args = tail(ty)
        n = xal_proper_list_len(args)
        s = xal_unbang_type_str(hd)
        b1 = al_wrap((budget - 1))
        if (al_equal(s, "fn") or al_equal(s, "function")):
            if (al_num_eq(n, 2) and al_truthy(xal_proper_list_p(head(args)))):
                return xal_let_ok((ep(xal_ta_expand_type_list_budget(head(args), amap, subst, active, depth, b1, None)))(er(xal_ta_expand_type_budget(head(tail(args)), amap, subst, active, depth, tail(ep)))), cons(True, cons([hd, head(ep), head(er)], tail(er))))
            else:
                return cons(None, ("Type error: malformed function type " + format_sexp(ty)))
        elif ((not (subst is None)) and (hd in subst)):
            return cons(None, ("Type error: type parameter " + str(hd) + " cannot take type arguments"))
        elif ((not (amap is None)) and (hd in amap)):
            arec = amap.get(hd)
            atps = al_at(arec, 1)
            atarget = al_at(arec, 2)
            expected = xal_proper_list_len(atps)
            if al_num_eq(expected, 0):
                return cons(None, ("Type error: type alias " + str(hd) + " takes no type arguments"))
            elif (not al_num_eq(n, expected)):
                return cons(
                    None,
                    ("Type error: type alias " + str(hd) + " expects " + str(expected) + " type arguments, got " + str(n))
                )
            elif (hd in active):
                return cons(None, ("Type error: cyclic type alias involving " + str(hd)))
            else:
                return xal_let_ok((eargs(xal_ta_expand_type_list_budget(args, amap, subst, active, al_wrap((depth - 1)), b1, None)))(), (
                    lambda subst2:
                        xal_ta_expand_type_budget(atarget, amap, subst2, map_put(active, hd, True), al_wrap((depth - 1)), tail(eargs))
                )(xal_ta_bind_subst(atps, head(eargs), {})))
        else:
            return xal_let_ok((eargs(xal_ta_expand_type_list_budget(args, amap, subst, active, depth, b1, None)))(), cons(True, cons(cons(hd, head(eargs)), tail(eargs))))
    else:
        return cons(True, cons(ty, al_wrap((budget - 1))))

# Expands type aliases in one type expression under a fresh 4096-node expansion budget.
def xal_ta_expand_type(ty, amap, subst, active, depth):
    return xal_let_ok((r(xal_ta_expand_type_budget(ty, amap, subst, active, depth, 4096)))(), cons(True, head(r)))

# Expands type aliases across parameter annotations and refinement predicates of a function or lambda header.
def xal_ta_expand_params(ps, amap, subst, depth, acc):
    if (ps is None):
        return cons(True, reverse(acc))
    elif (not pairp(ps)):
        return cons(True, xal_append_fast(reverse(acc), ps))
    else:
        p = head(ps)
        if (pairp(p) and
            al_truthy(xal_proper_list_p(p)) and
            al_num_eq(xal_proper_list_len(p), 2) and
            symbolp(head(p))):
            return xal_let_ok((et(xal_ta_expand_type(head(tail(p)), amap, subst, {}, depth)))(), xal_ta_expand_params(tail(ps), amap, subst, depth, cons([head(p), et], acc)))
        elif (pairp(p) and
            al_truthy(xal_proper_list_p(p)) and
            al_num_eq(xal_proper_list_len(p), 3) and
            symbolp(head(p))):
            return xal_let_ok((et(xal_ta_expand_type(head(tail(p)), amap, subst, {}, depth)))(ep(xal_ta_expand_expr(nth(2, p), amap, subst, depth))), xal_ta_expand_params(tail(ps), amap, subst, depth, cons([head(p), et, ep], acc)))
        else:
            return xal_ta_expand_params(tail(ps), amap, subst, depth, cons(p, acc))

# Expands type aliases inside typed `let`/`let*`/`par-let` bindings and their initializer expressions.
def xal_ta_expand_let_binds(bnds, amap, subst, depth, acc):
    if (bnds is None):
        return cons(True, reverse(acc))
    else:
        b = head(bnds)
        if (pairp(b) and al_truthy(xal_proper_list_p(b)) and al_num_eq(xal_proper_list_len(b), 2)):
            lhs = head(b)
            rhs = head(tail(b))
            return xal_let_ok((elhs(
                (
                    xal_let_ok((et(xal_ta_expand_type(head(tail(lhs)), amap, subst, {}, depth)))(), cons(True, [head(lhs), et]))
                    if (pairp(lhs) and
                        al_truthy(xal_proper_list_p(lhs)) and
                        al_num_eq(xal_proper_list_len(lhs), 2) and
                        symbolp(head(lhs)))
                    else cons(True, lhs)
                )
            ))(erhs(xal_ta_expand_expr(rhs, amap, subst, depth))), xal_ta_expand_let_binds(tail(bnds), amap, subst, depth, cons([elhs, erhs], acc)))
        else:
            return xal_ta_expand_let_binds(tail(bnds), amap, subst, depth, cons(b, acc))

# Expands type annotations nested inside `cond` clause tests and bodies.
def xal_ta_expand_cond_cls(cls, amap, subst, depth, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xal_proper_list_p(cl))):
            return xal_let_ok((ecl(xal_ta_expand_expr_list(cl, amap, subst, depth, None)))(), xal_ta_expand_cond_cls(tail(cls), amap, subst, depth, cons(ecl, acc)))
        else:
            return xal_ta_expand_cond_cls(tail(cls), amap, subst, depth, cons(cl, acc))

# Expands type annotations nested inside `case` clause bodies while leaving datum keys intact.
def xal_ta_expand_case_cls(cls, amap, subst, depth, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xal_proper_list_p(cl)) and pairp(tail(cl))):
            return xal_let_ok((eb(xal_ta_expand_expr_list(tail(cl), amap, subst, depth, None)))(), xal_ta_expand_case_cls(tail(cls), amap, subst, depth, cons(cons(head(cl), eb), acc)))
        else:
            return xal_ta_expand_case_cls(tail(cls), amap, subst, depth, cons(cl, acc))

# Expands type annotations nested inside `match` `:when` guards and arm bodies while preserving patterns.
def xal_ta_expand_match_cls(cls, amap, subst, depth, acc):
    if (cls is None):
        return cons(True, reverse(acc))
    else:
        cl = head(cls)
        sr = xal_split_match_clause(cl)
        if (al_at(sr, 0) is None):
            return xal_ta_expand_match_cls(tail(cls), amap, subst, depth, cons(cl, acc))
        else:
            pat = al_at(sr, 1)
            hasg = al_at(sr, 2)
            guard = al_at(sr, 3)
            body = al_at(sr, 4)
            return xal_let_ok((eg((xal_ta_expand_expr(guard, amap, subst, depth) if al_truthy(hasg) else cons(True, None))))(eb(xal_ta_expand_expr_list(body, amap, subst, depth, None))), (
                lambda ncl:
                    xal_ta_expand_match_cls(tail(cls), amap, subst, depth, cons(ncl, acc))
            )((cons(pat, cons(sym(":when"), cons(eg, eb))) if al_truthy(hasg) else cons(pat, eb))))

# Expands type aliases across a list of expressions.
def xal_ta_expand_expr_list(xs, amap, subst, depth, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        return xal_let_ok((ex(xal_ta_expand_expr(head(xs), amap, subst, depth)))(), xal_ta_expand_expr_list(tail(xs), amap, subst, depth, cons(ex, acc)))

# Recursively expands type aliases inside typed `let`/`lambda` annotations within an expression without altering quoted datums.
def xal_ta_expand_expr(expr, amap, subst, depth):
    if ((not pairp(expr)) or (not al_truthy(xal_proper_list_p(expr)))):
        return cons(True, expr)
    elif (not symbolp(head(expr))):
        return xal_ta_expand_expr_list(expr, amap, subst, depth, None)
    else:
        hd = head(expr)
        args = tail(expr)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
            return cons(True, expr)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("let*")) or al_eq(hd, sym("par-let"))) and
            pairp(args) and
            al_truthy(xal_proper_list_p(head(args)))):
            return xal_let_ok((eb(xal_ta_expand_let_binds(head(args), amap, subst, depth, None)))(ebd(xal_ta_expand_expr_list(tail(args), amap, subst, depth, None))), cons(True, cons(hd, cons(eb, ebd))))
        elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and pairp(args) and pairp(tail(args))):
            return xal_let_ok((ep(xal_ta_expand_expr(head(tail(args)), amap, subst, depth)))(ebd(xal_ta_expand_expr_list(tail(tail(args)), amap, subst, depth, None))), cons(True, cons(hd, cons(head(args), cons(ep, ebd)))))
        elif (al_eq(hd, sym("lambda")) and pairp(args) and al_truthy(xal_proper_list_p(head(args)))):
            return xal_let_ok((ep(xal_ta_expand_params(head(args), amap, subst, depth, None)))(ebd(xal_ta_expand_expr_list(tail(args), amap, subst, depth, None))), cons(True, cons(hd, cons(ep, ebd))))
        elif al_eq(hd, sym("cond")):
            return xal_let_ok((ec(xal_ta_expand_cond_cls(args, amap, subst, depth, None)))(), cons(True, cons(hd, ec)))
        elif (al_eq(hd, sym("case")) and pairp(args)):
            return xal_let_ok((es(xal_ta_expand_expr(head(args), amap, subst, depth)))(ec(xal_ta_expand_case_cls(tail(args), amap, subst, depth, None))), cons(True, cons(hd, cons(es, ec))))
        elif (al_eq(hd, sym("match")) and pairp(args)):
            return xal_let_ok((es(xal_ta_expand_expr(head(args), amap, subst, depth)))(ec(xal_ta_expand_match_cls(tail(args), amap, subst, depth, None))), cons(True, cons(hd, cons(es, ec))))
        else:
            return xal_let_ok((ea(xal_ta_expand_expr_list(args, amap, subst, depth, None)))(), cons(True, cons(hd, ea)))

# Expands type aliases across field type annotations of a `struct` or `data` variant.
def xal_ta_expand_struct_fields(fields, amap, subst, depth, acc):
    if (fields is None):
        return cons(True, reverse(acc))
    else:
        fld = head(fields)
        if (pairp(fld) and
            al_truthy(xal_proper_list_p(fld)) and
            al_num_eq(xal_proper_list_len(fld), 2) and
            symbolp(head(fld))):
            return xal_let_ok((et(xal_ta_expand_type(head(tail(fld)), amap, subst, {}, depth)))(), xal_ta_expand_struct_fields(tail(fields), amap, subst, depth, cons([head(fld), et], acc)))
        else:
            return xal_ta_expand_struct_fields(tail(fields), amap, subst, depth, cons(fld, acc))

# Expands type aliases across all variant field types of a `data` declaration.
def xal_ta_expand_data_vars(vs, amap, subst, depth, acc):
    if (vs is None):
        return cons(True, reverse(acc))
    else:
        v = head(vs)
        if (pairp(v) and al_truthy(xal_proper_list_p(v)) and symbolp(head(v))):
            return xal_let_ok((ef(xal_ta_expand_struct_fields(tail(v), amap, subst, depth, None)))(), xal_ta_expand_data_vars(tail(vs), amap, subst, depth, cons(cons(head(v), ef), acc)))
        else:
            return xal_ta_expand_data_vars(tail(vs), amap, subst, depth, cons(v, acc))

# Pre-scans top-level forms to validate `def`/`type` headers and index type aliases, `struct`/`data` arities, and Wave 1 tparams.
def xal_ta_collect_loop(forms, amap, aorder, base_tmap, all_tmap, sd_tparams):
    if (forms is None):
        return cons(
            True,
            [amap, reverse(aorder), base_tmap, all_tmap, xal_tmap_with_tparams(all_tmap, sd_tparams)]
        )
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "type"):
                if (not (al_truthy(xal_proper_list_p(f)) and al_num_eq(xal_proper_list_len(f), 3))):
                    return cons(
                        None,
                        "Type error: malformed type alias (expected (type Name Target) or (type (Name tp1 ...) Target))"
                    )
                else:
                    return xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(), (
                        lambda aname:
                            (
                                lambda atps:
                                    (
                                        lambda ar:
                                            (cons(None, ("Type error: duplicate type alias " + str(aname))) if (aname in amap) else (cons(None, ("Type error: type alias " + str(aname) + " conflicts with type declaration")) if (aname in base_tmap) else xal_ta_collect_loop(tail(forms), map_put(amap, aname, [aname, atps, nth(2, f)]), cons(aname, aorder), base_tmap, map_put(all_tmap, aname, ar), sd_tparams)))
                                    )(xal_proper_list_len(atps))
                            )(tail(hr))
                    )(head(hr)))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
                if (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 2)):
                    hdr = xal_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
                    else:
                        tn = head(hdr)
                        tps = tail(hdr)
                        ar = xal_proper_list_len(tail(hdr))
                        if (tn in amap):
                            return cons(None, ("Type error: type alias " + str(tn) + " conflicts with type declaration"))
                        else:
                            return xal_ta_collect_loop(tail(forms), amap, aorder, map_put(base_tmap, tn, ar), map_put(all_tmap, tn, ar), xal_rev_append(tps, sd_tparams))
                else:
                    return xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                if (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 2)):
                    return xal_let_ok(_hr(xal_parse_defun_header_checked(head(tail(f))))(), xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams))
                else:
                    return xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
            else:
                return xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)
        else:
            return xal_ta_collect_loop(tail(forms), amap, aorder, base_tmap, all_tmap, sd_tparams)

# Validates every declared type alias for direct/mutual cycles, arity errors, and well-formed expanded targets.
def xal_ta_validate_all(aorder, amap, base_tmap):
    if (aorder is None):
        return cons(True, None)
    else:
        aname = head(aorder)
        arec = amap.get(aname)
        atps = al_at(arec, 1)
        atarget = al_at(arec, 2)
        id_subst = xal_ta_id_subst(atps, {})
        return xal_let_ok((et(xal_ta_expand_type(atarget, amap, id_subst, map_put({}, aname, True), 64)))(), (
            xal_ta_validate_all(tail(aorder), amap, base_tmap)
            if ((not (et is None)) and
                (not al_eq(et, True)) and
                (not al_eq(et, sym("_"))) and
                al_truthy(xal_type_expr_p(et, xal_tmap_with_tparams(base_tmap, atps))))
            else cons(None, ("Type error: invalid target type in type alias " + str(aname)))
        ))

# Rewrites all top-level declarations and expressions with type aliases expanded, dropping `(type ...)` forms.
def xal_ta_rw_forms_loop(forms, amap, all_tmap, wave1_tmap, acc):
    if (forms is None):
        return cons(True, reverse(acc))
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xal_proper_list_p(f)) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "type"):
                return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, acc)
            elif al_equal(hn, "export"):
                return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hdr = (xal_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
                if (hdr is None):
                    return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                else:
                    tparams = tail(hdr)
                    subst = xal_ta_id_subst(tparams, {})
                    fields = xal_defstruct_raw_fields_with(tail(tail(f)), all_tmap, tparams)
                    return xal_let_ok((ef(xal_ta_expand_struct_fields(fields, amap, subst, 64, None)))(), (
                        lambda nf:
                            xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(nf, acc))
                    )((
                            [head(f), head(tail(f)), ef]
                            if (pairp(ef) and (tail(ef) is None) and pairp(head(ef)))
                            else cons(head(f), cons(head(tail(f)), ef))
                        )))
            elif al_equal(hn, "data"):
                hdr = (xal_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
                if (hdr is None):
                    return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                else:
                    subst = xal_ta_id_subst(tail(hdr), {})
                    return xal_let_ok((ev(xal_ta_expand_data_vars(tail(tail(f)), amap, subst, 64, None)))(), xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(cons(sym("data"), cons(head(tail(f)), ev)), acc)))
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                if ((xal_proper_list_len(f) < 4) or (not al_truthy(xal_proper_list_p(nth(2, f))))):
                    return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
                else:
                    return xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(), (
                        lambda tparams:
                            (
                                lambda subst:
                                    (
                                        lambda tmap_fn:
                                            (
                                                lambda res_is_tp:
                                                    xal_let_ok((ep(xal_ta_expand_params(nth(2, f), amap, subst, 64, None)))(), (
                                                        lambda sig:
                                                            (
                                                                lambda hasret:
                                                                    (
                                                                        lambda hascap:
                                                                            (
                                                                                lambda rawcap:
                                                                                    xal_let_ok((er(
                                                                                        (
                                                                                            (
                                                                                                lambda rr:
                                                                                                    (
                                                                                                        lambda rt0:
                                                                                                            (
                                                                                                                lambda rp0:
                                                                                                                    xal_let_ok((ert(xal_ta_expand_type(rt0, amap, subst, {}, 64)))(), (
                                                                                                                        cons(True, ert)
                                                                                                                        if (rp0 is None)
                                                                                                                        else xal_let_ok((erp(xal_ta_expand_expr(rp0, amap, subst, 64)))(), cons(True, [ert, erp]))
                                                                                                                    ))
                                                                                                            )(tail(rr))
                                                                                                    )(head(rr))
                                                                                            )(xal_split_ret_refinement_in(al_at(sig, 1), tmap_fn, res_is_tp))
                                                                                            if al_truthy(hasret)
                                                                                            else cons(True, None)
                                                                                        )
                                                                                    ))(eb(xal_ta_expand_expr_list(al_at(sig, 4), amap, subst, 64, None))), (
                                                                                        lambda withcap:
                                                                                            (
                                                                                                lambda nrest:
                                                                                                    (
                                                                                                        lambda nf:
                                                                                                            xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(nf, acc))
                                                                                                    )(cons(head(f), cons(head(tail(f)), cons(ep, nrest))))
                                                                                            )((cons(sym("->"), cons(er, withcap)) if al_truthy(hasret) else withcap))
                                                                                    )((cons(rawcap, eb) if al_truthy(hascap) else eb)))
                                                                            )(al_at(sig, 3))
                                                                    )(al_at(sig, 2))
                                                            )(al_at(sig, 0))
                                                    )(xal_mod_split_defun_sig(tail(tail(tail(f))))))
                                            )(xal_tparams_has_name_p(tparams, "result"))
                                    )((wave1_tmap if (tparams is None) else xal_tmap_with_tparams(all_tmap, tparams)))
                            )(xal_ta_id_subst(tparams, {}))
                    )(tail(hr)))
            elif (al_equal(hn, "law") or al_equal(hn, "bidi-law") or al_equal(hn, "verify-theorem")):
                if al_truthy(xal_law_form_valid_p(f)):
                    return xal_let_ok((el(xal_ta_expand_expr(nth(3, f), amap, {}, 64)))(er(xal_ta_expand_expr(nth(4, f), amap, {}, 64))), xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons([head(f), head(tail(f)), nth(2, f), el, er], acc)))
                else:
                    return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))
            else:
                return xal_let_ok((ex(xal_ta_expand_expr(f, amap, {}, 64)))(), xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(ex, acc)))
        else:
            return xal_ta_rw_forms_loop(tail(forms), amap, all_tmap, wave1_tmap, cons(f, acc))

# Validates function type-parameter headers and expands all `(type ...)` aliases across a program before purity/type checks.
def xal_expand_type_aliases(forms):
    return xal_let_ok((col(xal_ta_collect_loop(forms, {}, None, {}, {}, None)))(), (
        lambda amap, aorder, base_tmap, all_tmap, wave1_tmap:
            (
                cons(True, forms)
                if (aorder is None)
                else xal_let_ok((_ok(xal_ta_validate_all(aorder, amap, base_tmap)))(), xal_ta_rw_forms_loop(forms, amap, all_tmap, wave1_tmap, None))
            )
    )(al_at(col, 0), al_at(col, 1), al_at(col, 2), al_at(col, 3), al_at(col, 4)))

# Enforce Lean-extraction purity and type-annotation validity across pre-parsed `defun`, `struct`, `data`, laws, and top-level forms.
def xal_verify_purity_with_parsed(parsed, tmap, fn_tmap, allowed, effects, vmap):
    if (parsed is None):
        return cons(True, None)
    else:
        it = head(parsed)
        tag = al_at(it, 0)
        f = al_at(it, 1)
        if al_eq(tag, sym("defun")):
            drec = al_at(it, 2)
            ftps = al_at(drec, 12)
            local_fn_tmap = (fn_tmap if (ftps is None) else xal_tmap_with_tparams(tmap, ftps))
            if (not (al_at(drec, 10) is None)):
                return cons(None, al_at(drec, 10))
            elif (not (al_truthy(xal_check_opt_types_valid_p(al_at(drec, 3), local_fn_tmap)) and
                ((al_at(drec, 4) is None) or al_truthy(xal_type_expr_p(al_at(drec, 4), local_fn_tmap))))):
                return cons(None, ("invalid type annotation in defun " + str(al_at(drec, 0))))
            elif al_eq(al_at(drec, 9), sym("effect")):
                return xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            else:
                fname = str(al_at(drec, 0))
                bnd0 = xal_pure_add_syms(al_at(drec, 1), {})
                ens_bnd = map_put(bnd0, sym("result"), True)
                stk0 = xal_pure_push(reverse(al_at(drec, 2)), bnd0, None)
                stk1 = xal_pure_push(reverse(al_at(drec, 8)), bnd0, stk0)
                stk2 = xal_pure_push(reverse(al_at(drec, 7)), ens_bnd, stk1)
                stk3 = xal_pure_push(reverse(al_at(drec, 6)), bnd0, stk2)
                return xal_let_ok((res(xal_check_expr_pure_loop(stk3, ("defun " + fname), allowed, effects, vmap, local_fn_tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
        elif al_eq(tag, sym("struct")):
            srec = al_at(it, 2)
            tm2 = xal_tmap_with_tparams(tmap, al_at(srec, 4))
            if al_truthy(xal_check_opt_types_valid_with_p(al_at(srec, 2), tm2, None)):
                return xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            else:
                return cons(None, ("invalid type annotation in struct " + str(al_at(srec, 0))))
        elif al_eq(tag, sym("data")):
            darec = al_at(it, 2)
            tm2 = xal_tmap_with_tparams(tmap, al_at(darec, 2))
            if al_truthy(xal_check_variants_types_valid_p(al_at(darec, 1), tm2)):
                return xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            else:
                return cons(None, ("invalid type annotation in data " + str(al_at(darec, 0))))
        elif (not pairp(f)):
            if (vecp(f) or symbolp(f)):
                return xal_let_ok((res(xal_check_expr_pure_loop([cons(f, {})], "top-level", allowed, effects, vmap, tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
            else:
                return xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
        else:
            hd = head(f)
            if al_truthy(xal_impure_op_p(hd)):
                return cons(None, ("purity violation at top level: forbidden impure form (" + str(hd) + " ...)"))
            elif al_eq(hd, sym("export")):
                return xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap)
            elif (al_eq(hd, sym("law")) or al_eq(hd, sym("bidi-law")) or al_eq(hd, sym("verify-theorem"))):
                if al_truthy(xal_law_form_valid_p(f)):
                    lname = str(head(tail(f)))
                    lbnd = xal_pure_add_syms(nth(2, f), {})
                    stk0 = xal_pure_push([nth(4, f), nth(3, f)], lbnd, None)
                    return xal_let_ok((res(xal_check_expr_pure_loop(stk0, ("law " + lname), allowed, effects, vmap, tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))
                else:
                    return xal_malformed_law(f)
            else:
                return xal_let_ok((res(xal_check_expr_pure_loop([cons(f, {})], "top-level", allowed, effects, vmap, tmap)))(), xal_verify_purity_with_parsed(tail(parsed), tmap, fn_tmap, allowed, effects, vmap))

# Detects top-level declarations that shadow a modeled builtin or special form, which would break soundness.
def xal_modeled_name_conflict(names):
    if (names is None):
        return None
    else:
        name = head(names)
        if (al_truthy(xal_pure_builtin_p(name)) or al_truthy(xal_pure_special_p(name))):
            return name
        else:
            return xal_modeled_name_conflict(tail(names))

# Single-pass purity gate and top-level parser that expands type aliases, rejects shadowed modeled operators, verifies purity in a scratch arena, and returns parsed records.
def xal_verify_purity_and_parse(forms0):
    return xal_let_ok(forms(xal_expand_type_aliases(forms0))(), (
        lambda tmap:
            (
                lambda ae:
                    (
                        lambda allowed:
                            (
                                lambda effects:
                                    (
                                        lambda parsed:
                                            (
                                                lambda vmap:
                                                    (
                                                        lambda fn_tmap:
                                                            (
                                                                lambda conflict:
                                                                    (
                                                                        (
                                                                            lambda ok_r:
                                                                                (ok_r if (head(ok_r) is None) else cons(True, cons(tmap, parsed)))
                                                                        )(xal_verify_purity_with_parsed(parsed, tmap, fn_tmap, allowed, effects, vmap))
                                                                        if (conflict is None)
                                                                        else cons(None, ("Lean verify error: declaration shadows modeled operator " + str(conflict)))
                                                                    )
                                                            )(al_or(
                                                                    xal_modeled_name_conflict(map_keys(allowed)),
                                                                    lambda: xal_modeled_name_conflict(map_keys(effects))
                                                                ))
                                                    )(xal_collect_all_tparams_tmap(parsed, tmap))
                                            )(xal_collect_vmap_from_parsed(parsed, {}))
                                    )(al_at(ae, 2))
                            )(al_at(ae, 1))
                    )(al_at(ae, 0))
            )(xal_collect_allowed_ops_loop(forms, tmap, {}, {}, None))
    )(xal_collect_type_names_loop(forms, {})))

# Top-level purity-verification pass: collects type/op tables, rejects builtin shadowing, and checks all forms.
def xal_verify_purity_loop(forms):
    r = xal_verify_purity_and_parse(forms)
    if (head(r) is None):
        return r
    else:
        return cons(True, None)

# Inserts each variant of a `data` declaration into the extractor's variant metadata map.
def xal_reg_variants_loop(tname: str, vs: list[Any], tparams: XalSymList, vmap: XalSymAnyUMap) -> XalSymAnyUMap:
    if (vs is None):
        return vmap
    else:
        v = head(vs)
        vname = al_at(v, 0)
        fields = al_at(v, 1)
        ftypes = al_at(v, 2)
        return xal_reg_variants_loop(tname, tail(vs), tparams, map_put(vmap, vname, [tname, vname, fields, ftypes, tparams]))

# Registers typed struct field getters and functional updaters in the struct-op dispatch table.
def xal_reg_struct_ops_fields(sn: str, fields: XalSymList, ftypes: list[Any], tparams: XalSymList, sop_map: XalSymAnyUMap) -> XalSymAnyUMap:
    if (fields is None):
        return sop_map
    else:
        fn = head(fields)
        ft = al_list_head_or(ftypes, None)
        gsym = xal_struct_op_sym_get(sn, fn)
        ssym = xal_struct_op_sym_set(sn, fn)
        m1: XalSymAnyUMap = map_put(sop_map, gsym, [sym("get"), sn, fn, ft, tparams])
        m2: XalSymAnyUMap = map_put(m1, ssym, [sym("set"), sn, fn, ft, tparams])
        return xal_reg_struct_ops_fields(sn, tail(fields), (tail(ftypes) if pairp(ftypes) else None), tparams, m2)

# Registers constructor and field ops for typed structs so the typed Lean emitter can lower them directly.
def xal_reg_struct_ops(srec: list[Any], sop_map: XalSymAnyUMap) -> XalSymAnyUMap:
    if (al_at(srec, 3) is None):
        return sop_map
    else:
        sn = al_at(srec, 0)
        fields = al_at(srec, 1)
        ftypes = al_at(srec, 2)
        tparams = al_at(srec, 4)
        mksym = xal_struct_op_sym_make(sn)
        m1: XalSymAnyUMap = map_put(sop_map, mksym, [sym("make"), sn, fields, ftypes, tparams])
        return xal_reg_struct_ops_fields(sn, fields, ftypes, tparams, m1)

# Partition pre-parsed top-level records into pure defuns, type declarations, laws, and other expressions while indexing def/struct/data/variant/struct-op maps.
def xal_collect_parsed_loop(parsed: list[Any], defuns: list[Any], tdecls: list[Any], laws: list[Any], top_other: list[Any], def_map: XalSymAnyUMap, struct_map: XalSymAnyUMap, data_map: XalSymAnyUMap, variant_map: XalSymAnyUMap, sop_map: XalSymAnyUMap):
    if (parsed is None):
        return (reverse(defuns), reverse(tdecls), reverse(laws), def_map, [struct_map, data_map, variant_map, sop_map], reverse(top_other))
    else:
        it = head(parsed)
        tag = al_at(it, 0)
        f = al_at(it, 1)
        if al_eq(tag, sym("defun")):
            drec = al_at(it, 2)
            if al_eq(al_at(drec, 9), sym("effect")):
                return xal_collect_parsed_loop(tail(parsed), defuns, tdecls, laws, top_other, def_map, struct_map, data_map, variant_map, sop_map)
            else:
                nm = al_at(drec, 0)
                return xal_collect_parsed_loop(tail(parsed), cons(drec, defuns), tdecls, laws, top_other, map_put(def_map, nm, drec), struct_map, data_map, variant_map, sop_map)
        elif al_eq(tag, sym("struct")):
            srec = al_at(it, 2)
            sn = al_at(srec, 0)
            return xal_collect_parsed_loop(tail(parsed), defuns, cons(cons(sym("struct"), srec), tdecls), laws, top_other, def_map, map_put(struct_map, sn, srec), data_map, variant_map, xal_reg_struct_ops(srec, sop_map))
        elif al_eq(tag, sym("data")):
            darec = al_at(it, 2)
            tn = al_at(darec, 0)
            vs = al_at(darec, 1)
            tps = al_at(darec, 2)
            return xal_collect_parsed_loop(tail(parsed), defuns, cons(cons(sym("data"), darec), tdecls), laws, top_other, def_map, struct_map, map_put(data_map, tn, darec), xal_reg_variants_loop(tn, vs, tps, variant_map), sop_map)
        elif (pairp(f) and
            (al_truthy(xaln_tag_p(f, sym("law"))) or
                al_truthy(xaln_tag_p(f, sym("bidi-law"))) or
                al_truthy(xaln_tag_p(f, sym("verify-theorem")))) and
            (xal_proper_list_len(f) >= 5) and
            symbolp(head(tail(f)))):
            return xal_collect_parsed_loop(tail(parsed), defuns, tdecls, cons(f, laws), top_other, def_map, struct_map, data_map, variant_map, sop_map)
        elif (pairp(f) and al_truthy(xaln_tag_p(f, sym("export")))):
            return xal_collect_parsed_loop(tail(parsed), defuns, tdecls, laws, top_other, def_map, struct_map, data_map, variant_map, sop_map)
        else:
            return xal_collect_parsed_loop(tail(parsed), defuns, tdecls, laws, cons(f, top_other), def_map, struct_map, data_map, variant_map, sop_map)

# Prepends an element to a small list only if it is not already present.
def xal_add_uniq[A](x: A, xs: list[A]) -> list[A]:
    if al_truthy(member(x, xs)):
        return xs
    else:
        return cons(x, xs)

# Walks an expression worklist to collect all distinct user-defined functions called in a body.
def xal_collect_calls_loop(stk, def_map, acc):
    if (stk is None):
        return acc
    else:
        expr = head(stk)
        rem = tail(stk)
        if (not pairp(expr)):
            return xal_collect_calls_loop(rem, def_map, acc)
        else:
            hd = head(expr)
            if (not symbolp(hd)):
                return xal_collect_calls_loop(xal_rev_append(expr, rem), def_map, acc)
            elif al_eq(hd, sym("quote")):
                return xal_collect_calls_loop(rem, def_map, acc)
            elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
                pairp(tail(expr))):
                binds = head(tail(expr))
                body = tail(tail(expr))
                stk1 = xal_rev_append(body, rem)
                stk2 = (xal_push_bind_vals(binds, stk1) if al_truthy(xal_proper_list_p(binds)) else stk1)
                return xal_collect_calls_loop(stk2, def_map, acc)
            elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and
                pairp(tail(expr)) and
                pairp(tail(tail(expr)))):
                return xal_collect_calls_loop(xal_rev_append(tail(tail(expr)), rem), def_map, acc)
            elif al_eq(hd, sym("cond")):
                return xal_collect_calls_loop(xal_push_cond_clauses(tail(expr), rem), def_map, acc)
            elif (al_eq(hd, sym("case")) and pairp(tail(expr))):
                scrut = head(tail(expr))
                stk1 = xal_push_case_clauses(tail(tail(expr)), rem)
                return xal_collect_calls_loop(cons(scrut, stk1), def_map, acc)
            elif (al_eq(hd, sym("match")) and pairp(tail(expr))):
                scrut = head(tail(expr))
                mr = xal_push_match_clauses(tail(tail(expr)), rem)
                stk1 = (tail(mr) if al_truthy(head(mr)) else xal_push_case_clauses(tail(tail(expr)), rem))
                return xal_collect_calls_loop(cons(scrut, stk1), def_map, acc)
            else:
                acc1 = (xal_add_uniq(hd, acc) if (hd in def_map) else acc)
                if al_truthy(xal_proper_list_p(tail(expr))):
                    return xal_collect_calls_loop(xal_rev_append(tail(expr), rem), def_map, acc1)
                else:
                    return xal_collect_calls_loop(rem, def_map, acc1)

# Omit functions without callees so the SCC pass can skip terminal edges.
def xal_build_callgraph_loop(defuns: list[Any], def_map, cg: XalSymListUMap) -> XalSymListUMap:
    if (defuns is None):
        return cg
    else:
        d = head(defuns)
        nm = al_at(d, 0)
        body = al_at(d, 2)
        callees = xal_collect_calls_loop(body, def_map, None)
        return xal_build_callgraph_loop(tail(defuns), def_map, (cg if (callees is None) else map_put(cg, nm, callees)))

# Strips direct self-edges from the call graph to isolate cross-function dependencies.
def xal_build_noself_cg_loop(defuns, cg, acc):
    if (defuns is None):
        return acc
    else:
        nm = al_at(head(defuns), 0)
        callees = xal_remove_sym(nm, cg.get(nm), None)
        return xal_build_noself_cg_loop(tail(defuns), cg, map_put(acc, nm, callees))

# Gabow's SCC walk keeps pending edge lists and symbol finish markers on
# the DFS stack. Active vertices retain their preorder until their component
# closes. Candidates contains the possible roots in descending preorder.
# Pops Gabow SCC root candidates with higher preorder numbers when a back-edge merges components.
def xal_scc_trim(candidates, preorder):
    if (cdar(candidates) > preorder):
        return xal_scc_trim(tail(candidates), preorder)
    else:
        return candidates

# Pops vertices of a multi-node strongly connected component and marks every member as mutually recursive.
def xal_scc_close(active, root, seen, cyclic):
    fn = caar(active)
    rest = tail(active)
    seen1 = map_put(seen, fn, sym("done"))
    cyclic1 = map_put(cyclic, fn, sym("mutual"))
    if al_eq(fn, root):
        return [rest, seen1, cyclic1]
    else:
        return xal_scc_close(rest, root, seen1, cyclic1)

# Tail-recursive Gabow DFS pass over the call graph identifying self-recursive and mutually recursive fns.
def xal_scc_scan(stack, cg, seen, active, candidates, preorder, cyclic):
    item = head(stack)
    rest = tail(stack)
    if (stack is None):
        return cons(seen, cyclic)
    elif (item is None):
        return xal_scc_scan(rest, cg, seen, active, candidates, preorder, cyclic)
    elif symbolp(item):
        if (not al_eq(item, caar(candidates))):
            return xal_scc_scan(rest, cg, seen, active, candidates, preorder, cyclic)
        elif al_eq(item, caar(active)):
            return xal_scc_scan(rest, cg, map_put(seen, item, sym("done")), tail(active), tail(candidates), preorder, (map_put(cyclic, item, sym("self")) if al_truthy(member(item, cg.get(item))) else cyclic))
        else:
            closed = xal_scc_close(active, item, seen, cyclic)
            return xal_scc_scan(rest, cg, al_at(closed, 1), al_at(closed, 0), tail(candidates), preorder, al_at(closed, 2))
    else:
        fn = head(item)
        pending = (rest if (tail(item) is None) else cons(tail(item), rest))
        index = seen.get(fn)
        if numberp(index):
            return xal_scc_scan(pending, cg, seen, active, xal_scc_trim(candidates, index), preorder, cyclic)
        elif (index is None):
            outgoing = cg.get(fn)
            if (outgoing is None):
                return xal_scc_scan(pending, cg, seen, active, candidates, preorder, cyclic)
            else:
                entry = cons(fn, preorder)
                return xal_scc_scan(cons(outgoing, cons(fn, pending)), cg, map_put(seen, fn, preorder), cons(entry, active), cons(entry, candidates), al_wrap((preorder + 1)), cyclic)
        else:
            return xal_scc_scan(pending, cg, seen, active, candidates, preorder, cyclic)

# A root whose callees are all leaves cannot be in a component with a cycle.
def xal_scc_nonterminal_edge_p(edges, cg):
    return (
        (True if (head(edges) in cg) else xal_scc_nonterminal_edge_p(tail(edges), cg))
        if (not (edges is None))
        else None
    )

# Launches Gabow SCC scans from each unvisited function that has at least one non-leaf callee.
def xal_find_cycles_loop(defuns, cg, seen, cyclic):
    if (defuns is None):
        return cyclic
    else:
        fn = al_at(head(defuns), 0)
        outgoing = cg.get(fn)
        if ((not (fn in seen)) and al_truthy(xal_scc_nonterminal_edge_p(outgoing, cg))):
            entry = cons(fn, 1)
            scan = xal_scc_scan([outgoing, fn], cg, map_put(seen, fn, 1), [entry], [entry], 2, cyclic)
            return xal_find_cycles_loop(tail(defuns), cg, head(scan), tail(scan))
        else:
            return xal_find_cycles_loop(tail(defuns), cg, seen, cyclic)

# Computes the map of all self-recursive and mutually recursive functions requiring termination fuel or wf.
def xal_find_cycles(defuns, cg):
    return xal_find_cycles_loop(defuns, cg, {}, {})

# Reports whether any key in a list is present in a map.
def xal_any_in_map_p[K, V](xs: list[K], m: dict[K, V]) -> bool:
    if (xs is None):
        return None
    elif (head(xs) in m):
        return True
    else:
        return xal_any_in_map_p(tail(xs), m)

# Propagate needs-fuel backwards: f needs fuel if f is in cyc-map or calls any needs-fuel fn
def xal_prop_fuel_pass(defuns, cg, nf, chg):
    if (defuns is None):
        return cons(chg, nf)
    else:
        nm = al_at(head(defuns), 0)
        if (nm in nf):
            return xal_prop_fuel_pass(tail(defuns), cg, nf, chg)
        elif al_truthy(xal_any_in_map_p(cg.get(nm), nf)):
            return xal_prop_fuel_pass(tail(defuns), cg, map_put(nf, nm, True), True)
        else:
            return xal_prop_fuel_pass(tail(defuns), cg, nf, chg)

# Iterates backwards fuel propagation to a fixed point (bounded by function count).
def xal_prop_fuel_loop(defuns, cg, nf, lim):
    if (lim <= 0):
        return nf
    else:
        res = xal_prop_fuel_pass(defuns, cg, nf, None)
        if (head(res) is None):
            return tail(res)
        else:
            return xal_prop_fuel_loop(defuns, cg, tail(res), al_wrap((lim - 1)))

# Partition defuns:
#  1) pure-nonfuel: not in nf (emitted in topological order, NO fuel arg)
#  2) mutual-fuel: in cyc-map OR (in nf and called by some mutual-fuel fn)
#  3) wrapper-fuel: in nf and not in mutual-fuel (emitted after mutual block)
# Propagates mutual-block membership to fuel-using callees invoked by functions already in the mutual block.
def xal_mark_mutual_pass(defuns, cg, mut, nf, chg):
    if (defuns is None):
        return cons(chg, mut)
    else:
        nm = al_at(head(defuns), 0)
        if (nm in mut):
            callees = cg.get(nm)
            return xal_mark_mutual_callees(callees, mut, nf, tail(defuns), cg, chg)
        else:
            return xal_mark_mutual_pass(tail(defuns), cg, mut, nf, chg)

# Helper for xal-mark-mutual-pass scanning a single function's callee list for fuel-needing targets.
def xal_mark_mutual_callees(callees, mut, nf, rest_defuns, cg, chg):
    if (callees is None):
        return xal_mark_mutual_pass(rest_defuns, cg, mut, nf, chg)
    else:
        c = head(callees)
        if ((c in nf) and (not (c in mut))):
            return xal_mark_mutual_callees(tail(callees), map_put(mut, c, True), nf, rest_defuns, cg, True)
        else:
            return xal_mark_mutual_callees(tail(callees), mut, nf, rest_defuns, cg, chg)

# Computes the closure of functions that must be emitted inside Lean's `mutual ... end` block.
def xal_mark_mutual_loop(defuns, cg, mut, nf, lim):
    if (lim <= 0):
        return mut
    else:
        res = xal_mark_mutual_pass(defuns, cg, mut, nf, None)
        if (head(res) is None):
            return tail(res)
        else:
            return xal_mark_mutual_loop(defuns, cg, tail(res), nf, al_wrap((lim - 1)))

# Topological sort for acyclic subsets of defuns
# Checks whether all tracked dependencies of a function or type have already been emitted.
def xal_deps_ready_p[K, V](deps: list[K], allowed: dict[K, V], emitted: dict[K, V]) -> bool:
    if (deps is None):
        return True
    else:
        d = head(deps)
        if ((d in allowed) and (not (d in emitted))):
            return None
        else:
            return xal_deps_ready_p(tail(deps), allowed, emitted)

# Selects the first remaining function whose in-subset callees are already emitted, preserving source order.
def xal_topo_pick(rem, allowed, emitted, cg, skipped):
    if (rem is None):
        return cons(None, reverse(skipped))
    else:
        d = head(rem)
        nm = al_at(d, 0)
        if al_truthy(xal_deps_ready_p(cg.get(nm), allowed, emitted)):
            return cons(d, xal_append_fast(reverse(skipped), tail(rem)))
        else:
            return xal_topo_pick(tail(rem), allowed, emitted, cg, cons(d, skipped))

# Repeatedly picks ready definitions to topologically sort an acyclic subset of functions.
def xal_topo_sort_loop(rem, allowed, emitted, cg, acc):
    if (rem is None):
        return reverse(acc)
    else:
        d0 = head(rem)
        nm0 = al_at(d0, 0)
        if al_truthy(xal_deps_ready_p(cg.get(nm0), allowed, emitted)):
            return xal_topo_sort_loop(tail(rem), allowed, map_put(emitted, nm0, True), cg, cons(d0, acc))
        else:
            pick = xal_topo_pick(tail(rem), allowed, emitted, cg, [d0])
            if (head(pick) is None):
                return xal_append_fast(reverse(acc), rem)
            else:
                d = head(pick)
                nm = al_at(d, 0)
                return xal_topo_sort_loop(tail(pick), allowed, map_put(emitted, nm, True), cg, cons(d, acc))

# Indexes the names of a defun subset into a fast membership map for topological sorting.
def xal_build_allowed_map(defuns: list[Any], m: XalSymUSet) -> XalSymUSet:
    if (defuns is None):
        return m
    else:
        return xal_build_allowed_map(tail(defuns), map_put(m, al_at(head(defuns), 0), True))

# Emits an acyclic list of functions in callee-before-caller order required by Lean 4.
def xal_topo_sort(defuns, cg):
    return xal_topo_sort_loop(defuns, xal_build_allowed_map(defuns, {}), {}, cg, None)

# Type Declaration Validation (duplicate variant / type names) & Dependency Topo-Sort
# Rejects duplicate constructor names across `data` declarations to prevent ambiguous tag/pattern lowering.
def xal_check_dup_variants_in_vs(tname, vs, seen):
    if (vs is None):
        return cons(True, seen)
    else:
        vn = al_at(head(vs), 0)
        if (vn in seen):
            return cons(
                None,
                ("duplicate data variant '" + str(vn) + "' in data " + str(tname) + " (already declared in " + str(seen.get(vn)) + ")")
            )
        else:
            return xal_check_dup_variants_in_vs(tname, tail(vs), map_put(seen, vn, tname))

# Validates that all struct/data type names and ADT constructor names are globally unique.
def xal_check_dup_tdecls_loop(tdecls, seen_types, seen_variants):
    if (tdecls is None):
        return cons(True, None)
    else:
        td = head(tdecls)
        kind = head(td)
        rec = tail(td)
        tname = al_at(rec, 0)
        if (tname in seen_types):
            return cons(None, ("duplicate type declaration: " + str(tname)))
        else:
            st2 = map_put(seen_types, tname, True)
            if al_eq(kind, sym("data")):
                return xal_let_ok((vr(xal_check_dup_variants_in_vs(tname, al_at(rec, 1), seen_variants)))(), xal_check_dup_tdecls_loop(tail(tdecls), st2, vr))
            else:
                return xal_check_dup_tdecls_loop(tail(tdecls), st2, seen_variants)

# Extracts the declared type name from a tagged `(struct . rec)` or `(data . rec)` declaration.
def xal_tdecl_name(td):
    return al_at(tail(td), 0)

# Maps every declared struct/data type name to t for type-dependency resolution.
def xal_build_tdecl_name_map(tdecls: list[Any], m: XalSymUSet) -> XalSymUSet:
    if (tdecls is None):
        return m
    else:
        return xal_build_tdecl_name_map(tail(tdecls), map_put(m, xal_tdecl_name(head(tdecls)), True))

# Collects non-self references to user-declared types inside a single type expression.
def xal_collect_ty_deps(ty, self_name, tmap, acc):
    if symbolp(ty):
        if ((not al_eq(ty, self_name)) and (ty in tmap)):
            return xal_add_uniq(ty, acc)
        else:
            return acc
    elif (pairp(ty) and al_truthy(xal_proper_list_p(ty))):
        return xal_collect_tylist_deps(ty, self_name, tmap, acc)
    else:
        return acc

# Collects user-type dependencies across a list of field or argument type expressions.
def xal_collect_tylist_deps(tys, self_name, tmap, acc):
    if (tys is None):
        return acc
    else:
        return xal_collect_tylist_deps(tail(tys), self_name, tmap, xal_collect_ty_deps(head(tys), self_name, tmap, acc))

# Collects user-type dependencies referenced across all variants of a `data` declaration.
def xal_collect_variants_deps(vs, self_name, tmap, acc):
    if (vs is None):
        return acc
    else:
        return xal_collect_variants_deps(tail(vs), self_name, tmap, xal_collect_tylist_deps(al_at(head(vs), 2), self_name, tmap, acc))

# Constructs the dependency graph among user-declared struct and data types for emission ordering.
def xal_build_tdecl_deps(tdecls: list[Any], tmap: XalSymSet, depmap: XalSymListUMap) -> XalSymListUMap:
    if (tdecls is None):
        return depmap
    else:
        td = head(tdecls)
        kind = head(td)
        rec = tail(td)
        tn = al_at(rec, 0)
        deps = (
            xal_collect_variants_deps(al_at(rec, 1), tn, tmap, None)
            if al_eq(kind, sym("data"))
            else xal_collect_tylist_deps(al_at(rec, 2), tn, tmap, None)
        )
        return xal_build_tdecl_deps(tail(tdecls), tmap, map_put(depmap, tn, deps))

# Picks the next struct/data declaration whose referenced user types have already been emitted.
def xal_tdecl_topo_pick(rem, allowed, emitted, depmap, skipped):
    if (rem is None):
        return cons(None, reverse(skipped))
    else:
        td = head(rem)
        tn = xal_tdecl_name(td)
        if al_truthy(xal_deps_ready_p(depmap.get(tn), allowed, emitted)):
            return cons(td, xal_append_fast(reverse(skipped), tail(rem)))
        else:
            return xal_tdecl_topo_pick(tail(rem), allowed, emitted, depmap, cons(td, skipped))

# Topologically sorts type declarations and fails closed on cyclic mutual type dependencies.
def xal_tdecl_topo_sort_loop(rem, allowed, emitted, depmap, acc):
    if (rem is None):
        return cons(True, reverse(acc))
    else:
        pick = xal_tdecl_topo_pick(rem, allowed, emitted, depmap, None)
        if (head(pick) is None):
            return cons(None, ("cyclic type dependency involving: " + str(xal_tdecl_name(head(rem)))))
        else:
            td = head(pick)
            tn = xal_tdecl_name(td)
            return xal_tdecl_topo_sort_loop(tail(pick), allowed, map_put(emitted, tn, True), depmap, cons(td, acc))

# Orders struct and data declarations so Lean sees every referenced type before its dependents.
def xal_topo_sort_tdecls(tdecls):
    tmap = xal_build_tdecl_name_map(tdecls, {})
    depmap = xal_build_tdecl_deps(tdecls, tmap, {})
    return xal_tdecl_topo_sort_loop(tdecls, tmap, {}, depmap, None)

# Pure-Int Expression Detector (for optional unboxed Int -> Int sibling emission)
# Returns the 61-bit fixnum wrap modulus 2^61 computed via bigints to avoid fixnum overflow.
def xal_fx_mod_const():
    return ((1048576 * 1048576) * 2097152)

# Returns the signed 61-bit fixnum half-range 2^60.
def xal_fx_half_const():
    return ((1048576 * 1048576) * 1048576)

# Recognizes division and modulo operators that require nonzero divisors for total Int companions.
def xal_div_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("/")):
        return True
    elif al_equal(__xar_case_k, sym("mod")):
        return True
    elif al_equal(__xar_case_k, sym("fx/")):
        return True
    elif al_equal(__xar_case_k, sym("fxmod")):
        return True
    else:
        return None

# Distinguishes fixnum division/modulo (whose divisor wraps mod 2^61) from unbounded division.
def xal_fx_div_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("fx/")):
        return True
    elif al_equal(__xar_case_k, sym("fxmod")):
        return True
    else:
        return None

# Tests whether a literal divisor evaluates to zero (including multiples of 2^61 for fixnum ops).
def xal_zero_lit_p(expr, is_fx):
    return (
        (
            al_bool(al_num_eq((expr % xal_fx_mod_const()), 0))
            if al_truthy(is_fx)
            else al_bool(al_num_eq(expr, 0))
        )
        if numberp(expr)
        else None
    )

# Confirms a divisor is a compile-time nonzero integer literal so unboxed Int lowering cannot divide by zero.
def xal_nonzero_lit_p(expr, is_fx):
    return (numberp(expr) and al_bool((not al_truthy(xal_zero_lit_p(expr, is_fx)))))

# Recognizes integer arithmetic/bitwise operators that strictly accept two arguments.
def xal_int_bin_only_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("/")):
        return True
    elif al_equal(__xar_case_k, sym("mod")):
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
    else:
        return None

# Recognizes integer arithmetic and bitwise operators eligible for unboxed Lean `Int` companion emission.
def xal_int_arith_op_p(op):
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
    else:
        return None

# Recognizes numeric comparison operators eligible as conditions inside unboxed `Int` expressions.
def xal_int_cmp_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("<")):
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
    else:
        return None

# Checks whether an `if` test is a binary integer comparison over pure-Int subexpressions.
def xal_pure_int_cond_p(expr, vars):
    return (
        (
            (
                (
                    (
                        xal_pure_int_expr_p(nth(2, expr), vars)
                        if al_truthy(xal_pure_int_expr_p(nth(1, expr), vars))
                        else None
                    )
                    if al_num_eq(xal_proper_list_len(expr), 3)
                    else None
                )
                if al_truthy(xal_int_cmp_op_p(head(expr)))
                else None
            )
            if symbolp(head(expr))
            else None
        )
        if pairp(expr)
        else None
    )

# Verifies that every argument expression in an integer operator call is pure-Int.
def xal_pure_int_args_p(args, vars):
    if (args is None):
        return True
    elif al_truthy(xal_pure_int_expr_p(head(args), vars)):
        return xal_pure_int_args_p(tail(args), vars)
    else:
        return None

# Checks that all let/let* bindings in a pure-Int function have integer-compatible types and values.
def xal_pure_int_binds_p(binds, vars, seq_p):
    if (binds is None):
        return cons(True, vars)
    else:
        b = head(binds)
        lp = (xal_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)) else None)
        if ((not (lp is None)) and
            ((tail(lp) is None) or al_eq(xal_scalar_kind(tail(lp)), sym("int"))) and
            al_truthy(xal_pure_int_expr_p(head(tail(b)), vars))):
            return xal_pure_int_binds_p(tail(binds), (cons(head(lp), vars) if al_truthy(seq_p) else vars), seq_p)
        else:
            return cons(None, None)

# Extracts bound variable names from a let binding list to extend the pure-Int variable environment.
def xal_bind_names(binds, acc):
    if (binds is None):
        return acc
    else:
        b = head(binds)
        vsym = (xal_let_lhs_sym(head(b)) if pairp(b) else None)
        return xal_bind_names(tail(binds), (acc if (vsym is None) else cons(vsym, acc)))

# Decides whether an expression stays strictly within total unboxed `Int` arithmetic for companion emission.
def xal_pure_int_expr_p(expr, vars):
    if numberp(expr):
        return True
    elif symbolp(expr):
        return al_bool((not (member(expr, vars) is None)))
    elif (not pairp(expr)):
        return None
    elif (not symbolp(head(expr))):
        return None
    elif (not al_truthy(xal_proper_list_p(expr))):
        return None
    else:
        hd = head(expr)
        len_2 = xal_proper_list_len(expr)
        if al_truthy(xal_div_op_p(hd)):
            return (
                (
                    xal_pure_int_expr_p(nth(1, expr), vars)
                    if al_truthy(xal_nonzero_lit_p(nth(2, expr), xal_fx_div_op_p(hd)))
                    else None
                )
                if al_num_eq(len_2, 3)
                else None
            )
        elif al_truthy(xal_int_bin_only_op_p(hd)):
            return (xal_pure_int_args_p(tail(expr), vars) if al_num_eq(len_2, 3) else None)
        elif al_truthy(xal_int_arith_op_p(hd)):
            return (xal_pure_int_args_p(tail(expr), vars) if (len_2 >= 2) else None)
        elif (al_eq(hd, sym("if")) and al_num_eq(len_2, 4)):
            return (
                (
                    xal_pure_int_expr_p(nth(3, expr), vars)
                    if al_truthy(xal_pure_int_expr_p(nth(2, expr), vars))
                    else None
                )
                if al_truthy(xal_pure_int_cond_p(nth(1, expr), vars))
                else None
            )
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))) and
            al_num_eq(len_2, 3) and
            al_truthy(xal_proper_list_p(head(tail(expr))))):
            return (
                (
                    lambda rb:
                        (
                            xal_pure_int_expr_p(nth(2, expr), xal_bind_names(head(tail(expr)), vars))
                            if al_truthy(head(rb))
                            else None
                        )
                )(xal_pure_int_binds_p(head(tail(expr)), vars, None))
                if al_truthy(xal_let_binds_no_dup_p(head(tail(expr)), {}))
                else None
            )
        elif (al_eq(hd, sym("let*")) and
            al_num_eq(len_2, 3) and
            al_truthy(xal_proper_list_p(head(tail(expr))))):
            rb = xal_pure_int_binds_p(head(tail(expr)), vars, True)
            return (xal_pure_int_expr_p(nth(2, expr), tail(rb)) if al_truthy(head(rb)) else None)
        else:
            return None

# Tests whether a function has a single-expression pure-Int body eligible for an unboxed `_int` sibling.
def xal_defun_pure_int_p(d):
    params = al_at(d, 1)
    body = al_at(d, 2)
    return (xal_pure_int_expr_p(head(body), params) if al_num_eq(xal_proper_list_len(body), 1) else None)

# Identifies Lean 4 reserved words, tactics, and kernel axioms that must be suffixed when sanitizing names.
def xal_lean_keyword_p(s):
    n = al_len(s)
    if ((n < 2) or (n > 13)):
        return None
    else:
        __xar_case_k = al_at(s, 0)
        if al_equal(__xar_case_k, 97):
            return (
                al_equal(s, "abbrev") or
                (al_equal(s, "axiom") or (al_equal(s, "at") or (al_equal(s, "as") or al_equal(s, "admit"))))
            )
        elif al_equal(__xar_case_k, 98):
            return al_equal(s, "by")
        elif al_equal(__xar_case_k, 99):
            return (al_equal(s, "class") or (al_equal(s, "calc") or al_equal(s, "casesOn")))
        elif al_equal(__xar_case_k, 100):
            return (al_equal(s, "def") or (al_equal(s, "do") or al_equal(s, "deriving")))
        elif al_equal(__xar_case_k, 101):
            return (
                al_equal(s, "end") or
                (
                    al_equal(s, "else") or
                    (
                        al_equal(s, "example") or
                        (al_equal(s, "extends") or (al_equal(s, "exists") or al_equal(s, "export")))
                    )
                )
            )
        elif al_equal(__xar_case_k, 102):
            return (
                al_equal(s, "fun") or
                (
                    al_equal(s, "for") or
                    (
                        al_equal(s, "from") or
                        (al_equal(s, "fuel") or (al_equal(s, "false") or al_equal(s, "forall")))
                    )
                )
            )
        elif al_equal(__xar_case_k, 104):
            return (al_equal(s, "have") or al_equal(s, "hiding"))
        elif al_equal(__xar_case_k, 105):
            return (
                al_equal(s, "if") or
                (
                    al_equal(s, "in") or
                    (
                        al_equal(s, "import") or
                        (al_equal(s, "inductive") or (al_equal(s, "instance") or al_equal(s, "is")))
                    )
                )
            )
        elif al_equal(__xar_case_k, 108):
            return (al_equal(s, "let") or al_equal(s, "lemma"))
        elif al_equal(__xar_case_k, 109):
            return (al_equal(s, "match") or (al_equal(s, "mutual") or al_equal(s, "macro")))
        elif al_equal(__xar_case_k, 110):
            return (al_equal(s, "namespace") or (al_equal(s, "noncomputable") or al_equal(s, "noConfusion")))
        elif al_equal(__xar_case_k, 111):
            return (al_equal(s, "open") or (al_equal(s, "opaque") or al_equal(s, "of")))
        elif al_equal(__xar_case_k, 112):
            return (
                al_equal(s, "partial") or
                (al_equal(s, "private") or (al_equal(s, "protected") or al_equal(s, "prop")))
            )
        elif al_equal(__xar_case_k, 114):
            return (al_equal(s, "return") or (al_equal(s, "rec") or al_equal(s, "renaming")))
        elif al_equal(__xar_case_k, 115):
            return (
                al_equal(s, "structure") or
                (
                    al_equal(s, "section") or
                    (
                        al_equal(s, "show") or
                        (
                            al_equal(s, "syntax") or
                            (al_equal(s, "set_option") or (al_equal(s, "sorry") or al_equal(s, "sorryAx")))
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 116):
            return (
                al_equal(s, "then") or
                (
                    al_equal(s, "theorem") or
                    (al_equal(s, "try") or (al_equal(s, "true") or (al_equal(s, "type") or al_equal(s, "to"))))
                )
            )
        elif al_equal(__xar_case_k, 117):
            return (al_equal(s, "universe") or al_equal(s, "using"))
        elif al_equal(__xar_case_k, 118):
            return al_equal(s, "variable")
        elif al_equal(__xar_case_k, 119):
            return (al_equal(s, "with") or al_equal(s, "where"))
        else:
            return None

# Checks whether a byte is an ASCII alphanumeric or underscore allowed directly in Lean identifiers.
def xal_is_ident_char(c):
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        (
            (al_bool((c >= 65)) and al_bool((c <= 90))) or
            ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 95)))
        )
    )

# Translates Alien punctuation characters (`-`, `?`, `!`, `+`, etc.) into readable Lean identifier fragments.
def xal_san_char(c):
    if al_num_eq(c, 45):
        return "_"
    elif al_num_eq(c, 46):
        return "_"
    elif al_num_eq(c, 47):
        return "_"
    elif al_num_eq(c, 63):
        return "_p"
    elif al_num_eq(c, 33):
        return "_bang"
    elif al_num_eq(c, 43):
        return "_plus"
    elif al_num_eq(c, 42):
        return "_star"
    elif al_num_eq(c, 61):
        return "_eq"
    elif al_num_eq(c, 60):
        return "_lt"
    elif al_num_eq(c, 62):
        return "_gt"
    else:
        return ("_c" + str(c) + "_")

# Sanitizes each byte of a symbol name into a Lean-safe identifier string.
def xal_san_loop(s, i, n, start, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(start, 0)):
            return s
        else:
            acc1 = (cons(al_sub(s, start, n), acc) if (start < n) else acc)
            return bytes_concat(reverse(acc1))
    else:
        c = al_at(s, i)
        if al_truthy(xal_is_ident_char(c)):
            return xal_san_loop(s, al_wrap((i + 1)), n, start, acc)
        else:
            acc1 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
            return xal_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xal_san_char(c), acc1))

# Maps an Alien top-level or type symbol to a Lean 4 identifier while avoiding keywords and reserved prefixes.
def xal_lean_ident(sym_2):
    raw = (str(sym_2) if symbolp(sym_2) else sym_2)
    san = xal_san_loop(raw, 0, al_len(raw), 0, None)
    san1 = ("v_empty" if al_num_eq(al_len(san), 0) else san)
    c0 = al_at(san1, 0)
    san2 = (("v_" + san1) if ((c0 >= 48) and (c0 <= 57)) else san1)
    san3 = (
        (
            ("u" + san2)
            if (al_truthy(xal_str_starts_with_p(san2, "__xal_")) or
                al_truthy(xal_str_starts_with_p(san2, "_xa_result")) or
                al_truthy(xal_str_starts_with_p(san2, "_h_req")) or
                al_equal(san2, "_h") or
                al_equal(san2, "_"))
            else san2
        )
        if al_num_eq(al_at(san2, 0), 95)
        else san2
    )
    if al_truthy(xal_lean_keyword_p(san3)):
        return (san3 + "_v")
    else:
        return san3

# Encode lexical identifiers injectively in a namespace reserved by
# xal-lean-ident. A local cannot capture a different local or an emitted helper.
def xal_var_encode_loop(raw, i, n, start, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(start, 0)):
            return raw
        else:
            acc1 = (cons(al_sub(raw, start, n), acc) if (start < n) else acc)
            return bytes_concat(reverse(acc1))
    else:
        byte = al_at(raw, i)
        if (al_truthy(xal_is_ident_char(byte)) and (not al_num_eq(byte, 95))):
            return xal_var_encode_loop(raw, al_wrap((i + 1)), n, start, acc)
        else:
            acc1 = (cons(al_sub(raw, start, i), acc) if (i > start) else acc)
            return xal_var_encode_loop(raw, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(("_" + str(byte) + "_"), acc1))

# Encodes a local variable name injectively into the `__xal_var_` namespace so locals cannot clash or shadow helpers.
def xal_lean_var(sym_2):
    raw = str(sym_2)
    return ("__xal_var_" + xal_var_encode_loop(raw, 0, al_len(raw), 0, None))

# Escapes quotes, backslashes, and control characters for Lean 4 string literals.
def xal_esc_loop(s, i, n, start, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(start, 0)):
            return s
        else:
            acc1 = (cons(al_sub(s, start, n), acc) if (start < n) else acc)
            return bytes_concat(reverse(acc1))
    else:
        c = al_at(s, i)
        esc = (lambda __xar_k: ("\\\"" if al_equal(__xar_k, 34) else ("\\\\" if al_equal(__xar_k, 92) else ("\\n" if al_equal(__xar_k, 10) else ("\\r" if al_equal(__xar_k, 13) else ("\\t" if al_equal(__xar_k, 9) else None))))))(c)
        if (esc is None):
            return xal_esc_loop(s, al_wrap((i + 1)), n, start, acc)
        else:
            acc1 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
            return xal_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(esc, acc1))

# Wraps an Alien string in escaped double quotes for Lean 4 source emission.
def xal_lean_str(s):
    return ("\"" + xal_esc_loop(s, 0, al_len(s), 0, None) + "\"")

# Injective model tag of a data variant: the length-prefixed type name fixes the type/variant boundary, so
# (data a_b (c)) and (data a (b_c)) get distinct tags (__data_3:a_b:c vs __data_1:a:b_c).  Only this prefix ever
# starts a tag; every other AVal.err message is a short fixed word (type, div0, not-fixnum, ...).
def xal_data_tag(ty, variant):
    return ("__data_" + str(al_len(str(ty))) + ":" + str(ty) + ":" + str(variant))

# Formats a Lean 4 integer literal, parenthesizing negative numbers to prevent application precedence bugs.
def xal_lean_int(n):
    if (n < 0):
        return ("(" + str(n) + ")")
    else:
        return str(n)

# Lists wildcard patterns for every `AVal` constructor to auto-generate off-diagonal `decAVal` branches.
def xal_aval_ctor_pats():
    return [
        ".nil",
        ".int _",
        ".float _",
        ".str _",
        ".sym _",
        ".pair _ _",
        ".vec _",
        ".i64vec _",
        ".f64vec _",
        ".f32vec _",
        ".i32vec _",
        ".u8vec _",
        ".map _",
        ".err _"
    ]

# Prebuild the two fixed fragments of each disequality clause, sharing them across the matrix.
def xal_decaval_fragments(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xal_decaval_fragments(tail(ps), cons(cons(("  | " + p + ", "), (p + " => isFalse (by intro h; cases h)\n")), acc))

# Emit the off-diagonal clauses in constructor order, omitting the shared diagonal entry.
def xal_decaval_offdiag_inner(p1, all, acc):
    if (all is None):
        return acc
    else:
        p2 = head(all)
        return xal_decaval_offdiag_inner(p1, tail(all), (acc if al_eq(p1, p2) else cons(tail(p2), cons(head(p1), acc))))

# Assemble the complete matrix in one final join to keep Lean branch order stable.
def xal_decaval_offdiag_loop(ps, all, acc):
    if (ps is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_decaval_offdiag_loop(tail(ps), all, xal_decaval_offdiag_inner(head(ps), all, acc))

# Generate every distinct constructor case so `DecidableEq AVal` needs no overlapping catch-all.
def xal_emit_decaval_offdiag():
    ps = xal_decaval_fragments(xal_aval_ctor_pats(), None)
    return xal_decaval_offdiag_loop(ps, ps, None)

# Emits the shared Lean 4 core prelude body (AVal, decidable equality, runtime helpers, and map lemmas) with zero sorry.
def xal_emit_prelude_body():
    return bytes_concat(
        [
            "set_option linter.unusedVariables false\n\n",
            "inductive AVal where\n",
            "  | nil : AVal\n",
            "  | int : Int -> AVal\n",
            "  | float : UInt64 -> AVal\n",
            "  | str : String -> AVal\n",
            "  | sym : String -> AVal\n",
            "  | pair : AVal -> AVal -> AVal\n",
            "  | vec : List AVal -> AVal\n",
            "  | i64vec : List Int -> AVal\n",
            "  | f64vec : List UInt64 -> AVal\n",
            "  | f32vec : List UInt32 -> AVal\n",
            "  | i32vec : List Int -> AVal\n",
            "  | u8vec : List Int -> AVal\n",
            "  | map : List (AVal × AVal) -> AVal\n",
            "  | err : String -> AVal\n",
            "  deriving Repr, BEq\n\n",
            "mutual\n",
            "def decAVal : (a b : AVal) -> Decidable (a = b)\n",
            "  | .nil, .nil => isTrue rfl\n",
            "  | .int a, .int b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .float a, .float b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .str a, .str b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .sym a, .sym b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .pair a1 a2, .pair b1 b2 =>\n",
            "    match decAVal a1 b1, decAVal a2 b2 with\n",
            "    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
            "    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
            "    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
            "  | .vec xs, .vec ys =>\n",
            "    match decAValList xs ys with\n",
            "    | isTrue h => isTrue (by subst h; rfl)\n",
            "    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .i64vec xs, .i64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .f64vec xs, .f64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .f32vec xs, .f32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .i32vec xs, .i32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .u8vec xs, .u8vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .map xs, .map ys =>\n",
            "    match decAValPairs xs ys with\n",
            "    | isTrue h => isTrue (by subst h; rfl)\n",
            "    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
            "  | .err a, .err b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
            xal_emit_decaval_offdiag(),
            "def decAValList : (xs ys : List AVal) -> Decidable (xs = ys)\n",
            "  | [], [] => isTrue rfl\n",
            "  | x :: xs, y :: ys =>\n",
            "    match decAVal x y, decAValList xs ys with\n",
            "    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
            "    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
            "    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
            "  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
            "def decAValPairs : (xs ys : List (AVal × AVal)) -> Decidable (xs = ys)\n",
            "  | [], [] => isTrue rfl\n",
            "  | (k1, v1) :: xs, (k2, v2) :: ys =>\n",
            "    match decAVal k1 k2, decAVal v1 v2, decAValPairs xs ys with\n",
            "    | isTrue hk, isTrue hv, isTrue hr => isTrue (by subst hk; subst hv; subst hr; rfl)\n",
            "    | isFalse hk, _, _ => isFalse (by intro he; cases he; exact hk rfl)\n",
            "    | _, isFalse hv, _ => isFalse (by intro he; cases he; exact hv rfl)\n",
            "    | _, _, isFalse hr => isFalse (by intro he; cases he; exact hr rfl)\n",
            "  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
            "end\n\n",
            "instance : DecidableEq AVal := decAVal\n\n",
            "instance : Inhabited AVal := ⟨AVal.nil⟩\n",
            "-- Kernel-opaque marker for results the model cannot represent faithfully (e.g. the runtime returns a\n",
            "-- byte string that is not valid UTF-8, or prints a float). The kernel cannot unfold it, so no theorem\n",
            "-- can depend on its value. NOTE: compiled #eval yields the Inhabited default (nil) for it -- never treat\n",
            "-- an #eval of an expression that reaches aUnmodelled as the program's value.\n",
            "opaque aUnmodelled (tag : String) (v : AVal) : AVal\n\n",
            "-- Typed-model result of + - * / mod over two UNVALIDATED ints (ADT payloads, container elements, generic\n",
            "-- fields): float op float does not trap at runtime (1.5 - 1.5 = 0.0, which no literal 0 matches), so no integer\n",
            "-- identity may hold. Built on the kernel-opaque aUnmodelled, the kernel cannot evaluate it.\n",
            "def aUtdInt (op : String) (a b : Int) : Int :=\n",
            "  match aUnmodelled op (AVal.pair (AVal.int a) (AVal.int b)) with\n",
            "  | AVal.int n => n\n",
            "  | _ => 0\n\n",
            "abbrev aTrue : AVal := AVal.sym \"t\"\n",
            "@[simp] def aBool (b : Bool) : AVal := if b then aTrue else AVal.nil\n",
            "@[simp] def aTruth : AVal -> Bool | AVal.nil => false | _ => true\n",
            "@[simp] def aIsErr : AVal -> Bool | AVal.err _ => true | _ => false\n",
            "@[simp] theorem aTruth_aBool (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl\n\n",
            "@[simp] def aAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a + b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a + Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a - b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a - Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a * b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a * Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fdiv a b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a / Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
            "@[simp] def aMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fmod a b) | _, _ => AVal.err \"type\"\n",
            "abbrev aFxModVal : Int := 2305843009213693952\n",
            "abbrev aFxHalf   : Int := 1152921504606846976\n",
            "@[simp] def aIsFix (n : Int) : Bool := decide (n >= -aFxHalf ∧ n < aFxHalf)\n",
            "@[simp] def aFxWrap (n : Int) : Int :=\n",
            "  let m := Int.emod n aFxModVal\n",
            "  if m >= aFxHalf then m - aFxModVal else m\n",
            "@[simp] def aFxAddInt (a b : Int) : Int := aFxWrap (aFxWrap a + aFxWrap b)\n",
            "@[simp] def aFxSubInt (a b : Int) : Int := aFxWrap (aFxWrap a - aFxWrap b)\n",
            "@[simp] def aFxMulInt (a b : Int) : Int := aFxWrap (aFxWrap a * aFxWrap b)\n",
            "@[simp] def aFxDivInt (a b : Int) : Int :=\n",
            "  let b' := aFxWrap b\n",
            "  if b' == 0 then 0 else aFxWrap (Int.fdiv (aFxWrap a) b')\n",
            "@[simp] def aFxModInt (a b : Int) : Int :=\n",
            "  let b' := aFxWrap b\n",
            "  if b' == 0 then 0 else aFxWrap (Int.fmod (aFxWrap a) b')\n",
            "@[simp] def aFxAndInt (a b : Int) : Int :=\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat &&& (Int.emod b aFxModVal).toNat))\n",
            "@[simp] def aFxOrInt (a b : Int) : Int :=\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ||| (Int.emod b aFxModVal).toNat))\n",
            "@[simp] def aFxXorInt (a b : Int) : Int :=\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat))\n",
            "@[simp] def aFxShlInt (a b : Int) : Int :=\n",
            "  let s := (Int.emod (aFxWrap b) 64).toNat\n",
            "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat <<< s))\n",
            "@[simp] def aFxShrInt (a b : Int) : Int :=\n",
            "  let s := (Int.emod (aFxWrap b) 64).toNat\n",
            "  aFxWrap (Int.fdiv (aFxWrap a) ((2 : Int) ^ s))\n",
            "@[simp] def aFxAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAddInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxSubInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxMulInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fdiv a b)) | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fmod a b)) | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxAnd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAndInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxOr  : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxOrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxXor : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxXorInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShl : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShlInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShr : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShlLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShlInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxShrLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShrInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a < b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a < Float.ofBits b) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a > b)) | AVal.float a, AVal.float b => aBool (Float.ofBits b < Float.ofBits a) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a <= b)) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a >= b)) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aNumEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a = b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a == Float.ofBits b) | _, _ => AVal.err \"type\"\n",
            "@[simp] def aFxLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a < b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a > b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a <= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a >= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aFxEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
            "@[simp] def aEq : AVal -> AVal -> AVal\n",
            "  | AVal.nil, AVal.nil => aTrue\n",
            "  | AVal.sym a, AVal.sym b => aBool (decide (a = b))\n",
            "  | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else if aIsFix a || aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
            "  | AVal.nil, _ | _, AVal.nil | AVal.sym _, _ | _, AVal.sym _ => AVal.nil\n",
            "  | AVal.int a, _ => if aIsFix a then AVal.nil else AVal.err \"eq-bigint\"\n",
            "  | _, AVal.int b => if aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
            "  | _, _ => AVal.err \"eq-heap\"\n",
            "@[simp] def aPairListAny (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
            "  | [] => false\n",
            "  | hd :: tl => p hd || aPairListAny p tl\n",
            "@[simp] def aPairListAll (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
            "  | [] => true\n",
            "  | hd :: tl => p hd && aPairListAll p tl\n",
            "@[simp] def aF64ListEq : List UInt64 -> List UInt64 -> Bool\n",
            "  | [], [] => true\n",
            "  | x :: xs, y :: ys => (Float.ofBits x == Float.ofBits y) && aF64ListEq xs ys\n",
            "  | _, _ => false\n",
            "@[simp] def aF32ListEq : List UInt32 -> List UInt32 -> Bool\n",
            "  | [], [] => true\n",
            "  | x :: xs, y :: ys => ((Float32.ofBits x).toFloat == (Float32.ofBits y).toFloat) && aF32ListEq xs ys\n",
            "  | _, _ => false\n",
            "mutual\n",
            "@[simp] def aValEq : AVal -> AVal -> Bool\n",
            "  | .nil, .nil => true\n",
            "  | .int a, .int b => decide (a = b)\n",
            "  | .float a, .float b => Float.ofBits a == Float.ofBits b\n",
            "  | .str a, .str b => decide (a = b)\n",
            "  | .sym a, .sym b => decide (a = b)\n",
            "  | .pair a1 a2, .pair b1 b2 => aValEq a1 b1 && aValEq a2 b2\n",
            "  | .vec xs, .vec ys => aValListEq xs ys\n",
            "  | .i64vec xs, .i64vec ys => decide (xs = ys)\n",
            "  | .f64vec xs, .f64vec ys => aF64ListEq xs ys\n",
            "  | .f32vec xs, .f32vec ys => aF32ListEq xs ys\n",
            "  | .i32vec xs, .i32vec ys => decide (xs = ys)\n",
            "  | .u8vec xs, .u8vec ys => decide (xs = ys)\n",
            "  | .map xs, .map ys => aMapFwdEq xs ys && aPairListAll (fun q => aMapMemEq xs q.1 q.2) ys\n",
            "  | .err a, .err b => decide (a = b)\n",
            "  | _, _ => false\n",
            "@[simp] def aValListEq : List AVal -> List AVal -> Bool\n",
            "  | [], [] => true\n",
            "  | x :: xs, y :: ys => aValEq x y && aValListEq xs ys\n",
            "  | _, _ => false\n",
            "@[simp] def aMapFwdEq : List (AVal × AVal) -> List (AVal × AVal) -> Bool\n",
            "  | [], _ => true\n",
            "  | (k, v) :: rest, ys => aPairListAny (fun q => aValEq k q.1 && aValEq v q.2) ys && aMapFwdEq rest ys\n",
            "@[simp] def aMapMemEq : List (AVal × AVal) -> AVal -> AVal -> Bool\n",
            "  | [], _, _ => false\n",
            "  | (k, v) :: rest, k', v' => (aValEq k k' && aValEq v v') || aMapMemEq rest k' v'\n",
            "end\n",
            "@[simp] def aF64IsNaN (b : UInt64) : Bool :=\n",
            "  ((b &&& (0x7FF0000000000000 : UInt64)) == (0x7FF0000000000000 : UInt64)) &&\n",
            "  ((b &&& (0x000FFFFFFFFFFFFF : UInt64)) != (0 : UInt64))\n",
            "@[simp] def aF32IsNaN (b : UInt32) : Bool :=\n",
            "  ((b &&& (0x7F800000 : UInt32)) == (0x7F800000 : UInt32)) &&\n",
            "  ((b &&& (0x007FFFFF : UInt32)) != (0 : UInt32))\n",
            "@[simp] def aF64ListHasNaN : List UInt64 -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aF64IsNaN x || aF64ListHasNaN xs\n",
            "@[simp] def aF32ListHasNaN : List UInt32 -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aF32IsNaN x || aF32ListHasNaN xs\n",
            "mutual\n",
            "@[simp] def aHasNaN : AVal -> Bool\n",
            "  | .float b => aF64IsNaN b\n",
            "  | .f64vec xs => aF64ListHasNaN xs\n",
            "  | .f32vec xs => aF32ListHasNaN xs\n",
            "  | .pair a b => aHasNaN a || aHasNaN b\n",
            "  | .vec xs => aHasNaNList xs\n",
            "  | .map xs => aHasNaNPairs xs\n",
            "  | _ => false\n",
            "@[simp] def aHasNaNList : List AVal -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aHasNaN x || aHasNaNList xs\n",
            "@[simp] def aHasNaNPairs : List (AVal × AVal) -> Bool\n",
            "  | [] => false\n",
            "  | (k, v) :: xs => aHasNaN k || aHasNaN v || aHasNaNPairs xs\n",
            "end\n",
            "@[simp] def aEqual (a b : AVal) : AVal :=\n",
            "  if aHasNaN a || aHasNaN b then aUnmodelled \"equal-nan\" (AVal.pair a b) else aBool (aValEq a b)\n",
            "@[simp] def aCaseHit (sc : AVal) (ks : List AVal) : AVal := aBool (ks.any (fun k => aValEq sc k))\n\n",
            "@[simp] def aCons (h t : AVal) : AVal := AVal.pair h t\n",
            "@[simp] def aCar : AVal -> AVal | AVal.pair h _ => h | _ => AVal.nil\n",
            "@[simp] def aListHeadOr : AVal -> AVal -> AVal | AVal.pair h _, _ => h | AVal.nil, d => d | _, _ => AVal.err \"list-head-or\"\n",
            "@[simp] def aCdr : AVal -> AVal | AVal.pair _ t => t | _ => AVal.nil\n",
            "@[simp] def aCadr (x : AVal) : AVal := aCar (aCdr x)\n",
            "@[simp] def aCddr (x : AVal) : AVal := aCdr (aCdr x)\n",
            "@[simp] def aCaar (x : AVal) : AVal := aCar (aCar x)\n",
            "@[simp] def aCdar (x : AVal) : AVal := aCdr (aCar x)\n",
            "@[simp] def aList : List AVal -> AVal | [] => AVal.nil | h :: t => AVal.pair h (aList t)\n",
            "@[simp] def aNull : AVal -> AVal | AVal.nil => aTrue | _ => AVal.nil\n",
            "@[simp] def aNot (x : AVal) : AVal := aBool (!aTruth x)\n",
            "@[simp] def aPairp : AVal -> AVal | AVal.pair _ _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aNumP : AVal -> AVal | AVal.int _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aSymP : AVal -> AVal | AVal.sym _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aStrP : AVal -> AVal | AVal.str _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aVecP : AVal -> AVal | AVal.vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aI64VecP : AVal -> AVal | AVal.i64vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aF64VecP : AVal -> AVal | AVal.f64vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aF32VecP : AVal -> AVal | AVal.f32vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aI32VecP : AVal -> AVal | AVal.i32vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aU8VecP : AVal -> AVal | AVal.u8vec _ => aTrue | _ => AVal.nil\n",
            "@[simp] def aMapP : AVal -> AVal | AVal.map _ => aTrue | _ => AVal.nil\n\n",
            "-- Keep common scalar keys reducible in kernel computations. Compound keys use native structural equality.\n",
            "@[simp] def aKeyEq : AVal -> AVal -> Bool\n",
            "  | .sym x, .sym y | .str x, .str y => decide (x = y)\n",
            "  | .int x, .int y => decide (x = y)\n",
            "  | .nil, .nil => true\n",
            "  | x, y => aValEq x y\n",
            "@[simp] def aMapEmpty : AVal := AVal.map []\n",
            "@[simp] def aMapGetList (k : AVal) : List (AVal × AVal) -> AVal\n",
            "  | [] => AVal.nil\n",
            "  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetList k rest\n",
            "@[simp] def aMapGet : AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-get-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetList k kvs\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aMapGetOrList (k d : AVal) : List (AVal × AVal) -> AVal\n",
            "  | [] => d\n",
            "  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetOrList k d rest\n",
            "@[simp] def aMapGetOr : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k, d => if aHasNaN k then aUnmodelled \"map-get-or-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetOrList k d kvs\n",
            "  | _, _, _ => AVal.err \"map-get-or\"\n",
            "@[simp] def aMapRemoveList (k : AVal) : List (AVal × AVal) -> List (AVal × AVal)\n",
            "  | [] => []\n",
            "  | (k', v') :: rest => if aKeyEq k k' then aMapRemoveList k rest else (k', v') :: aMapRemoveList k rest\n",
            "@[simp] def aMapPut : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair (AVal.map kvs) (AVal.pair k v)) else AVal.map ((k, v) :: aMapRemoveList k kvs)\n",
            "  | m, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair m (AVal.pair k v)) else AVal.map [(k, v)]\n",
            "@[simp] def aMapHasList (k : AVal) : List (AVal × AVal) -> Bool\n",
            "  | [] => false\n",
            "  | (k', _) :: rest => if aKeyEq k k' then true else aMapHasList k rest\n",
            "@[simp] def aMapHas : AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-has-nan\" (AVal.pair (AVal.map kvs) k) else aBool (aMapHasList k kvs)\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aMapDel : AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-del-nan\" (AVal.pair (AVal.map kvs) k) else AVal.map (aMapRemoveList k kvs)\n",
            "  | _, _ => AVal.map []\n",
            "@[simp] def aMapLen : AVal -> AVal | AVal.map kvs => AVal.int kvs.length | _ => AVal.nil\n",
            "-- Distinct key classes share no matching stored key.\n",
            "def aKeysDisjoint (k1 k2 : AVal) : Prop :=\n",
            "  aKeyEq k2 k1 = false ∧ ∀ key, aKeyEq k1 key = true → aKeyEq k2 key = false\n",
            "@[simp] theorem aMapGetList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
            "    aMapGetList k2 (aMapRemoveList k1 kvs) = aMapGetList k2 kvs := by\n",
            "  induction kvs with\n",
            "  | nil => rfl\n",
            "  | cons hd tl ih =>\n",
            "    obtain ⟨k, v⟩ := hd\n",
            "    cases hk : aKeyEq k1 k with\n",
            "    | false => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, ih]\n",
            "    | true => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, h.2 k hk, ih]\n",
            "@[simp] theorem aMapGetOrList_remove_ne (k1 k2 d : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
            "    aMapGetOrList k2 d (aMapRemoveList k1 kvs) = aMapGetOrList k2 d kvs := by\n",
            "  induction kvs with\n",
            "  | nil => rfl\n",
            "  | cons hd tl ih =>\n",
            "    obtain ⟨k, v⟩ := hd\n",
            "    cases hk : aKeyEq k1 k with\n",
            "    | false => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, ih]\n",
            "    | true => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, h.2 k hk, ih]\n",
            "@[simp] theorem aMapHasList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
            "    aMapHasList k2 (aMapRemoveList k1 kvs) = aMapHasList k2 kvs := by\n",
            "  induction kvs with\n",
            "  | nil => rfl\n",
            "  | cons hd tl ih =>\n",
            "    obtain ⟨k, v⟩ := hd\n",
            "    cases hk : aKeyEq k1 k with\n",
            "    | false => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, ih]\n",
            "    | true => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, h.2 k hk, ih]\n",
            "-- aVecRaw: raw element read (used only by data-constructor tag tests). A data-constructor tag is a runtime-assigned\n",
            "-- numeric id (compilation dependent, printed as a number), modelled by the err marker `AVal.err tag`; aVecRef therefore\n",
            "-- returns the kernel-opaque aUnmodelled for any err element (a data tag, or the product of a trap).\n",
            "@[simp] def aVecRaw : AVal -> AVal -> AVal\n",
            "  | AVal.err e, _ => AVal.err e\n",
            "  | AVal.vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil else (xs[ridx.toNat]?.getD AVal.nil)\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aVecRef (v i : AVal) : AVal :=\n",
            "  match aVecRaw v i with\n",
            "  | AVal.err _ => aUnmodelled \"vec-ref-err\" (AVal.pair v i)\n",
            "  | x => x\n",
            "@[simp] def aVecGetOr (v i d : AVal) : AVal :=\n",
            "  match v, i with\n",
            "  | AVal.err _, _ => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
            "  | AVal.vec xs, AVal.int idx =>\n",
            "    let ridx := if idx < 0 then idx + Int.ofNat xs.length else idx\n",
            "    if ridx < 0 then d\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | none => d\n",
            "      | some (AVal.err _) => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
            "      | some x => x\n",
            "  | AVal.vec _, _ => AVal.err \"vec-get-or-index\"\n",
            "  | _, _ => AVal.err \"vec-get-or-vec\"\n",
            "@[simp] def aVecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.vec xs, AVal.int i, v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.vec xs else AVal.vec (xs.set ridx.toNat v)\n",
            "  | x, _, _ => x\n",
            "@[simp] def aVecLen : AVal -> AVal | AVal.vec xs => AVal.int xs.length | _ => AVal.nil\n",
            "-- Typed i64 range guards (runtime: a typed i64 parameter / return / struct or data field outside the 61-bit fixnum range\n",
            "-- raises \"i64 overflow\"; all-i64 (raw) struct fields accept the full signed 64-bit range; a non-integer raises a type\n",
            "-- error).  A violated guard yields the unspecified-behaviour marker AVal.err.\n",
            "@[simp] def aIn61 : AVal -> Bool\n",
            "  | AVal.int n => decide (-1152921504606846976 <= n ∧ n <= 1152921504606846975)\n",
            "  | _ => false\n",
            "@[simp] def aIn64 : AVal -> Bool\n",
            "  | AVal.int n => decide (-9223372036854775808 <= n ∧ n <= 9223372036854775807)\n",
            "  | _ => false\n",
            "@[simp] def aGuard (ok : Bool) (v : AVal) : AVal := if ok then v else AVal.err \"i64-range\"\n",
            "@[simp] def aRet61 (v : AVal) : AVal := if aIn61 v then v else AVal.err \"i64-range\"\n",
            "@[simp] def aI64VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i64vec (List.replicate n.toNat v)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToInts : AVal -> List Int\n",
            "  | AVal.pair (AVal.int h) t => h :: aPairListToInts t\n",
            "  | AVal.pair _ t => 0 :: aPairListToInts t\n",
            "  | _ => []\n",
            "@[simp] def aI64VecFromList (xs : AVal) : AVal := AVal.i64vec (aPairListToInts xs)\n",
            "@[simp] def aI64VecLen : AVal -> AVal | AVal.i64vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aI64VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.i64vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some v => AVal.int v\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI64VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.i64vec xs, AVal.int i, AVal.int v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.i64vec xs else AVal.i64vec (xs.set ridx.toNat v)\n",
            "  | x, _, _ => x\n",
            "@[simp] def aSumInts : List Int -> Int\n",
            "  | [] => 0\n",
            "  | n :: rest => n + aSumInts rest\n",
            "@[simp] def aI64VecSum : AVal -> AVal | AVal.i64vec xs => AVal.int (aSumInts xs) | _ => AVal.err \"type\"\n",
            "@[simp] def aI64VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
            "@[simp] def aI64VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat v\n",
            "@[simp] def aI64VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0 else (xs[ridx.toNat]?.getD 0)\n",
            "@[simp] def aI64VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat v\n",
            "@[simp] theorem aI64VecLenTyped_set (xs : List Int) (i v : Int) :\n",
            "    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by\n",
            "  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aValToFloat : AVal -> Float\n",
            "  | AVal.float bits => Float.ofBits bits\n",
            "  | AVal.int n => Int.toFloat n\n",
            "  | _ => 0.0\n",
            "@[simp] def aValToF64Bits (v : AVal) : UInt64 := (aValToFloat v).toBits\n",
            "@[simp] def aF64VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.f64vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some b => AVal.float b\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF64VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.f64vec xs, AVal.int i, v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.f64vec xs else AVal.f64vec (xs.set ridx.toNat (aValToF64Bits v))\n",
            "  | x, _, _ => x\n",
            "-- Round an integer's magnitude directly to f32, using the significand's low bit for ties.\n",
            "@[simp] def aIntToF32Bits (n : Int) : UInt32 :=\n",
            "  let mag := n.natAbs\n",
            "  let e := mag.log2\n",
            "  let sign : Nat := if n < 0 then 2147483648 else 0\n",
            "  if mag = 0 then 0\n",
            "  else if e > 127 then UInt32.ofNat (sign + 2139095040)\n",
            "  else\n",
            "    let step := 2 ^ (e - 23)\n",
            "    let q := mag / step\n",
            "    let r := mag % step\n",
            "    let mant := if e < 23 then q * 2 ^ (23 - e)\n",
            "                else if 2 * r > step ∨ (2 * r = step ∧ q % 2 = 1) then q + 1 else q\n",
            "    UInt32.ofNat (sign + (e + 126) * 8388608 + mant)\n",
            "@[simp] def aIntToF32Float (n : Int) : Float := (Float32.ofBits (aIntToF32Bits n)).toFloat\n",
            "@[simp] def aValToF32Bits : AVal -> UInt32\n",
            "  | AVal.int n => aIntToF32Bits n\n",
            "  | v => (aValToFloat v).toFloat32.toBits\n",
            "@[simp] def aI32Wrap (n : Int) : Int :=\n",
            "  let m := Int.emod n 4294967296\n",
            "  if m >= 2147483648 then m - 4294967296 else m\n",
            "@[simp] def aU8Wrap (n : Int) : Int := Int.emod n 256\n",
            "@[simp] def aF32VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, v => if n < 0 then AVal.nil else AVal.f32vec (List.replicate n.toNat (aValToF32Bits v))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToF32Bits : AVal -> List UInt32\n",
            "  | AVal.pair h t => aValToF32Bits h :: aPairListToF32Bits t\n",
            "  | _ => []\n",
            "@[simp] def aF32VecFromList (xs : AVal) : AVal := AVal.f32vec (aPairListToF32Bits xs)\n",
            "@[simp] def aF32VecLen : AVal -> AVal | AVal.f32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some b => AVal.float (Float32.ofBits b).toFloat.toBits\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.int i, v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.f32vec xs else AVal.f32vec (xs.set ridx.toNat (aValToF32Bits v))\n",
            "  | x, _, _ => x\n",
            "@[simp] def aF32VecAdd : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.f32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.f32vec (List.zipWith (fun a b => (Float32.ofBits a + Float32.ofBits b).toBits) xs ys)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecScale : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, s =>\n",
            "    let sb := aValToF32Bits s\n",
            "    AVal.f32vec (xs.map (fun a => (Float32.ofBits a * Float32.ofBits sb).toBits))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecDot : AVal -> AVal -> AVal\n",
            "  | AVal.f32vec xs, AVal.f32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.float (List.foldl (fun acc p => acc + (Float32.ofBits p.1).toFloat * (Float32.ofBits p.2).toFloat) 0.0 (xs.zip ys)).toBits\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aF32VecSum : AVal -> AVal\n",
            "  | AVal.f32vec xs => AVal.float (xs.foldl (fun acc b => acc + (Float32.ofBits b).toFloat) 0.0).toBits\n",
            "  | _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i32vec (List.replicate n.toNat (aI32Wrap v))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToI32s : AVal -> List Int\n",
            "  | AVal.pair (AVal.int h) t => aI32Wrap h :: aPairListToI32s t\n",
            "  | AVal.pair _ t => 0 :: aPairListToI32s t\n",
            "  | _ => []\n",
            "@[simp] def aI32VecFromList (xs : AVal) : AVal := AVal.i32vec (aPairListToI32s xs)\n",
            "@[simp] def aI32VecLen : AVal -> AVal | AVal.i32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some v => AVal.int (aI32Wrap v)\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.int i, AVal.int v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.i32vec xs else AVal.i32vec (xs.set ridx.toNat (aI32Wrap v))\n",
            "  | x, _, _ => x\n",
            "@[simp] def aI32VecAdd : AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.i32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.i32vec (List.zipWith (fun a b => aI32Wrap (a + b)) xs ys)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecDot : AVal -> AVal -> AVal\n",
            "  | AVal.i32vec xs, AVal.i32vec ys =>\n",
            "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
            "    else AVal.int (List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecSum : AVal -> AVal | AVal.i32vec xs => AVal.int (aSumInts (xs.map aI32Wrap)) | _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecMake : AVal -> AVal -> AVal\n",
            "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.u8vec (List.replicate n.toNat (aU8Wrap v))\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPairListToU8s : AVal -> List Int\n",
            "  | AVal.pair (AVal.int h) t => aU8Wrap h :: aPairListToU8s t\n",
            "  | AVal.pair _ t => 0 :: aPairListToU8s t\n",
            "  | _ => []\n",
            "@[simp] def aU8VecFromList (xs : AVal) : AVal := AVal.u8vec (aPairListToU8s xs)\n",
            "@[simp] def aU8VecLen : AVal -> AVal | AVal.u8vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecRef : AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int i =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else match xs[ridx.toNat]? with\n",
            "      | some v => AVal.int (aU8Wrap v)\n",
            "      | none => AVal.nil\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecSet : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int i, AVal.int v =>\n",
            "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "    if ridx < 0 then AVal.u8vec xs else AVal.u8vec (xs.set ridx.toNat (aU8Wrap v))\n",
            "  | x, _, _ => x\n",
            "@[simp] def aU8FindList (target : Int) (idx : Int) : List Int -> Int\n",
            "  | [] => -1\n",
            "  | x :: xs => if x == target then idx else aU8FindList target (idx + 1) xs\n",
            "@[simp] def aU8VecFind : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int ch, AVal.int start =>\n",
            "    if start < 0 || start > Int.ofNat xs.length then AVal.err \"oob\"\n",
            "    else AVal.int (aU8FindList (aU8Wrap ch) start (xs.drop start.toNat))\n",
            "  | _, _, _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecSum : AVal -> AVal | AVal.u8vec xs => AVal.int (aSumInts (xs.map aU8Wrap)) | _ => AVal.err \"type\"\n",
            "@[simp] def aI32VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
            "@[simp] def aI32VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aI32Wrap v)\n",
            "@[simp] def aI32VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0 else aI32Wrap (xs[ridx.toNat]?.getD 0)\n",
            "@[simp] def aI32VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat (aI32Wrap v)\n",
            "@[simp] def aI32VecAddTyped (xs ys : List Int) : List Int := List.zipWith (fun a b => aI32Wrap (a + b)) xs ys\n",
            "@[simp] def aI32VecDotTyped (xs ys : List Int) : Int :=\n",
            "  List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys)\n",
            "@[simp] def aI32VecSumTyped (xs : List Int) : Int := aSumInts (xs.map aI32Wrap)\n",
            "@[simp] theorem aI32VecLenTyped_set (xs : List Int) (i v : Int) :\n",
            "    aI32VecLenTyped (aI32VecSetTyped xs i v) = aI32VecLenTyped xs := by\n",
            "  unfold aI32VecLenTyped aI32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aU8VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
            "@[simp] def aU8VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aU8Wrap v)\n",
            "@[simp] def aU8VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0 else aU8Wrap (xs[ridx.toNat]?.getD 0)\n",
            "@[simp] def aU8VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat (aU8Wrap v)\n",
            "@[simp] theorem aU8VecLenTyped_set (xs : List Int) (i v : Int) :\n",
            "    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by\n",
            "  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aU8VecFindTyped (xs : List Int) (ch start : Int) : Int :=\n",
            "  if start < 0 || start > Int.ofNat xs.length then -1\n",
            "  else aU8FindList (aU8Wrap ch) start (xs.drop start.toNat)\n",
            "@[simp] def aF32Cast (x : Float) : Float := x.toFloat32.toFloat\n",
            "@[simp] def aF32VecLenTyped (xs : List Float) : Int := Int.ofNat xs.length\n",
            "@[simp] def aF32VecMakeTyped (n : Int) (v : Float) : List Float := if n < 0 then [] else List.replicate n.toNat (aF32Cast v)\n",
            "@[simp] def aF32VecRefTyped (xs : List Float) (i : Int) : Float :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then 0.0 else aF32Cast (xs[ridx.toNat]?.getD 0.0)\n",
            "@[simp] def aF32VecSetTyped (xs : List Float) (i : Int) (v : Float) : List Float :=\n",
            "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
            "  if ridx < 0 then xs else xs.set ridx.toNat (aF32Cast v)\n",
            "@[simp] theorem aF32VecLenTyped_set (xs : List Float) (i : Int) (v : Float) :\n",
            "    aF32VecLenTyped (aF32VecSetTyped xs i v) = aF32VecLenTyped xs := by\n",
            "  unfold aF32VecLenTyped aF32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
            "@[simp] def aF32VecAddTyped (xs ys : List Float) : List Float :=\n",
            "  List.zipWith (fun a b => (a.toFloat32 + b.toFloat32).toFloat) xs ys\n",
            "@[simp] def aF32VecScaleTyped (xs : List Float) (s : Float) : List Float :=\n",
            "  let s32 := s.toFloat32\n",
            "  xs.map (fun a => (a.toFloat32 * s32).toFloat)\n",
            "@[simp] theorem aF32VecLenTyped_scale (xs : List Float) (s : Float) :\n",
            "    aF32VecLenTyped (aF32VecScaleTyped xs s) = aF32VecLenTyped xs := by\n",
            "  simp [aF32VecLenTyped, aF32VecScaleTyped]\n",
            "@[simp] def aF32VecDotTyped (xs ys : List Float) : Float :=\n",
            "  List.foldl (fun acc p => acc + (p.1.toFloat32.toFloat * p.2.toFloat32.toFloat)) 0.0 (xs.zip ys)\n",
            "@[simp] def aF32VecSumTyped (xs : List Float) : Float :=\n",
            "  xs.foldl (fun acc x => acc + x.toFloat32.toFloat) 0.0\n",
            "@[simp] def aAppend : AVal -> AVal -> AVal | AVal.pair h t, b => AVal.pair h (aAppend t b) | _, b => b\n",
            "@[simp] def aRevAcc : AVal -> AVal -> AVal | AVal.pair h t, acc => aRevAcc t (AVal.pair h acc) | _, acc => acc\n",
            "@[simp] def aReverse (xs : AVal) : AVal := aRevAcc xs AVal.nil\n",
            "@[simp] def aLenAcc : AVal -> Int -> Int | AVal.pair _ t, n => aLenAcc t (n + 1) | _, n => n\n",
            "-- runtime `length`: pair chain length; vector element count; string byte count; 0 for every other value (incl. typed vectors, maps, atoms)\n",
            "@[simp] def aLength : AVal -> AVal | AVal.vec xs => AVal.int xs.length | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | xs => AVal.int (aLenAcc xs 0)\n",
            "@[simp] def aNthNat : Nat -> AVal -> AVal\n",
            "  | 0, AVal.pair h _ => h\n",
            "  | n + 1, AVal.pair _ t => aNthNat n t\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aNth : AVal -> AVal -> AVal\n",
            "  | AVal.int i, xs => if i < 0 then AVal.nil else aNthNat i.toNat xs\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aAssocList (k : AVal) : AVal -> AVal\n",
            "  | AVal.pair (AVal.pair k' v') rest => if aKeyEq k k' then AVal.pair k' v' else aAssocList k rest\n",
            "  | AVal.pair _ rest => aAssocList k rest\n",
            "  | _ => AVal.nil\n",
            "@[simp] def aAssoc (k xs : AVal) : AVal :=\n",
            "  if aHasNaN k then aUnmodelled \"assoc-nan\" (AVal.pair k xs) else aAssocList k xs\n",
            "@[simp] def aMemberList (x : AVal) : AVal -> AVal\n",
            "  | AVal.pair h t => if aKeyEq x h then AVal.pair h t else aMemberList x t\n",
            "  | _ => AVal.nil\n",
            "@[simp] def aMember (x xs : AVal) : AVal :=\n",
            "  if aHasNaN x then aUnmodelled \"member-nan\" (AVal.pair x xs) else aMemberList x xs\n",
            "@[simp] def aStrLen : AVal -> AVal | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | _ => AVal.err \"not-str\"\n",
            "@[simp] def aStrAppend : AVal -> AVal -> AVal | AVal.str a, AVal.str b => AVal.str (a ++ b) | _, _ => AVal.err \"not-str\"\n",
            "-- Runtime interns symbols from strings with ASCII-only case folding (A-Z -> a-z; bytes >= 0x80 untouched).\n",
            "@[simp] def aFoldSym (s : String) : String := String.ofList (s.toList.map Char.toLower)\n",
            "@[simp] def aSymToStr : AVal -> AVal | AVal.sym s => AVal.str s | AVal.nil => AVal.str \"nil\" | _ => AVal.err \"not-sym\"\n",
            "@[simp] def aStrToSym : AVal -> AVal | AVal.str s => AVal.sym (aFoldSym s) | _ => AVal.err \"not-str\"\n",
            "@[simp] def aNumToStr : AVal -> AVal\n",
            "  | AVal.int n => AVal.str (toString n)\n",
            "  | AVal.float b => aUnmodelled \"number-to-string-float\" (AVal.float b)\n",
            "  | _ => AVal.err \"not-num\"\n",
            "@[simp] def aSubstring : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.str s, AVal.int i, AVal.int j =>\n",
            "    let bs := s.toUTF8\n",
            "    let n := Int.ofNat bs.size\n",
            "    let s0 := if i < 0 then i + n else i\n",
            "    let s1 := if s0 < 0 then 0 else if s0 > n then n else s0\n",
            "    let e0 := if j < 0 then j + n else j\n",
            "    let e1 := if e0 < 0 then 0 else if e0 > n then n else e0\n",
            "    if e1 <= s1 then AVal.str \"\"\n",
            "    else match String.fromUTF8? (bs.extract s1.toNat e1.toNat) with\n",
            "      | some r => AVal.str r\n",
            "      | none => aUnmodelled \"non-utf8-sub\" (AVal.pair (AVal.str s) (AVal.pair (AVal.int i) (AVal.int j)))\n",
            "  | _, _, _ => AVal.nil\n",
            "@[simp] def aCharCodeAt : AVal -> AVal -> AVal\n",
            "  | AVal.str s, AVal.int i =>\n",
            "    let bs := s.toUTF8\n",
            "    let ridx := if i < 0 then i + Int.ofNat bs.size else i\n",
            "    if ridx < 0 then AVal.nil\n",
            "    else if h : ridx.toNat < bs.size then AVal.int (Int.ofNat (bs.get ridx.toNat h).toNat)\n",
            "    else AVal.nil\n",
            "  | _, _ => AVal.nil\n",
            "@[simp] def aLen : AVal -> AVal\n",
            "  | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize)\n",
            "  | AVal.vec xs => AVal.int xs.length\n",
            "  | AVal.i64vec xs => AVal.int xs.length\n",
            "  | AVal.f64vec xs => AVal.int xs.length\n",
            "  | AVal.f32vec xs => AVal.int xs.length\n",
            "  | AVal.i32vec xs => AVal.int xs.length\n",
            "  | AVal.u8vec xs => AVal.int xs.length\n",
            "  | AVal.map kvs => AVal.int kvs.length\n",
            "  | AVal.pair h t => AVal.int (aLenAcc (AVal.pair h t) 0)\n",
            "  | AVal.nil => AVal.int 0\n",
            "  | _ => AVal.err \"type\"\n",
            "@[simp] def aAt : AVal -> AVal -> AVal\n",
            "  | AVal.vec xs, AVal.int i => aVecRef (AVal.vec xs) (AVal.int i)\n",
            "  | AVal.i64vec xs, AVal.int i => aI64VecRef (AVal.i64vec xs) (AVal.int i)\n",
            "  | AVal.f64vec xs, AVal.int i => aF64VecRef (AVal.f64vec xs) (AVal.int i)\n",
            "  | AVal.f32vec xs, AVal.int i => aF32VecRef (AVal.f32vec xs) (AVal.int i)\n",
            "  | AVal.i32vec xs, AVal.int i => aI32VecRef (AVal.i32vec xs) (AVal.int i)\n",
            "  | AVal.u8vec xs, AVal.int i => aU8VecRef (AVal.u8vec xs) (AVal.int i)\n",
            "  | AVal.str s, AVal.int i => aCharCodeAt (AVal.str s) (AVal.int i)\n",
            "  | AVal.pair h t, AVal.int i => aNth (AVal.int i) (AVal.pair h t)\n",
            "  | AVal.nil, AVal.int _ => AVal.nil\n",
            "-- Map indexing differs across runtimes. Preserve both operands in the opaque result.\n",
            "  | AVal.map kvs, k => aUnmodelled \"at-map\" (AVal.pair (AVal.map kvs) k)\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aPut : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.map kvs, k, v => aMapPut (AVal.map kvs) k v\n",
            "  | AVal.vec xs, AVal.int i, v => aVecSet (AVal.vec xs) (AVal.int i) v\n",
            "  | AVal.i64vec xs, AVal.int i, v => aI64VecSet (AVal.i64vec xs) (AVal.int i) v\n",
            "  | AVal.f64vec xs, AVal.int i, v => aF64VecSet (AVal.f64vec xs) (AVal.int i) v\n",
            "  | AVal.f32vec xs, AVal.int i, v => aF32VecSet (AVal.f32vec xs) (AVal.int i) v\n",
            "  | AVal.i32vec xs, AVal.int i, v => aI32VecSet (AVal.i32vec xs) (AVal.int i) v\n",
            "  | AVal.u8vec xs, AVal.int i, v => aU8VecSet (AVal.u8vec xs) (AVal.int i) v\n",
            "  | _, k, v => AVal.map [(k, v)]\n",
            "-- Runtime printer (str of compound values). Escapes only \\t \\n \\r \" \\ inside strings; (quote x) prints as 'x;\n",
            "-- vectors nested deeper than 256 print as \"...\"; typed vectors / maps print as #<kind:N>.\n",
            "@[simp] def aEscList : List Char -> List Char\n",
            "  | [] => []\n",
            "  | c :: t => (if c = '\\n' then ['\\\\', 'n'] else if c = '\\t' then ['\\\\', 't'] else if c = '\\r' then ['\\\\', 'r'] else if c = '\"' then ['\\\\', '\"'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aEscList t\n",
            "@[simp] def aIsQuoteSym : AVal -> Bool | AVal.sym s => decide (s = \"quote\") | _ => false\n",
            "-- Symbols print as their name unless the plain name would not read back (empty, nil, integer-like, \".\", leading #, or any of whitespace ( ) ; ' \" ` , | \\): then |name| with | and \\ escaped.\n",
            "@[simp] def aSymBadChar (c : Char) : Bool := c = ' ' || c = '\\t' || c = '\\n' || c = '\\r' || c = '(' || c = ')' || c = ';' || c = '\\'' || c = '\"' || c = '`' || c = ',' || c = '|' || c = '\\\\'\n",
            "@[simp] def aAllDigits : List Char -> Bool\n",
            "  | [] => true\n",
            "  | c :: t => decide ('0' ≤ c) && decide (c ≤ '9') && aAllDigits t\n",
            "@[simp] def aIntLike : List Char -> Bool\n",
            "  | [] => false\n",
            "  | c :: t => if c = '-' then (!t.isEmpty && aAllDigits t) else aAllDigits (c :: t)\n",
            "-- f64-literal-like names ([+-]? D+ (. D+)? ([eE] [+-]? D+)? with a fraction or exponent) also print as |name|: the readers turn them into floats.\n",
            "@[simp] def aSpanDig : List Char -> Nat × List Char\n",
            "  | [] => (0, [])\n",
            "  | c :: t => if decide ('0' ≤ c) && decide (c ≤ '9') then ((aSpanDig t).1 + 1, (aSpanDig t).2) else (0, c :: t)\n",
            "@[simp] def aSkipSign : List Char -> List Char\n",
            "  | [] => []\n",
            "  | c :: t => if c = '-' || c = '+' then t else c :: t\n",
            "@[simp] def aFloatTail (hasFrac : Bool) : List Char -> Bool\n",
            "  | [] => hasFrac\n",
            "  | c :: t => if c = 'e' || c = 'E' then (decide (0 < (aSpanDig (aSkipSign t)).1) && (aSpanDig (aSkipSign t)).2.isEmpty) else false\n",
            "@[simp] def aFloatFrac : List Char -> Bool\n",
            "  | '.' :: t => decide (0 < (aSpanDig t).1) && aFloatTail true (aSpanDig t).2\n",
            "  | l => aFloatTail false l\n",
            "@[simp] def aFloatLike (l : List Char) : Bool := decide (0 < (aSpanDig (aSkipSign l)).1) && aFloatFrac (aSpanDig (aSkipSign l)).2\n",
            "@[simp] def aSymNeedsBar (s : String) : Bool := s.isEmpty || decide (s = \"nil\") || decide (s = \".\") || decide (s.toList.head? = some '#') || aIntLike s.toList || aFloatLike s.toList || s.toList.any aSymBadChar\n",
            "@[simp] def aBarEsc : List Char -> List Char\n",
            "  | [] => []\n",
            "  | c :: t => (if c = '|' then ['\\\\', '|'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aBarEsc t\n",
            "@[simp] def aSymRepr (s : String) : String := if aSymNeedsBar s then \"|\" ++ String.ofList (aBarEsc s.toList) ++ \"|\" else s\n",
            "mutual\n",
            "@[simp] def aHasUnprintable : AVal -> Bool\n",
            "  | .float _ => true\n",
            "  | .err _ => true\n",
            "  | .pair a b => aHasUnprintable a || aHasUnprintable b\n",
            "  | .vec xs => aHasUnprintableList xs\n",
            "  | _ => false\n",
            "@[simp] def aHasUnprintableList : List AVal -> Bool\n",
            "  | [] => false\n",
            "  | x :: xs => aHasUnprintable x || aHasUnprintableList xs\n",
            "end\n",
            "mutual\n",
            "@[simp] def aPrint : AVal -> Nat -> String\n",
            "  | .nil, _ => \"nil\"\n",
            "  | .int n, _ => toString n\n",
            "  | .float _, _ => \"#<float>\"\n",
            "  | .str s, _ => \"\\\"\" ++ String.ofList (aEscList s.toList) ++ \"\\\"\"\n",
            "  | .sym s, _ => aSymRepr s\n",
            "  | .pair (.sym \"quote\") (.pair x .nil), d => \"'\" ++ aPrint x d\n",
            "  | .pair h t, d => \"(\" ++ aPrint h d ++ aPrintTail t d ++ \")\"\n",
            "  | .vec xs, d => if d >= 256 then \"...\" else \"#(\" ++ aPrintItems xs (d + 1) ++ \")\"\n",
            "  | .i64vec xs, _ => \"#<i64-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .f64vec xs, _ => \"#<f64-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .f32vec xs, _ => \"#<f32-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .i32vec xs, _ => \"#<i32-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .u8vec xs, _ => \"#<u8-vec:\" ++ toString xs.length ++ \">\"\n",
            "  | .map kvs, _ => \"#<map:\" ++ toString kvs.length ++ \">\"\n",
            "  | .err _, _ => \"#<err>\"\n",
            "@[simp] def aPrintTail : AVal -> Nat -> String\n",
            "  | .nil, _ => \"\"\n",
            "  | .pair h t, d => \" \" ++ aPrint h d ++ aPrintTail t d\n",
            "  | x, d => \" . \" ++ aPrint x d\n",
            "@[simp] def aPrintItems : List AVal -> Nat -> String\n",
            "  | [], _ => \"\"\n",
            "  | x :: xs, d => aPrint x d ++ aPrintItemsTail xs d\n",
            "@[simp] def aPrintItemsTail : List AVal -> Nat -> String\n",
            "  | [], _ => \"\"\n",
            "  | x :: xs, d => \" \" ++ aPrint x d ++ aPrintItemsTail xs d\n",
            "end\n",
            "@[simp] def aStr : AVal -> AVal\n",
            "  | AVal.str s => AVal.str s\n",
            "  | AVal.sym s => AVal.str s\n",
            "  | AVal.int n => AVal.str (toString n)\n",
            "  | AVal.nil => AVal.str \"nil\"\n",
            "  | v => if aHasUnprintable v then aUnmodelled \"str\" v else AVal.str (aPrint v 0)\n",
            "@[simp] def aSym : AVal -> AVal\n",
            "  | AVal.sym s => AVal.sym s\n",
            "  | AVal.str s => AVal.sym (aFoldSym s)\n",
            "  | _ => AVal.err \"type\"\n",
            "-- Runtime integer parse (int / string-to-number on strings): skip leading ASCII blanks (9 10 13 32 only),\n",
            "-- optional single '+'/'-', then the maximal run of ASCII digits (value 0 if none); trailing text ignored; arbitrary precision.\n",
            "@[simp] def aSkipWs : List Char -> List Char\n",
            "  | c :: t => if c = ' ' || c = '\\n' || c = '\\r' || c = '\\t' then aSkipWs t else c :: t\n",
            "  | [] => []\n",
            "@[simp] def aDigitsAcc : List Char -> Int -> Int\n",
            "  | c :: t, acc => if 48 <= c.toNat && c.toNat <= 57 then aDigitsAcc t (acc * 10 + Int.ofNat (c.toNat - 48)) else acc\n",
            "  | [], acc => acc\n",
            "@[simp] def aParseIntChars : List Char -> Int\n",
            "  | '-' :: t => - aDigitsAcc t 0\n",
            "  | '+' :: t => aDigitsAcc t 0\n",
            "  | t => aDigitsAcc t 0\n",
            "@[simp] def aInt : AVal -> AVal\n",
            "  | AVal.int n => AVal.int n\n",
            "  | AVal.str s => AVal.int (aParseIntChars (aSkipWs s.toList))\n",
            "  | AVal.float b => aUnmodelled \"int-float\" (AVal.float b)\n",
            "  | _ => AVal.err \"not-num\"\n",
            "\n"
        ]
    )

# Alien's Minimal Formal Core Prelude (pure Lean 4 Init only, ZERO Mathlib, ZERO sorry, exact DecidableEq)
def xal_emit_prelude(mod_name):
    return bytes_concat(
        [
            "-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
            "namespace ",
            mod_name,
            "\n\n",
            xal_emit_prelude_body()
        ]
    )

# Returns the space-separated export list of all 239 AlienPrelude declarations re-exported into each self-test namespace.
def xal_emit_prelude_exports():
    return bytes_concat(
        [
            "AVal decAVal decAValList decAValPairs aUnmodelled aUtdInt aTrue aBool aTruth aIsErr aTruth_aBool ",
            "aAdd aSub aMul aDiv aMod aFxModVal aFxHalf aIsFix aFxWrap aFxAddInt ",
            "aFxSubInt aFxMulInt aFxDivInt aFxModInt aFxAndInt aFxOrInt aFxXorInt aFxShlInt aFxShrInt aFxAdd ",
            "aFxSub aFxMul aFxDiv aFxMod aFxAnd aFxOr aFxXor aFxShl aFxShr aFxShlLit ",
            "aFxShrLit aLt aGt aLe aGe aNumEq aFxLt aFxGt aFxLe aFxGe ",
            "aFxEq aEq aPairListAny aPairListAll aF64ListEq aF32ListEq aValEq aValListEq aMapFwdEq aMapMemEq ",
            "aF64IsNaN aF32IsNaN aF64ListHasNaN aF32ListHasNaN aHasNaN aHasNaNList aHasNaNPairs aEqual aCaseHit aCons ",
            "aCar aListHeadOr aCdr aCadr aCddr aCaar aCdar aList aNull aNot ",
            "aPairp aNumP aSymP aStrP aVecP aI64VecP aF64VecP aF32VecP aI32VecP aU8VecP ",
            "aMapP aKeyEq aMapEmpty aMapGetList aMapGet aMapGetOrList aMapGetOr aMapRemoveList aMapPut aMapHasList ",
            "aMapHas aMapDel aMapLen aKeysDisjoint aMapGetList_remove_ne aMapGetOrList_remove_ne aMapHasList_remove_ne aVecRaw aVecRef aVecGetOr ",
            "aVecSet aVecLen aIn61 aIn64 aGuard aRet61 aI64VecMake aPairListToInts aI64VecFromList aI64VecLen ",
            "aI64VecRef aI64VecSet aSumInts aI64VecSum aI64VecLenTyped aI64VecMakeTyped aI64VecRefTyped aI64VecSetTyped aI64VecLenTyped_set aValToFloat ",
            "aValToF64Bits aF64VecRef aF64VecSet aIntToF32Bits aIntToF32Float aValToF32Bits aI32Wrap aU8Wrap aF32VecMake aPairListToF32Bits ",
            "aF32VecFromList aF32VecLen aF32VecRef aF32VecSet aF32VecAdd aF32VecScale aF32VecDot aF32VecSum aI32VecMake aPairListToI32s ",
            "aI32VecFromList aI32VecLen aI32VecRef aI32VecSet aI32VecAdd aI32VecDot aI32VecSum aU8VecMake aPairListToU8s aU8VecFromList ",
            "aU8VecLen aU8VecRef aU8VecSet aU8FindList aU8VecFind aU8VecSum aI32VecLenTyped aI32VecMakeTyped aI32VecRefTyped aI32VecSetTyped ",
            "aI32VecAddTyped aI32VecDotTyped aI32VecSumTyped aI32VecLenTyped_set aU8VecLenTyped aU8VecMakeTyped aU8VecRefTyped aU8VecSetTyped aU8VecLenTyped_set aU8VecFindTyped ",
            "aF32Cast aF32VecLenTyped aF32VecMakeTyped aF32VecRefTyped aF32VecSetTyped aF32VecLenTyped_set aF32VecAddTyped aF32VecScaleTyped aF32VecLenTyped_scale aF32VecDotTyped ",
            "aF32VecSumTyped aAppend aRevAcc aReverse aLenAcc aLength aNthNat aNth aAssocList aAssoc ",
            "aMemberList aMember aStrLen aStrAppend aFoldSym aSymToStr aStrToSym aNumToStr aSubstring aCharCodeAt ",
            "aLen aAt aPut aEscList aIsQuoteSym aSymBadChar aAllDigits aIntLike aSpanDig aSkipSign ",
            "aFloatTail aFloatFrac aFloatLike aSymNeedsBar aBarEsc aSymRepr aHasUnprintable aHasUnprintableList aPrint aPrintTail ",
            "aPrintItems aPrintItemsTail aStr aSym aSkipWs aDigitsAcc aParseIntChars aInt"
        ]
    )

# Emits a self-test header importing the precompiled AlienPrelude .olean and re-exporting all prelude names into mod-name.
def xal_emit_prelude_import(mod_name):
    return bytes_concat(
        [
            "-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
            "import AlienPrelude\n\n",
            "namespace ",
            mod_name,
            "\n\n",
            "set_option linter.unusedVariables false\n\n",
            "open AlienPrelude\n",
            "export AlienPrelude (",
            xal_emit_prelude_exports(),
            ")\n",
            "namespace AVal\n",
            "export AlienPrelude.AVal (nil int float str sym pair vec i64vec f64vec f32vec i32vec u8vec map err)\n",
            "end AVal\n\n"
        ]
    )

# Extracts the struct-declaration map from the translator's 4-slot type environment vector.
def xal_tenv_smap(tenv):
    if (tenv is None):
        return None
    else:
        return al_at(tenv, 0)

# Extracts the `data` ADT declaration map from the translator's type environment vector.
def xal_tenv_dmap(tenv):
    if (tenv is None):
        return None
    else:
        return al_at(tenv, 1)

# Extracts the constructor-variant lookup map from the translator's type environment vector.
def xal_tenv_vmap(tenv):
    if (tenv is None):
        return None
    else:
        return al_at(tenv, 2)

# Extracts the typed struct-operation dispatch map from the translator's type environment vector.
def xal_tenv_sop(tenv):
    if (tenv is None):
        return None
    else:
        return al_at(tenv, 3)

# Emits a list of quoted S-expression elements as Lean `AVal` datum expressions.
def xal_emit_datum_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xal_emit_datum_list(tail(xs), cons(xal_emit_datum(head(xs)), acc))

# Translates a quoted Alien datum (scalar, symbol, vector literal, or pair tree) into a Lean `AVal` literal.
def xal_emit_datum(d):
    if (d is None):
        return "AVal.nil"
    elif al_eq(d, True):
        return "aTrue"
    elif numberp(d):
        return ("(AVal.int " + xal_lean_int(d) + ")")
    elif stringp(d):
        return ("(AVal.str " + xal_lean_str(d) + ")")
    elif symbolp(d):
        return ("(AVal.sym " + xal_lean_str(str(d)) + ")")
    elif vecp(d):
        return ("(AVal.vec [" + xal_join(xal_emit_datum_list(xal_vec_to_list(d), None), ", ") + "])")
    elif (pairp(d) and al_eq(head(d), sym("__xa_vec_lit")) and al_truthy(xal_proper_list_p(tail(d)))):
        return ("(AVal.vec [" + xal_join(xal_emit_datum_list(tail(d), None), ", ") + "])")
    elif pairp(d):
        return ("(AVal.pair " + xal_emit_datum(head(d)) + " " + xal_emit_datum(tail(d)) + ")")
    else:
        return "AVal.nil"

# Translates a list of argument expressions into Lean `AVal` expressions in source order.
def xal_emit_expr_list(xs, nf, int_vars, tenv, bvars, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xal_emit_expr_list(tail(xs), nf, int_vars, tenv, bvars, cons(xal_emit_expr(head(xs), nf, int_vars, tenv, bvars), acc))

# Left-folds a binary Lean function name over emitted argument strings for variadic operators.
def xal_fold_left(op, items, acc):
    if (items is None):
        return acc
    else:
        return xal_fold_left(op, tail(items), ("(" + op + " " + acc + " " + head(items) + ")"))

# Right-folds a binary Lean function name (such as `aAppend`) over a reversed argument list.
def xal_fold_right_rev(op, ritems, acc):
    if (ritems is None):
        return acc
    else:
        return xal_fold_right_rev(op, tail(ritems), ("(" + op + " " + head(ritems) + " " + acc + ")"))

# Emits sequential `progn`/`with-arena` expressions via chained Lean `let _ := ...;` bindings.
def xal_emit_progn(exprs, nf, int_vars, tenv, bvars):
    if (exprs is None):
        return "AVal.nil"
    elif (tail(exprs) is None):
        return xal_emit_expr(head(exprs), nf, int_vars, tenv, bvars)
    else:
        return ("(let _ := " + xal_emit_expr(head(exprs), nf, int_vars, tenv, bvars) + "; " + xal_emit_progn(tail(exprs), nf, int_vars, tenv, bvars) + ")")

# Emits short-circuiting `and` using `aTruth`, returning the final value or `AVal.nil`.
def xal_emit_and(args, nf, int_vars, tenv, bvars):
    if (args is None):
        return "aTrue"
    elif (tail(args) is None):
        return xal_emit_expr(head(args), nf, int_vars, tenv, bvars)
    else:
        return ("(if aTruth " + xal_emit_expr(head(args), nf, int_vars, tenv, bvars) + " then " + xal_emit_and(tail(args), nf, int_vars, tenv, bvars) + " else AVal.nil)")

# Emits short-circuiting `or`, binding each test to `__xal_or` so truthy operands evaluate once.
def xal_emit_or(args, nf, int_vars, tenv, bvars):
    if (args is None):
        return "AVal.nil"
    elif (tail(args) is None):
        return xal_emit_expr(head(args), nf, int_vars, tenv, bvars)
    else:
        return ("(let __xal_or := " + xal_emit_expr(head(args), nf, int_vars, tenv, bvars) + "; if aTruth __xal_or then __xal_or else " + xal_emit_or(tail(args), nf, int_vars, tenv, bvars) + ")")

# Recognizes an unshadowed `t` cond clause as an unconditional fallback branch.
def xal_emit_cond_default_p(test, int_vars, tenv, bvars):
    return (
        al_eq(test, True) and
        (
            al_bool((not al_truthy(member(test, bvars)))) and
            al_bool((not al_truthy(member(test, int_vars))))
        )
    )

# Translates `cond` clauses into nested Lean `if aTruth ... then ... else ...` expressions.
def xal_emit_cond(clauses, nf, int_vars, tenv, bvars):
    if (clauses is None):
        return "AVal.nil"
    else:
        cl = head(clauses)
        test = head(cl)
        body = tail(cl)
        is_def = xal_emit_cond_default_p(test, int_vars, tenv, bvars)
        bstr = (("aTrue" if al_truthy(is_def) else xal_emit_expr(test, nf, int_vars, tenv, bvars)) if (body is None) else xal_emit_progn(body, nf, int_vars, tenv, bvars))
        if al_truthy(is_def):
            return bstr
        else:
            return ("(if aTruth " + xal_emit_expr(test, nf, int_vars, tenv, bvars) + " then " + bstr + " else " + xal_emit_cond(tail(clauses), nf, int_vars, tenv, bvars) + ")")

# Validates `case` clauses, rejecting improper key lists and multiple `else`/`t` defaults.
def xal_valid_case_clauses_p(cls, seen_def):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xal_proper_list_p(cl)) and (xal_proper_list_len(cl) >= 2))):
            return None
        else:
            k = head(cl)
            if (al_eq(k, sym("else")) or al_eq(k, True)):
                if al_truthy(seen_def):
                    return None
                else:
                    return xal_valid_case_clauses_p(tail(cls), True)
            elif (pairp(k) and (not al_truthy(xal_proper_list_p(k)))):
                return None
            else:
                return xal_valid_case_clauses_p(tail(cls), seen_def)

# Runtime `case` key semantics (observed): an atom key is one alternative, a list key is a set of
# alternatives (each compared with `equal`), nil / () is the empty set (never matches).
# Collects the alternative datums from a parenthesized `case` key list.
def xal_case_key_list(xs, acc):
    if pairp(xs):
        return xal_case_key_list(tail(xs), cons(head(xs), acc))
    else:
        return reverse(acc)

# Normalizes a `case` clause key into its list of `equal`-matched alternatives (empty for `nil`).
def xal_case_key_alts(key, acc):
    if (key is None):
        return None
    elif pairp(key):
        return xal_case_key_list(key, acc)
    else:
        return [key]

# Emits nested `aCaseHit __xal_sc [...]` checks for `case` arms, short-circuiting on `else`/`t`.
def xal_emit_case_clauses(clauses, nf, int_vars, tenv, bvars):
    if (clauses is None):
        return "AVal.nil"
    else:
        cl = head(clauses)
        key = head(cl)
        body = xal_emit_progn(tail(cl), nf, int_vars, tenv, bvars)
        if (al_eq(key, sym("else")) or al_eq(key, True)):
            return body
        else:
            return ("(if aTruth (aCaseHit __xal_sc [" + xal_join(xal_emit_datum_list(xal_case_key_alts(key, None), None), ", ") + "])" + " then " + body + " else " + xal_emit_case_clauses(tail(clauses), nf, int_vars, tenv, bvars) + ")")

# Rebuilds a reversed `(list p1 p2 ...)` pattern into nested `(cons p1 (cons p2 nil))` patterns.
def xal_desugar_list_pat_rev(rpats, acc):
    if (rpats is None):
        return acc
    else:
        return xal_desugar_list_pat_rev(tail(rpats), [sym("cons"), head(rpats), acc])

# Desugars a `match` `(list ...)` pattern into nested `cons` patterns ending in `nil`.
def xal_desugar_list_pat(pats):
    return xal_desugar_list_pat_rev(reverse(pats), None)

# Accumulates element-wise `aVecRef` pattern-match conditions across vector/struct/variant fields.
def xal_aval_pat_vec_conds(pats, sv, idx, vmap, smap, acc):
    if (pats is None):
        return acc
    else:
        acc1 = xal_aval_pat_conds(head(pats), ("(aVecRef " + sv + " (AVal.int " + str(idx) + "))"), vmap, smap, acc)
        return xal_aval_pat_vec_conds(tail(pats), sv, al_wrap((idx + 1)), vmap, smap, acc1)

# Disjunctively combines per-alternative Lean boolean predicates for an `(or ...)` match pattern.
def xal_aval_or_conds(alts, sv, vmap, smap, acc):
    if (alts is None):
        return reverse(acc)
    else:
        cs = reverse(xal_aval_pat_conds(head(alts), sv, vmap, smap, None))
        cstr = ("true" if (cs is None) else ("(" + xal_join(cs, " && ") + ")"))
        return xal_aval_or_conds(tail(alts), sv, vmap, smap, cons(cstr, acc))

# Compiles an Alien `match` pattern into Lean `Bool` predicates over the scrutinee (using `aVecRaw` for ADT tags).
def xal_aval_pat_conds(pat, sv, vmap, smap, acc):
    if (pat is None):
        return cons(("decide (" + sv + " = AVal.nil)"), acc)
    elif al_eq(pat, True):
        return cons(("decide (" + sv + " = aTrue)"), acc)
    elif (numberp(pat) or stringp(pat)):
        return cons(("decide (" + sv + " = " + xal_emit_datum(pat) + ")"), acc)
    elif symbolp(pat):
        if al_eq(pat, sym("_")):
            return acc
        elif ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
            vi = vmap.get(pat)
            tag = xal_data_tag(al_at(vi, 0), al_at(vi, 1))
            c0 = ("aTruth (aVecP " + sv + ")")
            c1 = ("decide (aVecLen " + sv + " = AVal.int 1)")
            c2 = ("decide (aVecRaw " + sv + " (AVal.int 0) = AVal.err " + xal_lean_str(tag) + ")")
            return cons(c2, cons(c1, cons(c0, acc)))
        else:
            return acc
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        args = tail(pat)
        if (al_eq(hd, sym("quote")) and al_num_eq(xal_proper_list_len(args), 1)):
            return cons(("decide (" + sv + " = " + xal_emit_datum(head(args)) + ")"), acc)
        elif al_eq(hd, sym("or")):
            if (args is None):
                return cons("false", acc)
            else:
                aconds = xal_aval_or_conds(args, sv, vmap, smap, None)
                return cons(("(" + xal_join(aconds, " || ") + ")"), acc)
        elif al_eq(hd, sym("list")):
            return xal_aval_pat_conds(xal_desugar_list_pat(args), sv, vmap, smap, acc)
        elif (al_eq(hd, sym("cons")) and al_num_eq(xal_proper_list_len(args), 2)):
            __th_1 = acc
            __th_2 = cons(("aTruth (aPairp " + sv + ")"), __th_1)
            __th_3 = xal_aval_pat_conds(nth(0, args), ("(aCar " + sv + ")"), vmap, smap, __th_2)
            return xal_aval_pat_conds(nth(1, args), ("(aCdr " + sv + ")"), vmap, smap, __th_3)
        elif al_eq(hd, sym("vec")):
            k = xal_proper_list_len(args)
            acc1 = cons(
                ("decide (aVecLen " + sv + " = AVal.int " + str(k) + ")"),
                cons(("aTruth (aVecP " + sv + ")"), acc)
            )
            return xal_aval_pat_vec_conds(args, sv, 0, vmap, smap, acc1)
        elif ((not (vmap is None)) and (hd in vmap)):
            vi = vmap.get(hd)
            k = xal_proper_list_len(al_at(vi, 2))
            if (not al_num_eq(xal_proper_list_len(args), k)):
                return cons("false", acc)
            else:
                tag = xal_data_tag(al_at(vi, 0), al_at(vi, 1))
                c0 = ("aTruth (aVecP " + sv + ")")
                c1 = ("decide (aVecLen " + sv + " = AVal.int " + str(al_wrap((k + 1))) + ")")
                c2 = ("decide (aVecRaw " + sv + " (AVal.int 0) = AVal.err " + xal_lean_str(tag) + ")")
                return xal_aval_pat_vec_conds(args, sv, 1, vmap, smap, cons(c2, cons(c1, cons(c0, acc))))
        elif ((not (smap is None)) and (hd in smap)):
            sr = smap.get(hd)
            k = xal_proper_list_len(al_at(sr, 1))
            if (not al_num_eq(xal_proper_list_len(args), k)):
                return cons("false", acc)
            else:
                tag = ("__struct_" + str(hd))
                c0 = ("aTruth (aVecP " + sv + ")")
                c1 = ("decide (aVecLen " + sv + " = AVal.int " + str(al_wrap((k + 1))) + ")")
                c2 = ("decide (aVecRef " + sv + " (AVal.int 0) = AVal.sym " + xal_lean_str(tag) + ")")
                return xal_aval_pat_vec_conds(args, sv, 1, vmap, smap, cons(c2, cons(c1, cons(c0, acc))))
        else:
            return cons("false", acc)
    else:
        return cons("false", acc)

# Accumulates `aVecRef` field bindings for sub-patterns of a vector, struct, or data-variant pattern.
def xal_aval_pat_vec_binds(pats, sv, idx, vmap, smap, bnds, bvs):
    if (pats is None):
        return cons(bnds, bvs)
    else:
        res = xal_aval_pat_binds(head(pats), ("(aVecRef " + sv + " (AVal.int " + str(idx) + "))"), vmap, smap, bnds, bvs)
        return xal_aval_pat_vec_binds(tail(pats), sv, al_wrap((idx + 1)), vmap, smap, head(res), tail(res))

# Extracts Lean `(var . scrutinee-projection)` bindings introduced by a `match` pattern (an `else` left after
# `xal-mnorm-pat` binds like any variable).
def xal_aval_pat_binds(pat, sv, vmap, smap, bnds, bvs):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return cons(bnds, bvs)
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or
            ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return cons(bnds, bvs)
        else:
            return cons(cons(cons(xal_lean_var(pat), sv), bnds), cons(pat, bvs))
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        args = tail(pat)
        if al_eq(hd, sym("quote")):
            return cons(bnds, bvs)
        elif al_eq(hd, sym("list")):
            return xal_aval_pat_binds(xal_desugar_list_pat(args), sv, vmap, smap, bnds, bvs)
        elif (al_eq(hd, sym("cons")) and al_num_eq(xal_proper_list_len(args), 2)):
            r1 = xal_aval_pat_binds(nth(0, args), ("(aCar " + sv + ")"), vmap, smap, bnds, bvs)
            return xal_aval_pat_binds(nth(1, args), ("(aCdr " + sv + ")"), vmap, smap, head(r1), tail(r1))
        elif al_eq(hd, sym("vec")):
            return xal_aval_pat_vec_binds(args, sv, 0, vmap, smap, bnds, bvs)
        elif (((not (vmap is None)) and (hd in vmap)) or ((not (smap is None)) and (hd in smap))):
            return xal_aval_pat_vec_binds(args, sv, 1, vmap, smap, bnds, bvs)
        else:
            return cons(bnds, bvs)
    else:
        return cons(bnds, bvs)

# Wraps an emitted match arm body in nested Lean `let` bindings for all pattern variables.
def xal_aval_wrap_binds_rev(rbnds, bstr):
    if (rbnds is None):
        return bstr
    else:
        b = head(rbnds)
        return xal_aval_wrap_binds_rev(tail(rbnds), ("(let " + head(b) + " := " + tail(b) + "; " + bstr + ")"))

# Reports whether any sub-pattern in an `(or ...)` list matches a declared `data` ADT constructor.
def xal_pat_list_has_adt_p(pats, vmap):
    if (pats is None):
        return None
    elif al_truthy(xal_pat_has_adt_p(head(pats), vmap)):
        return True
    else:
        return xal_pat_list_has_adt_p(tail(pats), vmap)

# Checks whether a single pattern references a `data` variant constructor (including inside `or`).
def xal_pat_has_adt_p(pat, vmap):
    if (symbolp(pat) and
        (not al_eq(pat, True)) and
        (not al_eq(pat, sym("else"))) and
        (not al_eq(pat, sym("_"))) and
        (pat in vmap)):
        return True
    elif (pairp(pat) and
        symbolp(head(pat)) and
        al_truthy(xaln_tag_p(pat, sym("or"))) and
        al_truthy(xal_proper_list_p(pat))):
        return xal_pat_list_has_adt_p(tail(pat), vmap)
    elif (pairp(pat) and symbolp(head(pat)) and (head(pat) in vmap)):
        return True
    else:
        return None

# Detects ADT matches so a bare `t` arm acts as a wildcard fallback matching compiler semantics.
def xal_match_has_adt_p(clauses, vmap):
    if ((clauses is None) or (vmap is None)):
        return None
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return xal_match_has_adt_p(tail(clauses), vmap)
        elif al_truthy(xal_pat_has_adt_p(head(cl), vmap)):
            return True
        else:
            return xal_match_has_adt_p(tail(clauses), vmap)

# Recognizes a bare `t` alternative of an `(or ...)` pattern: a literal `t`, never an ADT wildcard (an `else`
# alternative is an ordinary binder).
def xal_pat_or_lit_t_p(pat):
    return al_eq(pat, True)

# Tags each match clause with whether it originated from an expanded `(or ...)` pattern.
def xal_tag_match_clauses(clauses, from_or, acc):
    if (clauses is None):
        return reverse(acc)
    else:
        return xal_tag_match_clauses(tail(clauses), from_or, cons([head(clauses), from_or], acc))

# Expands an `(or p1 p2 ...)` arm into individual tagged clauses so `t`/`else` inside `or` stays literal.
def xal_match_expand_or_tagged_rev(ralts, rest_cl, rest):
    if (ralts is None):
        return rest
    else:
        return xal_match_expand_or_tagged_rev(tail(ralts), rest_cl, cons([cons(head(ralts), rest_cl), True], rest))

# Expands reversed `(or ...)` pattern alternatives into separate clauses sharing the same guard and body.
def xal_match_expand_or_clauses_rev(ralts, rest_cl, rest):
    if (ralts is None):
        return rest
    else:
        return xal_match_expand_or_clauses_rev(tail(ralts), rest_cl, cons(cons(head(ralts), rest_cl), rest))

# Expands the reversed alternatives of a GUARDED `(or ...)` clause into tagged items carrying the group marker `grp`
# (`(cons 'grp R)`, R = the clauses after the whole `or` clause), so a failed guard skips every sibling alternative.
def xal_match_expand_or_group_rev(ralts, rest_cl, grp, rest):
    if (ralts is None):
        return rest
    else:
        return xal_match_expand_or_group_rev(tail(ralts), rest_cl, grp, cons([cons(head(ralts), rest_cl), True, grp], rest))

# Group marker of a tagged match item (see xal-match-expand-or-group-rev), or nil for an ordinary clause.
def xal_match_item_grp(item):
    if (vecp(item) and (al_len(item) > 2)):
        return al_at(item, 2)
    else:
        return None

# Flattens nested top-level `(or ...)` alternatives in order, as the runtime does: `(or (or a b) c)` = `(or a b c)`.
def xal_or_pat_flat_alts(pats, acc):
    if (pats is None):
        return reverse(acc)
    elif (pairp(head(pats)) and
        al_truthy(xal_proper_list_p(head(pats))) and
        al_truthy(xaln_tag_p(head(pats), sym("or")))):
        return xal_or_pat_flat_alts(tail(pats), xal_rev_append(xal_or_pat_flat_alts(cdar(pats), None), acc))
    else:
        return xal_or_pat_flat_alts(tail(pats), cons(head(pats), acc))

# Lowers the alternatives of a guarded `(or ...)` clause (F2): a failed pattern tries the next alternative, but the
# guard runs once, for the first matching alternative, and on failure calls `__xal_ofall` (the clauses after the
# whole `or` clause) exactly like the runtime, instead of retrying the guard on later alternatives.
def xal_emit_or_guard_alts(alts, guard, body, nf, int_vars, tenv, bvars):
    if (alts is None):
        return "__xal_ofall ()"
    else:
        pat = head(alts)
        vmap = xal_tenv_vmap(tenv)
        smap = xal_tenv_smap(tenv)
        is_wild = al_eq(pat, sym("_"))
        conds = (None if al_truthy(is_wild) else reverse(xal_aval_pat_conds(pat, "__xal_m", vmap, smap, None)))
        bres = (
            cons(None, None)
            if al_truthy(is_wild)
            else xal_aval_pat_binds(pat, "__xal_m", vmap, smap, None, None)
        )
        new_bvs = xal_append_fast(tail(bres), bvars)
        arm = xal_aval_wrap_binds_rev(head(bres), ("(if aTruth " + xal_emit_expr(guard, nf, int_vars, tenv, new_bvs) + " then " + xal_emit_progn(body, nf, int_vars, tenv, new_bvs) + " else __xal_ofall ())"))
        if (conds is None):
            return arm
        else:
            return ("(if (" + xal_join(conds, " && ") + ") then " + arm + " else " + xal_emit_or_guard_alts(tail(alts), guard, body, nf, int_vars, tenv, bvars) + ")")

# Compiles `match` clauses (including `:when` guards and `or` patterns) into Lean conditionals with fallthrough thunks.
def xal_emit_match_clauses(clauses, nf, int_vars, tenv, bvars, is_adt):
    if (clauses is None):
        return "AVal.nil"
    else:
        item = head(clauses)
        cl = (al_at(item, 0) if vecp(item) else item)
        from_or = (al_at(item, 1) if vecp(item) else None)
        sr = xal_split_match_clause(cl)
        if (al_at(sr, 0) is None):
            return xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt)
        else:
            pat = al_at(sr, 1)
            hasg = al_at(sr, 2)
            guard = al_at(sr, 3)
            body0 = al_at(sr, 4)
            body = ([None] if (body0 is None) else body0)
            if (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and al_truthy(xaln_tag_p(pat, sym("or")))):
                if (tail(pat) is None):
                    return xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt)
                elif al_truthy(hasg):
                    return ("(let __xal_ofall := fun (_ : Unit) => " + xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt) + "; " + xal_emit_or_guard_alts(xal_or_pat_flat_alts(tail(pat), None), guard, body, nf, int_vars, tenv, bvars) + ")")
                else:
                    return xal_emit_match_clauses(xal_match_expand_or_tagged_rev(reverse(tail(pat)), tail(cl), tail(clauses)), nf, int_vars, tenv, bvars, is_adt)
            else:
                vmap = xal_tenv_vmap(tenv)
                smap = xal_tenv_smap(tenv)
                is_wild = (
                    True
                    if al_eq(pat, sym("_"))
                    else ((is_adt if al_eq(pat, True) else None) if (not al_truthy(from_or)) else None)
                )
                conds = (None if al_truthy(is_wild) else reverse(xal_aval_pat_conds(pat, "__xal_m", vmap, smap, None)))
                bres = (
                    cons(None, None)
                    if al_truthy(is_wild)
                    else xal_aval_pat_binds(pat, "__xal_m", vmap, smap, None, None)
                )
                rbnds = head(bres)
                new_bvs = xal_append_fast(tail(bres), bvars)
                raw_bstr = xal_emit_progn(body, nf, int_vars, tenv, new_bvs)
                if al_truthy(hasg):
                    gstr = xal_emit_expr(guard, nf, int_vars, tenv, new_bvs)
                    next_str = xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt)
                    if (conds is None):
                        return xal_aval_wrap_binds_rev(rbnds, ("(if aTruth " + gstr + " then " + raw_bstr + " else " + next_str + ")"))
                    else:
                        return ("(let __xal_fall := fun (_ : Unit) => " + next_str + "; " + "if (" + xal_join(conds, " && ") + ") then " + xal_aval_wrap_binds_rev(rbnds, ("(if aTruth " + gstr + " then " + raw_bstr + " else __xal_fall ())")) + " else __xal_fall ())")
                else:
                    bstr = xal_aval_wrap_binds_rev(rbnds, raw_bstr)
                    if (conds is None):
                        return bstr
                    else:
                        return ("(if (" + xal_join(conds, " && ") + ") then " + bstr + " else " + xal_emit_match_clauses(tail(clauses), nf, int_vars, tenv, bvars, is_adt) + ")")

# Translates a `match` form into Lean, propagating `AVal.err` scrutinees before testing pattern arms.
def xal_emit_match(scrut, clauses, nf, int_vars, tenv, bvars):
    is_adt = xal_match_has_adt_p(clauses, xal_tenv_vmap(tenv))
    return ("(let __xal_m := " + xal_emit_expr(scrut, nf, int_vars, tenv, bvars) + "; if aIsErr __xal_m then __xal_m else " + xal_emit_match_clauses(xal_tag_match_clauses(clauses, None, None), nf, int_vars, tenv, bvars, is_adt) + ")")

# Removes every occurrence of a shadowed symbol from a variable list (such as `int-vars`).
def xal_remove_sym(sym_2, xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xal_remove_sym(sym_2, tail(xs), (acc if al_truthy(xaln_tag_p(xs, sym_2)) else cons(head(xs), acc)))

# Removes a list of newly bound symbols from an outer variable list to preserve lexical shadowing.
def xal_remove_syms(syms, xs):
    if ((syms is None) or (xs is None)):
        return xs
    else:
        return xal_remove_syms(tail(syms), xal_remove_sym(head(syms), xs, None))

# Emits sequential `let*` bindings as nested Lean `let` expressions while tracking shadowed vars.
def xal_emit_let_star(binds, body, nf, int_vars, tenv, bvars):
    if (binds is None):
        return xal_emit_progn(body, nf, int_vars, tenv, bvars)
    else:
        b = head(binds)
        vsym = xal_let_lhs_sym(head(b))
        vname = xal_lean_var(vsym)
        vexpr = xal_emit_expr(head(tail(b)), nf, int_vars, tenv, bvars)
        iv2 = xal_remove_sym(vsym, int_vars, None)
        return ("(let " + vname + " := " + vexpr + "; " + xal_emit_let_star(tail(binds), body, nf, iv2, tenv, cons(vsym, bvars)) + ")")

# Collects encoded Lean local parameter names for a parallel `let` binding header.
def xal_let_param_names(binds, acc):
    if (binds is None):
        return reverse(acc)
    else:
        return xal_let_param_names(tail(binds), cons(xal_lean_var(xal_let_lhs_sym(head(head(binds)))), acc))

# Emits all parallel `let` initializer expressions under the outer lexical environment.
def xal_let_val_exprs(binds, nf, int_vars, tenv, bvars, acc):
    if (binds is None):
        return reverse(acc)
    else:
        return xal_let_val_exprs(tail(binds), nf, int_vars, tenv, bvars, cons(xal_emit_expr(head(tail(head(binds))), nf, int_vars, tenv, bvars), acc))

# Translates parallel `let`/`par-let` as an immediately applied Lean lambda so bindings do not see each other.
def xal_emit_let(binds, body, nf, int_vars, tenv, bvars):
    if (binds is None):
        return xal_emit_progn(body, nf, int_vars, tenv, bvars)
    elif (tail(binds) is None):
        return xal_emit_let_star(binds, body, nf, int_vars, tenv, bvars)
    else:
        pnames = xal_let_param_names(binds, None)
        vexprs = xal_let_val_exprs(binds, nf, int_vars, tenv, bvars, None)
        bns = xal_bind_names(binds, None)
        bvars2 = xal_append_fast(bns, bvars)
        iv2 = xal_remove_syms(bns, int_vars)
        bstr = xal_emit_progn(body, nf, iv2, tenv, bvars2)
        return ("((fun " + xal_join(pnames, " ") + " => " + bstr + ") " + xal_join(vexprs, " ") + ")")

# Emits `__xal_mvN` temporary `let` bindings for each produced value of a `mv-let`/`bind` form.
def xal_emit_mv_tmp_binds(es, idx, acc):
    if (es is None):
        return reverse(acc)
    else:
        return xal_emit_mv_tmp_binds(tail(es), al_wrap((idx + 1)), cons(("let __xal_mv" + str(idx) + " := " + head(es) + "; "), acc))

# Runtime semantics (observed): the first variable gets the producer's first value, the remaining
# variables get the remaining values of a literal (values ...) producer or nil; a producer that is not a
# (values ...) form yields exactly one value.  Extra values are ignored, missing ones are nil.
def xal_emit_mv_vars(vars, idx, nvals, bstr):
    if (vars is None):
        return bstr
    else:
        v = xal_lean_var(head(vars))
        return ("(let " + v + " := " + (("__xal_mv" + str(idx)) if (idx < nvals) else "AVal.nil") + "; " + xal_emit_mv_vars(tail(vars), al_wrap((idx + 1)), nvals, bstr) + ")")

# Translates `mv-let`/`bind`, binding multiple values from a direct `(values ...)` producer or padding with `AVal.nil`.
def xal_emit_mv_let(vars, prod, body, nf, int_vars, tenv, bvars):
    lit_vals = (
        (xal_proper_list_p(prod) if al_truthy(xaln_tag_p(prod, sym("values"))) else None)
        if pairp(prod)
        else None
    )
    pes = (
        xal_emit_expr_list(tail(prod), nf, int_vars, tenv, bvars, None)
        if al_truthy(lit_vals)
        else [xal_emit_expr(prod, nf, int_vars, tenv, bvars)]
    )
    bvars2 = xal_append_fast(vars, bvars)
    iv2 = xal_remove_syms(vars, int_vars)
    bstr = xal_emit_progn(body, nf, iv2, tenv, bvars2)
    nvals = xal_proper_list_len(pes)
    return ("(" + xal_join(xal_emit_mv_tmp_binds(pes, 0, None), "") + xal_emit_mv_vars(vars, 0, nvals, bstr) + ")")

# Folds key-value pairs from a `(map k1 v1 ...)` literal into nested `aMapPut` calls over `aMapEmpty`.
def xal_emit_map_lit(es, acc):
    if (es is None):
        return acc
    elif (tail(es) is None):
        return acc
    else:
        return xal_emit_map_lit(tail(tail(es)), ("(aMapPut " + acc + " " + head(es) + " " + head(tail(es)) + ")"))

# Maps 1-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names.
def xal_builtin_unary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("car")):
        return "aCar"
    elif al_equal(__xar_case_k, sym("cdr")):
        return "aCdr"
    elif al_equal(__xar_case_k, sym("cadr")):
        return "aCadr"
    elif al_equal(__xar_case_k, sym("cddr")):
        return "aCddr"
    elif al_equal(__xar_case_k, sym("caar")):
        return "aCaar"
    elif al_equal(__xar_case_k, sym("cdar")):
        return "aCdar"
    elif al_equal(__xar_case_k, sym("null")):
        return "aNull"
    elif al_equal(__xar_case_k, sym("not")):
        return "aNot"
    elif al_equal(__xar_case_k, sym("pairp")):
        return "aPairp"
    elif al_equal(__xar_case_k, sym("numberp")):
        return "aNumP"
    elif al_equal(__xar_case_k, sym("symbolp")):
        return "aSymP"
    elif al_equal(__xar_case_k, sym("stringp")):
        return "aStrP"
    elif al_equal(__xar_case_k, sym("vecp")):
        return "aVecP"
    elif al_equal(__xar_case_k, sym("mapp")):
        return "aMapP"
    elif al_equal(__xar_case_k, sym("reverse")):
        return "aReverse"
    elif al_equal(__xar_case_k, sym("length")):
        return "aLength"
    elif al_equal(__xar_case_k, sym("vec-len")):
        return "aVecLen"
    elif al_equal(__xar_case_k, sym("map-len")):
        return "aMapLen"
    elif al_equal(__xar_case_k, sym("len")):
        return "aLen"
    elif al_equal(__xar_case_k, sym("string-length")):
        return "aStrLen"
    elif al_equal(__xar_case_k, sym("symbol-to-string")):
        return "aSymToStr"
    elif al_equal(__xar_case_k, sym("string-to-symbol")):
        return "aStrToSym"
    elif al_equal(__xar_case_k, sym("sym")):
        return "aSym"
    elif al_equal(__xar_case_k, sym("number-to-string")):
        return "aNumToStr"
    elif al_equal(__xar_case_k, sym("str")):
        return "aStr"
    elif al_equal(__xar_case_k, sym("string-to-number")):
        return "aInt"
    elif al_equal(__xar_case_k, sym("int")):
        return "aInt"
    elif al_equal(__xar_case_k, sym("i64-vec-from-list")):
        return "aI64VecFromList"
    elif al_equal(__xar_case_k, sym("i64-vec-len")):
        return "aI64VecLen"
    elif al_equal(__xar_case_k, sym("i64-vec-sum")):
        return "aI64VecSum"
    elif al_equal(__xar_case_k, sym("i64-vecp")):
        return "aI64VecP"
    elif al_equal(__xar_case_k, sym("f64-vecp")):
        return "aF64VecP"
    elif al_equal(__xar_case_k, sym("f32-vec-from-list")):
        return "aF32VecFromList"
    elif al_equal(__xar_case_k, sym("f32-vec-len")):
        return "aF32VecLen"
    elif al_equal(__xar_case_k, sym("f32-vec-sum")):
        return "aF32VecSum"
    elif al_equal(__xar_case_k, sym("f32-vecp")):
        return "aF32VecP"
    elif al_equal(__xar_case_k, sym("i32-vec-from-list")):
        return "aI32VecFromList"
    elif al_equal(__xar_case_k, sym("i32-vec-len")):
        return "aI32VecLen"
    elif al_equal(__xar_case_k, sym("i32-vec-sum")):
        return "aI32VecSum"
    elif al_equal(__xar_case_k, sym("i32-vecp")):
        return "aI32VecP"
    elif al_equal(__xar_case_k, sym("u8-vec-from-list")):
        return "aU8VecFromList"
    elif al_equal(__xar_case_k, sym("u8-vec-len")):
        return "aU8VecLen"
    elif al_equal(__xar_case_k, sym("u8-vec-sum")):
        return "aU8VecSum"
    elif al_equal(__xar_case_k, sym("u8-vecp")):
        return "aU8VecP"
    else:
        return None

# Maps 2-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names.
def xal_builtin_binary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("cons")):
        return "aCons"
    elif al_equal(__xar_case_k, sym("/")):
        return "aDiv"
    elif al_equal(__xar_case_k, sym("mod")):
        return "aMod"
    elif al_equal(__xar_case_k, sym("fx/")):
        return "aFxDiv"
    elif al_equal(__xar_case_k, sym("fxmod")):
        return "aFxMod"
    elif al_equal(__xar_case_k, sym("fxand")):
        return "aFxAnd"
    elif al_equal(__xar_case_k, sym("fxor")):
        return "aFxOr"
    elif al_equal(__xar_case_k, sym("fxxor")):
        return "aFxXor"
    elif al_equal(__xar_case_k, sym("fxshl")):
        return "aFxShl"
    elif al_equal(__xar_case_k, sym("fxshr")):
        return "aFxShr"
    elif al_equal(__xar_case_k, sym("<")):
        return "aLt"
    elif al_equal(__xar_case_k, sym(">")):
        return "aGt"
    elif al_equal(__xar_case_k, sym("<=")):
        return "aLe"
    elif al_equal(__xar_case_k, sym(">=")):
        return "aGe"
    elif al_equal(__xar_case_k, sym("=")):
        return "aNumEq"
    elif al_equal(__xar_case_k, sym("fx<")):
        return "aFxLt"
    elif al_equal(__xar_case_k, sym("fx>")):
        return "aFxGt"
    elif al_equal(__xar_case_k, sym("fx<=")):
        return "aFxLe"
    elif al_equal(__xar_case_k, sym("fx>=")):
        return "aFxGe"
    elif al_equal(__xar_case_k, sym("fx=")):
        return "aFxEq"
    elif al_equal(__xar_case_k, sym("eq")):
        return "aEq"
    elif al_equal(__xar_case_k, sym("equal")):
        return "aEqual"
    elif al_equal(__xar_case_k, sym("map-get")):
        return "aMapGet"
    elif al_equal(__xar_case_k, sym("get")):
        return "aMapGet"
    elif al_equal(__xar_case_k, sym("map-has")):
        return "aMapHas"
    elif al_equal(__xar_case_k, sym("has")):
        return "aMapHas"
    elif al_equal(__xar_case_k, sym("map-del")):
        return "aMapDel"
    elif al_equal(__xar_case_k, sym("del")):
        return "aMapDel"
    elif al_equal(__xar_case_k, sym("char-code-at")):
        return "aCharCodeAt"
    elif al_equal(__xar_case_k, sym("byte")):
        return "aCharCodeAt"
    elif al_equal(__xar_case_k, sym("vec-ref")):
        return "aVecRef"
    elif al_equal(__xar_case_k, sym("at")):
        return "aAt"
    elif al_equal(__xar_case_k, sym("nth")):
        return "aNth"
    elif al_equal(__xar_case_k, sym("assoc")):
        return "aAssoc"
    elif al_equal(__xar_case_k, sym("member")):
        return "aMember"
    elif al_equal(__xar_case_k, sym("list-head-or")):
        return "aListHeadOr"
    elif al_equal(__xar_case_k, sym("i64-vec-make")):
        return "aI64VecMake"
    elif al_equal(__xar_case_k, sym("i64-vec-ref")):
        return "aI64VecRef"
    elif al_equal(__xar_case_k, sym("f32-vec-make")):
        return "aF32VecMake"
    elif al_equal(__xar_case_k, sym("f32-vec-ref")):
        return "aF32VecRef"
    elif al_equal(__xar_case_k, sym("f32-vec-dot")):
        return "aF32VecDot"
    elif al_equal(__xar_case_k, sym("f32-vec-add")):
        return "aF32VecAdd"
    elif al_equal(__xar_case_k, sym("f32-vec-scale")):
        return "aF32VecScale"
    elif al_equal(__xar_case_k, sym("i32-vec-make")):
        return "aI32VecMake"
    elif al_equal(__xar_case_k, sym("i32-vec-ref")):
        return "aI32VecRef"
    elif al_equal(__xar_case_k, sym("i32-vec-add")):
        return "aI32VecAdd"
    elif al_equal(__xar_case_k, sym("i32-vec-dot")):
        return "aI32VecDot"
    elif al_equal(__xar_case_k, sym("u8-vec-make")):
        return "aU8VecMake"
    elif al_equal(__xar_case_k, sym("u8-vec-ref")):
        return "aU8VecRef"
    else:
        return None

# Maps 3-argument typed-vector Alien builtins to their Lean `AVal` prelude function names.
def xal_builtin_ternary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("map-get-or")):
        return "aMapGetOr"
    elif al_equal(__xar_case_k, sym("get-or")):
        return "aMapGetOr"
    elif al_equal(__xar_case_k, sym("vec-get-or")):
        return "aVecGetOr"
    elif al_equal(__xar_case_k, sym("f32-vec-set")):
        return "aF32VecSet"
    elif al_equal(__xar_case_k, sym("i32-vec-set")):
        return "aI32VecSet"
    elif al_equal(__xar_case_k, sym("u8-vec-set")):
        return "aU8VecSet"
    elif al_equal(__xar_case_k, sym("u8-vec-find")):
        return "aU8VecFind"
    else:
        return None

# Core AST-to-Lean `AVal` expression translator handling special forms, builtins, ADT ctors, and fuel-passing calls.
def xal_emit_expr(expr, nf, int_vars, tenv, bvars):
    if (expr is None):
        return "AVal.nil"
    elif al_eq(expr, True):
        return "aTrue"
    elif numberp(expr):
        return ("(AVal.int " + xal_lean_int(expr) + ")")
    elif stringp(expr):
        return ("(AVal.str " + xal_lean_str(expr) + ")")
    elif symbolp(expr):
        if ((not (int_vars is None)) and al_truthy(member(expr, int_vars))):
            return ("(AVal.int " + xal_lean_var(expr) + ")")
        elif al_truthy(member(expr, bvars)):
            return xal_lean_var(expr)
        else:
            vmap = xal_tenv_vmap(tenv)
            if ((not (vmap is None)) and (expr in vmap) and (al_at(vmap.get(expr), 2) is None)):
                return "(aUnmodelled \"nullary-ctor-fn\" AVal.nil)"
            else:
                return xal_lean_ident(expr)
    elif vecp(expr):
        return xal_emit_datum(expr)
    elif (not pairp(expr)):
        return "AVal.nil"
    else:
        hd = head(expr)
        args = tail(expr)
        if al_eq(hd, sym("quote")):
            return xal_emit_datum(head(args))
        elif (al_eq(hd, sym("__xa_vec_lit")) and al_truthy(xal_proper_list_p(args))):
            return ("(AVal.vec [" + xal_join(xal_emit_datum_list(args, None), ", ") + "])")
        elif al_eq(hd, sym("if")):
            c = xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars)
            tbr = xal_emit_expr(nth(1, args), nf, int_vars, tenv, bvars)
            fbr = (
                xal_emit_expr(nth(2, args), nf, int_vars, tenv, bvars)
                if (xal_proper_list_len(args) >= 3)
                else "AVal.nil"
            )
            return ("(if aTruth " + c + " then " + tbr + " else " + fbr + ")")
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))):
            return xal_emit_let(head(args), tail(args), nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("let*")):
            return xal_emit_let_star(head(args), tail(args), nf, int_vars, tenv, bvars)
        elif (al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))):
            return xal_emit_mv_let(head(args), head(tail(args)), tail(tail(args)), nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("values")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "AVal.nil"
            elif (tail(es) is None):
                return head(es)
            else:
                return ("(aList [" + xal_join(es, ", ") + "])")
        elif (al_eq(hd, sym("progn")) or al_eq(hd, sym("with-arena"))):
            return xal_emit_progn(args, nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("and")):
            return xal_emit_and(args, nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("or")):
            return xal_emit_or(args, nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("cond")):
            return xal_emit_cond(args, nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("case")):
            return ("(let __xal_sc := " + xal_emit_expr(head(args), nf, int_vars, tenv, bvars) + "; " + xal_emit_case_clauses(tail(args), nf, int_vars, tenv, bvars) + ")")
        elif al_eq(hd, sym("match")):
            return xal_emit_match(head(args), tail(args), nf, int_vars, tenv, bvars)
        elif al_eq(hd, sym("+")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.int 0)"
            elif (tail(es) is None):
                return head(es)
            else:
                return xal_fold_left("aAdd", tail(es), head(es))
        elif al_eq(hd, sym("fx+")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.int 0)"
            elif (tail(es) is None):
                return ("(aFxAdd (AVal.int 0) " + head(es) + ")")
            else:
                return xal_fold_left("aFxAdd", tail(es), head(es))
        elif al_eq(hd, sym("*")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.int 1)"
            elif (tail(es) is None):
                return head(es)
            else:
                return xal_fold_left("aMul", tail(es), head(es))
        elif al_eq(hd, sym("fx*")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.int 1)"
            elif (tail(es) is None):
                return ("(aFxMul (AVal.int 1) " + head(es) + ")")
            else:
                return xal_fold_left("aFxMul", tail(es), head(es))
        elif al_eq(hd, sym("-")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.int 0)"
            elif (tail(es) is None):
                return ("(aSub (AVal.int 0) " + head(es) + ")")
            else:
                return xal_fold_left("aSub", tail(es), head(es))
        elif al_eq(hd, sym("fx-")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.int 0)"
            elif (tail(es) is None):
                return ("(aFxSub (AVal.int 0) " + head(es) + ")")
            else:
                return xal_fold_left("aFxSub", tail(es), head(es))
        elif al_eq(hd, sym("list")):
            return ("(aList [" + xal_join(xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None), ", ") + "])")
        elif al_eq(hd, sym("vec")):
            return ("(AVal.vec [" + xal_join(xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None), ", ") + "])")
        elif al_eq(hd, sym("append")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "AVal.nil"
            elif (tail(es) is None):
                return head(es)
            else:
                rev = reverse(es)
                return xal_fold_right_rev("aAppend", tail(rev), head(rev))
        elif (al_eq(hd, sym("string-append")) or al_eq(hd, sym("cat"))):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            if (es is None):
                return "(AVal.str \"\")"
            elif (tail(es) is None):
                return head(es)
            else:
                return xal_fold_left("aStrAppend", tail(es), head(es))
        elif (al_eq(hd, sym("substring")) or al_eq(hd, sym("sub"))):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return ("(aSubstring " + xal_join(es, " ") + ")")
        elif al_eq(hd, sym("make-map")):
            return "aMapEmpty"
        elif al_eq(hd, sym("map")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return xal_emit_map_lit(es, "aMapEmpty")
        elif al_eq(hd, sym("map-put")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return ("(aMapPut " + xal_join(es, " ") + ")")
        elif al_eq(hd, sym("put")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return ("(aPut " + xal_join(es, " ") + ")")
        elif al_eq(hd, sym("vec-set")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return ("(aVecSet " + xal_join(es, " ") + ")")
        elif al_eq(hd, sym("i64-vec-set")):
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return ("(aI64VecSet " + xal_join(es, " ") + ")")
        elif ((not (xal_builtin_unary(hd) is None)) and al_num_eq(xal_proper_list_len(args), 1)):
            return ("(" + xal_builtin_unary(hd) + " " + xal_emit_expr(head(args), nf, int_vars, tenv, bvars) + ")")
        elif ((al_eq(hd, sym("fxshl")) or al_eq(hd, sym("fxshr"))) and
            al_num_eq(xal_proper_list_len(args), 2) and
            numberp(nth(1, args)) and
            (not al_truthy(xal_safe_const_for_cmp(nth(1, args), True)))):
            return ("(" + ("aFxShlLit" if al_eq(hd, sym("fxshl")) else "aFxShrLit") + " " + xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars) + " " + xal_lean_int(nth(1, args)) + ")")
        elif ((not (xal_builtin_binary(hd) is None)) and al_num_eq(xal_proper_list_len(args), 2)):
            return ("(" + xal_builtin_binary(hd) + " " + xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars) + " " + xal_emit_expr(nth(1, args), nf, int_vars, tenv, bvars) + ")")
        elif ((not (xal_builtin_ternary(hd) is None)) and al_num_eq(xal_proper_list_len(args), 3)):
            return ("(" + xal_builtin_ternary(hd) + " " + xal_emit_expr(nth(0, args), nf, int_vars, tenv, bvars) + " " + xal_emit_expr(nth(1, args), nf, int_vars, tenv, bvars) + " " + xal_emit_expr(nth(2, args), nf, int_vars, tenv, bvars) + ")")
        elif al_truthy((
            lambda vmap:
                (
                    al_bool((not (vmap is None))) and
                    (
                        al_bool((hd in vmap)) and
                        al_bool(al_num_eq(xal_proper_list_len(args), xal_proper_list_len(al_at(vmap.get(hd), 2))))
                    )
                )
        )(xal_tenv_vmap(tenv))):
            vi = xal_tenv_vmap(tenv).get(hd)
            tag = xal_data_tag(al_at(vi, 0), al_at(vi, 1))
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            return xal_data_ctor_wrap(tag, al_at(vi, 3), es)
        else:
            lname = xal_lean_ident(hd)
            es = xal_emit_expr_list(args, nf, int_vars, tenv, bvars, None)
            need_f = al_bool((hd in nf))
            all_args = (cons("fuel", es) if al_truthy(need_f) else es)
            if (all_args is None):
                return lname
            else:
                return ("(" + lname + " " + xal_join(all_args, " ") + ")")

# Direct unboxed Int expression emitter (for auto-detected pure integer functions)
# Maps fixnum binary operators to their unboxed Lean `Int -> Int -> Int` wrapping helpers.
def xal_fx_bin_int_fn(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("fx+")):
        return "aFxAddInt"
    elif al_equal(__xar_case_k, sym("fx-")):
        return "aFxSubInt"
    elif al_equal(__xar_case_k, sym("fx*")):
        return "aFxMulInt"
    elif al_equal(__xar_case_k, sym("fx/")):
        return "aFxDivInt"
    elif al_equal(__xar_case_k, sym("fxmod")):
        return "aFxModInt"
    elif al_equal(__xar_case_k, sym("fxand")):
        return "aFxAndInt"
    elif al_equal(__xar_case_k, sym("fxor")):
        return "aFxOrInt"
    elif al_equal(__xar_case_k, sym("fxxor")):
        return "aFxXorInt"
    elif al_equal(__xar_case_k, sym("fxshl")):
        return "aFxShlInt"
    elif al_equal(__xar_case_k, sym("fxshr")):
        return "aFxShrInt"
    else:
        return None

# Identifies fixnum comparison operators whose unboxed `Int` operands must be wrapped with `aFxWrap`.
def xal_fx_cmp_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("fx<")):
        return True
    elif al_equal(__xar_case_k, sym("fx>")):
        return True
    elif al_equal(__xar_case_k, sym("fx<=")):
        return True
    elif al_equal(__xar_case_k, sym("fx>=")):
        return True
    elif al_equal(__xar_case_k, sym("fx=")):
        return True
    else:
        return None

# Maps unbounded arithmetic and comparison operators to Lean infix operator tokens.
def xal_int_op_str(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("+")):
        return "+"
    elif al_equal(__xar_case_k, sym("-")):
        return "-"
    elif al_equal(__xar_case_k, sym("*")):
        return "*"
    elif al_equal(__xar_case_k, sym("<")):
        return "<"
    elif al_equal(__xar_case_k, sym("fx<")):
        return "<"
    elif al_equal(__xar_case_k, sym(">")):
        return ">"
    elif al_equal(__xar_case_k, sym("fx>")):
        return ">"
    elif al_equal(__xar_case_k, sym("<=")):
        return "<="
    elif al_equal(__xar_case_k, sym("fx<=")):
        return "<="
    elif al_equal(__xar_case_k, sym(">=")):
        return ">="
    elif al_equal(__xar_case_k, sym("fx>=")):
        return ">="
    elif al_equal(__xar_case_k, sym("=")):
        return "="
    elif al_equal(__xar_case_k, sym("fx=")):
        return "="
    else:
        return "+"

# Translates a list of pure-Int argument expressions into unboxed Lean `Int` terms.
def xal_emit_int_args(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xal_emit_int_args(tail(xs), cons(xal_emit_int_expr(head(xs)), acc))

# Left-folds an infix Lean operator string across emitted `Int` operand strings.
def xal_fold_infix(op, items, acc):
    if (items is None):
        return acc
    else:
        return xal_fold_infix(op, tail(items), ("(" + acc + " " + op + " " + head(items) + ")"))

# Emits sequential `let*` bindings inside unboxed `Int` companion functions.
def xal_emit_int_let_star(binds, body):
    if (binds is None):
        return xal_emit_int_expr(body)
    else:
        b = head(binds)
        return ("(let " + xal_lean_var(xal_let_lhs_sym(head(b))) + " := " + xal_emit_int_expr(head(tail(b))) + "; " + xal_emit_int_let_star(tail(binds), body) + ")")

# Emits all initializer expressions of a parallel `let` inside an unboxed `Int` companion.
def xal_int_let_val_exprs(binds, acc):
    if (binds is None):
        return reverse(acc)
    else:
        return xal_int_let_val_exprs(tail(binds), cons(xal_emit_int_expr(head(tail(head(binds)))), acc))

# Emits parallel `let`/`par-let` as an immediately applied lambda in unboxed `Int` companions.
def xal_emit_int_let(binds, body):
    if (binds is None):
        return xal_emit_int_expr(body)
    elif (tail(binds) is None):
        return xal_emit_int_let_star(binds, body)
    else:
        pnames = xal_let_param_names(binds, None)
        vexprs = xal_int_let_val_exprs(binds, None)
        bstr = xal_emit_int_expr(body)
        return ("((fun " + xal_join(pnames, " ") + " => " + bstr + ") " + xal_join(vexprs, " ") + ")")

# Translates a verified pure-Int expression directly into unboxed Lean `Int` arithmetic.
def xal_emit_int_expr(expr):
    if numberp(expr):
        return xal_lean_int(expr)
    elif symbolp(expr):
        return xal_lean_var(expr)
    elif pairp(expr):
        hd = head(expr)
        args = tail(expr)
        if al_eq(hd, sym("if")):
            c = nth(0, args)
            cop = xal_int_op_str(head(c))
            cl0 = xal_emit_int_expr(nth(1, c))
            cr0 = xal_emit_int_expr(nth(2, c))
            is_fx = xal_fx_cmp_op_p(head(c))
            cl = (("(aFxWrap " + cl0 + ")") if al_truthy(is_fx) else cl0)
            cr = (("(aFxWrap " + cr0 + ")") if al_truthy(is_fx) else cr0)
            return ("(if " + cl + " " + cop + " " + cr + " then " + xal_emit_int_expr(nth(1, args)) + " else " + xal_emit_int_expr(nth(2, args)) + ")")
        elif (al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))):
            return xal_emit_int_let(head(args), head(tail(args)))
        elif al_eq(hd, sym("let*")):
            return xal_emit_int_let_star(head(args), head(tail(args)))
        elif (al_eq(hd, sym("-")) and al_num_eq(xal_proper_list_len(args), 1)):
            return ("(0 - " + xal_emit_int_expr(head(args)) + ")")
        elif (al_eq(hd, sym("fx-")) and al_num_eq(xal_proper_list_len(args), 1)):
            return ("(aFxSubInt 0 " + xal_emit_int_expr(head(args)) + ")")
        elif al_eq(hd, sym("/")):
            es = xal_emit_int_args(args, None)
            return ("(Int.fdiv " + nth(0, es) + " " + nth(1, es) + ")")
        elif al_eq(hd, sym("mod")):
            es = xal_emit_int_args(args, None)
            return ("(Int.fmod " + nth(0, es) + " " + nth(1, es) + ")")
        elif (not (xal_fx_bin_int_fn(hd) is None)):
            es = xal_emit_int_args(args, None)
            fxop = xal_fx_bin_int_fn(hd)
            if (tail(es) is None):
                return ("(aFxWrap " + head(es) + ")")
            else:
                return xal_fold_left(fxop, tail(es), head(es))
        else:
            es = xal_emit_int_args(args, None)
            if (tail(es) is None):
                return head(es)
            else:
                return xal_fold_infix(xal_int_op_str(hd), tail(es), head(es))
    else:
        return "0"

# Formats a parameter list as Lean typed binders `(__xal_var_x : Ty)` separated by spaces.
def xal_fmt_params_loop(params, ty, acc):
    if (params is None):
        return xal_join(reverse(acc), " ")
    else:
        return xal_fmt_params_loop(tail(params), ty, cons(("(" + xal_lean_var(head(params)) + " : " + ty + ")"), acc))

# Converts hyphen/underscore/slash-separated symbol bytes into a PascalCase Lean type identifier.
def xal_lean_pascal_loop(s, i, n, cap, acc):
    if (i >= n):
        res = bytes_concat(reverse(acc))
        if al_num_eq(al_len(res), 0):
            return "StructVal"
        else:
            return res
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 45) or al_num_eq(c, 95) or al_num_eq(c, 46) or al_num_eq(c, 47)):
            return xal_lean_pascal_loop(s, al_wrap((i + 1)), n, True, acc)
        elif (al_truthy(cap) and (c >= 97) and (c <= 122)):
            return xal_lean_pascal_loop(s, al_wrap((i + 1)), n, None, cons(bytes_byte(al_wrap((c - 32))), acc))
        elif al_truthy(xal_is_ident_char(c)):
            return xal_lean_pascal_loop(s, al_wrap((i + 1)), n, None, cons(string_ref(s, i), acc))
        else:
            return xal_lean_pascal_loop(s, al_wrap((i + 1)), n, None, cons(xal_san_char(c), acc))

# Builds a PascalCase Lean identifier for structs/ADTs, prefixing `S` if it would start with a digit.
def xal_lean_pascal_ident(sym_2):
    raw = (str(sym_2) if symbolp(sym_2) else sym_2)
    p = xal_lean_pascal_loop(raw, 0, al_len(raw), True, None)
    c0 = al_at(p, 0)
    if ((c0 >= 48) and (c0 <= 57)):
        return ("S" + p)
    else:
        return p

# Maps an Alien struct or data type name to a PascalCase Lean type name, avoiding Lean builtin type collisions.
def xal_lean_type_ident(sym_2):
    p = xal_lean_pascal_ident(sym_2)
    if (al_equal(p, "Type") or
        al_equal(p, "Prop") or
        al_equal(p, "Sort") or
        al_equal(p, "Int") or
        al_equal(p, "Bool") or
        al_equal(p, "String") or
        al_equal(p, "Float") or
        al_equal(p, "Nat") or
        al_equal(p, "List") or
        al_equal(p, "Option") or
        al_equal(p, "AVal") or
        al_equal(p, "Unit") or
        al_equal(p, "Char")):
        return (p + "Val")
    else:
        return p

# Sanitizes an ADT variant constructor name into a valid Lean inductive constructor identifier.
def xal_lean_variant_ident(sym_2):
    return xal_lean_ident(sym_2)

# Maps scalar Alien type symbols (`i64`/`int`/`fixnum`, `f64`/`float`, `bool`, `str`/`string`) to internal kind tags.
def xal_scalar_kind(ty):
    if (not symbolp(ty)):
        return None
    else:
        s = string_downcase(str(ty))
        if (al_equal(s, "i64") or al_equal(s, "int") or al_equal(s, "fixnum")):
            return sym("int")
        elif (al_equal(s, "f64") or al_equal(s, "float")):
            return sym("float")
        elif al_equal(s, "bool"):
            return sym("bool")
        elif (al_equal(s, "str") or al_equal(s, "string")):
            return sym("str")
        else:
            return None

# Tests whether an internal type-kind descriptor represents a homogeneous typed `(list T)`.
def xal_list_kind_p(k):
    return (xaln_tag_p(k, sym("list")) if pairp(k) else None)

# Extracts instantiated type-argument kinds from a parameterized `(data ...)` or `(struct ...)` kind.
def xal_kind_targs(k):
    if (pairp(k) and
        (al_truthy(xaln_tag_p(k, sym("data"))) or al_truthy(xaln_tag_p(k, sym("struct")))) and
        pairp(tail(k)) and
        pairp(tail(tail(k)))):
        return nth(2, k)
    else:
        return None

# Resolves a list of Alien type arguments into internal type-kind descriptors, failing on any unsupported arg.
def xal_type_kind_list(tys, tp_env, smap, dmap, allow_aval, acc):
    if (tys is None):
        return cons(True, reverse(acc))
    else:
        k = xal_type_kind_in(head(tys), tp_env, smap, dmap, allow_aval)
        if (k is None):
            return cons(None, None)
        else:
            return xal_type_kind_list(tail(tys), tp_env, smap, dmap, allow_aval, cons(k, acc))

# Resolves an Alien type expression under generic type-parameter bindings into an internal kind descriptor.
def xal_type_kind_in(ty, tp_env, smap, dmap, allow_aval):
    if (ty is None):
        if al_truthy(allow_aval):
            return sym("aval")
        else:
            return None
    elif symbolp(ty):
        if ((not (tp_env is None)) and (ty in tp_env)):
            return tp_env.get(ty)
        else:
            sk = xal_scalar_kind(ty)
            if (not (sk is None)):
                return sk
            else:
                s = xal_unbang_type_str(ty)
                if al_equal(s, "i64-vec"):
                    return sym("i64vec")
                elif al_equal(s, "f64-vec"):
                    return sym("f64vec")
                elif al_equal(s, "f32-vec"):
                    return sym("f32vec")
                elif al_equal(s, "i32-vec"):
                    return sym("i32vec")
                elif al_equal(s, "u8-vec"):
                    return sym("u8vec")
                elif al_equal(s, "list"):
                    return [sym("list"), sym("aval")]
                elif ((not (dmap is None)) and (ty in dmap) and (al_at(dmap.get(ty), 2) is None)):
                    return [sym("data"), ty, None]
                elif ((not (smap is None)) and
                    (ty in smap) and
                    al_truthy(al_at(smap.get(ty), 3)) and
                    (al_at(smap.get(ty), 4) is None)):
                    return [sym("struct"), ty, None]
                else:
                    if al_truthy(allow_aval):
                        return sym("aval")
                    else:
                        return None
    elif (pairp(ty) and al_truthy(xal_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        targs = tail(ty)
        tlen = xal_proper_list_len(tail(ty))
        hs = xal_unbang_type_str(head(ty))
        if (al_equal(string_downcase(str(hd)), "list") and al_num_eq(tlen, 1)):
            ik = xal_type_kind_in(head(targs), tp_env, smap, dmap, True)
            return [sym("list"), (sym("aval") if (ik is None) else ik)]
        elif (((al_equal(hs, "vec") or al_equal(hs, "pvec")) and al_num_eq(tlen, 1)) or
            ((al_equal(hs, "map") or al_equal(hs, "pair")) and al_num_eq(tlen, 2))):
            if al_truthy(allow_aval):
                return sym("aval")
            else:
                return None
        elif ((not (dmap is None)) and (hd in dmap)):
            tps = al_at(dmap.get(hd), 2)
            if ((not (tps is None)) and al_num_eq(tlen, xal_proper_list_len(tps))):
                return xal_let_ok_nil((ksr(xal_type_kind_list(targs, tp_env, smap, dmap, allow_aval, None)))(), [sym("data"), hd, ksr])
            else:
                return None
        elif ((not (smap is None)) and (hd in smap) and al_truthy(al_at(smap.get(hd), 3))):
            tps = al_at(smap.get(hd), 4)
            if ((not (tps is None)) and al_num_eq(tlen, xal_proper_list_len(tps))):
                return xal_let_ok_nil((ksr(xal_type_kind_list(targs, tp_env, smap, dmap, allow_aval, None)))(), [sym("struct"), hd, ksr])
            else:
                return None
        else:
            if al_truthy(allow_aval):
                return sym("aval")
            else:
                return None
    else:
        if al_truthy(allow_aval):
            return sym("aval")
        else:
            return None

# Resolves a monomorphic Alien type expression into an internal kind descriptor (failing on unmodeled types).
def xal_type_kind(ty, smap, dmap):
    return xal_type_kind_in(ty, None, smap, dmap, None)

# Resolves a struct or ADT field type into an internal kind, defaulting untyped or opaque fields to `'aval`.
def xal_field_type_kind_in(ty, tp_env, smap, dmap):
    if (ty is None):
        return sym("aval")
    else:
        k = xal_type_kind_in(ty, tp_env, smap, dmap, True)
        if (k is None):
            return sym("aval")
        else:
            return k

# Resolves a monomorphic struct/variant field type into an internal kind with `'aval` fallback.
def xal_field_type_kind(ty, smap, dmap):
    return xal_field_type_kind_in(ty, None, smap, dmap)

# Renders a list of type-argument kinds as parenthesized Lean type argument strings.
def xal_kind_lean_args(ks, acc):
    if (ks is None):
        return reverse(acc)
    else:
        return xal_kind_lean_args(tail(ks), cons(xal_kind_lean_type_inner(head(ks), None), acc))

# Renders an internal type-kind descriptor to Lean 4 type syntax, parenthesizing compound types in arg position.
def xal_kind_lean_type_inner(k, top_p):
    if (pairp(k) and al_truthy(xaln_tag_p(k, sym("utd")))):
        return xal_kind_lean_type_inner(tail(k), top_p)
    elif al_eq(k, sym("int")):
        return "Int"
    elif al_eq(k, sym("float")):
        return "Float"
    elif (al_eq(k, sym("bool")) or al_eq(k, sym("tbool"))):
        return "Bool"
    elif al_eq(k, sym("str")):
        return "String"
    elif al_eq(k, sym("aval")):
        return "AVal"
    elif (al_eq(k, sym("i64vec")) or al_eq(k, sym("i32vec")) or al_eq(k, sym("u8vec"))):
        if al_truthy(top_p):
            return "List Int"
        else:
            return "(List Int)"
    elif (al_eq(k, sym("f32vec")) or al_eq(k, sym("f64vec"))):
        if al_truthy(top_p):
            return "List Float"
        else:
            return "(List Float)"
    elif al_truthy(xal_list_kind_p(k)):
        inner = ("List " + xal_kind_lean_type_inner(head(tail(k)), None))
        if al_truthy(top_p):
            return inner
        else:
            return ("(" + inner + ")")
    elif (pairp(k) and
        (al_truthy(xaln_tag_p(k, sym("data"))) or al_truthy(xaln_tag_p(k, sym("struct"))))):
        base = xal_lean_type_ident(head(tail(k)))
        targs = xal_kind_targs(k)
        if (targs is None):
            return base
        else:
            inner = (base + " " + xal_join(xal_kind_lean_args(targs, None), " "))
            if al_truthy(top_p):
                return inner
            else:
                return ("(" + inner + ")")
    else:
        return "AVal"

# Renders a top-level internal type-kind descriptor as a Lean 4 type string.
def xal_kind_lean_type(k):
    return xal_kind_lean_type_inner(k, True)

# Translates a list of Alien type expressions into non-top-level Lean type argument strings.
def xal_type_to_lean_args(tys, tpset, smap, dmap, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xal_type_to_lean_args(tail(tys), tpset, smap, dmap, cons(xal_type_to_lean_inner(head(tys), tpset, smap, dmap, None), acc))

# Translates an Alien type expression (with generic type variables in scope) into Lean 4 type syntax.
def xal_type_to_lean_inner(ty, tpset, smap, dmap, top_p):
    if (ty is None):
        return "AVal"
    elif symbolp(ty):
        if ((not (tpset is None)) and (not (member(ty, tpset) is None))):
            return xal_lean_ident(ty)
        else:
            s = xal_unbang_type_str(ty)
            if (al_equal(s, "i64") or al_equal(s, "int") or al_equal(s, "fixnum")):
                return "Int"
            elif al_equal(s, "bool"):
                return "Bool"
            elif (al_equal(s, "str") or al_equal(s, "string")):
                return "String"
            elif (al_equal(s, "f64") or al_equal(s, "float")):
                return "Float"
            elif (al_equal(s, "i64-vec") or al_equal(s, "i32-vec") or al_equal(s, "u8-vec")):
                if al_truthy(top_p):
                    return "List Int"
                else:
                    return "(List Int)"
            elif (al_equal(s, "f32-vec") or al_equal(s, "f64-vec")):
                if al_truthy(top_p):
                    return "List Float"
                else:
                    return "(List Float)"
            elif al_equal(s, "list"):
                if al_truthy(top_p):
                    return "List AVal"
                else:
                    return "(List AVal)"
            elif ((not (smap is None)) and (ty in smap) and (al_at(smap.get(ty), 4) is None)):
                return xal_lean_type_ident(ty)
            elif ((not (dmap is None)) and (ty in dmap) and (al_at(dmap.get(ty), 2) is None)):
                return xal_lean_type_ident(ty)
            else:
                return "AVal"
    elif (pairp(ty) and al_truthy(xal_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        targs = tail(ty)
        tlen = xal_proper_list_len(tail(ty))
        hs = xal_unbang_type_str(head(ty))
        if (al_equal(string_downcase(str(hd)), "list") and al_num_eq(tlen, 1)):
            inner = ("List " + xal_type_to_lean_inner(head(targs), tpset, smap, dmap, None))
            if al_truthy(top_p):
                return inner
            else:
                return ("(" + inner + ")")
        elif (((al_equal(hs, "vec") or al_equal(hs, "pvec")) and al_num_eq(tlen, 1)) or
            ((al_equal(hs, "map") or al_equal(hs, "pair")) and al_num_eq(tlen, 2))):
            return "AVal"
        elif (((not (dmap is None)) and
                (hd in dmap) and
                al_num_eq(tlen, xal_proper_list_len(al_at(dmap.get(hd), 2)))) or
            ((not (smap is None)) and
                (hd in smap) and
                al_truthy(al_at(smap.get(hd), 3)) and
                al_num_eq(tlen, xal_proper_list_len(al_at(smap.get(hd), 4))))):
            base = xal_lean_type_ident(hd)
            astrs = xal_type_to_lean_args(targs, tpset, smap, dmap, None)
            inner = (base + " " + xal_join(astrs, " "))
            if al_truthy(top_p):
                return inner
            else:
                return ("(" + inner + ")")
        else:
            return "AVal"
    else:
        return "AVal"

# Translates a monomorphic Alien type expression into a parenthesized Lean 4 argument-position type.
def xal_type_to_lean(ty, smap, dmap):
    return xal_type_to_lean_inner(ty, None, smap, dmap, None)

# Translates a monomorphic Alien type expression into an unparenthesized top-level Lean 4 type.
def xal_type_to_lean_top(ty, smap, dmap):
    return xal_type_to_lean_inner(ty, None, smap, dmap, True)

# Check Lean `DecidableEq` eligibility, threading the memo through recursive declarations.
def xal_type_decidable_eq_memo(ty, tpset, smap, dmap, depth, memo):
    if (depth <= 0):
        return (True, memo)
    elif (ty is None):
        return (True, memo)
    elif symbolp(ty):
        if ((not (tpset is None)) and (not (member(ty, tpset) is None))):
            return (True, memo)
        else:
            s = xal_unbang_type_str(ty)
            if (al_equal(s, "f64") or al_equal(s, "float") or al_equal(s, "f32-vec") or al_equal(s, "f64-vec")):
                return (None, memo)
            elif ((not (smap is None)) and
                (ty in smap) and
                al_truthy(al_at(smap.get(ty), 3)) and
                (al_at(smap.get(ty), 4) is None)):
                return xal_decl_decidable_eq_memo(sym("struct"), smap.get(ty), smap, dmap, al_wrap((depth - 1)), memo)
            elif ((not (dmap is None)) and (ty in dmap) and (al_at(dmap.get(ty), 2) is None)):
                return xal_decl_decidable_eq_memo(sym("data"), dmap.get(ty), smap, dmap, al_wrap((depth - 1)), memo)
            else:
                return (True, memo)
    elif (pairp(ty) and al_truthy(xal_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        targs = tail(ty)
        tlen = xal_proper_list_len(tail(ty))
        hs = xal_unbang_type_str(head(ty))
        if (al_equal(string_downcase(str(hd)), "list") and al_num_eq(tlen, 1)):
            return xal_type_decidable_eq_memo(head(targs), tpset, smap, dmap, al_wrap((depth - 1)), memo)
        elif (((al_equal(hs, "vec") or al_equal(hs, "pvec")) and al_num_eq(tlen, 1)) or
            ((al_equal(hs, "map") or al_equal(hs, "pair")) and al_num_eq(tlen, 2))):
            return (True, memo)
        elif ((not (smap is None)) and
            (hd in smap) and
            al_truthy(al_at(smap.get(hd), 3)) and
            al_num_eq(tlen, xal_proper_list_len(al_at(smap.get(hd), 4)))):
            ok, next = xal_decl_decidable_eq_memo(sym("struct"), smap.get(hd), smap, dmap, al_wrap((depth - 1)), memo)
            if al_truthy(ok):
                return xal_all_decidable_eq_memo(targs, tpset, smap, dmap, al_wrap((depth - 1)), next)
            else:
                return (None, next)
        elif ((not (dmap is None)) and
            (hd in dmap) and
            al_num_eq(tlen, xal_proper_list_len(al_at(dmap.get(hd), 2)))):
            ok, next = xal_decl_decidable_eq_memo(sym("data"), dmap.get(hd), smap, dmap, al_wrap((depth - 1)), memo)
            if al_truthy(ok):
                return xal_all_decidable_eq_memo(targs, tpset, smap, dmap, al_wrap((depth - 1)), next)
            else:
                return (None, next)
        else:
            return (True, memo)
    else:
        return (True, memo)

# Cache completed declaration checks only. Remaining depth preserves the original cycle cutoff.
# Fields use the declaration's own type parameters; caller type arguments are checked separately.
def xal_decl_decidable_eq_memo(tag, rec, smap, dmap, depth, memo):
    key = [tag, al_at(rec, 0), depth]
    hit = memo.get(key)
    if (hit is None):
        ok, next = (
    xal_all_decidable_eq_memo(al_at(rec, 2), al_at(rec, 4), smap, dmap, depth, memo)
    if al_eq(tag, sym("struct"))
    else xal_data_decidable_eq_memo(al_at(rec, 1), al_at(rec, 2), smap, dmap, depth, memo)
)
        return (ok, map_put(next, key, (sym("yes") if al_truthy(ok) else sym("no"))))
    else:
        return (al_eq(hit, sym("yes")), memo)

# Check every field in order, keeping memo entries from earlier siblings.
def xal_all_decidable_eq_memo(ftypes, tpset, smap, dmap, depth, memo):
    if (ftypes is None):
        return (True, memo)
    else:
        ok, next = xal_type_decidable_eq_memo(head(ftypes), tpset, smap, dmap, depth, memo)
        if al_truthy(ok):
            return xal_all_decidable_eq_memo(tail(ftypes), tpset, smap, dmap, depth, next)
        else:
            return (None, next)

# Check equality eligibility for the fields of a struct using a fresh memo.
def xal_all_decidable_eq_p_with(ftypes, tpset, smap, dmap, depth):
    ok, _memo = xal_all_decidable_eq_memo(ftypes, tpset, smap, dmap, depth, {})
    return ok

# Checks whether all instantiated type-argument kinds support faithful structural `DecidableEq` (excluding bool/float).
def xal_kind_list_decidable_eq_p(ks, smap, dmap):
    if (ks is None):
        return True
    elif (al_eq(head(ks), sym("bool")) or al_eq(head(ks), sym("tbool"))):
        return None
    elif al_truthy(xal_kind_decidable_eq_p(head(ks), smap, dmap)):
        return xal_kind_list_decidable_eq_p(tail(ks), smap, dmap)
    else:
        return None

# Does a (struct/data) type expression mention `bool` anywhere (transitively)?  Stored bools may hold
# any truthy value at runtime, so structural equality over them is not modelled by Lean Bool equality.
def xal_tyexpr_has_bool_p(ty, smap, dmap, depth):
    if (depth <= 0):
        return True
    elif (ty is None):
        return None
    elif symbolp(ty):
        s = xal_unbang_type_str(ty)
        if al_equal(s, "bool"):
            return True
        elif ((not (smap is None)) and (ty in smap) and al_truthy(al_at(smap.get(ty), 3))):
            return xal_tyexpr_list_has_bool_p(al_at(smap.get(ty), 2), smap, dmap, al_wrap((depth - 1)))
        elif ((not (dmap is None)) and (ty in dmap)):
            return xal_variants_have_bool_p(al_at(dmap.get(ty), 1), smap, dmap, al_wrap((depth - 1)))
        else:
            return None
    elif pairp(ty):
        return al_or(
            xal_tyexpr_has_bool_p(head(ty), smap, dmap, depth),
            lambda: xal_tyexpr_has_bool_p(tail(ty), smap, dmap, depth)
        )
    else:
        return None

# Checks whether any type expression in a list transitively contains a `bool` field.
def xal_tyexpr_list_has_bool_p(tys, smap, dmap, depth):
    if (tys is None):
        return None
    elif al_truthy(xal_tyexpr_has_bool_p(head(tys), smap, dmap, depth)):
        return True
    else:
        return xal_tyexpr_list_has_bool_p(tail(tys), smap, dmap, depth)

# Checks whether any variant of a `data` declaration transitively stores a `bool` field.
def xal_variants_have_bool_p(vs, smap, dmap, depth):
    if (vs is None):
        return None
    elif al_truthy(xal_tyexpr_list_has_bool_p(al_at(head(vs), 2), smap, dmap, depth)):
        return True
    else:
        return xal_variants_have_bool_p(tail(vs), smap, dmap, depth)

# Determines whether an internal type kind has sound Lean structural equality matching runtime `equal`.
def xal_kind_decidable_eq_p(k, smap, dmap):
    if (al_eq(k, sym("float")) or
        al_eq(k, sym("f32vec")) or
        al_eq(k, sym("f64vec")) or
        al_eq(k, sym("tbool"))):
        return None
    elif al_truthy(xal_list_kind_p(k)):
        return (
            (
                xal_kind_decidable_eq_p(head(tail(k)), smap, dmap)
                if (not al_eq(head(tail(k)), sym("tbool")))
                else None
            )
            if (not al_eq(head(tail(k)), sym("bool")))
            else None
        )
    elif (pairp(k) and al_truthy(xaln_tag_p(k, sym("struct")))):
        sn = head(tail(k))
        targs = xal_kind_targs(k)
        if ((not (smap is None)) and (sn in smap)):
            return (
                (
                    xal_kind_list_decidable_eq_p(targs, smap, dmap)
                    if al_truthy(xal_all_decidable_eq_p_with(al_at(smap.get(sn), 2), al_at(smap.get(sn), 4), smap, dmap, 16))
                    else None
                )
                if (not al_truthy(xal_tyexpr_list_has_bool_p(al_at(smap.get(sn), 2), smap, dmap, 16)))
                else None
            )
        else:
            return None
    elif (pairp(k) and al_truthy(xaln_tag_p(k, sym("data")))):
        tn = head(tail(k))
        targs = xal_kind_targs(k)
        if ((not (dmap is None)) and (tn in dmap)):
            return (
                (
                    xal_kind_list_decidable_eq_p(targs, smap, dmap)
                    if al_truthy(xal_data_decidable_eq_p_with(al_at(dmap.get(tn), 1), al_at(dmap.get(tn), 2), smap, dmap, 16))
                    else None
                )
                if (not al_truthy(xal_variants_have_bool_p(al_at(dmap.get(tn), 1), smap, dmap, 16)))
                else None
            )
        else:
            return None
    else:
        return True

# Formats parameter types into arrow-separated segments for Lean `/-- Alien type: ... -/` doc comments.
def xal_fmt_doc_params_loop(params: XalSymList, ptypes: list[Any], tpset, smap, dmap, acc: XalStrList) -> XalStrList:
    if (params is None):
        return reverse(acc)
    else:
        pn = xal_lean_ident(head(params))
        pt = al_list_head_or(ptypes, None)
        pt_str = xal_type_to_lean_inner(pt, tpset, smap, dmap, True)
        seg = ("(" + pn + " : " + pt_str + ") -> ")
        return xal_fmt_doc_params_loop(tail(params), (tail(ptypes) if pairp(ptypes) else None), tpset, smap, dmap, cons(seg, acc))

# Emits a Lean doc comment recording the original Alien type signature above typed `AVal` definitions.
def xal_emit_defun_doc(d, smap, dmap):
    if (al_at(d, 5) is None):
        return ""
    else:
        params = al_at(d, 1)
        ptypes = al_at(d, 3)
        ret_ty = al_at(d, 4)
        tpset = al_at(d, 12)
        psegs = xal_fmt_doc_params_loop(params, ptypes, tpset, smap, dmap, None)
        rstr = xal_type_to_lean_inner(ret_ty, tpset, smap, dmap, True)
        return ("/-- Alien type: " + bytes_concat(psegs) + rstr + " -/\n")

# Typed / Untyped Defstruct & Inductive Data ADT Emission
# Formats generic type parameters as Lean `(T : Type)` declaration binders.
def xal_fmt_tparam_binders_loop(tps, acc):
    if (tps is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_fmt_tparam_binders_loop(tail(tps), cons((" (" + xal_lean_ident(head(tps)) + " : Type)"), acc))

# Formats generic type parameters as space-prefixed type arguments for inductive return signatures.
def xal_fmt_tparam_app_loop(tps, acc):
    if (tps is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_fmt_tparam_app_loop(tail(tps), cons((" " + xal_lean_ident(head(tps))), acc))

# Emits Lean `structure` field declarations (`field : LeanType`) for a typed `defstruct`.
def xal_struct_field_lines(fields: XalSymList, ftypes: list[Any], tpset, smap, dmap, acc: XalStrList) -> str:
    if (fields is None):
        return bytes_concat(reverse(acc))
    else:
        fn = xal_lean_ident(head(fields))
        ft = al_list_head_or(ftypes, None)
        lt = xal_type_to_lean_inner(ft, tpset, smap, dmap, True)
        ln = ("  " + fn + " : " + lt + "\n")
        return xal_struct_field_lines(tail(fields), (tail(ftypes) if pairp(ftypes) else None), tpset, smap, dmap, cons(ln, acc))

# Encodes struct field names as Lean parameter variables for the `AVal` vector constructor.
def xal_struct_mk_elems(fields: XalSymList, acc: XalStrList) -> XalStrList:
    return xal_rev_append(acc, xal_list_map((lambda f: xal_lean_var(f)), fields))

# Emits `AVal` struct getter (`aVecRef`) and i64-range-guarded functional updater (`aVecSet`) definitions.
def xal_struct_acc_fns(sn, tag, fields, ftypes, gfn, idx, acc):
    if (fields is None):
        return bytes_concat(reverse(acc))
    else:
        aname = xal_lean_ident(xal_struct_op_sym_get(sn, head(fields)))
        uname = xal_lean_ident(xal_struct_op_sym_set(sn, head(fields)))
        istr = str(idx)
        i64f = (xal_i64_type_p(head(ftypes)) if pairp(ftypes) else None)
        adef = ("@[simp] def " + aname + " (v : AVal) : AVal := aVecRef v (AVal.int " + istr + ")\n")
        setv = ("aVecSet v (AVal.int " + istr + ") nv")
        udef = ("@[simp] def " + uname + " (v : AVal) (nv : AVal) : AVal := " + (("aGuard (" + gfn + " nv) (" + setv + ")") if al_truthy(i64f) else setv) + "\n")
        return xal_struct_acc_fns(sn, tag, tail(fields), (tail(ftypes) if pairp(ftypes) else None), gfn, al_wrap((idx + 1)), cons(udef, cons(adef, acc)))

# Builds a list of `_` wildcard patterns matching the field arity of a struct type predicate.
def xal_struct_wilds(n: int, acc: XalStrList) -> XalStrList:
    if (n <= 0):
        return acc
    else:
        return xal_struct_wilds(al_wrap((n - 1)), cons("_", acc))

# Emits a Lean `structure` (when typed) plus `AVal` constructor, predicate, getters, and `-with-` updaters.
def xal_emit_struct(srec, smap, dmap):
    sn = al_at(srec, 0)
    pname = xal_lean_type_ident(sn)
    fields = al_at(srec, 1)
    ftypes = al_at(srec, 2)
    has_t = al_at(srec, 3)
    tparams = al_at(srec, 4)
    tp_bind = xal_fmt_tparam_binders_loop(tparams, None)
    tag = ("__struct_" + str(sn))
    nf = xal_proper_list_len(fields)
    sdef = (
        (
            lambda der:
                ("structure " + pname + tp_bind + " where\n" + xal_struct_field_lines(fields, ftypes, tparams, smap, dmap, None) + "  " + der)
        )((
                "deriving Repr, DecidableEq\n\n"
                if al_truthy(xal_all_decidable_eq_p_with(ftypes, tparams, smap, dmap, 16))
                else "deriving Repr\n\n"
            ))
        if al_truthy(has_t)
        else ""
    )
    mk_lname = xal_lean_ident(xal_struct_op_sym_make(sn))
    p_lname = xal_lean_ident(xal_struct_op_sym_pred(sn))
    mk_pstr = xal_fmt_params_loop(fields, "AVal", None)
    mk_elems = cons(("AVal.sym " + xal_lean_str(tag)), xal_struct_mk_elems(fields, None))
    gfn = (
        "aIn64"
        if (al_truthy(has_t) and pairp(ftypes) and al_truthy(xal_all_i64_types_p(ftypes)))
        else "aIn61"
    )
    fconds = xal_field_conds(ftypes, tail(mk_elems), gfn, None)
    mk_val = ("AVal.vec [" + xal_join(mk_elems, ", ") + "]")
    mk_body = (mk_val if (fconds is None) else ("aGuard (" + xal_join(fconds, " && ") + ") (" + mk_val + ")"))
    mk_def = (
        ("@[simp] def " + mk_lname + " : AVal := " + mk_body + "\n")
        if al_num_eq(al_len(mk_pstr), 0)
        else ("@[simp] def " + mk_lname + " " + mk_pstr + " : AVal := " + mk_body + "\n")
    )
    pat_elems = cons(("AVal.sym " + xal_lean_str(tag)), xal_struct_wilds(nf, None))
    p_def = ("@[simp] def " + p_lname + " : AVal -> AVal\n" + "  | AVal.vec [" + xal_join(pat_elems, ", ") + "] => aTrue\n" + "  | _ => AVal.nil\n")
    fdefs = xal_struct_acc_fns(sn, tag, fields, ftypes, gfn, 1, None)
    return (sdef + mk_def + p_def + fdefs + "\n")

# Formats an ADT variant's fields as Lean `(field : Type)` ctor params, renaming a binder that spells a type
# parameter (it would capture it in the result type, e.g. `(Err (err err))`; fields are positional).
def xal_data_ctor_params(fields: XalSymList, ftypes: list[Any], tpset, smap, dmap, acc: XalStrList) -> XalStrList:
    if (fields is None):
        return reverse(acc)
    else:
        fn0 = xal_lean_ident(head(fields))
        fn = (("__xal_f_" + fn0) if al_truthy(xal_tparam_ident_clash_p(fn0, tpset)) else fn0)
        ft = al_list_head_or(ftypes, None)
        lt = xal_type_to_lean_inner(ft, tpset, smap, dmap, True)
        seg = ("(" + fn + " : " + lt + ")")
        return xal_data_ctor_params(tail(fields), (tail(ftypes) if pairp(ftypes) else None), tpset, smap, dmap, cons(seg, acc))

# Does a Lean identifier coincide with the Lean name of one of a declaration's type parameters?
def xal_tparam_ident_clash_p(ident, tps):
    if (not pairp(tps)):
        return None
    elif al_equal(ident, xal_lean_ident(head(tps))):
        return True
    else:
        return xal_tparam_ident_clash_p(ident, tail(tps))

# Emits all `| Ctor ... : TypeName` constructor lines of a Lean `inductive` ADT declaration.
def xal_data_variant_lines(tret_str, vs, tpset, smap, dmap, acc):
    if (vs is None):
        return bytes_concat(reverse(acc))
    else:
        v = head(vs)
        vn = xal_lean_variant_ident(al_at(v, 0))
        fields = al_at(v, 1)
        ftypes = al_at(v, 2)
        pstrs = xal_data_ctor_params(fields, ftypes, tpset, smap, dmap, None)
        line = (
            ("  | " + vn + " : " + tret_str + "\n")
            if (pstrs is None)
            else ("  | " + vn + " " + xal_join(pstrs, " ") + " : " + tret_str + "\n")
        )
        return xal_data_variant_lines(tret_str, tail(vs), tpset, smap, dmap, cons(line, acc))

# Check all variants, sharing completed type checks across their fields.
def xal_data_decidable_eq_memo(vs, tpset, smap, dmap, depth, memo):
    if (vs is None):
        return (True, memo)
    else:
        ok, next = xal_all_decidable_eq_memo(al_at(head(vs), 2), tpset, smap, dmap, depth, memo)
        if al_truthy(ok):
            return xal_data_decidable_eq_memo(tail(vs), tpset, smap, dmap, depth, next)
        else:
            return (None, next)

# Check equality eligibility for an inductive type using a fresh memo.
def xal_data_decidable_eq_p_with(vs, tpset, smap, dmap, depth):
    ok, _memo = xal_data_decidable_eq_memo(vs, tpset, smap, dmap, depth, {})
    return ok

# Emits a Lean `inductive` declaration (with `Repr` and optional `DecidableEq`) for an Alien `data` type.
def xal_emit_data(darec, smap, dmap):
    tn = al_at(darec, 0)
    tname_str = xal_lean_type_ident(tn)
    vs = al_at(darec, 1)
    tparams = al_at(darec, 2)
    tp_bind = xal_fmt_tparam_binders_loop(tparams, None)
    tret_str = (tname_str + xal_fmt_tparam_app_loop(tparams, None))
    der = (
        "  deriving Repr, DecidableEq\n\n"
        if al_truthy(xal_data_decidable_eq_p_with(vs, tparams, smap, dmap, 16))
        else "  deriving Repr\n\n"
    )
    return ("inductive " + tname_str + tp_bind + " where\n" + xal_data_variant_lines(tret_str, vs, tparams, smap, dmap, None) + der)

# Emits all topologically sorted struct and data declarations in dependency order.
def xal_emit_type_decls_loop(tdecls, smap, dmap, acc):
    if (tdecls is None):
        return bytes_concat(reverse(acc))
    else:
        td = head(tdecls)
        s = (
            xal_emit_data(tail(td), smap, dmap)
            if al_truthy(xaln_tag_p(td, sym("data")))
            else xal_emit_struct(tail(td), smap, dmap)
        )
        return xal_emit_type_decls_loop(tail(tdecls), smap, dmap, cons(s, acc))

# Non-zero divisor tracking inside vt (integer keys 0=nz-int, 1=nz-fx, disjoint from symbol keys)
# Retrieves the map of symbols proven nonzero (either unbounded int or mod-2^61 fixnum) from the value-typing env.
def xal_vt_get_nz_map(vt: dict[Any, Any], is_fx: bool) -> dict[Any, Any]:
    return al_map_get_or(vt, (1 if al_truthy(is_fx) else 0), {})

# Tests whether a variable symbol is statically known to be nonzero in the current branch.
def xal_vt_is_nz_p(vt: dict[Any, Any], sym_2: Any, is_fx: bool) -> bool:
    return (symbolp(sym_2) and al_bool((sym_2 in xal_vt_get_nz_map(vt, is_fx))))

# Records that a variable symbol is proven nonzero under the current branch condition.
def xal_vt_mark_nz(vt: dict[Any, Any], sym_2: Any, is_fx: bool) -> dict[Any, Any]:
    k = (1 if al_truthy(is_fx) else 0)
    return map_put(vt, k, map_put(xal_vt_get_nz_map(vt, is_fx), sym_2, True))

# Retrieves the map of variables proven to lie inside the 61-bit signed fixnum range from `vt`.
def xal_vt_get_fix_map(vt: dict[Any, Any]) -> dict[Any, Any]:
    return al_map_get_or(vt, 2, {})

# Tests whether a variable is statically known to be a valid 61-bit fixnum.
def xal_vt_is_fix_p(vt: dict[Any, Any], sym_2: Any) -> bool:
    return (symbolp(sym_2) and al_bool((sym_2 in xal_vt_get_fix_map(vt))))

# Records that a variable is proven to be within the 61-bit signed fixnum range.
def xal_vt_mark_fix(vt: dict[Any, Any], sym_2: Any) -> dict[Any, Any]:
    return map_put(vt, 2, map_put(xal_vt_get_fix_map(vt), sym_2, True))

# Vector bounds & integer interval tracking inside vt (integer keys:
# 3=nonneg, 4=cap-ok(i64vec), 5=lt-vlen/lt-sym alist, 6=vlen-min map,
# 7=vlen-alias alist, 9=int-bounds map, 10=le-vlen/le-sym alist,
# 11=vlen-exact map, 12=eq-vlen-pairs alist, 13=vlen-sym map)
# Maximum safe element count (2^25) accepted for `i64-vec-make` without risking runtime allocation traps.
def xal_i64vec_max_len():
    return 33554432

# Maximum safe element count accepted for `i32-vec-make` in typed vector bounds tracking.
def xal_i32vec_max_len():
    return 134217724

# Maximum safe element count accepted for `f32-vec-make` in typed vector bounds tracking.
def xal_f32vec_max_len():
    return 134217724

# Maximum safe element count (2^28) accepted for `u8-vec-make` in typed vector bounds tracking.
def xal_u8vec_max_len():
    return 268435456

# Lowest packed i64 lane, used to bound writes and reads in the extractor.
def xal_i64_min_val():
    return -9223372036854775808

# Highest packed i64 lane, used to bound writes and reads in the extractor.
def xal_i64_max_val():
    return 9223372036854775807

# Minimum signed 32-bit integer value (-2^31) used by i32 interval and wrapping checks.
def xal_i32_min_val():
    return (0 - 2147483648)

# Maximum signed 32-bit integer value (2^31 - 1) used by i32 interval and wrapping checks.
def xal_i32_max_val():
    return 2147483647

# Fetches a keyed sub-map from the `vt` refinement environment, defaulting to an empty map.
def xal_vt_get_map_k(vt: dict[Any, Any], k: int) -> dict[Any, Any]:
    return al_map_get_or(vt, k, {})

# Fetches a keyed association list (e.g. `<`/`<=` length relations) from the `vt` refinement environment.
def xal_vt_get_list_k(vt, k):
    return vt.get(k)

# Tests whether a variable is statically known to be non-negative in `vt`.
def xal_vt_is_nonneg_p(vt, sym_2):
    return (symbolp(sym_2) and al_bool((sym_2 in xal_vt_get_map_k(vt, 3))))

# Records a non-negativity fact for a variable in `vt`.
def xal_vt_mark_nonneg(vt, sym_2):
    return map_put(vt, 3, map_put(xal_vt_get_map_k(vt, 3), sym_2, True))

# Tests whether a variable is known to be within the safe `i64-vec` capacity cap.
def xal_vt_is_cap_ok_p(vt, sym_2):
    return (symbolp(sym_2) and al_bool((sym_2 in xal_vt_get_map_k(vt, 4))))

# Marks a variable as bounded below the `i64-vec` allocation limit.
def xal_vt_mark_cap_ok(vt, sym_2):
    return map_put(vt, 4, map_put(xal_vt_get_map_k(vt, 4), sym_2, True))

# Checks whether an `(a . b)` symbol pair appears in a relational fact list.
def xal_alist_has_pair_p(xs, a, b):
    if (xs is None):
        return None
    else:
        p = head(xs)
        if (al_truthy(xaln_tag_p(p, a)) and al_eq(tail(p), b)):
            return True
        else:
            return xal_alist_has_pair_p(tail(xs), a, b)

# Drops every relational pair mentioning a shadowed symbol from a `vt` association list.
def xal_alist_drop_sym(xs, sym_2, acc):
    if (xs is None):
        return reverse(acc)
    else:
        p = head(xs)
        if (al_truthy(xaln_tag_p(p, sym_2)) or al_eq(tail(p), sym_2)):
            return xal_alist_drop_sym(tail(xs), sym_2, acc)
        else:
            return xal_alist_drop_sym(tail(xs), sym_2, cons(p, acc))

# Looks up the target symbol associated with a key in a `vt` association list (e.g. vector length aliases).
def xal_alist_get_sym(xs, sym_2):
    if (xs is None):
        return None
    elif al_truthy(xaln_tag_p(head(xs), sym_2)):
        return tail(head(xs))
    else:
        return xal_alist_get_sym(tail(xs), sym_2)

# Records the strict inequality `isym < len(vsym)` (or `isym < sym`) in `vt` for vector bounds proofs.
def xal_vt_mark_lt_vlen(vt, isym, vsym):
    xs = xal_vt_get_list_k(vt, 5)
    if al_truthy(xal_alist_has_pair_p(xs, isym, vsym)):
        return vt
    else:
        return map_put(vt, 5, cons(cons(isym, vsym), xs))

# Queries whether `isym` is statically known to be strictly less than `vsym`'s length.
def xal_vt_is_lt_vlen_p(vt, isym, vsym):
    return (
        (xal_alist_has_pair_p(xal_vt_get_list_k(vt, 5), isym, vsym) if symbolp(vsym) else None)
        if symbolp(isym)
        else None
    )

# Records the non-strict inequality `isym <= len(vsym)` (or `isym <= sym`) in `vt`.
def xal_vt_mark_le_vlen(vt, isym, vsym):
    xs = xal_vt_get_list_k(vt, 10)
    if al_truthy(xal_alist_has_pair_p(xs, isym, vsym)):
        return vt
    else:
        return map_put(vt, 10, cons(cons(isym, vsym), xs))

# Queries whether `isym` is known to be `<=` (or `<`) `vsym`'s length.
def xal_vt_is_le_vlen_p(vt, isym, vsym):
    return (
        (
            al_or(
                xal_alist_has_pair_p(xal_vt_get_list_k(vt, 10), isym, vsym),
                lambda: xal_alist_has_pair_p(xal_vt_get_list_k(vt, 5), isym, vsym)
            )
            if symbolp(vsym)
            else None
        )
        if symbolp(isym)
        else None
    )

# Returns the statically known minimum length of a vector symbol, defaulting to 0.
def xal_vt_get_vlen_min(vt, vsym):
    if (not symbolp(vsym)):
        return 0
    else:
        v = (xal_vt_get_map_k(vt, 6)).get(vsym)
        if (v is None):
            return 0
        else:
            return v

# Tightens the known minimum length of a vector symbol monotonically in `vt`.
def xal_vt_mark_vlen_min(vt, vsym, k):
    m = xal_vt_get_map_k(vt, 6)
    cur = m.get(vsym)
    best = (cur if ((not (cur is None)) and (cur >= k)) else k)
    return map_put(vt, 6, map_put(m, vsym, best))

# Returns the statically known exact length of a vector symbol, or nil if unknown.
def xal_vt_get_vlen_exact(vt, vsym):
    if (not symbolp(vsym)):
        return None
    else:
        return (xal_vt_get_map_k(vt, 11)).get(vsym)

# Records an exact known length for a vector symbol and updates its minimum-length bound.
def xal_vt_mark_vlen_exact(vt, vsym, k):
    vt1 = xal_vt_mark_vlen_min(vt, vsym, k)
    return map_put(vt1, 11, map_put(xal_vt_get_map_k(vt1, 11), vsym, k))

# Records that a bound vector symbol shares the same length as an existing base vector symbol.
def xal_vt_mark_vlen_alias(vt, asym, tsym):
    xs = xal_vt_get_list_k(vt, 7)
    return map_put(vt, 7, cons(cons(asym, tsym), xs))

# Records that two vector symbols have equal length and propagates any known exact length between them.
def xal_vt_mark_eq_vlen(vt, a, b):
    if ((not symbolp(a)) or (not symbolp(b)) or al_eq(a, b)):
        return vt
    else:
        xs = xal_vt_get_list_k(vt, 12)
        vt1 = (
            vt
            if (al_truthy(xal_alist_has_pair_p(xs, a, b)) or al_truthy(xal_alist_has_pair_p(xs, b, a)))
            else map_put(vt, 12, cons(cons(a, b), xs))
        )
        ea = xal_vt_get_vlen_exact(vt1, a)
        eb = xal_vt_get_vlen_exact(vt1, b)
        if (not (ea is None)):
            return xal_vt_mark_vlen_exact(vt1, b, ea)
        elif (not (eb is None)):
            return xal_vt_mark_vlen_exact(vt1, a, eb)
        else:
            return vt1

# Returns the integer variable symbol known to equal a vector's length, if any.
def xal_vt_get_vlen_sym(vt, vsym):
    if (not symbolp(vsym)):
        return None
    else:
        return (xal_vt_get_map_k(vt, 13)).get(vsym)

# Links a vector with every other vector bound to the same symbolic length variable via `eq-vlen`.
def xal_vt_link_vlen_sym_loop(keys, m, vsym, lsym, vt):
    if (keys is None):
        return vt
    else:
        k = head(keys)
        vt1 = (xal_vt_mark_eq_vlen(vt, vsym, k) if ((not al_eq(k, vsym)) and al_eq(m.get(k), lsym)) else vt)
        return xal_vt_link_vlen_sym_loop(tail(keys), m, vsym, lsym, vt1)

# Associates a vector with its symbolic length variable and equates it with peer vectors sharing that variable.
def xal_vt_mark_vlen_sym(vt, vsym, lsym):
    if ((not symbolp(vsym)) or (not symbolp(lsym))):
        return vt
    else:
        m = xal_vt_get_map_k(vt, 13)
        m1 = map_put(m, vsym, lsym)
        vt1 = map_put(vt, 13, m1)
        return xal_vt_link_vlen_sym_loop(map_keys(m1), m1, vsym, lsym, vt1)

# Returns the `(lo . hi)` integer interval for a symbol, incorporating nonneg and capacity flags.
def xal_vt_get_ibound(vt, sym_2):
    if (not symbolp(sym_2)):
        return cons(None, None)
    else:
        b = (xal_vt_get_map_k(vt, 9)).get(sym_2)
        lo0 = (None if (b is None) else head(b))
        hi0 = (None if (b is None) else tail(b))
        lo1 = (0 if ((lo0 is None) and al_truthy(xal_vt_is_nonneg_p(vt, sym_2))) else lo0)
        hi1 = (xal_i64vec_max_len() if ((hi0 is None) and al_truthy(xal_vt_is_cap_ok_p(vt, sym_2))) else hi0)
        return cons(lo1, hi1)

# Intersects a symbol's integer interval with `[nlo, nhi]` and updates derived nonneg and capacity flags.
def xal_vt_refine_ibound(vt, sym_2, nlo, nhi):
    if (not symbolp(sym_2)):
        return vt
    else:
        cur = xal_vt_get_ibound(vt, sym_2)
        clo = head(cur)
        chi = tail(cur)
        lo = (clo if (nlo is None) else (nlo if (clo is None) else (clo if (clo >= nlo) else nlo)))
        hi = (chi if (nhi is None) else (nhi if (chi is None) else (chi if (chi <= nhi) else nhi)))
        vt1 = map_put(vt, 9, map_put(xal_vt_get_map_k(vt, 9), sym_2, cons(lo, hi)))
        vt2 = (xal_vt_mark_nonneg(vt1, sym_2) if ((not (lo is None)) and (lo >= 0)) else vt1)
        if ((not (hi is None)) and (hi <= xal_i64vec_max_len())):
            return xal_vt_mark_cap_ok(vt2, sym_2)
        else:
            return vt2

# Removes any `vlen-sym` entry whose vector key or length-variable value is shadowed by a new binding.
def xal_map_drop_vlen_sym_val(keys, m, sym_2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        v = m.get(k)
        if (al_eq(k, sym_2) or al_eq(v, sym_2)):
            return xal_map_drop_vlen_sym_val(tail(keys), m, sym_2, acc)
        else:
            return xal_map_drop_vlen_sym_val(tail(keys), m, sym_2, map_put(acc, k, v))

# Invalidates all refinement facts (nonzero, fixnum, bounds, length aliases) mentioning a newly shadowed variable.
def xal_vt_clear_nz(vt, sym_2):
    m0 = xal_vt_get_nz_map(vt, None)
    m1 = xal_vt_get_nz_map(vt, True)
    m2 = xal_vt_get_fix_map(vt)
    m3 = xal_vt_get_map_k(vt, 3)
    m4 = xal_vt_get_map_k(vt, 4)
    l5 = xal_vt_get_list_k(vt, 5)
    m6 = xal_vt_get_map_k(vt, 6)
    l7 = xal_vt_get_list_k(vt, 7)
    m9 = xal_vt_get_map_k(vt, 9)
    l10 = xal_vt_get_list_k(vt, 10)
    m11 = xal_vt_get_map_k(vt, 11)
    l12 = xal_vt_get_list_k(vt, 12)
    m13 = xal_vt_get_map_k(vt, 13)
    vt1 = (map_put(vt, 0, map_del(m0, sym_2)) if (sym_2 in m0) else vt)
    vt2 = (map_put(vt1, 1, map_del(m1, sym_2)) if (sym_2 in m1) else vt1)
    vt3 = (map_put(vt2, 2, map_del(m2, sym_2)) if (sym_2 in m2) else vt2)
    vt4 = (map_put(vt3, 3, map_del(m3, sym_2)) if (sym_2 in m3) else vt3)
    vt5 = (map_put(vt4, 4, map_del(m4, sym_2)) if (sym_2 in m4) else vt4)
    vt6 = (vt5 if (l5 is None) else map_put(vt5, 5, xal_alist_drop_sym(l5, sym_2, None)))
    vt7 = (map_put(vt6, 6, map_del(m6, sym_2)) if (sym_2 in m6) else vt6)
    vt8 = (vt7 if (l7 is None) else map_put(vt7, 7, xal_alist_drop_sym(l7, sym_2, None)))
    vt9 = (map_put(vt8, 9, map_del(m9, sym_2)) if (sym_2 in m9) else vt8)
    vt10 = (vt9 if (l10 is None) else map_put(vt9, 10, xal_alist_drop_sym(l10, sym_2, None)))
    vt11 = (map_put(vt10, 11, map_del(m11, sym_2)) if (sym_2 in m11) else vt10)
    vt12 = (vt11 if (l12 is None) else map_put(vt11, 12, xal_alist_drop_sym(l12, sym_2, None)))
    vt13 = (
        vt12
        if (map_keys(m13) is None)
        else map_put(vt12, 13, xal_map_drop_vlen_sym_val(map_keys(m13), m13, sym_2, {}))
    )
    if (sym_2 in vt13):
        return map_del(vt13, sym_2)
    else:
        return vt13

# Clears refinement facts for a list of newly bound symbols to keep lexical shadowing sound.
def xal_vt_clear_syms(vt, syms):
    if (syms is None):
        return vt
    else:
        return xal_vt_clear_syms(xal_vt_clear_nz(vt, head(syms)), tail(syms))

# Binds a variable to a type kind in `vt` after clearing stale refinement facts for that symbol.
def xal_vt_put_var(vt, sym_2, kind):
    return map_put(xal_vt_clear_nz(vt, sym_2), sym_2, kind)

# Returns the maximum runtime element capacity associated with a typed vector length primitive.
def xal_vec_len_op_max(hd):
    if al_eq(hd, sym("i64-vec-len")):
        return xal_i64vec_max_len()
    elif (al_eq(hd, sym("i32-vec-len")) or al_eq(hd, sym("f32-vec-len"))):
        return xal_i32vec_max_len()
    elif al_eq(hd, sym("u8-vec-len")):
        return xal_u8vec_max_len()
    else:
        return None

# Traces length-preserving vector updates (`*-vec-set`, `*-vec-add`, `f32-vec-scale`) back to their base vector symbol.
def xal_vec_base_sym(vexpr, vt):
    if symbolp(vexpr):
        al = xal_alist_get_sym(xal_vt_get_list_k(vt, 7), vexpr)
        if (al is None):
            return vexpr
        else:
            return al
    elif (pairp(vexpr) and al_truthy(xal_proper_list_p(vexpr))):
        hd = head(vexpr)
        alen = xal_proper_list_len(vexpr)
        if (((al_eq(hd, sym("i64-vec-set")) or
                    al_eq(hd, sym("i32-vec-set")) or
                    al_eq(hd, sym("u8-vec-set")) or
                    al_eq(hd, sym("f32-vec-set"))) and
                al_num_eq(alen, 4)) or
            ((al_eq(hd, sym("i32-vec-add")) or
                    al_eq(hd, sym("f32-vec-add")) or
                    al_eq(hd, sym("f32-vec-scale"))) and
                al_num_eq(alen, 3))):
            return xal_vec_base_sym(nth(1, vexpr), vt)
        else:
            return None
    else:
        return None

# Alias delegating base-vector symbol resolution to `xal-vec-base-sym`.
def xal_i64vec_base_sym(vexpr, vt):
    return xal_vec_base_sym(vexpr, vt)

# Extracts the underlying vector symbol from a `(len v)` or `(*-vec-len v)` expression.
def xal_vec_len_expr_sym(expr, vt):
    if (pairp(expr) and
        al_truthy(xal_proper_list_p(expr)) and
        al_num_eq(xal_proper_list_len(expr), 2) and
        (al_truthy(xaln_tag_p(expr, sym("i64-vec-len"))) or
            al_truthy(xaln_tag_p(expr, sym("i32-vec-len"))) or
            al_truthy(xaln_tag_p(expr, sym("u8-vec-len"))) or
            al_truthy(xaln_tag_p(expr, sym("f32-vec-len"))) or
            al_truthy(xaln_tag_p(expr, sym("len"))))):
        return xal_vec_base_sym(nth(1, expr), vt)
    else:
        return None

# Alias delegating length-expression vector symbol extraction to `xal-vec-len-expr-sym`.
def xal_i64vec_len_expr_sym(expr, vt):
    return xal_vec_len_expr_sym(expr, vt)

# Extracts an integer constant value from a numeric literal or unary `(- n)` literal.
def xal_const_int_val(e):
    if numberp(e):
        return e
    elif (pairp(e) and
        al_truthy(xaln_tag_p(e, sym("-"))) and
        pairp(tail(e)) and
        (tail(tail(e)) is None) and
        numberp(head(tail(e)))):
        return (0 - head(tail(e)))
    else:
        return None

# Ensures a constant used in fixnum comparison refinement lies within the 61-bit signed fixnum range.
def xal_safe_const_for_cmp(c, is_fx):
    return (
        (
            (lambda half: (al_bool((c >= (0 - half))) and al_bool((c < half))))(xal_fx_half_const())
            if al_truthy(is_fx)
            else True
        )
        if numberp(c)
        else None
    )

# Checks whether a non-nil interval endpoint can soundly refine a fixnum or unbounded integer comparison.
def xal_safe_bound_for_cmp(c, is_fx):
    if (c is None):
        return None
    elif al_truthy(is_fx):
        return xal_safe_const_for_cmp(c, True)
    else:
        return True

# Performs lightweight interval analysis over integer arithmetic, typed vector reads, lengths, and `if` branches.
def xal_expr_ibound(expr, vt):
    if numberp(expr):
        return cons(expr, expr)
    elif symbolp(expr):
        return xal_vt_get_ibound(vt, expr)
    elif (pairp(expr) and al_truthy(xal_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        alen = xal_proper_list_len(expr)
        if (al_eq(hd, sym("-")) and al_num_eq(alen, 2)):
            b = xal_expr_ibound(nth(1, expr), vt)
            return cons((None if (tail(b) is None) else (0 - tail(b))), (None if (head(b) is None) else (0 - head(b))))
        elif (al_eq(hd, sym("+")) and al_num_eq(alen, 3)):
            ba = xal_expr_ibound(nth(1, expr), vt)
            bb = xal_expr_ibound(nth(2, expr), vt)
            return cons(
                (None if ((head(ba) is None) or (head(bb) is None)) else (head(ba) + head(bb))),
                (None if ((tail(ba) is None) or (tail(bb) is None)) else (tail(ba) + tail(bb)))
            )
        elif (al_eq(hd, sym("-")) and al_num_eq(alen, 3)):
            ba = xal_expr_ibound(nth(1, expr), vt)
            bb = xal_expr_ibound(nth(2, expr), vt)
            return cons(
                (None if ((head(ba) is None) or (tail(bb) is None)) else (head(ba) - tail(bb))),
                (None if ((tail(ba) is None) or (head(bb) is None)) else (tail(ba) - head(bb)))
            )
        elif (al_eq(hd, sym("u8-vec-ref")) and al_num_eq(alen, 3)):
            return cons(0, 255)
        elif (al_eq(hd, sym("i64-vec-ref")) and al_num_eq(alen, 3)):
            return cons(xal_i64_min_val(), xal_i64_max_val())
        elif (al_eq(hd, sym("i32-vec-ref")) and al_num_eq(alen, 3)):
            return cons(xal_i32_min_val(), xal_i32_max_val())
        else:
            lmax = (xal_vec_len_op_max(hd) if al_num_eq(alen, 2) else None)
            if (not (lmax is None)):
                r = xal_vec_known_len_range(nth(1, expr), vt)
                if (not (tail(r) is None)):
                    return cons(tail(r), tail(r))
                else:
                    return cons(head(r), lmax)
            elif ((al_eq(hd, sym("len")) or al_eq(hd, sym("length")) or al_eq(hd, sym("string-length"))) and
                al_num_eq(alen, 2)):
                return cons(0, None)
            elif (al_eq(hd, sym("if")) and al_num_eq(alen, 4)):
                bt = xal_expr_ibound(nth(2, expr), xal_vt_add_nz_from_pred(nth(1, expr), vt))
                bf = xal_expr_ibound(nth(3, expr), xal_vt_add_nz_from_pred([sym("not"), nth(1, expr)], vt))
                lo = (None if ((head(bt) is None) or (head(bf) is None)) else (head(bt) if (head(bt) <= head(bf)) else head(bf)))
                hi = (None if ((tail(bt) is None) or (tail(bf) is None)) else (tail(bt) if (tail(bt) >= tail(bf)) else tail(bf)))
                return cons(lo, hi)
            else:
                return cons(None, None)
    else:
        return cons(None, None)

# Returns the maximum safe allocation length for a typed `*-vec-make` constructor.
def xal_vec_make_max(hd):
    if al_eq(hd, sym("i64-vec-make")):
        return xal_i64vec_max_len()
    elif (al_eq(hd, sym("i32-vec-make")) or al_eq(hd, sym("f32-vec-make"))):
        return xal_i32vec_max_len()
    elif al_eq(hd, sym("u8-vec-make")):
        return xal_u8vec_max_len()
    else:
        return None

# Extracts compile-time element expressions from a quoted list or `(list ...)` literal for `*-vec-from-list` checks.
def xal_literal_list_elems(expr):
    if (expr is None):
        return cons(True, None)
    elif (pairp(expr) and al_truthy(xal_proper_list_p(expr))):
        hd = head(expr)
        if (al_eq(hd, sym("quote")) and pairp(tail(expr)) and (tail(tail(expr)) is None)):
            q = head(tail(expr))
            if ((q is None) or (pairp(q) and al_truthy(xal_proper_list_p(q)))):
                return cons(True, q)
            else:
                return cons(None, None)
        elif al_eq(hd, sym("list")):
            return cons(True, tail(expr))
        else:
            return cons(None, None)
    else:
        return cons(None, None)

# Returns the maximum safe length accepted for a typed `*-vec-from-list` constructor.
def xal_vec_from_list_max(hd):
    if al_eq(hd, sym("i64-vec-from-list")):
        return xal_i64vec_max_len()
    elif (al_eq(hd, sym("i32-vec-from-list")) or al_eq(hd, sym("f32-vec-from-list"))):
        return xal_i32vec_max_len()
    elif al_eq(hd, sym("u8-vec-from-list")):
        return xal_u8vec_max_len()
    else:
        return None

# Computes `(min-len . exact-len)` for a typed vector expression across constructors, aliases, and length-preserving ops.
def xal_vec_known_len_range(vexpr, vt):
    if symbolp(vexpr):
        al0 = xal_alist_get_sym(xal_vt_get_list_k(vt, 7), vexpr)
        al = (vexpr if (al0 is None) else al0)
        d = xal_vt_get_vlen_min(vt, vexpr)
        a = xal_vt_get_vlen_min(vt, al)
        ml = (d if (d >= a) else a)
        ed = xal_vt_get_vlen_exact(vt, vexpr)
        ea = xal_vt_get_vlen_exact(vt, al)
        ex = (ed if (not (ed is None)) else ea)
        ml2 = (ex if ((not (ex is None)) and (ex > ml)) else ml)
        return cons(ml2, ex)
    elif (pairp(vexpr) and al_truthy(xal_proper_list_p(vexpr))):
        hd = head(vexpr)
        alen = xal_proper_list_len(vexpr)
        mmax = (xal_vec_make_max(hd) if al_num_eq(alen, 3) else None)
        if (not (mmax is None)):
            nb = xal_expr_ibound(nth(1, vexpr), vt)
            lo = head(nb)
            hi = tail(nb)
            if ((not (lo is None)) and (lo >= 0) and (not (hi is None)) and (hi <= mmax)):
                return cons(lo, (lo if al_num_eq(lo, hi) else None))
            else:
                return cons(0, None)
        else:
            flmax = (xal_vec_from_list_max(hd) if al_num_eq(alen, 2) else None)
            if (not (flmax is None)):
                lr = xal_literal_list_elems(nth(1, vexpr))
                if al_truthy(head(lr)):
                    k = xal_proper_list_len(tail(lr))
                    if ((k >= 0) and (k <= flmax)):
                        return cons(k, k)
                    else:
                        return cons(0, None)
                else:
                    return cons(0, None)
            elif (((al_eq(hd, sym("i64-vec-set")) or
                        al_eq(hd, sym("i32-vec-set")) or
                        al_eq(hd, sym("u8-vec-set")) or
                        al_eq(hd, sym("f32-vec-set"))) and
                    al_num_eq(alen, 4)) or
                (al_eq(hd, sym("f32-vec-scale")) and al_num_eq(alen, 3))):
                return xal_vec_known_len_range(nth(1, vexpr), vt)
            elif ((al_eq(hd, sym("i32-vec-add")) or al_eq(hd, sym("f32-vec-add"))) and al_num_eq(alen, 3)):
                ra = xal_vec_known_len_range(nth(1, vexpr), vt)
                rb = xal_vec_known_len_range(nth(2, vexpr), vt)
                ml = (head(ra) if (head(ra) >= head(rb)) else head(rb))
                ex = (tail(ra) if (not (tail(ra) is None)) else tail(rb))
                return cons(ml, ex)
            else:
                return cons(0, None)
    else:
        return cons(0, None)

# Returns the statically guaranteed minimum length of a vector expression.
def xal_i64vec_known_min_len(vexpr, vt):
    return head(xal_vec_known_len_range(vexpr, vt))

# Recovers a symbolic integer variable known to equal a vector expression's length.
def xal_vec_expr_len_sym(vexpr, vt):
    bs = xal_vec_base_sym(vexpr, vt)
    s1 = (xal_vt_get_vlen_sym(vt, vexpr) if symbolp(vexpr) else None)
    if (not (s1 is None)):
        return s1
    else:
        s2 = (xal_vt_get_vlen_sym(vt, bs) if (not (bs is None)) else None)
        if (not (s2 is None)):
            return s2
        elif (pairp(vexpr) and al_truthy(xal_proper_list_p(vexpr))):
            hd = head(vexpr)
            alen = xal_proper_list_len(vexpr)
            if (al_num_eq(alen, 3) and (not (xal_vec_make_max(hd) is None)) and symbolp(nth(1, vexpr))):
                return nth(1, vexpr)
            elif (((al_eq(hd, sym("i64-vec-set")) or
                        al_eq(hd, sym("i32-vec-set")) or
                        al_eq(hd, sym("u8-vec-set")) or
                        al_eq(hd, sym("f32-vec-set"))) and
                    al_num_eq(alen, 4)) or
                ((al_eq(hd, sym("i32-vec-add")) or
                        al_eq(hd, sym("f32-vec-add")) or
                        al_eq(hd, sym("f32-vec-scale"))) and
                    al_num_eq(alen, 3))):
                return xal_vec_expr_len_sym(nth(1, vexpr), vt)
            else:
                return None
        else:
            return None

# Runs BFS over equal-length vector pairs in `vt` to decide whether two vectors share equal length transitively.
def xal_eq_vlen_reach_loop(work, visited, target, pairs):
    if (work is None):
        return None
    else:
        cur = head(work)
        rem = tail(work)
        if al_eq(cur, target):
            return True
        elif (cur in visited):
            return xal_eq_vlen_reach_loop(rem, visited, target, pairs)
        else:
            next = xal_eq_vlen_neighbors(pairs, cur, rem)
            return xal_eq_vlen_reach_loop(next, map_put(visited, cur, True), target, pairs)

# Collects direct undirected neighbors of a vector symbol in the `eq-vlen` pair graph.
def xal_eq_vlen_neighbors(pairs, cur, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        a = head(p)
        b = tail(p)
        acc1 = (cons(b, acc) if al_eq(a, cur) else (cons(a, acc) if al_eq(b, cur) else acc))
        return xal_eq_vlen_neighbors(tail(pairs), cur, acc1)

# Proves that two typed vectors have identical length (by exact size, base alias, `eq-vlen` graph, or shared len var).
def xal_vec_same_len_p(va, vb, vt):
    ra = xal_vec_known_len_range(va, vt)
    rb = xal_vec_known_len_range(vb, vt)
    if ((not (tail(ra) is None)) and (not (tail(rb) is None)) and al_num_eq(tail(ra), tail(rb))):
        return True
    else:
        ba = xal_vec_base_sym(va, vt)
        bb = xal_vec_base_sym(vb, vt)
        if ((not (ba is None)) and
            (not (bb is None)) and
            (al_eq(ba, bb) or al_truthy(xal_eq_vlen_reach_loop([ba], {}, bb, xal_vt_get_list_k(vt, 12))))):
            return True
        else:
            sa = xal_vec_expr_len_sym(va, vt)
            sb = xal_vec_expr_len_sym(vb, vt)
            return (al_bool((not (sa is None))) and (al_bool((not (sb is None))) and al_eq(sa, sb)))

# Transfers vector length ranges, aliases, length symbols, and integer intervals onto a newly bound `let`/`let*` variable.
def xal_vt_bind_i64vec_info_in(vt, sym_2, val_expr, ev_vt, bound_set):
    rg = xal_vec_known_len_range(val_expr, ev_vt)
    ml = head(rg)
    ex = tail(rg)
    bs = xal_vec_base_sym(val_expr, ev_vt)
    lsym = xal_vec_expr_len_sym(val_expr, ev_vt)
    vt1 = (xal_vt_mark_vlen_min(vt, sym_2, ml) if (ml > 0) else vt)
    vt2 = (xal_vt_mark_vlen_exact(vt1, sym_2, ex) if (not (ex is None)) else vt1)
    vt3 = (
        xal_vt_mark_vlen_alias(vt2, sym_2, bs)
        if ((not (bs is None)) and
            (not al_eq(bs, sym_2)) and
            ((bound_set is None) or (not (bs in bound_set))))
        else vt2
    )
    vt4 = (
        xal_vt_mark_vlen_sym(vt3, sym_2, lsym)
        if ((not (lsym is None)) and
            (not al_eq(lsym, sym_2)) and
            ((bound_set is None) or (not (lsym in bound_set))))
        else vt3
    )
    vt5 = (
        (
            lambda arg1:
                (
                    lambda varg:
                        (
                            xal_vt_mark_vlen_sym(vt4, varg, sym_2)
                            if ((not (varg is None)) and
                                (not al_eq(varg, sym_2)) and
                                ((bound_set is None) or
                                    ((not (varg in bound_set)) and (not (symbolp(arg1) and (arg1 in bound_set))))))
                            else vt4
                        )
                )(xal_vec_base_sym(arg1, ev_vt))
        )(nth(1, val_expr))
        if (pairp(val_expr) and
            al_truthy(xal_proper_list_p(val_expr)) and
            al_num_eq(xal_proper_list_len(val_expr), 2) and
            (not (xal_vec_len_op_max(head(val_expr)) is None)))
        else vt4
    )
    ib = xal_expr_ibound(val_expr, ev_vt)
    if ((bs is None) and ((not (head(ib) is None)) or (not (tail(ib) is None)))):
        return xal_vt_refine_ibound(vt5, sym_2, head(ib), tail(ib))
    else:
        return vt5

# Convenience wrapper propagating vector/interval facts for a single sequential binding.
def xal_vt_bind_i64vec_info(vt, sym_2, val_expr, ev_vt):
    return xal_vt_bind_i64vec_info_in(vt, sym_2, val_expr, ev_vt, None)

# Refines integer intervals, vector minimum/exact lengths, and `<`/`<=`/`=` vector relations from a comparison branch.
def xal_vt_add_cmp_bounds(hd, a, b, is_fx, vt):
    al = xal_vec_len_expr_sym(a, vt)
    bl = xal_vec_len_expr_sym(b, vt)
    ba = xal_expr_ibound(a, vt)
    bb = xal_expr_ibound(b, vt)
    blo = (head(bb) if al_truthy(xal_safe_bound_for_cmp(head(bb), is_fx)) else None)
    bhi = (tail(bb) if al_truthy(xal_safe_bound_for_cmp(tail(bb), is_fx)) else None)
    alo = (head(ba) if al_truthy(xal_safe_bound_for_cmp(head(ba), is_fx)) else None)
    ahi = (tail(ba) if al_truthy(xal_safe_bound_for_cmp(tail(ba), is_fx)) else None)
    if (al_eq(hd, sym(">=")) or al_eq(hd, sym("fx>="))):
        vt1 = (xal_vt_refine_ibound(vt, a, blo, None) if (symbolp(a) and (not (blo is None))) else vt)
        vt2 = (xal_vt_refine_ibound(vt1, b, None, ahi) if (symbolp(b) and (not (ahi is None))) else vt1)
        vt3 = (
            xal_vt_mark_vlen_min(vt2, al, blo)
            if ((not (al is None)) and (not (blo is None)) and (blo >= 1))
            else vt2
        )
        vt4 = (xal_vt_mark_le_vlen(vt3, b, al) if ((not (al is None)) and symbolp(b)) else vt3)
        if (symbolp(a) and symbolp(b)):
            return xal_vt_mark_le_vlen(vt4, b, a)
        else:
            return vt4
    elif (al_eq(hd, sym(">")) or al_eq(hd, sym("fx>"))):
        vt1 = (xal_vt_refine_ibound(vt, a, (blo + 1), None) if (symbolp(a) and (not (blo is None))) else vt)
        vt2 = (xal_vt_refine_ibound(vt1, b, None, (ahi - 1)) if (symbolp(b) and (not (ahi is None))) else vt1)
        vt3 = (
            xal_vt_mark_le_vlen(xal_vt_mark_lt_vlen(vt2, b, al), b, al)
            if ((not (al is None)) and symbolp(b))
            else vt2
        )
        vt4 = (
            xal_vt_mark_le_vlen(xal_vt_mark_lt_vlen(vt3, b, a), b, a)
            if (symbolp(a) and symbolp(b))
            else vt3
        )
        if ((not (al is None)) and (not (blo is None)) and (blo >= 0)):
            return xal_vt_mark_vlen_min(vt4, al, (blo + 1))
        else:
            return vt4
    elif (al_eq(hd, sym("<=")) or al_eq(hd, sym("fx<="))):
        return xal_vt_add_cmp_bounds((sym("fx>=") if al_truthy(is_fx) else sym(">=")), b, a, is_fx, vt)
    elif (al_eq(hd, sym("<")) or al_eq(hd, sym("fx<"))):
        return xal_vt_add_cmp_bounds((sym("fx>") if al_truthy(is_fx) else sym(">")), b, a, is_fx, vt)
    elif (al_eq(hd, sym("=")) or al_eq(hd, sym("fx="))):
        vt1 = xal_vt_add_cmp_bounds((sym("fx>=") if al_truthy(is_fx) else sym(">=")), a, b, is_fx, vt)
        vt2 = xal_vt_add_cmp_bounds((sym("fx>=") if al_truthy(is_fx) else sym(">=")), b, a, is_fx, vt1)
        vt3 = (xal_vt_mark_eq_vlen(vt2, al, bl) if ((not (al is None)) and (not (bl is None))) else vt2)
        vt4 = (xal_vt_mark_vlen_sym(vt3, al, b) if ((not (al is None)) and symbolp(b)) else vt3)
        vt5 = (xal_vt_mark_vlen_sym(vt4, bl, a) if ((not (bl is None)) and symbolp(a)) else vt4)
        vt6 = (
            xal_vt_mark_vlen_exact(vt5, al, blo)
            if ((not (al is None)) and
                (not (blo is None)) and
                (not (bhi is None)) and
                al_num_eq(blo, bhi) and
                (blo >= 0))
            else vt5
        )
        if ((not (bl is None)) and
            (not (alo is None)) and
            (not (ahi is None)) and
            al_num_eq(alo, ahi) and
            (alo >= 0)):
            return xal_vt_mark_vlen_exact(vt6, bl, alo)
        else:
            return vt6
    else:
        return vt

# Checks that every operand in an argument list is statically proven to stay within the 61-bit fixnum range.
def xal_fix61_expr_list_p(args, vt):
    if (args is None):
        return True
    elif al_truthy(xal_fix61_expr_p(head(args), vt)):
        return xal_fix61_expr_list_p(tail(args), vt)
    else:
        return None

# Checks whether an expression is guaranteed to produce a 61-bit signed fixnum (preventing runtime trap mismatch).
def xal_fix61_expr_p(expr, vt):
    if numberp(expr):
        return xal_safe_const_for_cmp(expr, True)
    elif symbolp(expr):
        return xal_vt_is_fix_p(vt, expr)
    elif (pairp(expr) and al_truthy(xal_proper_list_p(expr)) and symbolp(head(expr))):
        hd = head(expr)
        args = tail(expr)
        if (not (xal_fx_bin_int_fn(hd) is None)):
            return xal_fix61_expr_list_p(args, vt)
        elif (al_eq(hd, sym("if")) and al_num_eq(xal_proper_list_len(args), 3)):
            return (xal_fix61_expr_p(nth(2, args), vt) if al_truthy(xal_fix61_expr_p(nth(1, args), vt)) else None)
        else:
            return None
    else:
        return None

# Applies De Morgan's law on `(not (or a b ...))` to record negated refinement facts for every disjunct.
def xal_vt_add_nz_from_not_or(args, vt):
    if (args is None):
        return vt
    else:
        return xal_vt_add_nz_from_not_or(tail(args), xal_vt_add_nz_from_pred([sym("not"), head(args)], vt))

# Folds a conjunction of predicate expressions into `vt` to refine nonzero, interval, and vector-length facts.
def xal_vt_add_nz_from_preds(preds, vt):
    if (preds is None):
        return vt
    else:
        return xal_vt_add_nz_from_preds(tail(preds), xal_vt_add_nz_from_pred(head(preds), vt))

# Extracts nonzero-divisor and comparison-bound refinements from a branch condition or `requires` predicate.
def xal_vt_add_nz_from_pred(pred, vt):
    if (not (pairp(pred) and al_truthy(xal_proper_list_p(pred)) and symbolp(head(pred)))):
        return vt
    else:
        hd = head(pred)
        args = tail(pred)
        len_2 = xal_proper_list_len(args)
        if al_eq(hd, sym("and")):
            return xal_vt_add_nz_from_preds(args, vt)
        elif (al_eq(hd, sym("not")) and al_num_eq(len_2, 1)):
            inner = head(args)
            if (not (pairp(inner) and al_truthy(xal_proper_list_p(inner)) and symbolp(head(inner)))):
                return vt
            else:
                ihd = head(inner)
                iargs = tail(inner)
                ilen = xal_proper_list_len(tail(inner))
                if (al_eq(ihd, sym("not")) and al_num_eq(ilen, 1)):
                    return xal_vt_add_nz_from_pred(head(iargs), vt)
                elif al_eq(ihd, sym("or")):
                    return xal_vt_add_nz_from_not_or(iargs, vt)
                elif ((al_eq(ihd, sym("=")) or al_eq(ihd, sym("fx="))) and al_num_eq(ilen, 2)):
                    a = nth(0, iargs)
                    b = nth(1, iargs)
                    is_fx = al_eq(ihd, sym("fx="))
                    if (symbolp(a) and al_truthy(xal_zero_lit_p(b, is_fx))):
                        return xal_vt_mark_nz(vt, a, is_fx)
                    elif (symbolp(b) and al_truthy(xal_zero_lit_p(a, is_fx))):
                        return xal_vt_mark_nz(vt, b, is_fx)
                    else:
                        return vt
                elif (al_eq(ihd, sym("<=")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym(">"), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym("fx<=")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym("fx>"), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym(">=")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym("<"), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym("fx>=")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym("fx<"), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym("<")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym(">="), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym("fx<")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym("fx>="), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym(">")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym("<="), nth(0, iargs), nth(1, iargs)], vt)
                elif (al_eq(ihd, sym("fx>")) and al_num_eq(ilen, 2)):
                    return xal_vt_add_nz_from_pred([sym("fx<="), nth(0, iargs), nth(1, iargs)], vt)
                else:
                    return vt
        elif al_num_eq(len_2, 2):
            a = nth(0, args)
            b = nth(1, args)
            is_fx = xal_fx_cmp_op_p(hd)
            vt1 = ((xal_vt_mark_nz(vt, a, is_fx) if (symbolp(a) and al_truthy(xal_safe_const_for_cmp(b, is_fx)) and (b >= 0)) else (xal_vt_mark_nz(vt, b, is_fx) if (symbolp(b) and al_truthy(xal_safe_const_for_cmp(a, is_fx)) and (a <= 0)) else vt)) if (al_eq(hd, sym(">")) or al_eq(hd, sym("fx>"))) else ((xal_vt_mark_nz(vt, a, is_fx) if (symbolp(a) and al_truthy(xal_safe_const_for_cmp(b, is_fx)) and (b <= 0)) else (xal_vt_mark_nz(vt, b, is_fx) if (symbolp(b) and al_truthy(xal_safe_const_for_cmp(a, is_fx)) and (a >= 0)) else vt)) if (al_eq(hd, sym("<")) or al_eq(hd, sym("fx<"))) else ((xal_vt_mark_nz(vt, a, is_fx) if (symbolp(a) and al_truthy(xal_safe_const_for_cmp(b, is_fx)) and (b >= 1)) else (xal_vt_mark_nz(vt, b, is_fx) if (symbolp(b) and al_truthy(xal_safe_const_for_cmp(a, is_fx)) and (a <= -1)) else vt)) if (al_eq(hd, sym(">=")) or al_eq(hd, sym("fx>="))) else ((xal_vt_mark_nz(vt, a, is_fx) if (symbolp(a) and al_truthy(xal_safe_const_for_cmp(b, is_fx)) and (b <= -1)) else (xal_vt_mark_nz(vt, b, is_fx) if (symbolp(b) and al_truthy(xal_safe_const_for_cmp(a, is_fx)) and (a >= 1)) else vt)) if (al_eq(hd, sym("<=")) or al_eq(hd, sym("fx<="))) else ((xal_vt_mark_nz(vt, a, is_fx) if (symbolp(a) and al_truthy(xal_nonzero_lit_p(b, is_fx))) else (xal_vt_mark_nz(vt, b, is_fx) if (symbolp(b) and al_truthy(xal_nonzero_lit_p(a, is_fx))) else vt)) if (al_eq(hd, sym("=")) or al_eq(hd, sym("fx="))) else vt)))))
            return xal_vt_add_cmp_bounds(hd, a, b, is_fx, vt1)
        else:
            return vt

# Verifies that a division/modulo divisor is statically known nonzero (unbounded or mod-2^61 for fixnum ops).
def xal_div_divisor_safe_p(dexpr, vt, is_fx):
    if numberp(dexpr):
        return xal_nonzero_lit_p(dexpr, is_fx)
    elif symbolp(dexpr):
        return xal_vt_is_nz_p(vt, dexpr, is_fx)
    else:
        return None

# Checks that a `*-vec-make` length argument is statically proven to lie in `[0, maxcap]`.
def xal_vec_len_arg_safe_p(nexpr, maxcap, vt):
    b = xal_expr_ibound(nexpr, vt)
    return (
        al_bool((not (head(b) is None))) and
        (
            al_bool((head(b) >= 0)) and
            (al_bool((not (tail(b) is None))) and al_bool((tail(b) <= maxcap)))
        )
    )

# Proves a packed lane is either a fixnum or an integer within the full signed 64-bit range.
def xal_i64_val_safe_p(vexpr, vt):
    return al_or(
        xal_fix61_expr_p(vexpr, vt),
        lambda: (
            lambda b:
                (
                    al_bool((not (head(b) is None))) and
                    (
                        al_bool((head(b) >= xal_i64_min_val())) and
                        (al_bool((not (tail(b) is None))) and al_bool((tail(b) <= xal_i64_max_val())))
                    )
                )
        )(xal_expr_ibound(vexpr, vt))
    )

# Verifies that an integer expression's interval fits inside signed 32-bit `[-2^31, 2^31-1]` without wrapping mismatch.
def xal_i32_val_safe_p(vexpr, vt):
    b = xal_expr_ibound(vexpr, vt)
    return (
        al_bool((not (head(b) is None))) and
        (
            al_bool((head(b) >= xal_i32_min_val())) and
            (al_bool((not (tail(b) is None))) and al_bool((tail(b) <= xal_i32_max_val())))
        )
    )

# Verifies that an integer expression's interval fits inside unsigned byte range `[0, 255]`.
def xal_u8_val_safe_p(vexpr, vt):
    b = xal_expr_ibound(vexpr, vt)
    return (
        al_bool((not (head(b) is None))) and
        (al_bool((head(b) >= 0)) and (al_bool((not (tail(b) is None))) and al_bool((tail(b) <= 255))))
    )

# Verifies that every operand of an arithmetic expression can safely convert to a runtime float value.
def xal_f32_args_safe_p(args, vt):
    if (args is None):
        return True
    elif al_truthy(xal_f32_val_safe_p(head(args), vt)):
        return xal_f32_args_safe_p(tail(args), vt)
    else:
        return None

# Checks that an expression is statically known numeric and trap-free so f32 conversion matches the Lean model.
def xal_f32_val_safe_p(vexpr, vt):
    if numberp(vexpr):
        return True
    elif symbolp(vexpr):
        k = vt.get(vexpr)
        return (
            True
            if al_eq(k, sym("float"))
            else (
                True
                if al_eq(k, sym("int"))
                else al_or(
                    xal_vt_is_fix_p(vt, vexpr),
                    lambda: (
                        al_bool((not (head(xal_vt_get_ibound(vt, vexpr)) is None))) or
                        al_bool((not (tail(xal_vt_get_ibound(vt, vexpr)) is None)))
                    )
                )
            )
        )
    elif (pairp(vexpr) and al_truthy(xal_proper_list_p(vexpr)) and symbolp(head(vexpr))):
        hd = head(vexpr)
        args = tail(vexpr)
        alen = xal_proper_list_len(args)
        if (al_eq(hd, sym("+")) or al_eq(hd, sym("*"))):
            return xal_f32_args_safe_p(args, vt)
        elif al_eq(hd, sym("-")):
            return (xal_f32_args_safe_p(args, vt) if (alen >= 1) else None)
        elif (al_eq(hd, sym("/")) or al_eq(hd, sym("mod"))):
            return (
                (
                    (
                        xal_div_divisor_safe_p(nth(1, args), vt, None)
                        if al_truthy(xal_f32_val_safe_p(nth(1, args), vt))
                        else None
                    )
                    if al_truthy(xal_f32_val_safe_p(nth(0, args), vt))
                    else None
                )
                if al_num_eq(alen, 2)
                else None
            )
        elif (al_eq(hd, sym("f32-vec-ref")) or
            al_eq(hd, sym("i32-vec-ref")) or
            al_eq(hd, sym("u8-vec-ref")) or
            al_eq(hd, sym("i64-vec-ref")) or
            al_eq(hd, sym("i32-vec-dot"))):
            return xal_vec_safe_p(hd, args, vt)
        elif ((al_eq(hd, sym("i32-vec-sum")) or al_eq(hd, sym("i32-vec-len"))) and al_num_eq(alen, 1)):
            return (symbolp(head(args)) and al_eq(vt.get(head(args)), sym("i32vec")))
        elif ((al_eq(hd, sym("u8-vec-sum")) or al_eq(hd, sym("u8-vec-len"))) and al_num_eq(alen, 1)):
            return (symbolp(head(args)) and al_eq(vt.get(head(args)), sym("u8vec")))
        elif ((al_eq(hd, sym("i64-vec-sum")) or al_eq(hd, sym("i64-vec-len"))) and al_num_eq(alen, 1)):
            return (symbolp(head(args)) and al_eq(vt.get(head(args)), sym("i64vec")))
        elif (al_eq(hd, sym("f32-vec-len")) and al_num_eq(alen, 1)):
            return (symbolp(head(args)) and al_eq(vt.get(head(args)), sym("f32vec")))
        elif ((al_eq(hd, sym("len")) or al_eq(hd, sym("length"))) and al_num_eq(alen, 1)):
            return True
        else:
            return None
    else:
        return None

# Validates that every element in a literal list fits the target typed vector's element domain.
# A quoted list is data, never code: its elements must be numeric literals (`(+ 1 2)` there traps at runtime).
def xal_vec_elems_safe_p(kind, xs, vt, quoted):
    if (xs is None):
        return True
    else:
        x = head(xs)
        lit_ok = (al_bool((quoted is None)) or (numberp(x) or (al_eq(kind, sym("f32")) and f64p(x))))
        ok = (
            (xal_i64_val_safe_p(x, vt) if al_eq(kind, sym("i64")) else (xal_i32_val_safe_p(x, vt) if al_eq(kind, sym("i32")) else (xal_u8_val_safe_p(x, vt) if al_eq(kind, sym("u8")) else xal_f32_val_safe_p(x, vt))))
            if al_truthy(lit_ok)
            else None
        )
        if al_truthy(ok):
            return xal_vec_elems_safe_p(kind, tail(xs), vt, quoted)
        else:
            return None

# Proves a `*-vec-from-list` call uses a compile-time list within capacity whose elements cannot trap.
def xal_vec_from_list_safe_p(kind, lexpr, maxcap, vt):
    return xal_let_ok_nil(elems(xal_literal_list_elems(lexpr))(), (
        lambda k:
            (
                (
                    xal_vec_elems_safe_p(kind, elems, vt, xaln_tag_p(lexpr, sym("quote")))
                    if (k <= maxcap)
                    else None
                )
                if (k >= 0)
                else None
            )
    )(xal_proper_list_len(elems)))

# Proves a vector index satisfies `0 <= idx < len(v)` via interval bounds or symbolic `< vlen` facts.
def xal_vec_idx_safe_p(vexpr, iexpr, vt):
    ib = xal_expr_ibound(iexpr, vt)
    rg = xal_vec_known_len_range(vexpr, vt)
    ml = head(rg)
    if ((not (head(ib) is None)) and (head(ib) >= 0) and (not (tail(ib) is None)) and (tail(ib) < ml)):
        return True
    elif symbolp(iexpr):
        vsym = xal_vec_base_sym(vexpr, vt)
        lsym = xal_vec_expr_len_sym(vexpr, vt)
        return (
            (
                al_or(
                    (xal_vt_is_lt_vlen_p(vt, iexpr, vsym) if (not (vsym is None)) else None),
                    lambda: (xal_vt_is_lt_vlen_p(vt, iexpr, lsym) if (not (lsym is None)) else None)
                )
                if (head(ib) >= 0)
                else None
            )
            if (not (head(ib) is None))
            else None
        )
    else:
        return None

# Alias delegating typed vector index bounds checking to `xal-vec-idx-safe-p`.
def xal_i64vec_idx_safe_p(vexpr, iexpr, vt):
    return xal_vec_idx_safe_p(vexpr, iexpr, vt)

# Proves a `u8-vec-find` start offset satisfies `0 <= start <= len(v)` so it cannot trigger an OOB trap.
def xal_vec_start_safe_p(vexpr, sexpr, vt):
    sb = xal_expr_ibound(sexpr, vt)
    rg = xal_vec_known_len_range(vexpr, vt)
    ml = head(rg)
    if ((not (head(sb) is None)) and (head(sb) >= 0) and (not (tail(sb) is None)) and (tail(sb) <= ml)):
        return True
    elif symbolp(sexpr):
        vsym = xal_vec_base_sym(vexpr, vt)
        lsym = xal_vec_expr_len_sym(vexpr, vt)
        return (
            (
                al_or(
                    (xal_vt_is_le_vlen_p(vt, sexpr, vsym) if (not (vsym is None)) else None),
                    lambda: (xal_vt_is_le_vlen_p(vt, sexpr, lsym) if (not (lsym is None)) else None)
                )
                if (head(sb) >= 0)
                else None
            )
            if (not (head(sb) is None))
            else None
        )
    else:
        return None

# Lists typed-vector primitives that require static bounds, domain, or equal-length proofs before typed lowering.
def xal_vec_safe_op_p(hd):
    return (
        al_eq(hd, sym("i64-vec-make")) or
        (
            al_eq(hd, sym("i64-vec-from-list")) or
            (
                al_eq(hd, sym("i64-vec-ref")) or
                (
                    al_eq(hd, sym("i64-vec-set")) or
                    (
                        al_eq(hd, sym("i32-vec-make")) or
                        (
                            al_eq(hd, sym("i32-vec-from-list")) or
                            (
                                al_eq(hd, sym("i32-vec-ref")) or
                                (
                                    al_eq(hd, sym("i32-vec-set")) or
                                    (
                                        al_eq(hd, sym("i32-vec-add")) or
                                        (
                                            al_eq(hd, sym("i32-vec-dot")) or
                                            (
                                                al_eq(hd, sym("u8-vec-make")) or
                                                (
                                                    al_eq(hd, sym("u8-vec-from-list")) or
                                                    (
                                                        al_eq(hd, sym("u8-vec-ref")) or
                                                        (
                                                            al_eq(hd, sym("u8-vec-set")) or
                                                            (
                                                                al_eq(hd, sym("u8-vec-find")) or
                                                                (
                                                                    al_eq(hd, sym("f32-vec-make")) or
                                                                    (
                                                                        al_eq(hd, sym("f32-vec-from-list")) or
                                                                        (
                                                                            al_eq(hd, sym("f32-vec-ref")) or
                                                                            (
                                                                                al_eq(hd, sym("f32-vec-set")) or
                                                                                (
                                                                                    al_eq(hd, sym("f32-vec-add")) or
                                                                                    (al_eq(hd, sym("f32-vec-dot")) or al_eq(hd, sym("f32-vec-scale")))
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Dispatches static trap-freedom proofs (capacity, bounds, element domain, equal length) for typed-vector ops.
def xal_vec_safe_p(op, args, vt):
    alen = xal_proper_list_len(args)
    if (al_eq(op, sym("i64-vec-make")) and al_num_eq(alen, 2)):
        return (
            xal_i64_val_safe_p(nth(1, args), vt)
            if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_i64vec_max_len(), vt))
            else None
        )
    elif (al_eq(op, sym("i64-vec-from-list")) and al_num_eq(alen, 1)):
        return xal_vec_from_list_safe_p(sym("i64"), nth(0, args), xal_i64vec_max_len(), vt)
    elif (al_eq(op, sym("i64-vec-ref")) and al_num_eq(alen, 2)):
        return xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    elif (al_eq(op, sym("i64-vec-set")) and al_num_eq(alen, 3)):
        return (
            xal_i64_val_safe_p(nth(2, args), vt)
            if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt))
            else None
        )
    elif (al_eq(op, sym("i32-vec-make")) and al_num_eq(alen, 2)):
        return (
            xal_i32_val_safe_p(nth(1, args), vt)
            if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_i32vec_max_len(), vt))
            else None
        )
    elif (al_eq(op, sym("i32-vec-from-list")) and al_num_eq(alen, 1)):
        return xal_vec_from_list_safe_p(sym("i32"), nth(0, args), xal_i32vec_max_len(), vt)
    elif (al_eq(op, sym("i32-vec-ref")) and al_num_eq(alen, 2)):
        return xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    elif (al_eq(op, sym("i32-vec-set")) and al_num_eq(alen, 3)):
        return (
            xal_i32_val_safe_p(nth(2, args), vt)
            if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt))
            else None
        )
    elif ((al_eq(op, sym("i32-vec-add")) or al_eq(op, sym("i32-vec-dot"))) and al_num_eq(alen, 2)):
        return xal_vec_same_len_p(nth(0, args), nth(1, args), vt)
    elif (al_eq(op, sym("u8-vec-make")) and al_num_eq(alen, 2)):
        return (
            xal_u8_val_safe_p(nth(1, args), vt)
            if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_u8vec_max_len(), vt))
            else None
        )
    elif (al_eq(op, sym("u8-vec-from-list")) and al_num_eq(alen, 1)):
        return xal_vec_from_list_safe_p(sym("u8"), nth(0, args), xal_u8vec_max_len(), vt)
    elif (al_eq(op, sym("u8-vec-ref")) and al_num_eq(alen, 2)):
        return xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    elif (al_eq(op, sym("u8-vec-set")) and al_num_eq(alen, 3)):
        return (
            xal_u8_val_safe_p(nth(2, args), vt)
            if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt))
            else None
        )
    elif (al_eq(op, sym("u8-vec-find")) and al_num_eq(alen, 3)):
        return (
            xal_vec_start_safe_p(nth(0, args), nth(2, args), vt)
            if al_truthy(xal_u8_val_safe_p(nth(1, args), vt))
            else None
        )
    elif (al_eq(op, sym("f32-vec-make")) and al_num_eq(alen, 2)):
        return (
            xal_f32_val_safe_p(nth(1, args), vt)
            if al_truthy(xal_vec_len_arg_safe_p(nth(0, args), xal_f32vec_max_len(), vt))
            else None
        )
    elif (al_eq(op, sym("f32-vec-from-list")) and al_num_eq(alen, 1)):
        return xal_vec_from_list_safe_p(sym("f32"), nth(0, args), xal_f32vec_max_len(), vt)
    elif (al_eq(op, sym("f32-vec-ref")) and al_num_eq(alen, 2)):
        return xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt)
    elif (al_eq(op, sym("f32-vec-set")) and al_num_eq(alen, 3)):
        return (
            xal_f32_val_safe_p(nth(2, args), vt)
            if al_truthy(xal_vec_idx_safe_p(nth(0, args), nth(1, args), vt))
            else None
        )
    elif ((al_eq(op, sym("f32-vec-add")) or al_eq(op, sym("f32-vec-dot"))) and al_num_eq(alen, 2)):
        return xal_vec_same_len_p(nth(0, args), nth(1, args), vt)
    elif (al_eq(op, sym("f32-vec-scale")) and al_num_eq(alen, 2)):
        return xal_f32_val_safe_p(nth(1, args), vt)
    else:
        return None

# Alias delegating typed-vector safety checks to `xal-vec-safe-p`.
def xal_i64vec_safe_p(op, args, vt):
    return xal_vec_safe_p(op, args, vt)

# Typed Native Emitter (<name>_typed for pure scalar, struct & ADT functions)
# Converts all declared parameter types of a function into internal kinds, failing if any parameter is untyped/opaque.
def xal_typed_param_kinds(ptypes, smap, dmap, acc):
    if (ptypes is None):
        return cons(True, reverse(acc))
    else:
        k = xal_type_kind(head(ptypes), smap, dmap)
        if (k is None):
            return cons(None, None)
        else:
            return xal_typed_param_kinds(tail(ptypes), smap, dmap, cons(k, acc))

# Zips generic type parameter names with instantiated kind arguments into a substitution map.
def xal_make_tp_env(tps, ks, acc):
    if ((tps is None) or (ks is None)):
        return acc
    else:
        return xal_make_tp_env(tail(tps), tail(ks), map_put(acc, head(tps), head(ks)))

# Resolves a list of field types under a generic type-parameter map into concrete internal kinds.
def xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, acc):
    if (ftypes is None):
        return reverse(acc)
    else:
        return xal_field_kinds_list_in(tail(ftypes), tp_env, smap, dmap, cons(xal_field_type_kind_in(head(ftypes), tp_env, smap, dmap), acc))

# Monomorphic wrapper resolving a struct or variant's field types into internal kinds.
def xal_field_kinds_list(ftypes, smap, dmap, acc):
    return xal_field_kinds_list_in(ftypes, None, smap, dmap, acc)

# Unifies parallel lists of generic field type templates and actual argument kinds to infer type parameters.
def xal_unify_typelist(fts, aks, tps, tp_env, smap, dmap):
    if ((fts is None) and (aks is None)):
        return cons(True, tp_env)
    elif ((fts is None) or (aks is None)):
        return cons(None, None)
    else:
        return xal_let_ok((r(xal_unify_type_term(head(fts), head(aks), tps, tp_env, smap, dmap)))(), xal_unify_typelist(tail(fts), tail(aks), tps, r, smap, dmap))

# Unifies one generic type expression against an inferred argument kind, extending or checking `tp-env`.
def xal_unify_type_term(ft, arg_k, tps, tp_env, smap, dmap):
    if (symbolp(ft) and (not (member(ft, tps) is None))):
        if (ft in tp_env):
            if al_equal(tp_env.get(ft), arg_k):
                return cons(True, tp_env)
            else:
                return cons(None, None)
        else:
            return cons(True, map_put(tp_env, ft, arg_k))
    elif (pairp(ft) and al_truthy(xal_proper_list_p(ft)) and symbolp(head(ft))):
        hs = string_downcase(str(head(ft)))
        fargs = tail(ft)
        if (al_equal(hs, "list") and
            al_num_eq(xal_proper_list_len(fargs), 1) and
            al_truthy(xal_list_kind_p(arg_k))):
            return xal_unify_type_term(head(fargs), head(tail(arg_k)), tps, tp_env, smap, dmap)
        elif (pairp(arg_k) and
            (al_truthy(xaln_tag_p(arg_k, sym("data"))) or al_truthy(xaln_tag_p(arg_k, sym("struct")))) and
            al_truthy(xaln_tag_p(ft, head(tail(arg_k)))) and
            al_num_eq(xal_proper_list_len(fargs), xal_proper_list_len(xal_kind_targs(arg_k)))):
            return xal_unify_typelist(fargs, xal_kind_targs(arg_k), tps, tp_env, smap, dmap)
        else:
            return cons(None, None)
    else:
        fk = xal_field_type_kind_in(ft, None, smap, dmap)
        if al_equal(fk, arg_k):
            return cons(True, tp_env)
        else:
            return cons(None, None)

# Materializes the ordered list of inferred type arguments once unification has bound every type parameter.
def xal_resolve_targs_from_map(tps, tp_env, acc):
    if (tps is None):
        return cons(True, reverse(acc))
    elif (not (head(tps) in tp_env)):
        return cons(None, None)
    else:
        return xal_resolve_targs_from_map(tail(tps), tp_env, cons(tp_env.get(head(tps)), acc))

# Type-checks constructor arguments while unifying polymorphic type parameters left-to-right for typed emission
# (an unvalidated argument unifies by its shape; generic payloads are read back as unvalidated).
def xal_typed_infer_ctor_args(args, ftypes, tps, tp_env, vt, tsigs, tenv, astrs):
    if ((args is None) and (ftypes is None)):
        return cons(True, cons(tp_env, reverse(astrs)))
    elif ((args is None) or (ftypes is None)):
        return cons(None, None)
    else:
        ft = head(ftypes)
        ek = (tp_env.get(ft) if (symbolp(ft) and al_truthy(member(ft, tps)) and (ft in tp_env)) else None)
        ar = xal_typed_expr(head(args), vt, tsigs, tenv, None, ek)
        if (ar is None):
            return cons(None, None)
        else:
            return xal_let_ok_or(xal_fail_cons, (ur(xal_unify_type_term(ft, xal_strip_utd(head(ar)), tps, tp_env, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))))(), xal_typed_infer_ctor_args(tail(args), tail(ftypes), tps, ur, vt, tsigs, tenv, cons(tail(ar), astrs)))

# Type-checks constructor arguments inside contract terms while unifying generic type parameters (by shape).
def xal_contract_infer_ctor_args(args, ftypes, tps, tp_env, vt, tsigs, tenv, astrs):
    if ((args is None) and (ftypes is None)):
        return cons(True, cons(tp_env, reverse(astrs)))
    elif ((args is None) or (ftypes is None)):
        return cons(None, None)
    else:
        ft = head(ftypes)
        ek = (tp_env.get(ft) if (symbolp(ft) and al_truthy(member(ft, tps)) and (ft in tp_env)) else None)
        ar = xal_contract_term(head(args), vt, tsigs, tenv, ek)
        if (ar is None):
            return cons(None, None)
        else:
            return xal_let_ok_or(xal_fail_cons, (ur(xal_unify_type_term(ft, xal_strip_utd(head(ar)), tps, tp_env, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))))(), xal_contract_infer_ctor_args(tail(args), tail(ftypes), tps, ur, vt, tsigs, tenv, cons(tail(ar), astrs)))

# PROOF-1: the runtime never checks `bool` guards, so a bool-typed input (param, struct field,
# data payload, list element) can hold ANY value; only its truthiness is meaningful.  Such values
# get kind 'tbool (modelled as the Lean Bool "is truthy").  'tbool is accepted ONLY where a truth
# test happens (if/cond/guard tests, and/or/not operands, contract props).  Every other use
# (eq/equal, return, t/nil match patterns, stored results) fails the kind checks, i.e. fails closed.
# Taints untrusted stored/input `bool` kinds into `'tbool` because the runtime does not enforce boolean tags.
def xal_taint_kind(k):
    if al_eq(k, sym("bool")):
        return sym("tbool")
    else:
        return k

# True for an unvalidated (utd . K) kind.
def xal_utd_p(k):
    return (xaln_tag_p(k, sym("utd")) if pairp(k) else None)

# Strip a top-level unvalidated wrapper.
def xal_strip_utd(k):
    if al_truthy(xal_utd_p(k)):
        return tail(k)
    else:
        return k

# Kind of a value read from an unchecked position (`bool` keeps the truthiness-only 'tbool taint).
def xal_utd_kind(k):
    if (al_eq(k, sym("bool")) or al_eq(k, sym("tbool"))):
        return sym("tbool")
    elif ((k is None) or al_eq(k, sym("aval")) or al_truthy(xal_utd_p(k))):
        return k
    else:
        return cons(sym("utd"), k)

# True for an unvalidated int.
def xal_utd_int_p(k):
    return (al_eq(tail(k), sym("int")) if al_truthy(xal_utd_p(k)) else None)

# May a value of kind `actual` flow where `expected` is required at a re-validating boundary? Exact kinds, an
# unvalidated value of the expected (non-bool) kind, or a truthiness-only bool where the receiver re-taints it.
def xal_kind_boundary_ok_p(actual, expected, allow_tbool):
    return (
        True
        if al_equal(actual, expected)
        else al_or(
            (
                (al_equal(tail(actual), expected) and al_bool((not al_eq(expected, sym("bool")))))
                if al_truthy(xal_utd_p(actual))
                else None
            ),
            lambda: (
                (al_eq(actual, sym("tbool")) and al_eq(expected, sym("bool")))
                if al_truthy(allow_tbool)
                else None
            )
        )
    )

# Join of two branch kinds at a control-flow merge: equal kinds, or K with (utd . K) -> (utd . K); nil otherwise.
def xal_kind_join(a, b):
    if al_equal(a, b):
        return a
    elif (al_truthy(xal_utd_p(a)) and al_equal(tail(a), b)):
        return a
    elif (al_truthy(xal_utd_p(b)) and al_equal(tail(b), a)):
        return b
    else:
        return None

# Are two operand kinds admissible for an int arithmetic op or comparison? Both validated ints, or exactly one
# unvalidated (non-fx only): the runtime raises "Expected integer" on a mixed int/float or non-number operand.
def xal_int_operand_pair_ok_p(ka, kb, is_fx):
    return (
        True
        if (al_eq(ka, sym("int")) and al_eq(kb, sym("int")))
        else (
            al_or(
                (xal_utd_int_p(kb) if al_eq(ka, sym("int")) else None),
                lambda: (al_eq(kb, sym("int")) if al_truthy(xal_utd_int_p(ka)) else None)
            )
            if (not al_truthy(is_fx))
            else None
        )
    )

# Result kind of a non-fx int arithmetic op over operand kinds: a validated int when any operand is validated
# (mixed int/float operands trap), else an unvalidated int (float + float does not trap).
def xal_int_arith_kind(ks):
    if (member(sym("int"), ks) is None):
        return cons(sym("utd"), sym("int"))
    else:
        return sym("int")

# Left fold of the opaque aUtdInt over translated operands (runtime evaluation order).
def xal_utd_arith_fold(aop, items, acc):
    if (items is None):
        return acc
    else:
        return xal_utd_arith_fold(aop, tail(items), ("(aUtdInt " + xal_lean_str(aop) + " " + acc + " " + head(items) + ")"))

# Lean term of an int arithmetic op over translated operands `rs` of kinds `ks`: exact Int arithmetic when any
# operand is a validated int (a non-int operand traps there), else (F1) the opaque aUtdInt fold, since float op float
# does not trap and an exact identity such as v - v = 0 would let a literal pattern or a proof see a wrong value.
def xal_int_arith_term(aop, ks, rs):
    if al_truthy(xal_utd_p(xal_int_arith_kind(ks))):
        return xal_utd_arith_fold(aop, tail(rs), head(rs))
    elif (al_equal(aop, "Int.fdiv") or al_equal(aop, "Int.fmod")):
        return ("(" + aop + " " + nth(0, rs) + " " + nth(1, rs) + ")")
    else:
        return xal_fold_infix(aop, tail(rs), head(rs))

# Check that every operand kind is 'int or an unvalidated int.
def xal_int_kinds_loop(ks):
    if (ks is None):
        return True
    elif (al_eq(head(ks), sym("int")) or al_truthy(xal_utd_int_p(head(ks)))):
        return xal_int_kinds_loop(tail(ks))
    else:
        return None

# Checks whether a typed expression result carries either a trusted `'bool` or truthiness-only `'tbool` kind.
def xal_boolish_p(r):
    return (
        al_or(xaln_tag_p(r, sym("bool")), lambda: xaln_tag_p(r, sym("tbool")))
        if (not (r is None))
        else None
    )

# Lists operators and typed user functions guaranteed to return canonical runtime booleans (`t`/`nil`).
def xal_real_bool_head_p(hd, tsigs):
    return (
        (al_bool((not (tsigs is None))) and al_bool((hd in tsigs))) or
        al_bool((not (member(
            hd,
            [
                sym("eq"),
                sym("equal"),
                sym("not"),
                sym("null"),
                sym("pairp"),
                sym("and"),
                sym("or"),
                sym("if"),
                sym("cond"),
                sym("case"),
                sym("match"),
                sym("progn"),
                sym("with-arena"),
                sym("let"),
                sym("par-let"),
                sym("let*"),
                sym("->>"),
                sym("<"),
                sym("<="),
                sym(">"),
                sym(">="),
                sym("="),
                sym("fx<"),
                sym("fx<="),
                sym("fx>"),
                sym("fx>="),
                sym("fx=")
            ]
        ) is None)))
    )

# A bool-kind result of a call is only trusted (t/nil) for comparison/predicate/control forms and
# calls to typed user functions; any other producer (accessor, list/vec getter, ...) is arbitrary.
def xal_taint_result(expr, tsigs, r):
    if ((not (r is None)) and
        al_eq(head(r), sym("bool")) and
        pairp(expr) and
        symbolp(head(expr)) and
        (not al_truthy(xal_real_bool_head_p(head(expr), tsigs)))):
        return cons(sym("tbool"), tail(r))
    else:
        return r

# Tests whether every operand kind in a list is a trusted canonical `'bool` rather than `'tbool`.
def xal_kinds_all_real_p(ks):
    if (ks is None):
        return True
    elif al_eq(head(ks), sym("bool")):
        return xal_kinds_all_real_p(tail(ks))
    else:
        return None

# Returns the last element of a non-empty list of operand kinds (used for `and` result typing).
def xal_last_kind(ks):
    if (tail(ks) is None):
        return head(ks)
    else:
        return xal_last_kind(tail(ks))

# and/or VALUE kind: (and ..) yields nil or its LAST operand; (or ..) yields its first truthy operand.
def xal_andor_kind(hd, ks):
    if (ks is None):
        return sym("bool")
    elif al_eq(hd, sym("and")):
        return xal_last_kind(ks)
    elif al_truthy(xal_kinds_all_real_p(ks)):
        return sym("bool")
    else:
        return sym("tbool")

# Translates operands of `and`/`or` in typed mode, requiring every operand to be `'bool` or `'tbool`.
def xal_typed_bool_operands(args, vt, tsigs, tenv, ks, ss):
    if (args is None):
        return cons(True, [reverse(ks), reverse(ss)])
    else:
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"))
        if al_truthy(xal_boolish_p(r)):
            return xal_typed_bool_operands(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss))
        else:
            return cons(None, None)

# Validates that every operand of a contract-level `and`/`or` is `'bool` or `'tbool`.
def xal_contract_bool_operands(args, vt, tsigs, tenv, ks):
    if (args is None):
        return cons(True, reverse(ks))
    else:
        r = xal_contract_term(head(args), vt, tsigs, tenv, sym("bool"))
        if al_truthy(xal_boolish_p(r)):
            return xal_contract_bool_operands(tail(args), vt, tsigs, tenv, cons(head(r), ks))
        else:
            return cons(None, None)

# Populates the initial `vt` map with parameter kinds (tainting `bool` -> `tbool` and marking `int` params fix61).
def xal_typed_bind_vars(params, kinds, vt, allow_big):
    if ((params is None) or (kinds is None)):
        return vt
    else:
        p = head(params)
        k = xal_taint_kind(head(kinds))
        vt1 = map_put(vt, p, k)
        vt2 = (xal_vt_mark_fix(vt1, p) if (al_eq(k, sym("int")) and (allow_big is None)) else vt1)
        return xal_typed_bind_vars(tail(params), tail(kinds), vt2, allow_big)

# Formats typed companion parameters as Lean `(__xal_var_x : LeanType)` binders.
def xal_fmt_typed_params_loop(params, kinds, acc):
    if (params is None):
        return xal_join(reverse(acc), " ")
    else:
        tstr = xal_kind_lean_type(head(kinds))
        return xal_fmt_typed_params_loop(tail(params), tail(kinds), cons(("(" + xal_lean_var(head(params)) + " : " + tstr + ")"), acc))

# Maps integer arithmetic operators to Lean infix symbols or `Int.fdiv`/`Int.fmod` helpers.
def xal_typed_arith_op(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("+")):
        return "+"
    elif al_equal(__xar_case_k, sym("-")):
        return "-"
    elif al_equal(__xar_case_k, sym("*")):
        return "*"
    elif al_equal(__xar_case_k, sym("/")):
        return "Int.fdiv"
    elif al_equal(__xar_case_k, sym("mod")):
        return "Int.fmod"
    else:
        return None

# Maps numeric and fixnum comparison operators to Lean comparison operators.
def xal_typed_cmp_op(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("<")):
        return "<"
    elif al_equal(__xar_case_k, sym("fx<")):
        return "<"
    elif al_equal(__xar_case_k, sym("<=")):
        return "<="
    elif al_equal(__xar_case_k, sym("fx<=")):
        return "<="
    elif al_equal(__xar_case_k, sym(">")):
        return ">"
    elif al_equal(__xar_case_k, sym("fx>")):
        return ">"
    elif al_equal(__xar_case_k, sym(">=")):
        return ">="
    elif al_equal(__xar_case_k, sym("fx>=")):
        return ">="
    elif al_equal(__xar_case_k, sym("=")):
        return "="
    elif al_equal(__xar_case_k, sym("fx=")):
        return "="
    else:
        return None

# Translates a list of expressions in typed mode, optionally enforcing a uniform expected kind.
def xal_typed_expr_list(args, vt, tsigs, tenv, expected_k, acc):
    if (args is None):
        return cons(True, reverse(acc))
    else:
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, expected_k)
        if ((r is None) or ((not (expected_k is None)) and (not al_equal(head(r), expected_k)))):
            return cons(None, None)
        else:
            return xal_typed_expr_list(tail(args), vt, tsigs, tenv, expected_k, cons(tail(r), acc))

# Translates int-operator operands in typed mode: each must be an int or an unvalidated int (the result kind is
# xal-int-arith-kind of the returned kinds) -> (cons t (cons kinds lean-strs)) | (cons nil nil).
def xal_int_args_typed(args, vt, tsigs, tenv, ks, ss):
    if (args is None):
        return cons(True, cons(reverse(ks), reverse(ss)))
    else:
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"))
        if ((r is None) or (not (al_eq(head(r), sym("int")) or al_truthy(xal_utd_int_p(head(r)))))):
            return cons(None, None)
        else:
            return xal_int_args_typed(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss))

# Translates call arguments against a typed callee's parameter kinds: exact kinds, or an unvalidated value the
# callee's entry guard (or a constructor's field check) re-validates (xal-kind-boundary-ok-p).
def xal_typed_call_args(args, param_kinds, vt, tsigs, tenv, acc):
    if ((args is None) and (param_kinds is None)):
        return cons(True, reverse(acc))
    elif ((args is None) or (param_kinds is None)):
        return cons(None, None)
    else:
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, head(param_kinds))
        if ((r is None) or (not al_truthy(xal_kind_boundary_ok_p(head(r), head(param_kinds), True)))):
            return cons(None, None)
        else:
            return xal_typed_call_args(tail(args), tail(param_kinds), vt, tsigs, tenv, cons(tail(r), acc))

# Collects the set of symbols bound by a parallel `let` header so aliases do not capture shadowed names.
def xal_collect_let_bound_set(binds, acc):
    if (binds is None):
        return acc
    else:
        b = head(binds)
        if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)):
            vs = (head(b) if symbolp(head(b)) else (head(head(b)) if (pairp(head(b)) and symbolp(head(head(b)))) else None))
            return xal_collect_let_bound_set(tail(binds), (acc if (vs is None) else map_put(acc, vs, True)))
        else:
            return xal_collect_let_bound_set(tail(binds), acc)

# Type-checks and translates `let`/`let*` bindings while propagating fix61, vector-length, and interval facts.
def xal_typed_let_binds_in(binds, vt, tsigs, tenv, seq_p, bound_set, pnames, vstrs, vt_cur):
    if (binds is None):
        return cons(True, [reverse(pnames), reverse(vstrs), vt_cur])
    else:
        b = head(binds)
        lp = (xal_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)) else None)
        if (not (lp is None)):
            vsym = head(lp)
            vty = tail(lp)
            ek = (None if (vty is None) else xal_type_kind(vty, xal_tenv_smap(tenv), xal_tenv_dmap(tenv)))
            if ((not (vty is None)) and (ek is None)):
                return cons(None, None)
            else:
                ev_vt = (vt_cur if al_truthy(seq_p) else vt)
                r = xal_typed_expr(head(tail(b)), ev_vt, tsigs, tenv, None, ek)
                if ((r is None) or ((not (ek is None)) and (not al_equal(head(r), ek)))):
                    return cons(None, None)
                else:
                    vt1 = xal_vt_put_var(vt_cur, vsym, head(r))
                    vt2a = (
                        xal_vt_mark_fix(vt1, vsym)
                        if (al_truthy(xaln_tag_p(r, sym("int"))) and al_truthy(xal_fix61_expr_p(head(tail(b)), ev_vt)))
                        else vt1
                    )
                    vt2 = xal_vt_bind_i64vec_info_in(vt2a, vsym, head(tail(b)), ev_vt, bound_set)
                    return xal_typed_let_binds_in(tail(binds), vt, tsigs, tenv, seq_p, bound_set, cons(xal_lean_var(vsym), pnames), cons(tail(r), vstrs), vt2)
        else:
            return cons(None, None)

# Wrapper around `xal-typed-let-binds-in` computing the parallel bound-name set when not sequential.
def xal_typed_let_binds(binds, vt, tsigs, tenv, seq_p, pnames, vstrs, vt_cur):
    bound_set = (None if al_truthy(seq_p) else xal_collect_let_bound_set(binds, {}))
    return xal_typed_let_binds_in(binds, vt, tsigs, tenv, seq_p, bound_set, pnames, vstrs, vt_cur)

# Emits sequential typed `let*` bindings as nested Lean `let` expressions.
def xal_typed_let_star_emit(pnames, vstrs, bstr):
    if (pnames is None):
        return bstr
    else:
        return ("(let " + head(pnames) + " := " + head(vstrs) + "; " + xal_typed_let_star_emit(tail(pnames), tail(vstrs), bstr) + ")")

# Emits sequential typed `progn` expressions, discarding intermediate values with `let _ := ...;`.
def xal_typed_progn(exprs, vt, tsigs, tenv, expected_k):
    if (exprs is None):
        return None
    elif (tail(exprs) is None):
        return xal_typed_expr(head(exprs), vt, tsigs, tenv, None, expected_k)
    else:
        r1 = xal_typed_expr(head(exprs), vt, tsigs, tenv, None, None)
        r2 = xal_typed_progn(tail(exprs), vt, tsigs, tenv, expected_k)
        if ((r1 is None) or (r2 is None)):
            return None
        else:
            return cons(head(r2), ("(let _ := " + tail(r1) + "; " + tail(r2) + ")"))

# Recognizes an unshadowed `t` branch in typed `cond` as the unconditional fallback.
def xal_typed_cond_default_p(test, vt, tenv):
    return (al_eq(test, True) and al_bool((not (test in vt))))

# Translates typed `cond` into Lean dependent `if _h : ...` chains while propagating branch refinements.
def xal_typed_cond(clauses, vt, tsigs, tenv, expected_k):
    if (clauses is None):
        return None
    else:
        cl = head(clauses)
        if (not (pairp(cl) and al_truthy(xal_proper_list_p(cl)))):
            return None
        else:
            test = head(cl)
            body = tail(cl)
            is_default = xal_typed_cond_default_p(test, vt, tenv)
            vt_then = (vt if al_truthy(is_default) else xal_vt_add_nz_from_pred(test, vt))
            rb0 = ((
                cons(sym("bool"), "true")
                if ((expected_k is None) or al_eq(expected_k, sym("bool")))
                else None
            ) if ((body is None) and al_truthy(is_default)) else (xal_typed_expr(test, vt, tsigs, tenv, None, expected_k) if (body is None) else xal_typed_progn(body, vt_then, tsigs, tenv, expected_k)))
            if al_truthy(is_default):
                return rb0
            else:
                rc = xal_typed_expr(test, vt, tsigs, tenv, True, sym("bool"))
                vt_else = xal_vt_add_nz_from_pred([sym("not"), test], vt)
                exp_rest = (expected_k if (not (expected_k is None)) else (None if (rb0 is None) else head(rb0)))
                rr = xal_typed_cond(tail(clauses), vt_else, tsigs, tenv, exp_rest)
                rb = (
                    (
                        xal_typed_expr(test, vt, tsigs, tenv, None, head(rr))
                        if (body is None)
                        else xal_typed_progn(body, vt_then, tsigs, tenv, head(rr))
                    )
                    if ((rb0 is None) and (not (rr is None)) and (expected_k is None))
                    else rb0
                )
                if ((not (rc is None)) and
                    al_truthy(xal_boolish_p(rc)) and
                    (not (rb is None)) and
                    (not (rr is None)) and
                    (not (xal_kind_join(head(rb), head(rr)) is None))):
                    return cons(
                        xal_kind_join(head(rb), head(rr)),
                        ("(if _h : " + tail(rc) + " then " + tail(rb) + " else " + tail(rr) + ")")
                    )
                else:
                    return None

# Checks whether every sub-pattern in a struct/constructor argument list is irrefutable.
def xal_pat_list_irrefutable_p(pats, tenv):
    if (pats is None):
        return True
    elif al_truthy(xal_pat_irrefutable_p(head(pats), tenv)):
        return xal_pat_list_irrefutable_p(tail(pats), tenv)
    else:
        return None

# Is a top-level match pattern a catch-all (`_`, `else`, `t`, or a variable binder rather than a nullary
# constructor)? Used to fail closed on unvalidated ADT/struct scrutinees.
def xal_pat_catch_all_like_p(pat, tenv):
    if (al_eq(pat, sym("_")) or al_eq(pat, sym("else")) or al_eq(pat, True)):
        return True
    elif (symbolp(pat) and (not (pat is None))):
        vmap = xal_tenv_vmap(tenv)
        return al_bool((not ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None))))
    else:
        return None

# Determines whether a pattern always matches (wildcard, variable binder, or irrefutable single-ctor struct).
def xal_pat_irrefutable_p(pat, tenv):
    if ((pat is None) or al_eq(pat, True)):
        return None
    elif al_eq(pat, sym("_")):
        return True
    elif symbolp(pat):
        vmap = xal_tenv_vmap(tenv)
        if ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
            return None
        else:
            return True
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        smap = xal_tenv_smap(tenv)
        if ((not (smap is None)) and (head(pat) in smap) and al_truthy(al_at(smap.get(head(pat)), 3))):
            return xal_pat_list_irrefutable_p(tail(pat), tenv)
        else:
            return None
    else:
        return None

# Returns the ADT variant name exhaustively covered by a pattern whose sub-patterns are all irrefutable.
def xal_pat_top_ctor_covered(pat, tenv):
    vmap = xal_tenv_vmap(tenv)
    if (symbolp(pat) and (not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
        return al_at(vmap.get(pat), 1)
    elif (pairp(pat) and
        al_truthy(xal_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (not (vmap is None)) and
        (head(pat) in vmap) and
        al_truthy(xal_pat_list_irrefutable_p(tail(pat), tenv))):
        return al_at(vmap.get(head(pat)), 1)
    else:
        return None

# Checks whether a set of covered variant names includes every constructor of an ADT.
def xal_all_variants_covered_p(vs, seen_ctors):
    if (vs is None):
        return True
    elif (al_at(head(vs), 0) in seen_ctors):
        return xal_all_variants_covered_p(tail(vs), seen_ctors)
    else:
        return None

# Tests whether remaining match clauses contain an unguarded catch-all arm for exhaustiveness checking.
def xal_clauses_have_fallback_p(clauses, tenv):
    if (clauses is None):
        return None
    else:
        item = head(clauses)
        cl = (al_at(item, 0) if vecp(item) else item)
        from_or = (al_at(item, 1) if vecp(item) else None)
        sr = xal_split_match_clause(cl)
        if ((not (al_at(sr, 0) is None)) and (al_at(sr, 2) is None)):
            p = al_at(sr, 1)
            if ((not (al_truthy(from_or) and al_truthy(xal_pat_or_lit_t_p(p)))) and
                (al_truthy(xal_pat_irrefutable_p(p, tenv)) or (al_eq(p, True) and pairp(clauses)))):
                return True
            else:
                return xal_clauses_have_fallback_p(tail(clauses), tenv)
        else:
            return xal_clauses_have_fallback_p(tail(clauses), tenv)

# Collects all ADT constructor names exhaustively matched by unguarded arms in a clause list.
def xal_clauses_collect_top_ctors(clauses, tenv, m):
    if (clauses is None):
        return m
    else:
        item = head(clauses)
        cl = (al_at(item, 0) if vecp(item) else item)
        sr = xal_split_match_clause(cl)
        if ((not (al_at(sr, 0) is None)) and (al_at(sr, 2) is None)):
            vn = xal_pat_top_ctor_covered(al_at(sr, 1), tenv)
            return xal_clauses_collect_top_ctors(tail(clauses), tenv, (m if (vn is None) else map_put(m, vn, True)))
        else:
            return xal_clauses_collect_top_ctors(tail(clauses), tenv, m)

# Filters previously seen guarded-arm constructors to those not covered by any later unguarded arm.
def xal_filter_missing_unguarded(seen, rem_ctors, acc):
    if (seen is None):
        return reverse(acc)
    else:
        item = head(seen)
        vn = head(item)
        cl = tail(item)
        return xal_filter_missing_unguarded(tail(seen), rem_ctors, (acc if (vn in rem_ctors) else cons(cl, acc)))

# Translates constructor/struct pattern arguments into Lean patterns, parenthesizing nested applications. Field
# binders are unvalidated (utd): `match` never checks payload or struct-pattern field types.
def xal_typed_match_subpats(pats, ftypes, tp_env, vt, tenv, acc):
    if ((pats is None) and (ftypes is None)):
        return cons(True, [reverse(acc), vt])
    elif ((pats is None) or (ftypes is None)):
        return cons(None, None)
    else:
        smap = xal_tenv_smap(tenv)
        dmap = xal_tenv_dmap(tenv)
        fk = xal_utd_kind(xal_field_type_kind_in(head(ftypes), tp_env, smap, dmap))
        return xal_let_ok_or(xal_fail_cons, (pinfo(xal_typed_match_pat(head(pats), fk, vt, tenv, None, None)))(), (
            lambda pstr:
                (
                    lambda vt1:
                        (
                            lambda seg:
                                xal_typed_match_subpats(tail(pats), tail(ftypes), tp_env, vt1, tenv, cons(seg, acc))
                        )((("(" + pstr + ")") if al_truthy(xal_str_contains_p(pstr, " ")) else pstr))
                )(al_at(pinfo, 1))
        )(al_at(pinfo, 0)))

# Compiles a typed Alien `match` pattern into native Lean pattern syntax and extends `vt` with bound vars. An
# unvalidated (utd) scrutinee is matched on its stripped kind while variable binders keep the utd kind.
def xal_typed_match_pat(pat, expected_k, vt, tenv, top_p, is_last):
    return xal_typed_match_pat_core(pat, xal_strip_utd(expected_k), expected_k, vt, tenv, top_p, is_last)

# Is `pat` a literal match pattern (number, string, t/nil or a quoted datum)?
def xal_literal_pat_p(pat):
    return (
        True
        if (pat is None)
        else (
            True
            if al_eq(pat, True)
            else (
                True
                if numberp(pat)
                else (True if stringp(pat) else (xaln_tag_p(pat, sym("quote")) if pairp(pat) else None))
            )
        )
    )

# Pattern compiler behind xal-typed-match-pat: `expected-k` drives the structural checks, `bind-k` is the kind a
# variable pattern binds (the possibly-unvalidated scrutinee kind).
def xal_typed_match_pat_core(pat, expected_k, bind_k, vt, tenv, top_p, is_last):
    if (al_truthy(top_p) and
        (al_eq(pat, sym("_")) or
            (al_eq(pat, True) and pairp(expected_k) and al_truthy(xaln_tag_p(expected_k, sym("data")))))):
        return cons(True, ["_", vt])
    elif (al_truthy(xal_utd_p(bind_k)) and al_truthy(xal_literal_pat_p(pat))):
        return cons(None, None)
    elif (pat is None):
        if al_equal(expected_k, sym("bool")):
            return cons(True, ["false", vt])
        else:
            return cons(None, None)
    elif al_eq(pat, True):
        if al_equal(expected_k, sym("bool")):
            return cons(True, ["true", vt])
        else:
            return cons(None, None)
    elif numberp(pat):
        if al_equal(expected_k, sym("int")):
            return cons(True, [xal_lean_int(pat), vt])
        else:
            return cons(None, None)
    elif stringp(pat):
        if al_equal(expected_k, sym("str")):
            return cons(True, [xal_lean_str(pat), vt])
        else:
            return cons(None, None)
    elif symbolp(pat):
        vmap = xal_tenv_vmap(tenv)
        if al_eq(pat, sym("_")):
            return cons(True, ["_", vt])
        elif ((not (vmap is None)) and
            (pat in vmap) and
            (al_at(vmap.get(pat), 2) is None) and
            pairp(expected_k) and
            al_truthy(xaln_tag_p(expected_k, sym("data"))) and
            al_eq(head(tail(expected_k)), al_at(vmap.get(pat), 0))):
            vi = vmap.get(pat)
            return cons(True, [("." + xal_lean_variant_ident(al_at(vi, 1))), vt])
        else:
            return cons(True, [xal_lean_var(pat), xal_vt_put_var(vt, pat, bind_k)])
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        args = tail(pat)
        vmap = xal_tenv_vmap(tenv)
        smap = xal_tenv_smap(tenv)
        if (al_eq(hd, sym("quote")) and al_num_eq(xal_proper_list_len(args), 1)):
            q = head(args)
            if ((q is None) and al_equal(expected_k, sym("bool"))):
                return cons(True, ["false", vt])
            elif (al_eq(q, True) and al_equal(expected_k, sym("bool"))):
                return cons(True, ["true", vt])
            elif (numberp(q) and al_equal(expected_k, sym("int"))):
                return cons(True, [xal_lean_int(q), vt])
            elif (stringp(q) and al_equal(expected_k, sym("str"))):
                return cons(True, [xal_lean_str(q), vt])
            else:
                return cons(None, None)
        elif ((not (vmap is None)) and (hd in vmap)):
            vi = vmap.get(hd)
            tname = al_at(vi, 0)
            vname = al_at(vi, 1)
            fields = al_at(vi, 2)
            ftypes = al_at(vi, 3)
            tps = al_at(vi, 4)
            if (not (pairp(expected_k) and
                al_truthy(xaln_tag_p(expected_k, sym("data"))) and
                al_eq(head(tail(expected_k)), tname) and
                al_num_eq(xal_proper_list_len(args), xal_proper_list_len(fields)))):
                return cons(None, None)
            else:
                tp_env = xal_make_tp_env(tps, xal_kind_targs(expected_k), {})
                return xal_let_ok_or(xal_fail_cons, (sinfo(xal_typed_match_subpats(args, ftypes, tp_env, vt, tenv, None)))(), (
                    lambda pstrs:
                        (
                            lambda vt1:
                                (
                                    lambda vn:
                                        (
                                            lambda pstr:
                                                cons(True, [pstr, vt1])
                                        )((("." + vn) if (pstrs is None) else ("." + vn + " " + xal_join(pstrs, " "))))
                                )(xal_lean_variant_ident(vname))
                        )(al_at(sinfo, 1))
                )(al_at(sinfo, 0)))
        elif (al_truthy(xal_utd_p(bind_k)) and (not (smap is None)) and (hd in smap)):
            return cons(None, None)
        elif ((not (smap is None)) and (hd in smap) and al_truthy(al_at(smap.get(hd), 3))):
            srec = smap.get(hd)
            fields = al_at(srec, 1)
            ftypes = al_at(srec, 2)
            tps = al_at(srec, 4)
            if (not (pairp(expected_k) and
                al_truthy(xaln_tag_p(expected_k, sym("struct"))) and
                al_eq(head(tail(expected_k)), hd) and
                al_num_eq(xal_proper_list_len(args), xal_proper_list_len(fields)))):
                return cons(None, None)
            else:
                tp_env = xal_make_tp_env(tps, xal_kind_targs(expected_k), {})
                return xal_let_ok_or(xal_fail_cons, (sinfo(xal_typed_match_subpats(args, ftypes, tp_env, vt, tenv, None)))(), (
                    lambda pstrs:
                        (lambda vt1: cons(True, [("⟨" + xal_join(pstrs, ", ") + "⟩"), vt1]))(al_at(sinfo, 1))
                )(al_at(sinfo, 0)))
        else:
            return cons(None, None)
    else:
        return cons(None, None)

# Classifies a literal boolean pattern (`t`, `nil`, `'t`, `'nil`) for match exhaustiveness tracking.
def xal_pat_bool_lit(pat):
    if (pat is None):
        return sym("bool_false")
    elif al_eq(pat, True):
        return sym("bool_true")
    elif (pairp(pat) and
        al_truthy(xal_proper_list_p(pat)) and
        al_truthy(xaln_tag_p(pat, sym("quote"))) and
        al_num_eq(xal_proper_list_len(pat), 2)):
        q = head(tail(pat))
        if (q is None):
            return sym("bool_false")
        elif al_eq(q, True):
            return sym("bool_true")
        else:
            return None
    else:
        return None

# Verifies that a typed `match` exhaustively covers its scrutinee (via wildcard, both bools, or all ADT variants).
def xal_match_cov_complete_p(sk, seen_ctors, cov_wild, tenv):
    if al_truthy(cov_wild):
        return True
    elif al_eq(sk, sym("bool")):
        return (al_bool((sym("bool_true") in seen_ctors)) and al_bool((sym("bool_false") in seen_ctors)))
    elif (pairp(sk) and al_truthy(xaln_tag_p(sk, sym("data")))):
        drec = xal_tenv_dmap(tenv).get(head(tail(sk)))
        return (xal_all_variants_covered_p(al_at(drec, 1), seen_ctors) if (not (drec is None)) else None)
    else:
        return None

# True iff pattern `p` is catch-all-like (including inside `(or ...)` alternatives) for V-05 nested-payload checks.
def xal_pat_wild_or_p(p, tenv):
    if al_truthy(xal_pat_catch_all_like_p(p, tenv)):
        return True
    elif (pairp(p) and al_truthy(xal_proper_list_p(p)) and al_truthy(xaln_tag_p(p, sym("or")))):
        return xal_pats_any_wild_or_p(tail(p), tenv)
    else:
        return None

# True iff any pattern in `ps` satisfies `xal-pat-wild-or-p`.
def xal_pats_any_wild_or_p(ps, tenv):
    if (not pairp(ps)):
        return None
    elif al_truthy(xal_pat_wild_or_p(head(ps), tenv)):
        return True
    else:
        return xal_pats_any_wild_or_p(tail(ps), tenv)

# True iff pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
def xal_pat_ctor_refut_p(p, tenv):
    vmap = xal_tenv_vmap(tenv)
    smap = xal_tenv_smap(tenv)
    if (symbolp(p) and
        (not (p is None)) and
        (not (vmap is None)) and
        (p in vmap) and
        (al_at(vmap.get(p), 2) is None)):
        return True
    elif (pairp(p) and al_truthy(xal_proper_list_p(p)) and al_truthy(xaln_tag_p(p, sym("or")))):
        return xal_pats_any_ctor_refut_p(tail(p), tenv)
    elif (pairp(p) and
        al_truthy(xal_proper_list_p(p)) and
        symbolp(head(p)) and
        (((not (vmap is None)) and (head(p) in vmap)) or ((not (smap is None)) and (head(p) in smap)))):
        return True
    else:
        return None

# True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
def xal_pats_any_ctor_refut_p(ps, tenv):
    if (not pairp(ps)):
        return None
    elif al_truthy(xal_pat_ctor_refut_p(head(ps), tenv)):
        return True
    else:
        return xal_pats_any_ctor_refut_p(tail(ps), tenv)

# Record `"C:idx"` keys in `marks` for every constructor field position holding a nested ADT/struct constructor pattern.
def xal_pat_mark_nested_ctors(pat, tenv, marks):
    vmap = xal_tenv_vmap(tenv)
    smap = xal_tenv_smap(tenv)
    if (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and al_truthy(xaln_tag_p(pat, sym("or")))):
        return xal_pat_mark_nested_or(tail(pat), tenv, marks)
    elif (pairp(pat) and
        al_truthy(xal_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (((not (vmap is None)) and (head(pat) in vmap)) or
            ((not (smap is None)) and (head(pat) in smap)))):
        return xal_pat_mark_nested_args(str(head(pat)), tail(pat), 0, tenv, marks)
    else:
        return marks

# Fold `xal-pat-mark-nested-ctors` over `(or ...)` pattern alternatives.
def xal_pat_mark_nested_or(ps, tenv, marks):
    if (not pairp(ps)):
        return marks
    else:
        return xal_pat_mark_nested_or(tail(ps), tenv, xal_pat_mark_nested_ctors(head(ps), tenv, marks))

# Walk constructor sub-patterns `args` at position `idx`, marking `"cname:idx"` when a sub-pattern refutes an ADT/struct.
def xal_pat_mark_nested_args(cname, args, idx, tenv, marks):
    if (not pairp(args)):
        return marks
    else:
        a = head(args)
        __th_1 = (
            map_put(marks, (cname + (":" + str(idx))), True)
            if al_truthy(xal_pat_ctor_refut_p(a, tenv))
            else marks
        )
        __th_2 = xal_pat_mark_nested_ctors(a, tenv, __th_1)
        return xal_pat_mark_nested_args(cname, tail(args), al_wrap((idx + 1)), tenv, __th_2)

# Return t iff `pat` places a catch-all-like sub-pattern at any marked `"C:idx"` nested ADT/struct field position.
def xal_pat_hits_marked_wild_p(pat, tenv, marks):
    vmap = xal_tenv_vmap(tenv)
    smap = xal_tenv_smap(tenv)
    if (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and al_truthy(xaln_tag_p(pat, sym("or")))):
        return xal_pats_any_marked_wild_p(tail(pat), tenv, marks)
    elif (pairp(pat) and
        al_truthy(xal_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (((not (vmap is None)) and (head(pat) in vmap)) or
            ((not (smap is None)) and (head(pat) in smap)))):
        return xal_pat_args_marked_wild_p(str(head(pat)), tail(pat), 0, tenv, marks)
    else:
        return None

# True iff any alternative in `(or ...)` places a catch-all at a marked nested ADT/struct field position.
def xal_pats_any_marked_wild_p(ps, tenv, marks):
    if (not pairp(ps)):
        return None
    elif al_truthy(xal_pat_hits_marked_wild_p(head(ps), tenv, marks)):
        return True
    else:
        return xal_pats_any_marked_wild_p(tail(ps), tenv, marks)

# Walk constructor sub-patterns `args`, returning t if position `idx` is marked and wild-like (or recursively inside).
def xal_pat_args_marked_wild_p(cname, args, idx, tenv, marks):
    if (not pairp(args)):
        return None
    else:
        a = head(args)
        k = (cname + (":" + str(idx)))
        if ((k in marks) and al_truthy(xal_pat_wild_or_p(a, tenv))):
            return True
        elif al_truthy(xal_pat_hits_marked_wild_p(a, tenv, marks)):
            return True
        else:
            return xal_pat_args_marked_wild_p(cname, tail(args), al_wrap((idx + 1)), tenv, marks)

# Return t iff a match clause list has a catch-all arm (outer or nested) after a refutable nested ADT/struct pattern
# over an unvalidated payload, which forged payloads can reach at runtime contrary to Lean's inductive model.
def xal_match_has_unsafe_nested_catchall_p(clauses, tenv, marks):
    if (clauses is None):
        return None
    else:
        item = head(clauses)
        cl = (al_at(item, 0) if vecp(item) else item)
        sr = xal_split_match_clause(cl)
        if ((al_at(sr, 0) is None) or (al_at(sr, 4) is None)):
            return None
        else:
            pat = al_at(sr, 1)
            wild_p = xal_pat_wild_or_p(pat, tenv)
            if ((al_len(marks) > 0) and al_truthy(wild_p)):
                return True
            elif ((al_len(marks) > 0) and al_truthy(xal_pat_hits_marked_wild_p(pat, tenv, marks))):
                return True
            else:
                return xal_match_has_unsafe_nested_catchall_p(tail(clauses), tenv, xal_pat_mark_nested_ctors(pat, tenv, marks))

# Resolve each constructor field type list under `tp-env` for eta-retyping compatibility checks.
def xal_eta_field_kinds(ftypes, tp_env, tenv, acc):
    if (ftypes is None):
        return cons(True, reverse(acc))
    else:
        fk = xal_field_type_kind_in(head(ftypes), tp_env, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))
        if (fk is None):
            return cons(None, None)
        else:
            return xal_eta_field_kinds(tail(ftypes), tp_env, tenv, cons(fk, acc))

# Check that every constructor sub-pattern is `_` or a variable symbol (no nested constructors/literals), returning
# Lean binder identifiers (generating `__xal_rc<idx>` for `_`).
def xal_eta_flat_binders(args, idx, vmap, acc):
    if (args is None):
        return cons(True, reverse(acc))
    else:
        a = head(args)
        if al_eq(a, sym("_")):
            return xal_eta_flat_binders(tail(args), al_wrap((idx + 1)), vmap, cons(("__xal_rc" + str(idx)), acc))
        elif (symbolp(a) and
            (not (a is None)) and
            (not al_eq(a, True)) and
            (not ((not (vmap is None)) and (a in vmap) and (al_at(vmap.get(a), 2) is None)))):
            return xal_eta_flat_binders(tail(args), al_wrap((idx + 1)), vmap, cons(xal_lean_var(a), acc))
        else:
            return cons(None, None)

# When a type-changing ADT match arm `((C p1..pk) scrut)` returns the scrutinee directly (e.g. hygienic `let-result`
# / `let-some`) and `C`'s field types are identical under both `bk` and `ret-k`, emit the eta-equivalent Lean
# constructor arm `(cons pstr bstr)` (`| .C b0.. => (D.C b0.. : D T1..Tn)`) so Lean 4 typechecks the retyping.
def xal_typed_match_ctor_eta(pat, body, scrut_str, bk, ret_k, tenv):
    if (not (pairp(bk) and
        al_truthy(xaln_tag_p(bk, sym("data"))) and
        pairp(ret_k) and
        al_truthy(xaln_tag_p(ret_k, sym("data"))) and
        al_eq(head(tail(bk)), head(tail(ret_k))) and
        (not al_equal(bk, ret_k)) and
        pairp(body) and
        (tail(body) is None) and
        symbolp(head(body)) and
        al_equal(xal_lean_var(head(body)), scrut_str))):
        return None
    else:
        vmap = xal_tenv_vmap(tenv)
        hd = (head(pat) if (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))) else (pat if (symbolp(pat) and (not (pat is None))) else None))
        args = (tail(pat) if pairp(pat) else None)
        if ((hd is None) or (vmap is None) or (not (hd in vmap))):
            return None
        else:
            vi = vmap.get(hd)
            tname = al_at(vi, 0)
            vname = al_at(vi, 1)
            fields = al_at(vi, 2)
            ftypes = al_at(vi, 3)
            tps = al_at(vi, 4)
            if (not (al_eq(tname, head(tail(bk))) and
                al_num_eq(xal_proper_list_len(args), xal_proper_list_len(fields)))):
                return None
            else:
                tp_b = xal_make_tp_env(tps, xal_kind_targs(bk), {})
                tp_r = xal_make_tp_env(tps, xal_kind_targs(ret_k), {})
                fkb = xal_eta_field_kinds(ftypes, tp_b, tenv, None)
                fkr = xal_eta_field_kinds(ftypes, tp_r, tenv, None)
                bnds = xal_eta_flat_binders(args, 0, vmap, None)
                if (not (al_truthy(head(fkb)) and
                    al_truthy(head(fkr)) and
                    al_equal(tail(fkb), tail(fkr)) and
                    al_truthy(head(bnds)))):
                    return None
                else:
                    vn = xal_lean_variant_ident(vname)
                    tn = xal_lean_type_ident(tname)
                    cname = (tn + "." + vn)
                    bs = tail(bnds)
                    pstr = (("." + vn) if (bs is None) else ("." + vn + " " + xal_join(bs, " ")))
                    app = (cname if (bs is None) else (cname + " " + xal_join(bs, " ")))
                    bstr = ("(" + app + " : " + xal_kind_lean_type(ret_k) + ")")
                    return cons(pstr, bstr)

# Lowers the clauses a failed guarded arm continues with into the arms of a nested exhaustive Lean `match`; for an
# ADT scrutinee without a fallback, earlier unguarded constructor arms they miss are re-added (unreachable at
# runtime, they keep the nested match exhaustive). -> (cons kind arms) | (cons nil nil)
def xal_typed_match_rem_arms(rem0, bk, seen_ung, scrut_str, sk, vt, tsigs, tenv, rk):
    rem_cls = (
        (
            lambda rct:
                xal_append_fast(xal_filter_missing_unguarded(reverse(seen_ung), rct, None), rem0)
        )(xal_clauses_collect_top_ctors(rem0, tenv, {}))
        if (pairp(bk) and
            al_eq(head(bk), sym("data")) and
            (not al_truthy(xal_clauses_have_fallback_p(rem0, tenv))))
        else rem0
    )
    return xal_typed_match_clauses_with(rem_cls, scrut_str, sk, vt, tsigs, tenv, rk, None, {}, None, None, {}, None)

# Lowers typed `match` arms (including `:when` guards and `or` patterns) into exhaustive Lean `match` clauses.
def xal_typed_match_clauses_with(clauses, scrut_str, sk, vt, tsigs, tenv, ret_k, acc, seen_ctors, seen_ung, cov_wild, syn_ctors, syn_wild):
    bk = xal_strip_utd(sk)
    if (clauses is None):
        if ((ret_k is None) or (not al_truthy(xal_match_cov_complete_p(bk, seen_ctors, cov_wild, tenv)))):
            return cons(None, None)
        else:
            return cons(ret_k, reverse(acc))
    else:
        item = head(clauses)
        cl = (al_at(item, 0) if vecp(item) else item)
        from_or = (al_at(item, 1) if vecp(item) else None)
        is_last = al_bool((tail(clauses) is None))
        sr = xal_split_match_clause(cl)
        if ((al_at(sr, 0) is None) or (al_at(sr, 4) is None)):
            return cons(None, None)
        else:
            pat = al_at(sr, 1)
            hasg = al_at(sr, 2)
            guard = al_at(sr, 3)
            body = al_at(sr, 4)
            if (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and al_truthy(xaln_tag_p(pat, sym("or")))):
                if (tail(pat) is None):
                    return cons(None, None)
                else:
                    return xal_typed_match_clauses_with((
                        xal_match_expand_or_group_rev(reverse(tail(pat)), tail(cl), (lambda g0: (cons(sym("grp"), tail(clauses)) if (g0 is None) else g0))(xal_match_item_grp(item)), tail(clauses))
                        if al_truthy(hasg)
                        else xal_match_expand_or_tagged_rev(reverse(tail(pat)), tail(cl), tail(clauses))
                    ), scrut_str, sk, vt, tsigs, tenv, ret_k, acc, seen_ctors, seen_ung, cov_wild, syn_ctors, syn_wild)
            else:
                is_or_t_else = (xal_pat_or_lit_t_p(pat) if al_truthy(from_or) else None)
                if ((al_truthy(is_or_t_else) and pairp(bk) and al_truthy(xaln_tag_p(bk, sym("data")))) or
                    (al_truthy(xal_utd_p(sk)) and
                        pairp(bk) and
                        (al_truthy(xaln_tag_p(bk, sym("data"))) or al_truthy(xaln_tag_p(bk, sym("struct")))) and
                        al_truthy(xal_pat_catch_all_like_p(pat, tenv)))):
                    return cons(None, None)
                else:
                    return xal_let_ok_or(xal_fail_cons, (pinfo(xal_typed_match_pat(pat, sk, vt, tenv, al_bool((not al_truthy(from_or))), is_last)))(), (
                        lambda pstr:
                            (
                                lambda vt1:
                                    (
                                        lambda irref:
                                            (
                                                (
                                                    lambda eta:
                                                        (
                                                            lambda pstr_use:
                                                                (
                                                                    lambda br:
                                                                        (
                                                                            lambda jk:
                                                                                (
                                                                                    cons(None, None)
                                                                                    if (jk is None)
                                                                                    else (
                                                                                        lambda rk:
                                                                                            (
                                                                                                lambda arm:
                                                                                                    (
                                                                                                        lambda is_wild_cov:
                                                                                                            (
                                                                                                                lambda cv:
                                                                                                                    (
                                                                                                                        lambda sc2:
                                                                                                                            (
                                                                                                                                lambda syc2:
                                                                                                                                    (
                                                                                                                                        lambda su2:
                                                                                                                                            xal_typed_match_clauses_with(tail(clauses), scrut_str, sk, vt, tsigs, tenv, rk, cons(arm, acc), sc2, su2, (cov_wild if al_truthy(cov_wild) else is_wild_cov), syc2, (syn_wild if al_truthy(syn_wild) else is_wild_cov))
                                                                                                                                    )((seen_ung if (cv is None) else cons(cons(cv, item), seen_ung)))
                                                                                                                            )((syn_ctors if (cv is None) else map_put(syn_ctors, cv, True)))
                                                                                                                    )((seen_ctors if (cv is None) else map_put(seen_ctors, cv, True)))
                                                                                                            )((xal_pat_bool_lit(pat) if al_eq(bk, sym("bool")) else (None if (al_eq(pat, True) and pairp(bk) and al_eq(head(bk), sym("data"))) else xal_pat_top_ctor_covered(pat, tenv))))
                                                                                                    )((
                                                                                                            irref
                                                                                                            if al_truthy(irref)
                                                                                                            else (
                                                                                                                al_bool((not al_truthy(from_or))) and
                                                                                                                (al_eq(pat, True) and (pairp(bk) and al_eq(head(bk), sym("data"))))
                                                                                                            )
                                                                                                        ))
                                                                                            )(("| " + pstr_use + " => " + tail(br)))
                                                                                    )(jk)
                                                                                )
                                                                        )((None if (br is None) else (head(br) if (ret_k is None) else xal_kind_join(ret_k, head(br)))))
                                                                )((xal_typed_progn(body, vt1, tsigs, tenv, ret_k) if (eta is None) else cons(ret_k, tail(eta))))
                                                        )((pstr if (eta is None) else head(eta)))
                                                )(xal_typed_match_ctor_eta(pat, body, scrut_str, bk, ret_k, tenv))
                                                if (hasg is None)
                                                else (
                                                    lambda gr:
                                                        (
                                                            lambda vt_body:
                                                                (
                                                                    lambda br:
                                                                        (
                                                                            lambda jk:
                                                                                (
                                                                                    cons(None, None)
                                                                                    if ((not al_truthy(xal_boolish_p(gr))) or (jk is None))
                                                                                    else (
                                                                                        lambda rk:
                                                                                            (
                                                                                                lambda grp:
                                                                                                    (
                                                                                                        lambda rem0:
                                                                                                            (
                                                                                                                cons(None, None)
                                                                                                                if (rem0 is None)
                                                                                                                else (
                                                                                                                    lambda vt_rem:
                                                                                                                        (
                                                                                                                            lambda rcr0:
                                                                                                                                (
                                                                                                                                    cons(None, None)
                                                                                                                                    if (head(rcr0) is None)
                                                                                                                                    else (
                                                                                                                                        lambda rcr:
                                                                                                                                            (
                                                                                                                                                lambda rem_str:
                                                                                                                                                    (
                                                                                                                                                        lambda garm:
                                                                                                                                                            (
                                                                                                                                                                lambda cv:
                                                                                                                                                                    (
                                                                                                                                                                        lambda syc2:
                                                                                                                                                                            (
                                                                                                                                                                                lambda is_wild_syn:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda all_syn:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda pcr0:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda kres:
                                                                                                                                                                                                            (cons(None, None) if (kres is None) else (cons(kres, reverse(cons(garm, acc))) if al_truthy(all_syn) else (
                                                                                                                                                                                                                lambda pat_str:
                                                                                                                                                                                                                    cons(kres, reverse(cons(("| _ => " + pat_str), cons(garm, acc))))
                                                                                                                                                                                                            )((
                                                                                                                                                                                                                    rem_str
                                                                                                                                                                                                                    if (grp is None)
                                                                                                                                                                                                                    else ("(match " + scrut_str + " with " + xal_join(tail(pcr0), " ") + ")")
                                                                                                                                                                                                                ))))
                                                                                                                                                                                                    )((None if (head(pcr0) is None) else xal_kind_join(head(rcr0), head(pcr0))))
                                                                                                                                                                                            )((
                                                                                                                                                                                                    rcr0
                                                                                                                                                                                                    if (al_truthy(all_syn) or (grp is None))
                                                                                                                                                                                                    else xal_typed_match_rem_arms(tail(clauses), bk, seen_ung, scrut_str, sk, vt, tsigs, tenv, head(rcr0))
                                                                                                                                                                                                ))
                                                                                                                                                                                    )(xal_match_cov_complete_p(bk, syc2, (syn_wild if al_truthy(syn_wild) else is_wild_syn), tenv))
                                                                                                                                                                            )((
                                                                                                                                                                                    irref
                                                                                                                                                                                    if al_truthy(irref)
                                                                                                                                                                                    else (
                                                                                                                                                                                        al_bool((not al_truthy(from_or))) and
                                                                                                                                                                                        (al_eq(pat, True) and (pairp(bk) and al_eq(head(bk), sym("data"))))
                                                                                                                                                                                    )
                                                                                                                                                                                ))
                                                                                                                                                                    )((syn_ctors if (cv is None) else map_put(syn_ctors, cv, True)))
                                                                                                                                                            )((xal_pat_bool_lit(pat) if al_eq(bk, sym("bool")) else (None if (al_eq(pat, True) and pairp(bk) and al_eq(head(bk), sym("data"))) else xal_pat_top_ctor_covered(pat, tenv))))
                                                                                                                                                    )(("| " + pstr + " => (if _h_wg : " + tail(gr) + " then " + tail(br) + " else " + rem_str + ")"))
                                                                                                                                            )(("(match " + scrut_str + " with " + xal_join(rcr, " ") + ")"))
                                                                                                                                    )(tail(rcr0))
                                                                                                                                )
                                                                                                                        )(xal_typed_match_rem_arms(rem0, bk, seen_ung, scrut_str, sk, vt_rem, tsigs, tenv, rk))
                                                                                                                )((xal_vt_add_nz_from_pred([sym("not"), guard], vt) if al_truthy(irref) else vt))
                                                                                                            )
                                                                                                    )((tail(clauses) if (grp is None) else tail(grp)))
                                                                                            )(xal_match_item_grp(item))
                                                                                    )(jk)
                                                                                )
                                                                        )((None if (br is None) else (head(br) if (ret_k is None) else xal_kind_join(ret_k, head(br)))))
                                                                )(xal_typed_progn(body, vt_body, tsigs, tenv, ret_k))
                                                        )(xal_vt_add_nz_from_pred(guard, vt1))
                                                )(xal_typed_expr(guard, vt1, tsigs, tenv, True, sym("bool")))
                                            )
                                    )((None if al_truthy(is_or_t_else) else xal_pat_irrefutable_p(pat, tenv)))
                            )(al_at(pinfo, 1))
                    )(al_at(pinfo, 0)))

# Translates a typed `match` expression into Lean `match`, binding non-symbol scrutinees once in `__xal_tm`.
def xal_typed_match(scrut, clauses, vt, tsigs, tenv, expected_k):
    if (clauses is None):
        return None
    else:
        rs = xal_typed_expr(scrut, vt, tsigs, tenv, None, None)
        if (rs is None):
            return None
        else:
            sstr = tail(rs)
            use_let = al_bool((not symbolp(scrut)))
            sc_id = ("__xal_tm" if al_truthy(use_let) else sstr)
            tcls = xal_tag_match_clauses(clauses, None, None)
            cr = (
                cons(None, None)
                if al_truthy(xal_match_has_unsafe_nested_catchall_p(tcls, tenv, {}))
                else xal_typed_match_clauses_with(tcls, sc_id, head(rs), vt, tsigs, tenv, expected_k, None, {}, None, None, {}, None)
            )
            if (head(cr) is None):
                return None
            elif al_truthy(use_let):
                return cons(
                    head(cr),
                    ("(let __xal_tm := " + sstr + "; (match __xal_tm with " + xal_join(tail(cr), " ") + "))")
                )
            else:
                return cons(head(cr), ("(match " + sstr + " with " + xal_join(tail(cr), " ") + ")"))

# Identifies typed packed-vector kinds whose `(len v)` lowers to `Int.ofNat v.length`.
def xal_typed_vec_len_kind_p(k):
    return (
        al_eq(k, sym("i64vec")) or
        (
            al_eq(k, sym("f64vec")) or
            (al_eq(k, sym("f32vec")) or (al_eq(k, sym("i32vec")) or al_eq(k, sym("u8vec"))))
        )
    )

# Translates an f32 operation's input, rounding integers to f32 before widening for the typed model.
def xal_typed_as_float(expr, vt, tsigs, tenv):
    r = xal_typed_expr(expr, vt, tsigs, tenv, None, sym("float"))
    if (r is None):
        return None
    elif al_truthy(xaln_tag_p(r, sym("float"))):
        return tail(r)
    elif al_truthy(xaln_tag_p(r, sym("int"))):
        return ("(aIntToF32Float " + tail(r) + ")")
    else:
        return None

# Translates literal `f32-vec-from-list` elements into Lean `Float` expressions rounded via `aF32Cast`.
def xal_typed_float_list(xs, vt, tsigs, tenv, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        s = xal_typed_as_float(head(xs), vt, tsigs, tenv)
        if (s is None):
            return cons(None, None)
        else:
            return xal_typed_float_list(tail(xs), vt, tsigs, tenv, cons(("(aF32Cast " + s + ")"), acc))

# Translates literal `i32`/`u8`-vec-from-list elements into Lean `Int` terms optionally wrapped with a range helper.
def xal_typed_int_list(xs, vt, tsigs, tenv, wrap_fn, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        r = xal_typed_expr(head(xs), vt, tsigs, tenv, None, sym("int"))
        if ((r is None) or (not al_truthy(xaln_tag_p(r, sym("int"))))):
            return cons(None, None)
        else:
            return xal_typed_int_list(tail(xs), vt, tsigs, tenv, wrap_fn, cons((tail(r) if (wrap_fn is None) else ("(" + wrap_fn + " " + tail(r) + ")")), acc))

# Detects calls to typed user functions inside `and`/`or` tails so short-circuiting uses dependent `if _h :`.
def xal_expr_has_tsigs_call_p(work, tsigs):
    if (work is None):
        return None
    else:
        e = head(work)
        rem = tail(work)
        if vecp(e):
            return xal_expr_has_tsigs_call_p(rem, tsigs)
        elif (not pairp(e)):
            return xal_expr_has_tsigs_call_p(rem, tsigs)
        else:
            hd = head(e)
            if (symbolp(hd) and al_eq(hd, sym("quote"))):
                return xal_expr_has_tsigs_call_p(rem, tsigs)
            elif (symbolp(hd) and (hd in tsigs)):
                return True
            else:
                next = (xal_rev_append(e, rem) if al_truthy(xal_proper_list_p(e)) else rem)
                return xal_expr_has_tsigs_call_p(next, tsigs)

# Emits short-circuiting `and` via nested dependent `if _h :` expressions so later clauses receive earlier refinements.
def xal_typed_and_dep(args, vt, tsigs, tenv):
    if (args is None):
        return cons(sym("bool"), "true")
    elif (tail(args) is None):
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"))
        if al_truthy(xal_boolish_p(r)):
            return r
        else:
            return None
    else:
        r1 = xal_typed_expr(head(args), vt, tsigs, tenv, True, sym("bool"))
        if (not al_truthy(xal_boolish_p(r1))):
            return None
        else:
            vt1 = xal_vt_add_nz_from_pred(head(args), vt)
            r2 = xal_typed_and_dep(tail(args), vt1, tsigs, tenv)
            if (r2 is None):
                return None
            else:
                return cons(head(r2), ("(if _h : " + tail(r1) + " then " + tail(r2) + " else false)"))

# Emits short-circuiting `or` via nested dependent `if _h :` expressions, refining later clauses with negated tests.
def xal_typed_or_dep(args, vt, tsigs, tenv):
    if (args is None):
        return cons(sym("bool"), "false")
    elif (tail(args) is None):
        r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"))
        if al_truthy(xal_boolish_p(r)):
            return r
        else:
            return None
    else:
        r1 = xal_typed_expr(head(args), vt, tsigs, tenv, True, sym("bool"))
        if (not al_truthy(xal_boolish_p(r1))):
            return None
        else:
            vt1 = xal_vt_add_nz_from_pred([sym("not"), head(args)], vt)
            r2 = xal_typed_or_dep(tail(args), vt1, tsigs, tenv)
            if (r2 is None):
                return None
            else:
                return cons(
                    xal_andor_kind(sym("or"), [head(r1), head(r2)]),
                    ("(if _h : " + tail(r1) + " then true else " + tail(r2) + ")")
                )

# Rebinds parallel `let` variables from temporary `__xal_pb_N` names after all initializers have been evaluated.
def xal_emit_par_let_rebinds(pnames, tnames, bstr):
    if (pnames is None):
        return bstr
    else:
        return ("(let " + head(pnames) + " := " + head(tnames) + "; " + xal_emit_par_let_rebinds(tail(pnames), tail(tnames), bstr) + ")")

# Evaluates parallel `let` initializers into sequential `__xal_pb_N` temps to preserve non-recursive scoping in Lean.
def xal_emit_par_let_temps(pnames, vstrs, bstr, idx, tnames):
    if (vstrs is None):
        return xal_emit_par_let_rebinds(pnames, reverse(tnames), bstr)
    else:
        tn = ("__xal_pb_" + str(idx))
        return ("(let " + tn + " := " + head(vstrs) + "; " + xal_emit_par_let_temps(pnames, tail(vstrs), bstr, al_wrap((idx + 1)), cons(tn, tnames)) + ")")

# Translates an expression into native Lean typed syntax and taints untrusted `bool` results into `'tbool`.
def xal_typed_expr(expr, vt, tsigs, tenv, prop_ctx, expected_k):
    return xal_taint_result(expr, tsigs, xal_typed_expr_core(expr, vt, tsigs, tenv, prop_ctx, xal_strip_utd(expected_k)))

# Core native typed translator lowering scalars, structs, ADTs, typed vectors, and control flow to Lean terms.
def xal_typed_expr_core(expr, vt, tsigs, tenv, prop_ctx, expected_k):
    if numberp(expr):
        return cons(sym("int"), xal_lean_int(expr))
    elif al_eq(expr, True):
        return cons(sym("bool"), "true")
    elif (expr is None):
        return cons(sym("bool"), "false")
    elif stringp(expr):
        return cons(sym("str"), xal_lean_str(expr))
    elif symbolp(expr):
        k = vt.get(expr)
        if (not (k is None)):
            return cons(k, xal_lean_var(expr))
        else:
            vmap = xal_tenv_vmap(tenv)
            if ((not (vmap is None)) and (expr in vmap) and (al_at(vmap.get(expr), 2) is None)):
                vi = vmap.get(expr)
                tname = al_at(vi, 0)
                vname = al_at(vi, 1)
                tps = al_at(vi, 4)
                cname = (xal_lean_type_ident(tname) + "." + xal_lean_variant_ident(vname))
                if (tps is None):
                    return cons([sym("data"), tname, None], cname)
                elif (pairp(expected_k) and
                    al_truthy(xaln_tag_p(expected_k, sym("data"))) and
                    al_eq(head(tail(expected_k)), tname)):
                    return cons(expected_k, ("(" + cname + " : " + xal_kind_lean_type(expected_k) + ")"))
                else:
                    return None
            else:
                return None
    elif (not pairp(expr)):
        return None
    elif (not symbolp(head(expr))):
        return None
    elif (not al_truthy(xal_proper_list_p(expr))):
        return None
    else:
        hd = head(expr)
        args = tail(expr)
        len_2 = xal_proper_list_len(args)
        aop = xal_typed_arith_op(hd)
        fxop = xal_fx_bin_int_fn(hd)
        cop = xal_typed_cmp_op(hd)
        vmap = xal_tenv_vmap(tenv)
        sop = xal_tenv_sop(tenv)
        smap = xal_tenv_smap(tenv)
        dmap = xal_tenv_dmap(tenv)
        if (not (aop is None)):
            if (al_equal(aop, "Int.fdiv") or al_equal(aop, "Int.fmod")):
                if ((not al_num_eq(len_2, 2)) or (not al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, None)))):
                    return None
                else:
                    return xal_let_ok_nil((ir(xal_int_args_typed(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
            elif al_num_eq(len_2, 0):
                if al_equal(aop, "+"):
                    return cons(sym("int"), "0")
                elif al_equal(aop, "*"):
                    return cons(sym("int"), "1")
                else:
                    return None
            elif al_num_eq(len_2, 1):
                r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"))
                if ((r is None) or
                    (not (al_truthy(xaln_tag_p(r, sym("int"))) or al_truthy(xal_utd_int_p(head(r)))))):
                    return None
                elif al_equal(aop, "-"):
                    return cons(sym("int"), ("(0 - " + tail(r) + ")"))
                else:
                    return r
            else:
                return xal_let_ok_nil((ir(xal_int_args_typed(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
        elif (not (fxop is None)):
            if (not al_truthy(xal_fix61_expr_list_p(args, vt))):
                return None
            elif (al_eq(hd, sym("fx-")) and al_num_eq(len_2, 1)):
                r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"))
                if ((r is None) or (not al_truthy(xaln_tag_p(r, sym("int"))))):
                    return None
                else:
                    return cons(sym("int"), ("(aFxSubInt 0 " + tail(r) + ")"))
            elif ((al_eq(hd, sym("fx+")) or al_eq(hd, sym("fx*"))) and al_num_eq(len_2, 1)):
                r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("int"))
                if ((r is None) or (not al_truthy(xaln_tag_p(r, sym("int"))))):
                    return None
                else:
                    return cons(sym("int"), ("(aFxWrap " + tail(r) + ")"))
            elif al_truthy(xal_fx_div_op_p(hd)):
                if ((not al_num_eq(len_2, 2)) or (not al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, True)))):
                    return None
                else:
                    return xal_let_ok_nil((rs(xal_typed_expr_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
            elif al_truthy((
                al_bool(al_num_eq(len_2, 2))
                if al_truthy(xal_int_bin_only_op_p(hd))
                else al_bool((len_2 >= 2))
            )):
                return xal_let_ok_nil((rs(xal_typed_expr_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
            else:
                return None
        elif (not (cop is None)):
            if ((not al_num_eq(len_2, 2)) or
                (al_truthy(xal_fx_cmp_op_p(hd)) and (not al_truthy(xal_fix61_expr_list_p(args, vt))))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, None)
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, None)
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_truthy(xal_int_operand_pair_ok_p(head(r0), head(r1), xal_fx_cmp_op_p(hd)))):
                    is_fx = xal_fx_cmp_op_p(hd)
                    s0 = (("(aFxWrap " + tail(r0) + ")") if al_truthy(is_fx) else tail(r0))
                    s1 = (("(aFxWrap " + tail(r1) + ")") if al_truthy(is_fx) else tail(r1))
                    cmp = (s0 + " " + cop + " " + s1)
                    return cons(sym("bool"), (cmp if al_truthy(prop_ctx) else ("(decide (" + cmp + "))")))
                else:
                    return None
        elif (al_eq(hd, sym("eq")) or al_eq(hd, sym("equal"))):
            if (not al_num_eq(len_2, 2)):
                return None
            else:
                r0a = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, None)
                r1 = (
                    xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, head(r0a))
                    if (not (r0a is None))
                    else xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, None)
                )
                r0 = (
                    xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, head(r1))
                    if ((r0a is None) and (not (r1 is None)))
                    else r0a
                )
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_equal(head(r0), head(r1)) and
                    al_truthy(xal_comparison_kind_p(hd, head(r0), tenv))):
                    cmp = (tail(r0) + " = " + tail(r1))
                    return cons(sym("bool"), (cmp if al_truthy(prop_ctx) else ("(decide (" + cmp + "))")))
                else:
                    return None
        elif al_eq(hd, sym("not")):
            if (not al_num_eq(len_2, 1)):
                return None
            else:
                r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"))
                if al_truthy(xal_boolish_p(r)):
                    return cons(sym("bool"), ("(!" + tail(r) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i64vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i64vec")))):
                return cons(sym("int"), ("(aI64VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("i64-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_i64vec_safe_p(sym("i64-vec-make"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("int"))) and
                    al_truthy(xaln_tag_p(r1, sym("int")))):
                    return cons(sym("i64vec"), ("(aI64VecMakeTyped " + tail(r0) + " " + tail(r1) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_i64vec_safe_p(sym("i64-vec-ref"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i64vec"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int")))):
                    return cons(sym("int"), ("(aI64VecRefTyped " + tail(r0) + " " + tail(r1) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_i64vec_safe_p(sym("i64-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i64vec"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("i64vec"), ("(aI64VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i64vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i64vec")))):
                return cons(sym("int"), ("(aSumInts " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("f32-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("f32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("f32vec")))):
                return cons(sym("int"), ("(aF32VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("f32-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-make"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int"))
                s1 = xal_typed_as_float(nth(1, args), vt, tsigs, tenv)
                if ((not (r0 is None)) and al_truthy(xaln_tag_p(r0, sym("int"))) and (not (s1 is None))):
                    return cons(sym("f32vec"), ("(aF32VecMakeTyped " + tail(r0) + " " + s1 + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("f32-vec-from-list")) and al_num_eq(len_2, 1)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-from-list"), args, vt))):
                return None
            else:
                return xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(fr(xal_typed_float_list(lr, vt, tsigs, tenv, None))), cons(sym("f32vec"), ("[" + xal_join(fr, ", ") + "]")))
        elif (al_eq(hd, sym("f32-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-ref"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("f32vec"), sym("int"), sym("float"), "(aF32VecRefTyped ")
        elif (al_eq(hd, sym("f32-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                s2 = xal_typed_as_float(nth(2, args), vt, tsigs, tenv)
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (s2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("f32vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int")))):
                    return cons(sym("f32vec"), ("(aF32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + s2 + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("f32-vec-add")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-add"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("f32vec"), "(aF32VecAddTyped ")
        elif (al_eq(hd, sym("f32-vec-scale")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-scale"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec"))
                s1 = xal_typed_as_float(nth(1, args), vt, tsigs, tenv)
                if ((not (r0 is None)) and al_truthy(xaln_tag_p(r0, sym("f32vec"))) and (not (s1 is None))):
                    return cons(sym("f32vec"), ("(aF32VecScaleTyped " + tail(r0) + " " + s1 + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("f32-vec-dot")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-dot"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("f32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("float"), "(aF32VecDotTyped ")
        elif (al_eq(hd, sym("f32-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("f32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("f32vec")))):
                return cons(sym("float"), ("(aF32VecSumTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("i32-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i32vec")))):
                return cons(sym("int"), ("(aI32VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("i32-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-make"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("int"), sym("int"), sym("i32vec"), "(aI32VecMakeTyped ")
        elif (al_eq(hd, sym("i32-vec-from-list")) and al_num_eq(len_2, 1)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-from-list"), args, vt))):
                return None
            else:
                return xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_typed_int_list(lr, vt, tsigs, tenv, "aI32Wrap", None))), cons(sym("i32vec"), ("[" + xal_join(ir, ", ") + "]")))
        elif (al_eq(hd, sym("i32-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-ref"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("i32vec"), sym("int"), sym("int"), "(aI32VecRefTyped ")
        elif (al_eq(hd, sym("i32-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("i32vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("i32vec"), ("(aI32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i32-vec-add")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-add"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("i32vec"), "(aI32VecAddTyped ")
        elif (al_eq(hd, sym("i32-vec-dot")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-dot"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("i32vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("int"), "(aI32VecDotTyped ")
        elif (al_eq(hd, sym("i32-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("i32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i32vec")))):
                return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aI32Wrap))"))
            else:
                return None
        elif (al_eq(hd, sym("u8-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("u8vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("u8vec")))):
                return cons(sym("int"), ("(aU8VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("u8-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-make"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("int")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("int"), sym("int"), sym("u8vec"), "(aU8VecMakeTyped ")
        elif (al_eq(hd, sym("u8-vec-from-list")) and al_num_eq(len_2, 1)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-from-list"), args, vt))):
                return None
            else:
                return xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_typed_int_list(lr, vt, tsigs, tenv, "aU8Wrap", None))), cons(sym("u8vec"), ("[" + xal_join(ir, ", ") + "]")))
        elif (al_eq(hd, sym("u8-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-ref"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("u8vec")), xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int")), sym("u8vec"), sym("int"), sym("int"), "(aU8VecRefTyped ")
        elif (al_eq(hd, sym("u8-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("u8vec"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("u8vec"), ("(aU8VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("u8-vec-find")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-find"), args, vt))):
                return None
            else:
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, sym("u8vec"))
                r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, sym("int"))
                r2 = xal_typed_expr(nth(2, args), vt, tsigs, tenv, None, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("int"), ("(aU8VecFindTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("u8-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("u8vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("u8vec")))):
                return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aU8Wrap))"))
            else:
                return None
        elif (al_eq(hd, sym("null")) and al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, None)
            if ((not (r is None)) and al_truthy(xal_list_kind_p(head(r)))):
                em = ("(" + tail(r) + ").isEmpty")
                return cons(sym("bool"), ((em + " = true") if al_truthy(prop_ctx) else em))
            else:
                return None
        elif ((al_eq(hd, sym("length")) or al_eq(hd, sym("len")) or al_eq(hd, sym("string-length"))) and
            al_num_eq(len_2, 1)):
            r = xal_typed_expr(head(args), vt, tsigs, tenv, None, None)
            if (r is None):
                return None
            elif (al_truthy(xaln_tag_p(r, sym("str"))) and
                (al_eq(hd, sym("len")) or al_eq(hd, sym("string-length")))):
                return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").utf8ByteSize)"))
            elif (((al_eq(hd, sym("length")) or al_eq(hd, sym("len"))) and al_truthy(xal_list_kind_p(head(r)))) or
                (al_eq(hd, sym("len")) and al_truthy(xal_typed_vec_len_kind_p(head(r))))):
                return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").length)"))
            else:
                return None
        elif al_eq(hd, sym("and")):
            if al_num_eq(len_2, 0):
                return cons(sym("bool"), "true")
            elif al_num_eq(len_2, 1):
                r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"))
                if al_truthy(xal_boolish_p(r)):
                    return r
                else:
                    return None
            elif al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)):
                return xal_typed_and_dep(args, vt, tsigs, tenv)
            else:
                ro = xal_typed_bool_operands(args, vt, tsigs, tenv, None, None)
                if (head(ro) is None):
                    return None
                else:
                    return cons(
                        xal_andor_kind(sym("and"), al_at(tail(ro), 0)),
                        xal_fold_infix("&&", tail(al_at(tail(ro), 1)), head(al_at(tail(ro), 1)))
                    )
        elif al_eq(hd, sym("or")):
            if al_num_eq(len_2, 0):
                return cons(sym("bool"), "false")
            elif al_num_eq(len_2, 1):
                r = xal_typed_expr(head(args), vt, tsigs, tenv, None, sym("bool"))
                if al_truthy(xal_boolish_p(r)):
                    return r
                else:
                    return None
            elif al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)):
                return xal_typed_or_dep(args, vt, tsigs, tenv)
            else:
                ro = xal_typed_bool_operands(args, vt, tsigs, tenv, None, None)
                if (head(ro) is None):
                    return None
                else:
                    return cons(
                        xal_andor_kind(sym("or"), al_at(tail(ro), 0)),
                        xal_fold_infix("||", tail(al_at(tail(ro), 1)), head(al_at(tail(ro), 1)))
                    )
        elif (al_eq(hd, sym("if")) and al_num_eq(len_2, 3)):
            cond_e = nth(0, args)
            rc = xal_typed_expr(cond_e, vt, tsigs, tenv, True, sym("bool"))
            vt_t = xal_vt_add_nz_from_pred(cond_e, vt)
            vt_f = xal_vt_add_nz_from_pred([sym("not"), cond_e], vt)
            rt0 = xal_typed_expr(nth(1, args), vt_t, tsigs, tenv, None, expected_k)
            exp_b = (expected_k if (not (expected_k is None)) else (None if (rt0 is None) else head(rt0)))
            rf = xal_typed_expr(nth(2, args), vt_f, tsigs, tenv, None, exp_b)
            rt = (
                xal_typed_expr(nth(1, args), vt_t, tsigs, tenv, None, head(rf))
                if ((rt0 is None) and (not (rf is None)) and (expected_k is None))
                else rt0
            )
            if ((not (rc is None)) and
                (not (rt is None)) and
                (not (rf is None)) and
                al_truthy(xal_boolish_p(rc)) and
                (not (xal_kind_join(head(rt), head(rf)) is None))):
                return cons(
                    xal_kind_join(head(rt), head(rf)),
                    ("(if _h : " + tail(rc) + " then " + tail(rt) + " else " + tail(rf) + ")")
                )
            else:
                return None
        elif (al_eq(hd, sym("progn")) or al_eq(hd, sym("with-arena"))):
            return xal_typed_progn(args, vt, tsigs, tenv, expected_k)
        elif al_eq(hd, sym("cond")):
            return xal_typed_cond(args, vt, tsigs, tenv, expected_k)
        elif (al_eq(hd, sym("match")) and (len_2 >= 2)):
            return xal_typed_match(head(args), tail(args), vt, tsigs, tenv, expected_k)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
            (len_2 >= 2) and
            al_truthy(xal_proper_list_p(head(args)))):
            seq_p = al_eq(hd, sym("let*"))
            return xal_let_ok_nil((info(xal_typed_let_binds(head(args), vt, tsigs, tenv, seq_p, None, None, vt)))(), (
                lambda pnames:
                    (
                        lambda vstrs:
                            (
                                lambda vt2:
                                    (
                                        lambda rbody:
                                            (None if (rbody is None) else (cons(head(rbody), xal_typed_let_star_emit(pnames, vstrs, tail(rbody))) if (al_truthy(seq_p) or (pnames is None) or (tail(pnames) is None)) else cons(head(rbody), xal_emit_par_let_temps(pnames, vstrs, tail(rbody), 0, None))))
                                    )(xal_typed_progn(tail(args), vt2, tsigs, tenv, expected_k))
                            )(al_at(info, 2))
                    )(al_at(info, 1))
            )(al_at(info, 0)))
        elif ((not (vmap is None)) and (hd in vmap)):
            vi = vmap.get(hd)
            tname = al_at(vi, 0)
            vname = al_at(vi, 1)
            ftypes = al_at(vi, 3)
            tps = al_at(vi, 4)
            cname = (xal_lean_type_ident(tname) + "." + xal_lean_variant_ident(vname))
            if (not al_num_eq(len_2, xal_proper_list_len(ftypes))):
                return None
            elif (tps is None):
                fkinds = xal_field_kinds_list(ftypes, smap, dmap, None)
                return xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                    [sym("data"), tname, None],
                    (cname if (astrs is None) else ("(" + cname + " " + xal_join(astrs, " ") + ")"))
                ))
            else:
                exp_targs = (
                    xal_kind_targs(expected_k)
                    if (pairp(expected_k) and
                        al_truthy(xaln_tag_p(expected_k, sym("data"))) and
                        al_eq(head(tail(expected_k)), tname))
                    else None
                )
                if (not (exp_targs is None)):
                    tp_env = xal_make_tp_env(tps, exp_targs, {})
                    fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None)
                    return xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), (
                        lambda app:
                            cons(expected_k, ("(" + app + " : " + xal_kind_lean_type(expected_k) + ")"))
                    )((cname if (astrs is None) else (cname + " " + xal_join(astrs, " ")))))
                else:
                    ir = xal_typed_infer_ctor_args(args, ftypes, tps, {}, vt, tsigs, tenv, None)
                    if (head(ir) is None):
                        return None
                    else:
                        tp_env = head(tail(ir))
                        astrs = tail(tail(ir))
                        return xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), (
                            lambda rk:
                                (
                                    lambda app:
                                        cons(rk, ("(" + app + " : " + xal_kind_lean_type(rk) + ")"))
                                )((cname if (astrs is None) else (cname + " " + xal_join(astrs, " "))))
                        )([sym("data"), tname, tr]))
        elif ((not (sop is None)) and (hd in sop)):
            opinfo = sop.get(hd)
            okind = al_at(opinfo, 0)
            sn = al_at(opinfo, 1)
            tps = al_at(opinfo, 4)
            if al_eq(okind, sym("make")):
                ftypes = al_at(opinfo, 3)
                mkname = (xal_lean_type_ident(sn) + ".mk")
                if (not al_num_eq(len_2, xal_proper_list_len(ftypes))):
                    return None
                elif (tps is None):
                    fkinds = xal_field_kinds_list(ftypes, smap, dmap, None)
                    return xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                        [sym("struct"), sn, None],
                        (mkname if (astrs is None) else ("(" + mkname + " " + xal_join(astrs, " ") + ")"))
                    ))
                else:
                    exp_targs = (
                        xal_kind_targs(expected_k)
                        if (pairp(expected_k) and
                            al_truthy(xaln_tag_p(expected_k, sym("struct"))) and
                            al_eq(head(tail(expected_k)), sn))
                        else None
                    )
                    if (not (exp_targs is None)):
                        tp_env = xal_make_tp_env(tps, exp_targs, {})
                        fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None)
                        return xal_let_ok_nil((astrs(xal_typed_call_args(args, fkinds, vt, tsigs, tenv, None)))(), (
                            lambda app:
                                cons(expected_k, ("(" + app + " : " + xal_kind_lean_type(expected_k) + ")"))
                        )((mkname if (astrs is None) else (mkname + " " + xal_join(astrs, " ")))))
                    else:
                        ir = xal_typed_infer_ctor_args(args, ftypes, tps, {}, vt, tsigs, tenv, None)
                        if (head(ir) is None):
                            return None
                        else:
                            tp_env = head(tail(ir))
                            astrs = tail(tail(ir))
                            return xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), (
                                lambda rk:
                                    (
                                        lambda app:
                                            cons(rk, ("(" + app + " : " + xal_kind_lean_type(rk) + ")"))
                                    )((mkname if (astrs is None) else (mkname + " " + xal_join(astrs, " "))))
                            )([sym("struct"), sn, tr]))
            elif (al_eq(okind, sym("get")) and al_num_eq(len_2, 1)):
                r0 = xal_typed_expr(head(args), vt, tsigs, tenv, None, None)
                if ((r0 is None) or
                    (not pairp(xal_strip_utd(head(r0)))) or
                    (not al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct")))) or
                    (not al_eq(head(tail(xal_strip_utd(head(r0)))), sn))):
                    return None
                else:
                    tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), {})
                    fk0 = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap)
                    fk = (fk0 if (tps is None) else xal_utd_kind(fk0))
                    return cons(fk, (tail(r0) + "." + xal_lean_ident(al_at(opinfo, 2))))
            elif (al_eq(okind, sym("set")) and al_num_eq(len_2, 2)):
                r0 = xal_typed_expr(nth(0, args), vt, tsigs, tenv, None, None)
                if ((r0 is None) or
                    (not pairp(xal_strip_utd(head(r0)))) or
                    (not al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct")))) or
                    (not al_eq(head(tail(xal_strip_utd(head(r0)))), sn))):
                    return None
                else:
                    tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), {})
                    fk = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap)
                    r1 = xal_typed_expr(nth(1, args), vt, tsigs, tenv, None, fk)
                    if ((not (r1 is None)) and al_truthy(xal_kind_boundary_ok_p(head(r1), fk, True))):
                        return cons(
                            xal_strip_utd(head(r0)),
                            ("{ " + tail(r0) + " with " + xal_lean_ident(al_at(opinfo, 2)) + " := " + tail(r1) + " }")
                        )
                    else:
                        return None
            else:
                return None
        elif (hd in tsigs):
            sig = tsigs.get(hd)
            rk = head(sig)
            pks = tail(sig)
            return xal_let_ok_nil((ra(xal_typed_call_args(args, pks, vt, tsigs, tenv, None)))(), (
                lambda cname, astrs:
                    cons(rk, (cname if (astrs is None) else ("(" + cname + " " + xal_join(astrs, " ") + ")")))
            )((xal_lean_ident(hd) + "_typed"), ra))
        else:
            return None

# Contract Prop / Term Translator for <name>_spec theorem emission
# Maps integer arithmetic operators in contract clauses to Lean infix operators or `Int.fdiv`/`Int.fmod`.
def xal_contract_arith_op(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("+")):
        return "+"
    elif al_equal(__xar_case_k, sym("-")):
        return "-"
    elif al_equal(__xar_case_k, sym("*")):
        return "*"
    elif al_equal(__xar_case_k, sym("/")):
        return "Int.fdiv"
    elif al_equal(__xar_case_k, sym("mod")):
        return "Int.fmod"
    else:
        return None

# Runtime `equal` compares maps order-insensitively and floats numerically, but Lean's derived structural `=` does not.
# A typed `equal` may therefore be emitted as `=` only when the compared kind contains no AVal / float / generic
# payload (those compare through aEqual/aValEq in the untyped path instead).
# Checks whether a type expression contains no `AVal`, float, or generic payload so Lean `=` matches runtime `equal`.
def xal_type_avalfree_p_with(ty, tpset, smap, dmap, depth):
    if (depth <= 0):
        return None
    elif (ty is None):
        return None
    elif symbolp(ty):
        if ((not (tpset is None)) and (not (member(ty, tpset) is None))):
            return None
        else:
            s = xal_unbang_type_str(ty)
            if (al_equal(s, "i64") or
                al_equal(s, "int") or
                al_equal(s, "fixnum") or
                al_equal(s, "bool") or
                al_equal(s, "str") or
                al_equal(s, "string") or
                al_equal(s, "i64-vec") or
                al_equal(s, "i32-vec") or
                al_equal(s, "u8-vec")):
                return True
            elif ((not (smap is None)) and
                (ty in smap) and
                al_truthy(al_at(smap.get(ty), 3)) and
                (al_at(smap.get(ty), 4) is None)):
                return xal_all_avalfree_p_with(al_at(smap.get(ty), 2), None, smap, dmap, al_wrap((depth - 1)))
            elif ((not (dmap is None)) and (ty in dmap) and (al_at(dmap.get(ty), 2) is None)):
                return xal_data_avalfree_p_with(al_at(dmap.get(ty), 1), None, smap, dmap, al_wrap((depth - 1)))
            else:
                return None
    elif (pairp(ty) and al_truthy(xal_proper_list_p(ty)) and symbolp(head(ty))):
        hd = head(ty)
        targs = tail(ty)
        tlen = xal_proper_list_len(tail(ty))
        hs = xal_unbang_type_str(head(ty))
        if (al_equal(string_downcase(str(hd)), "list") and al_num_eq(tlen, 1)):
            return xal_type_avalfree_p_with(head(targs), tpset, smap, dmap, al_wrap((depth - 1)))
        elif (((al_equal(hs, "vec") or al_equal(hs, "pvec")) and al_num_eq(tlen, 1)) or
            ((al_equal(hs, "map") or al_equal(hs, "pair")) and al_num_eq(tlen, 2))):
            return None
        elif ((not (smap is None)) and
            (hd in smap) and
            al_truthy(al_at(smap.get(hd), 3)) and
            al_num_eq(tlen, xal_proper_list_len(al_at(smap.get(hd), 4)))):
            return (
                xal_all_avalfree_p_with(targs, tpset, smap, dmap, al_wrap((depth - 1)))
                if al_truthy(xal_all_avalfree_p_with(al_at(smap.get(hd), 2), al_at(smap.get(hd), 4), smap, dmap, al_wrap((depth - 1))))
                else None
            )
        elif ((not (dmap is None)) and
            (hd in dmap) and
            al_num_eq(tlen, xal_proper_list_len(al_at(dmap.get(hd), 2)))):
            return (
                xal_all_avalfree_p_with(targs, tpset, smap, dmap, al_wrap((depth - 1)))
                if al_truthy(xal_data_avalfree_p_with(al_at(dmap.get(hd), 1), al_at(dmap.get(hd), 2), smap, dmap, al_wrap((depth - 1))))
                else None
            )
        else:
            return None
    else:
        return None

# Verifies `AVal`/float-freedom across all field types of a struct or variant.
def xal_all_avalfree_p_with(ftypes, tpset, smap, dmap, depth):
    if (ftypes is None):
        return True
    elif al_truthy(xal_type_avalfree_p_with(head(ftypes), tpset, smap, dmap, depth)):
        return xal_all_avalfree_p_with(tail(ftypes), tpset, smap, dmap, depth)
    else:
        return None

# Verifies `AVal`/float-freedom across all variants of a `data` declaration.
def xal_data_avalfree_p_with(vs, tpset, smap, dmap, depth):
    if (vs is None):
        return True
    elif al_truthy(xal_all_avalfree_p_with(al_at(head(vs), 2), tpset, smap, dmap, depth)):
        return xal_data_avalfree_p_with(tail(vs), tpset, smap, dmap, depth)
    else:
        return None

# Checks that every instantiated type-argument kind in a list is free of `AVal` and floats.
def xal_kind_list_avalfree_p(ks, smap, dmap):
    if (ks is None):
        return True
    elif al_truthy(xal_kind_avalfree_p(head(ks), smap, dmap)):
        return xal_kind_list_avalfree_p(tail(ks), smap, dmap)
    else:
        return None

# Determines whether an internal type kind is free of `AVal`/float payloads for sound Lean `=` lowering.
def xal_kind_avalfree_p(k, smap, dmap):
    if (al_eq(k, sym("int")) or
        al_eq(k, sym("bool")) or
        al_eq(k, sym("str")) or
        al_eq(k, sym("i64vec")) or
        al_eq(k, sym("i32vec")) or
        al_eq(k, sym("u8vec"))):
        return True
    elif al_truthy(xal_list_kind_p(k)):
        return xal_kind_avalfree_p(head(tail(k)), smap, dmap)
    elif (pairp(k) and al_eq(head(k), sym("struct"))):
        sn = head(tail(k))
        targs = xal_kind_targs(k)
        if ((not (smap is None)) and (sn in smap)):
            return (
                xal_kind_list_avalfree_p(targs, smap, dmap)
                if al_truthy(xal_all_avalfree_p_with(al_at(smap.get(sn), 2), al_at(smap.get(sn), 4), smap, dmap, 16))
                else None
            )
        else:
            return None
    elif (pairp(k) and al_eq(head(k), sym("data"))):
        tn = head(tail(k))
        targs = xal_kind_targs(k)
        if ((not (dmap is None)) and (tn in dmap)):
            return (
                xal_kind_list_avalfree_p(targs, smap, dmap)
                if al_truthy(xal_data_avalfree_p_with(al_at(dmap.get(tn), 1), al_at(dmap.get(tn), 2), smap, dmap, 16))
                else None
            )
        else:
            return None
    else:
        return None

# Checks whether `eq`, `equal` or a numeric comparison is faithfully modelled by Lean's relation on a kind; `equal`
# on lists/structs/ADTs is excluded (unchecked elements and payloads can make it non-reflexive, V-01/V-05).
def xal_comparison_kind_p(op, kind, tenv):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("eq")):
        return al_eq(kind, sym("bool"))
    elif al_equal(__xar_case_k, sym("equal")):
        return (
            (
                xal_kind_avalfree_p(kind, xal_tenv_smap(tenv), xal_tenv_dmap(tenv))
                if al_truthy(xal_kind_decidable_eq_p(kind, xal_tenv_smap(tenv), xal_tenv_dmap(tenv)))
                else None
            )
            if (al_eq(kind, sym("int")) or
                al_eq(kind, sym("str")) or
                al_eq(kind, sym("bool")) or
                al_eq(kind, sym("i64vec")) or
                al_eq(kind, sym("i32vec")) or
                al_eq(kind, sym("u8vec")))
            else None
        )
    else:
        return al_eq(kind, sym("int"))

# Maps Alien comparison and equality operators to Lean `Prop` relation symbols (`≤`, `<`, `≥`, `>`, `=`).
def xal_contract_cmp_prop_op(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("<=")):
        return "≤"
    elif al_equal(__xar_case_k, sym("fx<=")):
        return "≤"
    elif al_equal(__xar_case_k, sym("<")):
        return "<"
    elif al_equal(__xar_case_k, sym("fx<")):
        return "<"
    elif al_equal(__xar_case_k, sym(">=")):
        return "≥"
    elif al_equal(__xar_case_k, sym("fx>=")):
        return "≥"
    elif al_equal(__xar_case_k, sym(">")):
        return ">"
    elif al_equal(__xar_case_k, sym("fx>")):
        return ">"
    elif al_equal(__xar_case_k, sym("=")):
        return "="
    elif al_equal(__xar_case_k, sym("fx=")):
        return "="
    elif al_equal(__xar_case_k, sym("eq")):
        return "="
    elif al_equal(__xar_case_k, sym("equal")):
        return "="
    else:
        return None

# Translates a list of contract subterms, optionally checking each against an expected kind.
def xal_contract_term_list(args, vt, tsigs, tenv, expected_k, acc):
    if (args is None):
        return cons(True, reverse(acc))
    else:
        r = xal_contract_term(head(args), vt, tsigs, tenv, expected_k)
        if ((r is None) or ((not (expected_k is None)) and (not al_equal(head(r), expected_k)))):
            return cons(None, None)
        else:
            return xal_contract_term_list(tail(args), vt, tsigs, tenv, expected_k, cons(tail(r), acc))

# Translates int-operator operands inside a contract (same admissibility as xal-int-args-typed).
def xal_int_args_contract(args, vt, tsigs, tenv, ks, ss):
    if (args is None):
        return cons(True, cons(reverse(ks), reverse(ss)))
    else:
        r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"))
        if ((r is None) or (not (al_eq(head(r), sym("int")) or al_truthy(xal_utd_int_p(head(r)))))):
            return cons(None, None)
        else:
            return xal_int_args_contract(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss))

# Translates function call arguments inside a contract against a typed callee's parameter kinds.
def xal_contract_call_args(args, param_kinds, vt, tsigs, tenv, acc):
    if ((args is None) and (param_kinds is None)):
        return cons(True, reverse(acc))
    elif ((args is None) or (param_kinds is None)):
        return cons(None, None)
    else:
        r = xal_contract_term(head(args), vt, tsigs, tenv, head(param_kinds))
        if ((r is None) or (not al_truthy(xal_kind_boundary_ok_p(head(r), head(param_kinds), True)))):
            return cons(None, None)
        else:
            return xal_contract_call_args(tail(args), tail(param_kinds), vt, tsigs, tenv, cons(tail(r), acc))

# Translates `let`/`let*` bindings inside contracts, handling shadowing of the special `result` postcondition symbol.
def xal_contract_let_binds_in(binds, vt, tsigs, tenv, seq_p, bound_set, pnames, vstrs, vt_cur):
    if (binds is None):
        return cons(True, [reverse(pnames), reverse(vstrs), vt_cur])
    else:
        b = head(binds)
        lp = (xal_let_lhs_parts(head(b)) if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)) else None)
        if (not (lp is None)):
            vsym = head(lp)
            vty = tail(lp)
            ek = (None if (vty is None) else xal_type_kind(vty, xal_tenv_smap(tenv), xal_tenv_dmap(tenv)))
            if ((not (vty is None)) and (ek is None)):
                return cons(None, None)
            else:
                ev_vt = (vt_cur if al_truthy(seq_p) else vt)
                r = xal_contract_term(head(tail(b)), ev_vt, tsigs, tenv, ek)
                if ((r is None) or ((not (ek is None)) and (not al_equal(head(r), ek)))):
                    return cons(None, None)
                else:
                    vt1 = xal_vt_put_var(vt_cur, vsym, head(r))
                    vt1f = (
                        xal_vt_mark_fix(vt1, vsym)
                        if (al_truthy(xaln_tag_p(r, sym("int"))) and al_truthy(xal_fix61_expr_p(head(tail(b)), ev_vt)))
                        else vt1
                    )
                    vt1v = xal_vt_bind_i64vec_info_in(vt1f, vsym, head(tail(b)), ev_vt, bound_set)
                    vt2 = (map_put(vt1v, 8, xal_lean_var(vsym)) if al_eq(vsym, sym("result")) else vt1v)
                    return xal_contract_let_binds_in(tail(binds), vt, tsigs, tenv, seq_p, bound_set, cons(xal_lean_var(vsym), pnames), cons(tail(r), vstrs), vt2)
        else:
            return cons(None, None)

# Wrapper around `xal-contract-let-binds-in` collecting the bound-variable set for parallel `let` blocks.
def xal_contract_let_binds(binds, vt, tsigs, tenv, seq_p, pnames, vstrs, vt_cur):
    bound_set = (None if al_truthy(seq_p) else xal_collect_let_bound_set(binds, {}))
    return xal_contract_let_binds_in(binds, vt, tsigs, tenv, seq_p, bound_set, pnames, vstrs, vt_cur)

# Resolves a variable name in contract context, mapping `result` to the theorem's `_xa_result` binding unless shadowed.
def xal_contract_var(sym_2, vt):
    result_name = vt.get(8)
    if (al_eq(sym_2, sym("result")) and (not (result_name is None))):
        return result_name
    else:
        return xal_lean_var(sym_2)

# Translates a contract's f32 input using the same direct integer rounding as the runtime model.
def xal_contract_as_float(expr, vt, tsigs, tenv):
    r = xal_contract_term(expr, vt, tsigs, tenv, sym("float"))
    if (r is None):
        return None
    elif al_truthy(xaln_tag_p(r, sym("float"))):
        return tail(r)
    elif al_truthy(xaln_tag_p(r, sym("int"))):
        return ("(aIntToF32Float " + tail(r) + ")")
    else:
        return None

# Translates literal float-vector element terms inside contracts, rounding each with `aF32Cast`.
def xal_contract_float_list(xs, vt, tsigs, tenv, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        s = xal_contract_as_float(head(xs), vt, tsigs, tenv)
        if (s is None):
            return cons(None, None)
        else:
            return xal_contract_float_list(tail(xs), vt, tsigs, tenv, cons(("(aF32Cast " + s + ")"), acc))

# Translates literal `i32`/`u8` vector element terms inside contracts with optional width wrapping.
def xal_contract_int_list(xs, vt, tsigs, tenv, wrap_fn, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        r = xal_contract_term(head(xs), vt, tsigs, tenv, sym("int"))
        if ((r is None) or (not al_truthy(xaln_tag_p(r, sym("int"))))):
            return cons(None, None)
        else:
            return xal_contract_int_list(tail(xs), vt, tsigs, tenv, wrap_fn, cons((tail(r) if (wrap_fn is None) else ("(" + wrap_fn + " " + tail(r) + ")")), acc))

# Translates an Alien expression inside a contract (`requires`/`ensures`/`decreases`) and taints untrusted bools.
def xal_contract_term(expr, vt, tsigs, tenv, expected_k):
    return xal_taint_result(expr, tsigs, xal_contract_term_core(expr, vt, tsigs, tenv, xal_strip_utd(expected_k)))

# Core contract term translator lowering arithmetic, vectors, structs, ADTs, and typed calls into Lean terms.
def xal_contract_term_core(expr, vt, tsigs, tenv, expected_k):
    if numberp(expr):
        return cons(sym("int"), xal_lean_int(expr))
    elif al_eq(expr, True):
        return cons(sym("bool"), "true")
    elif (expr is None):
        return cons(sym("bool"), "false")
    elif stringp(expr):
        return cons(sym("str"), xal_lean_str(expr))
    elif symbolp(expr):
        k = vt.get(expr)
        if (not (k is None)):
            return cons(k, xal_contract_var(expr, vt))
        else:
            vmap = xal_tenv_vmap(tenv)
            if ((not (vmap is None)) and (expr in vmap) and (al_at(vmap.get(expr), 2) is None)):
                vi = vmap.get(expr)
                tname = al_at(vi, 0)
                vname = al_at(vi, 1)
                tps = al_at(vi, 4)
                cname = (xal_lean_type_ident(tname) + "." + xal_lean_variant_ident(vname))
                if (tps is None):
                    return cons([sym("data"), tname, None], cname)
                elif (pairp(expected_k) and
                    al_truthy(xaln_tag_p(expected_k, sym("data"))) and
                    al_eq(head(tail(expected_k)), tname)):
                    return cons(expected_k, ("(" + cname + " : " + xal_kind_lean_type(expected_k) + ")"))
                else:
                    return None
            else:
                return None
    elif (not pairp(expr)):
        return None
    elif (not symbolp(head(expr))):
        return None
    elif (not al_truthy(xal_proper_list_p(expr))):
        return None
    else:
        hd = head(expr)
        args = tail(expr)
        len_2 = xal_proper_list_len(args)
        aop = xal_contract_arith_op(hd)
        fxop = xal_fx_bin_int_fn(hd)
        cop = xal_contract_cmp_prop_op(hd)
        vmap = xal_tenv_vmap(tenv)
        sop = xal_tenv_sop(tenv)
        smap = xal_tenv_smap(tenv)
        dmap = xal_tenv_dmap(tenv)
        if (not (aop is None)):
            if (al_equal(aop, "Int.fdiv") or al_equal(aop, "Int.fmod")):
                if ((not al_num_eq(len_2, 2)) or (not al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, None)))):
                    return None
                else:
                    return xal_let_ok_nil((ir(xal_int_args_contract(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
            elif al_num_eq(len_2, 0):
                if al_equal(aop, "+"):
                    return cons(sym("int"), "0")
                elif al_equal(aop, "*"):
                    return cons(sym("int"), "1")
                else:
                    return None
            elif al_num_eq(len_2, 1):
                r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"))
                if ((r is None) or
                    (not (al_truthy(xaln_tag_p(r, sym("int"))) or al_truthy(xal_utd_int_p(head(r)))))):
                    return None
                elif al_equal(aop, "-"):
                    return cons(sym("int"), ("(0 - " + tail(r) + ")"))
                else:
                    return r
            else:
                return xal_let_ok_nil((ir(xal_int_args_contract(args, vt, tsigs, tenv, None, None)))(), cons(xal_int_arith_kind(head(ir)), xal_int_arith_term(aop, head(ir), tail(ir))))
        elif (not (fxop is None)):
            if (not al_truthy(xal_fix61_expr_list_p(args, vt))):
                return None
            elif (al_eq(hd, sym("fx-")) and al_num_eq(len_2, 1)):
                r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"))
                if ((r is None) or (not al_truthy(xaln_tag_p(r, sym("int"))))):
                    return None
                else:
                    return cons(sym("int"), ("(aFxSubInt 0 " + tail(r) + ")"))
            elif ((al_eq(hd, sym("fx+")) or al_eq(hd, sym("fx*"))) and al_num_eq(len_2, 1)):
                r = xal_contract_term(head(args), vt, tsigs, tenv, sym("int"))
                if ((r is None) or (not al_truthy(xaln_tag_p(r, sym("int"))))):
                    return None
                else:
                    return cons(sym("int"), ("(aFxWrap " + tail(r) + ")"))
            elif al_truthy(xal_fx_div_op_p(hd)):
                if ((not al_num_eq(len_2, 2)) or (not al_truthy(xal_div_divisor_safe_p(nth(1, args), vt, True)))):
                    return None
                else:
                    return xal_let_ok_nil((rs(xal_contract_term_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
            elif al_truthy((
                al_bool(al_num_eq(len_2, 2))
                if al_truthy(xal_int_bin_only_op_p(hd))
                else al_bool((len_2 >= 2))
            )):
                return xal_let_ok_nil((rs(xal_contract_term_list(args, vt, tsigs, tenv, sym("int"), None)))(), cons(sym("int"), xal_fold_left(fxop, tail(rs), head(rs))))
            else:
                return None
        elif (not (cop is None)):
            p = xal_contract_prop(expr, vt, tsigs, tenv)
            if (p is None):
                return None
            else:
                return cons(sym("bool"), ("(decide (" + p + "))"))
        elif (al_eq(hd, sym("and")) or al_eq(hd, sym("or")) or al_eq(hd, sym("not"))):
            p = xal_contract_prop(expr, vt, tsigs, tenv)
            ko = (
                cons(True, [sym("bool")])
                if al_eq(hd, sym("not"))
                else xal_contract_bool_operands(args, vt, tsigs, tenv, None)
            )
            if ((p is None) or (head(ko) is None)):
                return None
            else:
                return cons(
                    (sym("bool") if al_eq(hd, sym("not")) else xal_andor_kind(hd, tail(ko))),
                    ("(decide (" + p + "))")
                )
        elif (al_eq(hd, sym("i64-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i64vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i64vec")))):
                return cons(sym("int"), ("(aI64VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("i64-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_i64vec_safe_p(sym("i64-vec-make"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("int"))) and
                    al_truthy(xaln_tag_p(r1, sym("int")))):
                    return cons(sym("i64vec"), ("(aI64VecMakeTyped " + tail(r0) + " " + tail(r1) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_i64vec_safe_p(sym("i64-vec-ref"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i64vec"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int")))):
                    return cons(sym("int"), ("(aI64VecRefTyped " + tail(r0) + " " + tail(r1) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_i64vec_safe_p(sym("i64-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i64vec"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("i64vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("i64vec"), ("(aI64VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i64-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i64vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i64vec")))):
                return cons(sym("int"), ("(aSumInts " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("f32-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("f32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("f32vec")))):
                return cons(sym("int"), ("(aF32VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("f32-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-make"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int"))
                s1 = xal_contract_as_float(nth(1, args), vt, tsigs, tenv)
                if ((not (r0 is None)) and al_truthy(xaln_tag_p(r0, sym("int"))) and (not (s1 is None))):
                    return cons(sym("f32vec"), ("(aF32VecMakeTyped " + tail(r0) + " " + s1 + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("f32-vec-from-list")) and al_num_eq(len_2, 1)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-from-list"), args, vt))):
                return None
            else:
                return xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(fr(xal_contract_float_list(lr, vt, tsigs, tenv, None))), cons(sym("f32vec"), ("[" + xal_join(fr, ", ") + "]")))
        elif (al_eq(hd, sym("f32-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-ref"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("f32vec"), sym("int"), sym("float"), "(aF32VecRefTyped ")
        elif (al_eq(hd, sym("f32-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                s2 = xal_contract_as_float(nth(2, args), vt, tsigs, tenv)
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (s2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("f32vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int")))):
                    return cons(sym("f32vec"), ("(aF32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + s2 + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("f32-vec-add")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-add"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("f32vec"), "(aF32VecAddTyped ")
        elif (al_eq(hd, sym("f32-vec-scale")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-scale"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec"))
                s1 = xal_contract_as_float(nth(1, args), vt, tsigs, tenv)
                if ((not (r0 is None)) and al_truthy(xaln_tag_p(r0, sym("f32vec"))) and (not (s1 is None))):
                    return cons(sym("f32vec"), ("(aF32VecScaleTyped " + tail(r0) + " " + s1 + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("f32-vec-dot")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("f32-vec-dot"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("f32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("float"), "(aF32VecDotTyped ")
        elif (al_eq(hd, sym("f32-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("f32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("f32vec")))):
                return cons(sym("float"), ("(aF32VecSumTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("i32-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i32vec")))):
                return cons(sym("int"), ("(aI32VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("i32-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-make"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("int"), sym("int"), sym("i32vec"), "(aI32VecMakeTyped ")
        elif (al_eq(hd, sym("i32-vec-from-list")) and al_num_eq(len_2, 1)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-from-list"), args, vt))):
                return None
            else:
                return xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_contract_int_list(lr, vt, tsigs, tenv, "aI32Wrap", None))), cons(sym("i32vec"), ("[" + xal_join(ir, ", ") + "]")))
        elif (al_eq(hd, sym("i32-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-ref"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("i32vec"), sym("int"), sym("int"), "(aI32VecRefTyped ")
        elif (al_eq(hd, sym("i32-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("i32vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("i32vec"), ("(aI32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("i32-vec-add")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-add"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("i32vec"), "(aI32VecAddTyped ")
        elif (al_eq(hd, sym("i32-vec-dot")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("i32-vec-dot"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("i32vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("int"), "(aI32VecDotTyped ")
        elif (al_eq(hd, sym("i32-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("i32vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("i32vec")))):
                return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aI32Wrap))"))
            else:
                return None
        elif (al_eq(hd, sym("u8-vec-len")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("u8vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("u8vec")))):
                return cons(sym("int"), ("(aU8VecLenTyped " + tail(r) + ")"))
            else:
                return None
        elif (al_eq(hd, sym("u8-vec-make")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-make"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("int")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("int"), sym("int"), sym("u8vec"), "(aU8VecMakeTyped ")
        elif (al_eq(hd, sym("u8-vec-from-list")) and al_num_eq(len_2, 1)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-from-list"), args, vt))):
                return None
            else:
                return xal_let_ok_nil(lr(xal_literal_list_elems(head(args)))(ir(xal_contract_int_list(lr, vt, tsigs, tenv, "aU8Wrap", None))), cons(sym("u8vec"), ("[" + xal_join(ir, ", ") + "]")))
        elif (al_eq(hd, sym("u8-vec-ref")) and al_num_eq(len_2, 2)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-ref"), args, vt))):
                return None
            else:
                return xaln_emit_binop(xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("u8vec")), xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int")), sym("u8vec"), sym("int"), sym("int"), "(aU8VecRefTyped ")
        elif (al_eq(hd, sym("u8-vec-set")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-set"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("u8vec"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("u8vec"), ("(aU8VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("u8-vec-find")) and al_num_eq(len_2, 3)):
            if (not al_truthy(xal_vec_safe_p(sym("u8-vec-find"), args, vt))):
                return None
            else:
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, sym("u8vec"))
                r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, sym("int"))
                r2 = xal_contract_term(nth(2, args), vt, tsigs, tenv, sym("int"))
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    (not (r2 is None)) and
                    al_truthy(xaln_tag_p(r0, sym("u8vec"))) and
                    al_truthy(xaln_tag_p(r1, sym("int"))) and
                    al_truthy(xaln_tag_p(r2, sym("int")))):
                    return cons(sym("int"), ("(aU8VecFindTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"))
                else:
                    return None
        elif (al_eq(hd, sym("u8-vec-sum")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, sym("u8vec"))
            if ((not (r is None)) and al_truthy(xaln_tag_p(r, sym("u8vec")))):
                return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aU8Wrap))"))
            else:
                return None
        elif (al_eq(hd, sym("null")) and al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, None)
            if ((not (r is None)) and al_truthy(xal_list_kind_p(head(r)))):
                return cons(sym("bool"), ("(" + tail(r) + ").isEmpty"))
            else:
                return None
        elif ((al_eq(hd, sym("length")) or al_eq(hd, sym("len")) or al_eq(hd, sym("string-length"))) and
            al_num_eq(len_2, 1)):
            r = xal_contract_term(head(args), vt, tsigs, tenv, None)
            if (r is None):
                return None
            elif (al_truthy(xaln_tag_p(r, sym("str"))) and
                (al_eq(hd, sym("len")) or al_eq(hd, sym("string-length")))):
                return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").utf8ByteSize)"))
            elif (((al_eq(hd, sym("length")) or al_eq(hd, sym("len"))) and al_truthy(xal_list_kind_p(head(r)))) or
                (al_eq(hd, sym("len")) and al_truthy(xal_typed_vec_len_kind_p(head(r))))):
                return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").length)"))
            else:
                return None
        elif (al_eq(hd, sym("if")) and al_num_eq(len_2, 3)):
            cond_e = nth(0, args)
            pc = xal_contract_prop(cond_e, vt, tsigs, tenv)
            vt_t = xal_vt_add_nz_from_pred(cond_e, vt)
            vt_f = xal_vt_add_nz_from_pred([sym("not"), cond_e], vt)
            rt0 = xal_contract_term(nth(1, args), vt_t, tsigs, tenv, expected_k)
            exp_b = (expected_k if (not (expected_k is None)) else (None if (rt0 is None) else head(rt0)))
            rf = xal_contract_term(nth(2, args), vt_f, tsigs, tenv, exp_b)
            rt = (
                xal_contract_term(nth(1, args), vt_t, tsigs, tenv, head(rf))
                if ((rt0 is None) and (not (rf is None)) and (expected_k is None))
                else rt0
            )
            if ((not (pc is None)) and
                (not (rt is None)) and
                (not (rf is None)) and
                (not (xal_kind_join(head(rt), head(rf)) is None))):
                return cons(
                    xal_kind_join(head(rt), head(rf)),
                    ("(if _h : " + pc + " then " + tail(rt) + " else " + tail(rf) + ")")
                )
            else:
                return None
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
            al_num_eq(len_2, 2) and
            al_truthy(xal_proper_list_p(head(args)))):
            seq_p = al_eq(hd, sym("let*"))
            return xal_let_ok_nil((info(xal_contract_let_binds(head(args), vt, tsigs, tenv, seq_p, None, None, vt)))(), (
                lambda pnames:
                    (
                        lambda vstrs:
                            (
                                lambda vt2:
                                    (
                                        lambda rbody:
                                            (None if (rbody is None) else (cons(head(rbody), xal_typed_let_star_emit(pnames, vstrs, tail(rbody))) if (al_truthy(seq_p) or (pnames is None) or (tail(pnames) is None)) else cons(head(rbody), xal_emit_par_let_temps(pnames, vstrs, tail(rbody), 0, None))))
                                    )(xal_contract_term(head(tail(args)), vt2, tsigs, tenv, expected_k))
                            )(al_at(info, 2))
                    )(al_at(info, 1))
            )(al_at(info, 0)))
        elif ((not (vmap is None)) and (hd in vmap)):
            vi = vmap.get(hd)
            tname = al_at(vi, 0)
            vname = al_at(vi, 1)
            ftypes = al_at(vi, 3)
            tps = al_at(vi, 4)
            cname = (xal_lean_type_ident(tname) + "." + xal_lean_variant_ident(vname))
            if (not al_num_eq(len_2, xal_proper_list_len(ftypes))):
                return None
            elif (tps is None):
                fkinds = xal_field_kinds_list(ftypes, smap, dmap, None)
                return xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                    [sym("data"), tname, None],
                    (cname if (astrs is None) else ("(" + cname + " " + xal_join(astrs, " ") + ")"))
                ))
            else:
                exp_targs = (
                    xal_kind_targs(expected_k)
                    if (pairp(expected_k) and
                        al_truthy(xaln_tag_p(expected_k, sym("data"))) and
                        al_eq(head(tail(expected_k)), tname))
                    else None
                )
                if (not (exp_targs is None)):
                    tp_env = xal_make_tp_env(tps, exp_targs, {})
                    fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None)
                    return xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), (
                        lambda app:
                            cons(expected_k, ("(" + app + " : " + xal_kind_lean_type(expected_k) + ")"))
                    )((cname if (astrs is None) else (cname + " " + xal_join(astrs, " ")))))
                else:
                    ir = xal_contract_infer_ctor_args(args, ftypes, tps, {}, vt, tsigs, tenv, None)
                    if (head(ir) is None):
                        return None
                    else:
                        tp_env = head(tail(ir))
                        astrs = tail(tail(ir))
                        return xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), (
                            lambda rk:
                                (
                                    lambda app:
                                        cons(rk, ("(" + app + " : " + xal_kind_lean_type(rk) + ")"))
                                )((cname if (astrs is None) else (cname + " " + xal_join(astrs, " "))))
                        )([sym("data"), tname, tr]))
        elif ((not (sop is None)) and (hd in sop)):
            opinfo = sop.get(hd)
            okind = al_at(opinfo, 0)
            sn = al_at(opinfo, 1)
            tps = al_at(opinfo, 4)
            if al_eq(okind, sym("make")):
                ftypes = al_at(opinfo, 3)
                mkname = (xal_lean_type_ident(sn) + ".mk")
                if (not al_num_eq(len_2, xal_proper_list_len(ftypes))):
                    return None
                elif (tps is None):
                    fkinds = xal_field_kinds_list(ftypes, smap, dmap, None)
                    return xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), cons(
                        [sym("struct"), sn, None],
                        (mkname if (astrs is None) else ("(" + mkname + " " + xal_join(astrs, " ") + ")"))
                    ))
                else:
                    exp_targs = (
                        xal_kind_targs(expected_k)
                        if (pairp(expected_k) and
                            al_truthy(xaln_tag_p(expected_k, sym("struct"))) and
                            al_eq(head(tail(expected_k)), sn))
                        else None
                    )
                    if (not (exp_targs is None)):
                        tp_env = xal_make_tp_env(tps, exp_targs, {})
                        fkinds = xal_field_kinds_list_in(ftypes, tp_env, smap, dmap, None)
                        return xal_let_ok_nil((astrs(xal_contract_call_args(args, fkinds, vt, tsigs, tenv, None)))(), (
                            lambda app:
                                cons(expected_k, ("(" + app + " : " + xal_kind_lean_type(expected_k) + ")"))
                        )((mkname if (astrs is None) else (mkname + " " + xal_join(astrs, " ")))))
                    else:
                        ir = xal_contract_infer_ctor_args(args, ftypes, tps, {}, vt, tsigs, tenv, None)
                        if (head(ir) is None):
                            return None
                        else:
                            tp_env = head(tail(ir))
                            astrs = tail(tail(ir))
                            return xal_let_ok_nil((tr(xal_resolve_targs_from_map(tps, tp_env, None)))(), (
                                lambda rk:
                                    (
                                        lambda app:
                                            cons(rk, ("(" + app + " : " + xal_kind_lean_type(rk) + ")"))
                                    )((mkname if (astrs is None) else (mkname + " " + xal_join(astrs, " "))))
                            )([sym("struct"), sn, tr]))
            elif (al_eq(okind, sym("get")) and al_num_eq(len_2, 1)):
                r0 = xal_contract_term(head(args), vt, tsigs, tenv, None)
                if ((r0 is None) or
                    (not pairp(xal_strip_utd(head(r0)))) or
                    (not al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct")))) or
                    (not al_eq(head(tail(xal_strip_utd(head(r0)))), sn))):
                    return None
                else:
                    tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), {})
                    fk0 = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap)
                    fk = (fk0 if (tps is None) else xal_utd_kind(fk0))
                    return cons(fk, (tail(r0) + "." + xal_lean_ident(al_at(opinfo, 2))))
            elif (al_eq(okind, sym("set")) and al_num_eq(len_2, 2)):
                r0 = xal_contract_term(nth(0, args), vt, tsigs, tenv, None)
                if ((r0 is None) or
                    (not pairp(xal_strip_utd(head(r0)))) or
                    (not al_truthy(xaln_tag_p(xal_strip_utd(head(r0)), sym("struct")))) or
                    (not al_eq(head(tail(xal_strip_utd(head(r0)))), sn))):
                    return None
                else:
                    tp_env = xal_make_tp_env(tps, xal_kind_targs(xal_strip_utd(head(r0))), {})
                    fk = xal_field_type_kind_in(al_at(opinfo, 3), tp_env, smap, dmap)
                    r1 = xal_contract_term(nth(1, args), vt, tsigs, tenv, fk)
                    if ((not (r1 is None)) and al_truthy(xal_kind_boundary_ok_p(head(r1), fk, True))):
                        return cons(
                            xal_strip_utd(head(r0)),
                            ("{ " + tail(r0) + " with " + xal_lean_ident(al_at(opinfo, 2)) + " := " + tail(r1) + " }")
                        )
                    else:
                        return None
            else:
                return None
        elif (hd in tsigs):
            sig = tsigs.get(hd)
            rk = head(sig)
            pks = tail(sig)
            return xal_let_ok_nil((ra(xal_contract_call_args(args, pks, vt, tsigs, tenv, None)))(), (
                lambda cname, astrs:
                    cons(rk, (cname if (astrs is None) else ("(" + cname + " " + xal_join(astrs, " ") + ")")))
            )((xal_lean_ident(hd) + "_typed"), ra))
        else:
            return None

# Translates a list of contract predicates into Lean `Prop` strings without threading refinements between siblings.
def xal_contract_prop_list(args, vt, tsigs, tenv, acc):
    if (args is None):
        return cons(True, reverse(acc))
    else:
        p = xal_contract_prop(head(args), vt, tsigs, tenv)
        if (p is None):
            return cons(None, None)
        else:
            return xal_contract_prop_list(tail(args), vt, tsigs, tenv, cons(p, acc))

# Translates a conjunction of contract predicates left-to-right, threading earlier facts into `vt` for later conjuncts.
def xal_contract_prop_and_list(args, vt, tsigs, tenv, acc):
    if (args is None):
        return cons(True, reverse(acc))
    else:
        p = xal_contract_prop(head(args), vt, tsigs, tenv)
        if (p is None):
            return cons(None, None)
        else:
            return xal_contract_prop_and_list(tail(args), xal_vt_add_nz_from_pred(head(args), vt), tsigs, tenv, cons(p, acc))

# Emits contract `and` via nested dependent `if _h : ... then ... else False` when later clauses call typed functions.
def xal_contract_prop_and_dep(args, vt, tsigs, tenv):
    if (args is None):
        return "True"
    elif (tail(args) is None):
        return xal_contract_prop(head(args), vt, tsigs, tenv)
    else:
        p1 = xal_contract_prop(head(args), vt, tsigs, tenv)
        if (p1 is None):
            return None
        else:
            vt1 = xal_vt_add_nz_from_pred(head(args), vt)
            p2 = xal_contract_prop_and_dep(tail(args), vt1, tsigs, tenv)
            if (p2 is None):
                return None
            else:
                return ("(if _h : " + p1 + " then " + p2 + " else False)")

# Emits contract `or` via nested dependent `if _h : ... then True else ...` so negated earlier clauses refine later calls.
def xal_contract_prop_or_dep(args, vt, tsigs, tenv):
    if (args is None):
        return "False"
    elif (tail(args) is None):
        return xal_contract_prop(head(args), vt, tsigs, tenv)
    else:
        p1 = xal_contract_prop(head(args), vt, tsigs, tenv)
        if (p1 is None):
            return None
        else:
            vt1 = xal_vt_add_nz_from_pred([sym("not"), head(args)], vt)
            p2 = xal_contract_prop_or_dep(tail(args), vt1, tsigs, tenv)
            if (p2 is None):
                return None
            else:
                return ("(if _h : " + p1 + " then True else " + p2 + ")")

# Translates a boolean contract formula (`requires`/`ensures`) into a Lean 4 `Prop` expression.
def xal_contract_prop(expr, vt, tsigs, tenv):
    if al_eq(expr, True):
        return "True"
    elif (expr is None):
        return "False"
    elif symbolp(expr):
        k = vt.get(expr)
        if (al_eq(k, sym("bool")) or al_eq(k, sym("tbool"))):
            return (xal_contract_var(expr, vt) + " = true")
        else:
            return None
    elif (not pairp(expr)):
        return None
    elif (not symbolp(head(expr))):
        return None
    elif (not al_truthy(xal_proper_list_p(expr))):
        return None
    else:
        hd = head(expr)
        args = tail(expr)
        len_2 = xal_proper_list_len(args)
        cop = xal_contract_cmp_prop_op(hd)
        if (not (cop is None)):
            if ((not al_num_eq(len_2, 2)) or
                (al_truthy(xal_fx_cmp_op_p(hd)) and (not al_truthy(xal_fix61_expr_list_p(args, vt))))):
                return None
            else:
                r0a = xal_contract_term(nth(0, args), vt, tsigs, tenv, None)
                r1 = (
                    xal_contract_term(nth(1, args), vt, tsigs, tenv, head(r0a))
                    if (not (r0a is None))
                    else xal_contract_term(nth(1, args), vt, tsigs, tenv, None)
                )
                r0 = (
                    xal_contract_term(nth(0, args), vt, tsigs, tenv, head(r1))
                    if ((r0a is None) and (not (r1 is None)))
                    else r0a
                )
                if ((not (r0 is None)) and
                    (not (r1 is None)) and
                    al_truthy((
                        (xal_comparison_kind_p(hd, head(r0), tenv) if al_equal(head(r0), head(r1)) else None)
                        if (al_eq(hd, sym("eq")) or al_eq(hd, sym("equal")))
                        else xal_int_operand_pair_ok_p(head(r0), head(r1), xal_fx_cmp_op_p(hd))
                    ))):
                    is_fx = xal_fx_cmp_op_p(hd)
                    s0 = (("(aFxWrap " + tail(r0) + ")") if al_truthy(is_fx) else tail(r0))
                    s1 = (("(aFxWrap " + tail(r1) + ")") if al_truthy(is_fx) else tail(r1))
                    return (s0 + " " + cop + " " + s1)
                else:
                    return None
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
            al_num_eq(len_2, 2) and
            al_truthy(xal_proper_list_p(head(args)))):
            seq_p = al_eq(hd, sym("let*"))
            return xal_let_ok_nil((info(xal_contract_let_binds(head(args), vt, tsigs, tenv, seq_p, None, None, vt)))(), (
                lambda pnames:
                    (
                        lambda vstrs:
                            (
                                lambda vt2:
                                    (
                                        lambda pbody:
                                            (None if (pbody is None) else (xal_typed_let_star_emit(pnames, vstrs, pbody) if (al_truthy(seq_p) or (pnames is None) or (tail(pnames) is None)) else xal_emit_par_let_temps(pnames, vstrs, pbody, 0, None)))
                                    )(xal_contract_prop(head(tail(args)), vt2, tsigs, tenv))
                            )(al_at(info, 2))
                    )(al_at(info, 1))
            )(al_at(info, 0)))
        elif al_eq(hd, sym("and")):
            if al_num_eq(len_2, 0):
                return "True"
            elif al_num_eq(len_2, 1):
                return xal_contract_prop(head(args), vt, tsigs, tenv)
            elif al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)):
                return xal_contract_prop_and_dep(args, vt, tsigs, tenv)
            else:
                return xal_let_ok_nil((ps(xal_contract_prop_and_list(args, vt, tsigs, tenv, None)))(), xal_fold_infix("∧", tail(ps), head(ps)))
        elif al_eq(hd, sym("or")):
            if al_num_eq(len_2, 0):
                return "False"
            elif al_num_eq(len_2, 1):
                return xal_contract_prop(head(args), vt, tsigs, tenv)
            elif al_truthy(xal_expr_has_tsigs_call_p(tail(args), tsigs)):
                return xal_contract_prop_or_dep(args, vt, tsigs, tenv)
            else:
                return xal_let_ok_nil((ps(xal_contract_prop_list(args, vt, tsigs, tenv, None)))(), xal_fold_infix("∨", tail(ps), head(ps)))
        elif al_eq(hd, sym("not")):
            if (not al_num_eq(len_2, 1)):
                return None
            else:
                p = xal_contract_prop(head(args), vt, tsigs, tenv)
                if (p is None):
                    return None
                else:
                    return ("(¬ (" + p + "))")
        elif (al_eq(hd, sym("if")) and al_num_eq(len_2, 3)):
            cond_e = nth(0, args)
            pc = xal_contract_prop(cond_e, vt, tsigs, tenv)
            vt_t = xal_vt_add_nz_from_pred(cond_e, vt)
            vt_f = xal_vt_add_nz_from_pred([sym("not"), cond_e], vt)
            pt = xal_contract_prop(nth(1, args), vt_t, tsigs, tenv)
            pf = xal_contract_prop(nth(2, args), vt_f, tsigs, tenv)
            if ((not (pc is None)) and (not (pt is None)) and (not (pf is None))):
                return ("(if _h : " + pc + " then " + pt + " else " + pf + ")")
            else:
                return None
        else:
            rt = xal_contract_term(expr, vt, tsigs, tenv, sym("bool"))
            if al_truthy(xal_boolish_p(rt)):
                return (tail(rt) + " = true")
            else:
                return None

# Emits `(_h_reqN : Prop)` hypothesis binders for a `<name>_spec` theorem while threading preconditions into `vt`.
def xal_contract_req_params(reqs, idx, vt, tsigs, tenv, acc):
    if (reqs is None):
        return cons(True, reverse(acc))
    else:
        p = xal_contract_prop(head(reqs), vt, tsigs, tenv)
        if (p is None):
            return cons(None, None)
        else:
            return xal_contract_req_params(tail(reqs), al_wrap((idx + 1)), xal_vt_add_nz_from_pred(head(reqs), vt), tsigs, tenv, cons(("(_h_req" + str(idx) + " : " + p + ")"), acc))

# Emits auto-discharged `(_h_reqN : Prop := by ...)` precondition binders on recursive/contracted `_typed` functions.
def xal_rec_req_binders(reqs, idx, vt, tsigs, tenv, acc):
    if (reqs is None):
        return cons(True, reverse(acc))
    else:
        p = xal_contract_prop(head(reqs), vt, tsigs, tenv)
        if (p is None):
            return cons(None, None)
        else:
            return xal_rec_req_binders(tail(reqs), al_wrap((idx + 1)), xal_vt_add_nz_from_pred(head(reqs), vt), tsigs, tenv, cons(
                ("(_h_req" + str(idx) + " : " + p + " := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega))"),
                acc
            ))

# Generates the ordered list of `_h_req0`, `_h_req1`, ... hypothesis names passed to a `_typed` call in its spec theorem.
def xal_rec_req_names(reqs, idx, acc):
    if (reqs is None):
        return reverse(acc)
    else:
        return xal_rec_req_names(tail(reqs), al_wrap((idx + 1)), cons(("_h_req" + str(idx)), acc))

# Formats encoded Lean parameter variable names separated by spaces for function application.
def xal_fmt_param_names(params, acc):
    if (params is None):
        return xal_join(reverse(acc), " ")
    else:
        return xal_fmt_param_names(tail(params), cons(xal_lean_var(head(params)), acc))

# Iteratively checks whether any expression in a worklist mentions a target symbol (e.g. `result` in `ensures`).
def xal_expr_mentions_sym_work(work, target):
    if (work is None):
        return None
    else:
        cur = head(work)
        rem = tail(work)
        if symbolp(cur):
            if al_eq(cur, target):
                return True
            else:
                return xal_expr_mentions_sym_work(rem, target)
        elif pairp(cur):
            return xal_expr_mentions_sym_work(cons(head(cur), cons(tail(cur), rem)), target)
        else:
            return xal_expr_mentions_sym_work(rem, target)

# Collects transitive non-recursive `_typed` callees so non-recursive spec theorems can unfold them via `dsimp only`.
def xal_collect_typed_callees_loop(work, cg, nf, tsigs, visited, acc):
    if (work is None):
        return reverse(acc)
    else:
        cur = head(work)
        rem = tail(work)
        if (cur in visited):
            return xal_collect_typed_callees_loop(rem, cg, nf, tsigs, visited, acc)
        else:
            visited1 = map_put(visited, cur, True)
            callees = cg.get(cur)
            work1 = xal_append_fast(callees, rem)
            acc1 = (cons((xal_lean_ident(cur) + "_typed"), acc) if ((cur in tsigs) and (not (cur in nf))) else acc)
            return xal_collect_typed_callees_loop(work1, cg, nf, tsigs, visited1, acc1)

# Emits a Lean `<name>_spec` theorem (plus `#print axioms`) proving a function's `ensures` contract under its `requires`.
def xal_try_emit_spec_theorem(lname, nm, params, pkinds, reqs, ens, ret_k, vt0, tsigs, tenv, cg, nf, is_rec, has_reqs):
    if (ens is None):
        return ""
    else:
        rparams = xal_contract_req_params(reqs, 0, vt0, tsigs, tenv, None)
        if (head(rparams) is None):
            return ""
        else:
            res_binder = "__xal_result"
            let_binder = (res_binder if al_truthy(xal_expr_mentions_sym_work(ens, sym("result"))) else "_")
            vt_req = xal_vt_add_nz_from_preds(reqs, vt0)
            vt_ens = map_put(xal_vt_put_var(vt_req, sym("result"), ret_k), 8, res_binder)
            ep_res = xal_contract_prop_list(ens, vt_ens, tsigs, tenv, None)
            if (head(ep_res) is None):
                return ""
            else:
                eprops = tail(ep_res)
                ens_prop = (head(eprops) if (tail(eprops) is None) else xal_fold_infix("∧", tail(eprops), head(eprops)))
                tpstr = xal_fmt_typed_params_loop(params, pkinds, None)
                rstrs = tail(rparams)
                all_binders = (tpstr if (rstrs is None) else (xal_join(rstrs, " ") if al_num_eq(al_len(tpstr), 0) else (tpstr + " " + xal_join(rstrs, " "))))
                pnames = xal_fmt_param_names(params, None)
                rnames = (xal_join(xal_rec_req_names(reqs, 0, None), " ") if al_truthy(has_reqs) else "")
                call_args = ("" if (al_num_eq(al_len(pnames), 0) and al_num_eq(al_len(rnames), 0)) else (rnames if al_num_eq(al_len(pnames), 0) else (pnames if al_num_eq(al_len(rnames), 0) else (pnames + " " + rnames))))
                call_rhs = ((lname + "_typed") if al_num_eq(al_len(call_args), 0) else (lname + "_typed " + call_args))
                sig_binders = ("" if al_num_eq(al_len(all_binders), 0) else (" " + all_binders))
                unfold_callees = (
                    [(lname + "_typed")]
                    if (al_truthy(is_rec) or (cg is None))
                    else (
                        lambda c_extra:
                            xal_collect_typed_callees_loop(xal_append_fast(cg.get(nm), c_extra), cg, nf, tsigs, map_put({}, nm, True), [(lname + "_typed")])
                    )(xal_collect_calls_loop(xal_append_fast(reqs, ens), tsigs, None))
                )
                proof_tac = (
                    ("  fun_induction " + call_rhs + " <;> (try simp_all) <;>\n" + "    repeat (first | rfl | split | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n")
                    if al_truthy(is_rec)
                    else ("  dsimp only [" + xal_join(unfold_callees, ", ") + "]; repeat (first | rfl | split | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n")
                )
                return ("set_option linter.unusedSimpArgs false in\n" + "theorem " + lname + "_spec" + sig_binders + " :\n" + "    let " + let_binder + " := " + call_rhs + "\n" + "    " + ens_prop + " := by\n" + proof_tac + "#print axioms " + lname + "_spec\n\n")

# Translates a single `decreases` expression into a Lean well-founded termination measure (`.toNat` or `sizeOf`).
def xal_dec_atom(expr, vt, tsigs, tenv):
    r = xal_typed_expr(expr, vt, tsigs, tenv, None, None)
    if (r is None):
        return None
    else:
        k = head(r)
        s = tail(r)
        if al_eq(k, sym("int")):
            if numberp(expr):
                return ("Int.toNat " + s)
            else:
                return (s + ".toNat")
        elif (al_eq(k, sym("i64vec")) or
            al_eq(k, sym("i32vec")) or
            al_eq(k, sym("u8vec")) or
            al_eq(k, sym("f32vec")) or
            al_eq(k, sym("f64vec")) or
            al_truthy(xal_list_kind_p(k)) or
            (pairp(k) and al_truthy(xaln_tag_p(k, sym("data"))))):
            return ("sizeOf " + s)
        else:
            return None

# `(>= m 0)` obligations for every int-kinded `decreases` measure (list/vector/ADT sizes are never negative).
def xal_dec_nonneg_obligations(decs, vt, tsigs, tenv, acc):
    if (decs is None):
        return reverse(acc)
    else:
        r = xal_typed_expr(head(decs), vt, tsigs, tenv, None, None)
        return xal_dec_nonneg_obligations(tail(decs), vt, tsigs, tenv, (
            cons([sym(">="), head(decs), 0], acc)
            if ((not (r is None)) and al_eq(head(r), sym("int")))
            else acc
        ))

# Translates all expressions in a `(decreases ...)` clause into Lean termination measure components.
def xal_dec_list(decs, vt, tsigs, tenv, acc):
    if (decs is None):
        return cons(True, reverse(acc))
    else:
        a = xal_dec_atom(head(decs), vt, tsigs, tenv)
        if (a is None):
            return cons(None, None)
        else:
            return xal_dec_list(tail(decs), vt, tsigs, tenv, cons(a, acc))

# Emits Lean `termination_by` and `decreasing_by` clauses from a function's `decreases` measure expressions.
def xal_emit_termination_by(decs, vt, tsigs, tenv):
    return xal_let_ok_nil((ms(xal_dec_list(decs, vt, tsigs, tenv, None)))(), (
        None
        if (ms is None)
        else (
            lambda meas:
                ("\ntermination_by " + meas + "\ndecreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)")
        )((head(ms) if (tail(ms) is None) else ("(" + xal_join(ms, ", ") + ")")))
    ))

# Checks whether any parameter has an inductive `data` type, enabling structural recursion without `decreases`.
def xal_has_data_param_p(pkinds):
    if (pkinds is None):
        return None
    else:
        k = head(pkinds)
        if (pairp(k) and al_truthy(xaln_tag_p(k, sym("data")))):
            return True
        else:
            return xal_has_data_param_p(tail(pkinds))

# Removes a list of shadowed type-parameter symbols from a struct/data declaration map.
def xal_map_del_syms(m, syms):
    if ((syms is None) or (m is None)):
        return m
    else:
        return xal_map_del_syms((map_del(m, head(syms)) if (head(syms) in m) else m), tail(syms))

# Emits a native `<name>_typed` companion (and optional `<name>_spec` theorem); fails closed if a contracted fn cannot lower.
def xal_try_emit_typed_defun(d, tsigs, tenv, cg, nf, is_rec, in_mutual):
    nm = al_at(d, 0)
    lname = xal_lean_ident(nm)
    params = al_at(d, 1)
    body = al_at(d, 2)
    ptypes = al_at(d, 3)
    ret_ty = al_at(d, 4)
    reqs = al_at(d, 6)
    ens = al_at(d, 7)
    decs = al_at(d, 8)
    fn_tparams = al_at(d, 12)
    has_ens = al_bool((not (ens is None)))
    has_contract = (
        True
        if (not (reqs is None))
        else (has_ens if al_truthy(has_ens) else al_bool((not (decs is None))))
    )
    fail_msg = ("Lean verify error: cannot extract contract for " + str(nm))
    smap = xal_map_del_syms(xal_tenv_smap(tenv), fn_tparams)
    dmap = xal_map_del_syms(xal_tenv_dmap(tenv), fn_tparams)
    tenv1 = (tenv if (fn_tparams is None) else [smap, dmap, xal_tenv_vmap(tenv), xal_tenv_sop(tenv)])
    ret_k = (
        None
        if ((not (fn_tparams is None)) and (not al_truthy(has_contract)))
        else xal_type_kind(ret_ty, smap, dmap)
    )
    if ((ret_k is None) or (body is None) or (al_truthy(is_rec) and al_truthy(in_mutual))):
        if al_truthy(has_contract):
            return [None, fail_msg, tsigs]
        else:
            return [True, "", tsigs]
    else:
        pks_res = xal_typed_param_kinds(ptypes, smap, dmap, None)
        if (head(pks_res) is None):
            if al_truthy(has_contract):
                return [None, fail_msg, tsigs]
            else:
                return [True, "", tsigs]
        else:
            pkinds = tail(pks_res)
            rec_ok = (
                True
                if (not al_truthy(is_rec))
                else (True if (not (decs is None)) else xal_has_data_param_p(pkinds))
            )
            if (not al_truthy(rec_ok)):
                if al_truthy(has_contract):
                    return [None, fail_msg, tsigs]
                else:
                    return [True, "", tsigs]
            else:
                allow_big = (xaln_tag_p(ret_k, sym("struct")) if pairp(ret_k) else None)
                vt0 = xal_typed_bind_vars(params, pkinds, {}, allow_big)
                has_reqs = al_bool((not (reqs is None)))
                rr_res = (
                    xal_rec_req_binders(reqs, 0, vt0, tsigs, tenv1, None)
                    if al_truthy(has_reqs)
                    else cons(True, None)
                )
                if (head(rr_res) is None):
                    if al_truthy(has_contract):
                        return [None, fail_msg, tsigs]
                    else:
                        return [True, "", tsigs]
                else:
                    vt = xal_vt_add_nz_from_preds(reqs, vt0)
                    tsigs_body = map_put(tsigs, nm, cons(ret_k, pkinds))
                    bres = xal_typed_progn(body, vt, tsigs_body, tenv1, ret_k)
                    if ((bres is None) or (not al_truthy(xal_kind_boundary_ok_p(head(bres), ret_k, None)))):
                        if al_truthy(has_contract):
                            return [None, fail_msg, tsigs]
                        else:
                            return [True, "", tsigs]
                    else:
                        measure = ("" if (decs is None) else xal_emit_termination_by(decs, vt, tsigs_body, tenv1))
                        term_str = (measure if al_truthy(is_rec) else "")
                        if (measure is None):
                            if al_truthy(has_contract):
                                return [None, fail_msg, tsigs]
                            else:
                                return [True, "", tsigs]
                        else:
                            tpstr = xal_fmt_typed_params_loop(params, pkinds, None)
                            rrstrs = tail(rr_res)
                            all_pstr = (tpstr if (rrstrs is None) else (xal_join(rrstrs, " ") if al_num_eq(al_len(tpstr), 0) else (tpstr + " " + xal_join(rrstrs, " "))))
                            rstr = xal_kind_lean_type(ret_k)
                            emit_body = tail(bres)
                            tdef = (
                                ("def " + lname + "_typed : " + rstr + " :=\n  " + emit_body + term_str + "\n\n")
                                if al_num_eq(al_len(all_pstr), 0)
                                else ("def " + lname + "_typed " + all_pstr + " : " + rstr + " :=\n  " + emit_body + term_str + "\n\n")
                            )
                            mens = xal_dec_nonneg_obligations(decs, vt0, tsigs_body, tenv1, None)
                            spec_ens = xal_append_fast(ens, mens)
                            spec_thm = xal_try_emit_spec_theorem(lname, nm, params, pkinds, reqs, spec_ens, ret_k, vt0, tsigs_body, tenv1, cg, nf, is_rec, has_reqs)
                            if ((not (spec_ens is None)) and al_num_eq(al_len(spec_thm), 0)):
                                return [None, fail_msg, tsigs]
                            else:
                                return [True, (tdef + spec_thm), tsigs_body]

# Emits a non-recursive `AVal` function (with i64 guards) plus optional `_int`, `_typed`, and `_spec` companions.
def xal_emit_nonfuel_defun(d, nf, tsigs, tenv, cg):
    tres = xal_try_emit_typed_defun(d, tsigs, tenv, cg, nf, None, None)
    if (al_at(tres, 0) is None):
        return tres
    else:
        nm = al_at(d, 0)
        lname = xal_lean_ident(nm)
        params = al_at(d, 1)
        body = al_at(d, 2)
        smap = xal_tenv_smap(tenv)
        dmap = xal_tenv_dmap(tenv)
        doc = xal_emit_defun_doc(d, smap, dmap)
        pstr = xal_fmt_params_loop(params, "AVal", None)
        bstr = xal_fn_i64_guard(d, xal_emit_progn(body, nf, None, tenv, params))
        head_2 = (doc + (
            ("def " + lname + " : AVal :=\n  " + bstr + "\n\n")
            if al_num_eq(al_len(pstr), 0)
            else ("def " + lname + " " + pstr + " : AVal :=\n  " + bstr + "\n\n")
        ))
        ihead = (
            (
                lambda ipstr:
                    (
                        lambda ibstr:
                            (
                                ("def " + lname + "_int : Int :=\n  " + ibstr + "\n\n")
                                if al_num_eq(al_len(ipstr), 0)
                                else ("def " + lname + "_int " + ipstr + " : Int :=\n  " + ibstr + "\n\n")
                            )
                    )(xal_emit_int_expr(head(body)))
            )(xal_fmt_params_loop(params, "Int", None))
            if al_truthy(xal_defun_pure_int_p(d))
            else ""
        )
        return [True, (head_2 + ihead + al_at(tres, 1)), al_at(tres, 2)]

# Emits a fuel-indexed recursive `AVal` function matching `fuel` (`0 => AVal.nil | fuel + 1 => ...`) for a `mutual` block.
def xal_emit_mutual_defun(d, nf, tenv):
    nm = al_at(d, 0)
    lname = xal_lean_ident(nm)
    params = al_at(d, 1)
    body = al_at(d, 2)
    smap = xal_tenv_smap(tenv)
    dmap = xal_tenv_dmap(tenv)
    doc = xal_emit_defun_doc(d, smap, dmap)
    pstr = xal_fmt_params_loop(params, "AVal", None)
    bstr = xal_fn_i64_guard(d, xal_emit_progn(body, nf, None, tenv, params))
    sig = ("(fuel : Nat)" if al_num_eq(al_len(pstr), 0) else ("(fuel : Nat) " + pstr))
    return (doc + "def " + lname + " " + sig + " : AVal :=\n" + "  match fuel with\n" + "  | 0 => AVal.nil\n" + "  | fuel + 1 =>\n" + "    " + bstr + "\n\n")

# Emits a non-cyclic `AVal` wrapper function that forwards `(fuel : Nat)` to recursive callees without decrementing it.
def xal_emit_wrapper_defun(d, nf, tenv):
    nm = al_at(d, 0)
    lname = xal_lean_ident(nm)
    params = al_at(d, 1)
    body = al_at(d, 2)
    smap = xal_tenv_smap(tenv)
    dmap = xal_tenv_dmap(tenv)
    doc = xal_emit_defun_doc(d, smap, dmap)
    pstr = xal_fmt_params_loop(params, "AVal", None)
    bstr = xal_fn_i64_guard(d, xal_emit_progn(body, nf, None, tenv, params))
    sig = ("(fuel : Nat)" if al_num_eq(al_len(pstr), 0) else ("(fuel : Nat) " + pstr))
    return (doc + "def " + lname + " " + sig + " : AVal :=\n  " + bstr + "\n\n")

# Emit one non-fuel Lean definition inside a scratch arena and return its Lean text plus any newly registered typed signature entry.
def xal_emit_nonfuel_defun_arena(d, nf, tsigs, tenv, cg):
    # with-arena
    res = xal_emit_nonfuel_defun(d, nf, tsigs, tenv, cg)
    if (al_at(res, 0) is None):
        return [None, al_at(res, 1), None]
    else:
        nm = al_at(d, 0)
        ts2 = al_at(res, 2)
        sig = (cons(nm, ts2.get(nm)) if ((not al_eq(ts2, tsigs)) and (nm in ts2)) else None)
        return [True, al_at(res, 1), sig]

# Emits all acyclic non-fuel definitions in topological order while accumulating typed signatures in `tsigs`.
def xal_emit_nonfuel_defuns_loop(defuns, nf, tsigs, tenv, cg, acc):
    if (defuns is None):
        return [True, bytes_concat(reverse(acc)), tsigs]
    else:
        res = xal_emit_nonfuel_defun_arena(head(defuns), nf, tsigs, tenv, cg)
        if (al_at(res, 0) is None):
            return [None, al_at(res, 1), tsigs]
        else:
            sig = al_at(res, 2)
            tsigs2 = (tsigs if (sig is None) else map_put(tsigs, head(sig), tail(sig)))
            return xal_emit_nonfuel_defuns_loop(tail(defuns), nf, tsigs2, tenv, cg, cons(al_at(res, 1), acc))

# Emits either a mutual-block (`kind=2`) or wrapper-block list of fuel-indexed `AVal` functions.
def xal_emit_defuns_loop(defuns, kind, nf, tenv, acc):
    if (defuns is None):
        return bytes_concat(reverse(acc))
    else:
        s = (lambda __xar_k: (xal_emit_mutual_defun(head(defuns), nf, tenv) if al_equal(__xar_k, 2) else xal_emit_wrapper_defun(head(defuns), nf, tenv)))(kind)
        return xal_emit_defuns_loop(tail(defuns), kind, nf, tenv, cons(s, acc))

# Attempt typed Lean emission for a recursive or mutual function inside a scratch arena, returning its Lean text and newly registered signature if accepted.
def xal_emit_rec_typed_arena(d, cyc, cg, nf, tsigs, tenv):
    # with-arena
    nm = al_at(d, 0)
    is_rec = al_bool((nm in cyc))
    in_mut = al_eq(cyc.get(nm), sym("mutual"))
    res = xal_try_emit_typed_defun(d, tsigs, tenv, cg, nf, is_rec, in_mut)
    if (al_at(res, 0) is None):
        return [None, al_at(res, 1), None]
    else:
        ts2 = al_at(res, 2)
        sig = (cons(nm, ts2.get(nm)) if ((not al_eq(ts2, tsigs)) and (nm in ts2)) else None)
        return [True, al_at(res, 1), sig]

# Attempts to emit native `_typed` companions and `_spec` theorems for fuel-indexed functions (via `decreases` or structural ADT).
def xal_emit_rec_typed_loop(defuns, cyc, cg, nf, tsigs, tenv, acc):
    if (defuns is None):
        return [True, bytes_concat(reverse(acc)), tsigs]
    else:
        res = xal_emit_rec_typed_arena(head(defuns), cyc, cg, nf, tsigs, tenv)
        if (al_at(res, 0) is None):
            return [None, al_at(res, 1), tsigs]
        else:
            sig = al_at(res, 2)
            tsigs2 = (tsigs if (sig is None) else map_put(tsigs, head(sig), tail(sig)))
            return xal_emit_rec_typed_loop(tail(defuns), cyc, cg, nf, tsigs2, tenv, cons(al_at(res, 1), acc))

# Law / verify-theorem emission
# Checks whether both sides of a `law`/`verify-theorem` stay within pure-Int arithmetic to select `Int` vs `AVal` binders.
def xal_law_is_int_p(vars, lhs, rhs):
    return (xal_pure_int_expr_p(rhs, vars) if al_truthy(xal_pure_int_expr_p(lhs, vars)) else None)

# Collects transitive non-fuel user-defined function names called by a law so Lean's `simp` can unfold them safely.
def xal_law_callees_bfs(work, cg, nf, seen, acc):
    if (work is None):
        return reverse(acc)
    else:
        fn = head(work)
        rem = tail(work)
        if ((fn in seen) or (fn in nf)):
            return xal_law_callees_bfs(rem, cg, nf, seen, acc)
        else:
            next = cg.get(fn)
            return xal_law_callees_bfs(xal_rev_append(next, rem), cg, nf, map_put(seen, fn, True), cons(xal_lean_ident(fn), acc))

# Emits a `theorem law_<name>` equality proof (with `#print axioms`) over either unboxed `Int` or `AVal` parameters.
def xal_emit_law(form, nf, def_map, cg, tenv):
    lname = xal_lean_ident(nth(1, form))
    vars = nth(2, form)
    lhs = nth(3, form)
    rhs = nth(4, form)
    is_int = (
        (xal_law_is_int_p(vars, lhs, rhs) if al_truthy(xal_all_symbols_p(vars)) else None)
        if al_truthy(xal_proper_list_p(vars))
        else None
    )
    if al_truthy(is_int):
        pstr = xal_fmt_params_loop(vars, "Int", None)
        lstr = xal_emit_expr(lhs, nf, vars, tenv, vars)
        rstr = xal_emit_expr(rhs, nf, vars, tenv, vars)
        return ("set_option linter.unusedSimpArgs false in\n" + "theorem law_" + lname + " " + pstr + " :\n" + "    " + lstr + " = " + rstr + " := by\n" + "  first\n" + "  | simp [Int.mul_add, Int.add_mul, Int.add_assoc, Int.add_comm, Int.mul_comm, Int.mul_assoc]\n" + "  | (simp; omega)\n" + "#print axioms law_" + lname + "\n\n")
    else:
        pstr = xal_fmt_params_loop(vars, "AVal", None)
        lstr = xal_emit_expr(lhs, nf, None, tenv, vars)
        rstr = xal_emit_expr(rhs, nf, None, tenv, vars)
        direct = xal_collect_calls_loop([lhs, rhs], def_map, None)
        unfolds = (None if (direct is None) else xal_law_callees_bfs(direct, cg, nf, {}, None))
        if (unfolds is None):
            return ("theorem law_" + lname + " " + pstr + " :\n" + "    " + lstr + " = " + rstr + " := by\n" + "  simp\n" + "#print axioms law_" + lname + "\n\n")
        else:
            return ("set_option linter.unusedSimpArgs false in\n" + "theorem law_" + lname + " " + pstr + " :\n" + "    " + lstr + " = " + rstr + " := by\n" + "  simp [" + xal_join(unfolds, ", ") + "]\n" + "#print axioms law_" + lname + "\n\n")

# Emits Lean theorem blocks for all collected `law`, `bidi-law`, and `verify-theorem` declarations.
def xal_emit_laws_loop(laws, nf, def_map, cg, tenv, acc):
    if (laws is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_emit_laws_loop(tail(laws), nf, def_map, cg, tenv, cons(xal_emit_law(head(laws), nf, def_map, cg, tenv), acc))

# Partitions functions into non-fuel, mutual-fuel, and wrapper-fuel buckets for Lean emission ordering.
def xal_split_defuns_loop(defuns, nf, mut, nonf, mutf, wrapf):
    if (defuns is None):
        return (reverse(nonf), reverse(mutf), reverse(wrapf))
    else:
        d = head(defuns)
        nm = al_at(d, 0)
        if (not (nm in nf)):
            return xal_split_defuns_loop(tail(defuns), nf, mut, cons(d, nonf), mutf, wrapf)
        elif (nm in mut):
            return xal_split_defuns_loop(tail(defuns), nf, mut, nonf, cons(d, mutf), wrapf)
        else:
            return xal_split_defuns_loop(tail(defuns), nf, mut, nonf, mutf, cons(d, wrapf))

# F6 Audit Validation: Duplicate Match Pattern Vars & Post-Sanitization Identifier Collisions
# Validates each arm of an `(or ...)` pattern independently against outer pattern variables for duplicates.
def xal_check_dup_pvars_or(arms, seen, vmap, smap):
    if (arms is None):
        return cons(True, seen)
    else:
        return xal_let_ok((r(xal_check_dup_pvars_pat(head(arms), seen, vmap, smap)))(), xal_check_dup_pvars_or(tail(arms), seen, vmap, smap))

# Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative), mirroring
# the compiler's binder-consistency rule.
def xal_or_alt_vars(pat, vmap, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or
            ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return acc
        else:
            return map_put(acc, pat, True)
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        if (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
            return acc
        elif al_eq(head(pat), sym("or")):
            if pairp(tail(pat)):
                return xal_or_alt_vars(head(tail(pat)), vmap, acc)
            else:
                return acc
        else:
            return xal_or_alt_vars_list(tail(pat), vmap, acc)
    else:
        return acc

# Folds `xal-or-alt-vars` over the sub-patterns of a compound pattern.
def xal_or_alt_vars_list(pats, vmap, acc):
    if pairp(pats):
        return xal_or_alt_vars_list(tail(pats), vmap, xal_or_alt_vars(head(pats), vmap, acc))
    else:
        return acc

# Tests whether every key of a variable list is present in a variable map.
def xal_keys_in_p(ks, m):
    if (ks is None):
        return True
    elif (head(ks) in m):
        return xal_keys_in_p(tail(ks), m)
    else:
        return None

# Rejects an empty `(or)` and `or` alternatives that bind different variables (the compiler's compile errors), so
# an alternative's body can never silently read an outer binding.
def xal_check_or_alts_sym(arms, vmap):
    if (arms is None):
        return cons(None, "Match error: invalid or-pattern")
    else:
        ref = xal_or_alt_vars(head(arms), vmap, {})
        return xal_check_or_alts_sym_loop(tail(arms), vmap, ref)

# Compares each remaining `or` alternative's bound-variable set with the first alternative's.
def xal_check_or_alts_sym_loop(arms, vmap, ref):
    if (arms is None):
        return cons(True, None)
    else:
        vs = xal_or_alt_vars(head(arms), vmap, {})
        if (al_num_eq(al_len(vs), al_len(ref)) and al_truthy(xal_keys_in_p(map_keys(vs), ref))):
            return xal_check_or_alts_sym_loop(tail(arms), vmap, ref)
        else:
            return cons(None, "Match error: or-pattern alternatives must bind identical variables")

# Checks a sequence of sub-patterns for duplicate variable bindings after Lean identifier sanitization.
def xal_check_dup_pvars_list(pats, seen, vmap, smap):
    if (pats is None):
        return cons(True, seen)
    else:
        return xal_let_ok((r(xal_check_dup_pvars_pat(head(pats), seen, vmap, smap)))(), xal_check_dup_pvars_list(tail(pats), r, vmap, smap))

# Rejects duplicate pattern variables (including post-sanitization Lean ident collisions) within a single `match` pattern.
def xal_check_dup_pvars_pat(pat, seen, vmap, smap):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return cons(True, seen)
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or
            ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return cons(True, seen)
        else:
            lid = xal_lean_ident(pat)
            if (lid in seen):
                return cons(
                    None,
                    ("Match error: duplicate pattern variable '" + str(pat) + "' (Lean ident '" + lid + "')")
                )
            else:
                return cons(True, map_put(seen, lid, str(pat)))
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        hd = head(pat)
        args = tail(pat)
        if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
            return cons(True, seen)
        elif al_eq(hd, sym("or")):
            return xal_let_ok((_sym(xal_check_or_alts_sym(args, vmap)))(), xal_check_dup_pvars_or(args, seen, vmap, smap))
        else:
            return xal_check_dup_pvars_list(args, seen, vmap, smap)
    else:
        return cons(True, seen)

# Flattens `(or ...)` patterns in `match` clauses into `(vec pat has-guard from-or)` entries for exhaustiveness checking.
def xal_expand_match_clauses_chk_work(work, acc):
    if (work is None):
        return cons(True, reverse(acc))
    else:
        item = head(work)
        cl = al_at(item, 0)
        from_or = al_at(item, 1)
        sr = xal_split_match_clause(cl)
        if (al_at(sr, 0) is None):
            return cons(None, None)
        else:
            pat = al_at(sr, 1)
            hasg = al_at(sr, 2)
            if (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and al_truthy(xaln_tag_p(pat, sym("or")))):
                if (tail(pat) is None):
                    return cons(None, None)
                else:
                    return xal_expand_match_clauses_chk_work(xal_match_expand_or_tagged_rev(reverse(tail(pat)), tail(cl), tail(work)), acc)
            else:
                return xal_expand_match_clauses_chk_work(tail(work), cons([pat, hasg, from_or], acc))

# Tags and expands raw `match` clauses before running the static exhaustiveness check.
def xal_expand_match_clauses_chk(clauses, acc):
    return xal_expand_match_clauses_chk_work(xal_tag_match_clauses(clauses, None, None), acc)

# Tests whether a pattern matches a literal boolean (`t`, `nil`, `'t`, or `'nil`).
def xal_pat_bool_lit_p(pat):
    return (
        True
        if (pat is None)
        else (
            True
            if al_eq(pat, True)
            else (
                (
                    (
                        (
                            al_bool(al_num_eq(xal_proper_list_len(pat), 2)) and
                            (al_bool((head(tail(pat)) is None)) or al_eq(head(tail(pat)), True))
                        )
                        if al_truthy(xaln_tag_p(pat, sym("quote")))
                        else None
                    )
                    if al_truthy(xal_proper_list_p(pat))
                    else None
                )
                if pairp(pat)
                else None
            )
        )
    )

# Identifies the parent `data` type name if a pattern matches a declared ADT constructor.
def xal_pat_adt_type(pat, vmap):
    if (symbolp(pat) and (not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
        return al_at(vmap.get(pat), 0)
    elif (pairp(pat) and
        al_truthy(xal_proper_list_p(pat)) and
        symbolp(head(pat)) and
        (not (vmap is None)) and
        (head(pat) in vmap)):
        return al_at(vmap.get(head(pat)), 0)
    else:
        return None

# Walks expanded `match` arms to enforce exhaustiveness for ADTs, booleans, and `:when`-guarded matches.
def xal_match_exhaust_step(cls, has_adt, cov_wild, ung_bt, ung_bf, saw_guard, prev_cov, adt_type, mixed_adt, ung_adts, only_bool, tenv):
    if (cls is None):
        vmap = xal_tenv_vmap(tenv)
        dmap = xal_tenv_dmap(tenv)
        adt_cov = (
            (
                (
                    (
                        xal_all_variants_covered_p(al_at(dmap.get(adt_type), 1), ung_adts)
                        if (adt_type in dmap)
                        else None
                    )
                    if (not (dmap is None))
                    else None
                )
                if (not al_truthy(mixed_adt))
                else None
            )
            if (not (adt_type is None))
            else None
        )
        bool_cov = ((ung_bf if al_truthy(ung_bt) else None) if al_truthy(only_bool) else None)
        if al_truthy(saw_guard):
            if (al_truthy(cov_wild) or al_truthy(adt_cov) or al_truthy(bool_cov)):
                return cons(True, None)
            else:
                return cons(None, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)")
        elif (al_truthy(has_adt) and (not al_truthy(cov_wild)) and (not al_truthy(adt_cov))):
            return cons(None, "Lean verify error: non-exhaustive ADT match")
        elif (al_truthy(only_bool) and
            (al_truthy(ung_bt) or al_truthy(ung_bf)) and
            (not al_truthy(cov_wild)) and
            (not al_truthy(bool_cov))):
            return cons(None, "Lean verify error: non-exhaustive Bool match")
        else:
            return cons(True, None)
    else:
        item = head(cls)
        pat = al_at(item, 0)
        hasg = al_at(item, 1)
        from_or = al_at(item, 2)
        is_or_t_else = (xal_pat_or_lit_t_p(pat) if al_truthy(from_or) else None)
        if (al_truthy(has_adt) and al_truthy(is_or_t_else)):
            return cons(None, "Lean verify error: t inside (or ...) is not an ADT wildcard")
        else:
            is_last = al_bool((tail(cls) is None))
            vmap = xal_tenv_vmap(tenv)
            dmap = xal_tenv_dmap(tenv)
            irref = (None if al_truthy(is_or_t_else) else xal_pat_irrefutable_p(pat, tenv))
            atp = xal_pat_adt_type(pat, vmap)
            nadt = (atp if (adt_type is None) else adt_type)
            nmixed = (
                mixed_adt
                if al_truthy(mixed_adt)
                else (
                    al_bool((not (adt_type is None))) and
                    (al_bool((not (atp is None))) and al_bool((not al_eq(adt_type, atp))))
                )
            )
            adt_done = (
                (
                    (
                        (xal_all_variants_covered_p(al_at(dmap.get(nadt), 1), ung_adts) if (nadt in dmap) else None)
                        if (not (dmap is None))
                        else None
                    )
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
                    return cons(None, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)")
                else:
                    nb = ((irref if al_truthy(irref) else xal_pat_bool_lit_p(pat)) if al_truthy(only_bool) else None)
                    return xal_match_exhaust_step(tail(cls), has_adt, cov_wild, ung_bt, ung_bf, True, now_prev, nadt, nmixed, ung_adts, nb, tenv)
            else:
                is_wc = (
                    irref
                    if al_truthy(irref)
                    else ((al_bool((not al_truthy(from_or))) and al_eq(pat, True)) if al_truthy(has_adt) else None)
                )
                bl = xal_pat_bool_lit(pat)
                nbt = (ung_bt if al_truthy(ung_bt) else al_eq(bl, sym("bool_true")))
                nbf = (ung_bf if al_truthy(ung_bf) else al_eq(bl, sym("bool_false")))
                cv = xal_pat_top_ctor_covered(pat, tenv)
                nuadts = (ung_adts if (cv is None) else map_put(ung_adts, cv, True))
                nb = ((is_wc if al_truthy(is_wc) else al_bool((not (bl is None)))) if al_truthy(only_bool) else None)
                return xal_match_exhaust_step(tail(cls), has_adt, (cov_wild if al_truthy(cov_wild) else is_wc), nbt, nbf, saw_guard, now_prev, nadt, nmixed, nuadts, nb, tenv)

# Proves two patterns can never match the same value (different constructors, literals or vector arities at some
# common position); nil means they may overlap.
def xal_pats_disjoint_p(p1, p2, vmap):
    c1 = xal_pat_ctor_name(p1, vmap)
    c2 = xal_pat_ctor_name(p2, vmap)
    if ((not (c1 is None)) and (not (c2 is None))):
        if al_eq(c1, c2):
            return (
                (xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap) if pairp(p2) else None)
                if pairp(p1)
                else None
            )
        else:
            return True
    elif (numberp(p1) and numberp(p2)):
        return al_bool((not al_equal(p1, p2)))
    elif (stringp(p1) and stringp(p2)):
        return al_bool((not al_equal(p1, p2)))
    elif (((p1 is None) and al_eq(p2, True)) or (al_eq(p1, True) and (p2 is None))):
        return True
    elif (pairp(p1) and
        pairp(p2) and
        al_eq(head(p1), sym("cons")) and
        al_eq(head(p2), sym("cons")) and
        al_num_eq(xal_proper_list_len(p1), 3) and
        al_num_eq(xal_proper_list_len(p2), 3)):
        return xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap)
    elif (pairp(p1) and
        pairp(p2) and
        al_eq(head(p1), sym("vec")) and
        al_eq(head(p2), sym("vec")) and
        al_truthy(xal_proper_list_p(p1)) and
        al_truthy(xal_proper_list_p(p2))):
        if al_num_eq(xal_proper_list_len(p1), xal_proper_list_len(p2)):
            return xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap)
        else:
            return True
    elif (pairp(p1) and
        pairp(p2) and
        al_eq(head(p1), sym("list")) and
        al_eq(head(p2), sym("list")) and
        al_truthy(xal_proper_list_p(p1)) and
        al_truthy(xal_proper_list_p(p2))):
        if al_num_eq(xal_proper_list_len(p1), xal_proper_list_len(p2)):
            return xal_pats_disjoint_list_p(tail(p1), tail(p2), vmap)
        else:
            return True
    elif ((al_truthy(xal_pat_seq_kind_p(p1, sym("list"))) and
            al_truthy(xal_pat_seq_kind_p(p2, sym("vec")))) or
        (al_truthy(xal_pat_seq_kind_p(p1, sym("vec"))) and
            al_truthy(xal_pat_seq_kind_p(p2, sym("list"))))):
        return True
    else:
        return None

# Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap.
def xal_pat_seq_kind_p(p, kind):
    return (
        (
            (
                al_eq(head(p), sym("vec"))
                if al_eq(kind, sym("vec"))
                else (al_eq(head(p), sym("cons")) or al_eq(head(p), sym("list")))
            )
            if symbolp(head(p))
            else None
        )
        if pairp(p)
        else None
    )

# Tests whether some pair of corresponding sub-patterns is disjoint.
def xal_pats_disjoint_list_p(ps1, ps2, vmap):
    if ((not pairp(ps1)) or (not pairp(ps2))):
        return None
    elif al_truthy(xal_pats_disjoint_p(head(ps1), head(ps2), vmap)):
        return True
    else:
        return xal_pats_disjoint_list_p(tail(ps1), tail(ps2), vmap)

# Returns the ADT constructor a pattern requires (nullary symbol or constructor head), or nil.
def xal_pat_ctor_name(pat, vmap):
    if (vmap is None):
        return None
    elif (symbolp(pat) and (not (pat is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None)):
        return pat
    elif (pairp(pat) and symbolp(head(pat)) and (head(pat) in vmap)):
        return head(pat)
    else:
        return None

# Tests whether an alternative is disjoint from every alternative in a list.
def xal_pat_disjoint_all_p(p, ps, vmap):
    if (ps is None):
        return True
    elif al_truthy(xal_pats_disjoint_p(p, head(ps), vmap)):
        return xal_pat_disjoint_all_p(p, tail(ps), vmap)
    else:
        return None

# Tests whether the alternatives of an `or` pattern are pairwise disjoint.
def xal_or_alts_disjoint_p(alts, vmap):
    if (alts is None):
        return True
    elif al_truthy(xal_pat_disjoint_all_p(head(alts), tail(alts), vmap)):
        return xal_or_alts_disjoint_p(tail(alts), vmap)
    else:
        return None

# A guarded `or` arm tests its guard only with the first matching alternative (the per-alternative expansion would
# retry later ones), so a variable-binding guarded `or` must have pairwise disjoint alternatives or fail closed.
def xal_check_guarded_or(pat, hasg, vmap):
    if (al_truthy(hasg) and
        pairp(pat) and
        al_truthy(xal_proper_list_p(pat)) and
        al_truthy(xaln_tag_p(pat, sym("or"))) and
        (al_len(xal_or_alt_vars(pat, vmap, {})) > 0) and
        (not al_truthy(xal_or_alts_disjoint_p(tail(pat), vmap)))):
        return cons(
            None,
            "Lean verify error: guarded or-pattern alternatives that bind variables must be disjoint"
        )
    else:
        return cons(True, None)

# Checks every arm of a `match` for duplicate pattern variables and queues guards and bodies for nested match checks.
def xal_check_match_dups_clauses(clauses, vmap, smap, stk, tenv):
    if (clauses is None):
        return cons(True, stk)
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return xal_check_match_dups_clauses(tail(clauses), vmap, smap, stk, tenv)
        else:
            sr = xal_split_match_clause(cl)
            pat = (al_at(sr, 1) if al_truthy(al_at(sr, 0)) else head(cl))
            hasg = (al_at(sr, 2) if al_truthy(al_at(sr, 0)) else None)
            guard = al_at(sr, 3)
            body = (al_at(sr, 4) if al_truthy(al_at(sr, 0)) else tail(cl))
            return xal_let_ok((pr(xal_check_dup_pvars_pat(pat, {}, vmap, smap)))(), (
                lambda stk0:
                    (
                        lambda stk1:
                            xal_check_match_dups_clauses(tail(clauses), vmap, smap, stk1, tenv)
                    )((xal_rev_append(body, stk0) if al_truthy(xal_proper_list_p(body)) else stk0))
            )((cons(guard, stk) if al_truthy(hasg) else stk)))

# Iteratively audits all `match` expressions in a worklist for exhaustiveness and duplicate pattern variables.
def xal_check_match_dups_loop(stk, tenv):
    if (stk is None):
        return cons(True, None)
    else:
        expr = head(stk)
        rem = tail(stk)
        if (not pairp(expr)):
            return xal_check_match_dups_loop(rem, tenv)
        else:
            hd = head(expr)
            vmap = xal_tenv_vmap(tenv)
            smap = xal_tenv_smap(tenv)
            if (not symbolp(hd)):
                stk1 = (xal_rev_append(expr, rem) if al_truthy(xal_proper_list_p(expr)) else rem)
                return xal_check_match_dups_loop(stk1, tenv)
            elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
                return xal_check_match_dups_loop(rem, tenv)
            elif (al_eq(hd, sym("match")) and al_truthy(xal_proper_list_p(expr)) and pairp(tail(expr))):
                cls = tail(tail(expr))
                er = xal_expand_match_clauses_chk(cls, None)
                if (head(er) is None):
                    return cons(None, "Lean verify error: malformed match clause")
                else:
                    return xal_let_ok((exr(xal_match_exhaust_step(tail(er), xal_match_has_adt_p(cls, vmap), None, None, None, None, None, None, None, {}, True, tenv)))(), (
                        lambda stk1:
                            xal_let_ok((cr(xal_check_match_dups_clauses(cls, vmap, smap, stk1, tenv)))(), xal_check_match_dups_loop(cr, tenv))
                    )(cons(head(tail(expr)), rem)))
            else:
                stk1 = (xal_rev_append(tail(expr), rem) if al_truthy(xal_proper_list_p(tail(expr))) else rem)
                return xal_check_match_dups_loop(stk1, tenv)

# Collects all pure function bodies, contracts, law sides, and top-level expressions into a uniform audit worklist.
def xal_collect_match_stk_loop(forms, tmap, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        drec = xal_parse_defun_form_with(f, tmap)
        if (not (drec is None)):
            if al_eq(al_at(drec, 9), sym("effect")):
                return xal_collect_match_stk_loop(tail(forms), tmap, acc)
            else:
                acc1 = xal_rev_append(al_at(drec, 6), xal_rev_append(al_at(drec, 7), xal_rev_append(al_at(drec, 8), xal_rev_append(al_at(drec, 2), acc))))
                return xal_collect_match_stk_loop(tail(forms), tmap, acc1)
        elif ((not (xal_parse_defstruct_form_with(f, tmap) is None)) or
            (not (xal_parse_data_form(f) is None)) or
            (pairp(f) and
                (al_truthy(xaln_tag_p(f, sym("export"))) or al_truthy(xaln_tag_p(f, sym("type")))))):
            return xal_collect_match_stk_loop(tail(forms), tmap, acc)
        elif (pairp(f) and
            (al_truthy(xaln_tag_p(f, sym("law"))) or
                al_truthy(xaln_tag_p(f, sym("bidi-law"))) or
                al_truthy(xaln_tag_p(f, sym("verify-theorem")))) and
            (xal_proper_list_len(f) >= 5) and
            symbolp(head(tail(f)))):
            return xal_collect_match_stk_loop(tail(forms), tmap, cons(nth(3, f), cons(nth(4, f), acc)))
        else:
            return xal_collect_match_stk_loop(tail(forms), tmap, cons(f, acc))

# Top-level entry running pattern-variable uniqueness and match-exhaustiveness audits across a whole program.
def xal_check_match_dups_forms(forms, tmap, tenv):
    return xal_check_match_dups_loop(xal_collect_match_stk_loop(forms, tmap, None), tenv)

# Ensures a list of parameter, field, or law variable symbols remains pairwise distinct after Lean identifier sanitization.
def xal_check_unique_sanitized_syms(syms, seen, ctx):
    if (syms is None):
        return cons(True, None)
    else:
        s = head(syms)
        lid = xal_lean_ident(s)
        if (lid in seen):
            return cons(
                None,
                ("Lean identifier collision in " + ctx + ": '" + str(s) + "' -> '" + lid + "' (conflicts with '" + str(seen.get(lid)) + "')")
            )
        else:
            return xal_check_unique_sanitized_syms(tail(syms), map_put(seen, lid, s), ctx)

# Registers a sanitized top-level Lean name and rejects collisions with earlier top-level or generated sibling names.
def xal_reg_top_name(lid, desc, seen_top, seen_sibs):
    if (lid in seen_top):
        return cons(
            None,
            ("Lean identifier collision: '" + lid + "' (" + desc + " conflicts with " + seen_top.get(lid) + ")")
        )
    elif ((not (seen_sibs is None)) and (lid in seen_sibs)):
        return cons(
            None,
            ("Lean identifier collision: '" + lid + "' (" + desc + " conflicts with generated " + seen_sibs.get(lid) + ")")
        )
    else:
        return cons(True, map_put(seen_top, lid, desc))

# Verifies that every generated struct getter and `-with-` updater sanitizes to a unique top-level Lean name.
def xal_check_struct_op_names(sn, fields, seen_top):
    if (fields is None):
        return cons(True, seen_top)
    else:
        fn = head(fields)
        an = xal_lean_ident(xal_struct_op_sym_get(sn, fn))
        un = xal_lean_ident(xal_struct_op_sym_set(sn, fn))
        sl = xal_lean_ident(sn)
        fl = xal_lean_ident(fn)
        return xal_let_ok((r1(xal_reg_top_name(an, ("struct accessor " + sl + "." + fl), seen_top, None)))(r2(xal_reg_top_name(un, ("struct updater " + sl + "." + fl), r1, None))), xal_check_struct_op_names(sn, tail(fields), r2))

# Checks that all ADT constructor names and their field names stay collision-free after Lean sanitization.
def xal_check_variants_sanitized(tname, vs, seen_vars):
    if (vs is None):
        return cons(True, seen_vars)
    else:
        v = head(vs)
        vn = al_at(v, 0)
        lv = xal_lean_variant_ident(vn)
        if (lv in seen_vars):
            prev = seen_vars.get(lv)
            return cons(
                None,
                ("Lean identifier collision for data variant '" + str(vn) + "' -> '" + lv + "' (conflicts with '" + str(tail(prev)) + "' in " + str(head(prev)) + ")")
            )
        else:
            return xal_let_ok((fr(xal_check_unique_sanitized_syms(al_at(v, 1), {}, ("variant " + str(vn) + " field"))))(), xal_check_variants_sanitized(tname, tail(vs), map_put(seen_vars, lv, cons(tname, vn))))

# Audits all struct and data declarations for post-sanitization collisions among types, variants, fields, and struct ops.
def xal_check_tdecls_collisions(tdecls, seen_types, seen_vars, seen_top):
    if (tdecls is None):
        return [True, seen_top]
    else:
        td = head(tdecls)
        kind = head(td)
        rec = tail(td)
        tn = al_at(rec, 0)
        lt = xal_lean_type_ident(tn)
        if ((lt in seen_types) or (lt in seen_top)):
            return [None, ("Lean identifier collision for type '" + str(tn) + "' -> '" + lt + "'"), None]
        else:
            st1 = map_put(seen_types, lt, tn)
            top1 = map_put(seen_top, lt, ("type " + str(tn)))
            if al_eq(kind, sym("data")):
                return xal_let_ok_or(xal_fail_vec3, (vr(xal_check_variants_sanitized(tn, al_at(rec, 1), seen_vars)))(), xal_check_tdecls_collisions(tail(tdecls), st1, vr, top1))
            else:
                fields = al_at(rec, 1)
                return xal_let_ok_or(xal_fail_vec3, (fr(xal_check_unique_sanitized_syms(fields, {}, ("struct " + str(tn) + " field"))))(), (
                    lambda mk_ln:
                        (
                            lambda p_ln:
                                xal_let_ok_or(xal_fail_vec3, (r1(xal_reg_top_name(mk_ln, ("struct " + mk_ln), top1, None)))(
                                    r2(xal_reg_top_name(p_ln, ("struct " + p_ln), r1, None)),
                                    r3(xal_check_struct_op_names(tn, fields, r2))
                                ), xal_check_tdecls_collisions(tail(tdecls), st1, seen_vars, r3))
                        )(xal_lean_ident(xal_struct_op_sym_pred(tn)))
                )(xal_lean_ident(xal_struct_op_sym_make(tn))))

# Reserves a generated `_int`, `_typed`, or `_spec` sibling identifier and rejects clashes with any declaration.
def xal_reg_sibling_name(sib, desc, seen_top, seen_sibs):
    if (sib in seen_top):
        return cons(
            None,
            ("Lean identifier collision: generated " + desc + " '" + sib + "' conflicts with " + seen_top.get(sib))
        )
    elif (sib in seen_sibs):
        return cons(
            None,
            ("Lean identifier collision: generated " + desc + " '" + sib + "' conflicts with " + seen_sibs.get(sib))
        )
    else:
        return cons(True, map_put(seen_sibs, sib, desc))

# Checks all functions for parameter shadowing of `t`, duplicate sanitized params, and top-level/sibling name clashes.
def xal_check_defuns_collisions(defuns, seen_top, seen_sibs):
    if (defuns is None):
        return [True, seen_top, seen_sibs]
    else:
        d = head(defuns)
        nm = al_at(d, 0)
        lname = xal_lean_ident(nm)
        params = al_at(d, 1)
        return xal_let_ok_or(xal_fail_vec3, (pr(
            (
                cons(None, ("Lean verify error: parameter shadows t in " + str(nm)))
                if al_truthy(member(True, params))
                else xal_check_unique_sanitized_syms(params, {}, ("defun " + str(nm) + " parameter"))
            )
        ))(
            top1(xal_reg_top_name(lname, ("defun " + str(nm)), seen_top, seen_sibs)),
            sib1(
                (
                    xal_reg_sibling_name((lname + "_int"), ("unboxed " + str(nm) + "_int"), top1, seen_sibs)
                    if al_truthy(xal_defun_pure_int_p(d))
                    else cons(True, seen_sibs)
                )
            ),
            sib2(
                (
                    xal_reg_sibling_name((lname + "_typed"), ("typed " + str(nm) + "_typed"), top1, sib1)
                    if (((al_at(d, 12) is None) or
                            (not (al_at(d, 6) is None)) or
                            (not (al_at(d, 7) is None)) or
                            (not (al_at(d, 8) is None))) and
                        ((not (al_at(d, 4) is None)) or
                            (not (al_at(d, 6) is None)) or
                            (not (al_at(d, 7) is None)) or
                            (not (al_at(d, 8) is None))))
                    else cons(True, sib1)
                )
            ),
            r3(
                (
                    xal_reg_sibling_name((lname + "_spec"), ("spec theorem " + str(nm) + "_spec"), top1, sib2)
                    if (not (al_at(d, 7) is None))
                    else cons(True, sib2)
                )
            )
        ), xal_check_defuns_collisions(tail(defuns), top1, r3))

# Checks all `law`/`verify-theorem` names (`law_<id>`) and binder lists for post-sanitization Lean collisions.
def xal_check_laws_collisions(laws, seen_top, seen_sibs):
    if (laws is None):
        return cons(True, None)
    else:
        f = head(laws)
        lnm = nth(1, f)
        vars = nth(2, f)
        lname = ("law_" + xal_lean_ident(lnm))
        r0 = xal_reg_top_name(lname, ("law " + str(lnm)), seen_top, seen_sibs)
        if (head(r0) is None):
            return r0
        elif (al_truthy(xal_proper_list_p(vars)) and al_truthy(xal_all_symbols_p(vars))):
            return xal_let_ok((vr(xal_check_unique_sanitized_syms(vars, {}, ("law " + str(lnm) + " variable"))))(), xal_check_laws_collisions(tail(laws), tail(r0), seen_sibs))
        else:
            return xal_check_laws_collisions(tail(laws), tail(r0), seen_sibs)

# The extractor has a first-order model. Resolve lexical call heads before
# recognizing operators so an indirect call cannot be modeled as a builtin.
# Pushes a list of expressions paired with the active lexical variable list onto the first-order scope worklist.
def xal_scope_push(exprs, vars, work):
    if (exprs is None):
        return work
    else:
        return xal_scope_push(tail(exprs), vars, cons(cons(head(exprs), vars), work))

# Queues `let`/`let*` initializer expressions for call-head scope checking, extending lexical vars sequentially for `let*`.
def xal_scope_let(binds, vars, sequential, work):
    if (binds is None):
        return work
    else:
        binding = head(binds)
        vsym = (xal_let_lhs_sym(head(binding)) if pairp(binding) else None)
        next_vars = (cons(vsym, vars) if (al_truthy(sequential) and (not (vsym is None))) else vars)
        return xal_scope_let(tail(binds), next_vars, sequential, cons(cons(head(tail(binding)), vars), work))

# Adds non-wildcard, non-nullary-ctor variables bound by a `match` pattern to the lexical variable list.
def xal_scope_pattern_vars(pat, vars, vmap):
    if (symbolp(pat) and
        (not (pat is None)) and
        (not al_eq(pat, True)) and
        (not al_eq(pat, sym("_"))) and
        (not ((pat in vmap) and (al_at(vmap.get(pat), 2) is None)))):
        return cons(pat, vars)
    elif (pairp(pat) and
        (not al_truthy(xaln_tag_p(pat, sym("quote")))) and
        al_truthy(xal_proper_list_p(pat))):
        return xal_scope_pattern_list(tail(pat), vars, vmap)
    else:
        return vars

# Extends a lexical variable list across a list of `match` sub-patterns.
def xal_scope_pattern_list(pats, vars, vmap):
    if (pats is None):
        return vars
    else:
        return xal_scope_pattern_list(tail(pats), xal_scope_pattern_vars(head(pats), vars, vmap), vmap)

# Queues `case` or `match` arm guards and bodies with their lexical pattern bindings for call-head checking.
def xal_scope_clauses(clauses, kind, vars, vmap, work):
    if (clauses is None):
        return work
    else:
        clause = head(clauses)
        if al_eq(kind, sym("match")):
            sr = xal_split_match_clause(clause)
            pat = (al_at(sr, 1) if al_truthy(al_at(sr, 0)) else head(clause))
            hasg = (al_at(sr, 2) if al_truthy(al_at(sr, 0)) else None)
            guard = al_at(sr, 3)
            body = (al_at(sr, 4) if al_truthy(al_at(sr, 0)) else tail(clause))
            arm_vars = xal_scope_pattern_vars(pat, vars, vmap)
            w1 = (cons(cons(guard, arm_vars), work) if al_truthy(hasg) else work)
            return xal_scope_clauses(tail(clauses), kind, vars, vmap, xal_scope_push(body, arm_vars, w1))
        else:
            return xal_scope_clauses(tail(clauses), kind, vars, vmap, xal_scope_push(tail(clause), vars, work))

# Queues `cond` clauses for scope checking and rejects unbound `else` (Alien `cond` uses `t` as default).
def xal_scope_cond_clauses(clauses, vars, work):
    if (clauses is None):
        return cons(True, work)
    else:
        clause = head(clauses)
        test = head(clause)
        if al_eq(test, True):
            return cons(True, xal_scope_push(tail(clause), vars, work))
        elif (al_eq(test, sym("else")) and (not al_truthy(member(sym("else"), vars)))):
            return cons(None, "Lean verify error: cond requires a binding for else. Use t for the default clause")
        else:
            return xal_scope_cond_clauses(tail(clauses), vars, xal_scope_push(clause, vars, work))

# Rejects indirect calls where a lexically bound variable appears in call-head position (unsupported in first-order model).
def xal_check_call_scope_loop(work, vmap):
    if (work is None):
        return cons(True, None)
    else:
        expr = head(head(work))
        vars = tail(head(work))
        rest = tail(work)
        if vecp(expr):
            return xal_check_call_scope_loop(rest, vmap)
        elif (not pairp(expr)):
            return xal_check_call_scope_loop(rest, vmap)
        else:
            op = head(expr)
            args = tail(expr)
            if al_eq(op, sym("quote")):
                return xal_check_call_scope_loop(rest, vmap)
            elif (al_eq(op, sym("let")) or al_eq(op, sym("par-let")) or al_eq(op, sym("let*"))):
                binds = head(args)
                rhs = xal_scope_let(binds, vars, al_eq(op, sym("let*")), rest)
                next = xal_scope_push(tail(args), xal_bind_names(binds, vars), rhs)
                return xal_check_call_scope_loop(next, vmap)
            elif (al_eq(op, sym("bind")) or al_eq(op, sym("mv-let"))):
                return xal_check_call_scope_loop(xal_scope_push(tail(tail(args)), xal_append_fast(head(args), vars), cons(cons(head(tail(args)), vars), rest)), vmap)
            elif al_eq(op, sym("cond")):
                res = xal_scope_cond_clauses(args, vars, rest)
                if al_truthy(head(res)):
                    return xal_check_call_scope_loop(tail(res), vmap)
                else:
                    return res
            elif (al_eq(op, sym("case")) or al_eq(op, sym("match"))):
                return xal_check_call_scope_loop(xal_scope_clauses(tail(args), op, vars, vmap, cons(cons(head(args), vars), rest)), vmap)
            elif (al_truthy(member(op, vars)) and (not al_truthy(xal_pure_special_p(op)))):
                return cons(None, ("Lean verify error: indirect call to local binding " + str(op)))
            else:
                return xal_check_call_scope_loop(xal_scope_push(args, vars, rest), vmap)

# Runs first-order call-head scope auditing across every pure function's body and contracts.
def xal_check_defun_scopes(defuns, vmap):
    if (defuns is None):
        return cons(True, None)
    else:
        d = head(defuns)
        params = al_at(d, 1)
        work = xal_scope_push(al_at(d, 2), params, xal_scope_push(al_at(d, 6), params, xal_scope_push(al_at(d, 7), cons(sym("result"), params), xal_scope_push(al_at(d, 8), params, None))))
        return xal_let_ok((res(xal_check_call_scope_loop(work, vmap)))(), xal_check_defun_scopes(tail(defuns), vmap))

# Validates law variable lists and runs first-order call-head scope auditing across both sides of every law.
def xal_check_law_scopes(laws, vmap):
    if (laws is None):
        return cons(True, None)
    else:
        f = head(laws)
        vars = nth(2, f)
        return xal_let_ok((res(
            (
                xal_check_call_scope_loop(xal_scope_push([nth(3, f), nth(4, f)], vars, None), vmap)
                if (al_truthy(xal_proper_list_p(vars)) and (not al_truthy(member(True, vars))))
                else cons(None, "Lean verify error: invalid law variables")
            )
        ))(), xal_check_law_scopes(tail(laws), vmap))

# Master hygiene audit checking prelude/type/defun/sibling/law name collisions and lexical call-head shadowing.
def xal_check_lean_collisions(tdecls, defuns, laws, tenv):
    init_top = map_put(map_put({}, "AVal", "prelude type AVal"), "aTrue", "prelude abbrev aTrue")
    tr = xal_check_tdecls_collisions(tdecls, {}, {}, init_top)
    if (al_at(tr, 0) is None):
        return cons(None, al_at(tr, 1))
    else:
        dr = xal_check_defuns_collisions(defuns, al_at(tr, 1), {})
        if (al_at(dr, 0) is None):
            return cons(None, al_at(dr, 1))
        else:
            lr = xal_check_laws_collisions(laws, al_at(dr, 1), al_at(dr, 2))
            vmap = xal_tenv_vmap(tenv)
            return xal_let_ok((dr_scope((lr if (head(lr) is None) else xal_check_defun_scopes(defuns, vmap))))(), xal_check_law_scopes(laws, vmap))

# Checks whether an `eq` operand is a runtime immediate literal (nil, t, symbol, or 61-bit fixnum) with portable pointer identity.
def xal_safe_eq_imm_p(e):
    return (
        True
        if (e is None)
        else (
            True
            if al_eq(e, True)
            else al_or(
                xal_safe_const_for_cmp(e, True),
                lambda: (
                    (
                        (
                            (
                                (
                                    lambda q:
                                        (True if (q is None) else (True if symbolp(q) else xal_safe_const_for_cmp(q, True)))
                                )(head(tail(e)))
                                if (tail(tail(e)) is None)
                                else None
                            )
                            if pairp(tail(e))
                            else None
                        )
                        if al_truthy(xaln_tag_p(e, sym("quote")))
                        else None
                    )
                    if pairp(e)
                    else None
                )
            )
        )
    )

# Static literal division/mod by zero & non-immediate eq check across all expressions and contracts
def xal_check_div0_loop(stk):
    if (stk is None):
        return cons(True, None)
    else:
        expr = head(stk)
        rem = tail(stk)
        if vecp(expr):
            return xal_check_div0_loop(rem)
        elif (not pairp(expr)):
            return xal_check_div0_loop(rem)
        else:
            hd = head(expr)
            if (not symbolp(hd)):
                stk1 = (xal_rev_append(expr, rem) if al_truthy(xal_proper_list_p(expr)) else rem)
                return xal_check_div0_loop(stk1)
            elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
                return xal_check_div0_loop(rem)
            elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
                pairp(tail(expr))):
                binds = head(tail(expr))
                body = tail(tail(expr))
                stk1 = (xal_rev_append(body, rem) if al_truthy(xal_proper_list_p(body)) else rem)
                stk2 = (xal_push_bind_vals(binds, stk1) if al_truthy(xal_proper_list_p(binds)) else stk1)
                return xal_check_div0_loop(stk2)
            elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and
                pairp(tail(expr)) and
                pairp(tail(tail(expr)))):
                stk1 = (
                    xal_rev_append(tail(tail(expr)), rem)
                    if al_truthy(xal_proper_list_p(tail(tail(expr))))
                    else rem
                )
                return xal_check_div0_loop(stk1)
            elif al_eq(hd, sym("cond")):
                return xal_check_div0_loop(xal_push_cond_clauses(tail(expr), rem))
            elif (al_eq(hd, sym("case")) and pairp(tail(expr))):
                scrut = head(tail(expr))
                stk1 = xal_push_case_clauses(tail(tail(expr)), rem)
                return xal_check_div0_loop(cons(scrut, stk1))
            elif (al_eq(hd, sym("match")) and pairp(tail(expr))):
                scrut = head(tail(expr))
                mr = xal_push_match_clauses(tail(tail(expr)), rem)
                stk1 = (tail(mr) if al_truthy(head(mr)) else xal_push_case_clauses(tail(tail(expr)), rem))
                return xal_check_div0_loop(cons(scrut, stk1))
            elif (al_truthy(xal_div_op_p(hd)) and
                al_num_eq(xal_proper_list_len(expr), 3) and
                al_truthy(xal_zero_lit_p(nth(2, expr), xal_fx_div_op_p(hd)))):
                return cons(None, "Lean verify error: division/mod by zero")
            elif (al_eq(hd, sym("eq")) and
                al_num_eq(xal_proper_list_len(expr), 3) and
                (not (al_truthy(xal_safe_eq_imm_p(nth(1, expr))) or al_truthy(xal_safe_eq_imm_p(nth(2, expr)))))):
                return cons(
                    None,
                    "Lean verify error: eq requires at least one immediate literal (sym/nil/t/fixnum); use = or equal"
                )
            else:
                stk1 = (xal_rev_append(tail(expr), rem) if al_truthy(xal_proper_list_p(tail(expr))) else rem)
                return xal_check_div0_loop(stk1)

# Top-level entry running literal div-by-zero and immediate-`eq` checks across all pure forms and contracts.
def xal_check_div0_forms(forms, tmap):
    return xal_check_div0_loop(xal_collect_match_stk_loop(forms, tmap, None))

# Soundness audit for i64-vec-make / i64-vec-ref / i64-vec-set across BOTH typed & untyped defs
# Seeds `vt` with known parameter types and 61-bit fixnum facts for the standalone typed-vector safety audit.
def xal_bind_i64_params_only(params: XalSymList, ptypes: list[Any], vt: dict[Any, Any], smap, dmap, allow_big: bool) -> dict[Any, Any]:
    if (params is None):
        return vt
    else:
        p = head(params)
        pt = al_list_head_or(ptypes, None)
        k = (None if (pt is None) else xal_type_kind(pt, smap, dmap))
        vt0 = (vt if (k is None) else map_put(vt, p, k))
        vt1 = (xal_vt_mark_fix(vt0, p) if (al_eq(k, sym("int")) and (allow_big is None)) else vt0)
        return xal_bind_i64_params_only(tail(params), (tail(ptypes) if pairp(ptypes) else None), vt1, smap, dmap, allow_big)

# Collects all bound variable symbols from a list of `match` sub-patterns so stale `vt` facts can be cleared.
def xal_collect_pat_vars_list(pats, vmap, acc):
    if (pats is None):
        return acc
    else:
        return xal_collect_pat_vars_list(tail(pats), vmap, xal_collect_pat_vars(head(pats), vmap, acc))

# Collects variable symbols introduced by a `match` pattern (skipping wildcards, quotes, and nullary constructors).
def xal_collect_pat_vars(pat, vmap, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or
            ((not (vmap is None)) and (pat in vmap) and (al_at(vmap.get(pat), 2) is None))):
            return acc
        else:
            return cons(pat, acc)
    elif (pairp(pat) and al_truthy(xal_proper_list_p(pat)) and symbolp(head(pat))):
        if (al_truthy(xaln_tag_p(pat, sym("quote"))) or al_eq(head(pat), sym("__xa_vec_lit"))):
            return acc
        else:
            return xal_collect_pat_vars_list(tail(pat), vmap, acc)
    else:
        return acc

# Extracts bare or type-annotated binder symbols from `mv-let`/`bind`/`lambda` parameter lists.
def xal_extract_bind_syms(raw, acc):
    if (raw is None):
        return acc
    else:
        p = head(raw)
        if symbolp(p):
            return xal_extract_bind_syms(tail(raw), cons(p, acc))
        elif (pairp(p) and symbolp(head(p))):
            return xal_extract_bind_syms(tail(raw), cons(head(p), acc))
        else:
            return xal_extract_bind_syms(tail(raw), acc)

# Runs the typed-vector bounds and domain safety audit over a list of expressions.
def xal_check_i64vec_list(exprs, vt, fn_name, vmap):
    if (exprs is None):
        return cons(True, None)
    else:
        return xal_let_ok((r(xal_check_i64vec_expr(head(exprs), vt, fn_name, vmap)))(), xal_check_i64vec_list(tail(exprs), vt, fn_name, vmap))

# Infers lightweight `'int`/`'float` result kinds for untyped `let` bindings during the typed-vector safety audit.
def xal_audit_infer_val_kind(rhs, vt):
    if symbolp(rhs):
        return vt.get(rhs)
    elif (pairp(rhs) and al_truthy(xal_proper_list_p(rhs)) and symbolp(head(rhs))):
        hd = head(rhs)
        if (al_eq(hd, sym("f32-vec-ref")) or
            al_eq(hd, sym("f32-vec-dot")) or
            al_eq(hd, sym("f32-vec-sum"))):
            return sym("float")
        elif (al_eq(hd, sym("i32-vec-ref")) or
            al_eq(hd, sym("i32-vec-dot")) or
            al_eq(hd, sym("i32-vec-sum")) or
            al_eq(hd, sym("u8-vec-ref")) or
            al_eq(hd, sym("u8-vec-find")) or
            al_eq(hd, sym("u8-vec-sum")) or
            al_eq(hd, sym("i64-vec-ref")) or
            al_eq(hd, sym("i64-vec-sum")) or
            al_eq(hd, sym("i32-vec-len")) or
            al_eq(hd, sym("u8-vec-len")) or
            al_eq(hd, sym("f32-vec-len")) or
            al_eq(hd, sym("i64-vec-len")) or
            al_eq(hd, sym("+")) or
            al_eq(hd, sym("-")) or
            al_eq(hd, sym("*")) or
            al_eq(hd, sym("/")) or
            al_eq(hd, sym("mod"))):
            return sym("int")
        else:
            return None
    else:
        return None

# Audits `let`/`let*` initializers for safe typed-vector ops while propagating fix61, length, and interval facts.
def xal_check_i64vec_let_binds_in(binds, vt, vt_cur, seq_p, bound_set, fn_name, vmap):
    if (binds is None):
        return cons(True, vt_cur)
    else:
        b = head(binds)
        if (pairp(b) and al_num_eq(xal_proper_list_len(b), 2)):
            ev_vt = (vt_cur if al_truthy(seq_p) else vt)
            vs = (head(b) if symbolp(head(b)) else (head(head(b)) if (pairp(head(b)) and symbolp(head(head(b)))) else None))
            rhs = head(tail(b))
            return xal_let_ok((r(xal_check_i64vec_expr(rhs, ev_vt, fn_name, vmap)))(), (
                lambda vt1:
                    (
                        lambda rk:
                            (
                                lambda vt1b:
                                    (
                                        lambda vt2:
                                            (
                                                lambda vt3:
                                                    xal_check_i64vec_let_binds_in(tail(binds), vt, vt3, seq_p, bound_set, fn_name, vmap)
                                            )((vt2 if (vs is None) else xal_vt_bind_i64vec_info_in(vt2, vs, rhs, ev_vt, bound_set)))
                                    )((
                                            xal_vt_mark_fix(vt1b, vs)
                                            if ((not (vs is None)) and al_truthy(xal_fix61_expr_p(rhs, ev_vt)))
                                            else vt1b
                                        ))
                            )((vt1 if (rk is None) else map_put(vt1, vs, rk)))
                    )((None if (vs is None) else xal_audit_infer_val_kind(rhs, ev_vt)))
            )((vt_cur if (vs is None) else xal_vt_clear_nz(vt_cur, vs))))
        else:
            return xal_check_i64vec_let_binds_in(tail(binds), vt, vt_cur, seq_p, bound_set, fn_name, vmap)

# Wrapper around `xal-check-i64vec-let-binds-in` computing the parallel bound-variable set for non-sequential `let`.
def xal_check_i64vec_let_binds(binds, vt, vt_cur, seq_p, fn_name, vmap):
    bound_set = (None if al_truthy(seq_p) else xal_collect_let_bound_set(binds, {}))
    return xal_check_i64vec_let_binds_in(binds, vt, vt_cur, seq_p, bound_set, fn_name, vmap)

# Audits `cond` clauses for typed-vector safety, refining `vt` with each branch predicate and its negation.
def xal_check_i64vec_cond(clauses, vt, fn_name, vmap):
    if (clauses is None):
        return cons(True, None)
    else:
        cl = head(clauses)
        if (not (pairp(cl) and al_truthy(xal_proper_list_p(cl)))):
            return xal_check_i64vec_cond(tail(clauses), vt, fn_name, vmap)
        else:
            test = head(cl)
            body = tail(cl)
            is_else = al_eq(test, True)
            return xal_let_ok((rt((cons(True, None) if al_truthy(is_else) else xal_check_i64vec_expr(test, vt, fn_name, vmap))))(), (
                lambda vt_then:
                    (
                        lambda rb:
                            (rb if (head(rb) is None) else (cons(True, None) if al_truthy(is_else) else xal_check_i64vec_cond(tail(clauses), xal_vt_add_nz_from_pred([sym("not"), test], vt), fn_name, vmap)))
                    )(xal_check_i64vec_list(body, vt_then, fn_name, vmap))
            )((vt if al_truthy(is_else) else xal_vt_add_nz_from_pred(test, vt))))

# Audits `case` and `match` arm guards and bodies for typed-vector safety while clearing shadowed pattern vars.
def xal_check_i64vec_match_clauses(clauses, vt, is_match, fn_name, vmap):
    if (clauses is None):
        return cons(True, None)
    else:
        cl = head(clauses)
        if (not (pairp(cl) and al_truthy(xal_proper_list_p(cl)))):
            return xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap)
        elif al_truthy(is_match):
            sr = xal_split_match_clause(cl)
            if (al_at(sr, 0) is None):
                return xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap)
            else:
                pat = al_at(sr, 1)
                hasg = al_at(sr, 2)
                guard = al_at(sr, 3)
                body = al_at(sr, 4)
                vt_arm = xal_vt_clear_syms(vt, xal_collect_pat_vars(pat, vmap, None))
                return xal_let_ok((rg((xal_check_i64vec_expr(guard, vt_arm, fn_name, vmap) if al_truthy(hasg) else cons(True, None))))(), (
                    lambda vt_body:
                        xal_let_ok((rb(xal_check_i64vec_list(body, vt_body, fn_name, vmap)))(), xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap))
                )((xal_vt_add_nz_from_pred(guard, vt_arm) if al_truthy(hasg) else vt_arm)))
        else:
            return xal_let_ok((rb(xal_check_i64vec_list(tail(cl), vt, fn_name, vmap)))(), xal_check_i64vec_match_clauses(tail(clauses), vt, is_match, fn_name, vmap))

# Recursively verifies that every typed-vector op (`i64`/`i32`/`u8`/`f32`) has provable bounds, ranges, or matching lengths.
def xal_check_i64vec_expr(expr, vt, fn_name, vmap):
    if vecp(expr):
        return cons(True, None)
    elif (not pairp(expr)):
        return cons(True, None)
    else:
        hd = head(expr)
        if (not symbolp(hd)):
            if al_truthy(xal_proper_list_p(expr)):
                return xal_check_i64vec_list(expr, vt, fn_name, vmap)
            else:
                return cons(True, None)
        elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
            return cons(True, None)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let")) or al_eq(hd, sym("let*"))) and
            pairp(tail(expr)) and
            al_truthy(xal_proper_list_p(head(tail(expr))))):
            return xal_let_ok((rb(xal_check_i64vec_let_binds(head(tail(expr)), vt, vt, al_eq(hd, sym("let*")), fn_name, vmap)))(), xal_check_i64vec_list(tail(tail(expr)), rb, fn_name, vmap))
        elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and
            pairp(tail(expr)) and
            pairp(tail(tail(expr)))):
            return xal_let_ok((rv(xal_check_i64vec_expr(nth(2, expr), vt, fn_name, vmap)))(), (
                lambda vt1:
                    xal_check_i64vec_list(tail(tail(tail(expr))), vt1, fn_name, vmap)
            )((
                    xal_vt_clear_syms(vt, xal_extract_bind_syms(head(tail(expr)), None))
                    if al_truthy(xal_proper_list_p(head(tail(expr))))
                    else vt
                )))
        elif (al_eq(hd, sym("lambda")) and pairp(tail(expr))):
            vt1 = (
                xal_vt_clear_syms(vt, xal_extract_bind_syms(head(tail(expr)), None))
                if al_truthy(xal_proper_list_p(head(tail(expr))))
                else vt
            )
            return xal_check_i64vec_list(tail(tail(expr)), vt1, fn_name, vmap)
        elif (al_eq(hd, sym("if")) and
            al_truthy(xal_proper_list_p(expr)) and
            (al_num_eq(xal_proper_list_len(expr), 3) or al_num_eq(xal_proper_list_len(expr), 4))):
            cond_e = nth(1, expr)
            return xal_let_ok((rc(xal_check_i64vec_expr(cond_e, vt, fn_name, vmap)))(), (
                lambda rt:
                    (rt if (head(rt) is None) else (xal_check_i64vec_expr(nth(3, expr), xal_vt_add_nz_from_pred([sym("not"), cond_e], vt), fn_name, vmap) if al_num_eq(xal_proper_list_len(expr), 4) else cons(True, None)))
            )(xal_check_i64vec_expr(nth(2, expr), xal_vt_add_nz_from_pred(cond_e, vt), fn_name, vmap)))
        elif al_eq(hd, sym("cond")):
            return xal_check_i64vec_cond(tail(expr), vt, fn_name, vmap)
        elif ((al_eq(hd, sym("match")) or al_eq(hd, sym("case"))) and pairp(tail(expr))):
            return xal_let_ok((rs(xal_check_i64vec_expr(head(tail(expr)), vt, fn_name, vmap)))(), xal_check_i64vec_match_clauses(tail(tail(expr)), vt, al_eq(hd, sym("match")), fn_name, vmap))
        elif al_truthy(xal_vec_safe_op_p(hd)):
            args = tail(expr)
            ra = (
                xal_check_i64vec_list(args, vt, fn_name, vmap)
                if al_truthy(xal_proper_list_p(args))
                else cons(True, None)
            )
            if (head(ra) is None):
                return ra
            elif (al_truthy(xal_proper_list_p(args)) and al_truthy(xal_vec_safe_p(hd, args, vt))):
                return cons(True, None)
            else:
                return cons(
                    None,
                    ("Lean verify error: unsafe " + str(hd) + " in " + fn_name + " (missing provable bounds, range, or matching length guard)")
                )
        else:
            if al_truthy(xal_proper_list_p(tail(expr))):
                return xal_check_i64vec_list(tail(expr), vt, fn_name, vmap)
            else:
                return cons(True, None)

# Audits `requires` clauses for typed-vector safety while accumulating their predicate facts into `vt`.
def xal_check_i64vec_reqs(reqs, vt, fn_name, vmap):
    if (reqs is None):
        return cons(True, vt)
    else:
        return xal_let_ok((r(xal_check_i64vec_expr(head(reqs), vt, fn_name, vmap)))(), xal_check_i64vec_reqs(tail(reqs), xal_vt_add_nz_from_pred(head(reqs), vt), fn_name, vmap))

# Worklist scan checking whether any expression references a typed-vector safe op so top-level i64-vec checking can skip irrelevant forms.
def xal_has_vec_safe_op_loop(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if pairp(expr):
            hd = head(expr)
            tl = tail(expr)
            if symbolp(hd):
                if al_truthy(xal_vec_safe_op_p(hd)):
                    return True
                else:
                    return xal_has_vec_safe_op_loop((rem if (tl is None) else cons(tl, rem)))
            elif pairp(hd):
                return xal_has_vec_safe_op_loop((cons(hd, rem) if (tl is None) else cons(hd, cons(tl, rem))))
            else:
                return xal_has_vec_safe_op_loop((rem if (tl is None) else cons(tl, rem)))
        elif vecp(expr):
            return xal_has_vec_safe_op_loop(rem)
        else:
            return xal_has_vec_safe_op_loop(rem)

# Runs the typed-vector soundness audit across every pure function's preconditions, body, postconditions, and measures.
def xal_check_i64vec_defuns(defuns, smap, dmap, vmap):
    if (defuns is None):
        return cons(True, None)
    else:
        d = head(defuns)
        body = al_at(d, 2)
        reqs = al_at(d, 6)
        ens = al_at(d, 7)
        decs = al_at(d, 8)
        stk = xal_rev_append(reqs, xal_rev_append(ens, xal_rev_append(decs, body)))
        if (not al_truthy(xal_has_vec_safe_op_loop(stk))):
            return xal_check_i64vec_defuns(tail(defuns), smap, dmap, vmap)
        else:
            nm = str(al_at(d, 0))
            params = al_at(d, 1)
            ptypes = al_at(d, 3)
            ret_ty = al_at(d, 4)
            fn_tparams = al_at(d, 12)
            smap1 = xal_map_del_syms(smap, fn_tparams)
            dmap1 = xal_map_del_syms(dmap, fn_tparams)
            ret_k = xal_type_kind(ret_ty, smap1, dmap1)
            allow_big = (xaln_tag_p(ret_k, sym("struct")) if pairp(ret_k) else None)
            vt0 = xal_bind_i64_params_only(params, ptypes, {}, smap1, dmap1, allow_big)
            return xal_let_ok((vt(xal_check_i64vec_reqs(reqs, vt0, nm, vmap)))(
                rb(xal_check_i64vec_list(body, vt, nm, vmap)),
                re(xal_check_i64vec_list(ens, vt, nm, vmap)),
                rd(xal_check_i64vec_list(decs, vt, nm, vmap))
            ), xal_check_i64vec_defuns(tail(defuns), smap, dmap, vmap))

# Verify typed-vector safety across both sides of every parsed `law`, `bidi-law`, or `verify-theorem`.
def xal_check_i64vec_laws(laws, vmap):
    if (laws is None):
        return cons(True, None)
    else:
        f = head(laws)
        return xal_let_ok((r(xal_check_i64vec_list([nth(3, f), nth(4, f)], {}, ("law " + str(head(tail(f)))), vmap)))(), xal_check_i64vec_laws(tail(laws), vmap))

# Verify typed-vector safety for non-declaration top-level expressions when a vector-safe op is present.
def xal_check_i64vec_top_other(top_other, vmap):
    if (top_other is None):
        return cons(True, None)
    else:
        return xal_let_ok((r(xal_check_i64vec_expr(head(top_other), {}, "top-level", vmap)))(), xal_check_i64vec_top_other(tail(top_other), vmap))

# Run typed-vector safety verification across pre-parsed defuns, laws, and (when vector-safe ops appear) other top-level expressions.
def xal_check_i64vec_parsed(defuns, laws, top_other, tenv):
    smap = xal_tenv_smap(tenv)
    dmap = xal_tenv_dmap(tenv)
    vmap = xal_tenv_vmap(tenv)
    return xal_let_ok((rd(xal_check_i64vec_defuns(defuns, smap, dmap, vmap)))(rl((cons(True, None) if (laws is None) else xal_check_i64vec_laws(laws, vmap)))), (
        cons(True, None)
        if ((top_other is None) or (not al_truthy(xal_has_vec_safe_op_loop(top_other))))
        else xal_check_i64vec_top_other(top_other, vmap)
    ))

# Runs the typed-vector soundness audit across law sides and top-level pure expressions.
def xal_check_i64vec_top_nondefuns(forms, tmap, vmap):
    if (forms is None):
        return cons(True, None)
    else:
        f = head(forms)
        if ((not (xal_parse_defun_form_with(f, tmap) is None)) or
            (not (xal_parse_defstruct_form_with(f, tmap) is None)) or
            (not (xal_parse_data_form(f) is None)) or
            (pairp(f) and
                (al_truthy(xaln_tag_p(f, sym("export"))) or al_truthy(xaln_tag_p(f, sym("type")))))):
            return xal_check_i64vec_top_nondefuns(tail(forms), tmap, vmap)
        elif (pairp(f) and
            (al_truthy(xaln_tag_p(f, sym("law"))) or
                al_truthy(xaln_tag_p(f, sym("bidi-law"))) or
                al_truthy(xaln_tag_p(f, sym("verify-theorem")))) and
            (xal_proper_list_len(f) >= 5) and
            symbolp(head(tail(f)))):
            return xal_let_ok((r(xal_check_i64vec_list([nth(3, f), nth(4, f)], {}, ("law " + str(head(tail(f)))), vmap)))(), xal_check_i64vec_top_nondefuns(tail(forms), tmap, vmap))
        else:
            return xal_let_ok((r(xal_check_i64vec_expr(f, {}, "top-level", vmap)))(), xal_check_i64vec_top_nondefuns(tail(forms), tmap, vmap))

# Top-level soundness gate ensuring no typed-vector operation can trap due to unprovable bounds or length mismatch.
def xal_check_i64vec_forms(defuns, forms, tmap, tenv):
    smap = xal_tenv_smap(tenv)
    dmap = xal_tenv_dmap(tenv)
    vmap = xal_tenv_vmap(tenv)
    return xal_let_ok((rd(xal_check_i64vec_defuns(defuns, smap, dmap, vmap)))(), xal_check_i64vec_top_nondefuns(forms, tmap, vmap))

# Checks whether a byte is an ASCII letter or underscore allowed to start a module path segment.
def xal_mod_seg_start_p(c):
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Checks whether a byte is allowed inside a module path segment (alphanumeric, `_`, or `-`).
def xal_mod_seg_char_p(c):
    return al_or(
        xal_mod_seg_start_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Verifies that every trailing character of a module segment satisfies `xal-mod-seg-char-p`.
def xal_mod_valid_seg_loop(s, i, n):
    if (i >= n):
        return True
    elif al_truthy(xal_mod_seg_char_p(al_at(s, i))):
        return xal_mod_valid_seg_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Validates a single module alias or segment name (1–64 chars, valid start and body characters).
def xal_mod_valid_seg_p(s):
    return (
        (
            (
                (
                    xal_mod_valid_seg_loop(s, 1, al_len(s))
                    if al_truthy(xal_mod_seg_start_p(al_at(s, 0)))
                    else None
                )
                if (al_len(s) <= 64)
                else None
            )
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Validates a dot-separated module path, enforcing non-empty segments and at most 8 segments.
def xal_mod_valid_name_loop(s, i, n, seg_len, seg_cnt):
    if (i >= n):
        return (al_bool((seg_len > 0)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if (al_num_eq(seg_len, 0) or (seg_cnt >= 8)):
                return None
            else:
                return xal_mod_valid_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
        elif al_num_eq(seg_len, 0):
            if al_truthy(xal_mod_seg_start_p(c)):
                return xal_mod_valid_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            else:
                return None
        elif al_truthy(xal_mod_seg_char_p(c)):
            return xal_mod_valid_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        else:
            return None

# Validates a full dotted module name (1–64 chars, <= 8 segments) matching the compiler's module grammar.
def xal_mod_valid_name_p(s):
    return (
        (
            (xal_mod_valid_name_loop(s, 0, al_len(s), 0, 1) if (al_len(s) <= 64) else None)
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Fast pre-check detecting whether a file contains any top-level `(module ...)` or `(import ...)` forms.
def xal_mod_has_forms_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            (not al_truthy(xaln_tag_p(f, True)))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "module") or al_equal(hn, "import")):
                return True
            else:
                return xal_mod_has_forms_p(tail(forms))
        else:
            return xal_mod_has_forms_p(tail(forms))

# Ensures a module-local declaration/export symbol contains no `/` and returns its lowercased name.
def xal_mod_check_no_slash_sym(sym_2, what):
    if ((not symbolp(sym_2)) or (sym_2 is None) or al_eq(sym_2, True)):
        return cons(None, ("Module error: expected identifier for " + what))
    else:
        s = str(sym_2)
        if (xal_last_slash_loop(s, 0, -1) >= 0):
            return cons(None, ("Module error: identifier cannot contain '/': " + s))
        else:
            return cons(True, string_downcase(s))

# Converts a list of symbols/strings into a lowercased membership map (e.g. generic type params).
def xal_mod_str_list_to_map(xs, m):
    if (xs is None):
        return m
    else:
        return xal_mod_str_list_to_map(tail(xs), map_put(m, string_downcase(str(head(xs))), True))

# Adds bare or `(name type)` parameter symbols into a lowercased lexical-scope map.
def xal_mod_sym_list_to_str_map(xs, m):
    if (xs is None):
        return m
    else:
        nm = (head(head(xs)) if pairp(head(xs)) else head(xs))
        return xal_mod_sym_list_to_str_map(tail(xs), (map_put(m, string_downcase(str(nm)), True) if symbolp(nm) else m))

# Copies key-value entries from a source map into a destination map.
def xal_mod_merge_maps(dst, src_keys, src):
    if (src_keys is None):
        return dst
    else:
        return xal_mod_merge_maps(map_put(dst, head(src_keys), src.get(head(src_keys))), tail(src_keys), src)

# Pre-scans a module body for `struct`/`defstruct`/`data`/`type` declarations to map local type names to generic arity.
def xal_mod_collect_body_tnames(body, tmap):
    if (body is None):
        return tmap
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None)) and (xal_proper_list_len(f) >= 2)):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type")):
                hdr = xal_parse_type_header(head(tail(f)))
                if (not (hdr is None)):
                    return xal_mod_collect_body_tnames(tail(body), map_put(tmap, head(hdr), xal_proper_list_len(tail(hdr))))
                else:
                    return xal_mod_collect_body_tnames(tail(body), tmap)
            else:
                return xal_mod_collect_body_tnames(tail(body), tmap)
        else:
            return xal_mod_collect_body_tnames(tail(body), tmap)

# Extracts the field name symbol from either a bare field or typed `(field type)` specifier.
def xal_mod_field_name_sym(spec):
    if pairp(spec):
        return head(spec)
    else:
        return spec

# Registers a module struct's generated getter (`S-f`) and updater (`S-with-f`) names in the module defmap.
def xal_mod_add_struct_defs(nstr, fields, defmap):
    if (fields is None):
        return cons(True, defmap)
    else:
        return xal_let_ok((fnm(xal_mod_check_no_slash_sym(xal_mod_field_name_sym(head(fields)), ("field of struct " + nstr))))(), (
            lambda d1:
                (
                    lambda d2:
                        xal_mod_add_struct_defs(nstr, tail(fields), d2)
                )(map_put(d1, (nstr + "-with-" + fnm), True))
        )(map_put(defmap, (nstr + "-" + fnm), True)))

# Registers a module ADT variant's generated field accessor names (`V-f`) in the module defmap.
def xal_mod_add_data_var_defs(vn, fspecs, defmap):
    if (fspecs is None):
        return cons(True, defmap)
    else:
        return xal_let_ok((fr(xal_mod_check_no_slash_sym(xal_mod_field_name_sym(head(fspecs)), ("field of variant " + vn))))(), xal_mod_add_data_var_defs(vn, tail(fspecs), map_put(defmap, (vn + "-" + fr), True)))

# Registers all variant constructors, predicates, field getters, and nullary/ctor tags for a module `data` form.
def xal_mod_add_data_vars(tname, vars, defmap, adtset, mname):
    if (vars is None):
        return cons(True, cons(defmap, adtset))
    else:
        v = head(vars)
        vsym = (v if symbolp(v) else (head(v) if pairp(v) else None))
        return xal_let_ok((vn(xal_mod_check_no_slash_sym(vsym, ("variant of " + tname))))(), (
            lambda fspecs:
                (
                    lambda d1:
                        xal_let_ok((dr(xal_mod_add_data_var_defs(vn, fspecs, d1)))(), (
                            lambda a1:
                                xal_mod_add_data_vars(tname, tail(vars), dr, a1, mname)
                        )(map_put(adtset, vn, (sym("nullary") if (fspecs is None) else sym("ctor")))))
                )(map_put(map_put(defmap, (vn + "-p"), True), vn, True))
        )((None if symbolp(v) else (tail(v) if al_truthy(xal_proper_list_p(tail(v))) else None))))

# Validates and collects exported symbol names from an `(export ...)` form inside a module.
def xal_mod_add_exports_loop(syms, mname, exps):
    if (syms is None):
        return cons(True, exps)
    else:
        return xal_let_ok((sr(xal_mod_check_no_slash_sym(head(syms), ("export in module " + mname))))(), xal_mod_add_exports_loop(tail(syms), mname, cons(sr, exps)))

# Returns (cons t (vec (reverse exps) defmap typmap adtset (reverse imps))) or (cons nil err)
def xal_mod_scan_body(body, mname, body_tmap, exps, defmap, typmap, adtset, imps):
    if (body is None):
        return cons(True, [reverse(exps), defmap, typmap, adtset, reverse(imps)])
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                return cons(None, "Module error: nested modules are not allowed")
            elif al_equal(hn, "import"):
                imps1 = (
                    cons(string_downcase(str(head(tail(f)))), imps)
                    if (al_truthy(xal_proper_list_p(f)) and
                        pairp(tail(f)) and
                        symbolp(head(tail(f))) and
                        (not (head(tail(f)) is None)) and
                        (not al_eq(head(tail(f)), True)))
                    else imps
                )
                return xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps1)
            elif al_equal(hn, "export"):
                if (not al_truthy(xal_proper_list_p(f))):
                    return cons(None, ("Module error: invalid export form in module " + mname))
                else:
                    return xal_let_ok((er(xal_mod_add_exports_loop(tail(f), mname, exps)))(), xal_mod_scan_body(tail(body), mname, body_tmap, er, defmap, typmap, adtset, imps))
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                if (not (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 2))):
                    return cons(None, ("Module error: malformed " + hn + " in module " + mname))
                else:
                    return xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(nr(xal_mod_check_no_slash_sym(head(hr), (hn + " in module " + mname)))), xal_mod_scan_body(tail(body), mname, body_tmap, exps, map_put(defmap, nr, True), typmap, adtset, imps))
            elif al_equal(hn, "defvar"):
                if (not (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 2))):
                    return cons(None, ("Module error: malformed " + hn + " in module " + mname))
                else:
                    return xal_let_ok((nr(xal_mod_check_no_slash_sym(head(tail(f)), (hn + " in module " + mname))))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, map_put(defmap, nr, True), typmap, adtset, imps))
            elif al_equal(hn, "type"):
                if (not (al_truthy(xal_proper_list_p(f)) and al_num_eq(xal_proper_list_len(f), 3))):
                    return cons(None, ("Type error: malformed type alias in module " + mname))
                else:
                    return xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(aname(xal_mod_check_no_slash_sym(head(hr), ("type alias in module " + mname)))), xal_mod_scan_body(tail(body), mname, body_tmap, exps, map_put(defmap, aname, True), map_put(typmap, aname, xal_proper_list_len(tail(hr))), adtset, imps))
            elif (al_equal(hn, "law") or al_equal(hn, "bidi-law") or al_equal(hn, "verify-theorem")):
                if (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 5)):
                    return xal_let_ok((nr(xal_mod_check_no_slash_sym(head(tail(f)), (hn + " in module " + mname))))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps))
                else:
                    return xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                if (not (al_truthy(xal_proper_list_p(f)) and pairp(tail(f)))):
                    return cons(None, ("Module error: invalid struct in module " + mname))
                else:
                    hdr = xal_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return cons(None, ("Module error: invalid struct header in module " + mname))
                    else:
                        return xal_let_ok((sname(xal_mod_check_no_slash_sym(head(hdr), ("struct in module " + mname))))(), (
                            lambda tparams:
                                (
                                    lambda fields:
                                        (
                                            lambda pres:
                                                (
                                                    cons(None, ("Module error: invalid struct fields in " + sname))
                                                    if ((head(pres) is None) or (not (al_at(tail(pres), 3) is None)))
                                                    else (
                                                        lambda d0:
                                                            xal_let_ok((dr(xal_mod_add_struct_defs(sname, fields, d0)))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, dr, map_put(typmap, sname, xal_proper_list_len(tparams)), adtset, imps))
                                                    )(map_put(map_put(map_put(defmap, (sname + "-p"), True), ("make-" + sname), True), sname, True))
                                                )
                                        )(xal_parse_param_list(fields))
                                )(xal_defstruct_raw_fields_with(tail(tail(f)), body_tmap, tparams))
                        )(tail(hdr)))
            elif al_equal(hn, "data"):
                if (not (al_truthy(xal_proper_list_p(f)) and pairp(tail(f)))):
                    return cons(None, ("Module error: invalid data type in module " + mname))
                else:
                    hdr = xal_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return cons(None, ("Module error: invalid data header in module " + mname))
                    else:
                        return xal_let_ok((tname(xal_mod_check_no_slash_sym(head(hdr), ("data type in module " + mname))))(), (
                            lambda tparams:
                                (
                                    lambda d0:
                                        xal_let_ok((vr(xal_mod_add_data_vars(tname, tail(tail(f)), d0, adtset, mname)))(), xal_mod_scan_body(tail(body), mname, body_tmap, exps, head(vr), map_put(typmap, tname, xal_proper_list_len(tparams)), tail(vr), imps))
                                )(map_put(map_put(defmap, (tname + "-p"), True), tname, True))
                        )(tail(hdr)))
            else:
                return xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps)
        else:
            return xal_mod_scan_body(tail(body), mname, body_tmap, exps, defmap, typmap, adtset, imps)

# Verifies that every symbol listed in a module's `(export ...)` clauses is actually defined in that module.
def xal_mod_verify_exports(exps, defmap, mname, acc):
    if (exps is None):
        return cons(True, acc)
    else:
        e = head(exps)
        if (not (e in defmap)):
            return cons(None, ("Module error: exported symbol " + e + " is not defined in module " + mname))
        else:
            return xal_mod_verify_exports(tail(exps), defmap, mname, map_put(acc, e, True))

# Module record in modmap: (vec expmap defmap typmap adtset imps)
def xal_mod_collect_loop(forms, top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt):
    if (forms is None):
        return cons(True, [modmap, reverse(mod_order), topdefs, toptypes, topadt])
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                if ((not al_truthy(xal_proper_list_p(f))) or
                    (not pairp(tail(f))) or
                    (not symbolp(head(tail(f)))) or
                    (head(tail(f)) is None) or
                    al_eq(head(tail(f)), True)):
                    return cons(None, "Module error: expected (module name ...)")
                else:
                    mname = string_downcase(str(head(tail(f))))
                    if (not al_truthy(xal_mod_valid_name_p(mname))):
                        return cons(None, ("Module error: invalid module name " + str(head(tail(f)))))
                    elif (mname in modmap):
                        return cons(None, ("Module error: duplicate module " + mname))
                    else:
                        body = tail(tail(f))
                        body_tmap = xal_mod_collect_body_tnames(body, top_sym_tmap)
                        return xal_let_ok((sc(xal_mod_scan_body(body, mname, body_tmap, None, {}, {}, {}, None)))(), (
                            lambda exps:
                                (
                                    lambda defmap:
                                        (
                                            lambda typmap:
                                                (
                                                    lambda adtset:
                                                        (
                                                            lambda imps:
                                                                xal_let_ok((vr(xal_mod_verify_exports(exps, defmap, mname, {})))(), (
                                                                    lambda mrec:
                                                                        xal_mod_collect_loop(tail(forms), top_sym_tmap, map_put(modmap, mname, mrec), cons(mname, mod_order), topdefs, toptypes, topadt)
                                                                )([vr, defmap, typmap, adtset, imps]))
                                                        )(al_at(sc, 4))
                                                )(al_at(sc, 3))
                                        )(al_at(sc, 2))
                                )(al_at(sc, 1))
                        )(al_at(sc, 0)))
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                if (not (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 2))):
                    return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                else:
                    return xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(nr(xal_mod_check_no_slash_sym(head(hr), hn))), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, map_put(topdefs, nr, True), toptypes, topadt))
            elif al_equal(hn, "defvar"):
                if (not (al_truthy(xal_proper_list_p(f)) and (xal_proper_list_len(f) >= 2))):
                    return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                else:
                    return xal_let_ok((nr(xal_mod_check_no_slash_sym(head(tail(f)), hn)))(), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, map_put(topdefs, nr, True), toptypes, topadt))
            elif al_equal(hn, "type"):
                if (not (al_truthy(xal_proper_list_p(f)) and al_num_eq(xal_proper_list_len(f), 3))):
                    return cons(None, "Type error: malformed type alias")
                else:
                    return xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(aname(xal_mod_check_no_slash_sym(head(hr), "type alias"))), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, map_put(toptypes, aname, xal_proper_list_len(tail(hr))), topadt))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                if (not (al_truthy(xal_proper_list_p(f)) and pairp(tail(f)))):
                    return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                else:
                    hdr = xal_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                    else:
                        return xal_let_ok((sr(xal_mod_check_no_slash_sym(head(hdr), "struct")))(), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, map_put(toptypes, sr, xal_proper_list_len(tail(hdr))), topadt))
            elif al_equal(hn, "data"):
                if (not (al_truthy(xal_proper_list_p(f)) and pairp(tail(f)))):
                    return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                else:
                    hdr = xal_parse_type_header(head(tail(f)))
                    if (hdr is None):
                        return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
                    else:
                        return xal_let_ok((tr(xal_mod_check_no_slash_sym(head(hdr), "data")))(vr(xal_mod_add_data_vars(tr, tail(tail(f)), topdefs, topadt, ""))), xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, head(vr), map_put(toptypes, tr, xal_proper_list_len(tail(hdr))), tail(vr)))
            else:
                return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)
        else:
            return xal_mod_collect_loop(tail(forms), top_sym_tmap, modmap, mod_order, topdefs, toptypes, topadt)

# Formats a circular module import path (`a -> b -> a`) from the DFS active stack for error reporting.
def xal_mod_fmt_cycle_loop(active, target, acc):
    if (active is None):
        return xal_join(cons(target, acc), " -> ")
    else:
        m = head(active)
        if al_equal(m, target):
            return xal_join(cons(m, acc), " -> ")
        else:
            return xal_mod_fmt_cycle_loop(tail(active), target, cons(m, acc))

# Pushes known imported module names onto the cycle-detection DFS stack.
def xal_mod_push_cycle_deps(imps, modmap, stk):
    if (imps is None):
        return stk
    else:
        imp = head(imps)
        if (imp in modmap):
            return xal_mod_push_cycle_deps(tail(imps), modmap, cons(cons(sym("visit"), imp), stk))
        else:
            return xal_mod_push_cycle_deps(tail(imps), modmap, stk)

# Tail-recursive 3-color DFS over module imports that fails closed on circular module dependencies.
def xal_mod_cycle_dfs_loop(stk, visiting, active, visited, modmap):
    if (stk is None):
        return cons(True, None)
    else:
        fr = head(stk)
        rem = tail(stk)
        tag = head(fr)
        mname = tail(fr)
        if al_eq(tag, sym("finish")):
            return xal_mod_cycle_dfs_loop(rem, map_del(visiting, mname), tail(active), map_put(visited, mname, True), modmap)
        elif (mname in visited):
            return xal_mod_cycle_dfs_loop(rem, visiting, active, visited, modmap)
        elif (mname in visiting):
            return cons(
                None,
                ("Module error: circular import detected: " + xal_mod_fmt_cycle_loop(active, mname, [mname]))
            )
        else:
            imps = al_at(modmap.get(mname), 4)
            st1 = cons(cons(sym("finish"), mname), rem)
            st2 = xal_mod_push_cycle_deps(reverse(imps), modmap, st1)
            return xal_mod_cycle_dfs_loop(st2, map_put(visiting, mname, True), cons(mname, active), visited, modmap)

# Builds the initial DFS worklist of `(visit . mod-name)` frames in module declaration order.
def xal_mod_init_cycle_stk(mod_order, acc):
    if (mod_order is None):
        return reverse(acc)
    else:
        return xal_mod_init_cycle_stk(tail(mod_order), cons(cons(sym("visit"), head(mod_order)), acc))

# Checks the entire module dependency graph for circular imports before flattening.
def xal_mod_check_cycles(mod_order, modmap):
    return xal_mod_cycle_dfs_loop(xal_mod_init_cycle_stk(mod_order, None), {}, None, {}, modmap)

# Validates every symbol in an `(import mod :only (...))` list against the target module's export map.
def xal_mod_parse_only_list(syms, tname, expmap, onlyset):
    if (syms is None):
        return cons(True, onlyset)
    else:
        return xal_let_ok((s(xal_mod_check_no_slash_sym(head(syms), (":only import of " + tname))))(), (
            cons(None, ("Module error: symbol " + s + " is not exported by module " + tname))
            if (not (s in expmap))
            else xal_mod_parse_only_list(tail(syms), tname, expmap, map_put(onlyset, s, True))
        ))

# Parses `:as` alias and `:only` filter options on an `(import ...)` declaration, rejecting duplicates/unknowns.
def xal_mod_parse_imp_opts(opts, tname, expmap, alias, onlyset, hasonly):
    if (opts is None):
        return cons(True, [alias, onlyset, hasonly])
    else:
        kw = head(opts)
        if (not symbolp(kw)):
            return cons(None, ("Module error: invalid import option in import of " + tname))
        else:
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                if (not (alias is None)):
                    return cons(None, ("Module error: duplicate :as option in import of " + tname))
                elif ((not pairp(tail(opts))) or
                    (not symbolp(head(tail(opts)))) or
                    (head(tail(opts)) is None) or
                    al_eq(head(tail(opts)), True)):
                    return cons(None, ("Module error: invalid :as option in import of " + tname))
                else:
                    al = string_downcase(str(head(tail(opts))))
                    if (not al_truthy(xal_mod_valid_seg_p(al))):
                        return cons(None, ("Module error: invalid import alias " + str(head(tail(opts)))))
                    else:
                        return xal_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly)
            elif al_equal(ks, ":only"):
                if (al_truthy(hasonly) or
                    (not pairp(tail(opts))) or
                    (not al_truthy(xal_proper_list_p(head(tail(opts)))))):
                    return cons(None, ("Module error: invalid :only option in import of " + tname))
                else:
                    return xal_let_ok((xal_mod_parse_only_list(head(tail(opts)), tname, expmap, {}))(), xal_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, alias, or_, True))
            else:
                return cons(None, ("Module error: unknown import option " + ks))

# Binds unqualified imported names in scope while rejecting conflicts with local defs or other imports.
def xal_mod_bind_unqual_keys(keys, tname, curmod, localdefs, unqual):
    if (keys is None):
        return cons(True, unqual)
    else:
        k = head(keys)
        if ((not (curmod is None)) and (k in localdefs)):
            return cons(
                None,
                ("Module error: ambiguous import of " + k + " conflicts with local definition in " + curmod)
            )
        else:
            prev = unqual.get(k)
            nq = (tname + "/" + k)
            if ((not (prev is None)) and (not al_equal(tail(prev), nq))):
                return cons(
                    None,
                    ("Module error: ambiguous unqualified import of " + k + " from " + head(prev) + " and " + tname)
                )
            else:
                return xal_mod_bind_unqual_keys(tail(keys), tname, curmod, localdefs, map_put(unqual, k, cons(tname, nq)))

# Validates an `(import ...)` form (self-import, unknown module, alias clash) and updates unqualified/alias maps.
def xal_mod_process_import(impform, curmod, localdefs, unqual, aliases, modmap):
    if ((not al_truthy(xal_proper_list_p(impform))) or
        (not pairp(tail(impform))) or
        (not symbolp(head(tail(impform)))) or
        (head(tail(impform)) is None) or
        al_eq(head(tail(impform)), True)):
        return cons(None, "Module error: invalid import declaration")
    else:
        tname = string_downcase(str(head(tail(impform))))
        if (not al_truthy(xal_mod_valid_name_p(tname))):
            return cons(None, ("Module error: invalid module name " + str(head(tail(impform)))))
        elif ((not (curmod is None)) and al_equal(tname, curmod)):
            return cons(None, ("Module error: module cannot import itself: " + curmod))
        elif (not (tname in modmap)):
            return cons(None, ("Module error: unknown module " + tname))
        else:
            mrec = modmap.get(tname)
            expmap = al_at(mrec, 0)
            return xal_let_ok((op(xal_mod_parse_imp_opts(tail(tail(impform)), tname, expmap, None, {}, None)))(), (
                lambda alias:
                    (
                        lambda onlyset:
                            (
                                lambda hasonly:
                                    (
                                        lambda allowed:
                                            (
                                                lambda qallowed:
                                                    (
                                                        lambda apfx:
                                                            (
                                                                lambda aprev:
                                                                    (
                                                                        cons(None, ("Module error: duplicate import alias " + apfx))
                                                                        if ((not (aprev is None)) and (not al_equal(al_at(aprev, 0), tname)))
                                                                        else (
                                                                            lambda naliases:
                                                                                (
                                                                                    xal_let_ok((ur(xal_mod_bind_unqual_keys(map_keys(allowed), tname, curmod, localdefs, unqual)))(), cons(True, cons(ur, naliases)))
                                                                                    if (alias is None)
                                                                                    else cons(True, cons(unqual, naliases))
                                                                                )
                                                                        )(map_put(aliases, apfx, [tname, qallowed, expmap]))
                                                                    )
                                                            )(aliases.get(apfx))
                                                    )((tname if (alias is None) else alias))
                                            )((expmap if (alias is None) else allowed))
                                    )((onlyset if al_truthy(hasonly) else expmap))
                            )(al_at(op, 2))
                    )(al_at(op, 1))
            )(al_at(op, 0)))

# env = (vec curmod defmap typmap adtset unqual aliases modmap tpset toptypes)
# Returns the generic arity of an exported type in a target module, or nil if absent or unexported.
def xal_mod_type_arity_in_mod(tmod, nm, modmap):
    if (not (tmod in modmap)):
        return None
    else:
        mrec = modmap.get(tmod)
        expmap = al_at(mrec, 0)
        typmap = al_at(mrec, 2)
        if ((nm in expmap) and (nm in typmap)):
            return typmap.get(nm)
        else:
            return None

# Tests whether a name is an exported `struct` or `data` type of a given module.
def xal_mod_is_exported_type_p(tmod, nm, modmap):
    return al_bool((not (xal_mod_type_arity_in_mod(tmod, nm, modmap) is None)))

# Tests whether a symbol name is recorded as a nullary ADT constructor in an `adtset` map.
def xal_mod_is_nullary_adt_p(nm, adtset):
    return (
        al_bool((not (adtset is None))) and
        (al_bool((nm in adtset)) and al_eq(adtset.get(nm), sym("nullary")))
    )

# Checks whether an unqualified match-pattern symbol resolves to a local or imported nullary ADT constructor.
def xal_mod_is_adt_ctor_p(nm, unqual, env):
    curmod = al_at(env, 0)
    adtset = al_at(env, 3)
    modmap = al_at(env, 6)
    if ((not (curmod is None)) and al_truthy(xal_mod_is_nullary_adt_p(nm, adtset))):
        return True
    elif ((unqual is None) or (not (nm in unqual))):
        return None
    else:
        tmod = head(unqual.get(nm))
        if (not (tmod in modmap)):
            return None
        else:
            mrec = modmap.get(tmod)
            return (xal_mod_is_nullary_adt_p(nm, al_at(mrec, 3)) if (nm in al_at(mrec, 0)) else None)

# Rewrites a value or type symbol to its canonical `mod/name` form, enforcing export/import visibility rules.
def xal_mod_rw_sym(s, lex, istype, env):
    if ((not symbolp(s)) or (s is None) or al_eq(s, True)):
        return cons(True, s)
    else:
        nm = string_downcase(str(s))
        if (al_equal(nm, "/") or al_equal(nm, "fx/") or al_equal(nm, "f64/")):
            return cons(True, s)
        elif ((not (lex is None)) and (nm in lex)):
            return cons(True, s)
        else:
            curmod = al_at(env, 0)
            defmap = al_at(env, 1)
            typmap = al_at(env, 2)
            unqual = al_at(env, 4)
            aliases = al_at(env, 5)
            modmap = al_at(env, 6)
            sl = xal_last_slash_loop(nm, 0, -1)
            if (sl >= 0):
                pfx = al_sub(nm, 0, sl)
                mem = al_sub(nm, al_wrap((sl + 1)), al_len(nm))
                if (al_num_eq(al_len(pfx), 0) or al_num_eq(al_len(mem), 0)):
                    return cons(None, ("Module error: invalid qualified symbol " + nm))
                elif (not (pfx in aliases)):
                    if (not (pfx in modmap)):
                        return cons(None, ("Module error: undefined alias " + pfx + " in " + nm))
                    else:
                        expmap = al_at(modmap.get(pfx), 0)
                        if (not (mem in expmap)):
                            return cons(None, ("Module error: symbol " + mem + " is not exported by module " + pfx))
                        else:
                            return cons(None, ("Module error: module " + pfx + " is not imported for " + nm))
                else:
                    arec = aliases.get(pfx)
                    tm = al_at(arec, 0)
                    imp_allowed = al_at(arec, 1)
                    exp_allowed = al_at(arec, 2)
                    if (not (mem in exp_allowed)):
                        return cons(None, ("Module error: symbol " + mem + " is not exported by module " + tm))
                    elif (not (mem in imp_allowed)):
                        return cons(None, ("Module error: symbol " + mem + " is not imported from module " + tm))
                    else:
                        return cons(True, string_to_symbol((tm + "/" + mem)))
            elif al_truthy(istype):
                if ((not (curmod is None)) and (not (typmap is None)) and (nm in typmap)):
                    return cons(True, string_to_symbol((curmod + "/" + nm)))
                elif ((not (unqual is None)) and (nm in unqual)):
                    uhit = unqual.get(nm)
                    if al_truthy(xal_mod_is_exported_type_p(head(uhit), nm, modmap)):
                        return cons(True, string_to_symbol(tail(uhit)))
                    else:
                        return cons(True, s)
                else:
                    return cons(True, s)
            elif ((not (curmod is None)) and (not (defmap is None)) and (nm in defmap)):
                return cons(True, string_to_symbol((curmod + "/" + nm)))
            elif ((not (unqual is None)) and (nm in unqual)):
                return cons(True, string_to_symbol(tail(unqual.get(nm))))
            else:
                return cons(True, s)

# Adds unqualified imported exported types and their generic arities to the active type-arity map.
def xal_mod_collect_typs_unqual(ks, unqual, modmap, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        tmod = head(unqual.get(k))
        ar = xal_mod_type_arity_in_mod(tmod, k, modmap)
        return xal_mod_collect_typs_unqual(tail(ks), unqual, modmap, (acc if (ar is None) else map_put(acc, k, ar)))

# Combines top-level types, current-module types, and unqualified imported types into a unified type-arity map.
def xal_mod_all_types_env(env):
    typmap = al_at(env, 2)
    unqual = al_at(env, 4)
    modmap = al_at(env, 6)
    toptypes = al_at(env, 8)
    base0 = ({} if (toptypes is None) else toptypes)
    base1 = (base0 if (typmap is None) else xal_mod_merge_maps(base0, map_keys(typmap), typmap))
    return xal_mod_collect_typs_unqual((None if (unqual is None) else map_keys(unqual)), unqual, modmap, base1)

# Converts a string-keyed type-arity map into a symbol-keyed map for `xal-defstruct-raw-fields-with`.
def xal_mod_to_sym_tmap(keys, m, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        return xal_mod_to_sym_tmap(tail(keys), m, map_put(acc, string_to_symbol(k), m.get(k)))

# Resolves the generic arity of a local, unqualified-imported, top-level, or alias-qualified type symbol.
def xal_mod_type_arity_sym(t0, env):
    if ((not symbolp(t0)) or (t0 is None) or al_eq(t0, True)):
        return None
    else:
        nm = string_downcase(str(t0))
        sl = xal_last_slash_loop(nm, 0, -1)
        modmap = al_at(env, 6)
        if (sl >= 0):
            pfx = al_sub(nm, 0, sl)
            mem = al_sub(nm, al_wrap((sl + 1)), al_len(nm))
            aliases = al_at(env, 5)
            if ((al_len(pfx) > 0) and (al_len(mem) > 0) and (not (aliases is None)) and (pfx in aliases)):
                arec = aliases.get(pfx)
                tm = al_at(arec, 0)
                if (mem in al_at(arec, 1)):
                    return xal_mod_type_arity_in_mod(tm, mem, modmap)
                else:
                    return None
            else:
                return None
        else:
            tpset = al_at(env, 7)
            typmap = al_at(env, 2)
            unqual = al_at(env, 4)
            toptypes = al_at(env, 8)
            if ((not (tpset is None)) and (nm in tpset)):
                return 0
            elif ((not (typmap is None)) and (nm in typmap)):
                return typmap.get(nm)
            elif ((not (unqual is None)) and (nm in unqual)):
                return xal_mod_type_arity_in_mod(head(unqual.get(nm)), nm, modmap)
            elif ((not (toptypes is None)) and (nm in toptypes)):
                return toptypes.get(nm)
            else:
                return None

# Validates a list of type arguments against the module flattener's visibility environment.
def xal_mod_type_expr_list_p(xs, env, allow_bang):
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xal_mod_type_expr_p_with(head(xs), env, allow_bang, True))):
        return xal_mod_type_expr_list_p(tail(xs), env, allow_bang)
    else:
        return None

# Recognizes built-in and module-visible user type expressions while enforcing `!` and type-arg placement rules.
def xal_mod_type_expr_p_with(expr, env, allow_bang, in_arg):
    if (expr is None):
        return al_bool((in_arg is None))
    elif symbolp(expr):
        if (al_eq(expr, True) or al_eq(expr, sym("_"))):
            return al_bool((in_arg is None))
        elif al_truthy(xal_sym_bang_p(expr)):
            return (xal_known_type_sym_p(expr) if al_truthy(allow_bang) else None)
        else:
            ar = xal_mod_type_arity_sym(expr, env)
            return al_or(
                xal_known_type_sym_p(expr),
                lambda: (al_bool((not (ar is None))) and al_bool(al_num_eq(ar, 0)))
            )
    elif (pairp(expr) and
        al_truthy(xal_proper_list_p(expr)) and
        symbolp(head(expr)) and
        (not (head(expr) is None)) and
        (not al_truthy(xaln_tag_p(expr, True)))):
        hd = head(expr)
        args = tail(expr)
        has_bang = xal_sym_bang_p(hd)
        s = xal_unbang_type_str(hd)
        n = xal_proper_list_len(args)
        if al_truthy(has_bang):
            return (
                ((xal_mod_type_expr_p_with(head(args), env, None, True) if al_num_eq(n, 1) else None) if al_equal(s, "vec") else ((xal_mod_type_expr_list_p(args, env, None) if al_num_eq(n, 2) else None) if al_equal(s, "map") else None))
                if al_truthy(allow_bang)
                else None
            )
        elif (al_equal(s, "list") or al_equal(s, "vec") or al_equal(s, "pvec")):
            return (xal_mod_type_expr_p_with(head(args), env, None, True) if al_num_eq(n, 1) else None)
        elif (al_equal(s, "map") or al_equal(s, "pair")):
            return (xal_mod_type_expr_list_p(args, env, None) if al_num_eq(n, 2) else None)
        elif al_equal(s, "values"):
            return (xal_mod_type_expr_list_p(args, env, None) if (n >= 1) else None)
        elif al_equal(s, "struct"):
            return (
                (
                    (
                        (
                            xal_mod_type_expr_p_with(head(args), env, None, True)
                            if (not al_eq(head(args), True))
                            else None
                        )
                        if (not (head(args) is None))
                        else None
                    )
                    if symbolp(head(args))
                    else None
                )
                if al_num_eq(n, 1)
                else None
            )
        elif (al_equal(s, "fn") or al_equal(s, "function")):
            return (
                (
                    (
                        xal_mod_type_expr_p_with(head(tail(args)), env, None, True)
                        if al_truthy(xal_mod_type_expr_list_p(head(args), env, None))
                        else None
                    )
                    if al_truthy(xal_proper_list_p(head(args)))
                    else None
                )
                if al_num_eq(n, 2)
                else None
            )
        else:
            ar = xal_mod_type_arity_sym(hd, env)
            return (
                (
                    (xal_mod_type_expr_list_p(args, env, None) if al_num_eq(n, ar) else None)
                    if (ar > 0)
                    else None
                )
                if (not (ar is None))
                else None
            )
    else:
        return None

# Recognizes top-level built-in and module-visible user type expressions so return refinements split accurately.
def xal_mod_type_expr_p(expr, env):
    return xal_mod_type_expr_p_with(expr, env, True, None)

# Alias delegating module-aware type-expression recognition to `xal-mod-type-expr-p`.
def xal_mod_looks_like_type_p(expr, env):
    return xal_mod_type_expr_p(expr, env)

# Tail-recursive type rewriter: returns (cons t new-type) or (cons nil err)
# CPS helper initiating tail-recursive rewriting over a list of type-expression components.
def xal_mod_rw_type_list(xs, tpset, env, kstk):
    if (xs is None):
        return xal_mod_rw_type_cont(cons(True, None), tpset, env, kstk)
    else:
        return xal_mod_rw_type_eval(head(xs), tpset, env, cons([None, tail(xs)], kstk))

# CPS evaluator rewriting type symbols in a type expression while leaving `!`-prefixed linear types intact.
def xal_mod_rw_type_eval(texpr, tpset, env, kstk):
    if symbolp(texpr):
        if ((texpr is None) or al_eq(texpr, True)):
            return xal_mod_rw_type_cont(cons(True, texpr), tpset, env, kstk)
        else:
            s = str(texpr)
            if ((al_len(s) > 0) and al_num_eq(al_at(s, 0), 33)):
                return xal_mod_rw_type_cont(cons(True, texpr), tpset, env, kstk)
            else:
                return xal_mod_rw_type_cont(xal_mod_rw_sym(texpr, tpset, True, env), tpset, env, kstk)
    elif (pairp(texpr) and al_truthy(xal_proper_list_p(texpr))):
        return xal_mod_rw_type_list(texpr, tpset, env, kstk)
    else:
        return xal_mod_rw_type_cont(cons(True, texpr), tpset, env, kstk)

# CPS continuation reconstructing rewritten compound type lists without recursion depth limits.
def xal_mod_rw_type_cont(res, tpset, env, kstk):
    if (head(res) is None):
        return res
    elif (kstk is None):
        return res
    else:
        fr = head(kstk)
        rem = tail(kstk)
        ndone = cons(tail(res), al_at(fr, 0))
        todo = al_at(fr, 1)
        if (todo is None):
            return xal_mod_rw_type_cont(cons(True, reverse(ndone)), tpset, env, rem)
        else:
            return xal_mod_rw_type_eval(head(todo), tpset, env, cons([ndone, tail(todo)], rem))

# Rewrites all module-local and imported type names inside a type expression into qualified `mod/type` symbols.
def xal_mod_rw_type(texpr, tpset, env):
    eff_tp = (al_at(env, 7) if (tpset is None) else tpset)
    return xal_mod_rw_type_eval(texpr, eff_tp, env, None)

# Tail-recursive match-pattern rewriter: returns (cons t (cons new-pat pvars)) or (cons nil err)
def xal_mod_pat_eval(pat, headp, env, pvars, kstk):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return xal_mod_pat_cont(cons(True, pat), pvars, env, kstk)
    elif symbolp(pat):
        sn = string_downcase(str(pat))
        if al_equal(sn, "_"):
            return xal_mod_pat_cont(cons(True, pat), pvars, env, kstk)
        elif al_truthy(headp):
            return xal_mod_pat_cont(xal_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        elif ((xal_last_slash_loop(sn, 0, -1) >= 0) or
            al_truthy(xal_mod_is_adt_ctor_p(sn, al_at(env, 4), env))):
            return xal_mod_pat_cont(xal_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        else:
            return xal_mod_pat_cont(cons(True, pat), map_put(pvars, sn, True), env, kstk)
    elif ((not pairp(pat)) or (not al_truthy(xal_proper_list_p(pat)))):
        return xal_mod_pat_cont(cons(True, pat), pvars, env, kstk)
    else:
        hd = head(pat)
        if ((not symbolp(hd)) or (hd is None) or al_eq(hd, True)):
            return xal_mod_pat_cont(cons(True, pat), pvars, env, kstk)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xal_mod_pat_cont(cons(True, pat), pvars, env, kstk)
            else:
                return xal_let_ok((hdr(
                    (
                        cons(True, hd)
                        if (al_equal(hn, "cons") or al_equal(hn, "vec") or al_equal(hn, "list") or al_equal(hn, "or"))
                        else xal_mod_rw_sym(hd, None, None, env)
                    )
                ))(), xal_mod_pat_list(tail(pat), env, pvars, cons([0, hdr, None], kstk)))

# CPS helper rewriting sub-patterns of a compound `match` pattern while collecting bound pattern vars.
def xal_mod_pat_list(xs, env, pvars, kstk):
    if (xs is None):
        return xal_mod_pat_cont(cons(True, None), pvars, env, kstk)
    else:
        return xal_mod_pat_eval(head(xs), None, env, pvars, cons([1, None, tail(xs)], kstk))

# CPS continuation reassembling rewritten `match` patterns and threading collected pattern variables.
def xal_mod_pat_cont(res, pvars, env, kstk):
    if (head(res) is None):
        return res
    elif (kstk is None):
        return cons(True, cons(tail(res), pvars))
    else:
        fr = head(kstk)
        rem = tail(kstk)
        tag = al_at(fr, 0)
        if al_num_eq(tag, 0):
            return xal_mod_pat_cont(cons(True, cons(al_at(fr, 1), tail(res))), pvars, env, rem)
        else:
            ndone = cons(tail(res), al_at(fr, 1))
            todo = al_at(fr, 2)
            if (todo is None):
                return xal_mod_pat_cont(cons(True, reverse(ndone)), pvars, env, rem)
            else:
                return xal_mod_pat_eval(head(todo), None, env, pvars, cons([1, ndone, tail(todo)], rem))

# Rewrites any type annotation on a `let`/`let*` binding LHS `(x ty)` without qualifying the bound variable name.
def xal_mod_rw_bnd_pair(b, tpset, env):
    if (not pairp(b)):
        return cons(True, b)
    else:
        lhs = head(b)
        if (pairp(lhs) and
            al_truthy(xal_proper_list_p(lhs)) and
            pairp(tail(lhs)) and
            (tail(tail(lhs)) is None)):
            return xal_let_ok((tr(xal_mod_rw_type(head(tail(lhs)), tpset, env)))(), cons(True, [head(lhs), tr]))
        else:
            return cons(True, lhs)

# Extracts the lowercased bound variable name from a bare or typed `let` binding LHS.
def xal_mod_bnd_var_name(lhs):
    s = (head(lhs) if pairp(lhs) else lhs)
    if (symbolp(s) and (not (s is None)) and (not al_eq(s, True))):
        return string_downcase(str(s))
    else:
        return None

# Adds all variable names from a parallel `let` binding list into the lexical-shadowing map.
def xal_mod_add_bnds_lex(bnds, lex):
    if (bnds is None):
        return lex
    else:
        b = head(bnds)
        vn = (xal_mod_bnd_var_name(head(b)) if pairp(b) else None)
        return xal_mod_add_bnds_lex(tail(bnds), (lex if (vn is None) else map_put(lex, vn, True)))

# Rewrites parameter type annotations and refinement predicates in a function or lambda parameter list.
def xal_mod_rw_params_loop(ps, lex, env, acc):
    if (ps is None):
        return cons(True, cons(reverse(acc), lex))
    elif (not pairp(ps)):
        return cons(None, "Module error: malformed parameter list")
    else:
        p = head(ps)
        if symbolp(p):
            return xal_mod_rw_params_loop(tail(ps), lex, env, cons(p, acc))
        elif (pairp(p) and al_truthy(xal_proper_list_p(p)) and al_num_eq(xal_proper_list_len(p), 2)):
            return xal_let_ok((tr(xal_mod_rw_type(head(tail(p)), None, env)))(), xal_mod_rw_params_loop(tail(ps), lex, env, cons([head(p), tr], acc)))
        elif (pairp(p) and al_truthy(xal_proper_list_p(p)) and al_num_eq(xal_proper_list_len(p), 3)):
            return xal_let_ok((tr(xal_mod_rw_type(head(tail(p)), None, env)))(pr(xal_mod_rw_expr_eval(nth(2, p), lex, env, None))), xal_mod_rw_params_loop(tail(ps), lex, env, cons([head(p), tr, pr], acc)))
        else:
            return xal_mod_rw_params_loop(tail(ps), lex, env, cons(p, acc))

# Extends lexical scope with parameter names before rewriting their type annotations and refinement clauses.
def xal_mod_rw_params(ps, lex, env):
    nlex = (xal_mod_sym_list_to_str_map(ps, ({} if (lex is None) else lex)) if al_truthy(xal_proper_list_p(ps)) else ({} if (lex is None) else lex))
    return xal_mod_rw_params_loop(ps, nlex, env, None)

# Tail-recursive expression rewriter: returns (cons t new-expr) or (cons nil err)
# CPS helper rewriting a list of expressions under a shared lexical environment.
def xal_mod_rw_expr_list(xs, lex, env, kstk):
    if (xs is None):
        return xal_mod_rw_expr_cont(cons(True, None), lex, env, kstk)
    else:
        return xal_mod_rw_expr_eval(head(xs), lex, env, cons([0, None, tail(xs), lex], kstk))

# CPS helper rewriting each `cond` clause's test and body expressions in sequence.
def xal_mod_rw_cond_step(cls, ndone, lex, env, kstk):
    if (cls is None):
        return xal_mod_rw_expr_cont(cons(True, reverse(ndone)), lex, env, kstk)
    else:
        cl0 = head(cls)
        if (pairp(cl0) and al_truthy(xal_proper_list_p(cl0))):
            return xal_mod_rw_expr_list(cl0, lex, env, cons([5, ndone, tail(cls), lex], kstk))
        else:
            return cons(None, "Module error: malformed cond clause")

# CPS helper rewriting `case` clause bodies while leaving quoted datum key lists untouched.
def xal_mod_rw_case_step(cls, ndone, lex, env, kstk):
    if (cls is None):
        return xal_mod_rw_expr_cont(cons(True, reverse(ndone)), lex, env, kstk)
    else:
        cl0 = head(cls)
        if (pairp(cl0) and al_truthy(xal_proper_list_p(cl0))):
            return xal_mod_rw_expr_list(tail(cl0), lex, env, cons([7, ndone, tail(cls), head(cl0), lex], kstk))
        else:
            return cons(None, "Module error: malformed case clause")

# CPS helper rewriting `match` arm patterns, optional `:when` guards, and bodies under pattern-extended lexical scope.
def xal_mod_rw_match_step(cls, ndone, lex, env, kstk):
    if (cls is None):
        return xal_mod_rw_expr_cont(cons(True, reverse(ndone)), lex, env, kstk)
    else:
        cl0 = head(cls)
        sr = xal_split_match_clause(cl0)
        if (al_at(sr, 0) is None):
            return cons(None, "Module error: malformed match clause")
        else:
            pat = al_at(sr, 1)
            hasg = al_at(sr, 2)
            guard = al_at(sr, 3)
            body = al_at(sr, 4)
            return xal_let_ok((pr(xal_mod_pat_eval(pat, None, env, ({} if (lex is None) else lex), None)))(), (
                lambda npat:
                    (
                        lambda clex:
                            (
                                xal_mod_rw_expr_eval(guard, clex, env, cons([9, ndone, tail(cls), npat, body, clex, lex], kstk))
                                if al_truthy(hasg)
                                else xal_mod_rw_expr_list(body, clex, env, cons([8, ndone, tail(cls), npat, None, None, lex], kstk))
                            )
                    )(tail(pr))
            )(head(pr)))

# CPS expression rewriter qualifying module/imported references while respecting lexical shadowing and special forms.
def xal_mod_rw_expr_eval(expr, lex, env, kstk):
    if vecp(expr):
        return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
    elif (not pairp(expr)):
        if symbolp(expr):
            return xal_mod_rw_expr_cont(xal_mod_rw_sym(expr, lex, None, env), lex, env, kstk)
        else:
            return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
    elif (not al_truthy(xal_proper_list_p(expr))):
        return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
    else:
        hd = head(expr)
        args = tail(expr)
        if ((not symbolp(hd)) or (hd is None) or al_eq(hd, True)):
            return xal_mod_rw_expr_list(expr, lex, env, kstk)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
            elif al_equal(hn, "module"):
                return cons(None, "Module error: module must be at top level")
            elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
                if ((not pairp(args)) or (not al_truthy(xal_proper_list_p(head(args))))):
                    return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                else:
                    bnds = head(args)
                    body = tail(args)
                    if (bnds is None):
                        return xal_mod_rw_expr_list(body, lex, env, cons([1, [hd, None]], kstk))
                    else:
                        b0 = head(bnds)
                        if (not (pairp(b0) and al_truthy(xal_proper_list_p(b0)) and al_num_eq(xal_proper_list_len(b0), 2))):
                            return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                        else:
                            return xal_let_ok((lr(xal_mod_rw_bnd_pair(b0, None, env)))(), xal_mod_rw_expr_eval(head(tail(b0)), lex, env, cons([2, hd, None, tail(bnds), body, lr, lex, al_equal(hn, "let*"), lex], kstk)))
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((not pairp(args)) or (not pairp(tail(args))) or (not al_truthy(xal_proper_list_p(head(args))))):
                    return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                else:
                    nlex = xal_mod_sym_list_to_str_map(head(args), ({} if (lex is None) else lex))
                    return xal_mod_rw_expr_eval(head(tail(args)), lex, env, cons([3, hd, head(args), tail(tail(args)), nlex], kstk))
            elif al_equal(hn, "lambda"):
                if (not pairp(args)):
                    return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                else:
                    return xal_let_ok((pr(xal_mod_rw_params(head(args), lex, env)))(), (
                        lambda nparams, nlex:
                            xal_mod_rw_expr_list(tail(args), nlex, env, cons([1, [hd, nparams]], kstk))
                    )(head(pr), tail(pr)))
            elif al_equal(hn, "case"):
                if (not pairp(args)):
                    return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                else:
                    return xal_mod_rw_expr_eval(head(args), lex, env, cons([4, hd, tail(args), lex], kstk))
            elif al_equal(hn, "cond"):
                return xal_mod_rw_cond_step(args, None, lex, env, cons([1, [hd]], kstk))
            elif al_equal(hn, "match"):
                if (not pairp(args)):
                    return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                else:
                    return xal_mod_rw_expr_eval(head(args), lex, env, cons([6, hd, tail(args), lex], kstk))
            elif (al_equal(hn, "if") or
                al_equal(hn, "and") or
                al_equal(hn, "or") or
                al_equal(hn, "progn") or
                al_equal(hn, "while") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "values") or
                al_equal(hn, "future") or
                al_equal(hn, "->>")):
                return xal_mod_rw_expr_list(args, lex, env, cons([1, [hd]], kstk))
            elif (al_equal(hn, "setq") or al_equal(hn, "defvar")):
                if (not pairp(args)):
                    return xal_mod_rw_expr_cont(cons(True, expr), lex, env, kstk)
                else:
                    return xal_let_ok((vr(xal_mod_rw_sym(head(args), lex, None, env)))(), xal_mod_rw_expr_list(tail(args), lex, env, cons([1, [hd, vr]], kstk)))
            else:
                return xal_let_ok((hr(xal_mod_rw_sym(hd, lex, None, env)))(), xal_mod_rw_expr_list(args, lex, env, cons([1, [hr]], kstk)))

# CPS continuation machine reassembling rewritten expressions across list, `let`/`let*`, `bind`, `case`, `cond`, and `match` frames.
def xal_mod_rw_expr_cont(res, lex, env, kstk):
    if (head(res) is None):
        return res
    elif (kstk is None):
        return res
    else:
        val = tail(res)
        fr = head(kstk)
        rem = tail(kstk)
        kind = al_at(fr, 0)
        __xar_case_k = kind
        if al_equal(__xar_case_k, 0):
            ndone = cons(val, al_at(fr, 1))
            todo = al_at(fr, 2)
            clex = al_at(fr, 3)
            if (todo is None):
                return xal_mod_rw_expr_cont(cons(True, reverse(ndone)), lex, env, rem)
            else:
                return xal_mod_rw_expr_eval(head(todo), clex, env, cons([0, ndone, tail(todo), clex], rem))
        elif al_equal(__xar_case_k, 1):
            return xal_mod_rw_expr_cont(cons(True, xal_append_fast(al_at(fr, 1), val)), lex, env, rem)
        elif al_equal(__xar_case_k, 2):
            hd = al_at(fr, 1)
            ndone = cons([al_at(fr, 5), val], al_at(fr, 2))
            btodo = al_at(fr, 3)
            body = al_at(fr, 4)
            curlex = al_at(fr, 6)
            isstar = al_at(fr, 7)
            baselex = al_at(fr, 8)
            vn = xal_mod_bnd_var_name(al_at(fr, 5))
            nextlex = (
                map_put(({} if (curlex is None) else curlex), vn, True)
                if (al_truthy(isstar) and (not (vn is None)))
                else curlex
            )
            if (btodo is None):
                rbnds = reverse(ndone)
                flex = (
                    nextlex
                    if al_truthy(isstar)
                    else xal_mod_add_bnds_lex(rbnds, ({} if (baselex is None) else baselex))
                )
                return xal_mod_rw_expr_list(body, flex, env, cons([1, [hd, rbnds]], rem))
            else:
                bn = head(btodo)
                if (not (pairp(bn) and al_truthy(xal_proper_list_p(bn)) and al_num_eq(xal_proper_list_len(bn), 2))):
                    return cons(None, "Module error: malformed let/let* binding")
                else:
                    return xal_let_ok((lr(xal_mod_rw_bnd_pair(bn, None, env)))(), xal_mod_rw_expr_eval(head(tail(bn)), nextlex, env, cons([2, hd, ndone, tail(btodo), body, lr, nextlex, isstar, baselex], rem)))
        elif al_equal(__xar_case_k, 3):
            return xal_mod_rw_expr_list(al_at(fr, 3), al_at(fr, 4), env, cons([1, [al_at(fr, 1), al_at(fr, 2), val]], rem))
        elif al_equal(__xar_case_k, 4):
            return xal_mod_rw_case_step(al_at(fr, 2), None, al_at(fr, 3), env, cons([1, [al_at(fr, 1), val]], rem))
        elif al_equal(__xar_case_k, 5):
            return xal_mod_rw_cond_step(al_at(fr, 2), cons(val, al_at(fr, 1)), al_at(fr, 3), env, rem)
        elif al_equal(__xar_case_k, 6):
            return xal_mod_rw_match_step(al_at(fr, 2), None, al_at(fr, 3), env, cons([1, [al_at(fr, 1), val]], rem))
        elif al_equal(__xar_case_k, 7):
            ncl = cons(al_at(fr, 3), val)
            return xal_mod_rw_case_step(al_at(fr, 2), cons(ncl, al_at(fr, 1)), al_at(fr, 4), env, rem)
        elif al_equal(__xar_case_k, 8):
            npat = al_at(fr, 3)
            hasg = al_at(fr, 4)
            gval = al_at(fr, 5)
            ncl = (cons(npat, cons(sym(":when"), cons(gval, val))) if al_truthy(hasg) else cons(npat, val))
            return xal_mod_rw_match_step(al_at(fr, 2), cons(ncl, al_at(fr, 1)), al_at(fr, 6), env, rem)
        elif al_equal(__xar_case_k, 9):
            return xal_mod_rw_expr_list(al_at(fr, 4), al_at(fr, 5), env, cons([8, al_at(fr, 1), al_at(fr, 2), al_at(fr, 3), True, val, al_at(fr, 6)], rem))
        else:
            return xal_mod_rw_expr_cont(cons(True, vec(*val)), lex, env, rem)

# Entry point rewriting all module-qualified and imported references inside a single expression.
def xal_mod_rw_expr(expr, lex, env):
    return xal_mod_rw_expr_eval(expr, lex, env, None)

# Rewrites a list of top-level or contract expressions sequentially under a lexical environment.
def xal_mod_rw_exprs_loop(xs, lex, env, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        return xal_let_ok((er(xal_mod_rw_expr(head(xs), lex, env)))(), xal_mod_rw_exprs_loop(tail(xs), lex, env, cons(er, acc)))

# Decides whether a 2-element module return spec `(t0 p0)` is a return refinement `(ty pred)` vs a compound type.
def xal_mod_ret_is_refinement_p(rawret, env):
    t0 = head(rawret)
    p0 = head(tail(rawret))
    tpset = al_at(env, 7)
    res_is_tp = (al_bool((not (tpset is None))) and al_bool(("result" in tpset)))
    if (al_eq(p0, sym("result")) and
        (not al_truthy(res_is_tp)) and
        (not al_truthy(xal_mod_type_expr_p_with(p0, env, None, True)))):
        return True
    elif (not pairp(p0)):
        return None
    elif symbolp(t0):
        ts = string_downcase(str(t0))
        mres = (xal_ret_mentions_result_p(p0) if (not al_truthy(res_is_tp)) else None)
        if (al_equal(ts, "values") or
            al_equal(ts, "fn") or
            al_equal(ts, "function") or
            al_equal(ts, "struct")):
            return None
        elif (al_equal(ts, "list") or
            al_equal(ts, "vec") or
            al_equal(ts, "pvec") or
            al_equal(ts, "!vec") or
            al_equal(ts, "map") or
            al_equal(ts, "!map") or
            al_equal(ts, "pair")):
            return (mres if al_truthy(mres) else xal_ret_pred_head_p(p0))
        else:
            ar = xal_mod_type_arity_sym(t0, env)
            if ((not (ar is None)) and (ar > 0)):
                if (al_num_eq(ar, 1) and
                    (not al_truthy(mres)) and
                    al_truthy(xal_mod_type_expr_p_with(p0, env, None, True))):
                    return None
                elif al_truthy(mres):
                    return True
                else:
                    return None
            else:
                return True
    else:
        return True

# Rewrites a function's return type and optional `(ty pred)` refinement predicate (with `result` in lexical scope).
def xal_mod_rw_ret_sig(rawret, lex, env):
    if (pairp(rawret) and
        al_truthy(xal_proper_list_p(rawret)) and
        al_num_eq(xal_proper_list_len(rawret), 2) and
        al_truthy(xal_mod_ret_is_refinement_p(rawret, env))):
        t0 = head(rawret)
        p0 = head(tail(rawret))
        return xal_let_ok((tr(xal_mod_rw_type(t0, None, env)))(), (
            lambda elex:
                xal_let_ok((pr(xal_mod_rw_expr(p0, elex, env)))(), cons(True, [tr, pr]))
        )(map_put(({} if (lex is None) else lex), "result", True)))
    else:
        return xal_mod_rw_type(rawret, None, env)

# Splits the tail of a `def`/`defun` after parameters into optional `-> ret`, optional `!cap`, and body forms.
def xal_mod_split_defun_sig(rest):
    hasret = (
        (
            (pairp(tail(rest)) and pairp(tail(tail(rest))))
            if al_truthy(xal_arrow_sym_p(head(rest)))
            else None
        )
        if pairp(rest)
        else None
    )
    rawret = (head(tail(rest)) if al_truthy(hasret) else None)
    afterret = (tail(tail(rest)) if al_truthy(hasret) else rest)
    hascap = (
        (xal_cap_form_p(head(afterret)) if pairp(tail(afterret)) else None)
        if pairp(afterret)
        else None
    )
    rawcap = (head(afterret) if al_truthy(hascap) else None)
    bforms = (tail(afterret) if al_truthy(hascap) else afterret)
    return [hasret, rawret, hascap, rawcap, bforms]

# Rewrites leading `requires`/`ensures`/`decreases` clauses (adding `result` for `ensures`) followed by body expressions.
def xal_mod_rw_contracts_body(xs, lex, env, acc):
    if (xs is None):
        return cons(True, reverse(acc))
    else:
        f = head(xs)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "ensures"):
                elex = map_put(({} if (lex is None) else lex), "result", True)
                return xal_let_ok((er(xal_mod_rw_exprs_loop(tail(f), elex, env, None)))(), xal_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), er), acc)))
            elif (al_equal(hn, "requires") or al_equal(hn, "decreases")):
                return xal_let_ok((er(xal_mod_rw_exprs_loop(tail(f), lex, env, None)))(), xal_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), er), acc)))
            else:
                return xal_let_ok((er(xal_mod_rw_exprs_loop(xs, lex, env, None)))(), cons(True, xal_append_fast(reverse(acc), er)))
        else:
            return xal_let_ok((er(xal_mod_rw_exprs_loop(xs, lex, env, None)))(), cons(True, xal_append_fast(reverse(acc), er)))

# Rewrites field type annotations inside a `struct` or `data` variant definition under its generic type parameters.
def xal_mod_rw_struct_fields(fields, tpset, env, acc):
    if (fields is None):
        return cons(True, reverse(acc))
    else:
        sp = head(fields)
        if (pairp(sp) and pairp(tail(sp))):
            return xal_let_ok((tr(xal_mod_rw_type(head(tail(sp)), tpset, env)))(), xal_mod_rw_struct_fields(tail(fields), tpset, env, cons([head(sp), tr], acc)))
        else:
            return xal_mod_rw_struct_fields(tail(fields), tpset, env, cons(sp, acc))

# Qualifies every variant constructor name of a module `data` declaration and rewrites its field types.
def xal_mod_rw_data_vars(vars, curmod, tpset, env, acc):
    if (vars is None):
        return cons(True, reverse(acc))
    else:
        v = head(vars)
        if symbolp(v):
            nv = (v if (curmod is None) else string_to_symbol((curmod + "/" + string_downcase(str(v)))))
            return xal_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(nv, acc))
        elif pairp(v):
            vn = string_downcase(str(head(v)))
            nv = (head(v) if (curmod is None) else string_to_symbol((curmod + "/" + vn)))
            return xal_let_ok((fr(xal_mod_rw_struct_fields(tail(v), tpset, env, None)))(), xal_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(cons(nv, fr), acc)))
        else:
            return xal_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(v, acc))

# Qualifies a `struct` or `data` header type name with `curmod/` while preserving generic type parameters.
def xal_mod_rw_top_hdr(hdr, curmod):
    if (curmod is None):
        return hdr
    elif symbolp(hdr):
        return string_to_symbol((curmod + "/" + string_downcase(str(hdr))))
    else:
        return cons(string_to_symbol((curmod + "/" + string_downcase(str(head(hdr))))), tail(hdr))

# Qualifies a module `def`/`defun` name (preserving explicit type parameters) and rewrites its parameters, return signature, contracts, and body.
def xal_mod_rw_def_form(f, env):
    if ((not al_truthy(xal_proper_list_p(f))) or (xal_proper_list_len(f) < 4)):
        return cons(True, f)
    else:
        return xal_let_ok(hr(xal_parse_defun_header_checked(head(tail(f))))(), (
            lambda curmod:
                (
                    lambda fnm:
                        (
                            lambda tparams:
                                (
                                    lambda nfnm:
                                        (
                                            lambda nhdr:
                                                (
                                                    lambda tpset:
                                                        (
                                                            lambda env2:
                                                                xal_let_ok((pr(xal_mod_rw_params(nth(2, f), None, env2)))(), (
                                                                    lambda nparams:
                                                                        (
                                                                            lambda lex0:
                                                                                (
                                                                                    lambda sig:
                                                                                        (
                                                                                            lambda hasret:
                                                                                                xal_let_ok((rr((xal_mod_rw_ret_sig(al_at(sig, 1), lex0, env2) if al_truthy(hasret) else cons(True, None))))(), (
                                                                                                    lambda hascap:
                                                                                                        (
                                                                                                            lambda rawcap:
                                                                                                                xal_let_ok((br(xal_mod_rw_contracts_body(al_at(sig, 4), lex0, env2, None)))(), (
                                                                                                                    lambda withcap:
                                                                                                                        (
                                                                                                                            lambda nrest:
                                                                                                                                cons(True, cons(head(f), cons(nhdr, cons(nparams, nrest))))
                                                                                                                        )((cons(sym("->"), cons(rr, withcap)) if al_truthy(hasret) else withcap))
                                                                                                                )((cons(rawcap, br) if al_truthy(hascap) else br)))
                                                                                                        )(al_at(sig, 3))
                                                                                                )(al_at(sig, 2)))
                                                                                        )(al_at(sig, 0))
                                                                                )(xal_mod_split_defun_sig(tail(tail(tail(f)))))
                                                                        )(tail(pr))
                                                                )(head(pr)))
                                                        )((
                                                                env
                                                                if (tpset is None)
                                                                else [
                                                                    al_at(env, 0),
                                                                    al_at(env, 1),
                                                                    al_at(env, 2),
                                                                    al_at(env, 3),
                                                                    al_at(env, 4),
                                                                    al_at(env, 5),
                                                                    al_at(env, 6),
                                                                    tpset,
                                                                    al_at(env, 8)
                                                                ]
                                                            ))
                                                )((None if (tparams is None) else xal_mod_str_list_to_map(tparams, {})))
                                        )((nfnm if (tparams is None) else cons(nfnm, tparams)))
                                )((fnm if (curmod is None) else string_to_symbol((curmod + "/" + string_downcase(str(fnm))))))
                        )(tail(hr))
                )(head(hr))
        )(al_at(env, 0)))

# Qualifies a module `law`/`bidi-law`/`verify-theorem` name and rewrites its LHS/RHS under its quantified vars.
def xal_mod_rw_law_form(f, env):
    if (not al_truthy(xal_law_form_valid_p(f))):
        return xal_malformed_law(f)
    else:
        curmod = al_at(env, 0)
        lnm = head(tail(f))
        nlnm = (lnm if (curmod is None) else string_to_symbol((curmod + "/" + string_downcase(str(lnm)))))
        vars = nth(2, f)
        lex = xal_mod_sym_list_to_str_map(vars, {})
        return xal_let_ok((lr(xal_mod_rw_expr(nth(3, f), lex, env)))(rr(xal_mod_rw_expr(nth(4, f), lex, env))), cons(True, [head(f), nlnm, vars, lr, rr]))

# Flattens `(module ...)` blocks and `(import ...)` forms into qualified top-level forms matching compiler semantics.
def xal_mod_rw_top_list(forms, env, stk, acc):
    if (forms is None):
        if (stk is None):
            return cons(True, reverse(acc))
        else:
            top = head(stk)
            return xal_mod_rw_top_list(tail(top), head(top), tail(stk), acc)
    else:
        f = head(forms)
        curmod = al_at(env, 0)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                mname = string_downcase(str(head(tail(f))))
                mrec = (al_at(env, 6)).get(mname)
                menv = [mname, al_at(mrec, 1), al_at(mrec, 2), al_at(mrec, 3), {}, {}, al_at(env, 6), None, al_at(env, 8)]
                return xal_mod_rw_top_list(tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc)
            elif al_equal(hn, "import"):
                return xal_let_ok((ir(xal_mod_process_import(f, curmod, al_at(env, 1), al_at(env, 4), al_at(env, 5), al_at(env, 6))))(), (
                    lambda nenv:
                        xal_mod_rw_top_list(tail(forms), nenv, stk, acc)
                )([
                        curmod,
                        al_at(env, 1),
                        al_at(env, 2),
                        al_at(env, 3),
                        head(ir),
                        tail(ir),
                        al_at(env, 6),
                        None,
                        al_at(env, 8)
                    ]))
            elif al_equal(hn, "export"):
                if (curmod is None):
                    return xal_mod_rw_top_list(tail(forms), env, stk, cons(f, acc))
                else:
                    return xal_mod_rw_top_list(tail(forms), env, stk, acc)
            elif al_equal(hn, "type"):
                if (not (al_truthy(xal_proper_list_p(f)) and al_num_eq(xal_proper_list_len(f), 3))):
                    return cons(None, "Type error: malformed type alias")
                else:
                    return xal_let_ok(hr(xal_parse_type_alias_header_checked(head(tail(f))))(), (
                        lambda tpset:
                            (
                                lambda nhdr:
                                    xal_let_ok((tr(xal_mod_rw_type(nth(2, f), tpset, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons([sym("type"), nhdr, tr], acc)))
                            )(xal_mod_rw_top_hdr(head(tail(f)), curmod))
                    )(xal_mod_str_list_to_map(tail(hr), {})))
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                return xal_let_ok((dr(xal_mod_rw_def_form(f, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(dr, acc)))
            elif (al_equal(hn, "law") or al_equal(hn, "bidi-law") or al_equal(hn, "verify-theorem")):
                return xal_let_ok((lr(xal_mod_rw_law_form(f, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(lr, acc)))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hdr = (xal_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
                if (hdr is None):
                    return cons(None, "Module error: invalid struct definition")
                else:
                    tpset = xal_mod_str_list_to_map(tail(hdr), {})
                    all_tm = xal_mod_all_types_env(env)
                    sym_tm = xal_mod_to_sym_tmap(map_keys(all_tm), all_tm, {})
                    fields = xal_defstruct_raw_fields_with(tail(tail(f)), sym_tm, tail(hdr))
                    nhdr = xal_mod_rw_top_hdr(head(tail(f)), curmod)
                    return xal_let_ok((fr(xal_mod_rw_struct_fields(fields, tpset, env, None)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(cons(head(f), cons(nhdr, fr)), acc)))
            elif al_equal(hn, "data"):
                hdr = (xal_parse_type_header(head(tail(f))) if pairp(tail(f)) else None)
                if (hdr is None):
                    return cons(None, "Module error: invalid data definition")
                else:
                    tpset = xal_mod_str_list_to_map(tail(hdr), {})
                    nhdr = xal_mod_rw_top_hdr(head(tail(f)), curmod)
                    return xal_let_ok((vr(xal_mod_rw_data_vars(tail(tail(f)), curmod, tpset, env, None)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, vr)), acc)))
            elif al_equal(hn, "defvar"):
                if (not al_num_eq(xal_proper_list_len(f), 3)):
                    return xal_mod_rw_top_list(tail(forms), env, stk, cons(f, acc))
                else:
                    nv = (
                        head(tail(f))
                        if (curmod is None)
                        else string_to_symbol((curmod + "/" + string_downcase(str(head(tail(f))))))
                    )
                    return xal_let_ok((rr(xal_mod_rw_expr(nth(2, f), None, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons([head(f), nv, rr], acc)))
            else:
                return xal_let_ok((er(xal_mod_rw_expr(f, None, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(er, acc)))
        else:
            return xal_let_ok((er(xal_mod_rw_expr(f, None, env)))(), xal_mod_rw_top_list(tail(forms), env, stk, cons(er, acc)))

# Top-level module flattener: collects modules, checks import cycles, validates exports, and rewrites all forms.
def xal_expand_modules(forms):
    if (not al_truthy(xal_mod_has_forms_p(forms))):
        return cons(True, forms)
    else:
        top_sym_tmap = xal_mod_collect_body_tnames(forms, {})
        return xal_let_ok((col(xal_mod_collect_loop(forms, top_sym_tmap, {}, None, {}, {}, {})))(_cyc(xal_mod_check_cycles(al_at(col, 1), al_at(col, 0)))), (
            lambda env0:
                xal_mod_rw_top_list(forms, env0, None, None)
        )([None, al_at(col, 2), al_at(col, 3), al_at(col, 4), {}, {}, al_at(col, 0), None, al_at(col, 3)]))

# Rejects special forms and declarations from being used as thread-last (`->>`) pipeline steps.
def xal_thread_bad_head_p(hn):
    return (
        al_equal(hn, "quote") or
        (
            al_equal(hn, "__xa_vec_lit") or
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
                                                                                                    al_equal(hn, "type") or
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
                                                                                                                                                                    (al_equal(hn, "defmacro") or (al_equal(hn, "nil") or al_equal(hn, "t")))
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Fast scan checking whether any form in the program mentions the `->>` threading macro.
def xal_has_thread_loop(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if al_eq(e, sym("->>")):
            return True
        elif pairp(e):
            return xal_has_thread_loop(cons(head(e), cons(tail(e), rem)))
        else:
            return xal_has_thread_loop(rem)

# Collects every symbol appearing in the program so fresh `->>` temp bindings (`__th_N`) cannot capture user vars.
def xal_thread_used_loop(stk, used):
    if (stk is None):
        return used
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            return xal_thread_used_loop(rem, map_put(used, string_downcase(str(e)), True))
        elif pairp(e):
            return xal_thread_used_loop(cons(head(e), cons(tail(e), rem)), used)
        else:
            return xal_thread_used_loop(rem, used)

# Allocates the next hygienic `__th_N` temporary symbol not present in the program's used-symbol set.
def xal_thread_fresh(n, used):
    nm = ("__th_" + str(n))
    if (nm in used):
        return xal_thread_fresh(al_wrap((n + 1)), used)
    else:
        return (string_to_symbol(nm), al_wrap((n + 1)), map_put(used, nm, True))

# Appends the threaded temporary symbol as the last argument of one `->>` step (bare fn or call list).
def xal_thread_apply_step(st, tsym):
    if symbolp(st):
        if ((st is None) or al_eq(st, True) or al_truthy(xal_thread_bad_head_p(string_downcase(str(st))))):
            return cons(None, ("Invalid ->> step: " + format_sexp(st)))
        else:
            return cons(True, [st, tsym])
    elif (pairp(st) and al_truthy(xal_proper_list_p(st))):
        shd = head(st)
        if (pairp(shd) or
            (symbolp(shd) and
                (not (shd is None)) and
                (not al_eq(shd, True)) and
                (not al_truthy(xal_thread_bad_head_p(string_downcase(str(shd))))))):
            return cons(True, append(st, [tsym]))
        else:
            return cons(None, ("Invalid ->> step: " + format_sexp(st)))
    else:
        return cons(None, ("Invalid ->> step: " + format_sexp(st)))

# Lowers a multi-step `->>` pipeline into a hygienic `let*` chain matching the compiler's `->>` expansion.
def xal_thread_build_letstar(steps, prev_sym, n, used, acc):
    ar = xal_thread_apply_step(head(steps), prev_sym)
    if (head(ar) is None):
        return (None, tail(ar), n, used)
    elif (tail(steps) is None):
        return (True, [sym("let*"), reverse(acc), tail(ar)], n, used)
    else:
        nsym, n1, u1 = xal_thread_fresh(n, used)
        return xal_thread_build_letstar(tail(steps), nsym, n1, u1, cons([nsym, tail(ar)], acc))

# Expands `->>` forms across a list of argument or body expressions while threading the hygiene counter.
def xal_thread_expand_list(xs, n, used, acc):
    if (xs is None):
        return (True, reverse(acc), n, used)
    else:
        ok, v, n1, u1 = xal_thread_expand_expr(head(xs), n, used)
        if (ok is None):
            return (None, v, n1, u1)
        else:
            return xal_thread_expand_list(tail(xs), n1, u1, cons(v, acc))

# Expands `->>` forms inside `let`/`let*`/`par-let` initializer expressions.
def xal_thread_expand_bnds(bnds, n, used, acc):
    if (bnds is None):
        return (True, reverse(acc), n, used)
    else:
        b = head(bnds)
        if (pairp(b) and al_truthy(xal_proper_list_p(b)) and al_num_eq(xal_proper_list_len(b), 2)):
            ok, rv, n1, u1 = xal_thread_expand_expr(head(tail(b)), n, used)
            if (ok is None):
                return (None, rv, n1, u1)
            else:
                return xal_thread_expand_bnds(tail(bnds), n1, u1, cons([head(b), rv], acc))
        else:
            return xal_thread_expand_bnds(tail(bnds), n, used, cons(b, acc))

# Expands `->>` forms across all test and body expressions of `cond` clauses.
def xal_thread_expand_cond(cls, n, used, acc):
    if (cls is None):
        return (True, reverse(acc), n, used)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xal_proper_list_p(cl))):
            ok, cl2, n1, u1 = xal_thread_expand_list(cl, n, used, None)
            if (ok is None):
                return (None, cl2, n1, u1)
            else:
                return xal_thread_expand_cond(tail(cls), n1, u1, cons(cl2, acc))
        else:
            return xal_thread_expand_cond(tail(cls), n, used, cons(cl, acc))

# Expands `->>` forms inside `case` clause bodies without altering datum key lists.
def xal_thread_expand_case(cls, n, used, acc):
    if (cls is None):
        return (True, reverse(acc), n, used)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xal_proper_list_p(cl))):
            ok, b2, n1, u1 = xal_thread_expand_list(tail(cl), n, used, None)
            if (ok is None):
                return (None, b2, n1, u1)
            else:
                return xal_thread_expand_case(tail(cls), n1, u1, cons(cons(head(cl), b2), acc))
        else:
            return xal_thread_expand_case(tail(cls), n, used, cons(cl, acc))

# Expands `->>` forms inside `match` `:when` guards and arm bodies while leaving patterns intact.
def xal_thread_expand_match(cls, n, used, acc):
    if (cls is None):
        return (True, reverse(acc), n, used)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xal_proper_list_p(cl)) and pairp(tail(cl))):
            pat = head(cl)
            rest = tail(cl)
            if (symbolp(head(rest)) and
                al_equal(string_downcase(str(head(rest))), ":when") and
                pairp(tail(rest)) and
                pairp(tail(tail(rest)))):
                ok, g2, n1, u1 = xal_thread_expand_expr(head(tail(rest)), n, used)
                if (ok is None):
                    return (None, g2, n1, u1)
                else:
                    ok2, b2, n2, u2 = xal_thread_expand_list(tail(tail(rest)), n1, u1, None)
                    if (ok2 is None):
                        return (None, b2, n2, u2)
                    else:
                        return xal_thread_expand_match(tail(cls), n2, u2, cons(cons(pat, cons(head(rest), cons(g2, b2))), acc))
            else:
                ok, b2, n1, u1 = xal_thread_expand_list(rest, n, used, None)
                if (ok is None):
                    return (None, b2, n1, u1)
                else:
                    return xal_thread_expand_match(tail(cls), n1, u1, cons(cons(pat, b2), acc))
        else:
            return xal_thread_expand_match(tail(cls), n, used, cons(cl, acc))

# Recursively expands every `->>` expression into hygienic `let*` chains while skipping quoted datums.
def xal_thread_expand_expr(expr, n, used):
    if (not pairp(expr)):
        return (True, expr, n, used)
    elif (not al_truthy(xal_proper_list_p(expr))):
        if (symbolp(head(expr)) and al_equal(string_downcase(str(head(expr))), "->>")):
            return (None, "Malformed ->>: improper argument list", n, used)
        else:
            return (True, expr, n, used)
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xal_thread_expand_list(expr, n, used, None)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return (True, expr, n, used)
            elif al_equal(hn, "->>"):
                if (args is None):
                    return (None, "Syntax error: ->> requires at least 1 argument", n, used)
                elif (tail(args) is None):
                    return xal_thread_expand_expr(head(args), n, used)
                else:
                    tsym, n1, u1 = xal_thread_fresh(n, used)
                    ok, built, n2, u2 = xal_thread_build_letstar(tail(args), tsym, n1, u1, [[tsym, head(args)]])
                    if (ok is None):
                        return (None, built, n2, u2)
                    else:
                        return xal_thread_expand_expr(built, n2, u2)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                pairp(args) and
                al_truthy(xal_proper_list_p(head(args)))):
                ok, b2, n1, u1 = xal_thread_expand_bnds(head(args), n, used, None)
                if (ok is None):
                    return (None, b2, n1, u1)
                else:
                    ok2, bd2, n2, u2 = xal_thread_expand_list(tail(args), n1, u1, None)
                    if (ok2 is None):
                        return (None, bd2, n2, u2)
                    else:
                        return (True, cons(hd, cons(b2, bd2)), n2, u2)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and pairp(args) and pairp(tail(args))):
                ok, p2, n1, u1 = xal_thread_expand_expr(head(tail(args)), n, used)
                if (ok is None):
                    return (None, p2, n1, u1)
                else:
                    ok2, bd2, n2, u2 = xal_thread_expand_list(tail(tail(args)), n1, u1, None)
                    if (ok2 is None):
                        return (None, bd2, n2, u2)
                    else:
                        return (True, cons(hd, cons(head(args), cons(p2, bd2))), n2, u2)
            elif (al_equal(hn, "lambda") and pairp(args)):
                ok, bd2, n1, u1 = xal_thread_expand_list(tail(args), n, used, None)
                if (ok is None):
                    return (None, bd2, n1, u1)
                else:
                    return (True, cons(hd, cons(head(args), bd2)), n1, u1)
            elif al_equal(hn, "cond"):
                ok, c2, n1, u1 = xal_thread_expand_cond(args, n, used, None)
                if (ok is None):
                    return (None, c2, n1, u1)
                else:
                    return (True, cons(hd, c2), n1, u1)
            elif (al_equal(hn, "case") and pairp(args)):
                ok, k2, n1, u1 = xal_thread_expand_expr(head(args), n, used)
                if (ok is None):
                    return (None, k2, n1, u1)
                else:
                    ok2, c2, n2, u2 = xal_thread_expand_case(tail(args), n1, u1, None)
                    if (ok2 is None):
                        return (None, c2, n2, u2)
                    else:
                        return (True, cons(hd, cons(k2, c2)), n2, u2)
            elif (al_equal(hn, "match") and pairp(args)):
                ok, s2, n1, u1 = xal_thread_expand_expr(head(args), n, used)
                if (ok is None):
                    return (None, s2, n1, u1)
                else:
                    ok2, c2, n2, u2 = xal_thread_expand_match(tail(args), n1, u1, None)
                    if (ok2 is None):
                        return (None, c2, n2, u2)
                    else:
                        return (True, cons(hd, cons(s2, c2)), n2, u2)
            else:
                ok, a2, n1, u1 = xal_thread_expand_list(args, n, used, None)
                if (ok is None):
                    return (None, a2, n1, u1)
                else:
                    return (True, cons(hd, a2), n1, u1)

# Expands `->>` forms appearing inside parameter refinement predicates `(x ty pred)`.
def xal_thread_expand_params(ps, n, used, acc):
    if (ps is None):
        return (True, reverse(acc), n, used)
    else:
        p = head(ps)
        if (pairp(p) and al_truthy(xal_proper_list_p(p)) and al_num_eq(xal_proper_list_len(p), 3)):
            ok, pr2, n1, u1 = xal_thread_expand_expr(nth(2, p), n, used)
            if (ok is None):
                return (None, pr2, n1, u1)
            else:
                return xal_thread_expand_params(tail(ps), n1, u1, cons([head(p), head(tail(p)), pr2], acc))
        else:
            return xal_thread_expand_params(tail(ps), n, used, cons(p, acc))

# Expands `->>` forms across a function's return refinement, contracts, and body after its parameter list.
def xal_thread_expand_rest(rest, n, used):
    if (pairp(rest) and
        symbolp(head(rest)) and
        al_equal(string_downcase(str(head(rest))), "->") and
        pairp(tail(rest)) and
        pairp(tail(tail(rest)))):
        rt = head(tail(rest))
        after = tail(tail(rest))
        ok, rt2, n1, u1 = (
    (
        lambda okp, pr2, np, up:
            ((None, pr2, np, up) if (okp is None) else (True, [head(rt), pr2], np, up))
    )(*(xal_thread_expand_expr(head(tail(rt)), n, used)))
    if (pairp(rt) and
        al_truthy(xal_proper_list_p(rt)) and
        al_num_eq(xal_proper_list_len(rt), 2) and
        pairp(head(tail(rt))))
    else (True, rt, n, used)
)
        if (ok is None):
            return (None, rt2, n1, u1)
        elif (pairp(after) and al_truthy(xal_cap_form_p(head(after))) and pairp(tail(after))):
            ok2, b2, n2, u2 = xal_thread_expand_list(tail(after), n1, u1, None)
            if (ok2 is None):
                return (None, b2, n2, u2)
            else:
                return (True, cons(head(rest), cons(rt2, cons(head(after), b2))), n2, u2)
        else:
            ok2, b2, n2, u2 = xal_thread_expand_list(after, n1, u1, None)
            if (ok2 is None):
                return (None, b2, n2, u2)
            else:
                return (True, cons(head(rest), cons(rt2, b2)), n2, u2)
    elif (pairp(rest) and al_truthy(xal_cap_form_p(head(rest))) and pairp(tail(rest))):
        ok, b2, n1, u1 = xal_thread_expand_list(tail(rest), n, used, None)
        if (ok is None):
            return (None, b2, n1, u1)
        else:
            return (True, cons(head(rest), b2), n1, u1)
    else:
        return xal_thread_expand_list(rest, n, used, None)

# Expands `->>` across all top-level functions, laws, and expressions while leaving type declarations untouched.
def xal_thread_expand_top_loop(forms, n, used, acc):
    if (forms is None):
        return cons(True, reverse(acc))
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xal_proper_list_p(f)) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type") or
                al_equal(hn, "export")):
                return xal_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))
            elif ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                al_truthy(xal_proper_list_p(nth(2, f)))):
                ok, ps2, n1, u1 = xal_thread_expand_params(nth(2, f), n, used, None)
                if (ok is None):
                    return cons(None, ps2)
                else:
                    ok2, r2, n2, u2 = xal_thread_expand_rest(tail(tail(tail(f))), n1, u1)
                    if (ok2 is None):
                        return cons(None, r2)
                    else:
                        return xal_thread_expand_top_loop(tail(forms), n2, u2, cons(cons(head(f), cons(head(tail(f)), cons(ps2, r2))), acc))
            elif ((al_equal(hn, "law") or al_equal(hn, "bidi-law") or al_equal(hn, "verify-theorem")) and
                (xal_proper_list_len(f) >= 5) and
                symbolp(head(tail(f))) and
                al_truthy(xal_proper_list_p(nth(2, f)))):
                ok1, l2, n1, u1 = xal_thread_expand_expr(nth(3, f), n, used)
                if (ok1 is None):
                    return cons(None, l2)
                else:
                    ok2, r2, n2, u2 = xal_thread_expand_expr(nth(4, f), n1, u1)
                    if (ok2 is None):
                        return cons(None, r2)
                    else:
                        return xal_thread_expand_top_loop(tail(forms), n2, u2, cons(
                            cons(
                                head(f),
                                cons(head(tail(f)), cons(nth(2, f), cons(l2, cons(r2, tail(tail(tail(tail(tail(f)))))))))
                            ),
                            acc
                        ))
            else:
                ok, f2, n1, u1 = xal_thread_expand_expr(f, n, used)
                if (ok is None):
                    return cons(None, f2)
                else:
                    return xal_thread_expand_top_loop(tail(forms), n1, u1, cons(f2, acc))
        elif (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "->>")):
            return cons(None, "Malformed ->>: improper argument list")
        else:
            return xal_thread_expand_top_loop(tail(forms), n, used, cons(f, acc))

# Top-level `->>` expansion pass running after module flattening so extractor and compiler desugar identically.
def xal_expand_thread_forms(forms):
    if (not al_truthy(xal_has_thread_loop([forms]))):
        return cons(True, forms)
    else:
        used = xal_thread_used_loop([forms], {})
        return xal_thread_expand_top_loop(forms, 1, used, None)

# Returns a 4-value failure tuple `(nil msg 0 0)` for `xal-translate-program`.
def xal_fail_mv4(msg):
    return (None, msg, 0, 0)

# Tests whether a pattern contains an `or` sub-pattern outside quoted data.
def xal_pat_has_or_p(pat):
    if (not pairp(pat)):
        return None
    elif (not al_truthy(xal_proper_list_p(pat))):
        return None
    elif (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
        return None
    elif al_eq(head(pat), sym("or")):
        return True
    else:
        return xal_pats_have_or_p(tail(pat))

# Tests whether any pattern in a list contains an `or` sub-pattern.
def xal_pats_have_or_p(pats):
    if (not pairp(pats)):
        return None
    elif al_truthy(xal_pat_has_or_p(head(pats))):
        return True
    else:
        return xal_pats_have_or_p(tail(pats))

# Counts the or-free disjuncts of a pattern, saturating at 129 so huge products are never built.
def xal_pat_disj_count(pat):
    if ((not pairp(pat)) or
        (not al_truthy(xal_proper_list_p(pat))) or
        al_eq(head(pat), sym("quote")) or
        al_eq(head(pat), sym("__xa_vec_lit"))):
        return 1
    elif al_eq(head(pat), sym("or")):
        return xal_pat_disj_count_sum(tail(pat), 0)
    else:
        return xal_pat_disj_count_prod(tail(pat), 1)

# Saturating sum of the disjunct counts of `or` alternatives.
def xal_pat_disj_count_sum(alts, acc):
    if (acc > 128):
        return 129
    elif (alts is None):
        return acc
    else:
        return xal_pat_disj_count_sum(tail(alts), al_wrap((acc + xal_pat_disj_count(head(alts)))))

# Saturating product of the disjunct counts of compound-pattern arguments (0 when an argument is an empty `or`).
def xal_pat_disj_count_prod(args, acc):
    if al_num_eq(acc, 0):
        return 0
    elif (acc > 128):
        return 129
    elif (args is None):
        return acc
    else:
        return xal_pat_disj_count_prod(tail(args), al_wrap((acc * xal_pat_disj_count(head(args)))))

# Lists a pattern's or-free disjuncts, leftmost `or` varying slowest (the compiler's distribution order).
def xal_pat_disjuncts(pat):
    if ((not pairp(pat)) or
        (not al_truthy(xal_proper_list_p(pat))) or
        al_eq(head(pat), sym("quote")) or
        al_eq(head(pat), sym("__xa_vec_lit"))):
        return [pat]
    elif al_eq(head(pat), sym("or")):
        return xal_pat_disjuncts_alts(tail(pat), None)
    else:
        return xal_cons_each(head(pat), xal_pat_combos(tail(pat)))

# Concatenates the disjuncts of each `or` alternative in order.
def xal_pat_disjuncts_alts(alts, racc):
    if (alts is None):
        return reverse(racc)
    else:
        return xal_pat_disjuncts_alts(tail(alts), xal_rev_append(xal_pat_disjuncts(head(alts)), racc))

# Cartesian product of the arguments' disjunct lists, leftmost argument varying slowest.
def xal_pat_combos(args):
    if (args is None):
        return [None]
    else:
        rest = xal_pat_combos(tail(args))
        return xal_pat_combos_each(xal_pat_disjuncts(head(args)), rest, None)

# Prefixes every combination in `rest` with each disjunct of the current argument, in order.
def xal_pat_combos_each(ds, rest, racc):
    if (ds is None):
        return reverse(racc)
    else:
        return xal_pat_combos_each(tail(ds), rest, xal_rev_append(xal_cons_each(head(ds), rest), racc))

# Conses `x` onto every list in `xss`.
def xal_cons_each(x, xss):
    if (xss is None):
        return None
    else:
        return cons(cons(x, head(xss)), xal_cons_each(x, tail(xss)))

# Normalizes one match clause pattern: bare `else` -> `_`; nested `or`s distributed (empty `or`s are left for the
# validator to reject; more than 128 disjuncts fails closed like the compiler).
def xal_mnorm_pat(pat):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return cons(True, sym("_"))
    elif (not al_truthy(xal_pat_has_or_p(pat))):
        return cons(True, pat)
    else:
        n = xal_pat_disj_count(pat)
        if al_num_eq(n, 0):
            return cons(True, pat)
        elif (n > 128):
            return cons(None, "Match error: or-pattern expansion exceeds 128 branches")
        else:
            ds = xal_pat_disjuncts(pat)
            return cons(True, (head(ds) if (tail(ds) is None) else cons(sym("or"), ds)))

# Normalizes the pattern of every clause in a `match`/`recv-match` clause list (non-pattern entries kept).
def xal_mnorm_clauses(cls, racc):
    if (cls is None):
        return cons(True, reverse(racc))
    elif (not pairp(cls)):
        return cons(True, xal_rev_append(racc, cls))
    elif (not pairp(head(cls))):
        return xal_mnorm_clauses(tail(cls), cons(head(cls), racc))
    elif (pairp(head(head(cls))) and
        symbolp(head(head(head(cls)))) and
        al_equal(string_downcase(str(head(head(head(cls))))), ":after")):
        return xal_mnorm_clauses(tail(cls), cons(head(cls), racc))
    else:
        return xal_let_ok(np(xal_mnorm_pat(head(head(cls))))(), xal_mnorm_clauses(tail(cls), cons(cons(np, tail(head(cls))), racc)))

# Normalizes the clause patterns of one `match`/`recv-match` form.
def xal_mnorm_match_form(e):
    if al_eq(head(e), sym("recv-match")):
        return xal_let_ok((ncls(xal_mnorm_clauses(tail(e), None)))(), cons(True, cons(head(e), ncls)))
    elif pairp(tail(e)):
        return xal_let_ok((ncls(xal_mnorm_clauses(tail(tail(e)), None)))(), cons(True, cons(head(e), cons(head(tail(e)), ncls))))
    else:
        return cons(True, e)

# Explicit-stack rewriter applying `xal-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
# quoted data is left untouched. Returns `(t . expr)` or `(nil . err)`.
def xal_mnorm_eval(e, kstk):
    if ((not pairp(e)) or
        (not al_truthy(xal_proper_list_p(e))) or
        al_eq(head(e), sym("quote")) or
        al_eq(head(e), sym("__xa_vec_lit")) or
        al_eq(head(e), sym("quasiquote"))):
        return xal_mnorm_cont(cons(True, e), kstk)
    else:
        r = (
            xal_mnorm_match_form(e)
            if (al_eq(head(e), sym("match")) or al_eq(head(e), sym("recv-match")))
            else cons(True, e)
        )
        if (head(r) is None):
            return r
        else:
            return xal_mnorm_eval(head(tail(r)), cons([None, tail(tail(r))], kstk))

# Continuation step of `xal-mnorm-eval` rebuilding normalized lists bottom-up.
def xal_mnorm_cont(res, kstk):
    if (head(res) is None):
        return res
    elif (kstk is None):
        return res
    else:
        fr = head(kstk)
        done = cons(tail(res), al_at(fr, 0))
        todo = al_at(fr, 1)
        if (todo is None):
            return xal_mnorm_cont(cons(True, reverse(done)), tail(kstk))
        else:
            return xal_mnorm_eval(head(todo), cons([done, tail(todo)], tail(kstk)))

# Packs a 4-slot failure vector `(vec nil msg 0 0)` for arena-wrapped translation steps.
def xal_fail_vec4(msg):
    return [None, msg, 0, 0]

# Push all defun bodies and `requires`/`ensures`/`decreases` clauses onto one flat worklist for shared static soundness gates.
def xal_collect_stk_from_defuns(defuns, acc):
    if (defuns is None):
        return acc
    else:
        drec = head(defuns)
        return xal_collect_stk_from_defuns(tail(defuns), xal_rev_append(al_at(drec, 6), xal_rev_append(al_at(drec, 7), xal_rev_append(al_at(drec, 8), xal_rev_append(al_at(drec, 2), acc)))))

# Push both sides of every parsed law onto the shared static-validation expression worklist.
def xal_collect_stk_from_laws(laws, acc):
    if (laws is None):
        return acc
    else:
        f = head(laws)
        return xal_collect_stk_from_laws(tail(laws), cons(nth(3, f), cons(nth(4, f), acc)))

# Runs all static soundness and hygiene gates (duplicates, collisions, matches, div0, typed-vecs, type topo-sort).
def xal_translate_validate(tdecls, defuns, laws, top_other, tenv):
    stk0 = xal_rev_append(top_other, None)
    stk1 = xal_collect_stk_from_laws(laws, stk0)
    stk2 = xal_collect_stk_from_defuns(defuns, stk1)
    return xal_let_ok((_dup(xal_check_dup_tdecls_loop(tdecls, {}, {})))(
        _col(xal_check_lean_collisions(tdecls, defuns, laws, tenv)),
        _mat(xal_check_match_dups_loop(stk2, tenv)),
        _dz(xal_check_div0_loop(stk2)),
        _iv(xal_check_i64vec_parsed(defuns, laws, top_other, tenv))
    ), xal_topo_sort_tdecls(tdecls))

# PROOF-2: a function with `requires` carries a proof obligation at every call site, which only the
# typed extraction generates (_h_req).  An untyped function (extracted to the AVal model) that calls
# or references such a function would silently skip the obligation, so fail closed (same rule as
# alien-verify: "cannot call typed/contracted function ... from untyped function").
# Collects the map of all functions carrying `requires` preconditions whose call sites must be statically checked.
def xal_collect_req_names(defuns, acc):
    if (defuns is None):
        return acc
    elif (not (al_at(head(defuns), 6) is None)):
        return xal_collect_req_names(tail(defuns), map_put(acc, al_at(head(defuns), 0), True))
    else:
        return xal_collect_req_names(tail(defuns), acc)

# Scans an untyped function body for any call or reference to a precondition-bearing function.
def xal_find_req_mention(stk, reqs):
    if (stk is None):
        return None
    else:
        e = head(stk)
        if (e is None):
            return xal_find_req_mention(tail(stk), reqs)
        elif symbolp(e):
            if (e in reqs):
                return e
            else:
                return xal_find_req_mention(tail(stk), reqs)
        elif pairp(e):
            return xal_find_req_mention(cons(head(e), cons(tail(e), tail(stk))), reqs)
        elif vecp(e):
            return xal_find_req_mention(tail(stk), reqs)
        else:
            return xal_find_req_mention(tail(stk), reqs)

# Enforces PROOF-2 by rejecting untyped functions that call or mention functions with unchecked `requires` contracts.
def xal_check_untyped_req_calls(defuns, tsigs, reqs):
    if (defuns is None):
        return cons(True, None)
    elif (al_at(head(defuns), 0) in tsigs):
        return xal_check_untyped_req_calls(tail(defuns), tsigs, reqs)
    else:
        hit = xal_find_req_mention(al_at(head(defuns), 2), reqs)
        if (hit is None):
            return xal_check_untyped_req_calls(tail(defuns), tsigs, reqs)
        else:
            return cons(
                None,
                ("Lean verify error: untyped function '" + str(al_at(head(defuns), 0)) + "' calls or references '" + str(hit) + "' which has requires; add type annotations to the caller so the precondition is checked")
            )

# Runs call-graph/SCC/fuel analysis and emits the Lean 4 namespace with either inline prelude or AlienPrelude .olean import.
def xal_translate_emit_opts(mod_name, defuns, tdecls_ord, laws, def_map, tenv, use_pre):
    cg = xal_build_callgraph_loop(defuns, def_map, {})
    cyc = xal_find_cycles(defuns, cg)
    dcnt0 = xal_proper_list_len(defuns)
    fp_lim = (dcnt0 if (dcnt0 > 256) else 256)
    nf = (cyc if al_num_eq(al_len(cyc), 0) else xal_prop_fuel_loop(defuns, cg, cyc, fp_lim))
    mut = (cyc if al_num_eq(al_len(cyc), 0) else xal_mark_mutual_loop(defuns, cg, cyc, nf, fp_lim))
    nonf, mutf, wrapf = xal_split_defuns_loop(defuns, nf, mut, None, None, None)
    nonf_ord = xal_topo_sort(nonf, cg)
    wrapf_ord = xal_topo_sort(wrapf, cg)
    cg_noself = xal_build_noself_cg_loop(mutf, cg, {})
    mutf_ord = xal_topo_sort(mutf, cg_noself)
    s_pre = (xal_emit_prelude_import(mod_name) if al_truthy(use_pre) else xal_emit_prelude(mod_name))
    s_types = xal_emit_type_decls_loop(tdecls_ord, xal_tenv_smap(tenv), xal_tenv_dmap(tenv), None)
    nonf_res = xal_emit_nonfuel_defuns_loop(nonf_ord, nf, {}, tenv, cg, None)
    if (al_at(nonf_res, 0) is None):
        return [None, al_at(nonf_res, 1), 0, 0]
    else:
        s_nonf = al_at(nonf_res, 1)
        tsigs1 = al_at(nonf_res, 2)
        s_mut = ("" if (mutf is None) else (xal_emit_mutual_defun(head(mutf), nf, tenv) if (tail(mutf) is None) else ("mutual\n" + xal_emit_defuns_loop(mutf, 2, nf, tenv, None) + "end\n\n")))
        s_wrap = xal_emit_defuns_loop(wrapf_ord, 3, nf, tenv, None)
        mut_t_res = xal_emit_rec_typed_loop(mutf_ord, cyc, cg, nf, tsigs1, tenv, None)
        if (al_at(mut_t_res, 0) is None):
            return [None, al_at(mut_t_res, 1), 0, 0]
        else:
            wrap_t_res = xal_emit_rec_typed_loop(wrapf_ord, cyc, cg, nf, al_at(mut_t_res, 2), tenv, None)
            if (al_at(wrap_t_res, 0) is None):
                return [None, al_at(wrap_t_res, 1), 0, 0]
            else:
                rq = xal_check_untyped_req_calls(defuns, al_at(wrap_t_res, 2), xal_collect_req_names(defuns, {}))
                if (head(rq) is None):
                    return [None, tail(rq), 0, 0]
                else:
                    s_rec_t = (al_at(mut_t_res, 1) + al_at(wrap_t_res, 1))
                    s_laws = xal_emit_laws_loop(laws, nf, def_map, cg, tenv, None)
                    out = bytes_concat([s_pre, s_types, s_nonf, s_mut, s_wrap, s_rec_t, s_laws, "end ", mod_name, "\n"])
                    dcnt = xal_proper_list_len(defuns)
                    lcnt = xal_count_lines(out)
                    return [True, out, dcnt, lcnt]

# Runs call-graph/SCC/fuel analysis and emits the standalone Lean 4 namespace with inline prelude.
def xal_translate_emit(mod_name, defuns, tdecls_ord, laws, def_map, tenv):
    return xal_translate_emit_opts(mod_name, defuns, tdecls_ord, laws, def_map, tenv, None)

# End-to-end AST-to-Lean 4 pipeline with optional precompiled AlienPrelude import (for --self-test).
def xal_translate_program_opts(forms0, mod_name, use_pre):
    return xal_let_ok_or(xal_fail_mv4, (nforms(xal_mnorm_eval(forms0, None)))(
        mforms(xal_expand_modules(nforms)),
        forms(xal_expand_thread_forms(mforms)),
        pinfo(xal_verify_purity_and_parse(forms))
    ), (
        lambda parsed:
            (
                lambda defuns, tdecls, laws, def_map, tenv, top_other:
                    (
                        lambda vres:
                            (
                                (None, tail(vres), 0, 0)
                                if (head(vres) is None)
                                else (
                                    lambda r:
                                        (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3))
                                )(xal_translate_emit_opts(mod_name, defuns, tail(vres), laws, def_map, tenv, use_pre))
                            )
                    )(xal_translate_validate(tdecls, defuns, laws, top_other, tenv))
            )(*(xal_collect_parsed_loop(parsed, None, None, None, None, {}, {}, {}, {}, {})))
    )(tail(pinfo)))

# End-to-end AST-to-Lean 4 pipeline: module expansion, `->>` desugaring, purity/soundness audits, and standalone emission.
def xal_translate_program(forms0, mod_name):
    return xal_translate_program_opts(forms0, mod_name, None)

# Locates a trusted Lean 4 binary (explicit path, user-owned ~/.local|~/.elan dirs, PATH, or system bin).
# !caps: (!fs-ro !exec)
def xal_resolve_lean(explicit):
    if ((not (explicit is None)) and al_truthy(xal_executable_p(explicit))):
        return explicit
    else:
        sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac"
        ex = sys_exec(["/bin/sh", "-c", sh_cmd], "")
        found = (xal_trim_right(nth(1, ex)) if al_num_eq(nth(0, ex), 0) else "")
        if ((al_len(found) > 0) and al_truthy(xal_executable_p(found))):
            return found
        elif al_truthy(xal_executable_p("/usr/local/bin/lean")):
            return "/usr/local/bin/lean"
        elif al_truthy(xal_executable_p("/usr/bin/lean")):
            return "/usr/bin/lean"
        else:
            return None

# Executes the Lean 4 kernel on a generated self-test file with bounded worker threads and optional LEAN_PATH for precompiled AlienPrelude.olean.
# !caps: !exec
def xal_st_run_lean_opts(lean_bin, tmp_dir, path, threads, use_pre):
    tstr = str(threads)
    if al_truthy(use_pre):
        return sys_exec(
            [
                "/bin/sh",
                "-c",
                "LEAN_PATH=\"$1\" exec -- \"$2\" -j \"$3\" \"--root=$4\" \"$5\"",
                "_",
                tmp_dir,
                lean_bin,
                tstr,
                tmp_dir,
                path
            ],
            ""
        )
    else:
        return sys_exec([lean_bin, "-j", tstr, ("--root=" + tmp_dir), path], "")

# Executes the Lean 4 kernel on a generated self-test file rooted in a private temp directory.
# !caps: !exec
def xal_st_run_lean(lean_bin, tmp_dir, path):
    return xal_st_run_lean_opts(lean_bin, tmp_dir, path, 4, None)

# Precompiles the exact shared AlienPrelude body once into tmp-dir/AlienPrelude.olean with zero sorry and zero warnings.
# !caps: (!io !fs !exec)
def xal_st_build_prelude(lean_bin, tmp_dir, threads):
    pre_lean = (tmp_dir + "/AlienPrelude.lean")
    pre_olean = (tmp_dir + "/AlienPrelude.olean")
    src = bytes_concat(
        [
            "-- Precompiled Alien Lean 4 Core Prelude (for --self-test)\n",
            "namespace AlienPrelude\n\n",
            xal_emit_prelude_body(),
            "end AlienPrelude\n"
        ]
    )
    _w = write_file(pre_lean, src)
    ex = sys_exec([lean_bin, "-j", str(threads), ("--root=" + tmp_dir), "-o", pre_olean, pre_lean], "")
    rc = nth(0, ex)
    out = nth(1, ex)
    err = nth(2, ex)
    no_sorry = (
        al_bool((not al_truthy(xal_str_contains_p(src, "sorry")))) and
        (
            al_bool((not al_truthy(xal_str_contains_p(out, "sorryAx")))) and
            (
                al_bool((not al_truthy(xal_str_contains_p(err, "sorryAx")))) and
                (
                    al_bool((not al_truthy(xal_str_contains_p(out, "uses 'sorry'")))) and
                    (
                        al_bool((not al_truthy(xal_str_contains_p(err, "uses 'sorry'")))) and
                        (
                            al_bool((not al_truthy(xal_str_contains_p(out, "uses `sorry`")))) and
                            al_bool((not al_truthy(xal_str_contains_p(err, "uses `sorry`"))))
                        )
                    )
                )
            )
        )
    )
    no_warn = (
        al_bool((not al_truthy(xal_str_contains_p(out, "warning:")))) and
        al_bool((not al_truthy(xal_str_contains_p(err, "warning:"))))
    )
    has_olean = xal_regular_file_p(pre_olean)
    ok = (
        ((has_olean if al_truthy(no_warn) else None) if al_truthy(no_sorry) else None)
        if al_num_eq(rc, 0)
        else None
    )
    if al_truthy(ok):
        return True
    else:
        print(("[FAIL] alien-prelude-olean -- rc=" + str(rc) + " olean=" + ("t" if al_truthy(has_olean) else "nil") + " no_sorry=" + ("t" if al_truthy(no_sorry) else "nil") + " no_warn=" + ("t" if al_truthy(no_warn) else "nil") + " err=" + err + " out=" + out))
        return None

# Prints a standardized `[PASS]` or `[FAIL]` self-test line with optional diagnostic detail.
# !caps: !io
def xal_st_report(name, ok, detail):
    print((("[PASS] " if al_truthy(ok) else "[FAIL] ") + name + ("" if al_num_eq(al_len(detail), 0) else (" -- " + detail))))
    return ok

# Optional-tool preflight: a Lean-kernel check without a lean binary is an explicit [SKIP]
# (counted as neither PASS nor FAIL), never silently omitted.
# !caps: !io
def xal_st_skip(name):
    print(("[SKIP] " + name + ": lean not found"))
    return True

# Verifies that every negative test snippet in a list parses cleanly and is rejected by `xal-translate-program`.
def xal_st_all_rejected_p(srcs):
    if (srcs is None):
        return True
    else:
        return xal_let_ok_nil(p(xal_parse_lisp(head(srcs)))(), (
            lambda ok, _msg, _dc, _lc:
                (xal_st_all_rejected_p(tail(srcs)) if (ok is None) else None)
        )(*(xal_translate_program(p, "RejectTest"))))

# Verifies that every invalid-literal snippet (such as f64 floats) fails closed in `xal-parse-lisp`.
def xal_st_all_parse_fail_p(srcs: XalStrList) -> bool:
    return xal_list_all_p((lambda s: al_bool((head(xal_parse_lisp(s)) is None))), srcs)

# Self-test verifying rejection of impure ops, malformed bindings, builtin shadowing, arity errors, and f64 literals.
# !caps: !io
def xal_st_purity_reject():
    bad_srcs = [
        "(def bad-map (make-map) (map))",
        "(def map-put (m k v) !io (print k)) (def bad-map () (map 'a 1))",
        "(def bad-key (m k) (get m k))",
        "(def bad-nested-key (v) (let ((k (map 'slot v))) (member k (list k))))",
        "(def bad-shadow (m k other) (if (symbolp k) (let ((k other)) (has m k)) nil))",
        "(def empty () nil) (def bad-ref () (if empty 1 2))",
        "(defvar g 42) (defun f (x) (+ x g))",
        "(defun bad (x) (progn (setq x 1) x))",
        "(defun bad-w (x) (while (> x 0) x))",
        "(defun bad-io (x) (print x))",
        "(defun bad-err (x) (print-err x))",
        "(defun bad-rf (p) (read-file p))",
        "(defun bad-wf (p s) (write-file p s))",
        "(defun bad-bwf (p s n) (bytes-write-file p s n))",
        "(defun bad-rl () (read-line))",
        "(defun bad-mm (p) (mmap-file p))",
        "(defun bad-sys () (sys-time-ns))",
        "(defun bad-exec () (sys-exec '(\"/bin/true\") \"\"))",
        "(defun bad-ux (p) (unix-listen p))",
        "(defun bad-sp (f a) (spawn f a))",
        "(defun bad-pm (f xs) (pmap f xs))",
        "(defun bad-snd (p m) (send p m))",
        "(defun bad-rcv () (recv))",
        "(defun bad-rt () (recv-timeout 10))",
        "(defun bad-mon (p) (monitor p))",
        "(defun bad-nd () (node-listen \"127.0.0.1\" 9000))",
        "(defun bad-jit () (xa-jit-sandbox-stats))",
        "(defun bad-elf (p b) (xa-write-elf-raw p b))",
        "(defun bad-try (f) (xa-try f))",
        "(defun bad-e () (error \"boom\"))",
        "(defun bad-rv () (return-val 1))",
        "(defun bad-cr () (catch-return 1))",
        "(defun bad-f64v () (f64-vec-axpy nil nil nil))",
        "(data A (Dup)) (data B (Dup (x i64)))",
        "(defstruct CycA (b CycB)) (defstruct CycB (a CycA))",
        "(defun bad-let1 () (let ((x 1 2)) x))",
        "(defun bad-let2 () (let (x . 1) 0))",
        "(defun bad-let3 () (let ((x 1 (setq y 2))) x))",
        "(defun bad-let4 () (let* ((1 2)) 0))",
        "(defun bad-fut () (future 1))",
        "(defun bad-frc (x) (force x))",
        "(defun bad-futp (x) (futurep x))",
        "(defun bad-pmv (f v) (pmap-vec f v))",
        "(defun bad-pfold (f c i v) (pfold f c i v))",
        "(def bad-bare-let () let)",
        "(def bad-bare-parlet () par-let)",
        "(def f ((x i64)) i64 (+ x 1))",
        "(def g ((x f64)) f64 x)",
        "(def if (a b c) !io a)",
        "(def bad-ar1 ((x int)) -> int (fx+ x 2 3))",
        "(def bad-ar2 () (/ 100 5 2))",
        "(def bad-ar3 () (< 1 2 3))",
        "(def bad-ar4 (x) (car x x))",
        "(def bad-ar5 () (-))",
        "(def bad-ar6 (x) (fx- x 1 2))",
        "(def bad-ar7 (x) (put x 1))",
        "(def bad-ar8 () (make-map 1))",
        "(def bad-case-vec ((v i64-vec) (k symbol)) -> i64 (case k (quote (i64-vec-ref v 999)) (else 0)))",
        "(def bad-let-veclit ((v i64-vec)) -> i64 (let ((__xa_vec_lit (i64-vec-ref v 999))) __xa_vec_lit))",
        "(def bad-match-vec ((v i64-vec) (k symbol)) -> i64 (match k (quote (i64-vec-ref v 999))))",
        "(def bad-cond-vec ((v i64-vec) (quote bool)) -> i64 (cond (quote (i64-vec-ref v 999)) (t 0)))",
        "(let ((__xa_vec_lit (i64-vec-ref (i64-vec-make 1 0) 999))) __xa_vec_lit)",
        "(def bad-mgo-key (m k d) (map-get-or m k d))",
        "(def bad-go-key (m k d) (get-or m k d))",
        "(def bad-mgo-ar (m) (map-get-or m 'a))",
        "(def bad-vgo-ar (v) (vec-get-or v 0))",
        "(def bad-lho-ar (xs) (list-head-or xs))",
        "(def bad-pgo (p) (pvec-get-or p 0 -1))",
        "(def bad-tpl (s) (try-parse-lisp s))",
        "(def bad-ty-vec ((v (vec i64 str))) v)",
        "(def bad-ty-map ((m (map i64))) m)",
        "(def bad-ty-pvec ((p (pvec i64 str))) p)",
        "(def bad-ty-uvec ((v (!vec i64 str))) v)",
        "(def bad-ty-umap ((m (!map i64))) m)",
        "(def bad-ty-ulist ((xs (!list i64))) xs)",
        "(struct BadS (v (vec i64 str)))",
        "(data BadD (C (m (map i64))))"
    ]
    all_bad_rej = xal_st_all_rejected_p(bad_srcs)
    p3 = xal_parse_lisp("(def ok-var (a) (list (+ a 1 2) (- a) (fx- a 1) (* a a a) (append a a a) (+) (list))) (def empty () nil) (def ok () (empty)) (def shadow (empty) empty) (defun ok-quote (op) (or (eq op 'defvar) (eq op 'setq))) (data (Opt a) (OEmpty) (OSome (v a))) (def unwrap-opt ((o (Opt a)) (d a)) -> a (match o ((OEmpty) d) ((OSome x) x))) (def ok-any ((x any) (v (vec any))) -> any x) (def ok-uniq ((v (!vec i64)) (m (!map str i64))) -> (!vec i64) v) (struct CBox (v (vec i64)) (m (map str i64)) (pv (pvec i64)) (pr (pair str i64)) (xs (list i64))) (def ok-ct ((v (!vec i64)) (m (!map str i64)) (pv (pvec i64)) (xs (list i64))) -> (pair str i64) (cons \"k\" (+ (map-get-or m \"a\" 0) (get-or m \"b\" 1) (vec-get-or v 0 2) (list-head-or xs 3))))")
    r3 = (xal_verify_purity_loop(tail(p3)) if al_truthy(head(p3)) else cons(None, "parse"))
    t3 = (
        (
            lambda ok, lc, _dc, _lc:
                (
                    (
                        (
                            (
                                xal_str_contains_p(lc, "aListHeadOr")
                                if al_truthy(xal_str_contains_p(lc, "aVecGetOr"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(lc, "aMapGetOrList_remove_ne"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(lc, "aMapGetOr"))
                        else None
                    )
                    if al_truthy(ok)
                    else None
                )
        )(*(xal_translate_program(tail(p3), "ContainerParity")))
        if (al_truthy(head(p3)) and al_truthy(head(r3)))
        else None
    )
    fl_bad = [
        "(def bad-fl () 1.5)",
        "(def bad-fl () -0.0)",
        "(def bad-fl () '(a 1e5))",
        "(def bad-fl () (list 2E-3 +1.25 1.0e+22))"
    ]
    fl_ok = xal_parse_lisp("(def ok-fl () (list 'a.b 'e5 '1e '1. '.5 '1.2.3 '1/2 '0x1f 12 -7))")
    fl_rej = xal_st_all_parse_fail_p(fl_bad)
    pass_ = (
        (
            (
                (al_bool((not (head(fl_ok) is None))) if al_truthy(fl_rej) else None)
                if (not (t3 is None))
                else None
            )
            if (not (head(r3) is None))
            else None
        )
        if al_truthy(all_bad_rej)
        else None
    )
    return xal_st_report("purity-refuses-defvar-setq", pass_, (
        ("rejected " + str(al_len(bad_srcs)) + " impure or unmodeled cases + float literals (fail closed); accepted quoted symbols")
        if al_truthy(pass_)
        else "FAILED strict purity/validation check"
    ))

# Confirms Lean's `#print axioms` output contains no `sorryAx` dependency.
def xal_st_no_sorry_ax_p(out, err):
    return (
        al_bool((not al_truthy(xal_str_contains_p(out, "sorryAx")))) and
        al_bool((not al_truthy(xal_str_contains_p(err, "sorryAx"))))
    )

# Confirms Lean kernel compilation produced zero `warning:` diagnostics on stdout or stderr.
def xal_st_no_warn_p(out, err):
    return (
        al_bool((not al_truthy(xal_str_contains_p(out, "warning:")))) and
        al_bool((not al_truthy(xal_str_contains_p(err, "warning:"))))
    )

# Returns a precomputed Lean kernel result from the parallel pool map, or runs Lean serially with optional precompiled prelude.
# !caps: !exec
def xal_st_get_lean_res(lean_bin, tmp_dir, res_map, key, path, use_pre):
    if ((not (res_map is None)) and (key in res_map)):
        return res_map.get(key)
    else:
        return xal_st_run_lean_opts(lean_bin, tmp_dir, path, 4, use_pre)

# Actor worker loop executing queued Lean kernel verification jobs under `xa-try` and replying to the pool coordinator.
# !caps: (!actors !exec !try)
def xal_st_lean_worker(parent, lean_bin, tmp_dir, threads, use_pre):
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (
                    lambda key:
                        (
                            lambda path:
                                (
                                    lambda tr:
                                        (
                                            lambda ex:
                                                (send(parent, [self(), key, ex]), True)[-1]
                                        )((
                                                al_at(tr, 1)
                                                if (vecp(tr) and al_eq(al_at(tr, 0), sym("ok")))
                                                else [-1, "", ("lean worker exception: " + str(al_at(tr, 1)))]
                                            ))
                                )(xa_try((lambda : xal_st_run_lean_opts(lean_bin, tmp_dir, path, threads, use_pre))))
                        )(head(tail(job)))
                )(head(job)))(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xal_st_lean_worker(parent, lean_bin, tmp_dir, threads, use_pre)
    else:
        return None

# Spawns and monitors a fixed pool of Lean kernel worker actors for parallel `--self-test` execution.
# !caps: (!actors !exec !try)
def xal_st_spawn_lean_workers(parent, lean_bin, tmp_dir, threads, use_pre, n, acc):
    if (n <= 0):
        return acc
    else:
        pid = spawn(xal_st_lean_worker, [parent, lean_bin, tmp_dir, threads, use_pre])
        monitor(pid)
        return xal_st_spawn_lean_workers(parent, lean_bin, tmp_dir, threads, use_pre, al_wrap((n - 1)), cons(pid, acc))

# Deals the initial wave of Lean self-test jobs to worker actors, shutting down excess idle workers.
# !caps: !actors
def xal_st_dispatch_init(pids, jobs, pending, active):
    if (pids is None):
        return (jobs, pending, active)
    elif (jobs is None):
        send(head(pids), None)
        return xal_st_dispatch_init(tail(pids), None, pending, active)
    else:
        wpid = head(pids)
        job = head(jobs)
        jkey = head(job)
        send(wpid, job)
        return xal_st_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)), map_put(active, wpid, jkey))

# Marks remaining queued jobs as failed if all worker actors crash before the queue drains.
def xal_st_fail_queued(rem_jobs, reason, res_map):
    if (rem_jobs is None):
        return res_map
    else:
        jkey = head(head(rem_jobs))
        return xal_st_fail_queued(tail(rem_jobs), reason, map_put(res_map, jkey, [-1, "", ("lean worker crashed: " + str(reason))]))

# Builds the live-worker PID membership set used to filter monitor `down` notices in xal-st-pool-loop.
def xal_st_init_live(pids, m):
    if (pids is None):
        return m
    else:
        return xal_st_init_live(tail(pids), map_put(m, head(pids), True))

# Coordinator loop collecting Lean worker results, dispatching queued jobs, and draining monitored actor `down` notices before exit.
# !caps: !actors
def xal_st_pool_loop(rem_jobs, pending, alive, res_map, active, live):
    if ((pending <= 0) and (alive <= 0)):
        return res_map
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("down"))):
            wpid = nth(1, msg)
            if (not (wpid in live)):
                return xal_st_pool_loop(rem_jobs, pending, alive, res_map, active, live)
            else:
                reason = nth(2, msg)
                jkey = active.get(wpid)
                nlive = map_del(live, wpid)
                nalive = al_wrap((alive - 1))
                if (jkey is None):
                    return xal_st_pool_loop(rem_jobs, pending, nalive, res_map, active, nlive)
                else:
                    nactive = (map_del(active, wpid) if (wpid in active) else active)
                    nrmap = map_put(res_map, jkey, [-1, "", ("lean worker crashed: " + str(reason))])
                    npend = al_wrap((pending - 1))
                    if ((npend <= 0) and pairp(rem_jobs)):
                        return xal_st_pool_loop(None, 0, nalive, xal_st_fail_queued(rem_jobs, reason, nrmap), nactive, nlive)
                    else:
                        return xal_st_pool_loop(rem_jobs, npend, nalive, nrmap, nactive, nlive)
        elif (pairp(msg) and (nth(0, msg) in live)):
            wpid = nth(0, msg)
            jkey = nth(1, msg)
            ex = nth(2, msg)
            nactive = (map_del(active, wpid) if (wpid in active) else active)
            nrmap = map_put(res_map, jkey, ex)
            if (rem_jobs is None):
                send(wpid, None)
                return xal_st_pool_loop(None, al_wrap((pending - 1)), alive, nrmap, nactive, live)
            else:
                njob = head(rem_jobs)
                njkey = head(njob)
                send(wpid, njob)
                return xal_st_pool_loop(tail(rem_jobs), pending, alive, nrmap, map_put(nactive, wpid, njkey), live)
        else:
            return xal_st_pool_loop(rem_jobs, pending, alive, res_map, active, live)

# Runs a batch of Lean kernel check files in parallel across up to `max-jobs` monitored worker actors.
# !caps: (!actors !exec !try)
def xal_st_run_lean_pool(lean_bin, tmp_dir, jobs, max_jobs, threads, use_pre):
    if (jobs is None):
        return {}
    else:
        nw = xal_min2(max_jobs, xal_proper_list_len(jobs))
        pids = xal_st_spawn_lean_workers(self(), lean_bin, tmp_dir, threads, use_pre, nw, None)
        live0 = xal_st_init_live(pids, {})
        rem, pend, active = xal_st_dispatch_init(pids, jobs, 0, {})
        return xal_st_pool_loop(rem, pend, nw, {}, active, live0)

# Gathers all `(key path)` Lean execution jobs from prepared self-test suites tagged `'run`.
def xal_st_collect_jobs(preps, acc):
    if (preps is None):
        return reverse(acc)
    else:
        p = head(preps)
        if al_eq(al_at(p, 0), sym("run")):
            return xal_st_collect_jobs(tail(preps), xal_rev_append(al_at(p, 1), acc))
        else:
            return xal_st_collect_jobs(tail(preps), acc)

# Prepares the core live-kernel self-test covering maps, pure-Int companions, mutual recursion, and algebraic laws.
# !caps: !fs
def xal_st_prep_live(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(defun env-put (env k v) (if (symbolp k) (map-put env k v) env))\n" + "(defun env-get (env k) (if (symbolp k) (map-get env k) nil))\n" + "(defun poly-factored (a b c) (* a (+ b c)))\n" + "(defun poly-expanded (a b c) (+ (* a b) (* a c)))\n" + "(defun list-rev-acc (xs acc)\n" + "  (if (null xs) acc (list-rev-acc (cdr xs) (cons (car xs) acc))))\n" + "(defun list-rev (xs) (list-rev-acc xs nil))\n" + "(defun even-p (n) (if (<= n 0) t (odd-p (- n 1))))\n" + "(defun odd-p (n) (if (<= n 0) nil (even-p (- n 1))))\n" + "(bidi-law mul-distrib (x y z) (* x (+ y z)) (+ (* x y) (* x z)))\n" + "(law sub-add-cancel (x y) (- (+ x y) y) x)\n" + "(law car-cons (a b) (car (cons a b)) a)\n" + "(law cdr-cons (a b) (cdr (cons a b)) b)\n" + "(law append-nil-l (xs) (append nil xs) xs)\n" + "(law if-true (a b) (if t a b) a)\n")
        pres = xal_parse_lisp(src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, lcnt = xal_translate_program_opts(tail(pres), "SelfTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                lpath = (tmp_dir + "/live.lean")
                extra_checks = ("\n-- Live kernel theorem checks on extracted defs\n" + "theorem st_poly_eq (a b c : Int) : SelfTest.poly_expanded_int a b c = SelfTest.poly_factored_int a b c := by\n" + "  simp [SelfTest.poly_expanded_int, SelfTest.poly_factored_int, Int.mul_add]\n" + "theorem st_env_same (env v : SelfTest.AVal) (s : String) : SelfTest.env_get (SelfTest.env_put env (.sym s) v) (.sym s) = v := by\n" + "  cases env <;> simp [SelfTest.env_get, SelfTest.env_put]\n" + "theorem st_even_4 : SelfTest.even_p 10 (.int 4) = SelfTest.aTrue := by rfl\n" + "theorem st_rev_123 : SelfTest.list_rev 10 (SelfTest.aList [.int 1, .int 2, .int 3]) = SelfTest.aList [.int 3, .int 2, .int 1] := by rfl\n" + "#print axioms SelfTest.law_mul_distrib\n" + "#print axioms SelfTest.law_sub_add_cancel\n" + "#print axioms SelfTest.law_car_cons\n" + "#print axioms st_poly_eq\n" + "#print axioms st_env_same\n")
                full_lean = (lean_code + extra_checks)
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                write_file(lpath, full_lean)
                return [sym("run"), [["live", lpath]], [lpath, dcnt, lcnt, no_sorry_src]]

# Evaluates the Lean kernel output of the core live self-test and reports zero-sorry verification status.
# !caps: (!io !exec)
def xal_st_finish_live(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("live-lean4-kernel")
    elif al_eq(tag, sym("done")):
        return xal_st_report("live-lean4-kernel", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        dcnt = al_at(st, 1)
        lcnt = al_at(st, 2)
        no_sorry_src = al_at(st, 3)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "live", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        pass_ = ((no_sorry_ax if al_truthy(no_sorry_src) else None) if al_num_eq(rc, 0) else None)
        return xal_st_report("live-lean4-kernel", pass_, (
            ("exit=0 sorry=0 defuns=" + str(dcnt) + " lean_lines=" + str(lcnt) + " bin=" + lean_bin)
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " err=" + err + " out=" + out)
        ))

# Prepares the typed self-test covering structs, `fdiv`/`fmod`, fixnum wrapping, UTF-8 indexing, and map equality.
# !caps: !fs
def xal_st_prep_typed(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(defstruct tseg (a tfpt) (b tfpt))\n" + "(defstruct tfpt (x f64) (y f64))\n" + "(defstruct tpoint (x i64) (y i64))\n" + "(defstruct tbox (val i64))\n" + "(struct tpair (fst i64) (snd i64))\n" + "(def nested-keys ()\n" + "  (let* ((k (map 'a 1 'b 2)) (other (map 'b 2 'a 1))\n" + "         (m (map k 7)) (updated (put m other 8)))\n" + "    (list (get m other) (has m other) (len updated) (get updated k)\n" + "          (len (del m other)) (length (member other (list k)))\n" + "          (cdr (assoc other (list (cons k 7)))))))\n" + "(defun tadd ((x i64) (y i64)) -> i64 (+ x y))\n" + "(defun tdiv ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (/ a b))\n" + "(defun tmod ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (mod a b))\n" + "(defun safe-div ((a i64) (b i64)) -> i64 (if (= b 0) 0 (/ a b)))\n" + "(defun tfxadd ((x i64) (y i64)) -> i64 (fx+ x y))\n" + "(defun tplet (x) (let ((x 1) (y x)) (+ x y)))\n" + "(defun tfpt-swap ((p tfpt)) -> tfpt (make-tfpt (tfpt-y p) (tfpt-x p)))\n" + "(defun tclamp ((x i64) (lo i64) (hi i64)) -> i64 (if (< x lo) lo (if (> x hi) hi x)))\n" + "(defun tin-range ((x i64) (lo i64) (hi i64)) -> bool (and (<= lo x) (<= x hi)))\n" + "(defun-local tpt-sum ((p tpoint)) -> i64 (tadd (tpoint-x p) (tpoint-y p)))\n" + "(def tpair-sum ((p tpair)) -> i64 (tadd (tpair-fst p) (tpair-snd p)))\n" + "(def- short-demo (s xs)\n" + "  (bind (a b) (values (len s) (byte s 0))\n" + "    (let* ((m0 (map \"k\" a))\n" + "           (m1 (put m0 \"b\" b))\n" + "           (m2 (del m1 \"b\"))\n" + "           (s1 (cat (sub s 0 2) (str (+ a (int 3))))))\n" + "      (if (has m2 \"k\")\n" + "        (list (get m2 \"k\") (at xs 0) (sym s1) (len (map)) (put xs 0 99))\n" + "        nil))))\n")
        pres = xal_parse_lisp(src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, lcnt = xal_translate_program_opts(tail(pres), "TypedTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                lpath = (tmp_dir + "/typed.lean")
                has_doc = xal_str_contains_p(lean_code, "/-- Alien type: (x : Int) -> (y : Int) -> Int -/")
                has_struct = xal_str_contains_p(lean_code, "structure Tpoint where")
                has_box = xal_str_contains_p(lean_code, "structure Tbox where")
                has_pair = xal_str_contains_p(lean_code, "structure Tpair where")
                extra_checks = ("\n-- Typed native Lean 4 kernel checks\n" + "example : TypedTest.Tpoint := { x := 3, y := 4 }\n" + "example : TypedTest.Tbox := { val := 42 }\n" + "example : TypedTest.Tpair := { fst := 1, snd := 2 }\n" + "theorem st_tadd_comm (x y : Int) : TypedTest.tadd_typed x y = TypedTest.tadd_typed y x := by\n" + "  simp [TypedTest.tadd_typed]; omega\n" + "theorem st_tclamp_bounds (x lo hi : Int) (h : lo <= hi) :\n" + "    lo <= TypedTest.tclamp_typed x lo hi ∧ TypedTest.tclamp_typed x lo hi <= hi := by\n" + "  simp [TypedTest.tclamp_typed]; split <;> (try split) <;> omega\n" + "theorem st_tin_range (x lo hi : Int) : TypedTest.tin_range_typed x lo hi = true <-> (lo <= x ∧ x <= hi) := by\n" + "  simp [TypedTest.tin_range_typed]\n" + "theorem st_tpoint_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n" + "    TypedTest.tpt_sum (TypedTest.make_tpoint (.int a) (.int b)) = .int (a + b) := by\n" + "  have h1 : -9223372036854775808 ≤ a := by omega\n" + "  have h2 : a ≤ 9223372036854775807 := by omega\n" + "  have h3 : -9223372036854775808 ≤ b := by omega\n" + "  have h4 : b ≤ 9223372036854775807 := by omega\n" + "  simp [TypedTest.tpt_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n" + "theorem st_tpair_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n" + "    TypedTest.tpair_sum (TypedTest.make_tpair (.int a) (.int b)) = .int (a + b) := by\n" + "  have h1 : -9223372036854775808 ≤ a := by omega\n" + "  have h2 : a ≤ 9223372036854775807 := by omega\n" + "  have h3 : -9223372036854775808 ≤ b := by omega\n" + "  have h4 : b ≤ 9223372036854775807 := by omega\n" + "  simp [TypedTest.tpair_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n" + "theorem st_short_demo :\n" + "    TypedTest.short_demo (.str \"ABC\") (.vec [.int 7]) =\n" + "      TypedTest.aList [.int 3, .int 7, .sym \"ab6\", .int 0, .vec [.int 99]] := by\n" + "  decide\n" + "theorem st_fdiv_neg : TypedTest.tdiv_typed 7 (-2) = -4 ∧ TypedTest.tmod_typed 7 (-2) = -1 := by decide\n" + "theorem st_safe_div : TypedTest.safe_div_typed 7 (-2) = -4 ∧ TypedTest.safe_div_typed 7 0 = 0 := by decide\n" + "theorem st_div0_err : TypedTest.aDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aMod (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxMod (.int 7) (.int 0) = .err \"div0\" := by decide\n" + "theorem st_i64vec_disjoint : TypedTest.aI64VecP (.vec [.str \"a\"]) = .nil ∧ TypedTest.aVecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = .nil ∧ TypedTest.aI64VecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = TypedTest.aTrue := by decide\n" + "theorem st_neg_idx_set : TypedTest.aVecSet (.vec [.int 1, .int 2]) (.int (-1)) (.int 9) = .vec [.int 1, .int 9] ∧ TypedTest.aI64VecRef (TypedTest.aI64VecSet (TypedTest.aI64VecMake (.int 3) (.int 1)) (.int (-1)) (.int 7)) (.int (-1)) = .int 7 := by decide\n" + "theorem st_i64vec_sum_exact : TypedTest.aI64VecSum (TypedTest.aI64VecFromList (TypedTest.aList [.int 1152921504606846975, .int 1])) = .int 1152921504606846976 := by decide\n" + "open TypedTest in\n" + "theorem st_f32_int_single_round :\n" + "    aValToF32Bits (.int 9007199791611904) = 1509949440 ∧\n" + "    aValToF32Bits (.int (-9007199791611905)) = 3657433089 ∧\n" + "    aPut (aF32VecMake (.int 1) (.int 0)) (.int 0) (.int 9007199791611905) = .f32vec [1509949441] := by decide\n" + "theorem st_utf8_bytes : TypedTest.aLen (.str \"\\u00e9\") = .int 2 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 0) = .int 195 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 1) = .int 169 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int (-1)) = .int 169 ∧ TypedTest.aSubstring (.str \"\\u00e9a\") (.int 0) (.int 2) = .str \"\\u00e9\" := by decide\n" + "theorem st_eq_heap_err : TypedTest.aEq (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = .err \"eq-heap\" ∧ TypedTest.aEq (.int 1152921504606846976) (.int 1152921504606846976) = .err \"eq-bigint\" ∧ TypedTest.aEqual (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = TypedTest.aTrue := by simp\n" + "theorem st_map_eq_order : TypedTest.aEqual (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"a\") (.int 1)) (.sym \"b\") (.int 2)) (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"b\") (.int 2)) (.sym \"a\") (.int 1)) = TypedTest.aTrue := by simp\n" + "open TypedTest in\n" + "theorem st_extracted_nested_keys : nested_keys = aList [.int 7, aTrue, .int 1, .int 8, .int 0, .int 1, .int 7] := by simp [nested_keys]\n" + "#print axioms st_extracted_nested_keys\n" + "theorem st_fx_bigint_err : TypedTest.aFxAdd (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" ∧ TypedTest.aFxLt (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" := by decide\n" + "theorem st_fx_wrap : TypedTest.tfxadd_typed 1152921504606846975 1 = -1152921504606846976 := by decide\n" + "theorem st_plet_par : TypedTest.tplet_int 10 = 11 := by rfl\n" + "theorem st_at_str_byte : TypedTest.aAt (.str \"ABC\") (.int 0) = .int 65 ∧ TypedTest.aAt (.str \"ABC\") (.int (-1)) = .int 67 := by decide\n" + "theorem st_map_overwrite_len : TypedTest.aMapLen (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.str \"k\") (.int 1)) (.str \"k\") (.int 2)) = .int 1 := by rfl\n" + "#print axioms st_tadd_comm\n" + "#print axioms st_tclamp_bounds\n" + "#print axioms st_tpoint_sum\n" + "#print axioms st_tpair_sum\n" + "#print axioms st_short_demo\n" + "#print axioms st_fdiv_neg\n" + "#print axioms st_safe_div\n" + "#print axioms st_div0_err\n" + "#print axioms st_i64vec_disjoint\n" + "#print axioms st_neg_idx_set\n" + "#print axioms st_i64vec_sum_exact\n" + "#print axioms st_f32_int_single_round\n" + "#print axioms st_utf8_bytes\n" + "#print axioms st_eq_heap_err\n" + "#print axioms st_map_eq_order\n" + "#print axioms st_fx_bigint_err\n" + "#print axioms st_fx_wrap\n" + "#print axioms st_plet_par\n" + "#print axioms st_at_str_byte\n" + "#print axioms st_map_overwrite_len\n")
                full_lean = (lean_code + extra_checks)
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                write_file(lpath, full_lean)
                return [
                    sym("run"),
                    [["typed", lpath]],
                    [lpath, dcnt, lcnt, has_doc, has_struct, has_box, has_pair, no_sorry_src]
                ]

# Verifies Lean kernel acceptance, emitted doc/structure signatures, and zero-sorry status for the typed suite.
# !caps: (!io !exec)
def xal_st_finish_typed(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("typed-lean4-kernel")
    elif al_eq(tag, sym("done")):
        return xal_st_report("typed-lean4-kernel", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        dcnt = al_at(st, 1)
        lcnt = al_at(st, 2)
        has_doc = al_at(st, 3)
        has_struct = al_at(st, 4)
        has_box = al_at(st, 5)
        has_pair = al_at(st, 6)
        no_sorry_src = al_at(st, 7)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "typed", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        pass_ = (
            (
                (
                    (
                        ((no_sorry_ax if al_truthy(no_sorry_src) else None) if al_truthy(has_pair) else None)
                        if al_truthy(has_box)
                        else None
                    )
                    if al_truthy(has_struct)
                    else None
                )
                if al_truthy(has_doc)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("typed-lean4-kernel", pass_, (
            ("exit=0 sorry=0 typed_defuns=" + str(dcnt) + " lean_lines=" + str(lcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " has_doc=" + ("t" if al_truthy(has_doc) else "nil") + " has_struct=" + ("t" if al_truthy(has_struct) else "nil") + " has_box=" + ("t" if al_truthy(has_box) else "nil") + " has_pair=" + ("t" if al_truthy(has_pair) else "nil") + " err=" + err + " out=" + out)
        ))

# Prepares the contract auto-proof self-test covering 11 `requires`/`ensures` theorems over ints, lists, and `i64-vec`.
# !caps: !fs
def xal_st_prep_contracts(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def abs-val ((x i64)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (< x 0) (- 0 x) x))\n" + "(def max2 ((a i64) (b i64)) -> i64\n" + "  (ensures (and (>= result a) (>= result b)))\n" + "  (if (>= a b) a b))\n" + "(def half-nonneg ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (ensures (>= result 0))\n" + "  (/ n 2))\n" + "(def plet-contract ((x i64)) -> i64\n" + "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n" + "  (let ((x 1) (y x)) (+ x y)))\n" + "(def sum-pos ((v i64-vec)) -> i64\n" + "  (ensures (>= (i64-vec-len v) 0))\n" + "  (i64-vec-sum v))\n" + "(def make-len ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 33554432)))\n" + "  (ensures (= result n))\n" + "  (i64-vec-len (i64-vec-make n 7)))\n" + "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n" + "  (requires (and (>= i 0) (< i (i64-vec-len v))))\n" + "  (ensures (= result (i64-vec-len v)))\n" + "  (i64-vec-len (i64-vec-set v i x)))\n" + "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n" + "  (requires (> (i64-vec-len v) 0))\n" + "  (ensures (= result x))\n" + "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n" + "(def list-nonneg ((xs (list i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (length xs))\n" + "(def list-empty-len ((xs (list i64))) -> i64\n" + "  (requires (null xs))\n" + "  (ensures (= result 0))\n" + "  (len xs))\n" + "(def vec-smoke ((xs i64-vec) (_fv f64-vec)) -> i64\n" + "  (+ (i64-vec-len xs) (i64-vec-sum xs)))\n" + "(def vec-ops-smoke ()\n" + "  (let* ((v0 (i64-vec-make 3 9223372036854775807))\n" + "         (v1 (i64-vec-set v0 1 -9223372036854775808))\n" + "         (v2 (i64-vec-from-list '(1 -9223372036854775808 9223372036854775807))))\n" + "    (list (i64-vecp v1) (i64-vec-ref v1 1) (i64-vec-sum v2))))\n")
        pres = xal_parse_lisp(src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, lcnt = xal_translate_program_opts(tail(pres), "ContractsTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                lpath = (tmp_dir + "/contracts.lean")
                has_clamp = xal_str_contains_p(lean_code, "theorem clamp_spec")
                has_abs = xal_str_contains_p(lean_code, "theorem abs_val_spec")
                has_max2 = xal_str_contains_p(lean_code, "theorem max2_spec")
                has_half = xal_str_contains_p(lean_code, "theorem half_nonneg_spec")
                has_plet = xal_str_contains_p(lean_code, "theorem plet_contract_spec")
                has_sumpos = xal_str_contains_p(lean_code, "theorem sum_pos_spec")
                has_makelen = xal_str_contains_p(lean_code, "theorem make_len_spec")
                has_setlen = xal_str_contains_p(lean_code, "theorem set_len_spec")
                has_refset = xal_str_contains_p(lean_code, "theorem ref_set_same_spec")
                has_listnn = xal_str_contains_p(lean_code, "theorem list_nonneg_spec")
                has_listemp = xal_str_contains_p(lean_code, "theorem list_empty_len_spec")
                has_axioms = xal_str_contains_p(lean_code, "#print axioms clamp_spec")
                extra_checks = ("\n-- Contract auto-proof axiom verification\n" + "#print axioms ContractsTest.clamp_spec\n" + "#print axioms ContractsTest.abs_val_spec\n" + "#print axioms ContractsTest.max2_spec\n" + "#print axioms ContractsTest.half_nonneg_spec\n" + "#print axioms ContractsTest.plet_contract_spec\n" + "#print axioms ContractsTest.sum_pos_spec\n" + "#print axioms ContractsTest.make_len_spec\n" + "#print axioms ContractsTest.set_len_spec\n" + "#print axioms ContractsTest.ref_set_same_spec\n" + "#print axioms ContractsTest.list_nonneg_spec\n" + "#print axioms ContractsTest.list_empty_len_spec\n" + "theorem st_vec_smoke : ContractsTest.vec_smoke (ContractsTest.aI64VecFromList (ContractsTest.aList [.int 1, .int 2, .int 3])) .nil = .int 9 := by rfl\n")
                full_lean = (lean_code + extra_checks)
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                write_file(lpath, full_lean)
                return [
                    sym("run"),
                    [["contracts", lpath]],
                    [
                        lpath,
                        dcnt,
                        lcnt,
                        has_clamp,
                        has_abs,
                        has_max2,
                        has_half,
                        has_plet,
                        has_sumpos,
                        has_makelen,
                        has_setlen,
                        has_refset,
                        has_listnn,
                        has_listemp,
                        has_axioms,
                        no_sorry_src
                    ]
                ]

# Verifies all 11 auto-proved `_spec` theorems pass Lean with zero `sorryAx` and zero warnings.
# !caps: (!io !exec)
def xal_st_finish_contracts(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("contracts-lean4-auto-proof")
    elif al_eq(tag, sym("done")):
        return xal_st_report("contracts-lean4-auto-proof", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        dcnt = al_at(st, 1)
        lcnt = al_at(st, 2)
        has_clamp = al_at(st, 3)
        has_abs = al_at(st, 4)
        has_max2 = al_at(st, 5)
        has_half = al_at(st, 6)
        has_plet = al_at(st, 7)
        has_sumpos = al_at(st, 8)
        has_makelen = al_at(st, 9)
        has_setlen = al_at(st, 10)
        has_refset = al_at(st, 11)
        has_listnn = al_at(st, 12)
        has_listemp = al_at(st, 13)
        has_axioms = al_at(st, 14)
        no_sorry_src = al_at(st, 15)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "contracts", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        no_warn = xal_st_no_warn_p(out, err)
        pass_ = (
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
                                                            ((no_warn if al_truthy(no_sorry_ax) else None) if al_truthy(no_sorry_src) else None)
                                                            if al_truthy(has_axioms)
                                                            else None
                                                        )
                                                        if al_truthy(has_listemp)
                                                        else None
                                                    )
                                                    if al_truthy(has_listnn)
                                                    else None
                                                )
                                                if al_truthy(has_refset)
                                                else None
                                            )
                                            if al_truthy(has_setlen)
                                            else None
                                        )
                                        if al_truthy(has_makelen)
                                        else None
                                    )
                                    if al_truthy(has_sumpos)
                                    else None
                                )
                                if al_truthy(has_plet)
                                else None
                            )
                            if al_truthy(has_half)
                            else None
                        )
                        if al_truthy(has_max2)
                        else None
                    )
                    if al_truthy(has_abs)
                    else None
                )
                if al_truthy(has_clamp)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("contracts-lean4-auto-proof", pass_, (
            ("exit=0 sorry=0 theorems=11 defuns=" + str(dcnt) + " lean_lines=" + str(lcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " clamp=" + ("t" if al_truthy(has_clamp) else "nil") + " abs=" + ("t" if al_truthy(has_abs) else "nil") + " max2=" + ("t" if al_truthy(has_max2) else "nil") + " half=" + ("t" if al_truthy(has_half) else "nil") + " plet=" + ("t" if al_truthy(has_plet) else "nil") + " sumpos=" + ("t" if al_truthy(has_sumpos) else "nil") + " makelen=" + ("t" if al_truthy(has_makelen) else "nil") + " setlen=" + ("t" if al_truthy(has_setlen) else "nil") + " refset=" + ("t" if al_truthy(has_refset) else "nil") + " listnn=" + ("t" if al_truthy(has_listnn) else "nil") + " listemp=" + ("t" if al_truthy(has_listemp) else "nil") + " axioms=" + ("t" if al_truthy(has_axioms) else "nil") + " no_sorry=" + ("t" if al_truthy(no_sorry_src) else "nil") + " no_warn=" + ("t" if al_truthy(no_warn) else "nil") + " err=" + err + " out=" + out)
        ))

# Prepares the inductive ADT self-test verifying `Expr` emission, structural recursion, `t`/`else` wildcards, and `_spec`.
# !caps: !fs
def xal_st_prep_adt(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit n) n)\n" + "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" + "(def size-expr ((e Expr)) -> i64\n" + "  (ensures (>= result 1))\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    ((Add a b) (+ 1 (+ (size-expr a) (size-expr b))))))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    (t 0)))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Add _ _) 1)\n" + "    (else 0)))\n" + "(def sample-expr () -> Expr\n" + "  (Add (Lit 2) (Lit 3)))\n")
        pres = xal_parse_lisp(src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, lcnt = xal_translate_program_opts(tail(pres), "AdtTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                lpath = (tmp_dir + "/adt.lean")
                has_ind = xal_str_contains_p(lean_code, "inductive Expr")
                has_eval = xal_str_contains_p(lean_code, "def eval_expr_typed")
                has_spec = xal_str_contains_p(lean_code, "theorem size_expr_spec")
                extra_checks = ("\n-- Live ADT inductive + structural induction kernel checks\n" + "theorem st_eval_expr_typed : AdtTest.eval_expr_typed AdtTest.sample_expr_typed = 5 := by rfl\n" + "theorem st_eval_expr_aval : AdtTest.eval_expr 10 AdtTest.sample_expr = .int 5 := by rfl\n" + "theorem st_size_expr_typed : AdtTest.size_expr_typed (.add (.lit 1) (.add (.lit 2) (.lit 3))) = 5 := by rfl\n" + "theorem st_wild_t : AdtTest.is_lit_typed AdtTest.sample_expr_typed = 0 ∧ AdtTest.is_lit AdtTest.sample_expr = .int 0 := by decide\n" + "theorem st_wild_else : AdtTest.is_add_typed (.lit 9) = 0 ∧ AdtTest.is_add (.vec [.err \"__data_4:expr:lit\", .int 9]) = .int 0 := by decide\n" + "#print axioms AdtTest.size_expr_spec\n" + "#print axioms st_eval_expr_typed\n" + "#print axioms st_eval_expr_aval\n" + "#print axioms st_wild_t\n" + "#print axioms st_wild_else\n")
                full_lean = (lean_code + extra_checks)
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                write_file(lpath, full_lean)
                return [sym("run"), [["adt", lpath]], [lpath, dcnt, lcnt, has_ind, has_eval, has_spec, no_sorry_src]]

# Verifies Lean kernel acceptance and zero-sorry proofs for the inductive ADT self-test.
# !caps: (!io !exec)
def xal_st_finish_adt(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("adt-inductive-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("adt-inductive-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        dcnt = al_at(st, 1)
        lcnt = al_at(st, 2)
        has_ind = al_at(st, 3)
        has_eval = al_at(st, 4)
        has_spec = al_at(st, 5)
        no_sorry_src = al_at(st, 6)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "adt", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        pass_ = (
            (
                (
                    ((no_sorry_ax if al_truthy(no_sorry_src) else None) if al_truthy(has_spec) else None)
                    if al_truthy(has_eval)
                    else None
                )
                if al_truthy(has_ind)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("adt-inductive-lean4", pass_, (
            ("exit=0 sorry=0 inductive=Expr defuns=" + str(dcnt) + " lean_lines=" + str(lcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " ind=" + ("t" if al_truthy(has_ind) else "nil") + " eval=" + ("t" if al_truthy(has_eval) else "nil") + " spec=" + ("t" if al_truthy(has_spec) else "nil") + " no_sorry=" + ("t" if al_truthy(no_sorry_src) else "nil") + " err=" + err + " out=" + out)
        ))

# Prepares the `decreases` self-test with valid `termination_by`/`fun_induction` proofs plus a non-terminating negative.
# !caps: !fs
def xal_st_prep_decreases(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(def sum-to ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def double-down ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (= result (* 2 n)))\n" + "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n" + "(def fact ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 1))\n" + "  (if (<= n 0) 1 (* n (fact (- n 1)))))\n")
        buggy_src = ("(def buggy-rec ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))\n")
        pres = xal_parse_lisp(src)
        bpres = xal_parse_lisp(buggy_src)
        if ((head(pres) is None) or (head(bpres) is None)):
            return [sym("done"), None, (tail(pres) if (head(pres) is None) else tail(bpres))]
        else:
            ok, lean_code, dcnt, lcnt = xal_translate_program_opts(tail(pres), "DecTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                bok, blean_code, _bdc, _blc = xal_translate_program_opts(tail(bpres), "BuggyTest", use_pre)
                if (bok is None):
                    return [sym("done"), None, blean_code]
                else:
                    lpath = (tmp_dir + "/decreases.lean")
                    bpath = (tmp_dir + "/decreases_invalid.lean")
                    has_term = xal_str_contains_p(lean_code, "termination_by")
                    has_sum = xal_str_contains_p(lean_code, "theorem sum_to_spec")
                    has_dbl = xal_str_contains_p(lean_code, "theorem double_down_spec")
                    has_fact = xal_str_contains_p(lean_code, "theorem fact_spec")
                    extra_checks = ("\n-- Live recursive termination_by + fun_induction kernel checks\n" + "theorem st_sum_to_5 : DecTest.sum_to_typed 5 = 15 := by simp [DecTest.sum_to_typed]\n" + "theorem st_double_down_4 : DecTest.double_down_typed 4 = 8 := by simp [DecTest.double_down_typed]\n" + "theorem st_fact_5 : DecTest.fact_typed 5 = 120 := by simp [DecTest.fact_typed]\n" + "#print axioms DecTest.sum_to_spec\n" + "#print axioms DecTest.double_down_spec\n" + "#print axioms DecTest.fact_spec\n")
                    full_lean = (lean_code + extra_checks)
                    no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                    write_file(lpath, full_lean)
                    write_file(bpath, blean_code)
                    return [
                        sym("run"),
                        [["decreases", lpath], ["decreases_invalid", bpath]],
                        [lpath, bpath, dcnt, lcnt, has_term, has_sum, has_dbl, has_fact, no_sorry_src]
                    ]

# Verifies that valid `decreases` proofs pass Lean and that the non-terminating negative is rejected by the kernel.
# !caps: (!io !exec)
def xal_st_finish_decreases(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("recursive-decreases-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("recursive-decreases-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        bpath = al_at(st, 1)
        dcnt = al_at(st, 2)
        lcnt = al_at(st, 3)
        has_term = al_at(st, 4)
        has_sum = al_at(st, 5)
        has_dbl = al_at(st, 6)
        has_fact = al_at(st, 7)
        no_sorry_src = al_at(st, 8)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "decreases", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        bex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "decreases_invalid", bpath, use_pre)
        brc = nth(0, bex)
        buggy_rejected = al_bool((not al_num_eq(brc, 0)))
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        pass_ = (
            (
                (
                    (
                        (
                            ((buggy_rejected if al_truthy(no_sorry_ax) else None) if al_truthy(no_sorry_src) else None)
                            if al_truthy(has_fact)
                            else None
                        )
                        if al_truthy(has_dbl)
                        else None
                    )
                    if al_truthy(has_sum)
                    else None
                )
                if al_truthy(has_term)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("recursive-decreases-lean4", pass_, (
            ("exit=0 sorry=0 theorems=3 buggy_rejected=t defuns=" + str(dcnt) + " lean_lines=" + str(lcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " brc=" + str(brc) + " term=" + ("t" if al_truthy(has_term) else "nil") + " sum=" + ("t" if al_truthy(has_sum) else "nil") + " dbl=" + ("t" if al_truthy(has_dbl) else "nil") + " fact=" + ("t" if al_truthy(has_fact) else "nil") + " no_sorry=" + ("t" if al_truthy(no_sorry_src) else "nil") + " err=" + err + " out=" + out)
        ))

# Prepares the hardening self-test rejecting unsafe contracts/vectors/shadowing/collisions and proving hygiene positives.
# !caps: !fs
def xal_st_prep_hardening(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        reject_srcs = [
            "(defun bad-ens (x) (ensures (= result x)) x)",
            "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
            "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
            "(def bad-req-untyped (x) (requires (> x 0)) x)",
            "(def bad-bool-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
            "(def bad-bool-eqt ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
            "(def bad-bool-eqt2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-g ((x bool)) -> i64 (bad-bool-eqt2 x))",
            "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
            "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
            "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
            "(def bad-bool-and ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
            "(def bad-bool-or ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
            "(struct bcfg (flag bool)) (def bad-bool-structeq ((a bcfg) (b bcfg)) -> bool (ensures (not result)) (equal a b))",
            "(def need-pos ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (>= result 1)) (+ x 1)) (def bad-untyped-caller () (need-pos -5))",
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
            "(defstruct My-Pt (x i64)) (defstruct My_Pt (y i64))",
            "(data Option (NoneV) (SomeV (x i64))) (data Option-Val (Ov))",
            "(data Foo (Var-A)) (data Bar (Var_A))",
            "(defun my-fn (x) x) (defun my_fn (y) y)",
            "(defun dup-p (a-b a_b) (+ a-b a_b))",
            "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
            "(defun match-san-dup (e) (match e ((cons a-b a_b) a-b) (_ 0)))",
            "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
            "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
            "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
            "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
            "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
            "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
            "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
            "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
            "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
            "(def bad-iv-list () (i64-vec-from-list '(-9223372036854775809)))",
            "(def bad-iv-quoted () (i64-vec-from-list '((+ 1 2))))",
            "(def bad-i32-quoted () -> i64 (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '((+ 1 2)))))",
            "(def bad-u8-quoted () -> i64 (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '((+ 1 2)))))",
            "(def bad-f32-quoted () -> i64 (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '((+ 1 2)))))",
            "(def bad-i32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '(x))))",
            "(def bad-u8-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '(x))))",
            "(def bad-f32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '(x))))",
            "(def proc-wait ((x i64)) -> i64 x) (def use-pw () -> i64 (proc-wait 1))",
            "(def use-pr ((h i64)) (proc-read-line h))",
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
            "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
            "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
            "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
            "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
            "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
            "(def bad-parlet1b ((v i32-vec) (w i32-vec)) -> i64 (let ((v w) (m (i32-vec-len v))) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
            "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
            "(def bad-parlet2b ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
            "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
            "(def bad-parlet1-par ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (par-let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
            "(def bad-parlet-typed ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x str) n)) 0))",
            "(def bad-parlet-unknown ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x BogusTy) n)) 0))",
            "(def bad-parlet-dup ((n i64)) -> i64 (par-let ((x 1) (x 2)) x))",
            "(def bad-let-dup ((n i64)) -> i64 (let ((x 1) (x 2)) x))",
            "(def bad-parlet-bogus-untyped () (par-let (((x BogusTy) 123)) (+ x 1)))",
            "(def bad-parlet-bang-i64 ((n i64)) -> i64 (par-let (((x !i64) n)) x))",
            "(def bad-parlet-bang-i64-c ((n i64)) -> i64 (ensures (= result 1)) (par-let (((y !i64) 1)) y))",
            "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
            "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-t2 ((x Opt4)) -> i64 (match x ((or None4 t) 1) ((Some4 v) v)))",
            "(data Opt5 (None5) (Some5 (v i64))) (def bad-or-else ((x Opt5)) -> i64 (match x ((or None5 else) 1)))",
            "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
            "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
            "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((x 1)) (match v ((Wr8c (or (A8 x) (B8 y))) x) (_ 1))))",
            "(def bad-or-empty (p) (match p ((cons (or) y) y) (_ 0)))"
        ]
        all_rej = xal_st_all_rejected_p(reject_srcs)
        rej_cnt = xal_proper_list_len(reject_srcs)
        good_src = ("(data Option (NoneV) (SomeV (x i64)))\n" + "(def unwrap-or ((o Option) (d i64)) -> i64\n" + "  (match o (NoneV d) ((SomeV v) v)))\n" + "(def nonrec-inc ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (ensures (>= result 1))\n" + "  (+ n 1))\n" + "(def call-nonrec ((x i64)) -> i64\n" + "  (if (>= x 0) (nonrec-inc x) 0))\n" + "(def mb ((x i64)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (match (< x 1) (nil 0) (t 1)))\n" + "(def mb-aval (b)\n" + "  (match b (t 1) (_ 0)))\n" + "(def match-or ((x i64)) -> i64\n" + "  (ensures (or (= result 10) (= result 0)))\n" + "  (match x ((or 1 2) 10) (_ 0)))\n" + "(def match-or-nested (p)\n" + "  (match p ((cons (or 1 2) y) y) (_ 0)))\n" + "(def hy-temp ((__xal_m i64)) -> i64\n" + "  (match __xal_m (1 (+ __xal_m 10)) (_ __xal_m)))\n" + "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n" + "(def cond-else ((else bool)) -> i64\n" + "  (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n" + "(data WrapE (WrapElse (item i64)))\n" + "(def else-pat ((w WrapE)) -> i64\n" + "  (let ((else 1)) (match w ((WrapElse else) else))))\n" + "(def else-pat-id ((n i64)) -> i64\n" + "  (ensures (= result n)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n" + "(def else-top ((n i64)) -> i64\n" + "  (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n" + "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n" + "(data Wr10 (Wr10c (w W10)))\n" + "(def or-nested-bind ((v Wr10)) -> i64\n" + "  (let ((x 1)) (match v ((Wr10c (or (A10 x) (B10 x))) x) (_ 0))))\n" + "(def or-direct-bind ((w W10)) -> i64\n" + "  (let ((x 1)) (match w ((or (A10 x) (B10 x)) x) (C10 0))))\n" + "(def guarded-or-disjoint ((e W10)) -> i64\n" + "  (match e ((or (A10 x) (B10 x)) :when (> x 0) x) (_ 0)))\n" + "(def hy-local ((x-y i64)) -> i64\n" + "  (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n" + "(def hy-contract ((a-b i64)) -> i64\n" + "  (ensures (let ((a_b 16)) (= result a-b))) a-b)\n" + "(def f-kw ((noncomputable i64) (exists i64) (forall i64)) -> i64\n" + "  (ensures (= result (+ noncomputable (+ exists forall))))\n" + "  (+ noncomputable (+ exists forall)))\n" + "(def res-inc ((result i64)) -> i64\n" + "  (requires (>= result 0))\n" + "  (ensures (>= result 1))\n" + "  (+ result 1))\n" + "(def proc-item ((x i64)) -> i64\n" + "  (requires (>= x 0))\n" + "  (ensures (>= result 1))\n" + "  (+ x 1))\n" + "(def call-proc-item ((x i64)) -> i64\n" + "  (if (>= x 0) (proc-item x) 1))\n" + "(def ok-i32-quoted () -> i64\n" + "  (ensures (= result 3)) (i32-vec-len (i32-vec-from-list '(1 2 3))))\n" + "(def ok-u8-quoted () -> i64\n" + "  (ensures (= result 2)) (u8-vec-len (u8-vec-from-list '(7 255))))\n")
        pres = xal_parse_lisp(good_src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "HardTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                lpath = (tmp_dir + "/hardening.lean")
                has_opt = xal_str_contains_p(lean_code, "inductive OptionVal")
                has_bool_true = xal_str_contains_p(lean_code, "| true => 1")
                has_res_binder = xal_str_contains_p(lean_code, "let __xal_result := res_inc_typed __xal_var_result")
                extra_checks = ("\n-- Hardening F1/F2/F5/F6/F7 + W4 checks\n" + "theorem st_neg_vec_ref : HardTest.aVecRef (.vec [.int 10, .int 20]) (.int (-1)) = .int 20 ∧ HardTest.aVecRef (.vec [.int 10]) (.int (-2)) = .nil := by decide\n" + "theorem st_mb_true : HardTest.mb_typed 0 = 1 ∧ HardTest.mb_typed 5 = 0 := by decide\n" + "theorem st_mb_aval_strict : HardTest.mb_aval (.int 5) = .int 0 ∧ HardTest.mb_aval HardTest.aTrue = .int 1 := by decide\n" + "theorem st_match_or : HardTest.match_or_typed 1 = 10 ∧ HardTest.match_or_typed 2 = 10 ∧ HardTest.match_or_typed 3 = 0 ∧ HardTest.match_or (.int 2) = .int 10 ∧ HardTest.match_or (.int 3) = .int 0 := by decide\n" + "theorem st_match_or_nested : HardTest.match_or_nested (.pair (.int 2) (.int 42)) = .int 42 ∧ HardTest.match_or_nested (.pair (.int 9) (.int 42)) = .int 0 := by decide\n" + "theorem st_hy_temp : HardTest.hy_temp_typed 1 = 11 ∧ HardTest.hy_temp (.int 1) = .int 11 := by decide\n" + "theorem st_hy_local : HardTest.hy_local_typed 7 = 7 ∧ HardTest.hy_local (.int 7) = .int 7 ∧ HardTest.hy_local_int 7 = 7 := by decide\n" + "#print axioms HardTest.hy_contract_spec\n" + "#print axioms HardTest.string_identity_spec\n" + "theorem st_cond_else : HardTest.cond_else_typed false = 0 ∧ HardTest.cond_else .nil = .int 0 := by decide\n" + "theorem st_else_pat : HardTest.else_pat_typed (.wrapelse 99) = 99 ∧ HardTest.else_pat (.vec [.err \"__data_5:wrape:wrapelse\", .int 99]) = .int 99 := by decide\n" + "#print axioms HardTest.else_pat_id_spec\n" + "#print axioms HardTest.else_top_spec\n" + "theorem st_or_nested_bind : HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:a10\", .int 5]]) = .int 5 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:b10\", .int 6]]) = .int 6 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:c10\"]]) = .int 0 := by decide\n" + "theorem st_or_direct_bind : HardTest.or_direct_bind_typed (.a10 5) = 5 ∧ HardTest.or_direct_bind_typed (.b10 6) = 6 ∧ HardTest.or_direct_bind_typed .c10 = 0 := by decide\n" + "theorem st_guarded_or_disjoint : HardTest.guarded_or_disjoint_typed (.a10 5) = 5 ∧ HardTest.guarded_or_disjoint_typed (.b10 (-2)) = 0 ∧ HardTest.guarded_or_disjoint_typed (.b10 3) = 3 := by decide\n" + "#print axioms HardTest.cond_else_spec\n" + "#print axioms HardTest.nonrec_inc_spec\n" + "#print axioms HardTest.mb_spec\n" + "#print axioms HardTest.match_or_spec\n" + "#print axioms HardTest.f_kw_spec\n" + "#print axioms HardTest.res_inc_spec\n" + "#print axioms HardTest.proc_item_spec\n" + "#print axioms HardTest.ok_i32_quoted_spec\n" + "#print axioms HardTest.ok_u8_quoted_spec\n" + "theorem st_proc_item : HardTest.call_proc_item_typed 4 = 5 ∧ HardTest.call_proc_item_typed (-3) = 1 := by decide\n")
                full_lean = (lean_code + extra_checks)
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                write_file(lpath, full_lean)
                return [
                    sym("run"),
                    [["hardening", lpath]],
                    [lpath, dcnt, all_rej, rej_cnt, has_opt, has_bool_true, has_res_binder, no_sorry_src]
                ]

# Evaluates negative rejections and live Lean kernel proofs for the F1–F7/W4 hardening suite.
# !caps: (!io !exec)
def xal_st_finish_hardening(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("hardening-f1-f7-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("hardening-f1-f7-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        dcnt = al_at(st, 1)
        all_rej = al_at(st, 2)
        rej_cnt = al_at(st, 3)
        has_opt = al_at(st, 4)
        has_bool_true = al_at(st, 5)
        has_res_binder = al_at(st, 6)
        no_sorry_src = al_at(st, 7)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "hardening", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        pass_ = (
            (
                (
                    (
                        ((no_sorry_ax if al_truthy(no_sorry_src) else None) if al_truthy(has_res_binder) else None)
                        if al_truthy(has_bool_true)
                        else None
                    )
                    if al_truthy(has_opt)
                    else None
                )
                if al_num_eq(rc, 0)
                else None
            )
            if al_truthy(all_rej)
            else None
        )
        return xal_st_report("hardening-f1-f7-lean4", pass_, (
            ("exit=0 sorry=0 rejected=" + str(rej_cnt) + " defuns=" + str(dcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " rej=" + ("t" if al_truthy(all_rej) else "nil") + " opt=" + ("t" if al_truthy(has_opt) else "nil") + " btrue=" + ("t" if al_truthy(has_bool_true) else "nil") + " resb=" + ("t" if al_truthy(has_res_binder) else "nil") + " err=" + err + " out=" + out)
        ))

# Prepares the Sprint 2–4 parity self-test covering modules, capabilities, generics, `:when` guards, and packed vectors.
# !caps: !fs
def xal_st_prep_sprint234(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        reject_srcs = [
            "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
            "(def bad-dyn-caller ((x i64)) -> i64 (dyn-eff x)) (def dyn-eff ((x i64)) -> i64 !dyn (print x) x)",
            "(def bad-pure ((x i64)) -> i64 !pure x)",
            "(def bad-cap ((x i64)) -> i64 !bogus x)",
            "(def bad-mix ((x i64)) -> i64 (!pure !io) x)",
            "(def bad-when ((x i64)) -> i64 (match x (_ :when (> x 0)) (_ 0)))",
            "(def bad-dup-when ((p)) (match p ((cons x x) :when (> x 0) x) (_ 0)))",
            "(module ../evil (defun f (x) x))",
            "(module a (export ghost) (defun x () 1))",
            "(module a (import a) (defun x () 1))",
            "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
            "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
            "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
            "(module a (export f) (defun f () 1)) (def g () (a/f))",
            "(def bad-i32-oob ((v !i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 99))",
            "(def bad-u8-oob ((v !u8-vec)) -> i64 (u8-vec-ref v 0))",
            "(def bad-i32-add ((a !i32-vec) (b !i32-vec)) -> !i32-vec (i32-vec-add a b))",
            "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
            "(def bad-u8-find ((v !u8-vec)) -> i64 (u8-vec-find v 65 -1))",
            "(def eff (x) !io (print x)) (def leak-fn () eff)",
            "(def leak-bi () sys-exec)",
            "(def eff (x) !io (print x)) (def leak-let () (let ((eff 1)) eff) eff)",
            "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
            "(def eff (x) !io (print x)) (def leak-par2 () (par-let ((eff 1) (y eff)) y))",
            "(def bad-fut () (future 1))",
            "(def bad-frc (h) (force h))",
            "(def bad-futp (x) (futurep x))",
            "(def bad-pmv (f v) (pmap-vec f v))",
            "(def bad-pfold (f c i xs) (pfold f c i xs))",
            "(def leak-frc () force)",
            "(def leak-pmv () pmap-vec)"
        ]
        all_rej = xal_st_all_rejected_p(reject_srcs)
        rej_cnt = xal_proper_list_len(reject_srcs)
        pure_err_ok = (
            lambda p1, p2:
                (
                    (
                        (
                            lambda ok1, msg1, _dc1, _lc1:
                                (
                                    lambda ok2, msg2, _dc2, _lc2:
                                        (
                                            (
                                                (
                                                    xal_str_contains_p(msg2, "!pure is removed")
                                                    if al_truthy(xal_str_contains_p(msg1, "!pure is removed"))
                                                    else None
                                                )
                                                if (ok2 is None)
                                                else None
                                            )
                                            if (ok1 is None)
                                            else None
                                        )
                                )(*(xal_translate_program(tail(p2), "RejMix")))
                        )(*(xal_translate_program(tail(p1), "RejPure")))
                        if al_truthy(head(p2))
                        else None
                    )
                    if al_truthy(head(p1))
                    else None
                )
        )(xal_parse_lisp("(def bad-pure ((x i64)) -> i64 !pure x)"), xal_parse_lisp("(def bad-mix ((x i64)) -> i64 (!pure !io) x)"))
        val_leak_ok = (
            lambda p1, p2, p3:
                (
                    (
                        (
                            (
                                lambda r1, r2, r3:
                                    (
                                        (
                                            (
                                                (
                                                    xal_str_contains_p(tail(r2), "effectful op/function cannot be used as value")
                                                    if al_truthy(xal_str_contains_p(tail(r1), "effectful op/function cannot be used as value"))
                                                    else None
                                                )
                                                if (not (head(r3) is None))
                                                else None
                                            )
                                            if (head(r2) is None)
                                            else None
                                        )
                                        if (head(r1) is None)
                                        else None
                                    )
                            )(xal_verify_purity_loop(tail(p1)), xal_verify_purity_loop(tail(p2)), xal_verify_purity_loop(tail(p3)))
                            if al_truthy(head(p3))
                            else None
                        )
                        if al_truthy(head(p2))
                        else None
                    )
                    if al_truthy(head(p1))
                    else None
                )
        )(xal_parse_lisp("(def eff (x) !io (print x)) (def leak-fn () eff)"), xal_parse_lisp("(def leak-bi () sys-exec)"), xal_parse_lisp(("(def eff (x) !io (print x))" + " (def ok-q () 'eff)" + " (def ok-vl () (__xa_vec_lit eff sys-exec))" + " (def ok-c (k) (case k (eff 1) (sys-exec 2) (else 0)))" + " (def ok-p (sys-exec) sys-exec)" + " (def ok-l () (let ((eff 1)) eff))" + " (def ok-ls () (let* ((eff 1) (y eff)) y))" + " (def ok-b () (bind (eff) (values 1) eff))" + " (def ok-m (v) (match v ((cons eff _) eff) (_ 0)))")))
        good_src = ("(module math\n" + "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n" + "  (struct (Box a) (val a))\n" + "  (def add-pos ((a i64 (> a 0)) (b i64 (> b 0))) -> (i64 (> result 0))\n" + "    (+ a b))\n" + "  (def box-id ((b (Box i64))) -> (Box i64)\n" + "    (make-Box (Box-val b)))\n" + "  (law add-zero (x) (+ x 0) x)\n" + "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n" + "(module app\n" + "  (import math :as m :only (add-pos))\n" + "  (export bumped)\n" + "  (def bumped ((x i64 (> x 0))) -> (i64 (>= result 2))\n" + "    (m/add-pos x 1)))\n" + "(import math)\n" + "(import app :only (bumped))\n" + "(def io-logger ((msg str)) -> i64 (!io !fs-ro)\n" + "  (print msg)\n" + "  0)\n" + "(def dyn-wrapper ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" + "  (funcall f x))\n" + "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" + "  (match o\n" + "    (None d)\n" + "    ((Some n) :when (> n 0) n)\n" + "    ((Some _) 0)))\n" + "(def nested-res ((flag bool) (x i64)) -> (Option (Box i64))\n" + "  (if flag (Some (make-Box x)) (None)))\n" + "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n" + "  (match x\n" + "    (v :when (> v 10) (* v 2))\n" + "    (v :when (> v 0) v)\n" + "    (_ 0)))\n" + "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n" + "  (match x\n" + "    ((or 1 2) :when (> x 0) (+ x 10))\n" + "    (_ 1)))\n" + "(def arena-uniq-demo ((xs !i64-vec) (ys !i32-vec) (zs !u8-vec)) -> (i64 (>= result 0))\n" + "  (requires (= (i64-vec-len xs) 2) (> (i64-vec-ref xs 0) 0) (> (i64-vec-ref xs 1) 0))\n" + "  (with-arena\n" + "    (let* ((a (i64-vec-ref xs 0))\n" + "           (b (i64-vec-ref xs 1))\n" + "           (d (+ (i32-vec-len ys) (u8-vec-len zs))))\n" + "      (+ (+ a b) d))))\n" + "(def str-len-ok ((s str)) -> (i64 (>= result 0)) (len s))\n" + "(def box-str-len ((b (Box str))) -> (i64 (>= result 0))\n" + "  (str-len-ok (Box-val b)))\n" + "(def packed-aval-smoke (dummy)\n" + "  (let* ((fv0 (f32-vec-make 2 3))\n" + "         (fv1 (f32-vec-set fv0 1 4))\n" + "         (iv0 (i32-vec-make 2 10))\n" + "         (iv1 (i32-vec-add iv0 (i32-vec-from-list (list 5 7))))\n" + "         (uv0 (u8-vec-from-list (list 10 65 20 65))))\n" + "    (list (f32-vec-len fv1) (i32-vec-sum iv1) (u8-vec-find uv0 65 0) (u8-vec-sum uv0))))\n" + "(def uniq-aval-smoke ((xs !vec) (m !map) (f !f32-vec) (i !i32-vec) (u !u8-vec) (iv !i64-vec) (fv !f64-vec))\n" + "  (with-arena\n" + "    (list (vecp xs) (mapp m) (f32-vecp f) (i32-vecp i) (u8-vecp u) (i64-vecp iv) (f64-vecp fv) (len fv))))\n" + "(def f64v-len-nn ((fv f64-vec)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (len fv))\n" + "(def caller-bumped ((n i64 (> n 0))) -> (i64 (>= result 2))\n" + "  (bumped n))\n" + "(struct Point (x i64) (y i64))\n" + "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0))\n" + "  (make-Point x 0))\n" + "(def list-ne ((xs list)) -> (list (not (null result)))\n" + "  (requires (not (null xs)))\n" + "  xs)\n" + "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n" + "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n" + "  (ensures (= result (i32-vec-len a)))\n" + "  (i32-vec-len (i32-vec-add a b)))\n" + "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n" + "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n" + "  (u8-vec-find v 65 s))\n" + "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n" + "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n" + "  (ensures (= result (f32-vec-len a)))\n" + "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n" + "(def req-pos ((x i64)) -> i64\n" + "  (requires (> x 0))\n" + "  (ensures (>= result 2))\n" + "  (+ x 1))\n" + "(def use-req-let ((a i64) (b i64)) -> i64\n" + "  (requires (and (> a 0) (> b 0)))\n" + "  (ensures (>= result 4))\n" + "  (let ((p (req-pos a)) (q (req-pos b)))\n" + "    (+ p q)))\n" + "(def use-req-contract ((a i64)) -> i64\n" + "  (ensures (= result (if (> a 0) (req-pos a) 1)))\n" + "  (if (> a 0) (req-pos a) 1))\n" + "(def par-let-shadow ((x i64) (y i64)) -> i64\n" + "  (ensures (= result (+ (+ x 10) (+ x y))))\n" + "  (par-let (((x i64) (+ x 10))\n" + "            (y (+ x y)))\n" + "    (+ x y)))\n" + "(def par-let-aval (x)\n" + "  (par-let ((x 10) (y x))\n" + "    (list x y)))\n")
        pres = xal_parse_lisp(good_src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, lcnt = xal_translate_program_opts(tail(pres), "Sprint234Test", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                lpath = (tmp_dir + "/sprint234.lean")
                skipped_io = al_bool((not al_truthy(xal_str_contains_p(lean_code, "io_logger"))))
                skipped_dyn = al_bool((not al_truthy(xal_str_contains_p(lean_code, "dyn_wrapper"))))
                has_gen_opt = xal_str_contains_p(lean_code, "inductive MathOption (a : Type)")
                has_gen_res = xal_str_contains_p(lean_code, "inductive MathResult (o : Type) (e : Type)")
                has_gen_box = xal_str_contains_p(lean_code, "structure MathBox (a : Type)")
                has_add_spec = xal_str_contains_p(lean_code, "theorem math_add_pos_spec")
                has_bump_spec = xal_str_contains_p(lean_code, "theorem app_bumped_spec")
                has_opt_spec = xal_str_contains_p(lean_code, "theorem opt_positive_or_spec")
                has_when_spec = xal_str_contains_p(lean_code, "theorem when_fallthrough_spec")
                has_arena_spec = xal_str_contains_p(lean_code, "theorem arena_uniq_demo_spec")
                extra_checks = ("\n-- Sprint 2-4 Parity Lean 4 Kernel Verification\n" + "#print axioms Sprint234Test.math_add_pos_spec\n" + "#print axioms Sprint234Test.app_bumped_spec\n" + "#print axioms Sprint234Test.caller_bumped_spec\n" + "#print axioms Sprint234Test.opt_positive_or_spec\n" + "#print axioms Sprint234Test.when_fallthrough_spec\n" + "#print axioms Sprint234Test.when_or_test_spec\n" + "#print axioms Sprint234Test.arena_uniq_demo_spec\n" + "#print axioms Sprint234Test.box_str_len_spec\n" + "#print axioms Sprint234Test.pt_pos_spec\n" + "#print axioms Sprint234Test.list_ne_spec\n" + "#print axioms Sprint234Test.i32_safe_add_len_spec\n" + "#print axioms Sprint234Test.f32_safe_add_len_spec\n" + "#print axioms Sprint234Test.req_pos_spec\n" + "#print axioms Sprint234Test.use_req_let_spec\n" + "#print axioms Sprint234Test.use_req_contract_spec\n" + "#print axioms Sprint234Test.par_let_shadow_spec\n" + "#print axioms Sprint234Test.law_math_add_zero\n" + "theorem st_nested_res : Sprint234Test.nested_res_typed true 42 = .math_some ⟨42⟩ ∧ Sprint234Test.nested_res_typed false 42 = .math_none := by decide\n" + "theorem st_when_fall : Sprint234Test.when_fallthrough_typed 12 = 24 ∧ Sprint234Test.when_fallthrough_typed 5 = 5 ∧ Sprint234Test.when_fallthrough_typed (-3) = 0 := by decide\n" + "theorem st_when_or : Sprint234Test.when_or_test_typed 2 = 12 ∧ Sprint234Test.when_or_test_typed 9 = 1 := by decide\n" + "theorem st_packed_smoke : Sprint234Test.packed_aval_smoke .nil = Sprint234Test.aList [.int 2, .int 32, .int 1, .int 160] := by decide\n" + "theorem st_box_str : Sprint234Test.box_str_len_typed ⟨\"abcd\"⟩ = 4 := by decide\n" + "theorem st_par_let_shadow : Sprint234Test.par_let_shadow_typed 5 3 = 23 ∧ Sprint234Test.par_let_shadow_int 5 3 = 23 := by decide\n" + "theorem st_par_let_aval : Sprint234Test.par_let_aval (.int 5) = Sprint234Test.aList [.int 10, .int 5] := by decide\n" + "#print axioms st_nested_res\n" + "#print axioms st_when_fall\n" + "#print axioms st_when_or\n" + "#print axioms st_packed_smoke\n" + "#print axioms st_box_str\n" + "#print axioms st_par_let_shadow\n" + "#print axioms st_par_let_aval\n")
                full_lean = (lean_code + extra_checks)
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full_lean, "sorry"))))
                write_file(lpath, full_lean)
                return [
                    sym("run"),
                    [["sprint234", lpath]],
                    [
                        lpath,
                        dcnt,
                        lcnt,
                        rej_cnt,
                        all_rej,
                        pure_err_ok,
                        val_leak_ok,
                        skipped_io,
                        skipped_dyn,
                        has_gen_opt,
                        has_gen_res,
                        has_gen_box,
                        has_add_spec,
                        has_bump_spec,
                        has_opt_spec,
                        has_when_spec,
                        has_arena_spec,
                        no_sorry_src
                    ]
                ]

# Evaluates rejections, capability skipping, generic ADT emission, and zero-warning Lean proofs for Sprint 2–4 parity.
# !caps: (!io !exec)
def xal_st_finish_sprint234(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("sprint234-parity-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("sprint234-parity-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        lpath = al_at(st, 0)
        dcnt = al_at(st, 1)
        lcnt = al_at(st, 2)
        rej_cnt = al_at(st, 3)
        all_rej = al_at(st, 4)
        pure_err_ok = al_at(st, 5)
        val_leak_ok = al_at(st, 6)
        skipped_io = al_at(st, 7)
        skipped_dyn = al_at(st, 8)
        has_gen_opt = al_at(st, 9)
        has_gen_res = al_at(st, 10)
        has_gen_box = al_at(st, 11)
        has_add_spec = al_at(st, 12)
        has_bump_spec = al_at(st, 13)
        has_opt_spec = al_at(st, 14)
        has_when_spec = al_at(st, 15)
        has_arena_spec = al_at(st, 16)
        no_sorry_src = al_at(st, 17)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "sprint234", lpath, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        no_warn = xal_st_no_warn_p(out, err)
        pass_ = (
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
                                                                ((no_warn if al_truthy(no_sorry_ax) else None) if al_truthy(no_sorry_src) else None)
                                                                if al_truthy(has_arena_spec)
                                                                else None
                                                            )
                                                            if al_truthy(has_when_spec)
                                                            else None
                                                        )
                                                        if al_truthy(has_opt_spec)
                                                        else None
                                                    )
                                                    if al_truthy(has_bump_spec)
                                                    else None
                                                )
                                                if al_truthy(has_add_spec)
                                                else None
                                            )
                                            if al_truthy(has_gen_box)
                                            else None
                                        )
                                        if al_truthy(has_gen_res)
                                        else None
                                    )
                                    if al_truthy(has_gen_opt)
                                    else None
                                )
                                if al_truthy(skipped_dyn)
                                else None
                            )
                            if al_truthy(skipped_io)
                            else None
                        )
                        if al_num_eq(rc, 0)
                        else None
                    )
                    if al_truthy(val_leak_ok)
                    else None
                )
                if al_truthy(pure_err_ok)
                else None
            )
            if al_truthy(all_rej)
            else None
        )
        return xal_st_report("sprint234-parity-lean4", pass_, (
            ("exit=0 sorry=0 warns=0 rejected=" + str(rej_cnt) + " defuns=" + str(dcnt) + " lean_lines=" + str(lcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " rej=" + ("t" if al_truthy(all_rej) else "nil") + " pure_err=" + ("t" if al_truthy(pure_err_ok) else "nil") + " val_leak=" + ("t" if al_truthy(val_leak_ok) else "nil") + " skip_io=" + ("t" if al_truthy(skipped_io) else "nil") + " skip_dyn=" + ("t" if al_truthy(skipped_dyn) else "nil") + " gen_opt=" + ("t" if al_truthy(has_gen_opt) else "nil") + " gen_res=" + ("t" if al_truthy(has_gen_res) else "nil") + " gen_box=" + ("t" if al_truthy(has_gen_box) else "nil") + " add_spec=" + ("t" if al_truthy(has_add_spec) else "nil") + " bump_spec=" + ("t" if al_truthy(has_bump_spec) else "nil") + " opt_spec=" + ("t" if al_truthy(has_opt_spec) else "nil") + " when_spec=" + ("t" if al_truthy(has_when_spec) else "nil") + " arena_spec=" + ("t" if al_truthy(has_arena_spec) else "nil") + " no_warn=" + ("t" if al_truthy(no_warn) else "nil") + " err=" + err + " out=" + out)
        ))

# Model-fidelity regression: every expected value below was observed from the COMPILED runtime
# (build/alien --run), then proven here by the kernel. The negative file asserts the OLD wrong model
# values; the kernel must reject every one of them (and the opaque non-UTF-8 sub result).
# Returns Lean kernel theorems pinning runtime-observed `sym`, `int`, `str`, UTF-8 `sub`, and compound map-key semantics.
def xal_st_fid_pos_checks():
    return ("\n-- Model-fidelity theorems (values observed from the compiled runtime)\n" + "theorem st_fid_sym_fold : FidTest.aSym (.str \"Hello World\") = .sym \"hello world\" ∧ FidTest.aEqual (FidTest.aSym (.str \"ABC\")) (.sym \"abc\") = FidTest.aTrue ∧ FidTest.aSymToStr (FidTest.aSym (.str \"ABC\")) = .str \"abc\" ∧ FidTest.aStrToSym (.str \"Zz@[`{\") = .sym \"zz@[`{\" ∧ FidTest.aSym (.str \"\\u00c9\") = .sym \"\\u00c9\" ∧ FidTest.aSymToStr .nil = .str \"nil\" ∧ FidTest.aSymToStr FidTest.aTrue = .str \"t\" := by decide +kernel\n" + "theorem st_fid_int_parse : FidTest.aInt (.str \"abc\") = .int 0 ∧ FidTest.aInt (.str \"\") = .int 0 ∧ FidTest.aInt (.str \"12abc\") = .int 12 ∧ FidTest.aInt (.str \" 12\") = .int 12 ∧ FidTest.aInt (.str \"-\") = .int 0 ∧ FidTest.aInt (.str \"1.5\") = .int 1 ∧ FidTest.aInt (.str \"+5\") = .int 5 ∧ FidTest.aInt (.str \"1e3\") = .int 1 ∧ FidTest.aInt (.str \"-007\") = .int (-7) ∧ FidTest.aInt (.str \"\\t\\n\\r  9\") = .int 9 ∧ FidTest.aInt (.str \"\\x0b5\") = .int 0 ∧ FidTest.aInt (.str \"- 5\") = .int 0 ∧ FidTest.aInt (.str \"--5\") = .int 0 ∧ FidTest.aInt (.str \"5-\") = .int 5 ∧ FidTest.aInt (.str \"99999999999999999999999\") = .int 99999999999999999999999 ∧ FidTest.aInt (.str \"-99999999999999999999999\") = .int (-99999999999999999999999) ∧ FidTest.aInt (.str \"0x10\") = .int 0 := by decide\n" + "theorem st_fid_str_print : FidTest.aStr (FidTest.aList [.int 1, .int 2]) = .str \"(1 2)\" ∧ FidTest.aStr (.pair (.int 1) (.int 2)) = .str \"(1 . 2)\" ∧ FidTest.aStr (.pair (.int 1) (.pair (.int 2) (.int 3))) = .str \"(1 2 . 3)\" ∧ FidTest.aStr (FidTest.aList [.int 1, FidTest.aList [.int 2, .int 3], .nil]) = .str \"(1 (2 3) nil)\" ∧ FidTest.aStr (FidTest.aList [.str \"a\\nb\\\"c\\\\\", .sym \"q\", .int (-5)]) = .str \"(\\\"a\\\\nb\\\\\\\"c\\\\\\\\\\\" q -5)\" ∧ FidTest.aStr (.vec [.int 1, .str \"a\", .sym \"b\", .vec []]) = .str \"#(1 \\\"a\\\" b #())\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .sym \"a\"]) = .str \"'a\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .int 1, .int 2]) = .str \"(quote 1 2)\" ∧ FidTest.aStr (.map []) = .str \"#<map:0>\" ∧ FidTest.aStr (FidTest.aI64VecMake (.int 3) (.int 0)) = .str \"#<i64-vec:3>\" ∧ FidTest.aStr (FidTest.aList [FidTest.aTrue, .nil, .int 100000000000000000000]) = .str \"(t nil 100000000000000000000)\" ∧ FidTest.aStr (.str \"raw\") = .str \"raw\" ∧ FidTest.aNumToStr (.int (-12)) = .str \"-12\" := by first | decide +kernel | (simp <;> decide +kernel)\n" + "theorem st_fid_sub_valid : FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 3) = .str \"h\\u00e9\" ∧ FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 1) (.int 3) = .str \"\\u00e9\" := by decide\n" + "theorem st_fid_sym_bar : FidTest.aStr (FidTest.aList [.sym \"a b\", .sym \"nil\", .sym \"12\", .sym \"\", .sym \"x|y\", .sym \"plain\"]) = .str \"(|a b| |nil| |12| || |x\\\\|y| plain)\" ∧ FidTest.aStr (FidTest.aList [.sym \"-3\", .sym \"-\", .sym \"#t\", .sym \"a.b\", .sym \"1.5\", .sym \"q)\"]) = .str \"(|-3| - |#t| a.b |1.5| |q)|)\" ∧ FidTest.aStr (.sym \"a b\") = .str \"a b\" := by first | decide +kernel | (simp <;> decide +kernel)\n" + "theorem st_fid_sym_float : FidTest.aStr (FidTest.aList [.sym \"1.5\", .sym \"-0.0\", .sym \"1e5\", .sym \"2E-3\", .sym \"+1.25\", .sym \"1.0e+22\", .sym \"1.\", .sym \".5\", .sym \"1e\", .sym \"e5\", .sym \"1e+\", .sym \"1.2.3\", .sym \"0x1f\", .sym \"1/2\", .sym \"inf\", .sym \"nan\"]) = .str \"(|1.5| |-0.0| |1e5| |2E-3| |+1.25| |1.0e+22| 1. .5 1e e5 1e+ 1.2.3 0x1f 1/2 inf nan)\" := by first | decide +kernel | (simp <;> decide +kernel)\n" + "#print axioms st_fid_sym_fold\n" + "#print axioms st_fid_sym_float\n" + "#print axioms st_fid_sym_bar\n" + "#print axioms st_fid_int_parse\n" + "#print axioms st_fid_str_print\n" + "theorem st_fid_map_key_get : FidTest.mkey = .sym \"found\" := by simp [FidTest.mkey]\n" + "theorem st_fid_map_key_len : FidTest.mlen = .int 1 := by simp [FidTest.mlen]\n" + "theorem st_fid_map_key_assoc : FidTest.masc = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.sym \"v\") := by simp [FidTest.masc]\n" + "theorem st_fid_map_key_has : FidTest.mhas = .sym \"yes\" := by simp [FidTest.mhas]\n" + "theorem st_fid_map_key_member : FidTest.mmem = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.pair (.int 9) .nil) := by simp [FidTest.mmem]\n" + "theorem st_fid_map_key_del : FidTest.mdel = .int 0 := by simp [FidTest.mdel]\n" + "#print axioms st_fid_sub_valid\n" + "#print axioms st_fid_map_key_get\n" + "#print axioms st_fid_map_key_len\n" + "#print axioms st_fid_map_key_assoc\n" + "#print axioms st_fid_map_key_has\n" + "#print axioms st_fid_map_key_member\n" + "#print axioms st_fid_map_key_del\n")

# (The old `neg_f32_neg0_diff` -- aEqual of two f32 vectors = nil -- is intentionally NOT in the table: it needs Float.beq, which the
# kernel cannot evaluate, so neither it nor its true counterpart can be decided; a negative that cannot be paired with a
# provable counterpart would be vacuous.)
# Negative fidelity table: one entry per OLD (wrong) model value.  Each entry is
#   #(name lhs wrong-rhs right-rhs tactic)
# and yields two theorems proved/refuted with the SAME tactic: `neg_<name>` (lhs = wrong) which the kernel must REFUSE
# and `pos_<name>` (lhs = right) which it must ACCEPT.  The pair makes each negative non-vacuous: it can fail only
# because the statement is false, not because the tactic is too weak for the term.
# Shared Lean decision tactic used identically on paired positive and negative model-fidelity theorems.
def xal_st_fid_tac_decide():
    return "first | rfl | decide +kernel | (simp <;> decide +kernel)"

# Constructs a paired positive/negative model-fidelity test entry comparing an old wrong value against the true value.
def xal_st_fid_entry(nm, lhs, wrong, right, tac):
    return [nm, lhs, wrong, right, tac, None]

# Entry whose TRUE counterpart is a custom proposition (`posfull`, text after "theorem pos_<name> : ") because the exact
# right-hand value is not kernel-evaluable (Lean's Float arithmetic is irreducible): the counterpart states the
# constructor shape instead, which is what refutes the old wrong value.
def xal_st_fid_entry_shape(nm, lhs, wrong, posfull, tac):
    return [nm, lhs, wrong, None, tac, posfull]

# Table of paired runtime-fidelity assertions proving current semantics and refuting old erroneous model outputs.
def xal_st_fid_table():
    td = xal_st_fid_tac_decide()
    sub_ok = "FidTest.aUnmodelled \"non-utf8-sub\" (.pair (.str \"h\\u00e9llo\") (.pair (.int 0) (.int 2)))"
    sub_lhs = "FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 2)"
    mp = "(.map [(.int 3, .int 4), (.int 1, .int 2)])"
    return [
        xal_st_fid_entry("sym_nofold", "FidTest.aSym (.str \"ABC\")", ".sym \"ABC\"", ".sym \"abc\"", td),
        xal_st_fid_entry("int_nil", "FidTest.aInt (.str \"abc\")", ".nil", ".int 0", td),
        xal_st_fid_entry("int_lenient", "FidTest.aInt (.str \"12abc\")", ".nil", ".int 12", td),
        xal_st_fid_entry("sym_bar_raw", "FidTest.aStr (FidTest.aList [.sym \"a b\"])", ".str \"(a b)\"", ".str \"(|a b|)\"", td),
        xal_st_fid_entry("str_empty", "FidTest.aStr (FidTest.aList [.int 1, .int 2])", ".str \"\"", ".str \"(1 2)\"", td),
        xal_st_fid_entry("sub_err", sub_lhs, ".err \"non-utf8-sub\"", sub_ok, td),
        xal_st_fid_entry("sub_str", sub_lhs, ".str \"h\"", sub_ok, td),
        xal_st_fid_entry("symstr_nil", "FidTest.aSymToStr .nil", ".nil", ".str \"nil\"", td),
        xal_st_fid_entry_shape("f32_add_nil", "FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0))", ".nil", "∃ b, FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0)) = FidTest.AVal.float b := ⟨_, rfl⟩", td),
        xal_st_fid_entry("map_key_get", "FidTest.mkey", ".nil", ".sym \"found\"", "simp [FidTest.mkey]"),
        xal_st_fid_entry("map_key_len", "FidTest.mlen", ".int 2", ".int 1", "simp [FidTest.mlen]"),
        xal_st_fid_entry("map_key_assoc", "FidTest.masc", ".nil", (".pair " + mp + " (.sym \"v\")"), "simp [FidTest.masc]"),
        xal_st_fid_entry("map_key_has", "FidTest.mhas", ".sym \"no\"", ".sym \"yes\"", "simp [FidTest.mhas]"),
        xal_st_fid_entry("map_key_member", "FidTest.mmem", ".nil", (".pair " + mp + " (.pair (.int 9) .nil)"), "simp [FidTest.mmem]"),
        xal_st_fid_entry("map_key_del", "FidTest.mdel", ".int 1", ".int 0", "simp [FidTest.mdel]")
    ]

# Renders positive `theorem pos_<name>` lines from a fidelity table to confirm tactics prove the true values.
def xal_st_fid_pos_lines(tab):
    if (tab is None):
        return None
    else:
        e = head(tab)
        return cons(
            (
                ("theorem pos_" + al_at(e, 0) + " : " + al_at(e, 1) + " = " + al_at(e, 3) + " := by " + al_at(e, 4))
                if (al_at(e, 5) is None)
                else ("theorem pos_" + al_at(e, 0) + " : " + al_at(e, 5))
            ),
            xal_st_fid_pos_lines(tail(tab))
        )

# Renders negative `theorem neg_<name>` lines from a fidelity table that the Lean kernel must refute.
def xal_st_fid_neg_lines(tab):
    if (tab is None):
        return None
    else:
        e = head(tab)
        return cons(
            ("theorem neg_" + al_at(e, 0) + " : " + al_at(e, 1) + " = " + al_at(e, 2) + " := by " + al_at(e, 4)),
            xal_st_fid_neg_lines(tail(tab))
        )

# Counts newline bytes in a string prefix to compute exact 1-based line numbers for negative theorem files.
def xal_st_count_nl(s, i, n, acc):
    j = bytes_find_byte(s, i, 10)
    if ((j < 0) or (j >= n)):
        return acc
    else:
        return xal_st_count_nl(s, al_wrap((j + 1)), n, al_wrap((acc + 1)))

# Line numbers (1-based) of every Lean ": error" diagnostic in `out` ("<file>:<line>:<col>: error: ...").
# Tests whether a byte is an ASCII decimal digit (`0`..`9`) while parsing Lean diagnostic line numbers.
def xal_st_digit_p(c):
    return (al_bool((c >= 48)) and al_bool((c <= 57)))

# Scans backwards over contiguous ASCII digits to locate the start of a line or column number in Lean diagnostics.
def xal_st_digits_back(s, j):
    if ((j >= 0) and al_truthy(xal_st_digit_p(al_at(s, j)))):
        return xal_st_digits_back(s, al_wrap((j - 1)))
    else:
        return j

# Parses every `<file>:<line>:<col>: error` diagnostic in Lean output into a list of 1-based error line numbers.
def xal_st_err_lines_loop(out, i, n, acc):
    if (al_wrap((i + 7)) > n):
        return reverse(acc)
    elif al_equal(al_sub(out, i, al_wrap((i + 7))), ": error"):
        cend = al_wrap((i - 1))
        cstart = xal_st_digits_back(out, cend)
        lend = al_wrap((cstart - 1))
        lstart = xal_st_digits_back(out, lend)
        ok = (
            al_bool((cstart < cend)) and
            (
                al_bool((cstart >= 0)) and
                (
                    al_bool(al_num_eq(al_at(out, cstart), 58)) and
                    (
                        al_bool((lstart < lend)) and
                        (al_bool((lstart >= 0)) and al_bool(al_num_eq(al_at(out, lstart), 58)))
                    )
                )
            )
        )
        return xal_st_err_lines_loop(out, al_wrap((i + 7)), n, cons(
            (al_int(al_sub(out, al_wrap((lstart + 1)), al_wrap((lend + 1)))) if al_truthy(ok) else -1),
            acc
        ))
    else:
        return xal_st_err_lines_loop(out, al_wrap((i + 1)), n, acc)

# Extracts all 1-based line numbers carrying `: error` diagnostics from Lean kernel output.
def xal_st_err_lines(out):
    return xal_st_err_lines_loop(out, 0, al_len(out), None)

# Checks whether every element of `xs` occurs in `ys` (used to verify exact line-set equality on negative tests).
def xal_st_sublist_p(xs, ys):
    if (xs is None):
        return True
    elif al_truthy(member(head(xs), ys)):
        return xal_st_sublist_p(tail(xs), ys)
    else:
        return None

# Builds the consecutive list of expected 1-based line numbers for a block of one-line negative theorems.
def xal_st_seq_lines(start, n, acc):
    if (n <= 0):
        return reverse(acc)
    else:
        return xal_st_seq_lines(al_wrap((start + 1)), al_wrap((n - 1)), cons(start, acc))

# LOW-3: a negative theorem only counts as REFUTED when Lean reports a refutation-kind error (decide proved the
# proposition false / rfl failed / simp left an unsolved goal), never an elaboration error (unknown identifier or
# constructor, parse error, failed instance, ill-typed statement) -- those would "refute" the old value vacuously.
# Finds the byte offset of the next `: error` marker in Lean output to slice per-diagnostic chunks.
def xal_st_next_err(out, i, n):
    if (al_wrap((i + 7)) > n):
        return n
    elif al_equal(al_sub(out, i, al_wrap((i + 7))), ": error"):
        return i
    else:
        return xal_st_next_err(out, al_wrap((i + 1)), n)

# Reports whether a diagnostic chunk contains any substring from a list of error-pattern markers.
def xal_st_any_contains_p(hay, needles):
    if (needles is None):
        return None
    elif al_truthy(xal_str_contains_p(hay, head(needles))):
        return True
    else:
        return xal_st_any_contains_p(hay, tail(needles))

# Ensures a Lean error is a genuine proof refutation rather than a vacuous parse, name, or type-elaboration failure.
def xal_st_refutation_kind_p(chunk):
    return (
        xal_st_any_contains_p(chunk, [
            "proved that the proposition",
            "made no progress",
            "unsolved goals",
            "`rfl` failed",
            "rfl' failed",
            "decide` failed",
            "failed to reduce"
        ])
        if (not al_truthy(xal_st_any_contains_p(chunk, [
            "nknown identifier",
            "nknown constant",
            "nknown constructor",
            "nknown namespace",
            "lean.unknown",
            "lean.invalid",
            "nexpected token",
            "failed to synthesize",
            "Invalid dotted",
            "Type mismatch",
            "application type mismatch"
        ])))
        else None
    )

# Validates that every `: error` diagnostic chunk in Lean output satisfies `xal-st-refutation-kind-p`.
def xal_st_kinds_loop(out, i, n):
    j = xal_st_next_err(out, i, n)
    if (j >= n):
        return True
    else:
        k = xal_st_next_err(out, al_wrap((j + 7)), n)
        return (
            xal_st_kinds_loop(out, al_wrap((j + 7)), n)
            if al_truthy(xal_st_refutation_kind_p(al_sub(out, j, k)))
            else None
        )

# Verifies that all errors reported on a negative fidelity file are genuine proof refutations.
def xal_st_err_kinds_ok(out):
    return xal_st_kinds_loop(out, 0, al_len(out))

# Prepares and writes the generated negative theorems (one per line, each starting at a known line)
# and returns (vec neg-path want).
# !caps: !fs
def xal_st_fid_prep_neg(tmp_dir, name, lean_code, neg_lines):
    prefix = (lean_code + "\n-- Old (wrong) model values: the kernel must refuse every one of these\n")
    base = xal_st_count_nl(prefix, 0, al_len(prefix), 0)
    neg_path = (tmp_dir + "/" + name + "_neg.lean")
    txt = (prefix + xal_join(neg_lines, "\n") + "\n")
    want = xal_st_seq_lines(al_wrap((base + 1)), xal_proper_list_len(neg_lines), None)
    write_file(neg_path, txt)
    return [neg_path, want]

# Evaluates a negative theorem run result `nx` against expected error lines `want`,
# returning (vec ok detail): ok iff the kernel reports an error on EVERY negative line and on NO other line.
def xal_st_fid_eval_neg(nx, want):
    nout = (nth(1, nx) + nth(2, nx))
    got = xal_st_err_lines(nout)
    ok = (
        (
            (xal_st_err_kinds_ok(nout) if al_truthy(xal_st_sublist_p(got, want)) else None)
            if al_truthy(xal_st_sublist_p(want, got))
            else None
        )
        if (not al_num_eq(head(nx), 0))
        else None
    )
    return [
        ok,
        (
            ("refused=" + str(xal_proper_list_len(want)))
            if al_truthy(ok)
            else ("neg_rc=" + str(head(nx)) + " expected_error_lines=" + str(want) + " got=" + str(got) + " neg_out=" + nout)
        )
    ]

# Prepares the positive and paired-negative Lean files testing runtime-observed `sym`, `int`, `str`, `sub`, and map-key fidelity.
# !caps: !fs
def xal_st_prep_model_fidelity(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(defun f-sym (s) (sym s))\n" + "(defun f-int (s) (int s))\n" + "(defun f-ston (s) (string-to-number s))\n" + "(defun f-str (x) (str x))\n" + "(defun f-sub (s i j) (sub s i j))\n" + "(defun f-sym-eq () (equal (sym \"ABC\") 'abc))\n" + "(defun f-symstr () (symbol-to-string (sym \"ABC\")))\n" + "(defun f-pr () (str (list 1 2)))\n" + "(def mkey () (map-get (map (map 1 2 3 4) 'found) (map 3 4 1 2)))\n" + "(def mlen () (map-len (map-put (map-put (map) (map 1 2 3 4) 'a) (map 3 4 1 2) 'b)))\n" + "(def masc () (assoc (map 3 4 1 2) (list (cons (map 1 2 3 4) 'v))))\n" + "(def mhas () (if (map-has (map (map 1 2 3 4) 1) (map 3 4 1 2)) 'yes 'no))\n" + "(def mmem () (member (map 3 4 1 2) (list 7 (map 1 2 3 4) 9)))\n" + "(def mdel () (map-len (map-del (map (map 1 2 3 4) 'a) (map 3 4 1 2))))\n")
        pres = xal_parse_lisp(src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, _dcnt, _lcnt = xal_translate_program_opts(tail(pres), "FidTest", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                tab = xal_st_fid_table()
                pos_path = (tmp_dir + "/fid_pos.lean")
                pos_lean = (lean_code + "\ntheorem st_fid_ext : FidTest.f_sym_eq = FidTest.aTrue ∧ FidTest.f_symstr = .str \"abc\" ∧ FidTest.f_pr = .str \"(1 2)\" := by first | decide +kernel | (simp [FidTest.f_sym_eq, FidTest.f_symstr, FidTest.f_pr] <;> decide +kernel)\n" + xal_st_fid_pos_checks() + "\n-- TRUE counterparts of every negative below (same tactic): the negatives fail only because they are false\n" + xal_join(xal_st_fid_pos_lines(tab), "\n") + "\n")
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(pos_lean, "sorry"))))
                neg_prep = xal_st_fid_prep_neg(tmp_dir, "fid", lean_code, xal_st_fid_neg_lines(tab))
                neg_path = al_at(neg_prep, 0)
                want = al_at(neg_prep, 1)
                write_file(pos_path, pos_lean)
                return [
                    sym("run"),
                    [["fid_pos", pos_path], ["fid_neg", neg_path]],
                    [pos_path, neg_path, want, no_sorry_src]
                ]

# Verifies positive fidelity proofs pass Lean and every old wrong assertion is refuted on its exact line.
# !caps: (!io !exec)
def xal_st_finish_model_fidelity(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("model-fidelity-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("model-fidelity-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        pos_path = al_at(st, 0)
        neg_path = al_at(st, 1)
        want = al_at(st, 2)
        no_sorry_src = al_at(st, 3)
        px = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "fid_pos", pos_path, use_pre)
        nx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "fid_neg", neg_path, use_pre)
        nr = xal_st_fid_eval_neg(nx, want)
        prc = nth(0, px)
        pout = nth(1, px)
        perr = nth(2, px)
        no_sorry_ax = xal_st_no_sorry_ax_p(pout, perr)
        no_warn = xal_st_no_warn_p(pout, perr)
        pass_ = (
            (
                ((no_warn if al_truthy(no_sorry_ax) else None) if al_truthy(no_sorry_src) else None)
                if al_truthy(al_at(nr, 0))
                else None
            )
            if al_num_eq(prc, 0)
            else None
        )
        return xal_st_report("model-fidelity-lean4", pass_, (
            ("exit=0 sorry=0 old_wrong_values_each_refused (true counterparts proved) " + al_at(nr, 1))
            if al_truthy(pass_)
            else ("pos_rc=" + str(prc) + " pos_err=" + perr + " pos_out=" + pout + " " + al_at(nr, 1))
        ))

# t iff the program translates and the emitted Lean contains `needle` ("" = any).
def xal_st_translates_with_p(forms, mod, needle):
    ok, lean_code, dcnt, lcnt = xal_translate_program(forms, mod)
    if (ok is None):
        return None
    else:
        return xal_str_contains_p(lean_code, needle)

# Reader parity + fail-closed constructor forms (no lean needed).
# Corpus of tricky Alien syntax (bar-escaped symbols, strings, dotted pairs, vectors, comments) for reader parity checks.
def xal_st_reader_corpus():
    return [
        "(eq (quote |\"|) (quote |\"|))",
        "'|a b| '|a\\|b| |Mixed Case|",
        "\"x\\qy\\n\" \"tab\\there\" \"\"",
        "(a . b) (a b . c) (a |.| b)",
        "#(1 2 #(3)) '#(a)",
        "; comment with |bar and \"quote\n (x) ; trailing",
        "ABC aBc 'XyZ",
        "'''x ''(a)",
        "-5 +5 007 - -x 1/2 1e 1. .5 0x1f a.b e5",
        "'|1.5| '|-0.0| '|nil| '|| (quote |t|)"
    ]

# Corpus of float literals (bare, quoted, nested in vectors/pairs) that `xal-parse-lisp` must reject.
def xal_st_reader_float_bad():
    return ["1.5", "-0.0", "'(a 1e5)", "#(1 2.5e3)", "(f (list 2E-3 +1.25 1.0e+22))", "'(a . 1.5)"]

# Verifies `xal-parse-lisp` returns ASTs `equal` to the compiler's builtin `parse-lisp` on every corpus snippet.
def xal_st_reader_all_agree_p(srcs: XalStrList) -> bool:
    return xal_list_all_p((lambda s: (
        lambda r:
            (al_equal(tail(r), parse_lisp(s)) if al_truthy(head(r)) else None)
    )(xal_parse_lisp(s))), srcs)

# Offline self-test verifying reader parity with `parse-lisp`, bar-escaped symbol extraction, and f64 literal rejection.
# !caps: !io
def xal_st_reader_parity():
    agree = xal_st_reader_all_agree_p(xal_st_reader_corpus())
    bad_rej = xal_st_all_parse_fail_p(xal_st_reader_float_bad())
    r1 = xal_parse_lisp("(eq (quote |\"|) (quote |\"|))")
    eq_form = head(tail(r1))
    two_args = al_bool(al_num_eq(xal_proper_list_len(tail(eq_form)), 2))
    qsym = head(tail(head(tail(eq_form))))
    sym_ok = al_equal(str(qsym), "\"")
    r2 = xal_parse_lisp("'|a\\|b|")
    esc_ok = al_equal(str(head(tail(head(tail(r2))))), "a|b")
    r3 = xal_parse_lisp("(def f (x) (if (eq (quote |\"|) (quote |\"|)) 111 222))")
    lean_ok = (
        xal_st_translates_with_p(tail(r3), "RdrTest", "(aEq (AVal.sym \"\\\"\") (AVal.sym \"\\\"\"))")
        if al_truthy(head(r3))
        else None
    )
    pass_ = (
        (
            (
                ((lean_ok if al_truthy(esc_ok) else None) if al_truthy(sym_ok) else None)
                if al_truthy(two_args)
                else None
            )
            if al_truthy(bad_rej)
            else None
        )
        if al_truthy(agree)
        else None
    )
    return xal_st_report("reader-parity-parse-lisp", pass_, (
        ("corpus=" + str(xal_proper_list_len(xal_st_reader_corpus())) + " agrees with builtin parse-lisp; |\"| and |a\\|b| symbols; float literals rejected")
        if al_truthy(pass_)
        else ("agree=" + ("t" if al_truthy(agree) else "nil") + " bad_rej=" + ("t" if al_truthy(bad_rej) else "nil") + " two_args=" + ("t" if al_truthy(two_args) else "nil") + " sym=" + ("t" if al_truthy(sym_ok) else "nil") + " esc=" + ("t" if al_truthy(esc_ok) else "nil") + " lean=" + ("t" if al_truthy(lean_ok) else "nil"))
    ))

# Offline self-test confirming bare nullary ADT constructors fail closed in expression position while `(None)` works.
# !caps: !io
def xal_st_bare_ctor_reject():
    bad = [
        "(data Opt (Some (v i64)) None) (def m () (str None))",
        "(data Opt (Some (v i64)) None) (def m () (match None ((Some z) z) (None 0)))",
        "(data Opt (Some (v i64)) None) (def m () (equal None None))",
        "(data Opt (Some (v i64)) None) (def m () (list None (Some 1)))"
    ]
    good = xal_parse_lisp("(data Opt (Some (v i64)) None) (def m () (str (None))) (def n () (match (None) ((Some z) z) (None 0)))")
    good_ok = (xal_st_translates_with_p(tail(good), "BareTest", "") if al_truthy(head(good)) else None)
    rej = xal_st_all_rejected_p(bad)
    pass_ = (good_ok if al_truthy(rej) else None)
    return xal_st_report("bare-nullary-ctor-fail-closed", pass_, (
        "bare nullary constructor in expression position rejected (function value at runtime); (None) and the pattern None accepted"
        if al_truthy(pass_)
        else ("rejected=" + ("t" if al_truthy(rej) else "nil") + " good=" + ("t" if al_truthy(good_ok) else "nil"))
    ))

# Findings HIGH-1 (data-constructor representation), HIGH-2 (typed i64 range), LOW (bare nullary constructor).
# Every expected value was observed from the COMPILED runtime (build/alien --run); the runtime's numeric ADT tag ids
# (printed as numbers, compilation dependent) are unmodelled, and out-of-range typed i64 values trap (-> AVal.err).
# Paired fidelity table pinning opaque ADT tags, 61/64-bit typed i64 overflow guards, injective tags, and bigint literal shifts.
def xal_st_sound2_entries():
    td = xal_st_fid_tac_decide()
    tagv = "Fid2.AVal.vec [.err \"__data_3:opt:some\", .int 5]"
    ovf = "Fid2.aUnmodelled \"vec-ref-err\" (.pair (.err \"i64-range\") (.int 1))"
    return [
        xal_st_fid_entry("data_str", "Fid2.dstr", ".str \"(#(__data_3:opt:some 5) #(__data_3:opt:none) #(__struct_pt 1 2))\"", ("Fid2.aUnmodelled \"str\" (Fid2.aList [" + tagv + ", .vec [.err \"__data_3:opt:none\"], .vec [.sym \"__struct_pt\", .int 1, .int 2]])"), td),
        xal_st_fid_entry("data_tag", "Fid2.dtag", ".sym \"__data_3:opt:some\"", ("Fid2.aUnmodelled \"vec-ref-err\" (.pair (" + tagv + ") (.int 0))"), td),
        xal_st_fid_entry("i64_ret_ovf", "Fid2.fovf", ".int 1152921504606846976", ".err \"i64-range\"", td),
        xal_st_fid_entry("i64_param_ovf", "Fid2.fnegovf", ".int (-1152921504606846977)", ".err \"i64-range\"", td),
        xal_st_fid_entry("raw_struct_ovf", "Fid2.prawovf", ".int 9223372036854775808", ovf, td),
        xal_st_fid_entry("mixed_struct_ovf", "Fid2.mixovf", ".int 1152921504606846976", ovf, td),
        xal_st_fid_entry("struct_with_ovf", "Fid2.mixwith", ".int 1152921504606846976", ovf, td),
        xal_st_fid_entry("data_ctor_ovf", "Fid2.optovf", ".int 0", ".err \"i64-range\"", td),
        xal_st_fid_entry("tag_collision_equal", "Fid2.tce", "Fid2.aTrue", ".nil", td),
        xal_st_fid_entry("tag_collision_match", "Fid2.tcm", ".int 1", ".int 0", td),
        xal_st_fid_entry("fxshl_big_equal", "Fid2.fsl", ".nil", "Fid2.aTrue", td),
        xal_st_fid_entry("fxshl_big_val", "Fid2.fsl2", ".err \"not-fixnum\"", ".int 2", td),
        xal_st_fid_entry("fxshr_big_val", "Fid2.fsr", ".err \"not-fixnum\"", ".int 4", td),
        xal_st_fid_entry("fxshl_negbig_val", "Fid2.fsn", ".err \"not-fixnum\"", ".int 0", td),
        xal_st_fid_entry("fxshl_big_if", "Fid2.fsb", ".int 8", ".int 7", td),
        xal_st_fid_entry("fxshl_big_null", "Fid2.fsnull", "Fid2.aTrue", ".nil", td),
        xal_st_fid_entry("match_fall_if", "(Fid2.mfall (.int 42))", ".int 100", ".int 200", td),
        xal_st_fid_entry("match_fall_null", "(Fid2.mfallnull (.int 42))", ".nil", "Fid2.aTrue", td),
        xal_st_fid_entry("equal_f64_nan", "(Fid2.aEqual (.float 0x7FF8000000000000) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"equal-nan\" (.pair (.float 0x7FF8000000000000) (.float 0x7FF8000000000000)))", td),
        xal_st_fid_entry("equal_f32v_nan", "(Fid2.aEqual (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000]))", ".nil", "(Fid2.aUnmodelled \"equal-nan\" (.pair (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000])))", td),
        xal_st_fid_entry("map_get_nan", "(Fid2.aMapGet (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"map-get-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))", td),
        xal_st_fid_entry("map_has_nan", "(Fid2.aMapHas (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"map-has-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))", td),
        xal_st_fid_entry("assoc_nan", "(Fid2.aAssoc (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)]))", ".nil", "(Fid2.aUnmodelled \"assoc-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)])))", td),
        xal_st_fid_entry("member_nan", "(Fid2.aMember (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000]))", ".nil", "(Fid2.aUnmodelled \"member-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000])))", td),
        xal_st_fid_entry("vec_lit_quoted", "(Fid2.veclit (.int 5))", ".vec [.int 6, .int 2]", ".vec [Fid2.aList [.sym \"+\", .sym \"x\", .int 1], .int 2]", td)
    ]

# Positive-only theorems confirming valid ADT equality/matching, in-range i64 values, raw structs, and `_` identifiers.
def xal_st_sound2_plain():
    td = xal_st_fid_tac_decide()
    return [
        ["data_eq", "Fid2.deq", "Fid2.aTrue", td],
        ["data_ne", "Fid2.dne", ".nil", td],
        ["data_len", "Fid2.dlen", "Fid2.aList [.int 2, .int 1, Fid2.aTrue]", td],
        ["data_match", "Fid2.dmatch", ".int 5", td],
        ["data_match_none", "Fid2.dmatch2", ".int 0", td],
        ["i64_ok", "Fid2.fok", ".int 6", td],
        ["tag_collision_match2", "Fid2.tcm2", ".int 1", td],
        ["underscore_ident", "Fid2.usc", ".int 7", td],
        ["i64_min_ok", "Fid2.fmin", ".int (-1152921504606846975)", td],
        ["no_ret_annot_no_ret_check", "Fid2.gnr", ".int 1152921504606846976", td],
        ["raw_struct_2p60_ok", "Fid2.praw", ".int 1152921504606846976", td],
        ["raw_struct_with_i64max_ok", "Fid2.ptwith", ".int 9223372036854775807", td],
        ["reader_bar_quote", "Fid2.rdr", "Fid2.aTrue", td]
    ]

# Renders `theorem pos2_<name>` lines from the plain soundness2 positive theorem table.
def xal_st_sound2_plain_lines(items):
    if (items is None):
        return None
    else:
        e = head(items)
        return cons(
            ("theorem pos2_" + al_at(e, 0) + " : " + al_at(e, 1) + " = " + al_at(e, 2) + " := by " + al_at(e, 3)),
            xal_st_sound2_plain_lines(tail(items))
        )

# Prepares the positive and negative Lean files testing ADT tag opacity, i64 range guards, and literal bigint shifts.
# !caps: !fs
def xal_st_prep_soundness2(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        src = ("(data Opt (Some (v i64)) None)\n" + "(struct pt (x i64) (y i64))\n" + "(struct mix (x i64) (s str))\n" + "(def f ((x i64)) -> i64 (+ x 1))\n" + "(def idf ((x i64)) -> i64 x)\n" + "(def g ((x i64)) (+ x 1))\n" + "(def dstr () (str (list (Some 5) (None) (make-pt 1 2))))\n" + "(def dtag () (vec-ref (Some 5) 0))\n" + "(def deq () (equal (Some 5) (Some 5)))\n" + "(def dne () (equal (Some 5) (None)))\n" + "(def dlen () (list (vec-len (Some 5)) (vec-len (None)) (vecp (Some 5))))\n" + "(def dmatch () (match (Some 5) ((Some z) z) ((None) 0)))\n" + "(def dmatch2 () (match (None) ((Some z) z) ((None) 0)))\n" + "(def fovf () (f 1152921504606846975))\n" + "(def fok () (f 5))\n" + "(def fmin () (f -1152921504606846976))\n" + "(def fnegovf () (idf -1152921504606846977))\n" + "(def gnr () (g 1152921504606846975))\n" + "(def praw () (pt-x (make-pt 1152921504606846976 1)))\n" + "(def prawovf () (pt-x (make-pt 9223372036854775808 1)))\n" + "(def mixovf () (mix-x (make-mix 1152921504606846976 \"a\")))\n" + "(def mixwith () (mix-x (mix-with-x (make-mix 1 \"a\") 1152921504606846976)))\n" + "(def ptwith () (pt-x (pt-with-x (make-pt 1 1) 9223372036854775807)))\n" + "(def optovf () (match (Some 1152921504606846976) ((Some z) z) ((None) 0)))\n" + "(def rdr () (eq (quote |\"|) (quote |\"|)))\n" + "(data a_b (c))\n(data a (b_c))\n" + "(def tce () (equal (c) (b_c)))\n(def isc (x) (match x ((c) 1) (_ 0)))\n(def tcm () (isc (b_c)))\n(def tcm2 () (isc (c)))\n" + "(def fsl () (equal (fxshl 1 1152921504606846977) 2))\n(def fsl2 () (fxshl 1 1152921504606846977))\n" + "(def fsr () (fxshr 8 1152921504606846977))\n(def fsn () (fxshl 1 -1152921504606846977))\n" + "(def fsb () (if (fxshl 1 1152921504606846977) 7 8))\n(def fsnull () (null (fxshl 1 1152921504606846977)))\n" + "(def _ (x) x)\n(def usc () (_ 7))\n" + "(def mfall (x) (if (match x (1 10)) 100 200))\n" + "(def mfallnull (x) (null (match x (1 10))))\n" + "(def veclit (x) #((+ x 1) 2))\n")
        pres = xal_parse_lisp(src)
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, _dcnt, _lcnt = xal_translate_program_opts(tail(pres), "Fid2", use_pre)
            if (ok is None):
                return [sym("done"), None, lean_code]
            else:
                tab = xal_st_sound2_entries()
                pos_path = (tmp_dir + "/sound2_pos.lean")
                pos_lean = (lean_code + "\n-- TRUE statements (runtime-observed values), same tactic as the negatives\n" + xal_join(xal_st_sound2_plain_lines(xal_st_sound2_plain()), "\n") + "\n" + xal_join(xal_st_fid_pos_lines(tab), "\n") + "\n" + "#print axioms pos_data_str\n#print axioms pos_i64_ret_ovf\n#print axioms pos2_data_match\n")
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(pos_lean, "sorry"))))
                neg_prep = xal_st_fid_prep_neg(tmp_dir, "sound2", lean_code, xal_st_fid_neg_lines(tab))
                neg_path = al_at(neg_prep, 0)
                want = al_at(neg_prep, 1)
                write_file(pos_path, pos_lean)
                return [
                    sym("run"),
                    [["sound2_pos", pos_path], ["sound2_neg", neg_path]],
                    [pos_path, neg_path, want, no_sorry_src]
                ]

# Evaluates the Lean kernel results for the soundness2 positive proofs and paired negative refutations.
# !caps: (!io !exec)
def xal_st_finish_soundness2(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("soundness-data-i64-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("soundness-data-i64-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        pos_path = al_at(st, 0)
        neg_path = al_at(st, 1)
        want = al_at(st, 2)
        no_sorry_src = al_at(st, 3)
        px = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "sound2_pos", pos_path, use_pre)
        nx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "sound2_neg", neg_path, use_pre)
        nr = xal_st_fid_eval_neg(nx, want)
        prc = nth(0, px)
        pout = nth(1, px)
        perr = nth(2, px)
        no_sorry_ax = xal_st_no_sorry_ax_p(pout, perr)
        no_warn = xal_st_no_warn_p(pout, perr)
        pass_ = (
            (
                ((no_warn if al_truthy(no_sorry_ax) else None) if al_truthy(no_sorry_src) else None)
                if al_truthy(al_at(nr, 0))
                else None
            )
            if al_num_eq(prc, 0)
            else None
        )
        return xal_st_report("soundness-data-i64-lean4", pass_, (
            ("exit=0 sorry=0 true runtime values proved; old false statements each refused: " + al_at(nr, 1))
            if al_truthy(pass_)
            else ("pos_rc=" + str(prc) + " pos_err=" + perr + " pos_out=" + pout + " " + al_at(nr, 1))
        ))

# Prepares offline `->>` rejection checks and a live Lean kernel test verifying `->>` expansion and `cond` semantics.
# !caps: !fs
def xal_st_prep_thread(lean_bin, tmp_dir, use_pre):
    bad_ok = xal_st_all_rejected_p([
        "(def b1 () (->>))",
        "(def b2 () (->> 1 42))",
        "(def b3 () (->> 1 quote))",
        "(def b4 () (->> 1 (let ((x 2)) x)))",
        "(def b5 () (->> 1 (->> 2)))",
        "(def b6 () (->> 1 (nil 2)))",
        "(def b7 () (->> 1 (42 2)))",
        "(def b8 () (->> 1 (+ 2) . 3))",
        "(def b9 () (->> 1 t))",
        "(def b10 (x) (case x ((1 . 2) 1) (else 0)))"
    ])
    imp_res = (
        lambda pr:
            (
                (
                    lambda ok, msg, _d, _l:
                        (xal_str_contains_p(msg, "Malformed ->>") if (ok is None) else None)
                )(*(xal_translate_program(tail(pr), "ImpTest")))
                if al_truthy(head(pr))
                else None
            )
    )(xal_parse_lisp("(def b8 () (->> 1 (+ 2) . 3))"))
    cq_ok = (
        lambda pr:
            (
                (
                    lambda ok, _lc, _d, _l:
                        al_bool((not (ok is None)))
                )(*(xal_translate_program(tail(pr), "CaseQuoteThread")))
                if al_truthy(head(pr))
                else None
            )
    )(xal_parse_lisp("(def cq (x) (case x (quote (->> 1 (+ 2))) (else 0)))"))
    src = ("(module mt (export run)\n" + "  (def add1 ((n i64)) -> i64 (+ n 1))\n" + "  (def run ((n i64)) -> i64 (->> n add1 (* 2))))\n" + "(import mt)\n" + "(def sub-from ((a i64) (b i64)) -> i64 (- a b))\n" + "(def pipe-test ((x i64)) -> i64\n" + "  (->> (->> x (+ 2)) (sub-from 20) mt/run))\n" + "(def pipe-id ((x i64)) -> i64 (->> x))\n" + "(def cond-t ((x i64)) -> i64 (cond ((= x 1) 10) (t 20)))\n" + "(def cond-shadow-else () (let ((else nil)) (cond (else 1) (t 2))))\n")
    pres = xal_parse_lisp(src)
    if ((bad_ok is None) or (imp_res is None) or (cq_ok is None) or (head(pres) is None)):
        return [
            sym("done"),
            None,
            ("malformed ->> accepted" if (bad_ok is None) else ("improper ->> wrong error" if (imp_res is None) else ("case-quote ->> expansion skipped" if (cq_ok is None) else tail(pres))))
        ]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "ThreadTest", use_pre)
        if (ok is None):
            return [sym("done"), None, lean_code]
        else:
            p = (tmp_dir + "/thread_test.lean")
            full = (lean_code + "\ntheorem st_thread_eval : ThreadTest.pipe_test_typed 5 = 28 ∧ ThreadTest.pipe_id_typed 42 = 42 ∧ ThreadTest.mt_run_typed 3 = 8 ∧ ThreadTest.cond_t_typed 2 = 20 ∧ ThreadTest.cond_shadow_else = .int 2 := by decide\n" + "#print axioms st_thread_eval\n")
            no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full, "sorry"))))
            write_file(p, full)
            return [sym("run"), [["thread_test", p]], [p, dcnt, no_sorry_src]]

# Evaluates the Lean kernel result for the `->>` thread-last expansion self-test.
# !caps: (!io !exec)
def xal_st_finish_thread(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("thread-last-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("thread-last-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        p = al_at(st, 0)
        dcnt = al_at(st, 1)
        no_sorry_src = al_at(st, 2)
        rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "thread_test", p, use_pre)
        rc = nth(0, rx)
        out = nth(1, rx)
        err = nth(2, rx)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        no_warn = xal_st_no_warn_p(out, err)
        pass_ = (
            ((no_warn if al_truthy(no_sorry_ax) else None) if al_truthy(no_sorry_src) else None)
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("thread-last-lean4", pass_, (
            ("exit=0 sorry=0 bad_rejected=8 defuns=" + str(dcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " err=" + err + " out=" + out)
        ))

# Unit self-test verifying Gabow SCC cycle detection on diamonds, mutual recursion, and self-recursion in both orders.
# !caps: !io
def xal_st_callgraph_cycles():
    diamond = [[sym("root")], [sym("left")], [sym("right")], [sym("leaf")]]
    cg = map_put(map_put(map_put({}, sym("root"), [sym("left"), sym("right")]), sym("left"), [sym("leaf")]), sym("right"), [sym("leaf")])
    mixed = xal_append_fast(diamond, [[sym("wrapper")], [sym("first")], [sym("second")], [sym("self")]])
    mixed_cg = map_put(map_put(map_put(map_put(cg, sym("wrapper"), [sym("first"), sym("leaf")]), sym("first"), [sym("second")]), sym("second"), [sym("first")]), sym("self"), [sym("self")])
    forward = xal_find_cycles(mixed, mixed_cg)
    backward = xal_find_cycles(reverse(mixed), mixed_cg)
    pass_ = (
        al_bool(al_num_eq(al_len(xal_find_cycles(diamond, cg)), 0)) and
        (
            al_bool(al_num_eq(al_len(xal_find_cycles(reverse(diamond), cg)), 0)) and
            (
                al_bool(al_num_eq(al_len(forward), 3)) and
                (
                    al_eq(forward.get(sym("first")), sym("mutual")) and
                    (
                        al_eq(forward.get(sym("second")), sym("mutual")) and
                        (
                            al_eq(forward.get(sym("self")), sym("self")) and
                            (
                                al_bool((forward.get(sym("wrapper")) is None)) and
                                (
                                    al_bool((forward.get(sym("leaf")) is None)) and
                                    (
                                        al_bool(al_num_eq(al_len(backward), 3)) and
                                        (
                                            al_eq(backward.get(sym("first")), sym("mutual")) and
                                            (
                                                al_eq(backward.get(sym("second")), sym("mutual")) and
                                                (
                                                    al_eq(backward.get(sym("self")), sym("self")) and
                                                    (
                                                        al_bool((backward.get(sym("wrapper")) is None)) and
                                                        al_bool((backward.get(sym("leaf")) is None))
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    return xal_st_report("callgraph-cycles", pass_, (
        "diamond, mutual and self recursion in both declaration orders"
        if al_truthy(pass_)
        else "incorrect cycle membership"
    ))

# Regression suite covering R5 soundness fixes (match nil fallthrough, NaN equal/map guards, quoted #(...) vecs, and ->> parity).
# !caps: !io
def xal_st_r5_soundness():
    src1 = "(def match-fall (x) (if (match x (1 10)) 100 200)) (def match-fall-null (x) (null (match x (1 10))))"
    p1 = xal_parse_lisp(src1)
    r1 = (
        (
            lambda ok, lc, _dc, _lc:
                (
                    (
                        xal_str_contains_p(lc, "then (AVal.int 10) else AVal.nil")
                        if (not al_truthy(xal_str_contains_p(lc, "AVal.err \"match-failure\"")))
                        else None
                    )
                    if al_truthy(ok)
                    else None
                )
        )(*(xal_translate_program(tail(p1), "R5M")))
        if al_truthy(head(p1))
        else None
    )
    src2 = ("(def nan-eq-self () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z))) (equal nan nan)))\n" + "(def nan-f32v-eq () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z)) (v (f32-vec-from-list (list nan)))) (equal v v)))\n")
    p2 = xal_parse_lisp(src2)
    r2 = (
        (
            lambda ok, lc, _dc, _lc:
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
                                                        xal_str_contains_p(lc, "aUnmodelled \"member-nan\"")
                                                        if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"assoc-nan\""))
                                                        else None
                                                    )
                                                    if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-del-nan\""))
                                                    else None
                                                )
                                                if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-has-nan\""))
                                                else None
                                            )
                                            if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-put-nan\""))
                                            else None
                                        )
                                        if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"map-get-nan\""))
                                        else None
                                    )
                                    if al_truthy(xal_str_contains_p(lc, "aUnmodelled \"equal-nan\""))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(lc, "aHasNaN"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(lc, "aF32IsNaN"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(lc, "aF64IsNaN"))
                        else None
                    )
                    if al_truthy(ok)
                    else None
                )
        )(*(xal_translate_program(tail(p2), "R5N")))
        if al_truthy(head(p2))
        else None
    )
    src3 = "(def vec-eval-test (x) #((+ x 1) 2)) (def vec-div0 () #((/ 1 0))) (def vec-impure () #((print 1)))"
    p3 = xal_parse_lisp(src3)
    r3 = (
        (
            lambda ok, lc, _dc, _lc:
                (
                    (
                        xal_str_contains_p(lc, "(AVal.vec [(AVal.pair (AVal.sym \"+\") (AVal.pair (AVal.sym \"x\") (AVal.pair (AVal.int 1) AVal.nil))), (AVal.int 2)])")
                        if (not al_truthy(xal_str_contains_p(lc, "aAdd __xal_var_x")))
                        else None
                    )
                    if al_truthy(ok)
                    else None
                )
        )(*(xal_translate_program(tail(p3), "R5V")))
        if al_truthy(head(p3))
        else None
    )
    r4 = xal_st_all_rejected_p(["(def f (x) (->> x t))", "(def f (x) (->> x (defmacro a)))", "(def f (x) (->> x (quasiquote a)))"])
    pass_ = (((r4 if al_truthy(r3) else None) if al_truthy(r2) else None) if al_truthy(r1) else None)
    return xal_st_report("r5-soundness-regression", pass_, (
        "R5-1 match nil fallthrough, R5-2 NaN equal aUnmodelled, R5-3 quoted #(...) vec, R4-13 ->> parity"
        if al_truthy(pass_)
        else ("r1=" + ("t" if al_truthy(r1) else "nil") + " r2=" + ("t" if al_truthy(r2) else "nil") + " r3=" + ("t" if al_truthy(r3) else "nil") + " r4=" + ("t" if al_truthy(r4) else "nil"))
    ))

# Verifies that every negative test snippet parses and fails translation with an error containing `needle`.
def xal_st_all_rejected_with_p(srcs, needle):
    if (srcs is None):
        return True
    else:
        return xal_let_ok_nil(p(xal_parse_lisp(head(srcs)))(), (
            lambda ok, msg, _dc, _lc:
                (
                    xal_st_all_rejected_with_p(tail(srcs), needle)
                    if ((ok is None) and al_truthy(xal_str_contains_p(msg, needle)))
                    else None
                )
        )(*(xal_translate_program(p, "RejectTest"))))

# Prepares offline Wave 2 negative checks and a live Lean 4.36.0 kernel suite for polymorphic defs, type aliases, and fn types.
# !caps: !fs
def xal_st_prep_wave2(lean_bin, tmp_dir, use_pre):
    cyc_ok = xal_st_all_rejected_with_p([
        "(type A A) (def f ((x i64)) -> i64 x)",
        "(type A (list A)) (def f ((x i64)) -> i64 x)",
        "(type A B) (type B A) (def f ((x i64)) -> i64 x)",
        "(type (F a) (list (F a))) (def f ((x i64)) -> i64 x)",
        "(type (A x) (B x)) (type (B y) (list (A y))) (def f ((x i64)) -> i64 x)",
        "(type A (fn (A) i64)) (def f ((x i64)) -> i64 x)",
        "(module M (type A B) (type B A) (def f ((x i64)) -> i64 x))"
    ], "Type error: cyclic type alias")
    dos_ok = xal_st_all_rejected_with_p(["(type (D0 x) (pair x x)) (type (D1 x) (D0 (D0 x))) (type (D2 x) (D1 (D1 x))) (type (D3 x) (D2 (D2 x))) (type (D4 x) (D3 (D3 x))) (type (D5 x) (D4 (D4 x))) (def f ((x (D5 i64))) -> i64 0)"], "Type error: type alias expansion limit exceeded")
    terr_ok = xal_st_all_rejected_with_p([
        "(type (Table v) (map str v)) (def f ((x Table)) -> i64 0)",
        "(type (Table v) (map str v)) (def f ((x (Table i64 str))) -> i64 0)",
        "(type (Table v) (map str v)) (def f ((x (Table))) -> i64 0)",
        "(type Score i64) (def f ((x (Score i64))) -> i64 0)",
        "(type Score i64) (def f ((x (Score))) -> i64 0)",
        "(type Score) (def f ((x i64)) -> i64 x)",
        "(type Score i64 str) (def f ((x i64)) -> i64 x)",
        "(type (Bad) i64) (def f ((x i64)) -> i64 x)",
        "(type (Bad a a) (pair a a)) (def f ((x i64)) -> i64 x)",
        "(type i64 str) (def f ((x i64)) -> i64 x)",
        "(type Foo i64) (type Foo str) (def f ((x i64)) -> i64 x)",
        "(type Foo i64) (struct Foo (x i64))",
        "(type Bad UnknownType) (def f ((x i64)) -> i64 x)",
        "(type BadNil nil) (def f ((x i64)) -> i64 x)",
        "(type BadT t) (def f ((x i64)) -> i64 x)",
        "(type BadWc _) (def f ((x i64)) -> i64 x)",
        "(def (bad) ((x i64)) -> i64 x)",
        "(def (bad a a) ((x a)) -> a x)",
        "(def (bad i64) ((x i64)) -> i64 x)",
        "(def (bad !a) ((x i64)) -> i64 x)",
        "(def (bad a/b) ((x i64)) -> i64 x)",
        "(def (bad 123) ((x i64)) -> i64 x)",
        "(def (bad a . b) ((x a)) -> a x)",
        "(module M (def (bad) ((x i64)) -> i64 x))"
    ], "Type error:")
    leak_ok = xal_st_all_rejected_p([
        "(def (id q) ((x q)) -> q x) (def leaked ((x q)) -> q x)",
        "(def (id q) ((x q)) -> q x) (def leaked-let ((x i64)) -> i64 (let (((y q) x)) y))",
        "(type (Table v) (map str v)) (def leaked-tp ((x v)) -> v x)",
        "(def bad-fn1 ((f (fn i64 i64))) -> i64 0)",
        "(def bad-fn2 ((f (fn (i64)))) -> i64 0)",
        "(module M (export f) (type Secret i64) (def f ((x Secret)) -> Secret x)) (import M :as m) (def leak ((x m/Secret)) -> i64 x)",
        "(def bad-nb1 ((v (!vec (!map str i64)))) -> i64 0)",
        "(def bad-nb2 ((v (vec (!vec i64)))) -> i64 0)",
        "(def bad-nb3 ((v (vec !vec))) -> i64 0)",
        "(def bad-nb4 ((v (map str !map))) -> i64 0)",
        "(def bad-nb5 ((v (!list i64))) -> i64 0)",
        "(def bad-arg-nil ((v (vec nil))) -> i64 0)",
        "(def bad-arg-t ((v (list t))) -> i64 0)",
        "(def bad-arg-wc ((v (pair i64 _))) -> i64 0)",
        "(def bad-fn-nil ((f (fn (nil) i64))) -> i64 0)",
        "(struct BadBang1 (v (!vec i64)))",
        "(struct BadBang2 (m (!map str i64)))",
        "(struct BadBang3 (v !vec))",
        "(type UV (!vec i64)) (struct BadBangAlias (v UV))",
        "(struct Foo (a i64)) (def (id Foo) ((x Foo)) -> Foo (ensures (= (Foo-a result) (Foo-a x))) x)",
        "(data Foo (MkFoo (a i64))) (def (id Foo) ((x Foo)) -> Foo (ensures (equal result x)) x)",
        "(data BadDataBang1 (Mk (v (!vec i64))))",
        "(data BadDataBang2 (Mk (v !vec)))",
        "(type UV (!vec i64)) (data BadDataBangAlias (Mk (v UV)))",
        "(def bad-ret1 () -> (list (Bogus)) nil)",
        "(def bad-ret2 () -> (vec (Bogus)) (vec))",
        "(def bad-ret3 () -> (vec (!vec i64)) (vec))",
        "(def bad-ret4 () -> (map (Bogus)) (map))",
        "(type UV (!vec i64)) (def bad-ret5 () -> (vec UV) (vec))",
        "(module M (def bad-ret-mod () -> (vec (Bogus)) (vec)))",
        "(struct (Box a) (v a)) (def bad-ret6 () -> (Box (Bogus)) (make-Box 1))",
        "(def bad-val0 () -> (values) 0)",
        "(def bad-st1 ((x (struct (list i64)))) -> i64 0)",
        "(module M (def bad-val0-m () -> (values) 0))",
        "(module M (def bad-st1-m ((x (struct (list i64)))) -> i64 0))",
        "(data (Opt a) (OEmpty) (OSome (v a))) (def (f b) ((x a)) -> b x)"
    ])
    src = ("(type TopScore i64)\n" + "(module TopRefMod\n" + "  (export WrapTop make-WrapTop WrapTop-v get-top)\n" + "  (struct WrapTop (v TopScore))\n" + "  (def get-top ((w WrapTop)) -> TopScore (WrapTop-v w)))\n" + "(module ResMod\n" + "  (export mod-res-tp)\n" + "  (def (mod-res-tp result) ((xs (list result))) -> (list result) xs))\n" + "(module M\n" + "  (export MScore MTable mswap mbump)\n" + "  (type MScore i64)\n" + "  (type (MTable v) (map str v))\n" + "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" + "    (cons (cdr p) (car p)))\n" + "  (def mbump ((s MScore (> s 0))) -> (MScore (> result 1))\n" + "    (+ s 1)))\n" + "(module N\n" + "  (import M :as mm)\n" + "  (export use-m MBox make-MBox MBox-v)\n" + "  (struct MBox (v mm/MScore))\n" + "  (def use-m ((s mm/MScore (> s 0))) -> (mm/MScore (> result 1))\n" + "    (mm/mbump s)))\n" + "(import M)\n" + "(import N :only (use-m))\n" + "(import TopRefMod :as tr)\n" + "(import ResMod :as rm)\n" + "(type Score i64)\n" + "(type Env (map str i64))\n" + "(type (Table v) (map str v))\n" + "(type ScoreTable (Table Score))\n" + "(type (Pair2 x) (pair x x))\n" + "(type (Quad x) (Pair2 (Pair2 x)))\n" + "(type Thunk (fn () Score))\n" + "(type BinOp (fn (Score Score) Score))\n" + "(struct Player (name str) (score Score) (bag (Table Score)))\n" + "(struct SingleScore (val Score))\n" + "(struct Hook (run (fn () i64)) (prio Score))\n" + "(struct ShadowT (a i64))\n" + "(data Outcome (Win (pts Score)) (Lose (env Env)))\n" + "(data (WOpt a) (WNone) (WSome (v a)))\n" + "(type (WWrap x) (WOpt x))\n" + "(def (id a) ((x a)) -> a x)\n" + "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n" + "(def (id-let a) ((x a)) -> a (let (((tmp a) x)) tmp))\n" + "(def- (local-second a b) ((x a) (y b)) -> b y)\n" + "(defun (dup a) ((x a)) -> (pair a a) (cons x x))\n" + "(defun-local (snd-pair a b) ((p (pair a b))) -> b (cdr p))\n" + "(def (quad-id a) ((q (Quad a))) -> (Quad a) q)\n" + "(def (id-res-tp result) ((xs (list result))) -> (list result) xs)\n" + "(def (len-shadow ShadowT) ((xs (list ShadowT))) -> (i64 (>= result 0)) (length xs))\n" + "(def wrap-wopt ((w (WWrap a))) -> (WWrap (WOpt a)) (WSome w))\n" + "(def is-nonempty ((xs list)) -> bool (not (null xs)))\n" + "(def list-ref-pred ((xs list)) -> (list (is-nonempty result))\n" + "  (requires (not (null xs)))\n" + "  xs)\n" + "(def add-scores ((a Score (> a 0)) (b Score (> b 0))) -> (Score (> result 0))\n" + "  (let (((s Score) (+ a b))) s))\n" + "(def outcome-pts ((o Outcome)) -> Score\n" + "  (match o ((Win p) p) ((Lose _) 0)))\n" + "(def env-get ((e Env)) -> Score (get-or e \"hp\" 0))\n" + "(def tbl-get ((tb ScoreTable)) -> Score (get-or tb \"k\" 0))\n" + "(def use-unqual ((s MScore) (tb (MTable MScore))) -> MScore (+ s (get-or tb \"x\" 0)))\n" + "(def keep-thunk ((f (fn () i64))) -> (fn () i64) f)\n" + "(def keep-binop ((f (fn (i64 i64) i64)) (x i64)) -> i64 (+ x 1))\n" + "(def keep-alias-fn ((f Thunk) (g BinOp)) -> (pair Thunk BinOp) (cons f g))\n" + "(def (keep-poly-fn a b) ((f (fn (a b) a))) -> (fn (a b) a) f)\n" + "(def dyn-binop ((f (fn (i64 i64) i64)) (a i64) (b i64)) -> i64 !dyn (funcall f a b))\n" + "(law id-self (x) (id x) x)\n" + "(law swap-involutive (x y) (swap (swap (cons x y))) (cons x y))\n" + "(law id-let-self (x) (id-let x) x)\n" + "(law dup-swap (x) (swap (dup x)) (dup x))\n" + "(law mod-swap-invol (x y) (mswap (mswap (cons x y))) (cons x y))\n")
    pres = xal_parse_lisp(src)
    if ((cyc_ok is None) or
        (dos_ok is None) or
        (terr_ok is None) or
        (leak_ok is None) or
        (head(pres) is None)):
        return [
            sym("done"),
            None,
            ("cyclic type alias not rejected with expected error" if (cyc_ok is None) else ("exponential type alias bomb not rejected with limit error" if (dos_ok is None) else ("arity mismatch or malformed header not rejected with Type error" if (terr_ok is None) else ("leaked type param, nested !, bad data !, bad ret, or malformed fn type not rejected" if (leak_ok is None) else tail(pres)))))
        ]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "Wave2Test", use_pre)
        if (ok is None):
            return [sym("done"), None, lean_code]
        else:
            p = (tmp_dir + "/wave2_test.lean")
            full = (lean_code + "\ntheorem st_wave2_eval :\n" + "    Wave2Test.id (.int 7) = .int 7 ∧\n" + "    Wave2Test.swap (.pair (.int 1) (.str \"a\")) = .pair (.str \"a\") (.int 1) ∧\n" + "    Wave2Test.add_scores_typed 3 4 (by omega) (by omega) = 7 ∧\n" + "    Wave2Test.outcome_pts_typed (Wave2Test.Outcome.win 99) = 99 ∧\n" + "    Wave2Test.m_mbump_typed 41 (by omega) = 42 ∧\n" + "    Wave2Test.n_use_m_typed 41 (by omega) = 42 ∧\n" + "    Wave2Test.toprefmod_get_top_typed (Wave2Test.ToprefmodWraptop.mk 77) = 77 ∧\n" + "    Wave2Test.len_shadow_typed [.int 1, .str \"b\"] = 2 ∧\n" + "    Wave2Test.m_mswap (.pair (.int 2) (.int 3)) = .pair (.int 3) (.int 2) ∧\n" + "    Wave2Test.keep_thunk (.int 5) = .int 5 ∧\n" + "    Wave2Test.keep_binop (.int 0) (.int 9) = .int 10 := by decide\n" + "#print axioms st_wave2_eval\n")
            no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full, "sorry"))))
            has_specs = (
                (
                    (
                        (
                            (
                                (
                                    xal_str_contains_p(lean_code, "theorem law_mod_swap_invol")
                                    if al_truthy(xal_str_contains_p(lean_code, "theorem law_swap_involutive"))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(lean_code, "def len_shadow_typed (__xal_var_xs : List AVal) : Int"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(lean_code, "theorem len_shadow_spec"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(lean_code, "theorem n_use_m_spec"))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(lean_code, "theorem m_mbump_spec"))
                    else None
                )
                if al_truthy(xal_str_contains_p(lean_code, "theorem add_scores_spec"))
                else None
            )
            write_file(p, full)
            return [sym("run"), [["wave2_test", p]], [p, dcnt, no_sorry_src, has_specs]]

# Evaluates the Lean 4.36.0 kernel result for the Wave 2 Haskell-style typing parity self-test.
# !caps: (!io !exec)
def xal_st_finish_wave2(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("wave2-typing-parity-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("wave2-typing-parity-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        p = al_at(st, 0)
        dcnt = al_at(st, 1)
        no_sorry_src = al_at(st, 2)
        has_specs = al_at(st, 3)
        rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "wave2_test", p, use_pre)
        rc = nth(0, rx)
        out = nth(1, rx)
        err = nth(2, rx)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        no_warn = xal_st_no_warn_p(out, err)
        pass_ = (
            (
                ((has_specs if al_truthy(no_warn) else None) if al_truthy(no_sorry_ax) else None)
                if al_truthy(no_sorry_src)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("wave2-typing-parity-lean4", pass_, (
            ("exit=0 sorry=0 warns=0 neg_rejected=68 defuns=" + str(dcnt))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " has_specs=" + ("t" if al_truthy(has_specs) else "nil") + " err=" + err + " out=" + out)
        ))

# Types-audit (V-01..V-10) sound positives: payload/field arithmetic with validated ints, guarded boundaries, bool
# truthiness, explicit-ctor matches, non-negative decreases, inductive binder capture, double-paren structs.
def xal_st_ta_pos_src():
    return ("(data (Opt a) (ONone) (OSome (val a)))\n" + "(struct (Bx a) (val a))\n" + "(data Lst (Empty) (Link (h i64) (tl Lst)))\n" + "(data Tk (TNum (n i64)) (TStr (s str)))\n" + "(data (Res ok err) (ROk (val ok)) (RErr (err err)))\n" + "(struct Pt2 ((x i64) (y i64)))\n" + "(type (Wrap a) (list a))\n" + "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n" + "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n" + "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n" + "(def opt-add ((o (Opt i64)) (k i64 (and (>= k 0) (< k 10)))) -> (i64 (>= result 0))\n" + "  (match o ((ONone) k) ((OSome n) (if (< n 0) k (+ n k)))))\n" + "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (Bx-val b))) (if (< x 1) 1 x)))\n" + "(def str-len-ok2 ((s str)) -> (i64 (>= result 0)) (len s))\n" + "(def bx-str-len ((b (Bx str))) -> (i64 (>= result 0)) (str-len-ok2 (Bx-val b)))\n" + "(def b-truth ((b bool) (x i64 (and (>= x 0) (< x 1000)))) -> (i64 (>= result 0)) (if b x (+ x 1)))\n" + "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (+ 1 (lst-len tl)))))\n" + "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n" + "(def res-or ((r (Res i64 str))) -> (i64 (>= result 0)) (match r ((ROk v) (if (< v 0) 0 v)) ((RErr _) 0)))\n" + "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n" + "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n" + "(def pt2-x0 ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0)) (pt2-x p))\n" + "(def wrap-id ((xs (Wrap i64))) -> (Wrap i64) xs)\n" + "(data P2or (Pr2 (a i64) (b i64)))\n" + "(data Qor (QA (x i64) (y i64)) (QC))\n" + "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n" + "(def or-guard-multi () -> (i64 (= result 2))\n" + "  (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n" + "(def or-guard-g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0)))\n" + "(law or-guard-g-59 () (or-guard-g (list 5 9)) 0)\n" + "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n")

# Types-audit negatives refused at extraction: equal/eq and two-unvalidated arithmetic on payloads/fields/bools,
# catch-all arms and `len` on unvalidated values, compiler-split refinements mentioning `result` (V-03), literal
# patterns (F1) and struct patterns (F3) on unvalidated values.
def xal_st_ta_extract_negs():
    return [
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
        "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
        "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
        "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match v (0 1) (_ 1)))))",
        "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
        "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
        "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
        "(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
        "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
        "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
        "(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 1)) (if (equal (Bx-val b) (Bx-val b)) 1 0))",
        "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome n) (if (= n n) 1 0))))",
        "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64)) (p (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome a) (match p ((ONone) 1) ((OSome b) (if (= (+ a b) (+ b a)) 1 0))))))",
        "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
        "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
        "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
        "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
        "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
        "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
        "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
        "(struct (Bx a) (val a)) (def f ((b (Bx str))) -> (i64 (>= result 0)) (len (Bx-val b)))",
        "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
        "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
        "(data (Result o e) (Ok (v o)) (Err (e e))) (data (Opt a) (ONone) (OSome (val a))) (def f ((x i64)) -> (Opt (Result i64 str)) (ONone))"
    ]

# Negatives that extract but whose spec theorem the Lean kernel must refute: no fix61 range on payloads or generic
# fields (V-02/V-05), decreases measures that are not provably non-negative on entry (V-06), a guarded `or` clause
# retried per alternative (F2, typed and AVal/law models), and no integer identity on two unvalidated ints (F1).
def xal_st_ta_kernel_negs():
    return [
        "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
        "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
        "(def g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0))) (law g-59 () (g (list 5 9)) 9)",
        "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
        "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 0)) (match o ((ONone) 0) ((OSome n) (if (> n 1152921504606846975) 1 0))))",
        "(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 0)) (if (> (Bx-val b) 1152921504606846975) 1 0))",
        "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
        "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
        "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
        "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"
    ]

# Writes one Lean file per kernel negative -> (cons jobs keys); a key is nil when the source failed to extract
# (the finish step requires every kernel negative to reach, and be refuted by, the kernel).
# !caps: !fs
def xal_st_ta_prep_negs(srcs, tmp_dir, idx, use_pre, jobs, keys):
    if (srcs is None):
        return cons(reverse(jobs), reverse(keys))
    else:
        pr = xal_parse_lisp(head(srcs))
        if (head(pr) is None):
            return xal_st_ta_prep_negs(tail(srcs), tmp_dir, al_wrap((idx + 1)), use_pre, jobs, cons(None, keys))
        else:
            ok, code, _dc, _lc = xal_translate_program_opts(tail(pr), ("TaNeg" + str(idx)), use_pre)
            if (ok is None):
                return xal_st_ta_prep_negs(tail(srcs), tmp_dir, al_wrap((idx + 1)), use_pre, jobs, cons(None, keys))
            else:
                key = ("types_audit_neg" + str(idx))
                path = (tmp_dir + "/" + key + ".lean")
                write_file(path, code)
                return xal_st_ta_prep_negs(tail(srcs), tmp_dir, al_wrap((idx + 1)), use_pre, cons([key, path], jobs), cons(cons(key, path), keys))

# Did the kernel refute every kernel negative with a genuine proof failure (not a parse or elaboration error)?
# !caps: !exec
def xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, keys, use_pre):
    if (keys is None):
        return True
    elif (head(keys) is None):
        return None
    else:
        kp = head(keys)
        rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, head(kp), tail(kp), use_pre)
        all = (nth(1, rx) + "\n" + nth(2, rx))
        return (
            (
                (
                    xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, tail(keys), use_pre)
                    if al_truthy(xal_st_err_kinds_ok(all))
                    else None
                )
                if al_truthy(xal_str_contains_p(all, "error"))
                else None
            )
            if (not al_num_eq(nth(0, rx), 0))
            else None
        )

# Prepares the types-audit soundness suite: the positive Lean file, one file per kernel negative, and the
# extraction-time rejection check.
# !caps: !fs
def xal_st_prep_types_audit(lean_bin, tmp_dir, use_pre):
    if (lean_bin is None):
        return [sym("skip")]
    else:
        ex_rej = xal_st_all_rejected_p(xal_st_ta_extract_negs())
        pres = xal_parse_lisp(xal_st_ta_pos_src())
        if (head(pres) is None):
            return [sym("done"), None, tail(pres)]
        else:
            ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "TypesAuditTest", use_pre)
            if (ok is None):
                return [sym("done"), None, ("positive suite failed to extract: " + lean_code)]
            else:
                ppath = (tmp_dir + "/types_audit.lean")
                has_specs = (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                xal_str_contains_p(lean_code, "theorem opt_diff_spec")
                                                if al_truthy(xal_str_contains_p(lean_code, "theorem law_or_guard_g_59"))
                                                else None
                                            )
                                            if al_truthy(xal_str_contains_p(lean_code, "theorem or_guard_multi_spec"))
                                            else None
                                        )
                                        if al_truthy(xal_str_contains_p(lean_code, "theorem or_guard_twin_spec"))
                                        else None
                                    )
                                    if al_truthy(xal_str_contains_p(lean_code, "theorem pt2_x0_spec"))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(lean_code, "theorem res_or_spec"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(lean_code, "theorem down_spec"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(lean_code, "theorem nr_dec_spec"))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(lean_code, "theorem opt_clamp_spec"))
                    else None
                )
                no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(lean_code, "sorry"))))
                nr = (write_file(ppath, lean_code), xal_st_ta_prep_negs(xal_st_ta_kernel_negs(), tmp_dir, 0, use_pre, None, None))[-1]
                return [
                    sym("run"),
                    cons(["types_audit", ppath], head(nr)),
                    [ppath, dcnt, no_sorry_src, has_specs, ex_rej, tail(nr)]
                ]

# Checks the types-audit suite: positive specs kernel-proved without sorry, every extraction negative refused, and
# every kernel negative refuted by the Lean kernel.
# !caps: (!io !exec)
def xal_st_finish_types_audit(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("types-audit-v01-v10-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("types-audit-v01-v10-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        ppath = al_at(st, 0)
        dcnt = al_at(st, 1)
        no_sorry_src = al_at(st, 2)
        has_specs = al_at(st, 3)
        ex_rej = al_at(st, 4)
        nkeys = al_at(st, 5)
        rx = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "types_audit", ppath, use_pre)
        rc = nth(0, rx)
        out = nth(1, rx)
        err = nth(2, rx)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, nkeys, use_pre)
        pass_ = (
            (
                (
                    ((kern_ok if al_truthy(ex_rej) else None) if al_truthy(has_specs) else None)
                    if al_truthy(no_sorry_ax)
                    else None
                )
                if al_truthy(no_sorry_src)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report("types-audit-v01-v10-lean4", pass_, (
            ("exit=0 sorry=0 defuns=" + str(dcnt) + " extract_rejected=" + str(xal_proper_list_len(xal_st_ta_extract_negs())) + " kernel_refuted=" + str(xal_proper_list_len(nkeys)))
            if al_truthy(pass_)
            else ("rc=" + str(rc) + " has_specs=" + ("t" if al_truthy(has_specs) else "nil") + " extract_rejected=" + ("t" if al_truthy(ex_rej) else "nil") + " kernel_refuted=" + ("t" if al_truthy(kern_ok) else "nil") + " err=" + err + " out=" + out)
        ))

# Runs all offline and Lean-kernel self-test suites sequentially using the precompiled AlienPrelude .olean (when Lean is present).
# !caps: (!io !fs !exec)
def xal_run_self_test_serial(lean_bin, tmp_dir):
    pre_ok = (True if (lean_bin is None) else xal_st_build_prelude(lean_bin, tmp_dir, 4))
    use_pre = (pre_ok if (not (lean_bin is None)) else None)
    if (not al_truthy(pre_ok)):
        return None
    else:
        k1 = xal_st_purity_reject()
        k2 = xal_st_finish_live(lean_bin, tmp_dir, xal_st_prep_live(lean_bin, tmp_dir, use_pre), None, use_pre)
        k3 = xal_st_finish_typed(lean_bin, tmp_dir, xal_st_prep_typed(lean_bin, tmp_dir, use_pre), None, use_pre)
        k4 = xal_st_finish_contracts(lean_bin, tmp_dir, xal_st_prep_contracts(lean_bin, tmp_dir, use_pre), None, use_pre)
        k5 = xal_st_finish_adt(lean_bin, tmp_dir, xal_st_prep_adt(lean_bin, tmp_dir, use_pre), None, use_pre)
        k6 = xal_st_finish_decreases(lean_bin, tmp_dir, xal_st_prep_decreases(lean_bin, tmp_dir, use_pre), None, use_pre)
        k7 = xal_st_finish_hardening(lean_bin, tmp_dir, xal_st_prep_hardening(lean_bin, tmp_dir, use_pre), None, use_pre)
        k8 = xal_st_finish_sprint234(lean_bin, tmp_dir, xal_st_prep_sprint234(lean_bin, tmp_dir, use_pre), None, use_pre)
        k9 = xal_st_finish_model_fidelity(lean_bin, tmp_dir, xal_st_prep_model_fidelity(lean_bin, tmp_dir, use_pre), None, use_pre)
        k10 = xal_st_reader_parity()
        k11 = xal_st_bare_ctor_reject()
        k12 = xal_st_finish_soundness2(lean_bin, tmp_dir, xal_st_prep_soundness2(lean_bin, tmp_dir, use_pre), None, use_pre)
        k13 = xal_st_finish_thread(lean_bin, tmp_dir, xal_st_prep_thread(lean_bin, tmp_dir, use_pre), None, use_pre)
        k14 = xal_st_r5_soundness()
        k15 = xal_st_finish_wave2(lean_bin, tmp_dir, xal_st_prep_wave2(lean_bin, tmp_dir, use_pre), None, use_pre)
        k16 = xal_st_finish_types_audit(lean_bin, tmp_dir, xal_st_prep_types_audit(lean_bin, tmp_dir, use_pre), None, use_pre)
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
                                                (
                                                    (
                                                        (
                                                            (((k16 if al_truthy(k15) else None) if al_truthy(k14) else None) if al_truthy(k13) else None)
                                                            if al_truthy(k12)
                                                            else None
                                                        )
                                                        if al_truthy(k11)
                                                        else None
                                                    )
                                                    if al_truthy(k10)
                                                    else None
                                                )
                                                if al_truthy(k9)
                                                else None
                                            )
                                            if al_truthy(k8)
                                            else None
                                        )
                                        if al_truthy(k7)
                                        else None
                                    )
                                    if al_truthy(k6)
                                    else None
                                )
                                if al_truthy(k5)
                                else None
                            )
                            if al_truthy(k4)
                            else None
                        )
                        if al_truthy(k3)
                        else None
                    )
                    if al_truthy(k2)
                    else None
                )
                if al_truthy(k1)
                else None
            )
            if al_truthy(xal_st_callgraph_cycles())
            else None
        )

# Precompiles AlienPrelude.olean once, prepares all Lean self-test files, verifies them concurrently via bounded-thread workers, and reports in order.
# !caps: (!io !fs !exec !actors !try)
def xal_run_self_test_parallel(lean_bin, tmp_dir, njobs):
    pre_ok = xal_st_build_prelude(lean_bin, tmp_dir, 4)
    wthreads = (2 if (njobs <= 4) else 1)
    if (not al_truthy(pre_ok)):
        return None
    else:
        k1 = xal_st_purity_reject()
        p2 = xal_st_prep_live(lean_bin, tmp_dir, True)
        p3 = xal_st_prep_typed(lean_bin, tmp_dir, True)
        p4 = xal_st_prep_contracts(lean_bin, tmp_dir, True)
        p5 = xal_st_prep_adt(lean_bin, tmp_dir, True)
        p6 = xal_st_prep_decreases(lean_bin, tmp_dir, True)
        p7 = xal_st_prep_hardening(lean_bin, tmp_dir, True)
        p8 = xal_st_prep_sprint234(lean_bin, tmp_dir, True)
        p9 = xal_st_prep_model_fidelity(lean_bin, tmp_dir, True)
        p12 = xal_st_prep_soundness2(lean_bin, tmp_dir, True)
        p13 = xal_st_prep_thread(lean_bin, tmp_dir, True)
        p15 = xal_st_prep_wave2(lean_bin, tmp_dir, True)
        p16 = xal_st_prep_types_audit(lean_bin, tmp_dir, True)
        all_jobs = xal_st_collect_jobs([p8, p15, p9, p12, p3, p4, p7, p16, p6, p2, p5, p13], None)
        res_map = xal_st_run_lean_pool(lean_bin, tmp_dir, all_jobs, njobs, wthreads, True)
        k2 = xal_st_finish_live(lean_bin, tmp_dir, p2, res_map, True)
        k3 = xal_st_finish_typed(lean_bin, tmp_dir, p3, res_map, True)
        k4 = xal_st_finish_contracts(lean_bin, tmp_dir, p4, res_map, True)
        k5 = xal_st_finish_adt(lean_bin, tmp_dir, p5, res_map, True)
        k6 = xal_st_finish_decreases(lean_bin, tmp_dir, p6, res_map, True)
        k7 = xal_st_finish_hardening(lean_bin, tmp_dir, p7, res_map, True)
        k8 = xal_st_finish_sprint234(lean_bin, tmp_dir, p8, res_map, True)
        k9 = xal_st_finish_model_fidelity(lean_bin, tmp_dir, p9, res_map, True)
        k10 = xal_st_reader_parity()
        k11 = xal_st_bare_ctor_reject()
        k12 = xal_st_finish_soundness2(lean_bin, tmp_dir, p12, res_map, True)
        k13 = xal_st_finish_thread(lean_bin, tmp_dir, p13, res_map, True)
        k14 = xal_st_r5_soundness()
        k15 = xal_st_finish_wave2(lean_bin, tmp_dir, p15, res_map, True)
        k16 = xal_st_finish_types_audit(lean_bin, tmp_dir, p16, res_map, True)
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
                                                (
                                                    (
                                                        (
                                                            (((k16 if al_truthy(k15) else None) if al_truthy(k14) else None) if al_truthy(k13) else None)
                                                            if al_truthy(k12)
                                                            else None
                                                        )
                                                        if al_truthy(k11)
                                                        else None
                                                    )
                                                    if al_truthy(k10)
                                                    else None
                                                )
                                                if al_truthy(k9)
                                                else None
                                            )
                                            if al_truthy(k8)
                                            else None
                                        )
                                        if al_truthy(k7)
                                        else None
                                    )
                                    if al_truthy(k6)
                                    else None
                                )
                                if al_truthy(k5)
                                else None
                            )
                            if al_truthy(k4)
                            else None
                        )
                        if al_truthy(k3)
                        else None
                    )
                    if al_truthy(k2)
                    else None
                )
                if al_truthy(k1)
                else None
            )
            if al_truthy(xal_st_callgraph_cycles())
            else None
        )

# Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
# !caps: (!io !fs !exec !actors !try)
def xal_run_self_test_in(opts: dict[str, Any], tmp_dir: str) -> int:
    t0 = sys_time_ns()
    lean_bin = xal_resolve_lean(al_map_get_or(opts, "lean", None))
    njobs = al_map_get_or(opts, "jobs", 6)
    all_ok = (
        xal_run_self_test_serial(lean_bin, tmp_dir)
        if ((lean_bin is None) or (njobs <= 1))
        else xal_run_self_test_parallel(lean_bin, tmp_dir, njobs)
    )
    ms = xal_format_ms((sys_time_ns() - t0))
    print(
        ("SELF-TEST " + (
            ("PASSED WITH 12 SKIPPED CHECKS (lean not found)" if (lean_bin is None) else "ALL PASSED")
            if al_truthy(all_ok)
            else "FAILED"
        ) + " in " + ms + " ms" + (
            " (12 lean-dependent checks SKIPPED: lean not found; they are NOT counted as PASS)"
            if (lean_bin is None)
            else ""
        ))
    )
    if al_truthy(all_ok):
        return 0
    else:
        return 1

# Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally.
# !caps: (!io !fs !exec !actors !try)
def xal_run_self_test(opts):
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-lean-test.XXXXXXXX"
        ],
        ""
    )
    tmp_dir = xal_trim_right(nth(1, ex))
    if ((not al_num_eq(head(ex), 0)) or al_num_eq(al_len(tmp_dir), 0)):
        return xal_err("could not create private Lean self-test directory")
    else:
        result = xa_try((lambda : xal_run_self_test_in(opts, tmp_dir)))
        cleanup = sys_exec(["/usr/bin/rm", "-rf", "--", tmp_dir], "")
        if (not al_num_eq(head(cleanup), 0)):
            return xal_err("could not remove private Lean self-test directory")
        elif al_eq(al_at(result, 0), sym("ok")):
            return al_at(result, 1)
        else:
            return xal_err(("Lean self-test failed: " + format_sexp(al_at(result, 1))))

# Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0.
# !caps: !io
def xal_print_help():
    print("Alien -> Lean 4 Mechanized Pure AST Extractor")
    print("")
    print("Usage: alien-lean [options]")
    print("  --file <in.aln>      Input pure Alien source file to translate")
    print("  --out <out.lean>     Output Lean 4 file path (default: stdout)")
    print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)")
    print("  --lean <path>        Explicit lean4 binary path for --self-test")
    print("  --jobs <N>           Parallel lean workers for --self-test (1..16, default: 6)")
    print("  --stats              Print LEAN stats line")
    print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)")
    print("  --help, -h           Show this help message")
    return 0

# Builds the default CLI options map (`module="AlienExtracted"`, `jobs=6`).
def xal_default_opts() -> dict[str, Any]:
    return map_put(map_put({}, "module", "AlienExtracted"), "jobs", 6)

# Consumes a required string argument following a CLI flag and resumes argument parsing.
def xal_take_str(flag: str, rest: XalStrList, opts: dict[str, Any], key: str) -> XalResPair:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xal_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`.
def xal_parse_jobs_str(s: str):
    n = al_len(s)
    if (al_num_eq(n, 0) or (not al_truthy(xal_all_digits(s, 0, n)))):
        return None
    else:
        v = al_int(s)
        if ((v >= 1) and (v <= 16)):
            return al_wrap((0 + v))
        else:
            return None

# Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values.
def xal_take_jobs(rest: XalStrList, opts: dict[str, Any]) -> XalResPair:
    if (rest is None):
        return cons(None, cons("missing value for --jobs", 2))
    else:
        v = xal_parse_jobs_str(head(rest))
        if (v is None):
            return cons(None, cons(("invalid --jobs value (expected integer 1..16): " + head(rest)), 2))
        else:
            return xal_parse_args_loop(tail(rest), map_put(opts, "jobs", v))

# Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic.
def xal_parse_args_loop(args: XalStrList, opts: dict[str, Any]) -> XalResPair:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xal_parse_args_loop(rest, map_put(opts, "help", True))
        elif al_equal(a, "--file"):
            return xal_take_str(a, rest, opts, "file")
        elif al_equal(a, "--out"):
            return xal_take_str(a, rest, opts, "out")
        elif al_equal(a, "--module"):
            return xal_take_str(a, rest, opts, "module")
        elif al_equal(a, "--lean"):
            return xal_take_str(a, rest, opts, "lean")
        elif al_equal(a, "--jobs"):
            return xal_take_jobs(rest, opts)
        elif al_equal(a, "--stats"):
            return xal_parse_args_loop(rest, map_put(opts, "stats", True))
        elif al_equal(a, "--self-test"):
            return xal_parse_args_loop(rest, map_put(opts, "self-test", True))
        elif al_equal(a, "--"):
            return cons(True, opts)
        else:
            return cons(None, ("unknown argument: " + a))

# Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`.
def xal_format_stats(dcnt, pure_ok, lcnt, ms):
    return ("LEAN defuns=" + str(dcnt) + " pure_ok=" + ("t" if al_truthy(pure_ok) else "nil") + " lean_lines=" + str(lcnt) + " ms=" + str(ms))

# Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats.
# !caps: (!io !fs)
def xal_run_extract_file(opts: dict[str, Any]) -> int:
    in_path = al_map_get_or(opts, "file", None)
    if (in_path is None):
        return xal_err("missing --file <in.aln> (or pass --self-test / --help)")
    elif (not al_truthy(xal_regular_file_p(in_path))):
        return xal_err(("input file not found: " + in_path))
    else:
        t0 = sys_time_ns()
        pres = xal_parse_lisp_guarded(read_file(in_path))
        if (head(pres) is None):
            return xal_err(("parse error in " + in_path + ": " + tail(pres)))
        else:
            mod_name = al_map_get_or(opts, "module", "AlienExtracted")
            out_path = al_map_get_or(opts, "out", None)
            want_stats = al_map_get_or(opts, "stats", None)
            ok, res, dcnt, lcnt = xal_translate_program(tail(pres), mod_name)
            if (ok is None):
                return xal_err(res)
            else:
                ms = xal_ms_since(t0)
                st_line = xal_format_stats(dcnt, True, lcnt, ms)
                if (not (out_path is None)):
                    write_file(out_path, res)
                    if al_truthy(want_stats):
                        print(st_line)
                else:
                    xal_write_stdout(res)
                    if al_truthy(want_stats):
                        xal_write_stderr((st_line + "\n"))
                return 0

# Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, and single-file Lean 4 extraction.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main():
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xal_err("no arguments given (use --help for usage)")
    else:
        pres = xal_parse_args_loop(args, xal_default_opts())
        if (head(pres) is None):
            if pairp(tail(pres)):
                return xal_err_code(head(tail(pres)), tail(tail(pres)))
            else:
                return xal_err(tail(pres))
        else:
            opts = tail(pres)
            if al_truthy(opts.get("help")):
                return xal_print_help()
            elif al_truthy(opts.get("self-test")):
                return xal_run_self_test(opts)
            else:
                return xal_run_extract_file(opts)

