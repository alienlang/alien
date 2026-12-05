# [Alien pure view (python) | 469 fns, 0 structs | 35 effectful]
# effects: sys-exec=24, pmap=2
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

# Rebuild CST item replacing its node while preserving lead-triv & eol-cmt (single-eval).
# macro
def xaf_item_with_node(it, nd):
    return [sym("let"), [[sym("it#"), it]], [sym("xaf-mk-item"), [sym("xaf-item-triv"), sym("it#")], nd, [sym("xaf-item-eol"), sym("it#")]]]

# Return (values t (xaf-mk-list-node items trail)) if chg, else (values nil orig).
# macro
def xaf_ret_list_if(chg, items, trail, orig):
    return [sym("if"), chg, [sym("values"), [sym("not"), None], [sym("xaf-mk-list-node"), items, trail]], [sym("values"), None, orig]]

# Eager self-test runner (runs every form without short-circuiting) + unchanged helper.
# macro
def xaf_all_pass(*forms):
    if (forms is None):
        return [sym("not"), None]
    elif (tail(forms) is None):
        return head(forms)
    else:
        return [sym("let"), [[sym("ok#"), head(forms)], [sym("rest#"), [sym("xaf-all-pass"), *tail(forms)]]], [sym("and"), sym("ok#"), sym("rest#")]]

# Self-test helper asserting that formatting leaves a source snippet byte-identical.
# macro
def xaf_st_unchanged(name, src, flags):
    return [sym("let"), [[sym("s#"), src]], [sym("xaf-st-case"), name, sym("s#"), sym("s#"), flags]]

# Shared type aliases for common formatter containers and pure higher-order callbacks.
type XafStrList = list[str]

type XafStrSet = dict[str, bool]

type XafStrMap = dict[str, str]

type XafParseRes = tuple[bool, Any]

type XafPred[A] = Callable[[A], bool]

type XafCmp[A] = Callable[[A, A], bool]

# Classify ASCII whitespace bytes (space, tab, LF, CR) for tokenization.
def xaf_ws_p(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Identify delimiter bytes that terminate plain atoms in the Alien reader grammar.
def xaf_delim_p(cc: int) -> bool:
    return al_or(
        xaf_ws_p(cc),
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

# Tail-recursive accumulator measuring list length without stack growth.
def xaf_list_len_loop[A](xs: list[A], n: int) -> int:
    if (xs is None):
        return n
    else:
        return xaf_list_len_loop(tail(xs), al_wrap((n + 1)))

# Compute proper list length for AST/CST arity and bounds checks.
def xaf_list_len[A](xs: list[A]) -> int:
    return xaf_list_len_loop(xs, 0)

# Prepend reversed elements onto a tail list in linear time.
def xaf_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xaf_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Non-destructively concatenate two lists for trivia and AST item splicing.
def xaf_append[A](xs: list[A], ys: list[A]) -> list[A]:
    return xaf_rev_append(reverse(xs), ys)

# Check whether a pure predicate holds for at least one element of a list.
def xaf_any_p[A](xs: list[A], pred: XafPred[A]) -> bool:
    if (xs is None):
        return None
    elif al_truthy(pred(head(xs))):
        return True
    else:
        return xaf_any_p(tail(xs), pred)

# Check whether a pure predicate holds for every element of a list.
def xaf_all_p[A](xs: list[A], pred: XafPred[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xaf_all_p(tail(xs), pred)
    else:
        return None

# Build an indentation string using 16-, 4-, and 1-space chunks to cut allocations.
def xaf_spaces_loop(n: int, acc: XafStrList) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 16):
        return xaf_spaces_loop(al_wrap((n - 16)), cons("                ", acc))
    elif (n >= 4):
        return xaf_spaces_loop(al_wrap((n - 4)), cons("    ", acc))
    else:
        return xaf_spaces_loop(al_wrap((n - 1)), cons(" ", acc))

# Produce an indentation prefix of ASCII spaces for emitted lines.
def xaf_spaces(n: int) -> str:
    if (n <= 0):
        return ""
    else:
        return xaf_spaces_loop(n, None)

# Scan backward from a byte offset to the preceding newline to find its column.
def xaf_line_col_loop(src: str, pos: int, i: int) -> int:
    if (i < 0):
        return pos
    elif al_num_eq(al_at(src, i), 10):
        return al_wrap((pos - al_wrap((i + 1))))
    else:
        return xaf_line_col_loop(src, pos, al_wrap((i - 1)))

# Compute the 0-based source column of a token for span-preserving reindentation.
def xaf_line_col(src: str, pos: int) -> int:
    return xaf_line_col_loop(src, pos, al_wrap((pos - 1)))

# Check whether a rendered fragment spans multiple lines to decide inline vs. block layout.
def xaf_has_nl(s: str) -> bool:
    return al_bool((bytes_find_byte(s, 0, 10) >= 0))

# Strip trailing horizontal whitespace and CR bytes from the end of a comment slice.
def xaf_trim_right_loop(s: str, i: int) -> str:
    if (i <= 0):
        return ""
    else:
        c = al_at(s, al_wrap((i - 1)))
        if (al_num_eq(c, 32) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xaf_trim_right_loop(s, al_wrap((i - 1)))
        else:
            return al_sub(s, 0, i)

# Normalize captured comment text by removing trailing spaces, tabs, and CR.
def xaf_trim_right(s: str) -> str:
    return xaf_trim_right_loop(s, al_len(s))

# Locate the first newline byte in a string, or -1 if single-line.
def xaf_first_nl_pos(s: str) -> int:
    return bytes_find_byte(s, 0, 10)

# Scanner state shared by every raw-text scanner below; it mirrors the builtin reader's tokenizer (parse-lisp) exactly.
# Mode: nil = at a token start (after whitespace, a delimiter or a closed literal), 1 = inside a plain atom (a `|` there is an
# ordinary byte), 34 = inside "string", 124 = inside |symbol|. Inside a literal a backslash escapes the next byte and only the
# matching unescaped terminator closes it (`;` `(` `"` ... are ordinary bytes there). `esc` = previous byte was an escaping
# backslash.
# Check whether the raw-text scanner is currently inside a string or |symbol| literal.
def xaf_lit_p(m):
    return ((al_bool(al_num_eq(m, 34)) or al_bool(al_num_eq(m, 124))) if al_truthy(m) else None)

# Advance the raw-text scanner mode on one non-literal, non-comment byte.
def xaf_step_mode(c):
    if al_num_eq(c, 34):
        return 34
    elif al_num_eq(c, 124):
        return 124
    elif al_truthy(xaf_delim_p(c)):
        return None
    else:
        return 1

# Mode after consuming s[i,end). A `;` outside a literal skips to the end of its line. Mode 1 never survives a line end.
def xaf_scan_mode(s, i, end, m, esc):
    if (i >= end):
        if al_eq(m, 1):
            return None
        else:
            return m
    else:
        c = al_at(s, i)
        if al_truthy(xaf_lit_p(m)):
            if al_truthy(esc):
                return xaf_scan_mode(s, al_wrap((i + 1)), end, m, None)
            elif al_num_eq(c, 92):
                return xaf_scan_mode(s, al_wrap((i + 1)), end, m, True)
            elif al_num_eq(c, m):
                return xaf_scan_mode(s, al_wrap((i + 1)), end, None, None)
            else:
                return xaf_scan_mode(s, al_wrap((i + 1)), end, m, None)
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(s, i, 10)
            if ((nl < 0) or (nl >= end)):
                return None
            else:
                return xaf_scan_mode(s, nl, end, None, None)
        elif (al_eq(m, 1) and al_num_eq(c, 124)):
            return xaf_scan_mode(s, al_wrap((i + 1)), end, 1, None)
        else:
            return xaf_scan_mode(s, al_wrap((i + 1)), end, xaf_step_mode(c), None)

# Does s[i,n) (one line, starting in mode m) contain a `;` comment outside any literal?
def xaf_line_has_cmt_loop(s, i, n, m, esc):
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if al_truthy(xaf_lit_p(m)):
            if al_truthy(esc):
                return xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, m, None)
            elif al_num_eq(c, 92):
                return xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, m, True)
            elif al_num_eq(c, m):
                return xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, None, None)
            else:
                return xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, m, None)
        elif al_num_eq(c, 59):
            return True
        elif (al_eq(m, 1) and al_num_eq(c, 124)):
            return xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, 1, None)
        else:
            return xaf_line_has_cmt_loop(s, al_wrap((i + 1)), n, xaf_step_mode(c), None)

# Detect a live `;` comment on a rendered block's final line so closing parens break safely.
def xaf_has_trailing_line_cmt(s):
    if (bytes_find_byte(s, 0, 59) < 0):
        return None
    else:
        n = al_len(s)
        ls = xaf_find_last_nl(s, al_wrap((n - 1)))
        st = al_wrap((ls + 1))
        m0 = xaf_scan_mode(s, 0, st, None, None)
        return xaf_line_has_cmt_loop(s, st, n, m0, None)

# Scan backward for the final newline byte to isolate a string's last line.
def xaf_find_last_nl(s, i):
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 10):
        return i
    else:
        return xaf_find_last_nl(s, al_wrap((i - 1)))

# Construct a CST item pairing a node with its leading trivia and end-of-line comment.
def xaf_mk_item(triv, node, eol):
    return [sym("item"), triv, node, eol]

# Access the leading comments and blank-line markers attached to a CST item.
def xaf_item_triv(it):
    return al_at(it, 1)

# Access the underlying CST node wrapped by an item.
def xaf_item_node(it):
    return al_at(it, 2)

# Access the trailing same-line comment string attached to a CST item.
def xaf_item_eol(it):
    return al_at(it, 3)

# Read the structural tag ('atom, 'quote, 'list, 'vec, or 'dot) of a CST node.
def xaf_node_kind(nd):
    return al_at(nd, 0)

# Read a CST node's original source start offset (-1 for rewritten synthetic nodes).
def xaf_node_start(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return al_at(nd, 3)
    elif al_eq(k, sym("quote")):
        return al_at(nd, 3)
    elif al_eq(k, sym("dot")):
        return al_at(nd, 4)
    else:
        return al_at(nd, 3)

# Read a CST node's original source end offset for verbatim span emission.
def xaf_node_end(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return al_at(nd, 4)
    elif al_eq(k, sym("quote")):
        return al_at(nd, 4)
    elif al_eq(k, sym("dot")):
        return al_at(nd, 5)
    else:
        return al_at(nd, 4)

# Read a CST node's original starting column to compute reindentation deltas.
def xaf_node_col(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return al_at(nd, 5)
    elif al_eq(k, sym("quote")):
        return al_at(nd, 5)
    elif al_eq(k, sym("dot")):
        return al_at(nd, 6)
    else:
        return al_at(nd, 5)

# Distinguish symbol atoms (including |...| escapes) from strings and numeric literals.
def xaf_is_sym_node(nd):
    return (al_at(nd, 6) if al_eq(al_at(nd, 0), sym("atom")) else None)

# Exactly parse-lisp's number grammar (xa-std-is-int-str / xa-std-fl-lit-p): an integer is -?DIGITS; an f64 literal is
# [+-]?DIGITS(.DIGITS)?([eE][+-]?DIGITS)? with a fraction or an exponent and nothing left over. Everything else (`+5`, `1.`,
# `.5`, `1e`, `1abc`, `0x1f`, `-`) is a symbol.
# Scan past a contiguous ASCII digit run for reader-exact number classification.
def xaf_digits_end(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xaf_digits_end(s, al_wrap((i + 1)), n)
        else:
            return i

# Validate and advance past an optional float exponent (`e`/`E` with sign and digits).
def xaf_exp_end(s, i, n):
    if ((i < n) and (al_num_eq(al_at(s, i), 101) or al_num_eq(al_at(s, i), 69))):
        j = (
            al_wrap((i + 2))
            if ((al_wrap((i + 1)) < n) and
                (al_num_eq(al_at(s, al_wrap((i + 1))), 45) or al_num_eq(al_at(s, al_wrap((i + 1))), 43)))
            else al_wrap((i + 1))
        )
        k = xaf_digits_end(s, j, n)
        if al_num_eq(k, j):
            return -1
        else:
            return k
    else:
        return i

# Classify whether an unquoted atom token parses as an integer or f64 literal in parse-lisp.
def xaf_atom_is_num_p(raw):
    n = al_len(raw)
    if al_num_eq(n, 0):
        return None
    else:
        c0 = al_at(raw, 0)
        if (not (((c0 >= 48) and (c0 <= 57)) or al_num_eq(c0, 45) or al_num_eq(c0, 43))):
            return None
        else:
            i1 = (1 if (al_num_eq(c0, 45) or al_num_eq(c0, 43)) else 0)
            e1 = xaf_digits_end(raw, i1, n)
            if al_num_eq(e1, i1):
                return None
            else:
                dot = (al_bool((e1 < n)) and al_bool(al_num_eq(al_at(raw, e1), 46)))
                e2 = (xaf_digits_end(raw, al_wrap((e1 + 1)), n) if al_truthy(dot) else e1)
                if (al_truthy(dot) and al_num_eq(e2, al_wrap((e1 + 1)))):
                    return None
                elif ((not al_truthy(dot)) and al_num_eq(e1, n)):
                    return al_bool((not al_num_eq(c0, 43)))
                else:
                    e3 = xaf_exp_end(raw, e2, n)
                    return ((dot if al_truthy(dot) else al_bool((e3 > e2))) if al_num_eq(e3, n) else None)

# Name of a |...| symbol token: the bytes between the bars with `\n` `\t` `\r` unescaped and any other `\x` read as x.
def xaf_bar_name_loop(raw, i, n, acc):
    if (i >= al_wrap((n - 1))):
        return bytes_concat(reverse(acc))
    elif al_num_eq(al_at(raw, i), 92):
        e = al_at(raw, al_wrap((i + 1)))
        return xaf_bar_name_loop(raw, al_wrap((i + 2)), n, cons(
            ("\n" if al_num_eq(e, 110) else ("\t" if al_num_eq(e, 116) else ("\r" if al_num_eq(e, 114) else al_sub(raw, al_wrap((i + 1)), al_wrap((i + 2)))))),
            acc
        ))
    else:
        return xaf_bar_name_loop(raw, al_wrap((i + 1)), n, cons(al_sub(raw, i, al_wrap((i + 1))), acc))

# Matching key of a symbol token. A plain atom is its lower-cased text; |name| is the SAME symbol as the plain atom `name`
# (so it keys like it, including |t| / |T| -> "t"), except that names the reader would not read back as a symbol (nil,
# numbers, `.`, `"`-leading names, the empty name) or names already starting with "|" get a "|" prefix so the map is
# bijective and no plain atom, string literal, or distinct bar symbol can ever alias another.
def xaf_bar_low(raw):
    name = xaf_bar_name_loop(raw, 1, al_len(raw), None)
    low = string_downcase(name)
    if (al_equal(low, "nil") or
        al_equal(name, ".") or
        al_num_eq(al_len(name), 0) or
        al_num_eq(al_at(low, 0), 124) or
        al_num_eq(al_at(low, 0), 34) or
        al_truthy(xaf_atom_is_num_p(name))):
        return ("|" + low)
    else:
        return low

# Return the canonical lowercased matching key of a symbol node, or nil for non-symbols.
def xaf_sym_low(nd):
    if al_truthy(xaf_is_sym_node(nd)):
        return al_at(nd, 2)
    else:
        return None

# Extract the lowercased head symbol name of a non-empty list node for form dispatch.
def xaf_list_head_low(nd: list[Any]):
    if al_eq(al_at(nd, 0), sym("list")):
        hd = al_list_head_or(al_at(nd, 1), None)
        if (hd is None):
            return None
        else:
            return xaf_sym_low(xaf_item_node(hd))
    else:
        return None

# Scan an escaped string or |symbol| in one pass, carrying the last line start.
def xaf_skip_lit_loop(src: str, i: int, n: int, term: int, ls: int):
    if (i >= n):
        return (None, ("Unterminated string literal" if al_num_eq(term, 34) else "Unterminated |symbol|"), ls)
    else:
        c = al_at(src, i)
        next = al_wrap((i + 1))
        if al_num_eq(c, term):
            return (True, next, ls)
        elif al_num_eq(c, 92):
            if (next >= n):
                return xaf_skip_lit_loop(src, n, n, term, ls)
            else:
                after = al_wrap((next + 1))
                return xaf_skip_lit_loop(src, after, n, term, (after if al_num_eq(al_at(src, next), 10) else ls))
        else:
            return xaf_skip_lit_loop(src, next, n, term, (next if al_num_eq(c, 10) else ls))

# Check whether an ASCII string contains any uppercase A..Z byte, avoiding string-downcase allocation when already lowercase.
# local
def xaf_has_upper_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if ((c >= 65) and (c <= 90)):
            return True
        else:
            return xaf_has_upper_p(s, al_wrap((i + 1)), n)

# Return `s` unchanged when already lowercase, falling back to `string-downcase` only when A..Z is present.
# local
def xaf_fast_downcase(s: str) -> str:
    if al_truthy(xaf_has_upper_p(s, 0, al_len(s))):
        return string_downcase(s)
    else:
        return s

# Advance past contiguous horizontal ASCII whitespace (` `, `\t`, `\r`) in a tight loop.
# local
def xaf_skip_horiz_ws(src: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        c = al_at(src, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xaf_skip_horiz_ws(src, al_wrap((i + 1)), n)
        else:
            return i

# Consume horizontal whitespace and an optional trailing `;` comment on the same line.
def xaf_scan_eol_cmt(src: str, i: int, n: int):
    p = xaf_skip_horiz_ws(src, i, n)
    if ((p < n) and al_num_eq(al_at(src, p), 59)):
        nl = bytes_find_byte(src, p, 10)
        end = (n if (nl < 0) else nl)
        txt = xaf_trim_right(al_sub(src, p, end))
        return (txt, end)
    else:
        return ("", p)

# Advance past leading trivia, also tracking current line-start offset ls in O(1).
# Collect leading comments and blank-line separators preceding the next token.
def xaf_scan_trivia_loop(src: str, i: int, n: int, nls: int, ls: int, acc):
    if (i >= n):
        return (reverse(acc), i, ls)
    else:
        c = al_at(src, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xaf_scan_trivia_loop(src, xaf_skip_horiz_ws(src, al_wrap((i + 1)), n), n, nls, ls, acc)
        elif al_num_eq(c, 10):
            next = bytes_skip_ws(src, al_wrap((i + 1)))
            last = xaf_find_last_nl(src, al_wrap((next - 1)))
            blank = (al_bool((nls > 0)) or al_bool((last > i)))
            n2 = (2 if al_truthy(blank) else 1)
            return xaf_scan_trivia_loop(src, next, n, n2, al_wrap((last + 1)), (cons(cons(sym("blank"), 1), acc) if (al_truthy(blank) and (nls < 2)) else acc))
        elif al_num_eq(c, 59):
            nl = bytes_find_byte(src, i, 10)
            end = (n if (nl < 0) else nl)
            txt = xaf_trim_right(al_sub(src, i, end))
            nxt = (n if (nl < 0) else al_wrap((nl + 1)))
            ls2 = (ls if (nl < 0) else al_wrap((nl + 1)))
            return xaf_scan_trivia_loop(src, nxt, n, 1, ls2, cons(cons(sym("cmt"), txt), acc))
        else:
            return (reverse(acc), i, ls)

# Wrap pending quote prefixes inside-out, scanning for trailing comments only on the complete item.
# local
def xaf_attach_node(src: str, node: list[Any], end_pos: int, quotes: list[list[Any]], triv: list[tuple[Any, Any]]):
    if (quotes is None):
        eol, nxt = xaf_scan_eol_cmt(src, end_pos, al_len(src))
        return (nxt, xaf_mk_item(triv, node, eol))
    else:
        q = head(quotes)
        inner = xaf_mk_item(triv, node, "")
        wrapped = [sym("quote"), al_at(q, 0), inner, al_at(q, 1), end_pos, al_at(q, 2)]
        return xaf_attach_node(src, wrapped, end_pos, tail(quotes), al_at(q, 3))

# Dotted pairs follow parse-lisp exactly: a bare unquoted `.` token is a normal item until its list closes; it is the
# dotted-pair marker only when it is the PENULTIMATE item and at least one item precedes it (so `(. a)`, `(a . b c)` and
# `#(. 1)` keep `.` as an ordinary symbol, while `(a . b)` is dotted and `#(a . b)` is rejected). A quoted dot (`'.`) or
# the symbol |.| is never a marker (those are quote / bar nodes, not the bare atom ".").
# Recognize a bare unquoted `.` atom that may serve as a dotted-pair separator on list close.
def xaf_bare_dot_item_p(it):
    nd = xaf_item_node(it)
    return (al_eq(al_at(nd, 0), sym("atom")) and al_equal(al_at(nd, 1), "."))

# Check whether a reversed list's penultimate item is a bare `.` with at least one head element.
def xaf_dot_penult_p(ritems):
    return (
        (
            (xaf_bare_dot_item_p(head(tail(ritems))) if pairp(tail(tail(ritems))) else None)
            if pairp(tail(ritems))
            else None
        )
        if pairp(ritems)
        else None
    )

# Fold any leading/EOL comments on the `.` separator into the dotted tail item so none are lost.
def xaf_merge_dot_tail(dot_it, tail_it):
    eol = xaf_item_eol(dot_it)
    extra = ([cons(sym("cmt"), eol)] if (al_len(eol) > 0) else None)
    return xaf_mk_item(xaf_append(xaf_item_triv(dot_it), xaf_append(extra, xaf_item_triv(tail_it))), xaf_item_node(tail_it), xaf_item_eol(tail_it))

# Finish one streaming item at top level; otherwise tail-call the specialized reader.
# macro
def xaf_parse_next(single, loop, src, pos, n, ls, frames, item, ritems):
    resume = [loop, src, pos, n, ls, frames, None, [sym("cons"), item, ritems]]
    if al_truthy(single):
        return [sym("if"), [sym("null"), frames], [sym("values"), [sym("quote"), sym("ok")], item, pos, ls], resume]
    else:
        return resume

# Preserve the two reader result protocols without branching on mode at runtime.
# macro
def xaf_parse_error(single, msg, pos, ls):
    if al_truthy(single):
        return [sym("values"), [sym("quote"), sym("err")], msg, pos, ls]
    else:
        return [sym("values"), None, msg, None]

# Generate the shared EOL fast path, with the appropriate top-level continuation.
# macro
def xaf_define_parse_add(single, name, loop):
    return [sym("def-"), name, [[sym("src"), sym("str")], [sym("end-pos"), sym("i64")], [sym("n"), sym("i64")], [sym("ls"), sym("i64")], [sym("frames"), [sym("list"), sym("vec")]], [sym("quotes"), [sym("list"), sym("vec")]], [sym("triv"), [sym("list"), sym("pair")]], [sym("ritems"), [sym("list"), sym("vec")]], [sym("node"), sym("vec")]], [sym("cond"), [[sym("not"), [sym("null"), sym("quotes")]], [sym("bind"), [sym("next"), sym("item")], [sym("xaf-attach-node"), sym("src"), sym("node"), sym("end-pos"), sym("quotes"), sym("triv")], [sym("xaf-parse-next"), single, loop, sym("src"), sym("next"), sym("n"), sym("ls"), sym("frames"), sym("item"), sym("ritems")]]], [[sym("fx>="), sym("end-pos"), sym("n")], [sym("xaf-parse-next"), single, loop, sym("src"), sym("n"), sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], [True, [sym("let"), [[sym("c1"), [sym("byte"), sym("src"), sym("end-pos")]]], [sym("cond"), [[sym("or"), [sym("fx="), sym("c1"), 41], [sym("fx="), sym("c1"), 10]], [sym("xaf-parse-next"), single, loop, sym("src"), sym("end-pos"), sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], [[sym("and"), [sym("fx="), sym("c1"), 32], [sym("fx<"), [sym("fx+"), sym("end-pos"), 1], sym("n")], [sym("let"), [[sym("c2"), [sym("byte"), sym("src"), [sym("fx+"), sym("end-pos"), 1]]]], [sym("and"), [sym("fx>"), sym("c2"), 32], [sym("not"), [sym("fx="), sym("c2"), 59]]]]], [sym("xaf-parse-next"), single, loop, sym("src"), [sym("fx+"), sym("end-pos"), 1], sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], [True, [sym("bind"), [sym("eol"), sym("next")], [sym("xaf-scan-eol-cmt"), sym("src"), sym("end-pos"), sym("n")], [sym("xaf-parse-next"), single, loop, sym("src"), sym("next"), sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), sym("eol")], sym("ritems")]]]]]]]]

# Generate both readers from one scanner so full and streaming mode recognize identical tokens.
# macro
def xaf_define_parse_loop(single, loop, attach):
    return [sym("def-"), loop, [[sym("src"), sym("str")], [sym("i"), sym("i64")], [sym("n"), sym("i64")], [sym("ls"), sym("i64")], [sym("frames"), [sym("list"), sym("vec")]], [sym("quotes"), [sym("list"), sym("vec")]], [sym("ritems"), [sym("list"), sym("vec")]]], [sym("bind"), [sym("triv"), sym("p"), sym("ls1")], [sym("if"), [sym("and"), [sym("fx<"), sym("i"), sym("n")], [sym("let"), [[sym("c0"), [sym("byte"), sym("src"), sym("i")]]], [sym("and"), [sym("fx>"), sym("c0"), 32], [sym("not"), [sym("fx="), sym("c0"), 59]]]]], [sym("values"), None, sym("i"), sym("ls")], [sym("xaf-scan-trivia-loop"), sym("src"), sym("i"), sym("n"), 0, sym("ls"), None]], [sym("if"), [sym("fx>="), sym("p"), sym("n")], [sym("if"), [sym("or"), [sym("pairp"), sym("frames")], [sym("pairp"), sym("quotes")]], [sym("xaf-parse-error"), single, "Unclosed '(' or '#(' or dangling quote", sym("n"), sym("ls1")], (
        [sym("values"), [sym("quote"), sym("eof")], None, sym("n"), sym("ls1")]
        if al_truthy(single)
        else [sym("values"), True, [sym("reverse"), sym("ritems")], sym("triv")]
    )], [sym("let"), [[sym("c"), [sym("byte"), sym("src"), sym("p")]]], [sym("cond"), [[sym("or"), [sym("fx="), sym("c"), 39], [sym("fx="), sym("c"), 96], [sym("fx="), sym("c"), 44]], [sym("let*"), [[sym("splice"), [sym("and"), [sym("fx="), sym("c"), 44], [sym("fx<"), [sym("fx+"), sym("p"), 1], sym("n")], [sym("fx="), [sym("byte"), sym("src"), [sym("fx+"), sym("p"), 1]], 64]]], [sym("qstr"), [sym("cond"), [[sym("fx="), sym("c"), 39], "'"], [[sym("fx="), sym("c"), 96], "`"], [sym("splice"), ",@"], [True, ","]]], [sym("next"), [sym("fx+"), sym("p"), [sym("if"), sym("splice"), 2, 1]]]], [loop, sym("src"), sym("next"), sym("n"), sym("ls1"), sym("frames"), [sym("cons"), [sym("vec"), sym("qstr"), sym("p"), [sym("fx-"), sym("p"), sym("ls1")], sym("triv")], sym("quotes")], sym("ritems")]]], [[sym("or"), [sym("fx="), sym("c"), 40], [sym("and"), [sym("fx="), sym("c"), 35], [sym("fx<"), [sym("fx+"), sym("p"), 1], sym("n")], [sym("fx="), [sym("byte"), sym("src"), [sym("fx+"), sym("p"), 1]], 40]]], [sym("let"), [[sym("fr"), [sym("vec"), [sym("if"), [sym("fx="), sym("c"), 40], [sym("quote"), sym("list")], [sym("quote"), sym("vec")]], sym("p"), [sym("fx-"), sym("p"), sym("ls1")], sym("ritems"), sym("quotes"), sym("triv")]]], [loop, sym("src"), [sym("fx+"), sym("p"), [sym("if"), [sym("fx="), sym("c"), 40], 1, 2]], sym("n"), sym("ls1"), [sym("cons"), sym("fr"), sym("frames")], None, None]]], [[sym("fx="), sym("c"), 41], [sym("if"), [sym("or"), [sym("null"), sym("frames")], [sym("pairp"), sym("quotes")]], [sym("xaf-parse-error"), single, "Unexpected ')'", sym("p"), sym("ls1")], [sym("let*"), [[sym("fr"), [sym("car"), sym("frames")]], [sym("kind"), [sym("at"), sym("fr"), 0]], [sym("start"), [sym("at"), sym("fr"), 1]], [sym("col"), [sym("at"), sym("fr"), 2]], [sym("end-pos"), [sym("fx+"), sym("p"), 1]], [sym("dotted"), [sym("xaf-dot-penult-p"), sym("ritems")]]], [sym("if"), [sym("and"), sym("dotted"), [sym("eq"), sym("kind"), [sym("quote"), sym("vec")]]], [sym("xaf-parse-error"), single, "Dotted pair syntax not allowed inside vector literal", sym("p"), sym("ls1")], [sym("let"), [[sym("node"), [sym("if"), sym("dotted"), [sym("vec"), [sym("quote"), sym("dot")], [sym("reverse"), [sym("cddr"), sym("ritems")]], [sym("xaf-merge-dot-tail"), [sym("cadr"), sym("ritems")], [sym("car"), sym("ritems")]], sym("triv"), sym("start"), sym("end-pos"), sym("col")], [sym("vec"), sym("kind"), [sym("reverse"), sym("ritems")], sym("triv"), sym("start"), sym("end-pos"), sym("col")]]]], [attach, sym("src"), sym("end-pos"), sym("n"), sym("ls1"), [sym("cdr"), sym("frames")], [sym("at"), sym("fr"), 4], [sym("at"), sym("fr"), 5], [sym("at"), sym("fr"), 3], sym("node")]]]]]], [[sym("or"), [sym("fx="), sym("c"), 34], [sym("fx="), sym("c"), 124]], [sym("bind"), [sym("ok"), sym("end-pos"), sym("ls2")], [sym("xaf-skip-lit-loop"), sym("src"), [sym("fx+"), sym("p"), 1], sym("n"), sym("c"), sym("ls1")], [sym("if"), [sym("null"), sym("ok")], [sym("xaf-parse-error"), single, sym("end-pos"), sym("p"), sym("ls1")], [sym("let*"), [[sym("raw"), [sym("sub"), sym("src"), sym("p"), sym("end-pos")]], [sym("node"), [sym("vec"), [sym("quote"), sym("atom")], sym("raw"), [sym("if"), [sym("fx="), sym("c"), 34], sym("raw"), [sym("xaf-bar-low"), sym("raw")]], sym("p"), sym("end-pos"), [sym("fx-"), sym("p"), sym("ls1")], [sym("not"), [sym("fx="), sym("c"), 34]]]]], [attach, sym("src"), sym("end-pos"), sym("n"), sym("ls2"), sym("frames"), sym("quotes"), sym("triv"), sym("ritems"), sym("node")]]]]], [True, [sym("let*"), [[sym("end-pos"), [sym("bytes-scan-atom"), sym("src"), sym("p")]], [sym("raw"), [sym("sub"), sym("src"), sym("p"), sym("end-pos")]], [sym("numeric"), [sym("and"), [sym("or"), [sym("fx="), sym("c"), 45], [sym("fx="), sym("c"), 43], [sym("and"), [sym("fx>="), sym("c"), 48], [sym("fx<="), sym("c"), 57]]], [sym("xaf-atom-is-num-p"), sym("raw")]]], [sym("node"), [sym("vec"), [sym("quote"), sym("atom")], sym("raw"), [sym("xaf-fast-downcase"), sym("raw")], sym("p"), sym("end-pos"), [sym("fx-"), sym("p"), sym("ls1")], [sym("not"), sym("numeric")]]]], [attach, sym("src"), sym("end-pos"), sym("n"), sym("ls1"), sym("frames"), sym("quotes"), sym("triv"), sym("ritems"), sym("node")]]]]]]]]

xaf_define_parse_add(None, xaf_parse_add_fast, xaf_parse_loop)

xaf_define_parse_loop(None, xaf_parse_loop, xaf_parse_add_fast)

xaf_define_parse_add(True, xaf_parse_one_add, xaf_parse_one_loop)

xaf_define_parse_loop(True, xaf_parse_one_loop, xaf_parse_one_add)

# Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
def xaf_shebang_end(src: str) -> int:
    n = al_len(src)
    if ((n >= 2) and al_num_eq(al_at(src, 0), 35) and al_num_eq(al_at(src, 1), 33)):
        nl = bytes_find_byte(src, 2, 10)
        if (nl < 0):
            return n
        else:
            return al_wrap((nl + 1))
    else:
        return 0

# Parse Alien source text into top-level CST items plus trailing end-of-file trivia.
def xaf_parse_cst(src):
    n = al_len(src)
    sb_end = xaf_shebang_end(src)
    start = (
        al_wrap((sb_end - 1))
        if ((sb_end > 0) and al_num_eq(al_at(src, al_wrap((sb_end - 1))), 10))
        else sb_end
    )
    return xaf_parse_loop(src, start, n, sb_end, None, None, None)

# Reject special forms and control constructs that cannot be safely rewritten into `->>` steps.
def xaf_thread_bad_head_p(hn):
    return (
        al_equal(hn, "quote") or
        (
            al_equal(hn, "quasiquote") or
            (
                al_equal(hn, "unquote") or
                (
                    al_equal(hn, "unquote-splicing") or
                    (
                        al_equal(hn, "defmacro") or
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
                                                                                                                    al_equal(hn, "module") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "trait") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "impl") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "import") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "export") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "extern-c") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "export-c") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "ffi-callback") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "c-fn") or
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
                                                                                                                                                                                (al_equal(hn, "future") or (al_equal(hn, "map") or al_equal(hn, "->>")))
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check whether a node is a colon-prefixed keyword symbol (e.g., `:field`).
def xaf_is_kw_sym_p(nd):
    return (
        (lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 58))))(al_at(nd, 2))
        if al_truthy(xaf_is_sym_node(nd))
        else None
    )

# Detect keyword arguments in a call so keyword-macro invocations are never threaded.
def xaf_has_kw_arg_p(items: list[list[Any]]) -> bool:
    return xaf_any_p(items, (lambda it: xaf_is_kw_sym_p(xaf_item_node(it))))

# Test whether `name` is registered in `bound`'s macro set without allocating a prefixed lookup key.
# local
def xaf_has_mac_p(name: str, bound: dict[Any, Any]) -> bool:
    ms = bound.get("__xaf_mac_set__")
    return (al_bool((not (ms is None))) and al_bool((name in ms)))

# Record one macro name into `bound`'s `"__xaf_mac_set__"` sub-map.
# local
def xaf_put_mac(bmap: dict[Any, Any], name: str) -> dict[Any, Any]:
    ms = bmap.get("__xaf_mac_set__")
    return map_put(bmap, "__xaf_mac_set__", map_put(({} if (ms is None) else ms), name, True))

# Record one local top-level def name into `bound`'s `"__xaf_ldef_set__"` sub-map.
# local
def xaf_put_ldef(bmap: dict[Any, Any], name: str) -> dict[Any, Any]:
    ls = bmap.get("__xaf_ldef_set__")
    return map_put(bmap, "__xaf_ldef_set__", map_put(({} if (ls is None) else ls), name, True))

# Identify calls to user-defined, compiler-internal, or opaque imported macros to block unsafe rewrites.
def xaf_is_user_mac_p(hn, bound):
    return (
        (
            True
            if ((al_len(hn) > 2) and
                al_num_eq(al_at(hn, 0), 120) and
                (al_equal(hn, "xa-asm") or
                    al_equal(hn, "xa-emit") or
                    al_equal(hn, "xa-cmod-upd") or
                    al_equal(hn, "xa-fnctx-upd")))
            else al_or(
                xaf_has_mac_p(hn, bound),
                lambda: (
                    (
                        (
                            al_bool((not al_truthy(xaf_thread_bad_head_p(hn)))) and
                            al_bool((not al_truthy(xaf_is_core_fn_p(hn))))
                        )
                        if al_truthy((lambda ls: (al_bool((ls is None)) or al_bool((not (hn in ls)))))(bound.get("__xaf_ldef_set__")))
                        else None
                    )
                    if ("__xaf_ext_imp__" in bound)
                    else None
                )
            )
        )
        if (not (hn is None))
        else None
    )

# Whitelist built-in core functions known not to be macros even when opaque imports are present.
def xaf_is_core_fn_p(hn):
    return (
        al_equal(hn, "+") or
        (
            al_equal(hn, "-") or
            (
                al_equal(hn, "*") or
                (
                    al_equal(hn, "/") or
                    (
                        al_equal(hn, "mod") or
                        (
                            al_equal(hn, "=") or
                            (
                                al_equal(hn, "<") or
                                (
                                    al_equal(hn, ">") or
                                    (
                                        al_equal(hn, "<=") or
                                        (
                                            al_equal(hn, ">=") or
                                            (
                                                al_equal(hn, "fx+") or
                                                (
                                                    al_equal(hn, "fx-") or
                                                    (
                                                        al_equal(hn, "fx*") or
                                                        (
                                                            al_equal(hn, "fx/") or
                                                            (
                                                                al_equal(hn, "fxmod") or
                                                                (
                                                                    al_equal(hn, "fx=") or
                                                                    (
                                                                        al_equal(hn, "fx<") or
                                                                        (
                                                                            al_equal(hn, "fx>") or
                                                                            (
                                                                                al_equal(hn, "fx<=") or
                                                                                (
                                                                                    al_equal(hn, "fx>=") or
                                                                                    (
                                                                                        al_equal(hn, "cons") or
                                                                                        (
                                                                                            al_equal(hn, "car") or
                                                                                            (
                                                                                                al_equal(hn, "cdr") or
                                                                                                (
                                                                                                    al_equal(hn, "cadr") or
                                                                                                    (
                                                                                                        al_equal(hn, "cddr") or
                                                                                                        (
                                                                                                            al_equal(hn, "list") or
                                                                                                            (
                                                                                                                al_equal(hn, "null") or
                                                                                                                (
                                                                                                                    al_equal(hn, "not") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "eq") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "equal") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "pairp") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "symbolp") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "stringp") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "numberp") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "append") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "reverse") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(hn, "nth") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(hn, "len") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(hn, "at") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(hn, "put") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(hn, "get") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(hn, "has") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(hn, "del") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(hn, "cat") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(hn, "sub") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(hn, "str") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(hn, "sym") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(hn, "int") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(hn, "vec") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(hn, "map-get-or") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(hn, "get-or") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(hn, "vec-get-or") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(hn, "pvec-get-or") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(hn, "list-head-or") or
                                                                                                                                                                                                                            (al_equal(hn, "try-parse-lisp") or (al_equal(hn, "print") or al_equal(hn, "error")))
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Register macro names (bare or module-prefixed) into the lexical bound/macro tracking map.
def xaf_add_mac_names(pfx, mns, acc):
    if (mns is None):
        return acc
    else:
        return xaf_add_mac_names(pfx, tail(mns), xaf_put_mac(acc, (head(mns) if (pfx is None) else (pfx + "/" + head(mns)))))

# Gather `defmacro` names declared directly inside a `(module ...)` body.
def xaf_collect_mod_macs(items, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "defmacro") and pairp(tail(xs))):
                mn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                return xaf_collect_mod_macs(tail(items), (acc if (mn is None) else cons(mn, acc)))
            else:
                return xaf_collect_mod_macs(tail(items), acc)
        else:
            return xaf_collect_mod_macs(tail(items), acc)

# Collect exported symbol names listed inside an `(export ...)` clause.
def xaf_collect_export_syms(items, acc):
    if (items is None):
        return acc
    else:
        s = xaf_sym_low(xaf_item_node(head(items)))
        return xaf_collect_export_syms(tail(items), (acc if (s is None) else cons(s, acc)))

# Aggregate all symbols exported by a `(module ...)` body for import resolution.
def xaf_collect_mod_exports(items, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if al_equal(hn, "export"):
                return xaf_collect_mod_exports(tail(items), xaf_collect_export_syms(tail(xs), acc))
            else:
                return xaf_collect_mod_exports(tail(items), acc)
        else:
            return xaf_collect_mod_exports(tail(items), acc)

# First-pass scope scan indexing top-level macros, local defs, and in-file module definitions.
def xaf_collect_top_pass1(items, bmap, mmods, mexports):
    if (items is None):
        return (bmap, mmods, mexports)
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "defmacro") and pairp(tail(xs))):
                mn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                return xaf_collect_top_pass1(tail(items), (bmap if (mn is None) else xaf_put_mac(bmap, mn)), mmods, mexports)
            elif (al_truthy(xaf_defun_head_p(hn)) and pairp(tail(xs))):
                fn = xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
                return xaf_collect_top_pass1(tail(items), (bmap if (fn is None) else xaf_put_ldef(bmap, fn)), mmods, mexports)
            elif (al_equal(hn, "module") and pairp(tail(xs))):
                modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if (modn is None):
                    return xaf_collect_top_pass1(tail(items), bmap, mmods, mexports)
                else:
                    mmacs = xaf_collect_mod_macs(tail(tail(xs)), None)
                    mexps = xaf_collect_mod_exports(tail(tail(xs)), None)
                    b2 = xaf_add_mac_names(modn, mmacs, bmap)
                    return xaf_collect_top_pass1(tail(items), b2, map_put(mmods, modn, mmacs), map_put(mexports, modn, mexps))
            else:
                return xaf_collect_top_pass1(tail(items), bmap, mmods, mexports)
        else:
            return xaf_collect_top_pass1(tail(items), bmap, mmods, mexports)

# Second-pass scan resolving `(import ...)` forms to propagate module macro visibility and external-import flags.
def xaf_collect_imports_pass2(items, mmods, bmap):
    if (items is None):
        return bmap
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "import") and pairp(tail(xs))):
                modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if (modn is None):
                    return xaf_collect_imports_pass2(tail(items), mmods, bmap)
                elif (not (modn in mmods)):
                    return xaf_collect_imports_pass2(tail(items), mmods, map_put(bmap, "__xaf_ext_imp__", True))
                else:
                    mmacs = al_map_get_or(mmods, modn, None)
                    rest = tail(tail(xs))
                    r0 = al_list_head_or(rest, None)
                    kw = (None if (r0 is None) else xaf_sym_low(xaf_item_node(r0)))
                    b2 = ((
                        lambda al:
                            (bmap if (al is None) else xaf_add_mac_names(al, mmacs, bmap))
                    )(xaf_sym_low(xaf_item_node(head(tail(rest))))) if (al_equal(kw, ":as") and pairp(tail(rest))) else xaf_add_mac_names(None, mmacs, bmap))
                    return xaf_collect_imports_pass2(tail(items), mmods, b2)
            elif (al_equal(hn, "module") and pairp(tail(xs)) and pairp(tail(tail(xs)))):
                return xaf_collect_imports_pass2(tail(items), mmods, xaf_collect_imports_pass2(tail(tail(xs)), mmods, bmap))
            else:
                return xaf_collect_imports_pass2(tail(items), mmods, bmap)
        else:
            return xaf_collect_imports_pass2(tail(items), mmods, bmap)

# Collect direct `(type ...)` alias definitions and nominal `struct`/`data` declarations in one scope.
def xaf_collect_scope_types(items, owner, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "type") and al_num_eq(xaf_list_len(xs), 3)):
                hdr_nd = xaf_item_node(head(tail(xs)))
                tname = xaf_type_hdr_name(hdr_nd)
                return xaf_collect_scope_types(tail(items), owner, (
                    acc
                    if (tname is None)
                    else map_put(acc, tname, [xaf_type_hdr_tparams(hdr_nd), xaf_item_node(nth(2, xs)), owner, tname])
                ))
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")) and
                pairp(tail(xs))):
                sname = xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
                return xaf_collect_scope_types(tail(items), owner, (acc if ((sname is None) or (sname in acc)) else map_put(acc, sname, sym("nominal"))))
            else:
                return xaf_collect_scope_types(tail(items), owner, acc)
        else:
            return xaf_collect_scope_types(tail(items), owner, acc)

# Collect raw local type and struct/data tables for every top-level `(module ...)` body in the file.
def xaf_collect_mod_raw_types(items, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "module") and pairp(tail(xs))):
                modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if (modn is None):
                    return xaf_collect_mod_raw_types(tail(items), acc)
                else:
                    mt = xaf_collect_scope_types(tail(tail(xs)), modn, {})
                    return xaf_collect_mod_raw_types(tail(items), (map_put(acc, modn, mt) if (al_len(mt) > 0) else acc))
            else:
                return xaf_collect_mod_raw_types(tail(items), acc)
        else:
            return xaf_collect_mod_raw_types(tail(items), acc)

# Overlay all key-value entries from one scope map onto another.
def xaf_merge_map_keys(ks, src, dst):
    if (ks is None):
        return dst
    else:
        k = head(ks)
        return xaf_merge_map_keys(tail(ks), src, map_put(dst, k, src.get(k)))

# Bind exported module type aliases and nominal types into an importing scope map respecting `:as` and `:only`.
def xaf_bind_imp_types_loop(exps, mt, pfx, alias, onlymap, has_only, tmap):
    if (exps is None):
        return tmap
    else:
        tn = head(exps)
        if (not (tn in mt)):
            return xaf_bind_imp_types_loop(tail(exps), mt, pfx, alias, onlymap, has_only, tmap)
        else:
            ent = mt.get(tn)
            in_only = (al_bool((not al_truthy(has_only))) or al_bool((tn in onlymap)))
            t1 = (map_put(tmap, (pfx + "/" + tn), ent) if ((alias is None) or al_truthy(in_only)) else tmap)
            t2 = (map_put(t1, tn, ent) if ((alias is None) and al_truthy(in_only)) else t1)
            return xaf_bind_imp_types_loop(tail(exps), mt, pfx, alias, onlymap, has_only, t2)

# Apply in-file `(import ...)` clauses in one scope to bring exported module type aliases into view.
def xaf_apply_type_imports(items, raw_mtypes, mexports, tmap):
    if (items is None):
        return tmap
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "import") and pairp(tail(xs))):
                modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if ((modn is None) or (not (modn in raw_mtypes))):
                    return xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
                else:
                    ok, alias, onlymap, onlykeys, has_only = xaf_parse_macros_imp_opts(tail(tail(xs)), None, {}, None, None)
                    if (ok is None):
                        return xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
                    else:
                        pfx = (modn if (alias is None) else alias)
                        exps = al_map_get_or(mexports, modn, None)
                        mt = raw_mtypes.get(modn)
                        return xaf_apply_type_imports(tail(items), raw_mtypes, mexports, xaf_bind_imp_types_loop(exps, mt, pfx, alias, onlymap, has_only, tmap))
            else:
                return xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)
        else:
            return xaf_apply_type_imports(tail(items), raw_mtypes, mexports, tmap)

# Build per-module effective type maps combining top-level types, module imports, and local overrides.
def xaf_build_mod_type_maps(items, top_raw, raw_mtypes, mexports, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "module") and pairp(tail(xs))):
                modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if (modn is None):
                    return xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, acc)
                else:
                    m_raw = al_map_get_or(raw_mtypes, modn, {})
                    m_imp = xaf_apply_type_imports(tail(tail(xs)), raw_mtypes, mexports, top_raw)
                    m_tmap = xaf_merge_map_keys(map_keys(m_raw), m_raw, m_imp)
                    return xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, map_put(acc, modn, m_tmap))
            else:
                return xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, acc)
        else:
            return xaf_build_mod_type_maps(tail(items), top_raw, raw_mtypes, mexports, acc)

# Collect the `!`-prefixed effect-variable names of one parameterized header `(Name !e ...)`.
def xaf_collect_hdr_evars(pitems, acc):
    if (pitems is None):
        return acc
    else:
        pn = xaf_item_node(head(pitems))
        if (al_truthy(xaf_is_sym_node(pn)) and
            al_truthy((lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33))))(al_at(pn, 2)))):
            return xaf_collect_hdr_evars(tail(pitems), map_put(acc, al_at(pn, 2), True))
        else:
            return xaf_collect_hdr_evars(tail(pitems), acc)

# Scan a scope's `type`/`struct`/`data`/`def` headers (descending into inline modules) for declared
# effect variables, so `!e` in a type argument is never mistaken for a unique `!Type` marker.
def xaf_collect_evars_items(items, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (not (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1)))):
            return xaf_collect_evars_items(tail(items), acc)
        else:
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "module") and pairp(tail(xs))):
                return xaf_collect_evars_items(tail(items), xaf_collect_evars_items(tail(tail(xs)), acc))
            elif (al_truthy(xaf_trait_impl_head_p(hn)) and pairp(tail(xs))):
                hdr, members = xaf_split_trait_impl_hdr(hn, tail(xs))
                h0 = xaf_item_node(head(hdr))
                acc1 = (xaf_collect_hdr_evars(tail(al_at(h0, 1)), acc) if (al_equal(hn, "trait") and al_eq(al_at(h0, 0), sym("list")) and pairp(al_at(h0, 1))) else (xaf_collect_hdr_evars(al_at(h0, 1), acc) if (al_equal(hn, "impl") and
                    pairp(tail(hdr)) and
                    al_eq(al_at(h0, 0), sym("list")) and
                    pairp(al_at(h0, 1))) else acc))
                return xaf_collect_evars_items(tail(items), xaf_collect_evars_items(members, acc1))
            elif ((al_equal(hn, "type") or
                    al_equal(hn, "struct") or
                    al_equal(hn, "defstruct") or
                    al_equal(hn, "data") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "defun-local")) and
                pairp(tail(xs))):
                hdr = xaf_item_node(head(tail(xs)))
                return xaf_collect_evars_items(tail(items), (
                    xaf_collect_hdr_evars(tail(al_at(hdr, 1)), acc)
                    if (al_eq(al_at(hdr, 0), sym("list")) and pairp(al_at(hdr, 1)))
                    else acc
                ))
            else:
                return xaf_collect_evars_items(tail(items), acc)

# Attach top-level and per-module type-alias maps onto the scope map when any type declarations exist.
def xaf_attach_type_maps(items, mexports, bmap):
    top_raw = xaf_collect_scope_types(items, "", {})
    raw_mtypes = xaf_collect_mod_raw_types(items, {})
    if (al_num_eq(al_len(top_raw), 0) and al_num_eq(al_len(raw_mtypes), 0)):
        return bmap
    else:
        top_tmap = xaf_apply_type_imports(items, raw_mtypes, mexports, top_raw)
        all_tmaps = xaf_build_mod_type_maps(items, top_raw, raw_mtypes, mexports, map_put({}, "", top_tmap))
        return map_put(map_put(bmap, "__xaf_types__", top_tmap), "__xaf_mtypes__", all_tmaps)

# Run both collection passes to build the macro/def/type-alias map alongside per-module macro and export tables.
def xaf_collect_macros_with_mods(items, acc):
    b1, mmods, mexports = xaf_collect_top_pass1(items, acc, {}, {})
    b2 = xaf_collect_imports_pass2(items, mmods, b1)
    evars = xaf_collect_evars_items(items, {})
    b2e = (b2 if al_num_eq(al_len(evars), 0) else map_put(b2, "__xaf_evars__", evars))
    b3 = xaf_attach_type_maps(items, mexports, b2e)
    return (b3, mmods, mexports)

# Convenience wrapper returning the collected macro map and per-module macro table.
def xaf_collect_macros_with_mmods(items, acc):
    b2, mmods, mexports = xaf_collect_macros_with_mods(items, acc)
    return (b2, mmods)

# Convenience wrapper returning only the collected macro/def visibility map.
def xaf_collect_macros_loop(items, acc):
    b2, mmods, mexports = xaf_collect_macros_with_mods(items, acc)
    return b2

# Push the CST nodes of an item list onto an explicit traversal stack.
def xaf_push_item_nodes(items, stk):
    if (items is None):
        return stk
    else:
        return xaf_push_item_nodes(tail(items), cons(xaf_item_node(head(items)), stk))

# Push CST nodes paired with their current quasiquote nesting depth onto a traversal stack.
def xaf_push_item_nodes_qq(items, qq, stk):
    if (items is None):
        return stk
    else:
        return xaf_push_item_nodes_qq(tail(items), qq, cons(cons(xaf_item_node(head(items)), qq), stk))

# Expand a compound CST node onto the mention-search stack while updating quasiquote depth accurately.
def xaf_mentions_push_children(nd, qq, rem):
    k = al_at(nd, 0)
    if al_eq(k, sym("quote")):
        qstr = al_at(nd, 1)
        inner = xaf_item_node(al_at(nd, 2))
        if al_equal(qstr, "'"):
            if al_num_eq(qq, 0):
                return rem
            else:
                return cons(cons(inner, qq), rem)
        elif al_equal(qstr, "`"):
            return cons(cons(inner, al_wrap((qq + 1))), rem)
        elif (al_equal(qstr, ",") or al_equal(qstr, ",@")):
            return cons(cons(inner, (al_wrap((qq - 1)) if (qq > 0) else 0)), rem)
        else:
            return cons(cons(inner, qq), rem)
    elif al_eq(k, sym("vec")):
        return xaf_push_item_nodes_qq(al_at(nd, 1), qq, rem)
    elif al_eq(k, sym("dot")):
        return cons(cons(xaf_item_node(al_at(nd, 2)), qq), xaf_push_item_nodes_qq(al_at(nd, 1), qq, rem))
    elif al_eq(k, sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return rem
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if al_equal(hn, "quote"):
                if al_num_eq(qq, 0):
                    return rem
                else:
                    return xaf_push_item_nodes_qq(tail(items), qq, rem)
            elif al_equal(hn, "quasiquote"):
                return xaf_push_item_nodes_qq(tail(items), al_wrap((qq + 1)), rem)
            elif (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")):
                return xaf_push_item_nodes_qq(tail(items), (al_wrap((qq - 1)) if (qq > 0) else 0), rem)
            else:
                return xaf_push_item_nodes_qq(items, qq, rem)
    else:
        return rem

# Explicit-stack search checking whether a target symbol appears evaluated (qq=0) in a subtree.
def xaf_mentions_sym_loop(stk, target):
    if (stk is None):
        return None
    else:
        ent = head(stk)
        nd = head(ent)
        qq = tail(ent)
        rem = tail(stk)
        if al_eq(al_at(nd, 0), sym("atom")):
            if (al_num_eq(qq, 0) and al_truthy(xaf_is_sym_node(nd)) and al_equal(al_at(nd, 2), target)):
                return True
            else:
                return xaf_mentions_sym_loop(rem, target)
        else:
            return xaf_mentions_sym_loop(xaf_mentions_push_children(nd, qq, rem), target)

# Determine if a CST subtree references a symbol in evaluated position (guarding against capture).
def xaf_mentions_sym(nd, target):
    return xaf_mentions_sym_loop([cons(nd, 0)], target)

# Explicit-stack search checking if any symbol from a map appears evaluated in a subtree.
def xaf_mentions_any_loop(stk, tmap):
    if (stk is None):
        return None
    else:
        ent = head(stk)
        nd = head(ent)
        qq = tail(ent)
        rem = tail(stk)
        if al_eq(al_at(nd, 0), sym("atom")):
            if (al_num_eq(qq, 0) and al_truthy(xaf_is_sym_node(nd)) and (al_at(nd, 2) in tmap)):
                return True
            else:
                return xaf_mentions_any_loop(rem, tmap)
        else:
            return xaf_mentions_any_loop(xaf_mentions_push_children(nd, qq, rem), tmap)

# Determine if a CST subtree references any symbol in a set (used for parallel-let safety).
def xaf_mentions_any(nd, tmap):
    if al_num_eq(al_len(tmap), 0):
        return None
    else:
        return xaf_mentions_any_loop([cons(nd, 0)], tmap)

# t if nd contains (at quasiquote depth 0, outside quotes) a call whose head is a user/opaque macro.
# Such calls may expand to arbitrary symbols, so textual capture checks are unsound.
def xaf_has_user_mac_call_loop(stk, bound):
    if (stk is None):
        return None
    else:
        ent = head(stk)
        nd = head(ent)
        qq = tail(ent)
        rem = tail(stk)
        k = al_at(nd, 0)
        if (al_eq(k, sym("list")) and al_num_eq(qq, 0)):
            items = al_at(nd, 1)
            hn = (xaf_sym_low(xaf_item_node(head(items))) if pairp(items) else None)
            if al_equal(hn, "quote"):
                return xaf_has_user_mac_call_loop(rem, bound)
            elif al_truthy(xaf_is_user_mac_p(hn, bound)):
                return True
            else:
                return xaf_has_user_mac_call_loop(xaf_mentions_push_children(nd, qq, rem), bound)
        elif (al_eq(k, sym("quote")) or
            al_eq(k, sym("vec")) or
            al_eq(k, sym("dot")) or
            al_eq(k, sym("list"))):
            return xaf_has_user_mac_call_loop(xaf_mentions_push_children(nd, qq, rem), bound)
        else:
            return xaf_has_user_mac_call_loop(rem, bound)

# Check whether an expression contains an unquoted user/opaque macro call whose expansion could capture variables.
def xaf_has_user_mac_call_p(nd, bound):
    return xaf_has_user_mac_call_loop([cons(nd, 0)], bound)

# Check whether any item in a list contains an unquoted user or opaque macro call.
def xaf_items_have_user_mac_call_p(items, bound):
    if (items is None):
        return None
    elif al_truthy(xaf_has_user_mac_call_p(xaf_item_node(head(items)), bound)):
        return True
    else:
        return xaf_items_have_user_mac_call_p(tail(items), bound)

# t if nd contains (anywhere, including inside quotes) a compiler-internal __xa*/__xam* symbol.
def xaf_has_internal_sym_loop(stk):
    if (stk is None):
        return None
    else:
        nd = head(stk)
        rem = tail(stk)
        k = al_at(nd, 0)
        if al_eq(k, sym("atom")):
            low = al_at(nd, 2)
            if (al_truthy(xaf_is_sym_node(nd)) and
                (al_len(low) >= 4) and
                al_truthy(string_eq_at(low, 0, "__xa"))):
                return True
            else:
                return xaf_has_internal_sym_loop(rem)
        elif al_eq(k, sym("quote")):
            return xaf_has_internal_sym_loop(cons(xaf_item_node(al_at(nd, 2)), rem))
        elif (al_eq(k, sym("list")) or al_eq(k, sym("vec"))):
            return xaf_has_internal_sym_loop(xaf_push_item_nodes(al_at(nd, 1), rem))
        elif al_eq(k, sym("dot")):
            return xaf_has_internal_sym_loop(cons(xaf_item_node(al_at(nd, 2)), xaf_push_item_nodes(al_at(nd, 1), rem)))
        else:
            return xaf_has_internal_sym_loop(rem)

# Check whether any item in a list references compiler-internal `__xa*` symbols.
def xaf_items_have_internal_sym_p(items):
    return xaf_has_internal_sym_loop(xaf_push_item_nodes(items, None))

# Test whether any item in a list references a given symbol in evaluated position.
def xaf_items_mention_sym(items, target):
    if (items is None):
        return None
    elif al_truthy(xaf_mentions_sym(xaf_item_node(head(items)), target)):
        return True
    else:
        return xaf_items_mention_sym(tail(items), target)

# Check whether a node is an atom or simple quote that cannot have evaluation side effects.
def xaf_pure_atom_p(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return True
    elif al_eq(k, sym("quote")):
        return al_equal(al_at(nd, 1), "'")
    elif (al_eq(k, sym("list")) and al_equal(xaf_list_head_low(nd), "quote")):
        return True
    else:
        return None

# Verify that all intermediate arguments in a nested call are pure atoms so unwrapping preserves evaluation order.
def xaf_all_pure_atoms_p(items: list[list[Any]]) -> bool:
    return xaf_all_p(items, (lambda it: xaf_pure_atom_p(xaf_item_node(it))))

# Recognize pure constant literals (nil, t, numbers, strings, quoted atoms) safe to deduplicate in guards.
def xaf_pure_literal_p(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        raw = al_at(nd, 1)
        low = al_at(nd, 2)
        return (
            True
            if al_equal(low, "nil")
            else (
                True
                if al_equal(low, "t")
                else (True if ((al_len(raw) > 0) and al_num_eq(al_at(raw, 0), 34)) else xaf_atom_is_num_p(raw))
            )
        )
    elif al_eq(k, sym("quote")):
        return (al_equal(al_at(nd, 1), "'") and al_eq(al_at(xaf_item_node(al_at(nd, 2)), 0), sym("atom")))
    elif (al_eq(k, sym("list")) and
        al_equal(xaf_list_head_low(nd), "quote") and
        al_num_eq(xaf_list_len(al_at(nd, 1)), 2)):
        return al_eq(al_at(xaf_item_node(head(tail(al_at(nd, 1)))), 0), sym("atom"))
    else:
        return None

# Recursively compare two item lists for structural AST equality ignoring comments and spans.
def xaf_node_struct_eq_list(xs, ys):
    if ((xs is None) and (ys is None)):
        return True
    elif ((xs is None) or (ys is None)):
        return None
    elif al_truthy(xaf_node_struct_eq(xaf_item_node(head(xs)), xaf_item_node(head(ys)))):
        return xaf_node_struct_eq_list(tail(xs), tail(ys))
    else:
        return None

# Compare two CST nodes for canonical structural equality (using lowercased symbol keys and atom-kind parity).
def xaf_node_struct_eq(a, b):
    ka = al_at(a, 0)
    kb = al_at(b, 0)
    if (not al_eq(ka, kb)):
        return None
    elif al_eq(ka, sym("atom")):
        return (al_eq(xaf_is_sym_node(a), xaf_is_sym_node(b)) and al_equal(al_at(a, 2), al_at(b, 2)))
    elif al_eq(ka, sym("quote")):
        return (
            xaf_node_struct_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
            if al_equal(al_at(a, 1), al_at(b, 1))
            else None
        )
    elif (al_eq(ka, sym("list")) or al_eq(ka, sym("vec"))):
        return xaf_node_struct_eq_list(al_at(a, 1), al_at(b, 1))
    elif al_eq(ka, sym("dot")):
        return (
            xaf_node_struct_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
            if al_truthy(xaf_node_struct_eq_list(al_at(a, 1), al_at(b, 1)))
            else None
        )
    else:
        return None

# Extract the bound variable name from either a plain `x` or typed `(x Type)` binding LHS.
def xaf_bnd_lhs_sym(bnd_nd):
    if (al_eq(al_at(bnd_nd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd_nd, 1)), 2)):
        lhs = xaf_item_node(head(al_at(bnd_nd, 1)))
        if al_truthy(xaf_is_sym_node(lhs)):
            return al_at(lhs, 2)
        elif (al_eq(al_at(lhs, 0), sym("list")) and
            pairp(al_at(lhs, 1)) and
            al_truthy(xaf_is_sym_node(xaf_item_node(head(al_at(lhs, 1)))))):
            return al_at(xaf_item_node(head(al_at(lhs, 1))), 2)
        else:
            return None
    else:
        return None

# Extract the bound variable name only when the binding LHS is an untyped plain symbol.
def xaf_bnd_plain_sym(bnd_nd):
    if (al_eq(al_at(bnd_nd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd_nd, 1)), 2)):
        lhs = xaf_item_node(head(al_at(bnd_nd, 1)))
        if al_truthy(xaf_is_sym_node(lhs)):
            return al_at(lhs, 2)
        else:
            return None
    else:
        return None

# Return the RHS expression item of a two-element `(lhs rhs)` let-binding node.
def xaf_bnd_rhs_item(bnd_nd):
    return head(tail(al_at(bnd_nd, 1)))

# Verify that a let-binding node is a well-formed 2-element list with a recognizable LHS symbol.
def xaf_bnd_valid_p(bnd_nd):
    return (
        al_eq(al_at(bnd_nd, 0), sym("list")) and
        (
            al_bool(al_num_eq(xaf_list_len(al_at(bnd_nd, 1)), 2)) and
            al_bool((not (xaf_bnd_lhs_sym(bnd_nd) is None)))
        )
    )

# Ensure every binding in a let/let* header is well-formed before attempting flattening.
def xaf_all_bnds_valid_p(bitems: list[list[Any]]) -> bool:
    return xaf_all_p(bitems, (lambda it: xaf_bnd_valid_p(xaf_item_node(it))))

# Walk parallel `let` bindings checking that no RHS mentions an earlier binder in the same header.
def xaf_par_let_seq_safe_loop(bitems, seen, bound):
    if (bitems is None):
        return True
    else:
        bnd = xaf_item_node(head(bitems))
        nm = xaf_bnd_lhs_sym(bnd)
        rhs = xaf_item_node(xaf_bnd_rhs_item(bnd))
        if (al_truthy(xaf_mentions_any(rhs, seen)) or
            ((al_len(seen) > 0) and al_truthy(xaf_has_user_mac_call_p(rhs, bound)))):
            return None
        else:
            return xaf_par_let_seq_safe_loop(tail(bitems), (seen if (nm is None) else map_put(seen, nm, True)), bound)

# Decide whether a parallel `let` can be safely converted to sequential `let*` without changing scoping.
def xaf_par_let_seq_safe_p(bitems, bound):
    if ((bitems is None) or (tail(bitems) is None)):
        return True
    else:
        return xaf_par_let_seq_safe_loop(bitems, {}, bound)

# Distinguish effect capability markers (`!io`, `!fs`, `!ffi`, etc.) from linear/unique `!Type` annotations.
def xaf_cap_sym_p(s):
    return (
        al_equal(s, "!io") or
        (
            al_equal(s, "!fs") or
            (
                al_equal(s, "!fs-ro") or
                (
                    al_equal(s, "!fs-rw") or
                    (
                        al_equal(s, "!net") or
                        (
                            al_equal(s, "!exec") or
                            (
                                al_equal(s, "!actors") or
                                (
                                    al_equal(s, "!jit") or
                                    (al_equal(s, "!try") or (al_equal(s, "!dyn") or (al_equal(s, "!ffi") or al_equal(s, "!pure"))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Recognize built-in Alien type names and keywords so unresolved external types can be distinguished.
def xaf_is_builtin_type_name_p(s):
    return (
        al_equal(s, "any") or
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
                                                                                al_equal(s, "bytes") or
                                                                                (
                                                                                    al_equal(s, "chan") or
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
                                                                                                                                        al_equal(s, "?") or
                                                                                                                                        (
                                                                                                                                            al_equal(s, "or") or
                                                                                                                                            (
                                                                                                                                                al_equal(s, "tuple") or
                                                                                                                                                (
                                                                                                                                                    al_equal(s, "future") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(s, "fn") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(s, "function") or
                                                                                                                                                            (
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
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Test whether a symbol string is a non-capability linear/unique `!Type` marker.
def xaf_bang_type_sym_p(s):
    return (
        al_bool((al_len(s) > 1)) and
        (al_bool(al_num_eq(al_at(s, 0), 33)) and al_bool((not al_truthy(xaf_cap_sym_p(s)))))
    )

# Push type-argument CST nodes onto the uniqueness-resolution worklist under the caller's scope.
def xaf_push_type_items(items, tmap, tps, top_p, stk):
    if (items is None):
        return stk
    else:
        return xaf_push_type_items(tail(items), tmap, tps, top_p, cons([xaf_item_node(head(items)), tmap, tps, top_p], stk))

# Return true when a parameterized type alias body can expose a type argument at top-level position.
def xaf_type_alias_arg_top_p(ebody, etps, ntmap):
    if al_truthy(xaf_is_sym_node(ebody)):
        return al_bool((al_at(ebody, 2) in etps))
    elif (al_eq(al_at(ebody, 0), sym("list")) and pairp(al_at(ebody, 1))):
        hd = xaf_item_node(head(al_at(ebody, 1)))
        if (not al_truthy(xaf_is_sym_node(hd))):
            return None
        else:
            hs = al_at(hd, 2)
            return (
                al_equal(hs, "or") or
                (
                    al_bool((not al_truthy(xaf_is_builtin_type_name_p(hs)))) and
                    al_bool((not ((not (ntmap is None)) and al_eq(ntmap.get(hs), sym("nominal")))))
                )
            )
    else:
        return None

# True when a `!`-prefixed type argument names an effect variable declared by a header in this file
# (`(struct (Router !e) ...)`) rather than a linear/unique `!Type` ownership marker.
def xaf_evar_sym_p(s, evars) -> bool:
    return (al_bool((not (evars is None))) and al_bool((s in evars)))

# Search a type annotation AST (resolving local and module-scoped `(type ...)` aliases safely
# with cycle/DAG memoization) for any linear/unique `!Type` ownership marker.
def xaf_node_has_bang_type_loop(stk, all_tmaps, has_ext_imp, evars, seen):
    if (stk is None):
        return None
    else:
        fr = head(stk)
        rem = tail(stk)
        nd = al_at(fr, 0)
        tmap = al_at(fr, 1)
        tps = al_at(fr, 2)
        top_p = al_at(fr, 3)
        k = al_at(nd, 0)
        if al_truthy(xaf_is_sym_node(nd)):
            s = al_at(nd, 2)
            if al_truthy(xaf_bang_type_sym_p(s)):
                if al_truthy(xaf_evar_sym_p(s, evars)):
                    return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                else:
                    return True
            elif ((not (tps is None)) and (s in tps)):
                return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
            elif ((not (tmap is None)) and (s in tmap)):
                ent = tmap.get(s)
                if (al_eq(ent, sym("nominal")) or (al_len(al_at(ent, 0)) > 0)):
                    return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                else:
                    eowner = al_at(ent, 2)
                    ckey = (str(al_len(eowner)) + ":" + eowner + ":" + al_at(ent, 3))
                    if (ckey in seen):
                        return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                    else:
                        ntmap = (tmap if (all_tmaps is None) else al_map_get_or(all_tmaps, eowner, tmap))
                        return xaf_node_has_bang_type_loop(cons([al_at(ent, 1), ntmap, al_at(ent, 0), top_p], rem), all_tmaps, has_ext_imp, evars, map_put(seen, ckey, True))
            elif (al_truthy(top_p) and al_truthy(has_ext_imp) and (not al_truthy(xaf_is_builtin_type_name_p(s)))):
                return True
            else:
                return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
        elif al_eq(k, sym("list")):
            items = al_at(nd, 1)
            if (items is None):
                return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
            else:
                hd_nd = xaf_item_node(head(items))
                args = tail(items)
                if (not al_truthy(xaf_is_sym_node(hd_nd))):
                    return xaf_node_has_bang_type_loop(xaf_push_type_items(items, tmap, tps, None, rem), all_tmaps, has_ext_imp, evars, seen)
                else:
                    hs = al_at(hd_nd, 2)
                    if al_truthy(xaf_bang_type_sym_p(hs)):
                        return True
                    elif (al_equal(hs, "struct") or al_equal(hs, "fn") or al_equal(hs, "function")):
                        return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)
                    elif ((not ((not (tps is None)) and (hs in tps))) and (not (tmap is None)) and (hs in tmap)):
                        ent = tmap.get(hs)
                        if al_eq(ent, sym("nominal")):
                            return xaf_node_has_bang_type_loop(xaf_push_type_items(args, tmap, tps, None, rem), all_tmaps, has_ext_imp, evars, seen)
                        else:
                            etps = al_at(ent, 0)
                            ebody = al_at(ent, 1)
                            eowner = al_at(ent, 2)
                            ntmap = (tmap if (all_tmaps is None) else al_map_get_or(all_tmaps, eowner, tmap))
                            arg_top = (xaf_type_alias_arg_top_p(ebody, etps, ntmap) if al_truthy(top_p) else None)
                            rem1 = xaf_push_type_items(args, tmap, tps, arg_top, rem)
                            ckey = (str(al_len(eowner)) + ":" + eowner + ":" + al_at(ent, 3))
                            if (ckey in seen):
                                return xaf_node_has_bang_type_loop(rem1, all_tmaps, has_ext_imp, evars, seen)
                            else:
                                return xaf_node_has_bang_type_loop(cons([ebody, ntmap, etps, top_p], rem1), all_tmaps, has_ext_imp, evars, map_put(seen, ckey, True))
                    elif (al_truthy(top_p) and
                        al_truthy(has_ext_imp) and
                        (not ((not (tps is None)) and (hs in tps))) and
                        (not al_truthy(xaf_is_builtin_type_name_p(hs)))):
                        return True
                    else:
                        return xaf_node_has_bang_type_loop(xaf_push_type_items(args, tmap, tps, (top_p if al_equal(hs, "or") else None), rem), all_tmaps, has_ext_imp, evars, seen)
        else:
            return xaf_node_has_bang_type_loop(rem, all_tmaps, has_ext_imp, evars, seen)

# Walk the CST list spines to find uniqueness annotations or imports without a work cell per token.
# local
def xaf_items_have_uq_or_imp_loop(items: list[list[Any]], stack: list[list[list[Any]]]) -> bool:
    if (items is None):
        return (xaf_items_have_uq_or_imp_loop(head(stack), tail(stack)) if pairp(stack) else None)
    else:
        nd = xaf_item_node(head(items))
        rest = tail(items)
        kind = al_at(nd, 0)
        if al_eq(kind, sym("list")):
            children = al_at(nd, 1)
            if (children is None):
                return xaf_items_have_uq_or_imp_loop(rest, stack)
            elif al_equal(xaf_sym_low(xaf_item_node(head(children))), "import"):
                return True
            else:
                return xaf_items_have_uq_or_imp_loop(children, (stack if (rest is None) else cons(rest, stack)))
        elif (al_eq(kind, sym("atom")) and
            al_truthy(al_at(nd, 6)) and
            al_truthy((
                lambda name:
                    (
                        al_bool((al_len(name) > 1)) and
                        (al_bool(al_num_eq(al_at(name, 0), 33)) and al_bool((not al_truthy(xaf_cap_sym_p(name)))))
                    )
            )(al_at(nd, 2)))):
            return True
        else:
            return xaf_items_have_uq_or_imp_loop(rest, stack)

# Check whether a typed binding or parameter carries (directly or via `(type ...)` aliases) a unique `!Type` annotation.
def xaf_lhs_is_uniq_p(lhs_nd, bmap):
    return (
        (
            (
                (
                    lambda tmap, all_tmaps, fn_tps, evars, has_ext:
                        xaf_node_has_bang_type_loop([[xaf_item_node(head(tail(al_at(lhs_nd, 1)))), tmap, fn_tps, True]], all_tmaps, has_ext, evars, {})
                )((None if (bmap is None) else bmap.get("__xaf_types__")), (None if (bmap is None) else bmap.get("__xaf_mtypes__")), (None if (bmap is None) else bmap.get("__xaf_fn_tparams__")), (None if (bmap is None) else bmap.get("__xaf_evars__")), (al_bool((not (bmap is None))) and al_bool(("__xaf_ext_imp__" in bmap))))
                if pairp(tail(al_at(lhs_nd, 1)))
                else None
            )
            if pairp(al_at(lhs_nd, 1))
            else None
        )
        if al_eq(al_at(lhs_nd, 0), sym("list"))
        else None
    )

# Record function/lambda/bind parameter names (tagging unique `!Type` params and skipping `&rest`) in the lexical scope map.
def xaf_bind_params_map(pitems, bmap):
    if (pitems is None):
        return bmap
    else:
        pn = xaf_item_node(head(pitems))
        if al_truthy(xaf_is_sym_node(pn)):
            s = al_at(pn, 2)
            return xaf_bind_params_map(tail(pitems), (bmap if al_equal(s, "&rest") else map_put(bmap, s, True)))
        elif (al_eq(al_at(pn, 0), sym("list")) and
            pairp(al_at(pn, 1)) and
            al_truthy(xaf_is_sym_node(xaf_item_node(head(al_at(pn, 1)))))):
            nm = al_at(xaf_item_node(head(al_at(pn, 1))), 2)
            if al_equal(nm, "&rest"):
                return xaf_bind_params_map(tail(pitems), bmap)
            else:
                tag = (sym("uniq") if al_truthy(xaf_lhs_is_uniq_p(pn, bmap)) else True)
                return xaf_bind_params_map(tail(pitems), map_put(bmap, nm, tag))
        else:
            return xaf_bind_params_map(tail(pitems), bmap)

# Record let-binding LHS names (tagging unique `!Type` bindings) in the lexical scope map.
def xaf_bind_let_bnds_map(bitems, bmap):
    if (bitems is None):
        return bmap
    else:
        bnd = xaf_item_node(head(bitems))
        nm = xaf_bnd_lhs_sym(bnd)
        if (nm is None):
            return xaf_bind_let_bnds_map(tail(bitems), bmap)
        else:
            lhs_nd = xaf_item_node(head(al_at(bnd, 1)))
            tag = (sym("uniq") if al_truthy(xaf_lhs_is_uniq_p(lhs_nd, bmap)) else True)
            return xaf_bind_let_bnds_map(tail(bitems), map_put(bmap, nm, tag))

# Record let-binding LHS names as shadowed in the lexical scope map.
def xaf_bind_bnds_map(bitems, bmap):
    if (bitems is None):
        return bmap
    else:
        nm = xaf_bnd_lhs_sym(xaf_item_node(head(bitems)))
        return xaf_bind_bnds_map(tail(bitems), (bmap if (nm is None) else map_put(bmap, nm, True)))

# Filter blank-line entries out of trivia lists, retaining only actual comment entries.
def xaf_strip_blank_triv(triv, acc):
    if (triv is None):
        return reverse(acc)
    elif al_eq(head(head(triv)), sym("cmt")):
        return xaf_strip_blank_triv(tail(triv), cons(head(triv), acc))
    else:
        return xaf_strip_blank_triv(tail(triv), acc)

# Attach relocated comments to the front of a CST item's leading trivia so comments survive rewrites.
def xaf_prepend_triv_to_item(extra, it):
    if (extra is None):
        return it
    else:
        return xaf_mk_item(xaf_append(extra, xaf_item_triv(it)), xaf_item_node(it), xaf_item_eol(it))

# Collect both leading and EOL comments from an absorbed wrapper item for lossless relocation.
def xaf_item_extra_cmts(it):
    lead = xaf_strip_blank_triv(xaf_item_triv(it), None)
    eol = xaf_item_eol(it)
    if (al_len(eol) > 0):
        return xaf_append(lead, [cons(sym("cmt"), eol)])
    else:
        return lead

# Create a synthetic symbol CST item with no trivia for newly synthesized form heads.
def xaf_mk_sym_item(name):
    return xaf_mk_item(None, [sym("atom"), name, string_downcase(name), -1, -1, -1, True], "")

# Create a synthetic list CST node (start=-1) that will be formatted by the emitter.
def xaf_mk_list_node(items, trail):
    return [sym("list"), items, trail, -1, -1, -1]

# Split a non-empty list into its leading prefix elements and its final element.
def xaf_split_last_loop[A](xs: list[A], acc: list[A]):
    if (tail(xs) is None):
        return (reverse(acc), head(xs))
    else:
        return xaf_split_last_loop(tail(xs), cons(head(xs), acc))

# Check whether a CST item carries any leading or end-of-line comments.
def xaf_item_has_cmts_p(it: list[Any]) -> bool:
    return (
        al_bool((not (xaf_strip_blank_triv(xaf_item_triv(it), None) is None))) or
        al_bool((al_len(xaf_item_eol(it)) > 0))
    )

# Check whether any item in a list carries comments that would be lost or reordered by a rewrite.
def xaf_items_have_cmts_p(items: list[list[Any]]) -> bool:
    return xaf_any_p(items, xaf_item_has_cmts_p)

# Match call (fn a1 ... ak target) or nested pure-arg (fn1 a... (fn2 b... target))
# where target does not occur in intermediate args and comments will not be dropped/reordered.
# Returns (values t step-pairs-list) in execution order, or (values nil nil).
def xaf_match_thread_step(nd, target, allow_unwrap, bound):
    if ((not al_eq(al_at(nd, 0), sym("list"))) or
        (not (xaf_strip_blank_triv(al_at(nd, 2), None) is None))):
        return (None, None)
    else:
        items = al_at(nd, 1)
        if ((items is None) or (tail(items) is None)):
            return (None, None)
        else:
            hd_it = head(items)
            hd_nd = xaf_item_node(hd_it)
            hn = xaf_sym_low(hd_nd)
            if ((hn is None) or
                al_equal(hn, target) or
                al_truthy(xaf_thread_bad_head_p(hn)) or
                al_truthy(xaf_is_user_mac_p(hn, bound)) or
                al_truthy(xaf_has_kw_arg_p(tail(items))) or
                al_truthy(xaf_item_has_cmts_p(hd_it))):
                return (None, None)
            else:
                mid, last_it = xaf_split_last_loop(tail(items), None)
                last_nd = xaf_item_node(last_it)
                if (al_truthy(xaf_items_mention_sym(mid, target)) or al_truthy(xaf_item_has_cmts_p(last_it))):
                    return (None, None)
                elif (al_truthy(xaf_is_sym_node(last_nd)) and al_equal(al_at(last_nd, 2), target)):
                    step_nd = (hd_nd if (mid is None) else xaf_mk_list_node(cons(xaf_mk_item(None, hd_nd, ""), mid), None))
                    return (True, [cons(None, step_nd)])
                elif (al_truthy(allow_unwrap) and
                    (not al_equal(hn, "f64-vec-axpy")) and
                    al_eq(al_at(last_nd, 0), sym("list")) and
                    al_truthy(xaf_all_pure_atoms_p(mid)) and
                    (not al_truthy(xaf_items_have_cmts_p(mid)))):
                    ok, inner_pairs = xaf_match_thread_step(last_nd, target, allow_unwrap, bound)
                    if (ok is None):
                        return (None, None)
                    else:
                        step_nd = (hd_nd if (mid is None) else xaf_mk_list_node(cons(xaf_mk_item(None, hd_nd, ""), mid), None))
                        return (True, xaf_append(inner_pairs, [cons(None, step_nd)]))
                else:
                    return (None, None)

# Convert matched thread-step nodes into CST items, attaching absorbed leading and EOL comments.
def xaf_pairs_to_step_items(pairs, lead_cmts, tail_eol, firstp, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        p = head(pairs)
        extra = head(p)
        nd = tail(p)
        triv = (xaf_append(lead_cmts, extra) if al_truthy(firstp) else extra)
        eol = (tail_eol if (tail(pairs) is None) else "")
        it = xaf_mk_item(triv, nd, eol)
        return xaf_pairs_to_step_items(tail(pairs), lead_cmts, tail_eol, None, cons(it, acc))

# Walk bindings backwards from body to find longest sound thread-last suffix.
# rbitems: reversed list of binding items (b_N, b_{N-1}, ...)
# cur-step-items: accumulated step items (in forward order)
# absorbed: number of bindings absorbed so far
# Returns (values prefix-bitems-rev init-item steps-items absorbed-cnt)
def xaf_thread_suffix_loop(rbitems, cur_var, cur_step_items, absorbed, allow_unwrap, bound):
    if (rbitems is None):
        return (None, None, cur_step_items, absorbed)
    else:
        bi = head(rbitems)
        bnd = xaf_item_node(bi)
        vnm = xaf_bnd_plain_sym(bnd)
        if ((vnm is None) or (not al_equal(vnm, cur_var))):
            return (rbitems, None, cur_step_items, absorbed)
        else:
            lhs_it = head(al_at(bnd, 1))
            rhs_it = xaf_bnd_rhs_item(bnd)
            rhs_nd = xaf_item_node(rhs_it)
            rem_rb = tail(rbitems)
            b_pre = xaf_append(xaf_strip_blank_triv(xaf_item_triv(bi), None), xaf_item_extra_cmts(lhs_it))
            b_post = xaf_append(xaf_strip_blank_triv(al_at(bnd, 2), None), ([cons(sym("cmt"), xaf_item_eol(bi))] if (al_len(xaf_item_eol(bi)) > 0) else None))
            steps_post = (
                cons(xaf_prepend_triv_to_item(b_post, head(cur_step_items)), tail(cur_step_items))
                if (pairp(cur_step_items) and (not (b_post is None)))
                else cur_step_items
            )
            if (rem_rb is None):
                return (None, xaf_prepend_triv_to_item(b_pre, rhs_it), steps_post, al_wrap((absorbed + 1)))
            else:
                prev_bnd = xaf_item_node(head(rem_rb))
                prev_var = xaf_bnd_plain_sym(prev_bnd)
                if (prev_var is None):
                    return (rem_rb, xaf_prepend_triv_to_item(b_pre, rhs_it), steps_post, al_wrap((absorbed + 1)))
                else:
                    ok, st_pairs = xaf_match_thread_step(rhs_nd, prev_var, allow_unwrap, bound)
                    if ((ok is None) or
                        ((not al_equal(prev_var, cur_var)) and al_truthy(xaf_items_mention_sym(steps_post, prev_var)))):
                        return (rem_rb, xaf_prepend_triv_to_item(b_pre, rhs_it), steps_post, al_wrap((absorbed + 1)))
                    else:
                        lead = xaf_append(b_pre, xaf_strip_blank_triv(xaf_item_triv(rhs_it), None))
                        new_its = xaf_pairs_to_step_items(st_pairs, lead, xaf_item_eol(rhs_it), True, None)
                        return xaf_thread_suffix_loop(rem_rb, prev_var, xaf_append(new_its, steps_post), al_wrap((absorbed + 1)), allow_unwrap, bound)

# Return the peelable leaf symbol key if an initial call peels safely to a non-unique symbol
# without reordering side effects, borrows, or comments; otherwise nil.
def xaf_peel_leaf_safe_sym(nd, bound):
    if al_truthy(xaf_is_sym_node(nd)):
        s = al_at(nd, 2)
        if al_eq(bound.get(s), sym("uniq")):
            return None
        else:
            return s
    elif (al_eq(al_at(nd, 0), sym("list")) and
        (xaf_strip_blank_triv(al_at(nd, 2), None) is None) and
        pairp(al_at(nd, 1)) and
        pairp(tail(al_at(nd, 1)))):
        items = al_at(nd, 1)
        hd_it = head(items)
        hn = xaf_sym_low(xaf_item_node(hd_it))
        if ((hn is None) or
            al_equal(hn, "f64-vec-axpy") or
            al_truthy(xaf_thread_bad_head_p(hn)) or
            al_truthy(xaf_is_user_mac_p(hn, bound)) or
            al_truthy(xaf_has_kw_arg_p(tail(items))) or
            al_truthy(xaf_item_has_cmts_p(hd_it))):
            return None
        else:
            mid, last_it = xaf_split_last_loop(tail(items), None)
            if (al_truthy(xaf_all_pure_atoms_p(mid)) and
                (not al_truthy(xaf_items_have_cmts_p(mid))) and
                (not al_truthy(xaf_item_has_cmts_p(last_it)))):
                leaf = xaf_peel_leaf_safe_sym(xaf_item_node(last_it), bound)
                if ((not (leaf is None)) and (not al_truthy(xaf_items_mention_sym(mid, leaf)))):
                    return leaf
                else:
                    return None
            else:
                return None
    else:
        return None

# Optionally peel init-item = (fn a1 ... ak init0) -> init0 + (fn a1 ... ak)
# recursively while evaluation order, borrow/consume order, comment order, and !T uniqueness are preserved.
def xaf_maybe_peel_init(init_it, steps, bound, allow_nested):
    nd = xaf_item_node(init_it)
    if ((not al_eq(al_at(nd, 0), sym("list"))) or
        (not (xaf_strip_blank_triv(al_at(nd, 2), None) is None))):
        return (init_it, steps)
    else:
        items = al_at(nd, 1)
        if ((items is None) or (tail(items) is None)):
            return (init_it, steps)
        else:
            hd_it = head(items)
            hd_nd = xaf_item_node(hd_it)
            hn = xaf_sym_low(hd_nd)
            if ((hn is None) or
                al_equal(hn, "f64-vec-axpy") or
                al_truthy(xaf_thread_bad_head_p(hn)) or
                al_truthy(xaf_is_user_mac_p(hn, bound)) or
                al_truthy(xaf_has_kw_arg_p(tail(items))) or
                al_truthy(xaf_item_has_cmts_p(hd_it))):
                return (init_it, steps)
            else:
                mid, last_it = xaf_split_last_loop(tail(items), None)
                last_nd = xaf_item_node(last_it)
                ok_sym = (
                    (
                        al_bool((not al_eq(bound.get(al_at(last_nd, 2)), sym("uniq")))) and
                        (
                            al_bool((not al_truthy(xaf_items_mention_sym(mid, al_at(last_nd, 2))))) and
                            al_bool((not al_truthy(xaf_items_have_user_mac_call_p(mid, bound))))
                        )
                    )
                    if al_truthy(xaf_is_sym_node(last_nd))
                    else None
                )
                nest_leaf = (
                    xaf_peel_leaf_safe_sym(last_nd, bound)
                    if (al_truthy(allow_nested) and
                        al_eq(al_at(last_nd, 0), sym("list")) and
                        al_truthy(xaf_all_pure_atoms_p(mid)))
                    else None
                )
                ok_nest = (
                    al_bool((not (nest_leaf is None))) and
                    al_bool((not al_truthy(xaf_items_mention_sym(mid, nest_leaf))))
                )
                if ((al_truthy(ok_sym) or al_truthy(ok_nest)) and
                    (not al_truthy(xaf_item_has_cmts_p(last_it))) and
                    (not al_truthy(xaf_items_have_cmts_p(mid)))):
                    init_cmts = xaf_strip_blank_triv(xaf_item_triv(init_it), None)
                    st_nd = (hd_nd if (mid is None) else xaf_mk_list_node(cons(xaf_mk_item(None, hd_nd, ""), mid), None))
                    st_it = xaf_mk_item(None, st_nd, xaf_item_eol(init_it))
                    new_init = xaf_mk_item(init_cmts, last_nd, "")
                    return xaf_maybe_peel_init(new_init, cons(st_it, steps), bound, allow_nested)
                else:
                    return (init_it, steps)

# Match body against last-var: either a normal call (fn ... last-var) OR an existing (->> init s1 ...)
# where init is last-var (or matches last-var) and last-var does not occur in s1...
def xaf_match_thread_body(body_it, last_var, allow_unwrap, bound):
    bnd = xaf_item_node(body_it)
    if (al_equal(xaf_list_head_low(bnd), "->>") and
        pairp(tail(al_at(bnd, 1))) and
        (not al_truthy(xaf_item_has_cmts_p(head(al_at(bnd, 1)))))):
        args = tail(al_at(bnd, 1))
        init_it = head(args)
        init_nd = xaf_item_node(init_it)
        steps = tail(args)
        blead = xaf_strip_blank_triv(xaf_item_triv(body_it), None)
        beol = ([cons(sym("cmt"), xaf_item_eol(body_it))] if (al_len(xaf_item_eol(body_it)) > 0) else None)
        btr = xaf_append(xaf_strip_blank_triv(al_at(bnd, 2), None), beol)
        if al_truthy(xaf_items_mention_sym(steps, last_var)):
            return (None, None, None)
        elif (al_truthy(xaf_is_sym_node(init_nd)) and al_equal(al_at(init_nd, 2), last_var) and pairp(steps)):
            icmts = xaf_append(blead, xaf_item_extra_cmts(init_it))
            steps2 = cons(xaf_prepend_triv_to_item(icmts, head(steps)), tail(steps))
            return (True, steps2, btr)
        else:
            ok, bpairs = xaf_match_thread_step(init_nd, last_var, allow_unwrap, bound)
            if (ok is None):
                return (None, None, None)
            else:
                ilead = xaf_append(blead, xaf_strip_blank_triv(xaf_item_triv(init_it), None))
                psteps = xaf_pairs_to_step_items(bpairs, ilead, xaf_item_eol(init_it), True, None)
                return (True, xaf_append(psteps, steps), btr)
    else:
        ok, bpairs = xaf_match_thread_step(bnd, last_var, allow_unwrap, bound)
        if (ok is None):
            return (None, None, None)
        else:
            blead = xaf_strip_blank_triv(xaf_item_triv(body_it), None)
            first_steps = xaf_pairs_to_step_items(bpairs, blead, xaf_item_eol(body_it), True, None)
            return (True, first_steps, None)

# Try turning suffix of (let* bnds-it body-it) into (->> ...)
# Requires >= 2 chained bindings (i.e. >= 3 expressions) so trivial 1-let stays readable.
def xaf_try_thread_letstar(hd_it, bnds_it, body_it, trail, bound):
    if ("->>" in bound):
        return (None, None)
    else:
        bnds_nd = xaf_item_node(bnds_it)
        bitems = al_at(bnds_nd, 1)
        allow_unwrap = al_bool((bound.get("__xaf_uq_file__") is None))
        if ((bitems is None) or (tail(bitems) is None)):
            return (None, None)
        else:
            rbitems = reverse(bitems)
            last_bnd = xaf_item_node(head(rbitems))
            last_var = xaf_bnd_plain_sym(last_bnd)
            if (last_var is None):
                return (None, None)
            else:
                ok, first_steps0, btrail = xaf_match_thread_body(body_it, last_var, allow_unwrap, bound)
                if (ok is None):
                    return (None, None)
                else:
                    b_after = xaf_append(xaf_strip_blank_triv(al_at(bnds_nd, 2), None), ([cons(sym("cmt"), xaf_item_eol(bnds_it))] if (al_len(xaf_item_eol(bnds_it)) > 0) else None))
                    first_steps = (
                        cons(xaf_prepend_triv_to_item(b_after, head(first_steps0)), tail(first_steps0))
                        if (pairp(first_steps0) and (not (b_after is None)))
                        else first_steps0
                    )
                    rem_rb, init_it, steps, absorbed = xaf_thread_suffix_loop(rbitems, last_var, first_steps, 0, allow_unwrap, bound)
                    if (absorbed < 2):
                        return (None, None)
                    else:
                        hd_cmts = xaf_append(xaf_item_extra_cmts(hd_it), xaf_strip_blank_triv(xaf_item_triv(bnds_it), None))
                        pfx = reverse(rem_rb)
                        init_bound = xaf_bind_let_bnds_map(pfx, bound)
                        if (("->>" in init_bound) or
                            ((not (pfx is None)) and (not (tail(pfx) is None)) and ("let*" in bound))):
                            return (None, None)
                        else:
                            init2, steps2 = xaf_maybe_peel_init(init_it, steps, init_bound, allow_unwrap)
                            init3 = (
                                xaf_prepend_triv_to_item(hd_cmts, init2)
                                if ((pfx is None) and (not (hd_cmts is None)))
                                else init2
                            )
                            th_nd = xaf_mk_list_node(cons(xaf_mk_sym_item("->>"), cons(init3, steps2)), xaf_append(btrail, trail))
                            if (pfx is None):
                                return (True, th_nd)
                            else:
                                hd_sym = ("let" if (tail(pfx) is None) else "let*")
                                pfx2 = (pfx if (hd_cmts is None) else cons(xaf_prepend_triv_to_item(hd_cmts, head(pfx)), tail(pfx)))
                                return (True, xaf_mk_list_node([
                                    xaf_mk_sym_item(hd_sym),
                                    xaf_mk_item(None, xaf_mk_list_node(pfx2, None), ""),
                                    xaf_mk_item(None, th_nd, "")
                                ], None))

# Transform A: Flatten nested (let ...) / (let* ...) into a single (let* ...)
# Preserves every comment in exact source order!
def xaf_flatten_let_loop(cur_nd, acc_bnds, acc_trail, any_merged, bound):
    items = al_at(cur_nd, 1)
    body = tail(tail(items))
    if ((any_merged is None) and
        ((body is None) or
            (not (tail(body) is None)) or
            al_truthy((
                lambda b0_hn:
                    al_bool((not (al_equal(b0_hn, "let") or al_equal(b0_hn, "let*"))))
            )(xaf_list_head_low(xaf_item_node(head(body))))))):
        return (None, cur_nd)
    else:
        hd_it = head(items)
        hn = xaf_sym_low(xaf_item_node(hd_it))
        bnds_it = head(tail(items))
        bnds_nd = xaf_item_node(bnds_it)
        cur_trail = xaf_strip_blank_triv(al_at(cur_nd, 2), None)
        if ((not al_eq(al_at(bnds_nd, 0), sym("list"))) or
            (body is None) or
            (not al_truthy(xaf_all_bnds_valid_p(al_at(bnds_nd, 1))))):
            return (None, cur_nd)
        else:
            bitems = al_at(bnds_nd, 1)
            is_let = al_equal(hn, "let")
            seq_ok = (xaf_par_let_seq_safe_p(bitems, bound) if al_truthy(is_let) else True)
            if ((any_merged is None) and (not al_truthy(seq_ok))):
                return (None, cur_nd)
            else:
                pre_bnds = xaf_append(xaf_item_extra_cmts(hd_it), xaf_strip_blank_triv(xaf_item_triv(bnds_it), None))
                bitems2 = (
                    cons(xaf_prepend_triv_to_item(pre_bnds, head(bitems)), tail(bitems))
                    if (pairp(bitems) and (not (pre_bnds is None)))
                    else bitems
                )
                nacc = xaf_append(acc_bnds, bitems2)
                after_bnds0 = xaf_append((pre_bnds if (bitems is None) else None), xaf_strip_blank_triv(al_at(bnds_nd, 2), None))
                after_bnds = (
                    xaf_append(after_bnds0, [cons(sym("cmt"), xaf_item_eol(bnds_it))])
                    if (al_len(xaf_item_eol(bnds_it)) > 0)
                    else after_bnds0
                )
                ntrail = xaf_append(cur_trail, acc_trail)
                if (tail(body) is None):
                    b0_it = head(body)
                    b0_nd = xaf_item_node(b0_it)
                    b0_hn = xaf_list_head_low(b0_nd)
                    if ((al_equal(b0_hn, "let") or al_equal(b0_hn, "let*")) and
                        (xaf_list_len(al_at(b0_nd, 1)) >= 3) and
                        al_truthy((
                            lambda ib:
                                (
                                    (
                                        (True if al_equal(b0_hn, "let*") else xaf_par_let_seq_safe_p(al_at(ib, 1), bound))
                                        if al_truthy(xaf_all_bnds_valid_p(al_at(ib, 1)))
                                        else None
                                    )
                                    if al_eq(al_at(ib, 0), sym("list"))
                                    else None
                                )
                        )(xaf_item_node(head(tail(al_at(b0_nd, 1))))))):
                        b0_lead = xaf_append(after_bnds, xaf_strip_blank_triv(xaf_item_triv(b0_it), None))
                        b0_eol = ([cons(sym("cmt"), xaf_item_eol(b0_it))] if (al_len(xaf_item_eol(b0_it)) > 0) else None)
                        iitems = al_at(b0_nd, 1)
                        ihd_it = xaf_prepend_triv_to_item(b0_lead, head(iitems))
                        next_nd = xaf_mk_list_node(cons(ihd_it, tail(iitems)), al_at(b0_nd, 2))
                        return xaf_flatten_let_loop(next_nd, nacc, xaf_append(b0_eol, ntrail), True, bound)
                    elif al_truthy(any_merged):
                        body2 = (
                            body
                            if (after_bnds is None)
                            else cons(xaf_prepend_triv_to_item(after_bnds, head(body)), tail(body))
                        )
                        return (True, xaf_mk_list_node(cons(xaf_mk_sym_item("let*"), cons(xaf_mk_item(None, xaf_mk_list_node(nacc, None), ""), body2)), ntrail))
                    else:
                        return (None, cur_nd)
                elif al_truthy(any_merged):
                    body2 = (
                        body
                        if (after_bnds is None)
                        else cons(xaf_prepend_triv_to_item(after_bnds, head(body)), tail(body))
                    )
                    return (True, xaf_mk_list_node(cons(xaf_mk_sym_item("let*"), cons(xaf_mk_item(None, xaf_mk_list_node(nacc, None), ""), body2)), ntrail))
                else:
                    return (None, cur_nd)

# Transform C: Nested else-if chains -> (cond ...)
# Reject `t`/`else`/`otherwise` as `if` tests when building `cond` so default clauses aren't misread.
def xaf_cond_test_safe_p(tst_nd):
    low = xaf_sym_low(tst_nd)
    return al_bool((not (al_equal(low, "t") or al_equal(low, "else") or al_equal(low, "otherwise"))))

# Flatten a right-nested chain of 3-arg `if` forms (and trailing `cond`) into `cond` clauses while preserving comments.
def xaf_collect_elseif_loop(cur_nd, acc_cls, acc_trail):
    hn = xaf_list_head_low(cur_nd)
    if (al_equal(hn, "if") and al_num_eq(xaf_list_len(al_at(cur_nd, 1)), 4)):
        items = al_at(cur_nd, 1)
        hd_it = head(items)
        tst_it = head(tail(items))
        thn_it = nth(2, items)
        els_it = nth(3, items)
        if (not al_truthy(xaf_cond_test_safe_p(xaf_item_node(tst_it)))):
            return (reverse(acc_cls), xaf_mk_item(None, cur_nd, ""), acc_trail)
        else:
            cl_lead = xaf_append(xaf_item_extra_cmts(hd_it), xaf_strip_blank_triv(xaf_item_triv(tst_it), None))
            cl_nd = xaf_mk_list_node([xaf_mk_item(None, xaf_item_node(tst_it), xaf_item_eol(tst_it)), thn_it], None)
            cl_it = xaf_mk_item(cl_lead, cl_nd, "")
            els_cmts = xaf_strip_blank_triv(xaf_item_triv(els_it), None)
            els_eol = ([cons(sym("cmt"), xaf_item_eol(els_it))] if (al_len(xaf_item_eol(els_it)) > 0) else None)
            els_nd = xaf_item_node(els_it)
            cur_tr = xaf_strip_blank_triv(al_at(cur_nd, 2), None)
            ntrail = xaf_append(cur_tr, acc_trail)
            if (al_equal(xaf_list_head_low(els_nd), "if") and
                al_num_eq(xaf_list_len(al_at(els_nd, 1)), 4) and
                al_truthy(xaf_cond_test_safe_p(xaf_item_node(head(tail(al_at(els_nd, 1))))))):
                eitems = al_at(els_nd, 1)
                ehd = xaf_prepend_triv_to_item(els_cmts, head(eitems))
                nxt = xaf_mk_list_node(cons(ehd, tail(eitems)), al_at(els_nd, 2))
                return xaf_collect_elseif_loop(nxt, cons(cl_it, acc_cls), xaf_append(els_eol, ntrail))
            elif (al_equal(xaf_list_head_low(els_nd), "cond") and pairp(tail(al_at(els_nd, 1)))):
                icls = tail(al_at(els_nd, 1))
                ihd_cmts = xaf_append(els_cmts, xaf_item_extra_cmts(head(al_at(els_nd, 1))))
                icls2 = (
                    icls
                    if (ihd_cmts is None)
                    else cons(xaf_prepend_triv_to_item(ihd_cmts, head(icls)), tail(icls))
                )
                all_cls = xaf_append(reverse(cons(cl_it, acc_cls)), icls2)
                inner_tr = xaf_strip_blank_triv(al_at(els_nd, 2), None)
                return (all_cls, None, xaf_append(inner_tr, xaf_append(els_eol, ntrail)))
            else:
                return (reverse(cons(cl_it, acc_cls)), els_it, ntrail)
    else:
        return (reverse(acc_cls), xaf_mk_item(None, cur_nd, ""), acc_trail)

# Transform C: rewrite nested else-if chains into `(cond ...)` when `t` and `cond` are unshadowed.
def xaf_try_elseif_to_cond(nd, bound):
    if (("t" in bound) or ("cond" in bound)):
        return (None, nd)
    else:
        items = al_at(nd, 1)
        if (not al_num_eq(xaf_list_len(items), 4)):
            return (None, nd)
        else:
            els_nd = xaf_item_node(nth(3, items))
            ehn = xaf_list_head_low(els_nd)
            if ((al_equal(ehn, "if") and al_num_eq(xaf_list_len(al_at(els_nd, 1)), 4)) or
                (al_equal(ehn, "cond") and pairp(tail(al_at(els_nd, 1))))):
                cls, last_els, trail = xaf_collect_elseif_loop(nd, None, None)
                if ((cls is None) or ((not (last_els is None)) and (tail(cls) is None))):
                    return (None, nd)
                else:
                    all_cls = (
                        cls
                        if (last_els is None)
                        else (
                            lambda t_cl:
                                xaf_append(cls, [t_cl])
                        )(xaf_mk_item(xaf_strip_blank_triv(xaf_item_triv(last_els), None), xaf_mk_list_node([xaf_mk_sym_item("t"), xaf_mk_item(None, xaf_item_node(last_els), xaf_item_eol(last_els))], None), ""))
                    )
                    return (True, xaf_mk_list_node(cons(xaf_mk_sym_item("cond"), all_cls), trail))
            else:
                return (None, nd)

# Transform D: (if c1 (if c2 body alt) alt) -> (if (and c1 c2) body alt)
# Check that an existing `(and ...)` test has no inner wrapper comments blocking argument splicing.
def xaf_and_splice_ok_p(nd):
    if (al_equal(xaf_list_head_low(nd), "and") and pairp(tail(al_at(nd, 1)))):
        return (
            al_bool((not al_truthy(xaf_item_has_cmts_p(head(al_at(nd, 1)))))) and
            al_bool((xaf_strip_blank_triv(al_at(nd, 2), None) is None))
        )
    else:
        return True

# Extract the operand list of an `(and ...)` node, or wrap a non-`and` test as a singleton list.
def xaf_and_parts(nd):
    if (al_equal(xaf_list_head_low(nd), "and") and pairp(tail(al_at(nd, 1)))):
        return tail(al_at(nd, 1))
    else:
        return [xaf_mk_item(None, nd, "")]

# Transform D: collapse `(if c1 (if c2 body alt) alt)` with identical pure-literal `alt` into `(if (and c1 c2) body alt)`.
def xaf_try_then_guard(nd, bound):
    if ("and" in bound):
        return (None, nd)
    else:
        items = al_at(nd, 1)
        if (not al_num_eq(xaf_list_len(items), 4)):
            return (None, nd)
        else:
            hd1_it = head(items)
            tst1_it = head(tail(items))
            thn1_it = nth(2, items)
            els1_it = nth(3, items)
            thn1_nd = xaf_item_node(thn1_it)
            els1_nd = xaf_item_node(els1_it)
            if (al_equal(xaf_list_head_low(thn1_nd), "if") and
                al_num_eq(xaf_list_len(al_at(thn1_nd, 1)), 4) and
                al_truthy(xaf_pure_literal_p(els1_nd)) and
                al_truthy(xaf_node_struct_eq(els1_nd, xaf_item_node(nth(3, al_at(thn1_nd, 1)))))):
                titems = al_at(thn1_nd, 1)
                hd2_it = head(titems)
                tst2_it = head(tail(titems))
                body_it = nth(2, titems)
                els2_it = nth(3, titems)
                if (al_truthy(xaf_item_has_cmts_p(hd1_it)) or
                    al_truthy(xaf_item_has_cmts_p(hd2_it)) or
                    (al_len(xaf_item_eol(tst1_it)) > 0) or
                    (al_len(xaf_item_eol(tst2_it)) > 0) or
                    (al_len(xaf_item_eol(thn1_it)) > 0) or
                    al_truthy(xaf_item_has_cmts_p(els2_it)) or
                    (not (xaf_strip_blank_triv(al_at(thn1_nd, 2), None) is None)) or
                    (not al_truthy(xaf_and_splice_ok_p(xaf_item_node(tst1_it)))) or
                    (not al_truthy(xaf_and_splice_ok_p(xaf_item_node(tst2_it))))):
                    return (None, nd)
                else:
                    p1 = xaf_and_parts(xaf_item_node(tst1_it))
                    p2 = xaf_and_parts(xaf_item_node(tst2_it))
                    and_nd = xaf_mk_list_node(cons(xaf_mk_sym_item("and"), xaf_append(p1, p2)), None)
                    cmts = xaf_append(xaf_strip_blank_triv(xaf_item_triv(tst1_it), None), xaf_append(xaf_strip_blank_triv(xaf_item_triv(thn1_it), None), xaf_strip_blank_triv(xaf_item_triv(tst2_it), None)))
                    return (True, xaf_mk_list_node([xaf_mk_sym_item("if"), xaf_mk_item(cmts, and_nd, ""), body_it, els1_it], al_at(nd, 2)))
            else:
                return (None, nd)

# Exact match with lib/macros.aln valid-binder-p on lowercased symbol name.
def xaf_valid_macro_binder_p(low):
    if (low is None):
        return None
    else:
        n = al_len(low)
        if al_num_eq(n, 0):
            return None
        elif al_equal(low, "nil"):
            return None
        elif al_equal(low, "|nil"):
            return None
        elif al_equal(low, "|"):
            return None
        elif al_equal(low, "t"):
            return None
        elif al_num_eq(al_at(low, 0), 58):
            return None
        elif al_num_eq(al_at(low, 0), 33):
            return None
        elif al_equal(low, "&rest"):
            return None
        elif al_equal(low, "quote"):
            return None
        elif al_equal(low, "quasiquote"):
            return None
        elif al_equal(low, "unquote"):
            return None
        elif al_equal(low, "unquote-splicing"):
            return None
        elif ((n >= 5) and al_equal(al_sub(low, 0, 5), "__xa_")):
            return None
        elif ((n >= 6) and al_equal(al_sub(low, 0, 6), "__xam_")):
            return None
        elif ((n >= 7) and al_equal(al_sub(low, 0, 7), "xa-std-")):
            return None
        elif (bytes_find_byte(low, 0, 47) >= 0):
            return None
        else:
            return True

# Check whether a lowercased symbol ends with `#` (auto-gensym suffix syntax).
def xaf_has_trailing_hash_p(low):
    if (low is None):
        return None
    else:
        n = al_len(low)
        return (al_bool((n >= 2)) and al_bool(al_num_eq(al_at(low, al_wrap((n - 1))), 35)))

# Test whether a CST node is a symbol ending with `#`.
def xaf_has_trailing_hash_node_p(nd):
    return (xaf_has_trailing_hash_p(al_at(nd, 2)) if al_truthy(xaf_is_sym_node(nd)) else None)

# Identify valid auto-gensym names (`foo#`, excluding keywords, caps, and qualified paths).
def xaf_is_gs_sym_p(low):
    if (low is None):
        return None
    else:
        n = al_len(low)
        return (
            al_bool((n >= 2)) and
            (
                al_bool(al_num_eq(al_at(low, al_wrap((n - 1))), 35)) and
                (
                    al_bool((not al_num_eq(al_at(low, 0), 58))) and
                    (al_bool((not al_num_eq(al_at(low, 0), 33))) and al_bool((bytes_find_byte(low, 0, 47) < 0)))
                )
            )
        )

# Test whether a CST node is a valid auto-gensym symbol.
def xaf_is_gs_node_p(nd):
    return (xaf_is_gs_sym_p(al_at(nd, 2)) if al_truthy(xaf_is_sym_node(nd)) else None)

# Extract the parameter name from either a plain symbol or a typed `(name Type)` parameter.
def xaf_param_lhs_sym(nd):
    if al_truthy(xaf_is_sym_node(nd)):
        return al_at(nd, 2)
    elif (al_eq(al_at(nd, 0), sym("list")) and
        pairp(al_at(nd, 1)) and
        al_truthy(xaf_is_sym_node(xaf_item_node(head(al_at(nd, 1)))))):
        return al_at(xaf_item_node(head(al_at(nd, 1))), 2)
    else:
        return None

# Unwrap the template body of either `` `form `` or `(quasiquote form)`.
def xaf_qq_inner(nd):
    k = al_at(nd, 0)
    if (al_eq(k, sym("quote")) and al_equal(al_at(nd, 1), "`")):
        return xaf_item_node(al_at(nd, 2))
    elif (al_eq(k, sym("list")) and
        al_num_eq(xaf_list_len(al_at(nd, 1)), 2) and
        al_equal(xaf_list_head_low(nd), "quasiquote")):
        return xaf_item_node(head(tail(al_at(nd, 1))))
    else:
        return None

# Unwrap the expression inside either `,expr` or `(unquote expr)`.
def xaf_unq_inner(nd):
    k = al_at(nd, 0)
    if (al_eq(k, sym("quote")) and al_equal(al_at(nd, 1), ",")):
        return xaf_item_node(al_at(nd, 2))
    elif (al_eq(k, sym("list")) and
        al_num_eq(xaf_list_len(al_at(nd, 1)), 2) and
        al_equal(xaf_list_head_low(nd), "unquote")):
        return xaf_item_node(head(tail(al_at(nd, 1))))
    else:
        return None

# Detect unquote-splicing forms (`,@x` or `(unquote-splicing x)`), which Tier 2 templates forbid.
def xaf_is_unq_splice_p(nd):
    k = al_at(nd, 0)
    return (
        (al_eq(k, sym("quote")) and al_equal(al_at(nd, 1), ",@")) or
        (al_eq(k, sym("list")) and al_equal(xaf_list_head_low(nd), "unquote-splicing"))
    )

# Detect nested quasiquote forms, which Tier 2 template validation rejects.
def xaf_is_any_qq_p(nd):
    k = al_at(nd, 0)
    return (
        (al_eq(k, sym("quote")) and al_equal(al_at(nd, 1), "`")) or
        (al_eq(k, sym("list")) and al_equal(xaf_list_head_low(nd), "quasiquote"))
    )

# Sum AST node counts across a list of CST items for shrinkage gating.
def xaf_ast_node_count_items(items, acc):
    if (items is None):
        return acc
    else:
        return xaf_ast_node_count_items(tail(items), al_wrap((acc + xaf_ast_node_count(xaf_item_node(head(items))))))

# Count total CST nodes in a subtree to ensure macro folds strictly reduce AST size.
def xaf_ast_node_count(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return 1
    elif al_eq(k, sym("quote")):
        return al_wrap((1 + xaf_ast_node_count(xaf_item_node(al_at(nd, 2)))))
    elif (al_eq(k, sym("list")) or al_eq(k, sym("vec"))):
        return xaf_ast_node_count_items(al_at(nd, 1), 1)
    elif al_eq(k, sym("dot")):
        return al_wrap((xaf_ast_node_count_items(al_at(nd, 1), 1) + xaf_ast_node_count(xaf_item_node(al_at(nd, 2)))))
    else:
        return 1

# Accumulate comment strings from a trivia list in source order.
def xaf_cst_cmts_append_triv(triv, acc):
    if (triv is None):
        return acc
    else:
        t0 = head(triv)
        return xaf_cst_cmts_append_triv(tail(triv), (cons(tail(t0), acc) if al_eq(head(t0), sym("cmt")) else acc))

# Collect all comments attached to a CST item (leading trivia, inner node, and EOL).
def xaf_cst_item_cmts(it, acc):
    a1 = xaf_cst_cmts_append_triv(xaf_item_triv(it), acc)
    a2 = xaf_cst_node_cmts_acc(xaf_item_node(it), a1)
    eol = xaf_item_eol(it)
    if (al_len(eol) > 0):
        return cons(eol, a2)
    else:
        return a2

# Collect all comments across a sequence of CST items in source order.
def xaf_cst_items_cmts(items, acc):
    if (items is None):
        return acc
    else:
        return xaf_cst_items_cmts(tail(items), xaf_cst_item_cmts(head(items), acc))

# Recursively collect every comment inside a CST node to verify lossless preservation.
def xaf_cst_node_cmts_acc(nd, acc):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return acc
    elif al_eq(k, sym("quote")):
        return xaf_cst_item_cmts(al_at(nd, 2), acc)
    elif (al_eq(k, sym("list")) or al_eq(k, sym("vec"))):
        return xaf_cst_cmts_append_triv(al_at(nd, 2), xaf_cst_items_cmts(al_at(nd, 1), acc))
    elif al_eq(k, sym("dot")):
        return xaf_cst_cmts_append_triv(al_at(nd, 3), xaf_cst_item_cmts(al_at(nd, 2), xaf_cst_items_cmts(al_at(nd, 1), acc)))
    else:
        return acc

# Fast-path check for whether a trivia list holds any `'cmt` entry so macro folding can skip comment-diffing when none exist.
def xaf_triv_has_cmt_p(triv):
    if (triv is None):
        return None
    elif al_eq(head(head(triv)), sym("cmt")):
        return True
    else:
        return xaf_triv_has_cmt_p(tail(triv))

# Check whether a CST item carries leading, end-of-line, or nested comments so lossless folding can short-circuit on comment-free nodes.
def xaf_cst_item_has_cmts_p(it):
    return al_or(
        xaf_triv_has_cmt_p(xaf_item_triv(it)),
        lambda: (True if (al_len(xaf_item_eol(it)) > 0) else xaf_cst_has_cmts_p(xaf_item_node(it)))
    )

# Return true on the first CST item in a list that contains any comment.
def xaf_cst_items_has_cmts_p(items):
    if (items is None):
        return None
    elif al_truthy(xaf_cst_item_has_cmts_p(head(items))):
        return True
    else:
        return xaf_cst_items_has_cmts_p(tail(items))

# Recursively detect whether any comment lives inside a CST node (quotes, lists, vectors, and dotted pairs).
def xaf_cst_has_cmts_p(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return None
    elif al_eq(k, sym("quote")):
        return xaf_cst_item_has_cmts_p(al_at(nd, 2))
    elif (al_eq(k, sym("list")) or al_eq(k, sym("vec"))):
        return al_or(xaf_triv_has_cmt_p(al_at(nd, 2)), lambda: xaf_cst_items_has_cmts_p(al_at(nd, 1)))
    elif al_eq(k, sym("dot")):
        return al_or(
            xaf_triv_has_cmt_p(al_at(nd, 3)),
            lambda: al_or(xaf_cst_item_has_cmts_p(al_at(nd, 2)), lambda: xaf_cst_items_has_cmts_p(al_at(nd, 1)))
        )
    else:
        return None

# Return the ordered list of all comment strings inside a CST node for equality checking.
def xaf_cst_node_cmts(nd):
    return reverse(xaf_cst_node_cmts_acc(nd, None))

# Check whether a trait method declaration or an impl member definition in this file binds a name.
# This set only ever blocks a fold (a call to such a name resolves to the method, not to a macro);
# it is deliberately separate from `topdefs`, which `xaf-tmpl-sym-mod-unsafe-p` also reads to permit folds.
# local
def xaf_tim_shadowed_p(sym_2, bound):
    if ((sym_2 is None) or (bound is None)):
        return None
    else:
        m = bound.get("__xaf_tim_defs__")
        return (al_bool((not (m is None))) and al_bool((not (m.get(sym_2) is None))))

# Verify a core operator or target macro name is not shadowed by locals, top-level defs, or macros.
def xaf_core_unshadowed_p(sym_2, bound, fctx):
    topdefs = al_at(fctx, 2)
    mcnts = al_at(fctx, 3)
    return (
        al_bool((bound.get(sym_2) is None)) and
        (
            al_bool((topdefs.get(sym_2) is None)) and
            (
                al_bool((mcnts.get(sym_2) is None)) and
                (
                    al_bool((not al_truthy(xaf_tim_shadowed_p(sym_2, bound)))) and
                    al_bool((not al_truthy(xaf_has_mac_p(sym_2, bound))))
                )
            )
        )
    )

# Whitelist side-effect-free pure operations safe to duplicate when collapsing repeated macro parameters.
def xaf_pure_op_p(hn):
    return (
        al_equal(hn, "+") or
        (
            al_equal(hn, "-") or
            (
                al_equal(hn, "*") or
                (
                    al_equal(hn, "fx+") or
                    (
                        al_equal(hn, "fx-") or
                        (
                            al_equal(hn, "fx*") or
                            (
                                al_equal(hn, "f64+") or
                                (
                                    al_equal(hn, "f64-") or
                                    (
                                        al_equal(hn, "f64*") or
                                        (
                                            al_equal(hn, "bitand") or
                                            (
                                                al_equal(hn, "bitor") or
                                                (
                                                    al_equal(hn, "bitxor") or
                                                    (
                                                        al_equal(hn, "shl") or
                                                        (
                                                            al_equal(hn, "shr") or
                                                            (
                                                                al_equal(hn, "fxand") or
                                                                (
                                                                    al_equal(hn, "fxor") or
                                                                    (
                                                                        al_equal(hn, "fxxor") or
                                                                        (
                                                                            al_equal(hn, "fxshl") or
                                                                            (
                                                                                al_equal(hn, "fxshr") or
                                                                                (
                                                                                    al_equal(hn, "=") or
                                                                                    (
                                                                                        al_equal(hn, "<") or
                                                                                        (
                                                                                            al_equal(hn, ">") or
                                                                                            (
                                                                                                al_equal(hn, "<=") or
                                                                                                (
                                                                                                    al_equal(hn, ">=") or
                                                                                                    (
                                                                                                        al_equal(hn, "fx=") or
                                                                                                        (
                                                                                                            al_equal(hn, "fx<") or
                                                                                                            (
                                                                                                                al_equal(hn, "fx>") or
                                                                                                                (
                                                                                                                    al_equal(hn, "fx<=") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "fx>=") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "f64=") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "f64<") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "f64>") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "f64<=") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "f64>=") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "eq") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "equal") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(hn, "null") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(hn, "not") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(hn, "pairp") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(hn, "symbolp") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(hn, "stringp") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(hn, "numberp") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(hn, "vecp") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(hn, "mapp") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(hn, "cons") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(hn, "list") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(hn, "vec") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(hn, "len") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(hn, "cat") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(hn, "str") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(hn, "string-downcase") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(hn, "string-upcase") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(hn, "reverse") or
                                                                                                                                                                                                                        (al_equal(hn, "append") or (al_equal(hn, "and") or (al_equal(hn, "or") or al_equal(hn, "if"))))
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Identify built-in core symbols and keywords that remain safe even in scopes with opaque imports.
def xaf_is_core_sym_p(s):
    return (
        True
        if al_equal(s, "t")
        else (
            True
            if al_equal(s, "nil")
            else (
                True
                if al_equal(s, "else")
                else (
                    True
                    if al_equal(s, "otherwise")
                    else (
                        True
                        if al_equal(s, "_")
                        else (
                            True
                            if ((al_len(s) > 0) and al_num_eq(al_at(s, 0), 58))
                            else al_or(
                                xaf_thread_bad_head_p(s),
                                lambda: al_or(
                                    xaf_is_core_fn_p(s),
                                    lambda: al_or(
                                        xaf_pure_op_p(s),
                                        lambda: (
                                            al_equal(s, "f64/") or
                                            (
                                                al_equal(s, "bytes-concat") or
                                                (
                                                    al_equal(s, "bytes-find-byte") or
                                                    (
                                                        al_equal(s, "string-find") or
                                                        (
                                                            al_equal(s, "char-code-at") or
                                                            (
                                                                al_equal(s, "read-file") or
                                                                (
                                                                    al_equal(s, "write-file") or
                                                                    (
                                                                        al_equal(s, "map-keys") or
                                                                        (
                                                                            al_equal(s, "map-len") or
                                                                            (
                                                                                al_equal(s, "map-get") or
                                                                                (
                                                                                    al_equal(s, "map-has") or
                                                                                    (
                                                                                        al_equal(s, "map-put") or
                                                                                        (
                                                                                            al_equal(s, "map-del") or
                                                                                            (
                                                                                                al_equal(s, "make-map") or
                                                                                                (
                                                                                                    al_equal(s, "vec-len") or
                                                                                                    (
                                                                                                        al_equal(s, "vec-ref") or
                                                                                                        (
                                                                                                            al_equal(s, "pvecp") or
                                                                                                            (
                                                                                                                al_equal(s, "pvec-empty") or
                                                                                                                (
                                                                                                                    al_equal(s, "pvec-len") or
                                                                                                                    (
                                                                                                                        al_equal(s, "pvec-ref") or
                                                                                                                        (
                                                                                                                            al_equal(s, "pvec-set") or
                                                                                                                            (
                                                                                                                                al_equal(s, "pvec-push") or
                                                                                                                                (
                                                                                                                                    al_equal(s, "i64") or
                                                                                                                                    (
                                                                                                                                        al_equal(s, "f64") or
                                                                                                                                        (
                                                                                                                                            al_equal(s, "num") or
                                                                                                                                            (
                                                                                                                                                al_equal(s, "number") or
                                                                                                                                                (
                                                                                                                                                    al_equal(s, "bool") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(s, "any") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(s, "pvec") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(s, "f64-vec") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(s, "i64-vec") or
                                                                                                                                                                    (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or al_equal(s, "u8-vec")))
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Reject template symbols that module qualification or opaque imports could rebind at expansion time.
def xaf_tmpl_sym_mod_unsafe_p(sym_2, fctx):
    if ((fctx is None) or (sym_2 is None)):
        return None
    else:
        sl = xaf_find_last_slash(sym_2, al_wrap((al_len(sym_2) - 1)))
        if ((sl > 0) and
            (not al_equal(sym_2, "/")) and
            (not al_equal(sym_2, "fx/")) and
            (not al_equal(sym_2, "f64/"))):
            return al_bool((al_sub(sym_2, 0, sl) in al_at(fctx, 6)))
        else:
            mod_locals = al_at(fctx, 4)
            imp_syms = al_at(fctx, 5)
            has_opaque = al_at(fctx, 7)
            file_topdefs = al_at(fctx, 8)
            return (
                True
                if ((not (mod_locals is None)) and (sym_2 in mod_locals))
                else (
                    True
                    if (sym_2 in imp_syms)
                    else (
                        (al_bool((not al_truthy(xaf_is_core_sym_p(sym_2)))) and al_bool((not (sym_2 in file_topdefs))))
                        if al_truthy(has_opaque)
                        else None
                    )
                )
            )

# Reject literal binders in templates or `when-let` that would shadow module-local or imported symbols.
def xaf_binder_mod_unsafe_p(v, fctx):
    if ((fctx is None) or (v is None)):
        return None
    else:
        mod_locals = al_at(fctx, 4)
        imp_syms = al_at(fctx, 5)
        has_opaque = al_at(fctx, 7)
        return (
            has_opaque
            if al_truthy(has_opaque)
            else (
                (al_bool((not (mod_locals is None))) and al_bool((v in mod_locals))) or
                al_bool((v in imp_syms))
            )
        )

# Check that all sub-patterns in a list avoid module-unsafe binder shadowing.
def xaf_pat_binders_mod_ok_items(items, fctx):
    if (items is None):
        return True
    elif al_truthy(xaf_pat_binders_mod_ok_p(xaf_item_node(head(items)), fctx)):
        return xaf_pat_binders_mod_ok_items(tail(items), fctx)
    else:
        return None

# Verify a `match` pattern binds no symbol that collides with module-local or imported names.
def xaf_pat_binders_mod_ok_p(pat_nd, fctx):
    if (fctx is None):
        return True
    else:
        k = al_at(pat_nd, 0)
        if al_eq(k, sym("atom")):
            if al_truthy(xaf_is_sym_node(pat_nd)):
                low = al_at(pat_nd, 2)
                if (al_equal(low, "_") or
                    al_equal(low, "nil") or
                    al_equal(low, "t") or
                    ((al_len(low) > 0) and al_num_eq(al_at(low, 0), 58))):
                    return True
                else:
                    return al_bool((not al_truthy(xaf_binder_mod_unsafe_p(low, fctx))))
            else:
                return True
        elif al_eq(k, sym("quote")):
            return True
        elif al_eq(k, sym("vec")):
            return xaf_pat_binders_mod_ok_items(al_at(pat_nd, 1), fctx)
        elif al_eq(k, sym("dot")):
            return (
                xaf_pat_binders_mod_ok_p(xaf_item_node(al_at(pat_nd, 2)), fctx)
                if al_truthy(xaf_pat_binders_mod_ok_items(al_at(pat_nd, 1), fctx))
                else None
            )
        elif al_eq(k, sym("list")):
            items = al_at(pat_nd, 1)
            if ((items is None) or al_equal(xaf_sym_low(xaf_item_node(head(items))), "quote")):
                return True
            else:
                return xaf_pat_binders_mod_ok_items(tail(items), fctx)
        else:
            return True

# Check that every argument item in a call is provably side-effect-free.
def xaf_expr_pure_items_p(items, bound, fctx):
    if (items is None):
        return True
    elif al_truthy(xaf_expr_pure_p(xaf_item_node(head(items)), bound, fctx)):
        return xaf_expr_pure_items_p(tail(items), bound, fctx)
    else:
        return None

# Determine if an expression is provably pure so duplicating it across repeated macro parameters preserves semantics.
def xaf_expr_pure_p(nd, bound, fctx):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return True
    elif al_eq(k, sym("quote")):
        return al_equal(al_at(nd, 1), "'")
    elif al_eq(k, sym("vec")):
        return True
    elif al_eq(k, sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return None
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if (hn is None):
                return None
            elif al_equal(hn, "quote"):
                return xaf_core_unshadowed_p("quote", bound, fctx)
            elif (al_truthy(xaf_pure_op_p(hn)) and
                al_truthy(xaf_core_unshadowed_p(hn, bound, fctx)) and
                (not al_truthy(xaf_is_user_mac_p(hn, bound)))):
                return xaf_expr_pure_items_p(tail(items), bound, fctx)
            else:
                return None
    else:
        return None

# Add all pattern-bound variables across a list of sub-patterns to the lexical bound map.
def xaf_bind_pat_vars_items(items, bound):
    if (items is None):
        return bound
    else:
        return xaf_bind_pat_vars_items(tail(items), xaf_bind_pat_vars(xaf_item_node(head(items)), bound))

# Collect variables bound by a `match` pattern into the lexical scope map.
def xaf_bind_pat_vars(pat_nd, bound):
    k = al_at(pat_nd, 0)
    if al_eq(k, sym("atom")):
        if al_truthy(xaf_is_sym_node(pat_nd)):
            low = al_at(pat_nd, 2)
            if (al_equal(low, "_") or
                al_equal(low, "nil") or
                ((al_len(low) > 0) and al_num_eq(al_at(low, 0), 58))):
                return bound
            else:
                return map_put(bound, low, True)
        else:
            return bound
    elif al_eq(k, sym("quote")):
        return bound
    elif al_eq(k, sym("vec")):
        return xaf_bind_pat_vars_items(al_at(pat_nd, 1), bound)
    elif al_eq(k, sym("dot")):
        return xaf_bind_pat_vars(xaf_item_node(al_at(pat_nd, 2)), xaf_bind_pat_vars_items(al_at(pat_nd, 1), bound))
    elif al_eq(k, sym("list")):
        items = al_at(pat_nd, 1)
        if (items is None):
            return bound
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if al_equal(hn, "quote"):
                return bound
            else:
                return xaf_bind_pat_vars_items(tail(items), bound)
    else:
        return bound

# Scope definition & macro harvesting for Tier 1 and Tier 2
# Extract the type or field name from either a plain symbol or parameterized `(Name T...)` header.
def xaf_type_hdr_name(nd):
    if al_truthy(xaf_is_sym_node(nd)):
        return al_at(nd, 2)
    elif (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
        return xaf_sym_low(xaf_item_node(head(al_at(nd, 1))))
    else:
        return None

# Resolve one generic header element to its type variable: bare `a` or constrained `(a Ord Show)`.
# Returns nil for `!`-prefixed effect variables and anything that is not a type variable.
# local
def xaf_tparam_name(pn):
    snd = (pn if al_truthy(xaf_is_sym_node(pn)) else ((lambda h: (h if al_truthy(xaf_is_sym_node(h)) else None))(xaf_item_node(head(al_at(pn, 1)))) if (al_eq(al_at(pn, 0), sym("list")) and pairp(al_at(pn, 1))) else None))
    if (snd is None):
        return None
    else:
        s = al_at(snd, 2)
        if ((al_len(s) > 0) and (not al_num_eq(al_at(s, 0), 33))):
            return s
        else:
            return None

# Collect value type parameter names from a header list, skipping `!`-prefixed effect variables.
def xaf_bind_tparams_map(pitems, bmap):
    if (pitems is None):
        return bmap
    else:
        nm = xaf_tparam_name(xaf_item_node(head(pitems)))
        if (nm is None):
            return xaf_bind_tparams_map(tail(pitems), bmap)
        else:
            return xaf_bind_tparams_map(tail(pitems), map_put(bmap, nm, True))

# Collect generic value type parameter names from a parameterized `def`/`struct`/`data` header (excluding `!e` effect vars).
def xaf_type_hdr_tparams(nd):
    if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1)) and pairp(tail(al_at(nd, 1)))):
        return xaf_bind_tparams_map(tail(al_at(nd, 1)), {})
    else:
        return {}

# Recognize built-in, `!Type`, compound, or type-parameter annotations in struct field specs.
def xaf_is_builtin_type_node_p(nd, tparams):
    if al_eq(al_at(nd, 0), sym("list")):
        return True
    elif al_truthy(xaf_is_sym_node(nd)):
        s = al_at(nd, 2)
        return (
            al_bool((s in tparams)) or
            (
                (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33))) or
                (
                    al_equal(s, "int") or
                    (
                        al_equal(s, "i64") or
                        (
                            al_equal(s, "f64") or
                            (
                                al_equal(s, "num") or
                                (
                                    al_equal(s, "number") or
                                    (
                                        al_equal(s, "str") or
                                        (
                                            al_equal(s, "string") or
                                            (
                                                al_equal(s, "bool") or
                                                (
                                                    al_equal(s, "any") or
                                                    (
                                                        al_equal(s, "list") or
                                                        (
                                                            al_equal(s, "vec") or
                                                            (
                                                                al_equal(s, "pvec") or
                                                                (
                                                                    al_equal(s, "map") or
                                                                    (
                                                                        al_equal(s, "pair") or
                                                                        (
                                                                            al_equal(s, "tuple") or
                                                                            (
                                                                                al_equal(s, "future") or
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
                                                                                                        al_equal(s, "bytes") or
                                                                                                        (
                                                                                                            al_equal(s, "chan") or
                                                                                                            (al_equal(s, "pid") or (al_equal(s, "symbol") or (al_equal(s, "sym") or al_equal(s, "fn"))))
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    else:
        return None

# Register generated `struct-field` accessor and `struct-with-field` updater names in topdefs.
def xaf_add_struct_field(sname, fn, topdefs):
    if (fn is None):
        return topdefs
    else:
        return map_put(map_put(topdefs, (sname + "-" + fn), True), (sname + "-with-" + fn), True)

# Register field accessors/updaters for every field spec in a `struct` definition.
def xaf_add_struct_topdefs(sname, fields, topdefs):
    if (fields is None):
        return topdefs
    else:
        fnd = xaf_item_node(head(fields))
        fn = xaf_type_hdr_name(fnd)
        return xaf_add_struct_topdefs(sname, tail(fields), xaf_add_struct_field(sname, fn, topdefs))

# Register constructor, predicate, and field helpers generated by a `struct`/`defstruct` form.
def xaf_add_struct_form_defs(sn, hdr_nd, r2, topdefs):
    t1 = map_put(map_put(map_put(topdefs, sn, True), ("make-" + sn), True), (sn + "-p"), True)
    if (r2 is None):
        return t1
    elif ((tail(r2) is None) and al_eq(al_at(xaf_item_node(head(r2)), 0), sym("list"))):
        f0its = al_at(xaf_item_node(head(r2)), 1)
        if (f0its is None):
            return t1
        elif al_eq(al_at(xaf_item_node(head(f0its)), 0), sym("list")):
            return xaf_add_struct_topdefs(sn, f0its, t1)
        elif (not al_num_eq(xaf_list_len(f0its), 2)):
            return xaf_add_struct_topdefs(sn, f0its, t1)
        else:
            tparams = xaf_type_hdr_tparams(hdr_nd)
            a0 = xaf_sym_low(xaf_item_node(head(f0its)))
            b_nd = xaf_item_node(head(tail(f0its)))
            t2 = xaf_add_struct_field(sn, a0, t1)
            if al_truthy(xaf_is_builtin_type_node_p(b_nd, tparams)):
                return t2
            else:
                return xaf_add_struct_field(sn, xaf_sym_low(b_nd), t2)
    else:
        return xaf_add_struct_topdefs(sn, r2, t1)

# Register field accessor names generated for an ADT variant's payload fields.
def xaf_add_data_var_fields(vname, fspecs, topdefs):
    if (fspecs is None):
        return topdefs
    else:
        fnd = xaf_item_node(head(fspecs))
        fn = xaf_type_hdr_name(fnd)
        return xaf_add_data_var_fields(vname, tail(fspecs), (topdefs if (fn is None) else map_put(topdefs, (vname + "-" + fn), True)))

# Register constructors, predicates, and field accessors for every variant of a `data` definition.
def xaf_add_data_topdefs(vars, topdefs):
    if (vars is None):
        return topdefs
    else:
        vnd = xaf_item_node(head(vars))
        vn = xaf_type_hdr_name(vnd)
        if (vn is None):
            return xaf_add_data_topdefs(tail(vars), topdefs)
        else:
            t1 = map_put(map_put(topdefs, vn, True), (vn + "-p"), True)
            t2 = (
                xaf_add_data_var_fields(vn, tail(al_at(vnd, 1)), t1)
                if (al_eq(al_at(vnd, 0), sym("list")) and pairp(tail(al_at(vnd, 1))))
                else t1
            )
            return xaf_add_data_topdefs(tail(vars), t2)

# Harvest all top-level/module value definitions and macro occurrence counts for shadowing checks.
def xaf_collect_scope_defs(items, topdefs, mcnts):
    if (items is None):
        return (topdefs, mcnts)
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "defmacro") and pairp(tail(xs))):
                mn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if (mn is None):
                    return xaf_collect_scope_defs(tail(items), topdefs, mcnts)
                else:
                    return xaf_collect_scope_defs(tail(items), topdefs, map_put(mcnts, mn, al_wrap((al_map_get_or(mcnts, mn, 0) + 1))))
            elif (al_truthy(xaf_defun_head_p(hn)) and pairp(tail(xs))):
                fn = xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
                return xaf_collect_scope_defs(tail(items), (topdefs if (fn is None) else map_put(topdefs, fn, True)), mcnts)
            elif (al_equal(hn, "defvar") and pairp(tail(xs))):
                fn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                return xaf_collect_scope_defs(tail(items), (topdefs if (fn is None) else map_put(topdefs, fn, True)), mcnts)
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and pairp(tail(xs))):
                hdr_nd = xaf_item_node(head(tail(xs)))
                sn = xaf_type_hdr_name(hdr_nd)
                t2 = (topdefs if (sn is None) else xaf_add_struct_form_defs(sn, hdr_nd, tail(tail(xs)), topdefs))
                return xaf_collect_scope_defs(tail(items), t2, mcnts)
            elif (al_equal(hn, "data") and pairp(tail(xs))):
                dn = xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
                t1 = (topdefs if (dn is None) else map_put(map_put(topdefs, dn, True), (dn + "-p"), True))
                t2 = xaf_add_data_topdefs(tail(tail(xs)), t1)
                return xaf_collect_scope_defs(tail(items), t2, mcnts)
            elif (al_equal(hn, "type") and pairp(tail(xs))):
                tn = xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
                return xaf_collect_scope_defs(tail(items), (topdefs if (tn is None) else map_put(topdefs, tn, True)), mcnts)
            else:
                return xaf_collect_scope_defs(tail(items), topdefs, mcnts)
        else:
            return xaf_collect_scope_defs(tail(items), topdefs, mcnts)

# Insert a list of string keys into a HAMT map with value `t`.
def xaf_put_str_list(ks: XafStrList, m: XafStrSet) -> XafStrSet:
    if (ks is None):
        return m
    else:
        return xaf_put_str_list(tail(ks), map_put(m, head(ks), True))

# Return the canonical list of macro names exported by standard `lib/macros.aln`.
def xaf_macros_exports_list() -> XafStrList:
    return [
        "when",
        "unless",
        "if-let",
        "when-let",
        "->",
        "doto",
        "let-ok",
        "cond-let",
        "some->",
        "as->",
        "cond->",
        "and-let*",
        "let-result",
        "let-some",
        "newtype",
        "do-with"
    ]

# Validate a module alias or `:only` symbol name (non-keyword, non-cap, unqualified).
def xaf_valid_alias_sym_p(low):
    return (
        al_bool((not (low is None))) and
        (
            al_bool((al_len(low) > 0)) and
            (
                al_bool((not al_num_eq(al_at(low, 0), 58))) and
                (al_bool((not al_num_eq(al_at(low, 0), 33))) and al_bool((bytes_find_byte(low, 0, 47) < 0)))
            )
        )
    )

# Parse the symbol list following `:only` in an `(import ...)` form.
def xaf_parse_only_syms(items, acc, ks):
    if (items is None):
        return (True, acc, reverse(ks))
    else:
        s = xaf_sym_low(xaf_item_node(head(items)))
        if ((not (s is None)) and al_truthy(xaf_valid_alias_sym_p(s))):
            return xaf_parse_only_syms(tail(items), map_put(acc, s, True), cons(s, ks))
        else:
            return (None, None, None)

# Parse `:as` and `:only` options on an `(import ...)` form, failing closed on unknown options.
def xaf_parse_macros_imp_opts(opts, alias, onlymap, onlykeys, has_only):
    if (opts is None):
        return (True, alias, onlymap, onlykeys, has_only)
    else:
        kw = xaf_sym_low(xaf_item_node(head(opts)))
        if al_equal(kw, ":as"):
            if ((not (alias is None)) or (tail(opts) is None)):
                return (None, None, None, None, None)
            else:
                al = xaf_sym_low(xaf_item_node(head(tail(opts))))
                if (not al_truthy(xaf_valid_alias_sym_p(al))):
                    return (None, None, None, None, None)
                else:
                    return xaf_parse_macros_imp_opts(tail(tail(opts)), al, onlymap, onlykeys, has_only)
        elif al_equal(kw, ":only"):
            if (al_truthy(has_only) or (tail(opts) is None)):
                return (None, None, None, None, None)
            else:
                ond = xaf_item_node(head(tail(opts)))
                if (not al_eq(al_at(ond, 0), sym("list"))):
                    return (None, None, None, None, None)
                else:
                    ok, om, oks = xaf_parse_only_syms(al_at(ond, 1), {}, None)
                    if (ok is None):
                        return (None, None, None, None, None)
                    else:
                        return xaf_parse_macros_imp_opts(tail(tail(opts)), alias, om, oks, True)
        else:
            return (None, None, None, None, None)

# Extract the `:as` alias symbol from an import option list, if present.
def xaf_find_imp_alias(opts):
    if (opts is None):
        return None
    else:
        kw = xaf_sym_low(xaf_item_node(head(opts)))
        if (al_equal(kw, ":as") and pairp(tail(opts))):
            return xaf_sym_low(xaf_item_node(head(tail(opts))))
        else:
            return xaf_find_imp_alias(tail(opts))

# Detect module alias collisions across imports so Tier 1 folding never emits an ambiguous prefix.
def xaf_collect_alias_conflicts(items, mmods, amap):
    if (items is None):
        return amap
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "import") and pairp(tail(xs))):
                modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
                if (modn is None):
                    return xaf_collect_alias_conflicts(tail(items), mmods, amap)
                else:
                    al0 = xaf_find_imp_alias(tail(tail(xs)))
                    al = (modn if (al0 is None) else al0)
                    prev = amap.get(al)
                    val = ("__conflict__" if ((al in mmods) and (not al_equal(al, modn))) else ("__conflict__" if ((not (prev is None)) and (not al_equal(prev, modn))) else modn))
                    return xaf_collect_alias_conflicts(tail(items), mmods, map_put(amap, al, val))
            else:
                return xaf_collect_alias_conflicts(tail(items), mmods, amap)
        else:
            return xaf_collect_alias_conflicts(tail(items), mmods, amap)

# Activate a Tier 1 macro (`when`/`unless`/`when-let`/`if-let`) in the fold table unless shadowed or filtered.
def xaf_t1_put_if_allowed(t1_map: XafStrMap, cname: str, pfx: str, onlymap, has_only, imp_syms: XafStrSet, alias) -> XafStrMap:
    if ((cname in t1_map) or
        ((alias is None) and (cname in imp_syms)) or
        (al_truthy(has_only) and (onlymap.get(cname) is None))):
        return t1_map
    else:
        return map_put(t1_map, cname, (pfx + cname))

# Update the fold context in source order upon encountering an `(import ...)` form.
def xaf_apply_import_to_fctx(nd, fctx, mmods, mod_exports, aconf):
    if ((fctx is None) or (not al_eq(al_at(nd, 0), sym("list")))):
        return fctx
    else:
        xs = al_at(nd, 1)
        if ((xs is None) or
            (tail(xs) is None) or
            (not al_equal(xaf_sym_low(xaf_item_node(head(xs))), "import"))):
            return fctx
        else:
            t1_map = al_at(fctx, 0)
            t2_list = al_at(fctx, 1)
            topdefs = al_at(fctx, 2)
            mcnts = al_at(fctx, 3)
            mod_locals = al_at(fctx, 4)
            imp_syms = al_at(fctx, 5)
            imp_aliases = al_at(fctx, 6)
            has_opaque = al_at(fctx, 7)
            file_topdefs = al_at(fctx, 8)
            modn = xaf_sym_low(xaf_item_node(head(tail(xs))))
            if (modn is None):
                return [t1_map, t2_list, topdefs, mcnts, mod_locals, imp_syms, imp_aliases, True, file_topdefs]
            else:
                ok, alias, onlymap, onlykeys, has_only = xaf_parse_macros_imp_opts(tail(tail(xs)), None, None, None, None)
                if (ok is None):
                    al0 = xaf_find_imp_alias(tail(tail(xs)))
                    aliases2 = (imp_aliases if (al0 is None) else map_put(imp_aliases, al0, True))
                    return [t1_map, t2_list, topdefs, mcnts, mod_locals, imp_syms, aliases2, True, file_topdefs]
                else:
                    aliases2 = (imp_aliases if (alias is None) else map_put(imp_aliases, alias, True))
                    is_local_mod = al_bool((modn in mod_exports))
                    is_std_macros = (
                        al_equal(modn, "macros") and
                        (al_bool((not ("macros" in mmods))) and al_bool((not al_truthy(is_local_mod))))
                    )
                    t1_new = (
                        (
                            lambda pfx:
                                (
                                    lambda m1:
                                        (
                                            lambda m2:
                                                (
                                                    lambda m3:
                                                        (lambda m4: m4)(xaf_t1_put_if_allowed(m3, "if-let", pfx, onlymap, has_only, imp_syms, alias))
                                                )(xaf_t1_put_if_allowed(m2, "when-let", pfx, onlymap, has_only, imp_syms, alias))
                                        )(xaf_t1_put_if_allowed(m1, "unless", pfx, onlymap, has_only, imp_syms, alias))
                                )(xaf_t1_put_if_allowed(t1_map, "when", pfx, onlymap, has_only, imp_syms, alias))
                        )(("" if (alias is None) else (alias + "/")))
                        if (al_truthy(is_std_macros) and ((alias is None) or al_equal(aconf.get(alias), "macros")))
                        else t1_map
                    )
                    if (not (alias is None)):
                        return [t1_new, t2_list, topdefs, mcnts, mod_locals, imp_syms, aliases2, has_opaque, file_topdefs]
                    elif al_truthy(has_only):
                        return [
                            t1_new,
                            t2_list,
                            topdefs,
                            mcnts,
                            mod_locals,
                            xaf_put_str_list(onlykeys, imp_syms),
                            aliases2,
                            has_opaque,
                            file_topdefs
                        ]
                    elif al_truthy(is_local_mod):
                        return [
                            t1_new,
                            t2_list,
                            topdefs,
                            mcnts,
                            mod_locals,
                            xaf_put_str_list(mod_exports.get(modn), imp_syms),
                            aliases2,
                            has_opaque,
                            file_topdefs
                        ]
                    elif al_truthy(is_std_macros):
                        return [
                            t1_new,
                            t2_list,
                            topdefs,
                            mcnts,
                            mod_locals,
                            xaf_put_str_list(xaf_macros_exports_list(), imp_syms),
                            aliases2,
                            has_opaque,
                            file_topdefs
                        ]
                    else:
                        return [t1_new, t2_list, topdefs, mcnts, mod_locals, imp_syms, aliases2, True, file_topdefs]

# Check whether a head symbol matches any currently active Tier 1 macro name (bare or aliased).
def xaf_t1_uses_name_p(t1_map: XafStrMap, nm: str) -> bool:
    return (
        al_equal(t1_map.get("when"), nm) or
        (
            al_equal(t1_map.get("unless"), nm) or
            (al_equal(t1_map.get("when-let"), nm) or al_equal(t1_map.get("if-let"), nm))
        )
    )

# Test whether a list head is an active Tier 1 macro in the current lexical scope.
def xaf_is_t1_active_head_p(hn, bound):
    fctx = bound.get("__xaf_fold_ctx__")
    if ((fctx is None) or (hn is None)):
        return None
    else:
        return xaf_t1_uses_name_p(al_at(fctx, 0), hn)

# Resolve the emitted name for a Tier 1 macro if imported and unshadowed in the current scope.
def xaf_t1_target(cname, bound, fctx):
    target = (al_at(fctx, 0)).get(cname)
    if (target is None):
        return None
    elif al_truthy(xaf_core_unshadowed_p(target, bound, fctx)):
        return target
    else:
        return None

# Tier 2 harvesting: validate pure quasiquote template macros
# Check string membership in a list (used for gensym scope tracking).
def xaf_list_mem_str(xs: XafStrList, s: str) -> bool:
    return xaf_any_p(xs, (lambda x: al_equal(x, s)))

# Reject special forms, contracts, and proof directives as Tier 2 foldable macro names.
def xaf_t2_reserved_name_p(nm):
    return al_or(
        xaf_thread_bad_head_p(nm),
        lambda: (
            al_equal(nm, "requires") or
            (
                al_equal(nm, "ensures") or
                (
                    al_equal(nm, "decreases") or
                    (
                        al_equal(nm, "invariant") or
                        (
                            al_equal(nm, "law") or
                            (
                                al_equal(nm, "bidi-law") or
                                (al_equal(nm, "verify-theorem") or (al_equal(nm, "nil") or al_equal(nm, "t")))
                            )
                        )
                    )
                )
            )
        )
    )

# Validate a Tier 2 macro's parameter list (unique plain binders, no `&rest` or `#` suffix).
def xaf_t2_parse_params(pitems, seen, acc):
    if (pitems is None):
        if (acc is None):
            return (None, None, None)
        else:
            return (True, reverse(acc), seen)
    else:
        pnd = xaf_item_node(head(pitems))
        if (not al_truthy(xaf_is_sym_node(pnd))):
            return (None, None, None)
        else:
            low = al_at(pnd, 2)
            if ((not al_truthy(xaf_valid_macro_binder_p(low))) or
                al_truthy(xaf_has_trailing_hash_p(low)) or
                (low in seen)):
                return (None, None, None)
            else:
                return xaf_t2_parse_params(tail(pitems), map_put(seen, low, True), cons(low, acc))

# Check that all items inside a quoted list literal in a template contain no unquotes or `#` symbols.
def xaf_t2_quote_literal_ok_items(items: list[list[Any]]) -> bool:
    return xaf_all_p(items, (lambda it: xaf_t2_quote_literal_ok_p(xaf_item_node(it))))

# Verify a quoted datum inside a Tier 2 template is a pure constant without unquotes or gensym suffixes.
def xaf_t2_quote_literal_ok_p(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return al_bool((not al_truthy(xaf_has_trailing_hash_node_p(nd))))
    elif al_eq(k, sym("quote")):
        return (
            xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(nd, 2)))
            if al_equal(al_at(nd, 1), "'")
            else None
        )
    elif al_eq(k, sym("list")):
        return (
            (
                (xaf_t2_quote_literal_ok_items(al_at(nd, 1)) if (xaf_unq_inner(nd) is None) else None)
                if (not al_truthy(xaf_is_any_qq_p(nd)))
                else None
            )
            if (not al_truthy(xaf_is_unq_splice_p(nd)))
            else None
        )
    else:
        return None

# Validate `let`/`let*` bindings in a Tier 2 template, tracking in-scope auto-gensyms and module safety.
def xaf_t2_validate_let_bnds(bitems, pset, gs_scope, seq_p, used, seen_lhs, new_gs, fctx):
    if (bitems is None):
        return (True, used, (gs_scope if al_truthy(seq_p) else xaf_append(new_gs, gs_scope)))
    else:
        bnd = xaf_item_node(head(bitems))
        if ((not al_eq(al_at(bnd, 0), sym("list"))) or (not al_num_eq(xaf_list_len(al_at(bnd, 1)), 2))):
            return (None, None, None)
        else:
            lhs = xaf_item_node(head(al_at(bnd, 1)))
            rhs = xaf_item_node(head(tail(al_at(bnd, 1))))
            ok1, u1 = xaf_t2_validate_tmpl(rhs, pset, gs_scope, used, fctx)
            if (ok1 is None):
                return (None, None, None)
            elif al_truthy(xaf_is_gs_node_p(lhs)):
                gs = al_at(lhs, 2)
                if (al_truthy(xaf_list_mem_str(gs_scope, gs)) or al_truthy(xaf_list_mem_str(seen_lhs, gs))):
                    return (None, None, None)
                else:
                    return xaf_t2_validate_let_bnds(tail(bitems), pset, (cons(gs, gs_scope) if al_truthy(seq_p) else gs_scope), seq_p, u1, cons(gs, seen_lhs), cons(gs, new_gs), fctx)
            else:
                ok2, u2 = xaf_t2_validate_binder_node(lhs, pset, gs_scope, u1, fctx)
                if (ok2 is None):
                    return (None, None, None)
                else:
                    return xaf_t2_validate_let_bnds(tail(bitems), pset, gs_scope, seq_p, u2, seen_lhs, new_gs, fctx)

# Verify that a list of CST items inside a Tier-2 static type position is static and module-safe.
def xaf_t2_static_type_items_ok_p(items, fctx):
    if (items is None):
        return True
    elif al_truthy(xaf_t2_static_type_ok_p(xaf_item_node(head(items)), fctx)):
        return xaf_t2_static_type_items_ok_p(tail(items), fctx)
    else:
        return None

# Verify that a Tier-2 template static type CST node (lambda return type or typed binder annotation)
# is purely static (no `,`, `,@`, `` ` ``, `'`, `(quote ...)`, or `x#`) and has no module-unsafe symbols.
def xaf_t2_static_type_ok_p(nd, fctx):
    if (not (xaf_unq_inner(nd) is None)):
        return None
    elif al_truthy(xaf_is_unq_splice_p(nd)):
        return None
    elif al_truthy(xaf_is_any_qq_p(nd)):
        return None
    elif al_truthy(xaf_has_trailing_hash_node_p(nd)):
        return None
    elif al_eq(al_at(nd, 0), sym("quote")):
        return None
    elif al_eq(al_at(nd, 0), sym("atom")):
        if al_truthy(xaf_is_sym_node(nd)):
            return al_bool((not al_truthy(xaf_tmpl_sym_mod_unsafe_p(al_at(nd, 2), fctx))))
        else:
            return True
    elif al_eq(al_at(nd, 0), sym("list")):
        if al_equal(xaf_list_head_low(nd), "quote"):
            return None
        else:
            return xaf_t2_static_type_items_ok_p(al_at(nd, 1), fctx)
    elif al_eq(al_at(nd, 0), sym("vec")):
        return xaf_t2_static_type_items_ok_p(al_at(nd, 1), fctx)
    elif al_eq(al_at(nd, 0), sym("dot")):
        return (
            xaf_t2_static_type_ok_p(xaf_item_node(al_at(nd, 2)), fctx)
            if al_truthy(xaf_t2_static_type_items_ok_p(al_at(nd, 1), fctx))
            else None
        )
    else:
        return None

# Validate a non-gensym, non-&rest Tier-2 binder (unquoted param, plain sym, or typed `(var Type)` with static type).
# local
def xaf_t2_validate_binder_node(nd, pset, gs_scope, used, fctx):
    if (not (xaf_unq_inner(nd) is None)):
        return xaf_t2_validate_tmpl(nd, pset, gs_scope, used, fctx)
    elif al_truthy(xaf_is_sym_node(nd)):
        bnm = al_at(nd, 2)
        if (al_truthy(xaf_valid_macro_binder_p(bnm)) and
            (not al_truthy(xaf_has_trailing_hash_p(bnm))) and
            (not al_truthy(xaf_binder_mod_unsafe_p(bnm, fctx))) and
            (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(bnm, fctx)))):
            return (True, used)
        else:
            return (None, None)
    elif (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1)) and pairp(tail(al_at(nd, 1)))):
        v0 = xaf_item_node(head(al_at(nd, 1)))
        if (not al_truthy(xaf_is_sym_node(v0))):
            return (None, None)
        else:
            bnm = al_at(v0, 2)
            if (al_truthy(xaf_valid_macro_binder_p(bnm)) and
                (not al_truthy(xaf_has_trailing_hash_p(bnm))) and
                (not al_truthy(xaf_binder_mod_unsafe_p(bnm, fctx))) and
                (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(bnm, fctx))) and
                al_truthy(xaf_t2_static_type_items_ok_p(tail(al_at(nd, 1)), fctx))):
                return (True, used)
            else:
                return (None, None)
    else:
        return (None, None)

# Validate `lambda`/`bind` parameter lists in a Tier 2 template for unique gensyms, static typed binders, and trailing `&rest`.
def xaf_t2_validate_sym_binders(vitems, pset, gs_scope, used, seen_lhs, new_gs, fctx, allow_rest):
    if (vitems is None):
        return (True, used, xaf_append(new_gs, gs_scope))
    else:
        vnd = xaf_item_node(head(vitems))
        if (al_truthy(xaf_is_sym_node(vnd)) and al_equal(al_at(vnd, 2), "&rest")):
            if (al_truthy(allow_rest) and pairp(tail(vitems)) and (tail(tail(vitems)) is None)):
                return xaf_t2_validate_sym_binders(tail(vitems), pset, gs_scope, used, seen_lhs, new_gs, fctx, None)
            else:
                return (None, None, None)
        elif al_truthy(xaf_is_gs_node_p(vnd)):
            gs = al_at(vnd, 2)
            if (al_truthy(xaf_list_mem_str(gs_scope, gs)) or al_truthy(xaf_list_mem_str(seen_lhs, gs))):
                return (None, None, None)
            else:
                return xaf_t2_validate_sym_binders(tail(vitems), pset, gs_scope, used, cons(gs, seen_lhs), cons(gs, new_gs), fctx, allow_rest)
        else:
            ok1, u1 = xaf_t2_validate_binder_node(vnd, pset, gs_scope, used, fctx)
            if (ok1 is None):
                return (None, None, None)
            else:
                return xaf_t2_validate_sym_binders(tail(vitems), pset, gs_scope, u1, seen_lhs, new_gs, fctx, allow_rest)

# Validate `case` clauses in a Tier 2 template, allowing constant tags or unquoted parameter tags.
def xaf_t2_validate_case_cls(cls, pset, gs_scope, used, fctx):
    if (cls is None):
        return (True, used)
    else:
        cnd = xaf_item_node(head(cls))
        if ((not al_eq(al_at(cnd, 0), sym("list"))) or (al_at(cnd, 1) is None)):
            return (None, None)
        else:
            tag = xaf_item_node(head(al_at(cnd, 1)))
            body = tail(al_at(cnd, 1))
            if (not (xaf_unq_inner(tag) is None)):
                okt, ut = xaf_t2_validate_tmpl(tag, pset, gs_scope, used, fctx)
                if (okt is None):
                    return (None, None)
                else:
                    okb, ub = xaf_t2_validate_items(body, pset, gs_scope, ut, fctx)
                    if (okb is None):
                        return (None, None)
                    else:
                        return xaf_t2_validate_case_cls(tail(cls), pset, gs_scope, ub, fctx)
            elif (not al_truthy(xaf_t2_quote_literal_ok_p(tag))):
                return (None, None)
            else:
                okb, ub = xaf_t2_validate_items(body, pset, gs_scope, used, fctx)
                if (okb is None):
                    return (None, None)
                else:
                    return xaf_t2_validate_case_cls(tail(cls), pset, gs_scope, ub, fctx)

# Validate `match`/`recv-match` clauses in a Tier 2 template, checking pattern binder safety.
def xaf_t2_validate_match_cls(cls, pset, gs_scope, used, fctx, is_recv):
    if (cls is None):
        return (True, used)
    else:
        cnd = xaf_item_node(head(cls))
        if ((not al_eq(al_at(cnd, 0), sym("list"))) or
            (al_at(cnd, 1) is None) or
            (tail(al_at(cnd, 1)) is None)):
            return (None, None)
        else:
            pat = xaf_item_node(head(al_at(cnd, 1)))
            rest = tail(al_at(cnd, 1))
            is_after = (
                (
                    al_eq(al_at(pat, 0), sym("list")) and
                    (pairp(al_at(pat, 1)) and al_equal(xaf_sym_low(xaf_item_node(head(al_at(pat, 1)))), ":after"))
                )
                if al_truthy(is_recv)
                else None
            )
            if ((not al_truthy(is_after)) and (not al_truthy(xaf_pat_binders_mod_ok_p(pat, fctx)))):
                return (None, None)
            else:
                okp, up = xaf_t2_validate_tmpl(pat, pset, gs_scope, used, fctx)
                if (okp is None):
                    return (None, None)
                else:
                    okb, ub = xaf_t2_validate_items(rest, pset, gs_scope, up, fctx)
                    if (okb is None):
                        return (None, None)
                    else:
                        return xaf_t2_validate_match_cls(tail(cls), pset, gs_scope, ub, fctx, is_recv)

# Validate every item in a Tier 2 template list and accumulate which macro parameters are referenced.
def xaf_t2_validate_items(items, pset, gs_scope, used, fctx):
    if (items is None):
        return (True, used)
    else:
        ok1, u1 = xaf_t2_validate_tmpl(xaf_item_node(head(items)), pset, gs_scope, used, fctx)
        if (ok1 is None):
            return (None, None)
        else:
            return xaf_t2_validate_items(tail(items), pset, gs_scope, u1, fctx)

# Certify that a quasiquoted `defmacro` body is a pure, hygienic Tier 2 template safe for anti-unification.
def xaf_t2_validate_tmpl(nd, pset, gs_scope, used, fctx):
    if (al_truthy(xaf_is_unq_splice_p(nd)) or al_truthy(xaf_is_any_qq_p(nd))):
        return (None, None)
    elif (not (xaf_unq_inner(nd) is None)):
        u = xaf_unq_inner(nd)
        if (al_truthy(xaf_is_sym_node(u)) and (al_at(u, 2) in pset)):
            return (True, map_put(used, al_at(u, 2), True))
        else:
            return (None, None)
    else:
        k = al_at(nd, 0)
        if al_eq(k, sym("atom")):
            if al_truthy(xaf_is_gs_node_p(nd)):
                if al_truthy(xaf_list_mem_str(gs_scope, al_at(nd, 2))):
                    return (True, used)
                else:
                    return (None, None)
            elif al_truthy(xaf_has_trailing_hash_node_p(nd)):
                return (None, None)
            elif (al_truthy(xaf_is_sym_node(nd)) and al_truthy(xaf_tmpl_sym_mod_unsafe_p(al_at(nd, 2), fctx))):
                return (None, None)
            else:
                return (True, used)
        elif al_eq(k, sym("quote")):
            if (al_equal(al_at(nd, 1), "'") and
                al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(nd, 2))))):
                return (True, used)
            else:
                return (None, None)
        elif al_eq(k, sym("list")):
            items = al_at(nd, 1)
            if (items is None):
                return (True, used)
            else:
                hd = xaf_item_node(head(items))
                hn = xaf_sym_low(hd)
                if al_equal(hn, "quote"):
                    if (al_num_eq(xaf_list_len(items), 2) and
                        al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(items)))))):
                        return (True, used)
                    else:
                        return (None, None)
                elif ((al_equal(hn, "let") or
                        al_equal(hn, "let*") or
                        (al_equal(hn, "par-let") and
                            (xaf_list_len(items) >= 3) and
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list")) and
                            al_truthy(xaf_all_bnds_valid_p(al_at(xaf_item_node(head(tail(items))), 1))))) and
                    (xaf_list_len(items) >= 3) and
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                    okb, ub, gs2 = xaf_t2_validate_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), pset, gs_scope, al_equal(hn, "let*"), used, None, None, fctx)
                    if (okb is None):
                        return (None, None)
                    else:
                        return xaf_t2_validate_items(tail(tail(items)), pset, gs2, ub, fctx)
                elif (al_equal(hn, "lambda") and
                    (xaf_list_len(items) >= 3) and
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                    okp, up, gs2 = xaf_t2_validate_sym_binders(al_at(xaf_item_node(head(tail(items))), 1), pset, gs_scope, used, None, None, fctx, True)
                    if (okp is None):
                        return (None, None)
                    else:
                        lhdr, lbody = xaf_skip_lambda_header(tail(tail(items)))
                        if (not al_truthy(xaf_t2_static_type_items_ok_p(lhdr, fctx))):
                            return (None, None)
                        else:
                            return xaf_t2_validate_items(lbody, pset, gs2, up, fctx)
                elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                    (xaf_list_len(items) >= 4) and
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                    okpr, upr = xaf_t2_validate_tmpl(xaf_item_node(nth(2, items)), pset, gs_scope, used, fctx)
                    if (okpr is None):
                        return (None, None)
                    else:
                        okv, uv, gs2 = xaf_t2_validate_sym_binders(al_at(xaf_item_node(head(tail(items))), 1), pset, gs_scope, upr, None, None, fctx, None)
                        if (okv is None):
                            return (None, None)
                        else:
                            return xaf_t2_validate_items(tail(tail(tail(items))), pset, gs2, uv, fctx)
                elif (al_equal(hn, "case") and (xaf_list_len(items) >= 2)):
                    okk, uk = xaf_t2_validate_tmpl(xaf_item_node(head(tail(items))), pset, gs_scope, used, fctx)
                    if (okk is None):
                        return (None, None)
                    else:
                        return xaf_t2_validate_case_cls(tail(tail(items)), pset, gs_scope, uk, fctx)
                elif (al_equal(hn, "match") and (xaf_list_len(items) >= 2)):
                    oks, us = xaf_t2_validate_tmpl(xaf_item_node(head(tail(items))), pset, gs_scope, used, fctx)
                    if (oks is None):
                        return (None, None)
                    else:
                        return xaf_t2_validate_match_cls(tail(tail(items)), pset, gs_scope, us, fctx, None)
                elif al_equal(hn, "recv-match"):
                    return xaf_t2_validate_match_cls(tail(items), pset, gs_scope, used, fctx, True)
                else:
                    return xaf_t2_validate_items(items, pset, gs_scope, used, fctx)
        else:
            return (None, None)

# Ensure every declared Tier 2 macro parameter appears at least once in its template.
def xaf_t2_all_params_used_p(params, used):
    if (params is None):
        return True
    elif (head(params) in used):
        return xaf_t2_all_params_used_p(tail(params), used)
    else:
        return None

# Recognize a bare type-variable symbol valid in a parameterized `impl` constraint list
# (plain non-builtin, non-keyword, non-`!`, unqualified identifier).
# local
def xaf_impl_tyvar_sym_p(nd: list[Any]) -> bool:
    return (
        (
            lambda s:
                (
                    al_bool((al_len(s) > 0)) and
                    (
                        al_bool((not al_num_eq(al_at(s, 0), 58))) and
                        (
                            al_bool((not al_num_eq(al_at(s, 0), 33))) and
                            (
                                al_bool((bytes_find_byte(s, 0, 47) < 0)) and
                                al_bool((not al_truthy(xaf_is_builtin_type_name_p(s))))
                            )
                        )
                    )
                )
        )(al_at(nd, 2))
        if al_truthy(xaf_is_sym_node(nd))
        else None
    )

# Recognize a trait name symbol inside a `(tyvar Trait ...)` constraint clause.
# local
def xaf_impl_trait_sym_p(nd: list[Any]) -> bool:
    return (
        (
            lambda s:
                (
                    al_bool((al_len(s) > 0)) and
                    (al_bool((not al_num_eq(al_at(s, 0), 58))) and al_bool((not al_num_eq(al_at(s, 0), 33))))
                )
        )(al_at(nd, 2))
        if al_truthy(xaf_is_sym_node(nd))
        else None
    )

# Check whether one element of an `impl` constraint list is `(tyvar Trait ...)`, a bare tyvar, or an `!e` effect var.
# local
def xaf_impl_cons_elem_p(it: list[Any]) -> bool:
    nd = xaf_item_node(it)
    if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
        xs = al_at(nd, 1)
        return (
            xaf_all_p(tail(xs), (lambda t_it: xaf_impl_trait_sym_p(xaf_item_node(t_it))))
            if al_truthy(xaf_impl_tyvar_sym_p(xaf_item_node(head(xs))))
            else None
        )
    elif al_truthy(xaf_impl_tyvar_sym_p(nd)):
        return True
    elif al_truthy(xaf_is_sym_node(nd)):
        s = al_at(nd, 2)
        return (
            al_bool((al_len(s) > 1)) and
            (al_bool(al_num_eq(al_at(s, 0), 33)) and al_bool((not al_truthy(xaf_cap_sym_p(s)))))
        )
    else:
        return None

# Recognize the leading constraint list `((a Ord) ...)` (or single bare tyvar `(a)`) of a parameterized `impl`,
# distinguishing it from concrete `(Trait Type ...)` headers even when the first body form is a macro call.
# local
def xaf_impl_cons_shape_p(nd: list[Any]) -> bool:
    return (
        (
            (
                lambda xs:
                    (
                        lambda x0:
                            (
                                xaf_all_p(xs, (lambda it: xaf_impl_cons_elem_p(it)))
                                if (al_eq(al_at(x0, 0), sym("list")) or (tail(xs) is None))
                                else None
                            )
                    )(xaf_item_node(head(xs)))
            )(al_at(nd, 1))
            if pairp(al_at(nd, 1))
            else None
        )
        if al_eq(al_at(nd, 0), sym("list"))
        else None
    )

# Split the arguments after `trait` or `impl` into `(values hdr-items member-items)`, keeping
# `:super <arg>` on `trait` and a leading `<constraints> <trait-app>` pair on parameterized `impl` as header.
# local
def xaf_split_trait_impl_hdr(hn: str, args: list[list[Any]]):
    if (args is None):
        return (None, None)
    else:
        a0 = head(args)
        rest = tail(args)
        if (al_equal(hn, "trait") and
            pairp(rest) and
            al_equal(xaf_sym_low(xaf_item_node(head(rest))), ":super") and
            pairp(tail(rest))):
            return ([a0, head(rest), head(tail(rest))], tail(tail(rest)))
        elif (al_equal(hn, "impl") and
            pairp(rest) and
            al_truthy(xaf_impl_cons_shape_p(xaf_item_node(a0))) and
            al_truthy((
                lambda a1_nd:
                    (
                        (
                            (
                                (
                                    lambda h1:
                                        (al_bool((not (h1 is None))) and al_bool((not al_truthy(xaf_defun_head_p(h1)))))
                                )(xaf_sym_low(xaf_item_node(head(al_at(a1_nd, 1)))))
                                if pairp(tail(al_at(a1_nd, 1)))
                                else None
                            )
                            if pairp(al_at(a1_nd, 1))
                            else None
                        )
                        if al_eq(al_at(a1_nd, 0), sym("list"))
                        else None
                    )
            )(xaf_item_node(head(rest))))):
            return ([a0, head(rest)], tail(rest))
        else:
            return ([a0], rest)

# Name bound by one `trait` or `impl` member: the head of a bodyless method declaration, or the
# defined name of a `def`/`def-`/`defun`/`defun-local` member (plain or parameterized header).
# local
def xaf_trait_impl_member_name(nd):
    if (not (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1)))):
        return None
    else:
        xs = al_at(nd, 1)
        hn = xaf_sym_low(xaf_item_node(head(xs)))
        if (hn is None):
            return None
        elif al_truthy(xaf_defun_head_p(hn)):
            if pairp(tail(xs)):
                return xaf_type_hdr_name(xaf_item_node(head(tail(xs))))
            else:
                return None
        else:
            return hn

# Collect the member names declared by every `trait` and defined by every `impl` in a scope,
# descending into inline modules, so folding never emits a call those methods would capture.
# local
def xaf_collect_trait_impl_defs(items, acc):
    if (items is None):
        return acc
    else:
        nd = xaf_item_node(head(items))
        if (not (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1)))):
            return xaf_collect_trait_impl_defs(tail(items), acc)
        else:
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if (al_equal(hn, "module") and pairp(tail(xs))):
                return xaf_collect_trait_impl_defs(tail(items), xaf_collect_trait_impl_defs(tail(tail(xs)), acc))
            elif (al_truthy(xaf_trait_impl_head_p(hn)) and pairp(tail(xs))):
                _hdr, members = xaf_split_trait_impl_hdr(hn, tail(xs))
                return xaf_collect_trait_impl_defs(tail(items), xaf_collect_member_names(members, acc))
            else:
                return xaf_collect_trait_impl_defs(tail(items), acc)

# Fold one trait/impl body into the shadow set, skipping members that declare no name.
# local
def xaf_collect_member_names(members, acc):
    if (members is None):
        return acc
    else:
        nm = xaf_trait_impl_member_name(xaf_item_node(head(members)))
        return xaf_collect_member_names(tail(members), (acc if (nm is None) else map_put(acc, nm, True)))

# Recognize the `trait` and `impl` declaration heads, whose headers and method declarations
# are never expression sites for rewriting, folding, or discovery.
# local
def xaf_trait_impl_head_p(name):
    return (al_equal(name, "trait") or al_equal(name, "impl"))

# Reject top-level definition forms, quotes, and unquoted heads as Tier 2 template roots.
def xaf_t2_bad_tmpl_head_p(hd):
    return (
        True
        if (not (xaf_unq_inner(hd) is None))
        else al_or(
            xaf_is_unq_splice_p(hd),
            lambda: al_or(
                xaf_is_any_qq_p(hd),
                lambda: al_or(
                    xaf_has_trailing_hash_node_p(hd),
                    lambda: (
                        lambda hn:
                            (
                                True
                                if al_equal(hn, "def")
                                else (
                                    True
                                    if al_equal(hn, "defun")
                                    else (
                                        True
                                        if al_equal(hn, "def-")
                                        else (
                                            True
                                            if al_equal(hn, "defun-local")
                                            else (
                                                True
                                                if al_equal(hn, "defmacro")
                                                else (
                                                    True
                                                    if al_equal(hn, "defvar")
                                                    else (
                                                        True
                                                        if al_equal(hn, "struct")
                                                        else (
                                                            True
                                                            if al_equal(hn, "defstruct")
                                                            else (
                                                                True
                                                                if al_equal(hn, "data")
                                                                else (
                                                                    True
                                                                    if al_equal(hn, "module")
                                                                    else (
                                                                        True
                                                                        if al_equal(hn, "import")
                                                                        else (
                                                                            True
                                                                            if al_equal(hn, "export")
                                                                            else (
                                                                                True
                                                                                if al_equal(hn, "extern-c")
                                                                                else (
                                                                                    True
                                                                                    if al_equal(hn, "export-c")
                                                                                    else al_or(
                                                                                        xaf_trait_impl_head_p(hn),
                                                                                        lambda: (
                                                                                            al_equal(hn, "quote") or
                                                                                            (al_equal(hn, "quasiquote") or (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")))
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                    )(xaf_sym_low(hd))
                )
            )
        )
    )

# Harvest unique, unshadowed pure quasiquote `defmacro` definitions in a scope as Tier 2 fold specs.
def xaf_collect_t2_macros(items, topdefs, mcnts, fctx0, acc):
    if (items is None):
        return reverse(acc)
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and
            al_num_eq(xaf_list_len(al_at(nd, 1)), 4) and
            al_equal(xaf_list_head_low(nd), "defmacro")):
            xs = al_at(nd, 1)
            mnd = xaf_item_node(head(tail(xs)))
            pnd = xaf_item_node(nth(2, xs))
            bnd = xaf_item_node(nth(3, xs))
            mlow = xaf_sym_low(mnd)
            if ((not (mlow is None)) and
                al_truthy(xaf_valid_macro_binder_p(mlow)) and
                (not al_truthy(xaf_t2_reserved_name_p(mlow))) and
                al_num_eq(mcnts.get(mlow), 1) and
                (topdefs.get(mlow) is None) and
                al_eq(al_at(pnd, 0), sym("list"))):
                okp, params, pset = xaf_t2_parse_params(al_at(pnd, 1), {}, None)
                tmpl = (xaf_qq_inner(bnd) if al_truthy(okp) else None)
                if (al_truthy(okp) and
                    (not (tmpl is None)) and
                    al_eq(al_at(tmpl, 0), sym("list")) and
                    pairp(al_at(tmpl, 1)) and
                    (not al_truthy(xaf_t2_bad_tmpl_head_p(xaf_item_node(head(al_at(tmpl, 1))))))):
                    okt, used = xaf_t2_validate_tmpl(tmpl, pset, None, {}, fctx0)
                    if (al_truthy(okt) and al_truthy(xaf_t2_all_params_used_p(params, used))):
                        return xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, cons([al_at(mnd, 1), mlow, params, tmpl, xaf_disc_tmpl_free_syms(tmpl, {}, None)], acc))
                    else:
                        return xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
                else:
                    return xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
            else:
                return xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)
        else:
            return xaf_collect_t2_macros(tail(items), topdefs, mcnts, fctx0, acc)

# Initialize a scope's fold context with harvested definitions, module-local tables, and Tier 2 macro specs.
def xaf_build_fold_ctx_init(items, is_mod, file_topdefs):
    topdefs, mcnts = xaf_collect_scope_defs(items, {}, {})
    mod_locals = (xaf_put_str_list(map_keys(mcnts), topdefs) if al_truthy(is_mod) else None)
    ftd = (topdefs if (file_topdefs is None) else file_topdefs)
    fctx0 = [{}, None, topdefs, mcnts, mod_locals, {}, {}, None, ftd]
    t2_list = xaf_collect_t2_macros(items, topdefs, mcnts, fctx0, None)
    return [{}, t2_list, topdefs, mcnts, mod_locals, {}, {}, None, ftd]

# Tier 1 Folding: when, unless, when-let, if-let
# Check whether a `(progn ...)` branch can be spliced into `when`/`unless`/`when-let` without losing comments.
def xaf_progn_unwrap_ok_p(nd, it, nb, fctx):
    return (
        (
            (
                (
                    (
                        al_bool((not al_truthy(xaf_item_has_cmts_p(head(al_at(nd, 1)))))) and
                        (
                            al_bool((xaf_strip_blank_triv(al_at(nd, 2), None) is None)) and
                            al_bool(al_num_eq(al_len(xaf_item_eol(it)), 0))
                        )
                    )
                    if al_truthy(xaf_core_unshadowed_p("progn", nb, fctx))
                    else None
                )
                if pairp(tail(al_at(nd, 1)))
                else None
            )
            if al_equal(xaf_list_head_low(nd), "progn")
            else None
        )
        if al_eq(al_at(nd, 0), sym("list"))
        else None
    )

# Tier 1 fold: rewrite `(if c body nil)` to `when` and `(if c nil body)` to `unless` with shrinkage/comment checks.
def xaf_try_fold_if_t1(nd, bound):
    fctx = bound.get("__xaf_fold_ctx__")
    if ((fctx is None) or
        (not al_eq(al_at(nd, 0), sym("list"))) or
        (not al_num_eq(xaf_list_len(al_at(nd, 1)), 4))):
        return (None, nd)
    else:
        items = al_at(nd, 1)
        hd_it = head(items)
        c_it = head(tail(items))
        thn_it = nth(2, items)
        els_it = nth(3, items)
        thn_nd = xaf_item_node(thn_it)
        els_nd = xaf_item_node(els_it)
        thn_nil = al_equal(xaf_sym_low(thn_nd), "nil")
        els_nil = al_equal(xaf_sym_low(els_nd), "nil")
        if ((not al_equal(xaf_sym_low(xaf_item_node(hd_it)), "if")) or
            al_truthy(xaf_item_has_cmts_p(hd_it)) or
            (not al_truthy(xaf_core_unshadowed_p("if", bound, fctx))) or
            (not al_truthy(xaf_core_unshadowed_p("nil", bound, fctx)))):
            return (None, nd)
        elif (al_truthy(els_nil) and (not al_truthy(thn_nil))):
            tgt = xaf_t1_target("when", bound, fctx)
            if ((tgt is None) or al_truthy(xaf_item_has_cmts_p(els_it))):
                return (None, nd)
            else:
                body_its = (
                    (
                        lambda pargs, plead:
                            (pargs if (plead is None) else cons(xaf_prepend_triv_to_item(plead, head(pargs)), tail(pargs)))
                    )(tail(al_at(thn_nd, 1)), xaf_strip_blank_triv(xaf_item_triv(thn_it), None))
                    if al_truthy(xaf_progn_unwrap_ok_p(thn_nd, thn_it, bound, fctx))
                    else [thn_it]
                )
                res = xaf_mk_list_node(cons(xaf_mk_sym_item(tgt), cons(c_it, body_its)), al_at(nd, 2))
                if ((xaf_ast_node_count(res) < xaf_ast_node_count(nd)) and
                    al_equal(xaf_cst_node_cmts(nd), xaf_cst_node_cmts(res))):
                    return (True, res)
                else:
                    return (None, nd)
        elif (al_truthy(thn_nil) and (not al_truthy(els_nil))):
            tgt = xaf_t1_target("unless", bound, fctx)
            if ((tgt is None) or al_truthy(xaf_item_has_cmts_p(thn_it))):
                return (None, nd)
            else:
                body_its = (
                    (
                        lambda pargs, plead:
                            (pargs if (plead is None) else cons(xaf_prepend_triv_to_item(plead, head(pargs)), tail(pargs)))
                    )(tail(al_at(els_nd, 1)), xaf_strip_blank_triv(xaf_item_triv(els_it), None))
                    if al_truthy(xaf_progn_unwrap_ok_p(els_nd, els_it, bound, fctx))
                    else [els_it]
                )
                res = xaf_mk_list_node(cons(xaf_mk_sym_item(tgt), cons(c_it, body_its)), al_at(nd, 2))
                if ((xaf_ast_node_count(res) < xaf_ast_node_count(nd)) and
                    al_equal(xaf_cst_node_cmts(nd), xaf_cst_node_cmts(res))):
                    return (True, res)
                else:
                    return (None, nd)
        else:
            return (None, nd)

# Tier 1 fold: rewrite `(let ((v expr)) (if v then else))` to `when-let` or `if-let` when hygiene and comments hold.
def xaf_try_fold_let_t1(nd, bound, flags):
    fctx = bound.get("__xaf_fold_ctx__")
    if ((fctx is None) or
        (not al_eq(al_at(nd, 0), sym("list"))) or
        (not al_num_eq(xaf_list_len(al_at(nd, 1)), 3))):
        return (None, nd)
    else:
        items = al_at(nd, 1)
        hd_it = head(items)
        bnds_it = head(tail(items))
        body_it = nth(2, items)
        bnds_nd = xaf_item_node(bnds_it)
        body_nd = xaf_item_node(body_it)
        if ((not al_equal(xaf_sym_low(xaf_item_node(hd_it)), "let")) or
            (not al_eq(al_at(bnds_nd, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(bnds_nd, 1)), 1)) or
            (not al_eq(al_at(body_nd, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(body_nd, 1)), 4)) or
            (not al_equal(xaf_list_head_low(body_nd), "if")) or
            al_truthy(xaf_item_has_cmts_p(hd_it)) or
            al_truthy(xaf_item_has_cmts_p(bnds_it)) or
            (not (xaf_strip_blank_triv(al_at(bnds_nd, 2), None) is None)) or
            (al_len(xaf_item_eol(body_it)) > 0) or
            (not (xaf_strip_blank_triv(al_at(body_nd, 2), None) is None)) or
            (not al_truthy(xaf_core_unshadowed_p("let", bound, fctx))) or
            (not al_truthy(xaf_core_unshadowed_p("if", bound, fctx))) or
            (not al_truthy(xaf_core_unshadowed_p("nil", bound, fctx)))):
            return (None, nd)
        else:
            bi = head(al_at(bnds_nd, 1))
            bnd_nd = xaf_item_node(bi)
            v = xaf_bnd_plain_sym(bnd_nd)
            if_its = al_at(body_nd, 1)
            if_hd_it = head(if_its)
            cond_it = head(tail(if_its))
            thn_it = nth(2, if_its)
            els_it = nth(3, if_its)
            cond_sym = xaf_sym_low(xaf_item_node(cond_it))
            thn_nd = xaf_item_node(thn_it)
            els_nd = xaf_item_node(els_it)
            thn_nil = al_equal(xaf_sym_low(thn_nd), "nil")
            els_nil = al_equal(xaf_sym_low(els_nd), "nil")
            if ((v is None) or
                (not al_truthy(xaf_valid_macro_binder_p(v))) or
                al_truthy(xaf_binder_mod_unsafe_p(v, fctx)) or
                al_equal(v, "if") or
                al_equal(v, "let") or
                (not al_equal(cond_sym, v)) or
                al_truthy(xaf_item_has_cmts_p(if_hd_it)) or
                al_truthy(xaf_item_has_cmts_p(cond_it))):
                return (None, nd)
            else:
                nb = map_put(bound, v, True)
                lhs_it = head(al_at(bnd_nd, 1))
                rhs_it = head(tail(al_at(bnd_nd, 1)))
                body_lead = xaf_strip_blank_triv(xaf_item_triv(body_it), None)
                if (al_truthy(els_nil) and (not al_truthy(thn_nil))):
                    tgt = xaf_t1_target("when-let", bound, fctx)
                    if ((tgt is None) or al_truthy(xaf_item_has_cmts_p(els_it))):
                        return (None, nd)
                    else:
                        rchg, rhs2 = xaf_xform_node(xaf_item_node(rhs_it), bound, flags)
                        bi2 = (
                            xaf_item_with_node(bi, xaf_mk_list_node([lhs_it, xaf_item_with_node(rhs_it, rhs2)], al_at(bnd_nd, 2)))
                            if al_truthy(rchg)
                            else bi
                        )
                        if al_truthy(xaf_progn_unwrap_ok_p(thn_nd, thn_it, nb, fctx)):
                            pchg, pbody2 = xaf_xform_items(tail(al_at(thn_nd, 1)), nb, flags)
                            lead = xaf_append(body_lead, xaf_strip_blank_triv(xaf_item_triv(thn_it), None))
                            b_its = (pbody2 if (lead is None) else cons(xaf_prepend_triv_to_item(lead, head(pbody2)), tail(pbody2)))
                            res = xaf_mk_list_node(cons(xaf_mk_sym_item(tgt), cons(bi2, b_its)), al_at(nd, 2))
                            post_cnt = al_wrap((9 + al_wrap((xaf_ast_node_count(xaf_item_node(bi2)) + xaf_ast_node_count_items(pbody2, 0)))))
                            if ((xaf_ast_node_count(res) < post_cnt) and
                                al_equal(xaf_cst_node_cmts(nd), xaf_cst_node_cmts(res))):
                                return (True, res)
                            else:
                                return (None, nd)
                        else:
                            tchg, thn2 = xaf_xform_node(thn_nd, nb, flags)
                            thn_it2 = xaf_prepend_triv_to_item(body_lead, (xaf_item_with_node(thn_it, thn2) if al_truthy(tchg) else thn_it))
                            res = xaf_mk_list_node([xaf_mk_sym_item(tgt), bi2, thn_it2], al_at(nd, 2))
                            post_cnt = al_wrap((7 + al_wrap((xaf_ast_node_count(xaf_item_node(bi2)) + xaf_ast_node_count(thn2)))))
                            if ((not al_equal(xaf_sym_low(thn2), "nil")) and
                                (xaf_ast_node_count(res) < post_cnt) and
                                al_equal(xaf_cst_node_cmts(nd), xaf_cst_node_cmts(res))):
                                return (True, res)
                            else:
                                return (None, nd)
                elif (not al_truthy(els_nil)):
                    tgt = xaf_t1_target("if-let", bound, fctx)
                    if ((tgt is None) or
                        al_truthy(xaf_mentions_sym(els_nd, v)) or
                        al_truthy(xaf_has_user_mac_call_p(els_nd, bound))):
                        return (None, nd)
                    else:
                        rchg, rhs2 = xaf_xform_node(xaf_item_node(rhs_it), bound, flags)
                        tchg, thn2 = xaf_xform_node(thn_nd, nb, flags)
                        echg, els2 = xaf_xform_node(els_nd, nb, flags)
                        if (al_equal(xaf_sym_low(els2), "nil") or al_truthy(xaf_mentions_sym(els2, v))):
                            return (None, nd)
                        else:
                            bi2 = (
                                xaf_item_with_node(bi, xaf_mk_list_node([lhs_it, xaf_item_with_node(rhs_it, rhs2)], al_at(bnd_nd, 2)))
                                if al_truthy(rchg)
                                else bi
                            )
                            thn_it2 = xaf_prepend_triv_to_item(body_lead, (xaf_item_with_node(thn_it, thn2) if al_truthy(tchg) else thn_it))
                            els_it2 = (xaf_item_with_node(els_it, els2) if al_truthy(echg) else els_it)
                            res = xaf_mk_list_node([xaf_mk_sym_item(tgt), bi2, thn_it2, els_it2], al_at(nd, 2))
                            post_cnt = al_wrap((6 + al_wrap((xaf_ast_node_count(xaf_item_node(bi2)) + al_wrap((xaf_ast_node_count(thn2) + xaf_ast_node_count(els2)))))))
                            if ((xaf_ast_node_count(res) < post_cnt) and
                                al_equal(xaf_cst_node_cmts(nd), xaf_cst_node_cmts(res))):
                                return (True, res)
                            else:
                                return (None, nd)
                else:
                    return (None, nd)

# Tier 2 Folding: Pure Template Macro Anti-Unification + Self-Certifying Round-Trip
# menv = #(bound fctx gs-scope tloc)
# mst  = #(pmap gsmap revgs)  (pmap maps param -> (cons nd bound))
# Check whether a template literal symbol is shadowed by an in-scope auto-gensym binding.
def xaf_gs_scope_collides_sym_p(sym_2, gs_scope, gsmap):
    if (gs_scope is None):
        return None
    elif al_equal(gsmap.get(head(gs_scope)), sym_2):
        return True
    else:
        return xaf_gs_scope_collides_sym_p(sym_2, tail(gs_scope), gsmap)

# Check whether a matched macro argument references a local variable bound by an enclosing template gensym.
def xaf_gs_scope_captured_by_arg_p(arg_nd, gs_scope, gsmap):
    if (gs_scope is None):
        return None
    elif al_truthy((
        lambda mapped:
            (xaf_mentions_sym(arg_nd, mapped) if (not (mapped is None)) else None)
    )(gsmap.get(head(gs_scope)))):
        return True
    else:
        return xaf_gs_scope_captured_by_arg_p(arg_nd, tail(gs_scope), gsmap)

# Match a template auto-gensym binder against a source symbol, enforcing a 1-to-1 bijection across bindings.
def xaf_match_gs_binder(gs, cand_nd, gsmap, revgs, new_gs):
    if ((not al_truthy(xaf_is_sym_node(cand_nd))) or al_truthy(xaf_list_mem_str(new_gs, gs))):
        return (None, None, None, None)
    else:
        sym_2 = al_at(cand_nd, 2)
        if (not al_truthy(xaf_valid_macro_binder_p(sym_2))):
            return (None, None, None, None)
        else:
            prev = gsmap.get(gs)
            if (not (prev is None)):
                if al_equal(prev, sym_2):
                    return (True, gsmap, revgs, cons(gs, new_gs))
                else:
                    return (None, None, None, None)
            elif (sym_2 in revgs):
                return (None, None, None, None)
            else:
                return (True, map_put(gsmap, gs, sym_2), map_put(revgs, sym_2, gs), cons(gs, new_gs))

# Match a non-gensym template binder (plain, typed, or unquoted param) against a source binding LHS.
def xaf_match_literal_binder_node(tlhs, nlhs, eval_menv, mst):
    if (not (xaf_unq_inner(tlhs) is None)):
        name = xaf_sym_low(nlhs)
        fctx = al_at(eval_menv, 1)
        if ((al_truthy(xaf_valid_macro_binder_p(name)) and (not al_truthy(xaf_has_trailing_hash_p(name)))) or
            (al_eq(al_at(nlhs, 0), sym("list")) and
                pairp(al_at(nlhs, 1)) and
                pairp(tail(al_at(nlhs, 1))) and
                al_truthy((
                    lambda pnm:
                        (
                            al_bool((not al_truthy(xaf_has_trailing_hash_p(pnm))))
                            if al_truthy(xaf_valid_macro_binder_p(pnm))
                            else None
                        )
                )(xaf_param_lhs_sym(nlhs))) and
                al_truthy(xaf_t2_static_type_items_ok_p(tail(al_at(nlhs, 1)), fctx)) and
                (al_at(fctx, 4) is None) and
                (al_at(fctx, 7) is None) and
                (map_keys(al_at(fctx, 5)) is None) and
                (map_keys(al_at(fctx, 6)) is None))):
            return xaf_match_tmpl(tlhs, nlhs, eval_menv, mst, None)
        else:
            return None
    elif (al_eq(al_at(tlhs, 0), sym("list")) and
        al_eq(al_at(nlhs, 0), sym("list")) and
        pairp(al_at(tlhs, 1)) and
        pairp(al_at(nlhs, 1)) and
        al_num_eq(xaf_list_len(al_at(tlhs, 1)), xaf_list_len(al_at(nlhs, 1)))):
        mst1 = xaf_match_tmpl(xaf_item_node(head(al_at(tlhs, 1))), xaf_item_node(head(al_at(nlhs, 1))), eval_menv, mst, None)
        if ((not (mst1 is None)) and
            al_truthy(xaf_node_struct_eq_list(tail(al_at(tlhs, 1)), tail(al_at(nlhs, 1))))):
            return mst1
        else:
            return None
    else:
        return xaf_match_tmpl(tlhs, nlhs, eval_menv, mst, None)

# Unify `let`/`let*`/`par-let` binding lists between a Tier 2 template and candidate AST while updating scope.
def xaf_match_let_bnds(titems, nitems, outer_menv, cur_menv, mst, seq_p, new_gs, seen_par):
    if ((titems is None) and (nitems is None)):
        ogs = al_at(outer_menv, 2)
        cbound = al_at(cur_menv, 0)
        fctx = al_at(cur_menv, 1)
        cgs = al_at(cur_menv, 2)
        ctloc = al_at(cur_menv, 3)
        fin_gs = (cgs if al_truthy(seq_p) else xaf_append(new_gs, ogs))
        return (mst, [cbound, fctx, fin_gs, ctloc])
    elif ((titems is None) or (nitems is None)):
        return (None, None)
    else:
        tb = xaf_item_node(head(titems))
        nb = xaf_item_node(head(nitems))
        if ((not al_eq(al_at(tb, 0), sym("list"))) or
            (not al_eq(al_at(nb, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(tb, 1)), 2)) or
            (not al_num_eq(xaf_list_len(al_at(nb, 1)), 2))):
            return (None, None)
        else:
            tlhs = xaf_item_node(head(al_at(tb, 1)))
            trhs = xaf_item_node(head(tail(al_at(tb, 1))))
            nlhs = xaf_item_node(head(al_at(nb, 1)))
            nrhs = xaf_item_node(head(tail(al_at(nb, 1))))
            bnm = xaf_bnd_lhs_sym(nb)
            fctx = al_at(cur_menv, 1)
            if ((not al_truthy(seq_p)) and (not (bnm is None)) and (bnm in seen_par)):
                return (None, None)
            else:
                seen_par2 = (seen_par if (al_truthy(seq_p) or (bnm is None)) else map_put(seen_par, bnm, True))
                eval_menv = (cur_menv if al_truthy(seq_p) else outer_menv)
                mst1 = xaf_match_tmpl(trhs, nrhs, eval_menv, mst, None)
                if (mst1 is None):
                    return (None, None)
                else:
                    cbound = al_at(cur_menv, 0)
                    cgs = al_at(cur_menv, 2)
                    ctloc = al_at(cur_menv, 3)
                    if al_truthy(xaf_is_gs_node_p(tlhs)):
                        ok2, g2, r2, ng2 = xaf_match_gs_binder(al_at(tlhs, 2), nlhs, al_at(mst1, 1), al_at(mst1, 2), new_gs)
                        if (ok2 is None):
                            return (None, None)
                        else:
                            mst2 = [al_at(mst1, 0), g2, r2]
                            cbound2 = (cbound if (bnm is None) else map_put(cbound, bnm, True))
                            cgs2 = (cons(al_at(tlhs, 2), cgs) if al_truthy(seq_p) else cgs)
                            cur2 = [cbound2, fctx, cgs2, ctloc]
                            return xaf_match_let_bnds(tail(titems), tail(nitems), outer_menv, cur2, mst2, seq_p, ng2, seen_par2)
                    else:
                        tbnm = xaf_bnd_lhs_sym(tb)
                        if (((xaf_unq_inner(tlhs) is None) and
                                (not (tbnm is None)) and
                                al_truthy(xaf_binder_mod_unsafe_p(tbnm, fctx))) or
                            ((not (xaf_unq_inner(tlhs) is None)) and
                                (not (bnm is None)) and
                                al_truthy(xaf_binder_mod_unsafe_p(bnm, fctx)))):
                            return (None, None)
                        else:
                            mst2 = xaf_match_literal_binder_node(tlhs, nlhs, eval_menv, mst1)
                            if (mst2 is None):
                                return (None, None)
                            else:
                                cbound2 = (cbound if (bnm is None) else map_put(cbound, bnm, True))
                                ctloc2 = (
                                    map_put(ctloc, tbnm, True)
                                    if ((xaf_unq_inner(tlhs) is None) and (not (tbnm is None)))
                                    else ctloc
                                )
                                cur2 = [cbound2, fctx, cgs, ctloc2]
                                return xaf_match_let_bnds(tail(titems), tail(nitems), outer_menv, cur2, mst2, seq_p, new_gs, seen_par2)

# Unify `lambda`/`mv-let`/`bind` parameter lists between a Tier 2 template and candidate AST.
def xaf_match_sym_binders(titems, nitems, outer_menv, cur_menv, mst, new_gs, seen_par, allow_rest):
    if ((titems is None) and (nitems is None)):
        cbound = al_at(cur_menv, 0)
        fctx = al_at(cur_menv, 1)
        ctloc = al_at(cur_menv, 3)
        return (mst, [cbound, fctx, xaf_append(new_gs, al_at(outer_menv, 2)), ctloc])
    elif ((titems is None) or (nitems is None)):
        return (None, None)
    else:
        tn = xaf_item_node(head(titems))
        nn = xaf_item_node(head(nitems))
        t_rest = (al_equal(al_at(tn, 2), "&rest") if al_truthy(xaf_is_sym_node(tn)) else None)
        n_rest = (al_equal(al_at(nn, 2), "&rest") if al_truthy(xaf_is_sym_node(nn)) else None)
        if (al_truthy(t_rest) or al_truthy(n_rest)):
            if (al_truthy(allow_rest) and
                al_truthy(t_rest) and
                al_truthy(n_rest) and
                pairp(tail(titems)) and
                (tail(tail(titems)) is None) and
                pairp(tail(nitems)) and
                (tail(tail(nitems)) is None)):
                return xaf_match_sym_binders(tail(titems), tail(nitems), outer_menv, cur_menv, mst, new_gs, seen_par, None)
            else:
                return (None, None)
        else:
            bnm = xaf_param_lhs_sym(nn)
            cbound = al_at(cur_menv, 0)
            fctx = al_at(cur_menv, 1)
            cgs = al_at(cur_menv, 2)
            ctloc = al_at(cur_menv, 3)
            if ((not (bnm is None)) and (bnm in seen_par)):
                return (None, None)
            else:
                seen_par2 = (seen_par if (bnm is None) else map_put(seen_par, bnm, True))
                if al_truthy(xaf_is_gs_node_p(tn)):
                    ok1, g1, r1, ng1 = xaf_match_gs_binder(al_at(tn, 2), nn, al_at(mst, 1), al_at(mst, 2), new_gs)
                    if (ok1 is None):
                        return (None, None)
                    else:
                        mst1 = [al_at(mst, 0), g1, r1]
                        cbound2 = (cbound if (bnm is None) else map_put(cbound, bnm, True))
                        cur2 = [cbound2, fctx, cgs, ctloc]
                        return xaf_match_sym_binders(tail(titems), tail(nitems), outer_menv, cur2, mst1, ng1, seen_par2, allow_rest)
                else:
                    tbnm = xaf_param_lhs_sym(tn)
                    if (((xaf_unq_inner(tn) is None) and
                            (not (tbnm is None)) and
                            al_truthy(xaf_binder_mod_unsafe_p(tbnm, fctx))) or
                        ((not (xaf_unq_inner(tn) is None)) and
                            (not (bnm is None)) and
                            al_truthy(xaf_binder_mod_unsafe_p(bnm, fctx)))):
                        return (None, None)
                    else:
                        mst1 = xaf_match_literal_binder_node(tn, nn, outer_menv, mst)
                        if (mst1 is None):
                            return (None, None)
                        else:
                            cbound2 = (cbound if (bnm is None) else map_put(cbound, bnm, True))
                            ctloc2 = (
                                map_put(ctloc, tbnm, True)
                                if ((xaf_unq_inner(tn) is None) and (not (tbnm is None)))
                                else ctloc
                            )
                            cur2 = [cbound2, fctx, cgs, ctloc2]
                            return xaf_match_sym_binders(tail(titems), tail(nitems), outer_menv, cur2, mst1, new_gs, seen_par2, allow_rest)

# Unify `case` clauses between a Tier 2 template and candidate AST.
def xaf_match_case_cls(tcls, ncls, menv, mst):
    if ((tcls is None) and (ncls is None)):
        return mst
    elif ((tcls is None) or (ncls is None)):
        return None
    else:
        tc = xaf_item_node(head(tcls))
        nc = xaf_item_node(head(ncls))
        if ((not al_eq(al_at(tc, 0), sym("list"))) or
            (not al_eq(al_at(nc, 0), sym("list"))) or
            (al_at(tc, 1) is None) or
            (al_at(nc, 1) is None) or
            (not al_num_eq(xaf_list_len(al_at(tc, 1)), xaf_list_len(al_at(nc, 1))))):
            return None
        else:
            ttag = xaf_item_node(head(al_at(tc, 1)))
            ntag = xaf_item_node(head(al_at(nc, 1)))
            tbody = tail(al_at(tc, 1))
            nbody = tail(al_at(nc, 1))
            mst1 = (xaf_match_tmpl(ttag, ntag, menv, mst, None) if (not (xaf_unq_inner(ttag) is None)) else (mst if (al_truthy(xaf_t2_quote_literal_ok_p(ttag)) and al_truthy(xaf_node_struct_eq(ttag, ntag))) else None))
            if (mst1 is None):
                return None
            else:
                mst2 = xaf_match_tmpl_items(tbody, nbody, menv, mst1)
                if (mst2 is None):
                    return None
                else:
                    return xaf_match_case_cls(tail(tcls), tail(ncls), menv, mst2)

# Unify `match`/`recv-match` clauses between a Tier 2 template and candidate AST, binding pattern vars.
def xaf_match_match_cls(tcls, ncls, menv, mst, is_recv):
    if ((tcls is None) and (ncls is None)):
        return mst
    elif ((tcls is None) or (ncls is None)):
        return None
    else:
        tc = xaf_item_node(head(tcls))
        nc = xaf_item_node(head(ncls))
        if ((not al_eq(al_at(tc, 0), sym("list"))) or
            (not al_eq(al_at(nc, 0), sym("list"))) or
            (al_at(tc, 1) is None) or
            (al_at(nc, 1) is None) or
            (tail(al_at(tc, 1)) is None) or
            (tail(al_at(nc, 1)) is None) or
            (not al_num_eq(xaf_list_len(al_at(tc, 1)), xaf_list_len(al_at(nc, 1))))):
            return None
        else:
            tpat = xaf_item_node(head(al_at(tc, 1)))
            npat = xaf_item_node(head(al_at(nc, 1)))
            trest = tail(al_at(tc, 1))
            nrest = tail(al_at(nc, 1))
            fctx = al_at(menv, 1)
            is_after = (
                (
                    al_eq(al_at(tpat, 0), sym("list")) and
                    (pairp(al_at(tpat, 1)) and al_equal(xaf_sym_low(xaf_item_node(head(al_at(tpat, 1)))), ":after"))
                )
                if al_truthy(is_recv)
                else None
            )
            if ((not al_truthy(is_after)) and
                ((not al_truthy(xaf_pat_binders_mod_ok_p(tpat, fctx))) or
                    (not al_truthy(xaf_pat_binders_mod_ok_p(npat, fctx))))):
                return None
            else:
                mst1 = xaf_match_tmpl(tpat, npat, menv, mst, None)
                if (mst1 is None):
                    return None
                else:
                    bmenv = (
                        menv
                        if al_truthy(is_after)
                        else [
                            xaf_bind_pat_vars(npat, al_at(menv, 0)),
                            fctx,
                            al_at(menv, 2),
                            xaf_bind_pat_vars(tpat, al_at(menv, 3))
                        ]
                    )
                    mst2 = xaf_match_tmpl_items(trest, nrest, bmenv, mst1)
                    if (mst2 is None):
                        return None
                    else:
                        return xaf_match_match_cls(tail(tcls), tail(ncls), menv, mst2, is_recv)

# Sequentially unify corresponding items of a template list and candidate list.
def xaf_match_tmpl_items(titems, nitems, menv, mst):
    if ((titems is None) and (nitems is None)):
        return mst
    elif ((titems is None) or (nitems is None)):
        return None
    else:
        mst1 = xaf_match_tmpl(xaf_item_node(head(titems)), xaf_item_node(head(nitems)), menv, mst, None)
        if (mst1 is None):
            return None
        else:
            return xaf_match_tmpl_items(tail(titems), tail(nitems), menv, mst1)

# Anti-unify a Tier 2 macro template against a candidate CST node with capture, purity, and shadowing guards.
def xaf_match_tmpl(tnd, nd, menv, mst, is_head):
    unq = xaf_unq_inner(tnd)
    bound = al_at(menv, 0)
    fctx = al_at(menv, 1)
    gs_scope = al_at(menv, 2)
    tloc = al_at(menv, 3)
    if (not (unq is None)):
        p = al_at(unq, 2)
        pmap = al_at(mst, 0)
        gsmap = al_at(mst, 1)
        revgs = al_at(mst, 2)
        if (al_truthy(xaf_gs_scope_captured_by_arg_p(nd, gs_scope, gsmap)) or
            ((not (gs_scope is None)) and al_truthy(xaf_has_user_mac_call_p(nd, bound)))):
            return None
        elif (p in pmap):
            prev = pmap.get(p)
            if (al_truthy(xaf_node_struct_eq(head(prev), nd)) and
                al_truthy(xaf_expr_pure_p(head(prev), tail(prev), fctx)) and
                al_truthy(xaf_expr_pure_p(nd, bound, fctx))):
                return mst
            else:
                return None
        else:
            return [map_put(pmap, p, cons(nd, bound)), gsmap, revgs]
    else:
        tk = al_at(tnd, 0)
        nk = al_at(nd, 0)
        if (not al_eq(tk, nk)):
            return None
        elif al_eq(tk, sym("atom")):
            gsmap = al_at(mst, 1)
            if al_truthy(xaf_is_gs_node_p(tnd)):
                gs = al_at(tnd, 2)
                if (al_truthy(xaf_list_mem_str(gs_scope, gs)) and
                    al_truthy(xaf_is_sym_node(nd)) and
                    ((not al_truthy(is_head)) or (not al_truthy(xaf_is_core_sym_p(al_at(nd, 2))))) and
                    al_equal(al_at(nd, 2), gsmap.get(gs))):
                    return mst
                else:
                    return None
            elif al_truthy(xaf_has_trailing_hash_node_p(tnd)):
                return None
            elif al_truthy(xaf_is_sym_node(tnd)):
                sym_2 = al_at(tnd, 2)
                if (al_truthy(xaf_is_sym_node(nd)) and
                    al_equal(sym_2, al_at(nd, 2)) and
                    (not al_truthy(xaf_gs_scope_collides_sym_p(sym_2, gs_scope, gsmap))) and
                    ((not al_truthy(is_head)) or (bound.get(sym_2) is None) or (sym_2 in tloc)) and
                    ((sym_2 in tloc) or (not al_truthy(xaf_tmpl_sym_mod_unsafe_p(sym_2, fctx))))):
                    return mst
                else:
                    return None
            else:
                if ((not al_truthy(xaf_is_sym_node(nd))) and al_equal(al_at(tnd, 2), al_at(nd, 2))):
                    return mst
                else:
                    return None
        elif al_eq(tk, sym("quote")):
            if (al_equal(al_at(tnd, 1), "'") and
                al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(al_at(tnd, 2)))) and
                al_truthy(xaf_node_struct_eq(tnd, nd))):
                return mst
            else:
                return None
        elif al_eq(tk, sym("list")):
            tits = al_at(tnd, 1)
            nits = al_at(nd, 1)
            if ((tits is None) and (nits is None)):
                return mst
            elif ((tits is None) or (nits is None)):
                return None
            else:
                tlen = xaf_list_len(tits)
                if (not al_num_eq(tlen, xaf_list_len(nits))):
                    return None
                else:
                    thd = xaf_item_node(head(tits))
                    nhd = xaf_item_node(head(nits))
                    thn = xaf_sym_low(thd)
                    if al_equal(thn, "quote"):
                        if (al_num_eq(tlen, 2) and
                            al_truthy(xaf_core_unshadowed_p("quote", bound, fctx)) and
                            al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(tits))))) and
                            al_truthy(xaf_node_struct_eq(tnd, nd))):
                            return mst
                        else:
                            return None
                    else:
                        mst1 = xaf_match_tmpl(thd, nhd, menv, mst, True)
                        if (mst1 is None):
                            return None
                        elif ((al_equal(thn, "let") or
                                al_equal(thn, "let*") or
                                (al_equal(thn, "par-let") and
                                    (tlen >= 3) and
                                    al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) and
                                    al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) and
                                    al_truthy(xaf_all_bnds_valid_p(al_at(xaf_item_node(head(tail(tits))), 1))) and
                                    al_truthy(xaf_all_bnds_valid_p(al_at(xaf_item_node(head(tail(nits))), 1))))) and
                            (tlen >= 3) and
                            al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) and
                            al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) and
                            al_truthy(xaf_core_unshadowed_p(thn, bound, fctx))):
                            mst2, bmenv = xaf_match_let_bnds(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), menv, menv, mst1, al_equal(thn, "let*"), None, {})
                            if (mst2 is None):
                                return None
                            else:
                                return xaf_match_tmpl_items(tail(tail(tits)), tail(tail(nits)), bmenv, mst2)
                        elif (al_equal(thn, "lambda") and
                            (tlen >= 3) and
                            al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) and
                            al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) and
                            al_truthy(xaf_core_unshadowed_p("lambda", bound, fctx))):
                            lhdr_t, lbody_t = xaf_skip_lambda_header(tail(tail(tits)))
                            lhdr_n, lbody_n = xaf_skip_lambda_header(tail(tail(nits)))
                            if (not al_truthy(xaf_node_struct_eq_list(lhdr_t, lhdr_n))):
                                return None
                            else:
                                mst2, bmenv = xaf_match_sym_binders(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), menv, menv, mst1, None, {}, True)
                                if (mst2 is None):
                                    return None
                                else:
                                    return xaf_match_tmpl_items(lbody_t, lbody_n, bmenv, mst2)
                        elif ((al_equal(thn, "mv-let") or al_equal(thn, "bind")) and
                            (tlen >= 4) and
                            al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) and
                            al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list")) and
                            al_truthy(xaf_core_unshadowed_p(thn, bound, fctx))):
                            mst2 = xaf_match_tmpl(xaf_item_node(nth(2, tits)), xaf_item_node(nth(2, nits)), menv, mst1, None)
                            if (mst2 is None):
                                return None
                            else:
                                mst3, bmenv = xaf_match_sym_binders(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), menv, menv, mst2, None, {}, None)
                                if (mst3 is None):
                                    return None
                                else:
                                    return xaf_match_tmpl_items(tail(tail(tail(tits))), tail(tail(tail(nits))), bmenv, mst3)
                        elif (al_equal(thn, "case") and
                            (tlen >= 2) and
                            al_truthy(xaf_core_unshadowed_p("case", bound, fctx))):
                            mst2 = xaf_match_tmpl(xaf_item_node(head(tail(tits))), xaf_item_node(head(tail(nits))), menv, mst1, None)
                            if (mst2 is None):
                                return None
                            else:
                                return xaf_match_case_cls(tail(tail(tits)), tail(tail(nits)), menv, mst2)
                        elif (al_equal(thn, "match") and
                            (tlen >= 2) and
                            al_truthy(xaf_core_unshadowed_p("match", bound, fctx))):
                            mst2 = xaf_match_tmpl(xaf_item_node(head(tail(tits))), xaf_item_node(head(tail(nits))), menv, mst1, None)
                            if (mst2 is None):
                                return None
                            else:
                                return xaf_match_match_cls(tail(tail(tits)), tail(tail(nits)), menv, mst2, None)
                        elif (al_equal(thn, "recv-match") and al_truthy(xaf_core_unshadowed_p("recv-match", bound, fctx))):
                            return xaf_match_match_cls(tail(tits), tail(nits), menv, mst1, True)
                        else:
                            return xaf_match_tmpl_items(tail(tits), tail(nits), menv, mst1)
        else:
            return None

# Instantiate every item of a template list for round-trip certification.
def xaf_inst_tmpl_items(titems, pmap, gsmap, acc):
    if (titems is None):
        return reverse(acc)
    else:
        nd2 = xaf_inst_tmpl(xaf_item_node(head(titems)), pmap, gsmap)
        return xaf_inst_tmpl_items(tail(titems), pmap, gsmap, cons(xaf_mk_item(None, nd2, ""), acc))

# Re-expand a matched Tier 2 template with its captured arguments and gensyms to certify structural equality.
def xaf_inst_tmpl(tnd, pmap, gsmap):
    unq = xaf_unq_inner(tnd)
    if (not (unq is None)):
        return head(pmap.get(al_at(unq, 2)))
    else:
        k = al_at(tnd, 0)
        if al_eq(k, sym("atom")):
            if al_truthy(xaf_is_gs_node_p(tnd)):
                mapped = gsmap.get(al_at(tnd, 2))
                return [sym("atom"), mapped, mapped, -1, -1, -1, True]
            else:
                return tnd
        elif al_eq(k, sym("quote")):
            return tnd
        elif al_eq(k, sym("list")):
            if al_equal(xaf_list_head_low(tnd), "quote"):
                return tnd
            else:
                return xaf_mk_list_node(xaf_inst_tmpl_items(al_at(tnd, 1), pmap, gsmap, None), None)
        else:
            return tnd

# Assemble the ordered macro call argument items from a matched parameter map.
def xaf_build_t2_args(params, pmap, acc):
    if (params is None):
        return (True, reverse(acc))
    else:
        p = head(params)
        if (not (p in pmap)):
            return (None, None)
        else:
            return xaf_build_t2_args(tail(params), pmap, cons(xaf_mk_item(None, head(pmap.get(p)), ""), acc))

# Core Tier 2 macro-folding matcher that checks shadowing, opaque imports, hygiene, AST shrinkage, comment preservation, and round-trip structural equality.
def xaf_try_one_t2_core(spec, nd, bound, fctx, skip_tmpl_int, file_has_int, site_has_cmts, known_sz):
    m_raw = al_at(spec, 0)
    m_low = al_at(spec, 1)
    params = al_at(spec, 2)
    tmpl = al_at(spec, 3)
    if ((not (bound.get(m_low) is None)) or
        al_truthy(xaf_tim_shadowed_p(m_low, bound)) or
        al_truthy(al_at(fctx, 7)) or
        al_truthy(xaf_t1_uses_name_p(al_at(fctx, 0), m_low)) or
        (m_low in al_at(fctx, 5))):
        return (None, None, 0)
    else:
        em = {}
        menv0 = [bound, fctx, None, em]
        mst0 = [em, em, em]
        mst = xaf_match_tmpl(tmpl, nd, menv0, mst0, None)
        if ((mst is None) or
            al_truthy(xaf_has_user_mac_call_p(tmpl, bound)) or
            ((not al_truthy(skip_tmpl_int)) and al_truthy(xaf_has_internal_sym_loop([tmpl])))):
            return (None, None, 0)
        else:
            pmap = al_at(mst, 0)
            gsmap = al_at(mst, 1)
            oka, arg_its = xaf_build_t2_args(params, pmap, None)
            if ((oka is None) or
                (al_truthy(file_has_int) and al_truthy(xaf_items_have_internal_sym_p(arg_its)))):
                return (None, None, 0)
            else:
                old_cnt = (known_sz if (known_sz > 0) else xaf_ast_node_count(nd))
                new_cnt = al_wrap((2 + xaf_ast_node_count_items(arg_its, 0)))
                if (not (new_cnt < old_cnt)):
                    return (None, None, 0)
                else:
                    call_nd = xaf_mk_list_node(cons(xaf_mk_sym_item(m_raw), arg_its), al_at(nd, 2))
                    if (al_truthy(site_has_cmts) and
                        al_truthy(xaf_cst_has_cmts_p(nd)) and
                        (not al_equal(xaf_cst_node_cmts(nd), xaf_cst_node_cmts(call_nd)))):
                        return (None, None, 0)
                    else:
                        inst = xaf_inst_tmpl(tmpl, pmap, gsmap)
                        if al_truthy(xaf_node_struct_eq(inst, nd)):
                            return (True, call_nd, new_cnt)
                        else:
                            return (None, None, 0)

# Attempt to fold a CST node with one Tier 2 macro spec and verify round-trip equality, shrinkage, and comments.
def xaf_try_one_t2(spec, nd, bound, fctx):
    return xaf_try_one_t2_core(spec, nd, bound, fctx, None, True, True, 0)

# Try all candidate Tier 2 macros against a node and pick the smallest valid fold.
def xaf_try_fold_t2_loop(specs, nd, bound, fctx, discovery_p, best_nd, best_cnt):
    if (specs is None):
        if (best_nd is None):
            return (None, nd)
        else:
            return (True, best_nd)
    else:
        spec = head(specs)
        if (al_truthy(discovery_p) and al_truthy(xaf_disc_captures_bound_p(al_at(spec, 4), bound))):
            return xaf_try_fold_t2_loop(tail(specs), nd, bound, fctx, discovery_p, best_nd, best_cnt)
        else:
            ok, cand, cnt = xaf_try_one_t2(spec, nd, bound, fctx)
            if (al_truthy(ok) and ((best_nd is None) or (cnt < best_cnt))):
                return xaf_try_fold_t2_loop(tail(specs), nd, bound, fctx, discovery_p, cand, cnt)
            else:
                return xaf_try_fold_t2_loop(tail(specs), nd, bound, fctx, discovery_p, best_nd, best_cnt)

# Entry point attempting Tier 2 macro folding on a list node when a fold context is active.
def xaf_try_fold_t2(nd, bound, discovery_p):
    fctx = bound.get("__xaf_fold_ctx__")
    if ((fctx is None) or (not al_eq(al_at(nd, 0), sym("list"))) or (al_at(fctx, 1) is None)):
        return (None, nd)
    else:
        return xaf_try_fold_t2_loop(al_at(fctx, 1), nd, bound, fctx, discovery_p, None, 0)

# Finalize a transformed list node and optionally run Tier 2 macro folding when enabled.
def xaf_finish_list_node(chg, items, trail, orig, bound, flags):
    cur = (xaf_mk_list_node(items, trail) if al_truthy(chg) else orig)
    if (al_truthy(al_at(flags, 4)) and (not al_truthy(al_at(flags, 5)))):
        fchg, fnd = xaf_try_fold_t2(cur, bound, None)
        if al_truthy(fchg):
            return (True, fnd)
        else:
            return (chg, cur)
    else:
        return (chg, cur)

# ->> steps: a symbol-headed step is never macro-expanded by the expander, so only
# transform its arguments, never the step node itself (no fold of the step head).
def xaf_xform_thread_steps(items, bound, flags, acc, any_chg):
    if (items is None):
        return (any_chg, reverse(acc))
    else:
        it = head(items)
        snd = xaf_item_node(it)
        if (al_eq(al_at(snd, 0), sym("list")) and
            pairp(al_at(snd, 1)) and
            al_truthy(xaf_is_sym_node(xaf_item_node(head(al_at(snd, 1)))))):
            chg, args2 = xaf_xform_items(tail(al_at(snd, 1)), bound, flags)
            it2 = (
                xaf_item_with_node(it, xaf_mk_list_node(cons(head(al_at(snd, 1)), args2), al_at(snd, 2)))
                if al_truthy(chg)
                else it
            )
            return xaf_xform_thread_steps(tail(items), bound, flags, cons(it2, acc), (any_chg if al_truthy(any_chg) else chg))
        else:
            chg, nd2 = xaf_xform_node(snd, bound, flags)
            it2 = (xaf_item_with_node(it, nd2) if al_truthy(chg) else it)
            return xaf_xform_thread_steps(tail(items), bound, flags, cons(it2, acc), (any_chg if al_truthy(any_chg) else chg))

# Transform siblings bottom-up, then reverse the rebuilt list after the first edit.
# local
def xaf_xform_items_changed(items: list[list[Any]], bound: dict[Any, Any], flags: list[Any], acc: list[list[Any]]):
    if (items is None):
        return (True, reverse(acc))
    else:
        it = head(items)
        nd = xaf_item_node(it)
        if al_eq(al_at(nd, 0), sym("list")):
            chg, nd2 = xaf_xform_node(nd, bound, flags)
            return xaf_xform_items_changed(tail(items), bound, flags, cons((xaf_item_with_node(it, nd2) if al_truthy(chg) else it), acc))
        else:
            return xaf_xform_items_changed(tail(items), bound, flags, cons(it, acc))

# Copy only the prefix that precedes an actual rewrite.
# local
def xaf_xform_items_prefix(items: list[list[Any]], n: int, acc: list[list[Any]]) -> list[list[Any]]:
    if al_num_eq(n, 0):
        return acc
    else:
        return xaf_xform_items_prefix(tail(items), al_wrap((n - 1)), cons(head(items), acc))

# Scan unchanged siblings without allocating; only list nodes are transformable.
# local
def xaf_xform_items_loop(items: list[list[Any]], bound: dict[Any, Any], flags: list[Any], orig: list[list[Any]], n: int):
    if (items is None):
        return (None, orig)
    else:
        it = head(items)
        nd = xaf_item_node(it)
        if al_eq(al_at(nd, 0), sym("list")):
            chg, nd2 = xaf_xform_node(nd, bound, flags)
            if al_truthy(chg):
                return xaf_xform_items_changed(tail(items), bound, flags, cons(xaf_item_with_node(it, nd2), xaf_xform_items_prefix(orig, n, None)))
            else:
                return xaf_xform_items_loop(tail(items), bound, flags, orig, al_wrap((n + 1)))
        else:
            return xaf_xform_items_loop(tail(items), bound, flags, orig, al_wrap((n + 1)))

# Transform siblings under one lexical scope, sharing the input list when no node changed.
# local
def xaf_xform_items(items: list[list[Any]], bound: dict[Any, Any], flags: list[Any]):
    return xaf_xform_items_loop(items, bound, flags, items, 0)

# Recognize function definition heads (`def`, `defun`, `def-`, `defun-local`).
def xaf_defun_head_p(name):
    return (
        al_equal(name, "def") or
        (al_equal(name, "defun") or (al_equal(name, "def-") or al_equal(name, "defun-local")))
    )

# Transform top-level or direct `(module ...)` declaration items, preserving `(type ...)` aliases untouched.
def xaf_xform_decl_items(items, bound, flags, acc, any_chg):
    if (items is None):
        return (any_chg, reverse(acc))
    else:
        it = head(items)
        nd = xaf_item_node(it)
        if al_equal(xaf_list_head_low(nd), "type"):
            return xaf_xform_decl_items(tail(items), bound, flags, cons(it, acc), any_chg)
        else:
            chg, nd2 = xaf_xform_node(nd, bound, flags)
            it2 = (xaf_item_with_node(it, nd2) if al_truthy(chg) else it)
            return xaf_xform_decl_items(tail(items), bound, flags, cons(it2, acc), (any_chg if al_truthy(any_chg) else chg))

# Transform top-level or module items in source order, updating the fold context at each `import`.
def xaf_xform_scope_items(items, bound, flags, mmods, mexports, aconf, acc, any_chg):
    if (items is None):
        return (any_chg, reverse(acc))
    else:
        it = head(items)
        nd = xaf_item_node(it)
        name = xaf_list_head_low(nd)
        if al_equal(name, "import"):
            fctx2 = xaf_apply_import_to_fctx(nd, bound.get("__xaf_fold_ctx__"), mmods, mexports, aconf)
            b2 = map_put(bound, "__xaf_fold_ctx__", fctx2)
            return xaf_xform_scope_items(tail(items), b2, flags, mmods, mexports, aconf, cons(it, acc), any_chg)
        elif al_equal(name, "type"):
            return xaf_xform_scope_items(tail(items), bound, flags, mmods, mexports, aconf, cons(it, acc), any_chg)
        elif (al_truthy(al_at(flags, 5)) and (not al_truthy(xaf_defun_head_p(name)))):
            return xaf_xform_scope_items(tail(items), bound, flags, mmods, mexports, aconf, cons(it, acc), any_chg)
        else:
            chg, nd2 = xaf_xform_node(nd, bound, flags)
            it2 = (xaf_item_with_node(it, nd2) if al_truthy(chg) else it)
            return xaf_xform_scope_items(tail(items), bound, flags, mmods, mexports, aconf, cons(it2, acc), (any_chg if al_truthy(any_chg) else chg))

# Transform RHS expressions of `let`/`let*`/`par-let` bindings under the appropriate parallel or sequential scope.
def xaf_xform_let_bnds(bitems, eval_bound, cur_bound, seq_p, flags, acc, any_chg):
    if (bitems is None):
        return (any_chg, reverse(acc), cur_bound)
    else:
        bi = head(bitems)
        bnd = xaf_item_node(bi)
        if (al_eq(al_at(bnd, 0), sym("list")) and
            al_truthy((
                lambda bs:
                    (pairp(bs) and (pairp(tail(bs)) and al_bool((tail(tail(bs)) is None))))
            )(al_at(bnd, 1)))):
            bs = al_at(bnd, 1)
            lhs_it = head(bs)
            rhs_it = head(tail(bs))
            lhs_nd = xaf_item_node(lhs_it)
            rhs_nd = xaf_item_node(rhs_it)
            nm = (al_at(lhs_nd, 2) if al_truthy(xaf_is_sym_node(lhs_nd)) else (al_at(xaf_item_node(head(al_at(lhs_nd, 1))), 2) if (al_eq(al_at(lhs_nd, 0), sym("list")) and
                pairp(al_at(lhs_nd, 1)) and
                al_truthy(xaf_is_sym_node(xaf_item_node(head(al_at(lhs_nd, 1)))))) else None))
            tag = (
                sym("uniq")
                if (al_eq(al_at(lhs_nd, 0), sym("list")) and al_truthy(xaf_lhs_is_uniq_p(lhs_nd, cur_bound)))
                else True
            )
            eb = (cur_bound if al_truthy(seq_p) else eval_bound)
            nb = (cur_bound if (nm is None) else map_put(cur_bound, nm, tag))
            if al_eq(al_at(rhs_nd, 0), sym("list")):
                chg, rhs2 = xaf_xform_node(rhs_nd, eb, flags)
                bi2 = (
                    xaf_item_with_node(bi, xaf_mk_list_node([lhs_it, xaf_item_with_node(rhs_it, rhs2)], al_at(bnd, 2)))
                    if al_truthy(chg)
                    else bi
                )
                return xaf_xform_let_bnds(tail(bitems), eval_bound, nb, seq_p, flags, cons(bi2, acc), (any_chg if al_truthy(any_chg) else chg))
            else:
                return xaf_xform_let_bnds(tail(bitems), eval_bound, nb, seq_p, flags, cons(bi, acc), any_chg)
        else:
            return xaf_xform_let_bnds(tail(bitems), eval_bound, cur_bound, seq_p, flags, cons(bi, acc), any_chg)

# Transform clause expressions, skipping the literal key in `case` but visiting the test in `cond`.
# local
def xaf_xform_clauses(keep_key: bool, cls: list[list[Any]], bound: dict[Any, Any], flags: list[Any], acc: list[list[Any]], any_chg: bool):
    if (cls is None):
        return (any_chg, reverse(acc))
    else:
        ci = head(cls)
        cnd = xaf_item_node(ci)
        if (al_eq(al_at(cnd, 0), sym("list")) and ((not al_truthy(keep_key)) or pairp(al_at(cnd, 1)))):
            items = al_at(cnd, 1)
            chg, body = xaf_xform_items((tail(items) if al_truthy(keep_key) else items), bound, flags)
            ci2 = (
                xaf_item_with_node(ci, xaf_mk_list_node((cons(head(items), body) if al_truthy(keep_key) else body), al_at(cnd, 2)))
                if al_truthy(chg)
                else ci
            )
            return xaf_xform_clauses(keep_key, tail(cls), bound, flags, cons(ci2, acc), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xaf_xform_clauses(keep_key, tail(cls), bound, flags, cons(ci, acc), any_chg)

# Mark rewrite targets found in a pattern as shadowed in its clause.
# local
def xaf_bind_pat_specials_loop(pat_nd, bound: dict[Any, Any], names: XafStrList) -> dict[Any, Any]:
    if (names is None):
        return bound
    else:
        name = head(names)
        return xaf_bind_pat_specials_loop(pat_nd, (map_put(bound, name, True) if al_truthy(xaf_mentions_sym(pat_nd, name)) else bound), tail(names))

# Keep formatter-introduced special forms from capturing pattern variables.
def xaf_bind_pat_specials(pat_nd, bound):
    return xaf_bind_pat_specials_loop(pat_nd, bound, ["t", "cond", "and", "or", "->>", "let*"])

# Transform `match`/`recv-match` clause guards and bodies with pattern variables added to the bound map.
def xaf_xform_match_cls(cls, bound, flags, acc, any_chg):
    if (cls is None):
        return (any_chg, reverse(acc))
    else:
        ci = head(cls)
        cnd = xaf_item_node(ci)
        if (al_eq(al_at(cnd, 0), sym("list")) and pairp(al_at(cnd, 1)) and pairp(tail(al_at(cnd, 1)))):
            pat_nd = xaf_item_node(head(al_at(cnd, 1)))
            b1 = xaf_bind_pat_specials(pat_nd, bound)
            b2 = (xaf_bind_pat_vars(pat_nd, b1) if al_truthy(al_at(flags, 4)) else b1)
            rest = tail(al_at(cnd, 1))
            if (al_equal(xaf_sym_low(xaf_item_node(head(rest))), ":when") and
                pairp(tail(rest)) and
                pairp(tail(tail(rest)))):
                chg1, g2 = xaf_xform_node(xaf_item_node(head(tail(rest))), b2, flags)
                chg2, bd2 = xaf_xform_items(tail(tail(rest)), b2, flags)
                chg = (chg1 if al_truthy(chg1) else chg2)
                ci2 = (
                    xaf_item_with_node(ci, xaf_mk_list_node(cons(head(al_at(cnd, 1)), cons(head(rest), cons(xaf_item_with_node(head(tail(rest)), g2), bd2))), al_at(cnd, 2)))
                    if al_truthy(chg)
                    else ci
                )
                return xaf_xform_match_cls(tail(cls), bound, flags, cons(ci2, acc), (any_chg if al_truthy(any_chg) else chg))
            else:
                chg, bd2 = xaf_xform_items(rest, b2, flags)
                ci2 = (
                    xaf_item_with_node(ci, xaf_mk_list_node(cons(head(al_at(cnd, 1)), bd2), al_at(cnd, 2)))
                    if al_truthy(chg)
                    else ci
                )
                return xaf_xform_match_cls(tail(cls), bound, flags, cons(ci2, acc), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xaf_xform_match_cls(tail(cls), bound, flags, cons(ci, acc), any_chg)

# Orchestrate Tier 1 let-folding, iterative `let`/`let*` flattening, `->>` threading, and Tier 2 folding on let forms.
def xaf_xform_let_form(nd, hn, bound, flags):
    items = al_at(nd, 1)
    bnds_it = head(tail(items))
    bnds_nd = xaf_item_node(bnds_it)
    body = tail(tail(items))
    is_star = al_equal(hn, "let*")
    if (not al_eq(al_at(bnds_nd, 0), sym("list"))):
        return (None, nd)
    else:
        lt1_chg, lt1_nd = (
    xaf_try_fold_let_t1(nd, bound, flags)
    if (al_truthy(al_at(flags, 4)) and (not al_truthy(al_at(flags, 5))) and al_equal(hn, "let"))
    else (None, nd)
)
        if al_truthy(lt1_chg):
            return (True, lt1_nd)
        else:
            flat_chg, fnd = (
    xaf_flatten_let_loop(nd, None, None, None, bound)
    if (al_truthy(al_at(flags, 0)) and
        (not ("let*" in bound)) and
        (al_equal(hn, "let") or al_equal(hn, "let*")))
    else (None, nd)
)
            fitems = al_at(fnd, 1)
            fhn = xaf_sym_low(xaf_item_node(head(fitems)))
            fbnds_it = head(tail(fitems))
            fbnds_nd = xaf_item_node(fbnds_it)
            fbody = tail(tail(fitems))
            fstar = al_equal(fhn, "let*")
            bchg, b2, nb = xaf_xform_let_bnds(al_at(fbnds_nd, 1), bound, bound, fstar, flags, None, None)
            bdchg, bd2 = xaf_xform_items(fbody, nb, flags)
            any1 = (flat_chg if al_truthy(flat_chg) else (bchg if al_truthy(bchg) else bdchg))
            cur = (
                xaf_mk_list_node(cons(
                    head(fitems),
                    cons(
                        xaf_item_with_node(fbnds_it, (xaf_mk_list_node(b2, al_at(fbnds_nd, 2)) if al_truthy(bchg) else fbnds_nd)),
                        bd2
                    )
                ), al_at(fnd, 2))
                if al_truthy(any1)
                else nd
            )
            flat2, fnd2 = (
    xaf_flatten_let_loop(cur, None, None, None, bound)
    if (al_truthy(bdchg) and
        al_truthy(al_at(flags, 0)) and
        (not ("let*" in bound)) and
        (al_equal(fhn, "let") or al_equal(fhn, "let*")))
    else (None, cur)
)
            any2 = (any1 if al_truthy(any1) else flat2)
            c2items = al_at(fnd2, 1)
            c2hn = xaf_sym_low(xaf_item_node(head(c2items)))
            c2bnds = xaf_item_node(head(tail(c2items)))
            c2body = tail(tail(c2items))
            res_chg, res_nd = (
    (
        lambda tchg, tnd:
            ((True, tnd) if al_truthy(tchg) else (any2, fnd2))
    )(*(xaf_try_thread_letstar(head(c2items), head(tail(c2items)), head(c2body), al_at(fnd2, 2), bound)))
    if (al_truthy(al_at(flags, 1)) and
        al_equal(c2hn, "let*") and
        pairp(c2body) and
        (tail(c2body) is None) and
        al_eq(al_at(c2bnds, 0), sym("list")))
    else (any2, fnd2)
)
            if (al_truthy(al_at(flags, 4)) and (not al_truthy(al_at(flags, 5)))):
                m2chg, m2nd = xaf_try_fold_t2(res_nd, bound, None)
                if al_truthy(m2chg):
                    return (True, m2nd)
                else:
                    return (res_chg, res_nd)
            else:
                return (res_chg, res_nd)

# Orchestrate then-guard `and` folding, else-if `cond` flattening, and Tier 1/Tier 2 folding on `if` forms.
def xaf_xform_if_form(nd, bound, flags):
    items = al_at(nd, 1)
    achg, a2 = xaf_xform_items(tail(items), bound, flags)
    cur = (xaf_mk_list_node(cons(head(items), a2), al_at(nd, 2)) if al_truthy(achg) else nd)
    gchg, gnd = (xaf_try_then_guard(cur, bound) if al_truthy(al_at(flags, 3)) else (None, cur))
    cur2 = (gnd if al_truthy(gchg) else cur)
    cchg, cnd = (xaf_try_elseif_to_cond(cur2, bound) if al_truthy(al_at(flags, 2)) else (None, cur2))
    cur3 = (cnd if al_truthy(cchg) else cur2)
    any1 = (achg if al_truthy(achg) else (gchg if al_truthy(gchg) else cchg))
    if ((not al_truthy(al_at(flags, 4))) or al_truthy(al_at(flags, 5))):
        return (any1, cur3)
    else:
        t1chg, t1nd = (xaf_try_fold_if_t1(cur3, bound) if al_equal(xaf_list_head_low(cur3), "if") else (None, cur3))
        if al_truthy(t1chg):
            return (True, t1nd)
        else:
            t2chg, t2nd = xaf_try_fold_t2(cur3, bound, None)
            if al_truthy(t2chg):
                return (True, t2nd)
            else:
                return (any1, cur3)

# Partition optional `-> RetType` and `!cap` annotations from a function definition's body items.
def xaf_skip_defun_header(rest):
    h1 = (
        [head(rest), head(tail(rest))]
        if (pairp(rest) and
            al_equal(xaf_sym_low(xaf_item_node(head(rest))), "->") and
            pairp(tail(rest)) and
            pairp(tail(tail(rest))))
        else None
    )
    r1 = (rest if (h1 is None) else tail(tail(rest)))
    c0 = (xaf_item_node(head(r1)) if (pairp(r1) and pairp(tail(r1))) else None)
    is_cap = (
        al_or(
            (
                (al_bool((al_len(al_at(c0, 2)) > 0)) and al_bool(al_num_eq(al_at(al_at(c0, 2), 0), 33)))
                if al_truthy(xaf_is_sym_node(c0))
                else None
            ),
            lambda: (
                (
                    (
                        lambda s:
                            (
                                al_bool((not (s is None))) and
                                (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33)))
                            )
                    )(xaf_sym_low(xaf_item_node(head(al_at(c0, 1)))))
                    if pairp(al_at(c0, 1))
                    else None
                )
                if al_eq(al_at(c0, 0), sym("list"))
                else None
            )
        )
        if (not (c0 is None))
        else None
    )
    if al_truthy(is_cap):
        return (xaf_append(h1, [head(r1)]), tail(r1))
    else:
        return (h1, r1)

# Partition an optional `-> RetType` return-type annotation from a `lambda` body list.
def xaf_skip_lambda_header(rest):
    if (pairp(rest) and
        al_equal(xaf_sym_low(xaf_item_node(head(rest))), "->") and
        pairp(tail(rest)) and
        pairp(tail(tail(rest)))):
        return ([head(rest), head(tail(rest))], tail(tail(rest)))
    else:
        return (None, rest)

# Separate leading `requires`/`ensures`/`decreases`/`invariant` contracts so formatting does not rewrite them.
def xaf_skip_defun_contracts(rest, acc):
    if (pairp(rest) and pairp(tail(rest))):
        hn = xaf_list_head_low(xaf_item_node(head(rest)))
        if (al_equal(hn, "requires") or
            al_equal(hn, "ensures") or
            al_equal(hn, "decreases") or
            al_equal(hn, "invariant")):
            return xaf_skip_defun_contracts(tail(rest), cons(head(rest), acc))
        else:
            return (reverse(acc), rest)
    else:
        return (reverse(acc), rest)

# Transform only the member definitions (`def`, `def-`, `defun`, `defun-local` with a body, fixed-arity or
# rest-symbol) of a `trait` or `impl` body; headers and bodyless declarations keep their source form.
# local
def xaf_xform_trait_members(items, bound, flags, acc, any_chg):
    if (items is None):
        return (any_chg, reverse(acc))
    else:
        it = head(items)
        nd = xaf_item_node(it)
        xs = (al_at(nd, 1) if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))) else None)
        defp = (
            (
                (xaf_param_spec_node_p(xaf_item_node(nth(2, xs))) if (xaf_list_len(xs) >= 4) else None)
                if al_truthy(xaf_defun_head_p(xaf_sym_low(xaf_item_node(head(xs)))))
                else None
            )
            if (not (xs is None))
            else None
        )
        if (defp is None):
            return xaf_xform_trait_members(tail(items), bound, flags, cons(it, acc), any_chg)
        else:
            chg, nd2 = xaf_xform_node(nd, bound, flags)
            it2 = (xaf_item_with_node(it, nd2) if al_truthy(chg) else it)
            return xaf_xform_trait_members(tail(items), bound, flags, cons(it2, acc), (any_chg if al_truthy(any_chg) else chg))

# Declaration-level handler for `(trait (C a) [:super ...] ...)` and `(impl [<constraints>] (C T) ...)`:
# never rewrite or fold the form itself, its header, or a bodyless method declaration; only descend into member bodies.
# local
def xaf_xform_trait_impl_form(nd, hn, items, bound, flags):
    hdr, members = xaf_split_trait_impl_hdr(hn, tail(items))
    h0 = xaf_item_node(head(hdr))
    b0 = (map_put(bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(tail(al_at(h0, 1)), al_map_get_or(bound, "__xaf_fn_tparams__", {}))) if (al_equal(hn, "trait") and
        al_eq(al_at(h0, 0), sym("list")) and
        pairp(al_at(h0, 1)) and
        pairp(tail(al_at(h0, 1)))) else (map_put(bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(al_at(h0, 1), al_map_get_or(bound, "__xaf_fn_tparams__", {}))) if (al_equal(hn, "impl") and
        pairp(tail(hdr)) and
        al_eq(al_at(h0, 0), sym("list")) and
        pairp(al_at(h0, 1))) else bound))
    chg, ms = xaf_xform_trait_members(members, b0, flags, None, None)
    return xaf_ret_list_if(chg, cons(head(items), xaf_append(hdr, ms)), al_at(nd, 2), nd)

# Top-level CST node transformer; folds discovered templates in preorder before descending.
def xaf_xform_node(nd, bound, flags):
    if (al_truthy(al_at(flags, 5)) and al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
        head_2 = xaf_item_node(head(al_at(nd, 1)))
        name = xaf_sym_low(head_2)
        if ((name is None) or
            al_truthy(xaf_disc_skip_form_p(name, bound)) or
            al_truthy(xaf_t2_bad_tmpl_head_p(head_2))):
            return xaf_xform_node_inner(nd, bound, flags)
        else:
            folded, result = xaf_try_fold_t2(nd, bound, True)
            if al_truthy(folded):
                return (True, result)
            else:
                return xaf_xform_node_inner(nd, bound, flags)
    else:
        return xaf_xform_node_inner(nd, bound, flags)

# Check whether a head symbol belongs to the skip-untouched special/declaration forms (fast first-byte dispatch).
# local
def xaf_skip_head_p(hn: str, c0: int) -> bool:
    __xar_case_k = c0
    if al_equal(__xar_case_k, 113):
        return (al_equal(hn, "quote") or al_equal(hn, "quasiquote"))
    elif al_equal(__xar_case_k, 117):
        return (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))
    elif al_equal(__xar_case_k, 100):
        return (al_equal(hn, "defmacro") or (al_equal(hn, "defstruct") or al_equal(hn, "data")))
    elif al_equal(__xar_case_k, 95):
        return al_equal(hn, "__xa_vec_lit")
    elif al_equal(__xar_case_k, 115):
        return al_equal(hn, "struct")
    elif al_equal(__xar_case_k, 101):
        return (al_equal(hn, "export") or (al_equal(hn, "extern-c") or al_equal(hn, "export-c")))
    elif al_equal(__xar_case_k, 105):
        return al_equal(hn, "import")
    elif al_equal(__xar_case_k, 108):
        return al_equal(hn, "law")
    elif al_equal(__xar_case_k, 98):
        return al_equal(hn, "bidi-law")
    elif al_equal(__xar_case_k, 118):
        return al_equal(hn, "verify-theorem")
    else:
        return None

# Transform a normal function-call list node, skipping head inspection and `xaf-finish-list-node` in standard mode.
# local
def xaf_xform_call_default(nd, items, bound, flags):
    if ((not al_truthy(al_at(flags, 4))) and
        (not al_eq(al_at(xaf_item_node(head(items)), 0), sym("list")))):
        chg, xs2 = xaf_xform_items(tail(items), bound, flags)
        if al_truthy(chg):
            return (True, xaf_mk_list_node(cons(head(items), xs2), al_at(nd, 2)))
        else:
            return (None, nd)
    else:
        chg, xs2 = xaf_xform_items(items, bound, flags)
        return xaf_finish_list_node(chg, xs2, al_at(nd, 2), nd, bound, flags)

# Recognize a `def` or `lambda` parameter-list node: a parenthesized list, `nil`, or a bare rest symbol.
# local
def xaf_param_spec_node_p(nd):
    return (True if al_eq(al_at(nd, 0), sym("list")) else xaf_is_sym_node(nd))

# Extend `bmap` with all parameter names from a list, empty `nil`, or bare rest-symbol parameter spec.
# local
def xaf_bind_param_spec(nd, bmap):
    if al_eq(al_at(nd, 0), sym("list")):
        return xaf_bind_params_map(al_at(nd, 1), bmap)
    elif al_truthy(xaf_is_sym_node(nd)):
        s = al_at(nd, 2)
        if al_equal(s, "nil"):
            return bmap
        else:
            return map_put(bmap, s, True)
    else:
        return bmap

# Dispatch lexical-scope-aware AST transformations across all Alien special forms and function calls.
def xaf_xform_node_inner(nd, bound, flags):
    k = al_at(nd, 0)
    if (not al_eq(k, sym("list"))):
        return (None, nd)
    else:
        items = al_at(nd, 1)
        if (items is None):
            return (None, nd)
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if ((hn is None) or al_num_eq(al_len(hn), 0)):
                return xaf_xform_call_default(nd, items, bound, flags)
            else:
                c0 = al_at(hn, 0)
                if (al_truthy(xaf_skip_head_p(hn, c0)) or
                    al_truthy(xaf_is_user_mac_p(hn, bound)) or
                    (al_truthy(al_at(flags, 4)) and
                        (al_equal(hn, "requires") or
                            al_equal(hn, "ensures") or
                            al_equal(hn, "decreases") or
                            al_equal(hn, "invariant") or
                            al_truthy(xaf_is_t1_active_head_p(hn, bound))))):
                    return (None, nd)
                else:
                    __xar_case_k = c0
                    if al_equal(__xar_case_k, 100):
                        if (al_truthy(xaf_defun_head_p(hn)) and
                            (xaf_list_len(items) >= 4) and
                            al_truthy(xaf_param_spec_node_p(xaf_item_node(nth(2, items))))):
                            hdr_nd = xaf_item_node(head(tail(items)))
                            p_nd = xaf_item_node(nth(2, items))
                            b1 = (
                                map_put(bound, "__xaf_fn_tparams__", xaf_bind_tparams_map(tail(al_at(hdr_nd, 1)), al_map_get_or(bound, "__xaf_fn_tparams__", {})))
                                if (al_eq(al_at(hdr_nd, 0), sym("list")) and
                                    pairp(al_at(hdr_nd, 1)) and
                                    pairp(tail(al_at(hdr_nd, 1))))
                                else bound
                            )
                            b2 = xaf_bind_param_spec(p_nd, b1)
                            hdr, rest1 = xaf_skip_defun_header(tail(tail(tail(items))))
                            ctrs, body = xaf_skip_defun_contracts(rest1, None)
                            chg, body2 = xaf_xform_items(body, b2, flags)
                            return xaf_ret_list_if(chg, cons(
                                head(items),
                                cons(head(tail(items)), cons(nth(2, items), xaf_append(hdr, xaf_append(ctrs, body2))))
                            ), al_at(nd, 2), nd)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 109):
                        if (al_equal(hn, "module") and (xaf_list_len(items) >= 3)):
                            modn = xaf_sym_low(xaf_item_node(head(tail(items))))
                            mmacs = xaf_collect_mod_macs(tail(tail(items)), None)
                            mtypes = bound.get("__xaf_mtypes__")
                            mb00 = xaf_add_mac_names(None, mmacs, bound)
                            mb0 = (
                                map_put(mb00, "__xaf_types__", mtypes.get(modn))
                                if ((not (modn is None)) and (not (mtypes is None)) and (modn in mtypes))
                                else mb00
                            )
                            if al_truthy(al_at(flags, 4)):
                                mmods = bound.get("__xaf_mmods__")
                                mexports = bound.get("__xaf_mexports__")
                                ftd = bound.get("__xaf_file_topdefs__")
                                mfctx = xaf_build_fold_ctx_init(tail(tail(items)), True, ftd)
                                maconf = xaf_collect_alias_conflicts(tail(tail(items)), mmods, {})
                                mb = map_put(mb0, "__xaf_fold_ctx__", mfctx)
                                chg, b2 = xaf_xform_scope_items(tail(tail(items)), mb, flags, mmods, mexports, maconf, None, None)
                                return xaf_ret_list_if(chg, cons(head(items), cons(head(tail(items)), b2)), al_at(nd, 2), nd)
                            else:
                                chg, b2 = xaf_xform_decl_items(tail(tail(items)), mb0, flags, None, None)
                                return xaf_ret_list_if(chg, cons(head(items), cons(head(tail(items)), b2)), al_at(nd, 2), nd)
                        elif (al_equal(hn, "mv-let") and
                            (xaf_list_len(items) >= 4) and
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                            vitems = al_at(xaf_item_node(head(tail(items))), 1)
                            b2 = xaf_bind_params_map(vitems, bound)
                            chg1, p2 = xaf_xform_node(xaf_item_node(nth(2, items)), bound, flags)
                            chg2, bd2 = xaf_xform_items(tail(tail(tail(items))), b2, flags)
                            return xaf_finish_list_node((chg1 if al_truthy(chg1) else chg2), cons(head(items), cons(head(tail(items)), cons(xaf_item_with_node(nth(2, items), p2), bd2))), al_at(nd, 2), nd, bound, flags)
                        elif (al_equal(hn, "match") and (xaf_list_len(items) >= 2)):
                            chg1, s2 = xaf_xform_node(xaf_item_node(head(tail(items))), bound, flags)
                            chg2, c2 = xaf_xform_match_cls(tail(tail(items)), bound, flags, None, None)
                            return xaf_finish_list_node((chg1 if al_truthy(chg1) else chg2), cons(head(items), cons(xaf_item_with_node(head(tail(items)), s2), c2)), al_at(nd, 2), nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 108):
                        if ((al_equal(hn, "let") or al_equal(hn, "let*")) and (xaf_list_len(items) >= 3)):
                            return xaf_xform_let_form(nd, hn, bound, flags)
                        elif (al_equal(hn, "lambda") and
                            (xaf_list_len(items) >= 3) and
                            al_truthy(xaf_param_spec_node_p(xaf_item_node(head(tail(items)))))):
                            b2 = xaf_bind_param_spec(xaf_item_node(head(tail(items))), bound)
                            lhdr, lbody = xaf_skip_lambda_header(tail(tail(items)))
                            chg, bd2 = xaf_xform_items(lbody, b2, flags)
                            return xaf_finish_list_node(chg, cons(head(items), cons(head(tail(items)), xaf_append(lhdr, bd2))), al_at(nd, 2), nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 112):
                        if (al_equal(hn, "par-let") and (xaf_list_len(items) >= 3)):
                            return xaf_xform_let_form(nd, hn, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 98):
                        if (al_equal(hn, "bind") and
                            (xaf_list_len(items) >= 4) and
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                            vitems = al_at(xaf_item_node(head(tail(items))), 1)
                            b2 = xaf_bind_params_map(vitems, bound)
                            chg1, p2 = xaf_xform_node(xaf_item_node(nth(2, items)), bound, flags)
                            chg2, bd2 = xaf_xform_items(tail(tail(tail(items))), b2, flags)
                            return xaf_finish_list_node((chg1 if al_truthy(chg1) else chg2), cons(head(items), cons(head(tail(items)), cons(xaf_item_with_node(nth(2, items), p2), bd2))), al_at(nd, 2), nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 105):
                        if al_equal(hn, "if"):
                            return xaf_xform_if_form(nd, bound, flags)
                        elif (al_equal(hn, "impl") and (bound.get(hn) is None) and (xaf_list_len(items) >= 2)):
                            return xaf_xform_trait_impl_form(nd, hn, items, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 116):
                        if (al_equal(hn, "trait") and (bound.get(hn) is None) and (xaf_list_len(items) >= 2)):
                            return xaf_xform_trait_impl_form(nd, hn, items, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 99):
                        if al_equal(hn, "cond"):
                            chg, cls2 = xaf_xform_clauses(None, tail(items), bound, flags, None, None)
                            return xaf_finish_list_node(chg, cons(head(items), cls2), al_at(nd, 2), nd, bound, flags)
                        elif (al_equal(hn, "case") and (xaf_list_len(items) >= 2)):
                            chg1, k2 = xaf_xform_node(xaf_item_node(head(tail(items))), bound, flags)
                            chg2, c2 = xaf_xform_clauses(True, tail(tail(items)), bound, flags, None, None)
                            return xaf_finish_list_node((chg1 if al_truthy(chg1) else chg2), cons(head(items), cons(xaf_item_with_node(head(tail(items)), k2), c2)), al_at(nd, 2), nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 114):
                        if al_equal(hn, "recv-match"):
                            chg, c2 = xaf_xform_match_cls(tail(items), bound, flags, None, None)
                            return xaf_finish_list_node(chg, cons(head(items), c2), al_at(nd, 2), nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 45):
                        if (al_equal(hn, "->>") and pairp(tail(items))):
                            chg1, init2 = xaf_xform_node(xaf_item_node(head(tail(items))), bound, flags)
                            chg2, steps2 = xaf_xform_thread_steps(tail(tail(items)), bound, flags, None, None)
                            return xaf_finish_list_node((chg1 if al_truthy(chg1) else chg2), cons(
                                head(items),
                                cons(
                                    (xaf_item_with_node(head(tail(items)), init2) if al_truthy(chg1) else head(tail(items))),
                                    steps2
                                )
                            ), al_at(nd, 2), nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    elif al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 111):
                        if (al_truthy(al_at(flags, 3)) and
                            (al_equal(hn, "and") or al_equal(hn, "or")) and
                            (not (hn in bound)) and
                            pairp(tail(items))):
                            achg, a2 = xaf_xform_items(tail(items), bound, flags)
                            fchg, flat_a, ftrail = xaf_flatten_andor_items(a2, hn, None, None, al_at(nd, 2), None)
                            return xaf_finish_list_node((achg if al_truthy(achg) else fchg), cons(head(items), flat_a), ftrail, nd, bound, flags)
                        else:
                            return xaf_xform_call_default(nd, items, bound, flags)
                    else:
                        return xaf_xform_call_default(nd, items, bound, flags)

# Splice nested same-operator `(and ...)` or `(or ...)` children while preserving comments and skipping 0-arg forms.
def xaf_flatten_andor_items(items, op, acc, acc_trail, orig_trail, chg):
    if (items is None):
        return (chg, reverse(acc), xaf_append(acc_trail, orig_trail))
    else:
        it = head(items)
        nd = xaf_item_node(it)
        if (al_equal(xaf_list_head_low(nd), op) and pairp(tail(al_at(nd, 1)))):
            cargs = tail(al_at(nd, 1))
            lead = xaf_append(xaf_strip_blank_triv(xaf_item_triv(it), None), xaf_item_extra_cmts(head(al_at(nd, 1))))
            eol = xaf_item_eol(it)
            cargs2 = (cargs if (lead is None) else cons(xaf_prepend_triv_to_item(lead, head(cargs)), tail(cargs)))
            ctrail0 = xaf_strip_blank_triv(al_at(nd, 2), None)
            ctrail = (xaf_append(ctrail0, [cons(sym("cmt"), eol)]) if (al_len(eol) > 0) else ctrail0)
            rem = tail(items)
            if (pairp(rem) and (not (ctrail is None))):
                return xaf_flatten_andor_items(cons(xaf_prepend_triv_to_item(ctrail, head(rem)), tail(rem)), op, xaf_rev_append(cargs2, acc), acc_trail, orig_trail, True)
            else:
                return xaf_flatten_andor_items(rem, op, xaf_rev_append(cargs2, acc), xaf_append(acc_trail, ctrail), orig_trail, True)
        else:
            return xaf_flatten_andor_items(tail(items), op, cons(it, acc), acc_trail, orig_trail, chg)

# Scan string literal state across [i, end)
# Count leading ASCII space characters on a line to compute relative indentation shifts.
def xaf_count_lead_spaces(s, i, n):
    if (i >= n):
        return 0
    elif al_num_eq(al_at(s, i), 32):
        return al_wrap((1 + xaf_count_lead_spaces(s, al_wrap((i + 1)), n)))
    else:
        return 0

# Shift indentation of subsequent lines in a verbatim span while leaving multi-line string/|symbol| bodies untouched.
def xaf_reindent_lines(s, i, n, delta, instr, acc):
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        nl = bytes_find_byte(s, i, 10)
        lend = (n if (nl < 0) else nl)
        nxt = (n if (nl < 0) else al_wrap((nl + 1)))
        line = al_sub(s, i, lend)
        nl_s = ("" if (nl < 0) else "\n")
        instr2 = xaf_scan_mode(s, i, lend, instr, None)
        if (al_truthy(xaf_lit_p(instr)) or al_num_eq(al_len(line), 0)):
            return xaf_reindent_lines(s, nxt, n, delta, instr2, cons((line + nl_s), acc))
        else:
            lsp = xaf_count_lead_spaces(s, i, lend)
            nind = al_wrap((lsp + delta))
            cind = (0 if (nind < 0) else nind)
            rest = al_sub(s, al_wrap((i + lsp)), lend)
            return xaf_reindent_lines(s, nxt, n, delta, instr2, cons((xaf_spaces(cind) + rest + nl_s), acc))

# Emit an untouched source span verbatim, reindenting continuation lines only when its starting column changed.
def xaf_reindent_span(src, st, en, old_col, new_col):
    raw = al_sub(src, st, en)
    if (al_num_eq(old_col, new_col) or (not al_truthy(xaf_has_nl(raw)))):
        return raw
    else:
        nl = bytes_find_byte(raw, 0, 10)
        first = al_sub(raw, 0, al_wrap((nl + 1)))
        instr1 = xaf_scan_mode(raw, 0, nl, None, None)
        delta = al_wrap((new_col - old_col))
        return (first + xaf_reindent_lines(raw, al_wrap((nl + 1)), al_len(raw), delta, instr1, None))

# Render leading blank lines and `;` comments aligned to the target column.
def xaf_emit_triv(triv, col, acc):
    if (triv is None):
        return bytes_concat(reverse(acc))
    else:
        t0 = head(triv)
        if al_eq(head(t0), sym("blank")):
            return xaf_emit_triv(tail(triv), col, cons("\n", acc))
        else:
            return xaf_emit_triv(tail(triv), col, cons((xaf_spaces(col) + tail(t0) + "\n"), acc))

# Close a formatted S-expression, breaking onto a new indented line if trailing comments are present.
def xaf_emit_close(body_s, trail, col):
    tr_s = xaf_emit_triv(xaf_strip_blank_triv(trail, None), col, None)
    need_nl = (True if (al_len(tr_s) > 0) else xaf_has_trailing_line_cmt(body_s))
    if al_truthy(need_nl):
        return (body_s + "\n" + tr_s + xaf_spaces(col) + ")")
    else:
        return (body_s + ")")

# Emit a CST item's node followed by any attached same-line EOL comment.
def xaf_emit_item_body(src, it, col):
    s = xaf_emit_node(src, xaf_item_node(it), col)
    eol = xaf_item_eol(it)
    if (al_len(eol) > 0):
        return (s + " " + eol)
    else:
        return s

# Render a sequence of CST items one per line aligned to a common column.
def xaf_emit_lines_loop(src, items, col, acc):
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        it = head(items)
        tr = xaf_emit_triv(xaf_item_triv(it), col, None)
        bs = xaf_emit_item_body(src, it, col)
        sep = ("" if (tail(items) is None) else "\n")
        return xaf_emit_lines_loop(src, tail(items), col, cons((tr + xaf_spaces(col) + bs + sep), acc))

# Render `let`/`let*` binding pairs aligned under the opening binding paren, keeping comments intact.
def xaf_emit_let_bnds(src, bitems, bcol, acc, firstp):
    if (bitems is None):
        return bytes_concat(reverse(acc))
    else:
        it = head(bitems)
        tr = xaf_emit_triv(xaf_item_triv(it), bcol, None)
        bs = xaf_emit_item_body(src, it, bcol)
        sep = ("" if (tail(bitems) is None) else "\n")
        if (al_truthy(firstp) and al_num_eq(al_len(tr), 0)):
            return xaf_emit_let_bnds(src, tail(bitems), bcol, cons((bs + sep), acc), None)
        else:
            pfx = (("\n" + tr + xaf_spaces(bcol)) if al_truthy(firstp) else (tr + xaf_spaces(bcol)))
            return xaf_emit_let_bnds(src, tail(bitems), bcol, cons((pfx + bs + sep), acc), None)

# Render one `cond` clause inline if short and comment-free, otherwise as a multi-line indented block.
def xaf_emit_cond_clause(src, ci, col):
    cnd = xaf_item_node(ci)
    tr = xaf_emit_triv(xaf_item_triv(ci), col, None)
    eol = xaf_item_eol(ci)
    eol_s = ((" " + eol) if (al_len(eol) > 0) else "")
    if (not al_eq(al_at(cnd, 0), sym("list"))):
        return (tr + xaf_spaces(col) + xaf_emit_node(src, cnd, col) + eol_s)
    else:
        citems = al_at(cnd, 1)
        if ((citems is None) or (xaf_node_start(cnd) >= 0)):
            return (tr + xaf_spaces(col) + xaf_emit_node(src, cnd, col) + eol_s)
        elif al_num_eq(xaf_list_len(citems), 2):
            t_it = head(citems)
            b_it = head(tail(citems))
            t_tr = xaf_strip_blank_triv(xaf_item_triv(t_it), None)
            ts = xaf_emit_item_body(src, t_it, al_wrap((col + 1)))
            b_tr = xaf_item_triv(b_it)
            bs_inline = xaf_emit_item_body(src, b_it, (col + 2 + al_len(ts)))
            inline_ok = (
                al_bool((t_tr is None)) and
                (
                    al_bool((b_tr is None)) and
                    (
                        al_bool((al_at(cnd, 2) is None)) and
                        (
                            al_bool((not al_truthy(xaf_has_nl(ts)))) and
                            (
                                al_bool((not al_truthy(xaf_has_trailing_line_cmt(ts)))) and
                                (
                                    al_bool((not al_truthy(xaf_has_nl(bs_inline)))) and
                                    (
                                        al_bool((not al_truthy(xaf_has_trailing_line_cmt(bs_inline)))) and
                                        al_bool(((col + 3 + al_len(ts) + al_len(bs_inline)) <= 78))
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(inline_ok):
                return (tr + xaf_spaces(col) + "(" + ts + " " + bs_inline + ")" + eol_s)
            else:
                bcol = al_wrap((col + 1))
                ttr_s = xaf_emit_triv(t_tr, bcol, None)
                t_hdr = (("(" + ts) if (t_tr is None) else ("(\n" + ttr_s + xaf_spaces(bcol) + ts))
                btr_s = xaf_emit_triv(b_tr, bcol, None)
                bs = xaf_emit_item_body(src, b_it, bcol)
                inner = (t_hdr + "\n" + btr_s + xaf_spaces(bcol) + bs)
                return (tr + xaf_spaces(col) + xaf_emit_close(inner, al_at(cnd, 2), bcol) + eol_s)
        else:
            t_it = head(citems)
            t_tr = xaf_strip_blank_triv(xaf_item_triv(t_it), None)
            bcol = al_wrap((col + 1))
            ts = xaf_emit_item_body(src, t_it, bcol)
            t_hdr = (
                ("(" + ts)
                if (t_tr is None)
                else ("(\n" + xaf_emit_triv(t_tr, bcol, None) + xaf_spaces(bcol) + ts)
            )
            rest_s = xaf_emit_lines_loop(src, tail(citems), bcol, None)
            inner = (t_hdr + "\n" + rest_s)
            return (tr + xaf_spaces(col) + xaf_emit_close(inner, al_at(cnd, 2), bcol) + eol_s)

# Render all clauses of a `cond` form separated by newlines.
def xaf_emit_cond_clauses(src, cls, col, acc):
    if (cls is None):
        return bytes_concat(reverse(acc))
    else:
        s = xaf_emit_cond_clause(src, head(cls), col)
        sep = ("" if (tail(cls) is None) else "\n")
        return xaf_emit_cond_clauses(src, tail(cls), col, cons((s + sep), acc))

# Scan backward for `/` to separate module prefixes from base symbol names.
def xaf_find_last_slash(s, i):
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xaf_find_last_slash(s, al_wrap((i - 1)))

# Strip any `mod/` qualifier from a symbol to recognize aliased Tier 1 layout forms.
def xaf_base_sym_name(hn):
    if (hn is None):
        return None
    else:
        sl = xaf_find_last_slash(hn, al_wrap((al_len(hn) - 1)))
        if (sl < 0):
            return hn
        else:
            return al_sub(hn, al_wrap((sl + 1)), al_len(hn))

# Try rendering call arguments onto one line; return nil if any argument has comments or newlines.
def xaf_emit_inline_args(src, items, col, acc):
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        it = head(items)
        tr = xaf_item_triv(it)
        eol = xaf_item_eol(it)
        s = xaf_emit_node(src, xaf_item_node(it), col)
        if ((not (tr is None)) or (al_len(eol) > 0) or al_truthy(xaf_has_nl(s))):
            return None
        else:
            return xaf_emit_inline_args(src, tail(items), (col + 1 + al_len(s)), cons((" " + s), acc))

# Render a function definition's optional `-> RetType` and `!cap` annotations inline when single-line, or cleanly aligned when multiline.
def xaf_emit_defun_hdr(src, hdr, col, hdr_col):
    if (hdr is None):
        return ""
    else:
        hs = xaf_emit_inline_args(src, hdr, hdr_col, None)
        if (not (hs is None)):
            return hs
        else:
            hcol = al_wrap((col + 2))
            a_it = head(hdr)
            if (pairp(tail(hdr)) and
                al_equal(xaf_sym_low(xaf_item_node(a_it)), "->") and
                al_num_eq(al_len(xaf_item_eol(a_it)), 0) and
                (xaf_item_triv(head(tail(hdr))) is None)):
                a_tr = xaf_emit_triv(xaf_item_triv(a_it), hcol, None)
                r_s = xaf_emit_item_body(src, head(tail(hdr)), al_wrap((hcol + 3)))
                rest = tail(tail(hdr))
                rest_s = ("" if (rest is None) else ("\n" + xaf_emit_lines_loop(src, rest, hcol, None)))
                return ("\n" + a_tr + xaf_spaces(hcol) + "-> " + r_s + rest_s)
            else:
                return ("\n" + xaf_emit_lines_loop(src, hdr, hcol, None))

# Render additional `trait` (`:super <arg>`) or parameterized `impl` (`<trait-app>`) header items
# on the opening line when comment-free, breaking to `col + 2` only for leading trivia or prior EOL comments.
# local
def xaf_emit_trait_hdr_rest(src: str, items: list[list[Any]], col: int, cur_col: int, acc: XafStrList) -> str:
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        it = head(items)
        tr = xaf_item_triv(it)
        eol = xaf_item_eol(it)
        need_nl = (al_bool((cur_col < 0)) or al_bool((not (tr is None))))
        icol = (al_wrap((col + 2)) if al_truthy(need_nl) else al_wrap((cur_col + 1)))
        pfx = (("\n" + xaf_emit_triv(tr, icol, None) + xaf_spaces(icol)) if al_truthy(need_nl) else " ")
        bs = xaf_emit_item_body(src, it, icol)
        next_col = (-1 if ((al_len(eol) > 0) or al_truthy(xaf_has_nl(bs))) else al_wrap((icol + al_len(bs))))
        return xaf_emit_trait_hdr_rest(src, tail(items), col, next_col, cons((pfx + bs), acc))

# Wave-T11 trait and impl arm of `xaf-emit-node`: lays out a `trait`/`impl` form's header items and its members,
# keeping the first header item on the head line when it carries no leading trivia.
def xaf_emit_trait_impl(src, hn, args, hd_s, trail, col):
    hdr, members = xaf_split_trait_impl_hdr(hn, args)
    a0 = head(hdr)
    hdr_s = (
        (
            lambda a0_col:
                (
                    lambda a0_s:
                        (
                            lambda end_col:
                                (" " + a0_s + xaf_emit_trait_hdr_rest(src, tail(hdr), col, end_col, None))
                        )((
                                -1
                                if ((al_len(xaf_item_eol(a0)) > 0) or al_truthy(xaf_has_nl(a0_s)))
                                else al_wrap((a0_col + al_len(a0_s)))
                            ))
                )(xaf_emit_item_body(src, a0, a0_col))
        )((col + al_len(hn) + 2))
        if (xaf_item_triv(a0) is None)
        else xaf_emit_trait_hdr_rest(src, hdr, col, -1, None)
    )
    rest_s = (
        ""
        if (members is None)
        else ("\n" + xaf_emit_lines_loop(src, members, al_wrap((col + 2)), None))
    )
    return xaf_emit_close(("(" + hd_s + hdr_s + rest_s), trail, al_wrap((col + 2)))

# Pretty-print a CST node: verbatim-reindent unmodified spans and lay out rewritten forms cleanly.
def xaf_emit_node(src, nd, col):
    st = xaf_node_start(nd)
    if (st >= 0):
        return xaf_reindent_span(src, st, xaf_node_end(nd), xaf_node_col(nd), col)
    else:
        k = al_at(nd, 0)
        if al_eq(k, sym("atom")):
            return al_at(nd, 1)
        elif al_eq(k, sym("quote")):
            qi = al_at(nd, 2)
            qtr = xaf_strip_blank_triv(xaf_item_triv(qi), None)
            if (qtr is None):
                return (al_at(nd, 1) + xaf_emit_item_body(src, qi, al_wrap((col + al_len(al_at(nd, 1))))))
            else:
                return (al_at(nd, 1) + "\n" + xaf_emit_triv(qtr, col, None) + xaf_spaces(col) + xaf_emit_item_body(src, qi, col))
        elif al_eq(k, sym("dot")):
            items = al_at(nd, 1)
            tail_it = al_at(nd, 2)
            trail = al_at(nd, 3)
            inl_hd = (xaf_emit_inline_args(src, items, al_wrap((col + 1)), None) if (trail is None) else None)
            t_tr = xaf_item_triv(tail_it)
            t_eol = xaf_item_eol(tail_it)
            t_s = (
                xaf_emit_node(src, xaf_item_node(tail_it), (col + 4 + al_len(inl_hd)))
                if ((not (inl_hd is None)) and (t_tr is None) and al_num_eq(al_len(t_eol), 0))
                else None
            )
            if ((not (inl_hd is None)) and
                (not (t_s is None)) and
                (not al_truthy(xaf_has_nl(t_s))) and
                ((col + 5 + al_len(inl_hd) + al_len(t_s)) <= 80)):
                return ("(" + al_sub(inl_hd, 1, al_len(inl_hd)) + " . " + t_s + ")")
            else:
                bcol = al_wrap((col + 2))
                hd_s = xaf_emit_lines_loop(src, items, bcol, None)
                t_tr_s = xaf_emit_triv(t_tr, bcol, None)
                t_bs = xaf_emit_item_body(src, tail_it, al_wrap((bcol + 2)))
                return xaf_emit_close(("(\n" + hd_s + "\n" + t_tr_s + xaf_spaces(bcol) + ". " + t_bs), trail, bcol)
        elif al_eq(k, sym("vec")):
            items = al_at(nd, 1)
            trail = al_at(nd, 2)
            if (items is None):
                return xaf_emit_close("#(", trail, al_wrap((col + 2)))
            else:
                inl = (xaf_emit_inline_args(src, items, al_wrap((col + 2)), None) if (trail is None) else None)
                if ((not (inl is None)) and ((col + 2 + al_len(inl)) <= 78)):
                    return ("#(" + al_sub(inl, 1, al_len(inl)) + ")")
                else:
                    return xaf_emit_close(("#(\n" + xaf_emit_lines_loop(src, items, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
        elif al_eq(k, sym("list")):
            items = al_at(nd, 1)
            trail = al_at(nd, 2)
            if (items is None):
                return xaf_emit_close("(", trail, al_wrap((col + 2)))
            else:
                hd_it = head(items)
                hd_nd = xaf_item_node(hd_it)
                hn = xaf_sym_low(hd_nd)
                args = tail(items)
                hd_s = xaf_emit_node(src, hd_nd, al_wrap((col + 1)))
                if al_truthy(xaf_item_has_cmts_p(hd_it)):
                    hd_tr = xaf_strip_blank_triv(xaf_item_triv(hd_it), None)
                    hd_b = xaf_emit_item_body(src, hd_it, (al_wrap((col + 1)) if (hd_tr is None) else al_wrap((col + 2))))
                    pfx = (
                        ("(" + hd_b)
                        if (hd_tr is None)
                        else ("(\n" + xaf_emit_triv(hd_tr, al_wrap((col + 2)), None) + xaf_spaces(al_wrap((col + 2))) + hd_b)
                    )
                    rest_s = ("" if (args is None) else ("\n" + xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)))
                    return xaf_emit_close((pfx + rest_s), trail, al_wrap((col + 2)))
                elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                    pairp(args) and
                    pairp(tail(args)) and
                    al_eq(al_at(xaf_item_node(head(args)), 0), sym("list"))):
                    bnds_it = head(args)
                    bnds_nd = xaf_item_node(bnds_it)
                    bitems = al_at(bnds_nd, 1)
                    bnds_tr = xaf_strip_blank_triv(xaf_item_triv(bnds_it), None)
                    bnds_eol = xaf_item_eol(bnds_it)
                    bnds_eol_s = ((" " + bnds_eol) if (al_len(bnds_eol) > 0) else "")
                    bcol = ((col + al_len(hn) + 3) if (bnds_tr is None) else al_wrap((col + 3)))
                    bstr = (
                        xaf_emit_close("(", al_at(bnds_nd, 2), bcol)
                        if (bitems is None)
                        else xaf_emit_close(("(" + xaf_emit_let_bnds(src, bitems, bcol, None, True)), al_at(bnds_nd, 2), bcol)
                    )
                    body_s = xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None)
                    inner = (
                        ("(" + hd_s + " " + bstr + bnds_eol_s + "\n" + body_s)
                        if (bnds_tr is None)
                        else ("(" + hd_s + "\n" + xaf_emit_triv(bnds_tr, al_wrap((col + 2)), None) + xaf_spaces(al_wrap((col + 2))) + bstr + bnds_eol_s + "\n" + body_s)
                    )
                    return xaf_emit_close(inner, trail, al_wrap((col + 2)))
                elif (al_equal(hn, "->>") and pairp(args)):
                    init_it = head(args)
                    steps = tail(args)
                    init_tr = xaf_strip_blank_triv(xaf_item_triv(init_it), None)
                    init_s = xaf_emit_item_body(src, init_it, al_wrap((col + 5)))
                    if (steps is None):
                        if (init_tr is None):
                            return xaf_emit_close(("(->> " + init_s), trail, al_wrap((col + 2)))
                        else:
                            return xaf_emit_close(("(->>\n" + xaf_emit_triv(init_tr, al_wrap((col + 2)), None) + xaf_spaces(al_wrap((col + 2))) + xaf_emit_item_body(src, init_it, al_wrap((col + 2)))), trail, al_wrap((col + 2)))
                    else:
                        st_s = xaf_emit_lines_loop(src, steps, al_wrap((col + 2)), None)
                        hdr = (
                            ("(->> " + init_s + "\n")
                            if ((init_tr is None) and (not al_truthy(xaf_has_nl(init_s))))
                            else ("(->>\n" + xaf_emit_triv(init_tr, al_wrap((col + 2)), None) + xaf_spaces(al_wrap((col + 2))) + xaf_emit_item_body(src, init_it, al_wrap((col + 2))) + "\n")
                        )
                        return xaf_emit_close((hdr + st_s), trail, al_wrap((col + 2)))
                elif al_equal(hn, "cond"):
                    if (args is None):
                        return xaf_emit_close("(cond", trail, al_wrap((col + 2)))
                    else:
                        cs = xaf_emit_cond_clauses(src, args, al_wrap((col + 2)), None)
                        return xaf_emit_close(("(cond\n" + cs), trail, al_wrap((col + 2)))
                elif (al_equal(hn, "if") and (xaf_list_len(args) >= 2)):
                    t_it = head(args)
                    t_s = xaf_emit_item_body(src, t_it, al_wrap((col + 4)))
                    t_tr = xaf_strip_blank_triv(xaf_item_triv(t_it), None)
                    b_s = xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None)
                    hdr = (
                        ("(if " + t_s + "\n")
                        if (t_tr is None)
                        else ("(if\n" + xaf_emit_triv(t_tr, al_wrap((col + 2)), None) + xaf_spaces(al_wrap((col + 2))) + xaf_emit_item_body(src, t_it, al_wrap((col + 2))) + "\n")
                    )
                    return xaf_emit_close((hdr + b_s), trail, al_wrap((col + 2)))
                elif (al_truthy(xaf_defun_head_p(hn)) and
                    (xaf_list_len(args) >= 3) and
                    (not al_truthy(xaf_item_has_cmts_p(head(args)))) and
                    (not al_truthy(xaf_item_has_cmts_p(head(tail(args)))))):
                    hdr, body = xaf_skip_defun_header(tail(tail(args)))
                    nm_col = (col + al_len(hn) + 2)
                    nm_s = xaf_emit_item_body(src, head(args), nm_col)
                    nm_ml = xaf_has_nl(nm_s)
                    ps_col = (al_wrap((col + 2)) if al_truthy(nm_ml) else al_wrap((al_wrap((nm_col + al_len(nm_s))) + 1)))
                    ps_sep = (("\n" + xaf_spaces(ps_col)) if al_truthy(nm_ml) else " ")
                    ps_s = xaf_emit_item_body(src, head(tail(args)), ps_col)
                    hdr_col = (
                        al_wrap((col + 2))
                        if al_truthy(xaf_has_nl(ps_s))
                        else al_wrap((al_wrap((ps_col + al_len(ps_s))) + 1))
                    )
                    hdr_s = xaf_emit_defun_hdr(src, hdr, col, hdr_col)
                    b_s = xaf_emit_lines_loop(src, body, al_wrap((col + 2)), None)
                    return xaf_emit_close(("(" + hd_s + " " + nm_s + ps_sep + ps_s + hdr_s + "\n" + b_s), trail, al_wrap((col + 2)))
                elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                    (xaf_list_len(args) >= 3) and
                    (not al_truthy(xaf_item_has_cmts_p(head(args))))):
                    vs_s = xaf_emit_item_body(src, head(args), (col + al_len(hn) + 2))
                    pr_it = head(tail(args))
                    pr_s = xaf_emit_item_body(src, pr_it, (col + al_len(hn) + 3 + al_len(vs_s)))
                    b_s = xaf_emit_lines_loop(src, tail(tail(args)), al_wrap((col + 2)), None)
                    hdr = (
                        ("(" + hd_s + " " + vs_s + " " + pr_s + "\n")
                        if ((xaf_item_triv(pr_it) is None) and
                            (not al_truthy(xaf_has_nl(pr_s))) and
                            ((col + al_len(hn) + 4 + al_len(vs_s) + al_len(pr_s)) <= 84))
                        else ("(" + hd_s + " " + vs_s + "\n" + xaf_emit_triv(xaf_item_triv(pr_it), al_wrap((col + 2)), None) + xaf_spaces(al_wrap((col + 2))) + xaf_emit_item_body(src, pr_it, al_wrap((col + 2))) + "\n")
                    )
                    return xaf_emit_close((hdr + b_s), trail, al_wrap((col + 2)))
                elif (al_equal(hn, "lambda") and pairp(args) and (not al_truthy(xaf_item_has_cmts_p(head(args))))):
                    lhdr, lbody = xaf_skip_lambda_header(tail(args))
                    ps_col = (col + al_len(hn) + 2)
                    ps_s = xaf_emit_item_body(src, head(args), ps_col)
                    hdr_col = (
                        al_wrap((col + 2))
                        if al_truthy(xaf_has_nl(ps_s))
                        else al_wrap((al_wrap((ps_col + al_len(ps_s))) + 1))
                    )
                    hdr_s = xaf_emit_defun_hdr(src, lhdr, col, hdr_col)
                    rest_s = ("" if (lbody is None) else ("\n" + xaf_emit_lines_loop(src, lbody, al_wrap((col + 2)), None)))
                    return xaf_emit_close(("(" + hd_s + " " + ps_s + hdr_s + rest_s), trail, al_wrap((col + 2)))
                elif (pairp(args) and
                    (al_equal(hn, "case") or al_equal(hn, "match") or al_equal(hn, "module")) and
                    (not al_truthy(xaf_item_has_cmts_p(head(args))))):
                    a0_s = xaf_emit_item_body(src, head(args), (col + al_len(hn) + 2))
                    rest_s = (
                        ""
                        if (tail(args) is None)
                        else ("\n" + xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None))
                    )
                    return xaf_emit_close(("(" + hd_s + " " + a0_s + rest_s), trail, al_wrap((col + 2)))
                elif (pairp(args) and
                    al_truthy(xaf_trait_impl_head_p(hn)) and
                    al_eq(al_at(xaf_item_node(head(args)), 0), sym("list"))):
                    return xaf_emit_trait_impl(src, hn, args, hd_s, trail, col)
                elif (al_equal(hn, "progn") or al_equal(hn, "with-arena") or al_equal(hn, "recv-match")):
                    if (args is None):
                        return xaf_emit_close(("(" + hd_s), trail, al_wrap((col + 2)))
                    else:
                        return xaf_emit_close(("(" + hd_s + "\n" + xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
                elif al_truthy((
                    lambda bn:
                        (
                            pairp(args) and
                            (
                                al_bool((xaf_list_len(args) >= 3)) and
                                (
                                    al_equal(bn, "if-let") or
                                    (al_equal(bn, "when") or (al_equal(bn, "unless") or al_equal(bn, "when-let")))
                                )
                            )
                        )
                )(xaf_base_sym_name(hn))):
                    a0_it = head(args)
                    a0_s = xaf_emit_item_body(src, a0_it, (col + 2 + al_len(hd_s)))
                    rest_s = xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None)
                    if ((xaf_item_triv(a0_it) is None) and
                        (not al_truthy(xaf_has_nl(a0_s))) and
                        ((col + 3 + al_len(hd_s) + al_len(a0_s)) <= 76)):
                        return xaf_emit_close(("(" + hd_s + " " + a0_s + "\n" + rest_s), trail, al_wrap((col + 2)))
                    else:
                        return xaf_emit_close(("(" + hd_s + "\n" + xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
                else:
                    inl = (
                        xaf_emit_inline_args(src, args, (col + 1 + al_len(hd_s)), None)
                        if ((trail is None) and (not al_truthy(xaf_has_nl(hd_s))))
                        else None
                    )
                    if ((not (inl is None)) and ((col + 2 + al_len(hd_s) + al_len(inl)) <= 80)):
                        return ("(" + hd_s + inl + ")")
                    elif (args is None):
                        return xaf_emit_close(("(" + hd_s), trail, al_wrap((col + 2)))
                    else:
                        a0_it = head(args)
                        a0_s = xaf_emit_item_body(src, a0_it, (col + 2 + al_len(hd_s)))
                        if ((xaf_item_triv(a0_it) is None) and
                            (not al_truthy(xaf_has_nl(a0_s))) and
                            ((col + 3 + al_len(hd_s) + al_len(a0_s)) <= 76)):
                            rest_s = (
                                ""
                                if (tail(args) is None)
                                else ("\n" + xaf_emit_lines_loop(src, tail(args), al_wrap((col + 2)), None))
                            )
                            return xaf_emit_close(("(" + hd_s + " " + a0_s + rest_s), trail, al_wrap((col + 2)))
                        else:
                            return xaf_emit_close(("(" + hd_s + "\n" + xaf_emit_lines_loop(src, args, al_wrap((col + 2)), None)), trail, al_wrap((col + 2)))
        else:
            return ""

# Render top-level CST items as fragments for a single final join with the shebang and trailing trivia.
def xaf_emit_top_loop(src, items, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        tr = xaf_emit_triv(xaf_item_triv(it), 0, None)
        bs = xaf_emit_item_body(src, it, 0)
        return xaf_emit_top_loop(src, tail(items), cons("\n", cons(bs, cons(tr, acc))))

# Join formatted fragments once before checking the output against the compiler reader.
def xaf_emit_checked(src: str, sb_pfx: str, items, trail):
    gitems = xaf_guard_lead_shebang(sb_pfx, items)
    body = xaf_emit_top_loop(src, gitems, [sb_pfx])
    out = bytes_concat(reverse(cons(xaf_emit_triv(trail, 0, None), body)))
    return xaf_checked_out(sb_pfx, out)

# The compiler's own reader (pure builtin try-parse-lisp) is the oracle for what is valid source. Run it inside
# an arena and drop the parsed AST immediately on ok so large files never pin tens of MB on the GC heap.
def xaf_ref_parse(src: str) -> XafParseRes:
    # with-arena
    r = try_parse_lisp(src)
    if al_eq(al_at(r, 0), sym("ok")):
        return cons(True, None)
    else:
        return cons(None, al_at(r, 1))

# Bar-quote a bare atom (escaping '|' and '\') so a leading `#!` symbol cannot become a byte-0 shebang.
def xaf_bar_escape_atom(s: str, i: int, n: int, acc: XafStrList) -> str:
    if (i >= n):
        return bytes_concat(reverse(cons("|", acc)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 124):
            return xaf_bar_escape_atom(s, al_wrap((i + 1)), n, cons("\\|", acc))
        elif al_num_eq(c, 92):
            return xaf_bar_escape_atom(s, al_wrap((i + 1)), n, cons("\\\\", acc))
        else:
            return xaf_bar_escape_atom(s, al_wrap((i + 1)), n, cons(al_sub(s, i, al_wrap((i + 1))), acc))

# Guard the first top-level item against starting at byte offset 0 with `#!` when the input had no shebang.
def xaf_guard_lead_shebang(sb_pfx: str, items):
    if ((al_len(sb_pfx) > 0) or (items is None)):
        return items
    else:
        it = head(items)
        nd = xaf_item_node(it)
        if ((xaf_item_triv(it) is None) and
            al_eq(al_at(nd, 0), sym("atom")) and
            al_truthy((
                lambda raw:
                    (
                        al_bool((al_len(raw) >= 2)) and
                        (al_bool(al_num_eq(al_at(raw, 0), 35)) and al_bool(al_num_eq(al_at(raw, 1), 33)))
                    )
            )(al_at(nd, 1)))):
            raw = al_at(nd, 1)
            qraw = xaf_bar_escape_atom(raw, 0, al_len(raw), ["|"])
            nnd = [sym("atom"), qraw, al_at(nd, 2), -1, -1, 0, True]
            return cons(xaf_mk_item(None, nnd, xaf_item_eol(it)), tail(items))
        else:
            return items

# Advance past ASCII whitespace and `;`-to-newline comments during zero-CST raw prescanning.
# local
def xaf_raw_skip_ws(src: str, i: int, n: int) -> int:
    p = bytes_skip_ws(src, i)
    if (p >= n):
        return n
    elif al_num_eq(al_at(src, p), 59):
        nl = bytes_find_byte(src, al_wrap((p + 1)), 10)
        if (nl < 0):
            return n
        else:
            return xaf_raw_skip_ws(src, al_wrap((nl + 1)), n)
    else:
        return p

# Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, returning `(values ok next-pos)` without CST allocation.
# local
def xaf_raw_skip_balanced(src: str, i: int, n: int, depth: int):
    p = xaf_raw_skip_ws(src, i, n)
    if (p >= n):
        return (None, n)
    else:
        c = al_at(src, p)
        if al_num_eq(c, 41):
            if (depth <= 1):
                return (True, al_wrap((p + 1)))
            else:
                return xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, al_wrap((depth - 1)))
        elif al_num_eq(c, 40):
            return xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, al_wrap((depth + 1)))
        elif (al_num_eq(c, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            return xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, al_wrap((depth + 1)))
        elif (al_num_eq(c, 34) or al_num_eq(c, 124)):
            ok, end_pos, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, c, 0)
            if (ok is None):
                return (None, n)
            else:
                return xaf_raw_skip_balanced(src, end_pos, n, depth)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96)):
            return xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, depth)
        elif al_num_eq(c, 44):
            step = (2 if ((al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64)) else 1)
            return xaf_raw_skip_balanced(src, al_wrap((p + step)), n, depth)
        else:
            end = bytes_scan_atom(src, p)
            return xaf_raw_skip_balanced(src, (al_wrap((p + 1)) if (end <= p) else end), n, depth)

# Skip one single raw datum (used for quoted forms that `xaf-items-have-uq-or-imp-loop` does not descend into).
# local
def xaf_raw_skip_datum(src: str, i: int, n: int):
    p = xaf_raw_skip_ws(src, i, n)
    if (p >= n):
        return (None, n)
    else:
        c = al_at(src, p)
        if al_num_eq(c, 41):
            return (None, p)
        elif al_num_eq(c, 40):
            return xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, 1)
        elif (al_num_eq(c, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            return xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, 1)
        elif (al_num_eq(c, 34) or al_num_eq(c, 124)):
            ok, end_pos, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, c, 0)
            if (ok is None):
                return (None, n)
            else:
                return (True, end_pos)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96)):
            return xaf_raw_skip_datum(src, al_wrap((p + 1)), n)
        elif al_num_eq(c, 44):
            step = (2 if ((al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64)) else 1)
            return xaf_raw_skip_datum(src, al_wrap((p + step)), n)
        else:
            end = bytes_scan_atom(src, p)
            return (True, (al_wrap((p + 1)) if (end <= p) else end))

# Scan a balanced list body (`depth >= 1`) without building CST nodes, tracking whether any unquoted `(import ...)` or non-cap `!Type` appears.
# local
def xaf_scan_uq_and_skip(src: str, i: int, n: int, depth: int, at_head: bool, has_uq: bool):
    p = xaf_raw_skip_ws(src, i, n)
    if (p >= n):
        return (None, n, has_uq)
    else:
        c = al_at(src, p)
        if al_num_eq(c, 41):
            if (depth <= 1):
                return (True, al_wrap((p + 1)), has_uq)
            else:
                return xaf_scan_uq_and_skip(src, al_wrap((p + 1)), n, al_wrap((depth - 1)), None, has_uq)
        elif al_num_eq(c, 40):
            if al_truthy(has_uq):
                ok, end = xaf_raw_skip_balanced(src, al_wrap((p + 1)), n, al_wrap((depth + 1)))
                return (ok, end, True)
            else:
                return xaf_scan_uq_and_skip(src, al_wrap((p + 1)), n, al_wrap((depth + 1)), True, None)
        elif (al_num_eq(c, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            ok, end = xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, 1)
            if (ok is None):
                return (None, n, has_uq)
            else:
                return xaf_scan_uq_and_skip(src, end, n, depth, None, has_uq)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            step = (
                2
                if (al_num_eq(c, 44) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64))
                else 1
            )
            ok, end = xaf_raw_skip_datum(src, al_wrap((p + step)), n)
            if (ok is None):
                return (None, n, has_uq)
            else:
                return xaf_scan_uq_and_skip(src, end, n, depth, None, has_uq)
        elif al_num_eq(c, 34):
            ok, end, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 34, 0)
            if (ok is None):
                return (None, n, has_uq)
            else:
                return xaf_scan_uq_and_skip(src, end, n, depth, None, has_uq)
        elif al_num_eq(c, 124):
            ok, end, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 124, 0)
            if (ok is None):
                return (None, n, has_uq)
            else:
                nuq = (
                    True
                    if al_truthy(has_uq)
                    else (
                        lambda low:
                            al_or(
                                (al_equal(low, "import") if al_truthy(at_head) else None),
                                lambda: (
                                    al_bool((al_len(low) > 1)) and
                                    (al_bool(al_num_eq(al_at(low, 0), 33)) and al_bool((not al_truthy(xaf_cap_sym_p(low)))))
                                )
                            )
                    )(xaf_bar_low(al_sub(src, p, end)))
                )
                if al_truthy(nuq):
                    ok2, end2 = xaf_raw_skip_balanced(src, end, n, depth)
                    return (ok2, end2, True)
                else:
                    return xaf_scan_uq_and_skip(src, end, n, depth, None, None)
        else:
            end = bytes_scan_atom(src, p)
            nuq = (True if al_truthy(has_uq) else (al_bool((not al_truthy(xaf_cap_sym_p(xaf_fast_downcase(al_sub(src, p, end)))))) if (al_num_eq(c, 33) and (al_wrap((end - p)) > 1)) else (al_equal(xaf_fast_downcase(al_sub(src, p, end)), "import") if (al_truthy(at_head) and
                al_num_eq(al_wrap((end - p)), 6) and
                (al_num_eq(c, 105) or al_num_eq(c, 73))) else None)))
            if al_truthy(nuq):
                ok2, end2 = xaf_raw_skip_balanced(src, end, n, depth)
                return (ok2, end2, True)
            else:
                return xaf_scan_uq_and_skip(src, end, n, depth, None, None)

# Extract the lowercased function name (second token or `(name ...)` head) from a raw `(def* ...)` header.
# local
def xaf_raw_peek_defun_name(src: str, i: int, n: int) -> Any:
    p0 = xaf_raw_skip_ws(src, i, n)
    if (p0 >= n):
        return None
    else:
        c0 = al_at(src, p0)
        p = (xaf_raw_skip_ws(src, al_wrap((p0 + 1)), n) if al_num_eq(c0, 40) else p0)
        if (p >= n):
            return None
        else:
            c = al_at(src, p)
            if (al_num_eq(c, 40) or
                al_num_eq(c, 41) or
                al_num_eq(c, 34) or
                al_num_eq(c, 39) or
                al_num_eq(c, 96) or
                al_num_eq(c, 44)):
                return None
            elif al_num_eq(c, 124):
                ok, end, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 124, 0)
                if al_truthy(ok):
                    return xaf_bar_low(al_sub(src, p, end))
                else:
                    return None
            else:
                end = bytes_scan_atom(src, p)
                raw = al_sub(src, p, end)
                if ((al_num_eq(c, 45) or al_num_eq(c, 43) or ((c >= 48) and (c <= 57))) and
                    al_truthy(xaf_atom_is_num_p(raw))):
                    return None
                else:
                    return xaf_fast_downcase(raw)

# Confirm a raw `has-uq` hit on one top-level form at offset `p` via exact CST `xaf-items-have-uq-or-imp-loop` inside an arena.
# local
def xaf_stream_confirm_uq(src: str, p: int, n: int) -> str:
    # with-arena
    st, it, _end, _ls = xaf_parse_one_loop(src, p, n, 0, None, None, None)
    if (not al_eq(st, sym("ok"))):
        return sym("err")
    elif al_truthy(xaf_items_have_uq_or_imp_loop([it], None)):
        return sym("yes")
    else:
        return sym("no")

# Preserve declarations for scope analysis instead of skipping them as raw data.
# local
def xaf_prescan_decl(src: str, pos: int, n: int, decls: list[list[Any]], ldefs: dict[Any, Any], has_uq: bool):
    st, item, end, _ls = xaf_parse_one_loop(src, pos, n, 0, None, None, None)
    if al_eq(st, sym("ok")):
        return xaf_stream_prescan(src, end, n, cons(item, decls), ldefs, has_uq)
    else:
        return (sym("err"), None, ldefs, has_uq)

# Skip a non-declaration list, confirming the first suspected unique type or import against exact CST syntax.
# local
def xaf_prescan_list_body(src: str, start: int, body: int, n: int, decls: list[list[Any]], ldefs: dict[Any, Any], has_uq: bool, scan_uq: bool):
    ok, end, found_uq = xaf_scan_uq_and_skip(src, body, n, 1, None, scan_uq)
    if (ok is None):
        return (sym("err"), None, ldefs, has_uq)
    elif ((not al_truthy(has_uq)) and al_truthy(found_uq)):
        cf = xaf_stream_confirm_uq(src, start, n)
        if al_eq(cf, sym("err")):
            return (sym("err"), None, ldefs, has_uq)
        else:
            return xaf_stream_prescan(src, end, n, decls, ldefs, al_eq(cf, sym("yes")))
    else:
        return xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)

# Pass 1 of streaming formatter: scan top-level forms collecting declaration CST items, local def names, and `!Type`/`import` presence.
# local
def xaf_stream_prescan(src: str, i: int, n: int, decls: list[list[Any]], ldefs: dict[Any, Any], has_uq: bool):
    p = xaf_raw_skip_ws(src, i, n)
    if (p >= n):
        return (sym("ok"), reverse(decls), ldefs, has_uq)
    else:
        c = al_at(src, p)
        if al_num_eq(c, 41):
            return (sym("err"), None, ldefs, has_uq)
        elif (al_num_eq(c, 39) or al_num_eq(c, 96) or al_num_eq(c, 44)):
            step = (
                2
                if (al_num_eq(c, 44) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 64))
                else 1
            )
            ok, end = xaf_raw_skip_datum(src, al_wrap((p + step)), n)
            if (ok is None):
                return (sym("err"), None, ldefs, has_uq)
            else:
                return xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
        elif (al_num_eq(c, 35) and (al_wrap((p + 1)) < n) and al_num_eq(al_at(src, al_wrap((p + 1))), 40)):
            ok, end = xaf_raw_skip_balanced(src, al_wrap((p + 2)), n, 1)
            if (ok is None):
                return (sym("err"), None, ldefs, has_uq)
            else:
                return xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
        elif al_num_eq(c, 34):
            ok, end, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 34, 0)
            if (ok is None):
                return (sym("err"), None, ldefs, has_uq)
            else:
                return xaf_stream_prescan(src, end, n, decls, ldefs, has_uq)
        elif al_num_eq(c, 124):
            ok, end, _ls = xaf_skip_lit_loop(src, al_wrap((p + 1)), n, 124, 0)
            if (ok is None):
                return (sym("err"), None, ldefs, has_uq)
            else:
                nuq = (
                    has_uq
                    if al_truthy(has_uq)
                    else (
                        lambda low:
                            (
                                al_bool((al_len(low) > 1)) and
                                (al_bool(al_num_eq(al_at(low, 0), 33)) and al_bool((not al_truthy(xaf_cap_sym_p(low)))))
                            )
                    )(xaf_bar_low(al_sub(src, p, end)))
                )
                return xaf_stream_prescan(src, end, n, decls, ldefs, nuq)
        elif al_num_eq(c, 40):
            hp = xaf_raw_skip_ws(src, al_wrap((p + 1)), n)
            if (hp >= n):
                return (sym("err"), None, ldefs, has_uq)
            else:
                hc = al_at(src, hp)
                if al_num_eq(hc, 41):
                    return xaf_stream_prescan(src, al_wrap((hp + 1)), n, decls, ldefs, has_uq)
                elif al_num_eq(hc, 124):
                    return xaf_prescan_decl(src, p, n, decls, ldefs, has_uq)
                elif (al_num_eq(hc, 40) or
                    al_num_eq(hc, 34) or
                    al_num_eq(hc, 39) or
                    al_num_eq(hc, 96) or
                    al_num_eq(hc, 44) or
                    (al_num_eq(hc, 35) and (al_wrap((hp + 1)) < n) and al_num_eq(al_at(src, al_wrap((hp + 1))), 40))):
                    return xaf_prescan_list_body(src, p, hp, n, decls, ldefs, has_uq, has_uq)
                else:
                    hend = bytes_scan_atom(src, hp)
                    hlen = al_wrap((hend - hp))
                    hn = xaf_fast_downcase(al_sub(src, hp, hend))
                    if al_equal(hn, "module"):
                        ok, end = xaf_raw_skip_balanced(src, hend, n, 1)
                        if (ok is None):
                            return (sym("err"), None, ldefs, has_uq)
                        elif (al_wrap((al_wrap((end - p)) * 4)) > n):
                            return (sym("fallback"), None, ldefs, has_uq)
                        else:
                            return xaf_prescan_decl(src, p, n, decls, ldefs, has_uq)
                    elif (al_equal(hn, "defmacro") or
                        al_equal(hn, "import") or
                        al_equal(hn, "type") or
                        al_equal(hn, "struct") or
                        al_equal(hn, "defstruct") or
                        al_equal(hn, "data") or
                        al_equal(hn, "trait") or
                        al_equal(hn, "impl")):
                        return xaf_prescan_decl(src, p, n, decls, ldefs, has_uq)
                    elif al_truthy(xaf_defun_head_p(hn)):
                        hp2 = xaf_raw_skip_ws(src, hend, n)
                        poly_hdr = (al_bool((hp2 < n)) and al_bool(al_num_eq(al_at(src, hp2), 40)))
                        fn = xaf_raw_peek_defun_name(src, hend, n)
                        ldefs2 = (ldefs if (fn is None) else map_put(ldefs, fn, True))
                        if al_truthy(poly_hdr):
                            return xaf_prescan_decl(src, p, n, decls, ldefs2, has_uq)
                        else:
                            return xaf_prescan_list_body(src, p, hend, n, decls, ldefs2, has_uq, has_uq)
                    else:
                        nuq0 = (
                            has_uq
                            if al_truthy(has_uq)
                            else (
                                al_bool(al_num_eq(hc, 33)) and
                                (al_bool((hlen > 1)) and al_bool((not al_truthy(xaf_cap_sym_p(hn)))))
                            )
                        )
                        return xaf_prescan_list_body(src, p, hend, n, decls, ldefs, has_uq, nuq0)
        else:
            end = bytes_scan_atom(src, p)
            nuq = (
                has_uq
                if al_truthy(has_uq)
                else (
                    al_bool(al_num_eq(c, 33)) and
                    (
                        al_bool((al_wrap((end - p)) > 1)) and
                        al_bool((not al_truthy(xaf_cap_sym_p(xaf_fast_downcase(al_sub(src, p, end))))))
                    )
                )
            )
            return xaf_stream_prescan(src, end, n, decls, ldefs, nuq)

# Pass 2 of streaming formatter: parse and check one top-level form at a time inside its own small arena.
# local
def xaf_stream_check_loop(src: str, pos: int, n: int, ls: int, b0: dict[Any, Any], flags: list[Any]) -> str:
    step = (
        lambda st, it, next_pos, next_ls:
            ([sym("eof"), next_pos, next_ls] if al_eq(st, sym("eof")) else ([sym("err"), 0, 0] if al_eq(st, sym("err")) else (
                lambda nd:
                    (
                        [sym("ok"), next_pos, next_ls]
                        if al_equal(xaf_list_head_low(nd), "type")
                        else (
                            lambda chg, _nd2:
                                [(sym("changed") if al_truthy(chg) else sym("ok")), next_pos, next_ls]
                        )(*(xaf_xform_node(nd, b0, flags)))
                    )
            )(xaf_item_node(it))))
    )(*(xaf_parse_one_loop(src, pos, n, ls, None, None, None)))
    st = al_at(step, 0)
    if al_eq(st, sym("ok")):
        return xaf_stream_check_loop(src, al_at(step, 1), n, al_at(step, 2), b0, flags)
    elif al_eq(st, sym("eof")):
        return sym("clean")
    elif al_eq(st, sym("changed")):
        return sym("changed")
    else:
        return sym("err")

# Format already-parsed CST items (building scope tables, transforming, emitting, and checking rewritten output).
# local
def xaf_format_parsed(src: str, flags: list[Any], items, trail):
    sb_pfx = al_sub(src, 0, xaf_shebang_end(src))
    has_uq = xaf_items_have_uq_or_imp_loop(items, None)
    init_b = (map_put({}, "__xaf_uq_file__", True) if al_truthy(has_uq) else {})
    b0, mmods, mexports = xaf_collect_macros_with_mods(items, init_b)
    if al_truthy(al_vec_get_or(flags, 4, None)):
        fctx0 = xaf_build_fold_ctx_init(items, None, None)
        aconf = xaf_collect_alias_conflicts(items, mmods, {})
        tim = xaf_collect_trait_impl_defs(items, {})
        b0t = (b0 if al_num_eq(al_len(tim), 0) else map_put(b0, "__xaf_tim_defs__", tim))
        b1 = map_put(map_put(map_put(map_put(b0t, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", al_at(fctx0, 2)), "__xaf_fold_ctx__", fctx0)
        chg, items2 = xaf_xform_scope_items(items, b1, flags, mmods, mexports, aconf, None, None)
        if (not al_truthy(chg)):
            return (True, None, src)
        else:
            return xaf_emit_checked(src, sb_pfx, items2, trail)
    else:
        chg, items2 = xaf_xform_decl_items(items, b0, flags, None, None)
        if (not al_truthy(chg)):
            return (True, None, src)
        else:
            return xaf_emit_checked(src, sb_pfx, items2, trail)

# Parse, collect scope/macro tables, transform, emit, and re-parse-check a source string.
def xaf_format_checked(src: str, flags: list[Any]):
    ok, items, trail = xaf_parse_cst(src)
    if (ok is None):
        return (None, ("internal reader disagreement (parse-lisp accepts this source): " + items), None)
    else:
        return xaf_format_parsed(src, flags, items, trail)

# Run full-file CST formatting inside an arena, deferring `xaf-ref-parse` to syntax-error fallback and rewritten-output validation.
# local
def xaf_format_full(src: str, flags: list[Any]):
    res = (
        lambda ok, items, trail:
            (
                [sym("parse-err"), items, None]
                if (ok is None)
                else (lambda fok, chg, out: [fok, chg, out])(*(xaf_format_parsed(src, flags, items, trail)))
            )
    )(*(xaf_parse_cst(src)))
    if al_eq(al_at(res, 0), sym("parse-err")):
        ref = xaf_ref_parse(src)
        if al_truthy(head(ref)):
            return (None, ("internal reader disagreement (parse-lisp accepts this source): " + al_at(res, 1)), None)
        else:
            return (None, tail(ref), None)
    else:
        return (al_at(res, 0), al_at(res, 1), al_at(res, 2))

# Verify rewritten output still parses and preserves the exact byte-0 shebang prefix (fail closed).
def xaf_checked_out(sb_pfx: str, out: str):
    chk = xaf_ref_parse(out)
    out_sb = al_sub(out, 0, xaf_shebang_end(out))
    if (head(chk) is None):
        return (None, ("internal error: rewritten output does not parse: " + tail(chk)), None)
    elif (not al_equal(out_sb, sb_pfx)):
        return (None, "internal error: rewritten output altered byte-0 shebang prefix", None)
    else:
        return (True, True, out)

# Public formatting pipeline: use per-form arena streaming on large standard-mode inputs, falling back to full-file CST emit on edits or `try-parse-lisp` on parse errors.
def xaf_format_source(src: str, flags: list[Any]):
    n = al_len(src)
    if (al_truthy(al_vec_get_or(flags, 4, None)) or (n <= 4096)):
        return xaf_format_full(src, flags)
    else:
        sb_end = xaf_shebang_end(src)
        start = (
            al_wrap((sb_end - 1))
            if ((sb_end > 0) and al_num_eq(al_at(src, al_wrap((sb_end - 1))), 10))
            else sb_end
        )
        pst, decls, ldefs, has_uq0 = xaf_stream_prescan(src, sb_end, n, None, {}, None)
        if al_eq(pst, sym("err")):
            return xaf_format_full(src, flags)
        elif al_eq(pst, sym("fallback")):
            return xaf_format_full(src, flags)
        else:
            has_uq = (has_uq0 if al_truthy(has_uq0) else xaf_items_have_uq_or_imp_loop(decls, None))
            init_b0 = (map_put({}, "__xaf_uq_file__", True) if al_truthy(has_uq) else {})
            init_b = (map_put(init_b0, "__xaf_ldef_set__", ldefs) if (al_len(ldefs) > 0) else init_b0)
            b0, _mm, _me = xaf_collect_macros_with_mods(decls, init_b)
            res = xaf_stream_check_loop(src, start, n, sb_end, b0, flags)
            if al_eq(res, sym("clean")):
                return (True, None, src)
            else:
                return xaf_format_full(src, flags)

# Lexicographically compare two strings byte-by-byte for deterministic candidate tie-breaking.
def xaf_disc_str_cmp_loop(a: str, b: str, i: int, na: int, nb: int) -> int:
    if ((i >= na) and (i >= nb)):
        return 0
    elif (i >= na):
        return -1
    elif (i >= nb):
        return 1
    else:
        ca = al_at(a, i)
        cb = al_at(b, i)
        if (ca < cb):
            return -1
        elif (ca > cb):
            return 1
        else:
            return xaf_disc_str_cmp_loop(a, b, al_wrap((i + 1)), na, nb)

# Compare two canonical template strings to guarantee deterministic MDL ranking order.
def xaf_disc_str_cmp(a: str, b: str) -> int:
    return xaf_disc_str_cmp_loop(a, b, 0, al_len(a), al_len(b))

# Check that a CLI argument consists solely of ASCII decimal digits.
def xaf_disc_all_digits_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xaf_disc_all_digits_p(s, al_wrap((i + 1)), n)
        else:
            return None

# Parse a bounded non-negative CLI integer (<= 9 digits, rejecting BigInt overflow).
def xaf_disc_parse_nonneg_int(s):
    n = al_len(s)
    if ((n > 0) and (n <= 9) and al_truthy(xaf_disc_all_digits_p(s, 0, n))):
        return (True, al_int(s))
    else:
        return (None, 0)

# Verify that a `--discover-prefix` string contains only printable non-delimiter, non-slash ASCII bytes.
def xaf_disc_valid_prefix_chars_p(s, i, n):
    if (i >= n):
        return True
    else:
        c = al_at(s, i)
        if ((c > 32) and (c < 127) and (not al_truthy(xaf_delim_p(c))) and (not al_num_eq(c, 47))):
            return xaf_disc_valid_prefix_chars_p(s, al_wrap((i + 1)), n)
        else:
            return None

# Validate `--discover-prefix` so generated macro names are legal, non-reserved, non-gensym identifiers.
def xaf_disc_valid_prefix_p(pfx):
    n = al_len(pfx)
    if (al_num_eq(n, 0) or (not al_truthy(xaf_disc_valid_prefix_chars_p(pfx, 0, n)))):
        return None
    else:
        sample = (pfx + "1")
        low = string_downcase(sample)
        return (
            (
                (
                    al_bool((not al_truthy(xaf_t2_reserved_name_p(low)))) and
                    al_bool((not al_truthy(xaf_is_gs_sym_p(low))))
                )
                if al_truthy(xaf_valid_macro_binder_p(low))
                else None
            )
            if (not al_truthy(xaf_atom_is_num_p(sample)))
            else None
        )

# Explicit-stack node counter that stops early once a subtree exceeds the size cap.
def xaf_disc_node_count_loop(stk, acc, cap):
    if (stk is None):
        return acc
    elif (acc > cap):
        return acc
    else:
        nd = head(stk)
        rem = tail(stk)
        k = al_at(nd, 0)
        acc1 = al_wrap((acc + 1))
        if al_eq(k, sym("atom")):
            return xaf_disc_node_count_loop(rem, acc1, cap)
        elif al_eq(k, sym("quote")):
            return xaf_disc_node_count_loop(cons(xaf_item_node(al_at(nd, 2)), rem), acc1, cap)
        elif (al_eq(k, sym("list")) or al_eq(k, sym("vec"))):
            return xaf_disc_node_count_loop(xaf_push_item_nodes(al_at(nd, 1), rem), acc1, cap)
        elif al_eq(k, sym("dot")):
            return xaf_disc_node_count_loop(cons(xaf_item_node(al_at(nd, 2)), xaf_push_item_nodes(al_at(nd, 1), rem)), acc1, cap)
        else:
            return xaf_disc_node_count_loop(rem, acc1, cap)

# Measure AST node count up to a cap to filter out tiny or oversized discovery sites quickly.
def xaf_disc_node_count_capped(nd, cap):
    return xaf_disc_node_count_loop([nd], 0, cap)

# Strip source spans and trivia from a list of CST items.
def xaf_disc_strip_spans_items(items, acc):
    if (items is None):
        return reverse(acc)
    else:
        nd2 = xaf_disc_strip_spans(xaf_item_node(head(items)))
        return xaf_disc_strip_spans_items(tail(items), cons(xaf_mk_item(None, nd2, ""), acc))

# Remove original source spans and comments from a CST node to produce a clean synthetic template.
def xaf_disc_strip_spans(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return [sym("atom"), al_at(nd, 1), al_at(nd, 2), -1, -1, -1, al_at(nd, 6)]
    elif al_eq(k, sym("quote")):
        return [
            sym("quote"),
            al_at(nd, 1),
            xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(al_at(nd, 2))), ""),
            -1,
            -1,
            -1
        ]
    elif al_eq(k, sym("list")):
        return xaf_mk_list_node(xaf_disc_strip_spans_items(al_at(nd, 1), None), None)
    elif al_eq(k, sym("vec")):
        return [sym("vec"), xaf_disc_strip_spans_items(al_at(nd, 1), None), None, -1, -1, -1]
    elif al_eq(k, sym("dot")):
        return [
            sym("dot"),
            xaf_disc_strip_spans_items(al_at(nd, 1), None),
            xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(al_at(nd, 2))), ""),
            None,
            -1,
            -1,
            -1
        ]
    else:
        return nd

# Render list items into a canonical single-spaced string for template deduplication.
def xaf_disc_canon_items(items, acc):
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        s = xaf_disc_canon_str(xaf_item_node(head(items)))
        acc2 = ([s] if (acc is None) else cons(s, cons(" ", acc)))
        return xaf_disc_canon_items(tail(items), acc2)

# Serialize a normalized AST/template into a canonical string key for dedup and tie-breaking.
def xaf_disc_canon_str(nd):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        return al_at(nd, 1)
    elif al_eq(k, sym("quote")):
        return (al_at(nd, 1) + xaf_disc_canon_str(xaf_item_node(al_at(nd, 2))))
    elif al_eq(k, sym("list")):
        return ("(" + xaf_disc_canon_items(al_at(nd, 1), None) + ")")
    elif al_eq(k, sym("vec")):
        return ("#(" + xaf_disc_canon_items(al_at(nd, 1), None) + ")")
    elif al_eq(k, sym("dot")):
        return ("(" + xaf_disc_canon_items(al_at(nd, 1), None) + " . " + xaf_disc_canon_str(xaf_item_node(al_at(nd, 2))) + ")")
    else:
        return ""

# Remove a shadowed symbol from an alpha-renaming map if present.
def xaf_disc_del_if_has(m, k):
    if ((not (k is None)) and (k in m)):
        return map_del(m, k)
    else:
        return m

# Check whether a local binder node can be safely alpha-renamed to a fresh `vN#` auto-gensym.
def xaf_disc_fresh_binder_p(nd, used):
    return (
        (
            (
                al_bool((not al_truthy(xaf_is_core_sym_p(al_at(nd, 2))))) and
                (al_bool((not al_truthy(xaf_is_gs_node_p(nd)))) and al_bool((not (al_at(nd, 2) in used))))
            )
            if al_truthy(xaf_valid_macro_binder_p(al_at(nd, 2)))
            else None
        )
        if al_truthy(xaf_is_sym_node(nd))
        else None
    )

# Alpha-normalize `lambda`/`bind` parameter lists (renaming binders when scoped discovery is active).
def xaf_disc_alpha_params(pitems, rmap, used, gcnt, acc):
    if (pitems is None):
        return (xaf_mk_list_node(reverse(acc), None), rmap, used, gcnt)
    else:
        pn = xaf_item_node(head(pitems))
        nm = xaf_param_lhs_sym(pn)
        if ((sym("scoped-binders") in rmap) and al_truthy(xaf_disc_fresh_binder_p(pn, used))):
            gs = ("v" + str(gcnt) + "#")
            return xaf_disc_alpha_params(tail(pitems), map_put(rmap, nm, gs), map_put(used, nm, True), al_wrap((gcnt + 1)), cons(xaf_mk_sym_item(gs), acc))
        else:
            return xaf_disc_alpha_params(tail(pitems), xaf_disc_del_if_has(rmap, nm), used, gcnt, cons(xaf_mk_item(None, xaf_disc_strip_spans(pn), ""), acc))

# Drop pattern-bound symbols across a list of sub-patterns from the alpha-renaming map.
def xaf_disc_del_pat_vars_items(items, rmap):
    if (items is None):
        return rmap
    else:
        return xaf_disc_del_pat_vars_items(tail(items), xaf_disc_del_pat_vars(xaf_item_node(head(items)), rmap))

# Remove `match` pattern binders from the alpha-renaming map so inner references stay unrenamed.
def xaf_disc_del_pat_vars(pat_nd, rmap):
    k = al_at(pat_nd, 0)
    if al_eq(k, sym("atom")):
        if al_truthy(xaf_is_sym_node(pat_nd)):
            low = al_at(pat_nd, 2)
            if (al_equal(low, "_") or
                al_equal(low, "nil") or
                ((al_len(low) > 0) and al_num_eq(al_at(low, 0), 58))):
                return rmap
            else:
                return xaf_disc_del_if_has(rmap, low)
        else:
            return rmap
    elif al_eq(k, sym("quote")):
        return rmap
    elif al_eq(k, sym("vec")):
        return xaf_disc_del_pat_vars_items(al_at(pat_nd, 1), rmap)
    elif al_eq(k, sym("dot")):
        return xaf_disc_del_pat_vars(xaf_item_node(al_at(pat_nd, 2)), xaf_disc_del_pat_vars_items(al_at(pat_nd, 1), rmap))
    elif al_eq(k, sym("list")):
        items = al_at(pat_nd, 1)
        if ((items is None) or al_equal(xaf_sym_low(xaf_item_node(head(items))), "quote")):
            return rmap
        else:
            return xaf_disc_del_pat_vars_items(tail(items), rmap)
    else:
        return rmap

# Alpha-rename fresh `let`/`let*` binders to canonical `v0#`, `v1#`, ... auto-gensyms.
def xaf_disc_alpha_let_bnds(bitems, outer_rmap, cur_rmap, used_orig, gcnt, seq_p, acc):
    if (bitems is None):
        return (reverse(acc), cur_rmap, used_orig, gcnt)
    else:
        bi = head(bitems)
        bnd = xaf_item_node(bi)
        if (al_eq(al_at(bnd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd, 1)), 2)):
            lhs = xaf_item_node(head(al_at(bnd, 1)))
            rhs = xaf_item_node(head(tail(al_at(bnd, 1))))
            eval_rmap = (cur_rmap if al_truthy(seq_p) else outer_rmap)
            rhs2, u1, g1 = xaf_disc_alpha_node(rhs, eval_rmap, used_orig, gcnt)
            if al_truthy(xaf_disc_fresh_binder_p(lhs, u1)):
                sym_2 = al_at(lhs, 2)
                gs = ("v" + str(g1) + "#")
                lhs2 = [sym("atom"), gs, gs, -1, -1, -1, True]
                nbnd = xaf_mk_list_node([xaf_mk_item(None, lhs2, ""), xaf_mk_item(None, rhs2, "")], None)
                return xaf_disc_alpha_let_bnds(tail(bitems), outer_rmap, map_put(cur_rmap, sym_2, gs), map_put(u1, sym_2, True), al_wrap((g1 + 1)), seq_p, cons(xaf_mk_item(None, nbnd, ""), acc))
            else:
                nm = xaf_bnd_lhs_sym(bnd)
                lhs2 = xaf_disc_strip_spans(lhs)
                nbnd = xaf_mk_list_node([xaf_mk_item(None, lhs2, ""), xaf_mk_item(None, rhs2, "")], None)
                return xaf_disc_alpha_let_bnds(tail(bitems), outer_rmap, xaf_disc_del_if_has(cur_rmap, nm), u1, g1, seq_p, cons(xaf_mk_item(None, nbnd, ""), acc))
        else:
            return xaf_disc_alpha_let_bnds(tail(bitems), outer_rmap, cur_rmap, used_orig, gcnt, seq_p, cons(xaf_mk_item(None, xaf_disc_strip_spans(bnd), ""), acc))

# Alpha-normalize every item in a list, threading the fresh-gensym counter.
def xaf_disc_alpha_items(items, rmap, used_orig, gcnt, acc):
    if (items is None):
        return (reverse(acc), used_orig, gcnt)
    else:
        nd2, u1, g1 = xaf_disc_alpha_node(xaf_item_node(head(items)), rmap, used_orig, gcnt)
        return xaf_disc_alpha_items(tail(items), rmap, u1, g1, cons(xaf_mk_item(None, nd2, ""), acc))

# Alpha-normalize `case` clause bodies while preserving literal datum keys verbatim.
def xaf_disc_alpha_case_cls(cls, rmap, used_orig, gcnt, acc):
    if (cls is None):
        return (reverse(acc), used_orig, gcnt)
    else:
        cnd = xaf_item_node(head(cls))
        if (al_eq(al_at(cnd, 0), sym("list")) and pairp(al_at(cnd, 1))):
            k2 = xaf_disc_strip_spans(xaf_item_node(head(al_at(cnd, 1))))
            b2, u1, g1 = xaf_disc_alpha_items(tail(al_at(cnd, 1)), rmap, used_orig, gcnt, None)
            nc = xaf_mk_list_node(cons(xaf_mk_item(None, k2, ""), b2), None)
            return xaf_disc_alpha_case_cls(tail(cls), rmap, u1, g1, cons(xaf_mk_item(None, nc, ""), acc))
        else:
            return xaf_disc_alpha_case_cls(tail(cls), rmap, used_orig, gcnt, cons(xaf_mk_item(None, xaf_disc_strip_spans(cnd), ""), acc))

# Alpha-normalize `match`/`recv-match` clause guards and bodies while respecting pattern shadowing.
def xaf_disc_alpha_match_cls(cls, rmap, used_orig, gcnt, acc):
    if (cls is None):
        return (reverse(acc), used_orig, gcnt)
    else:
        cnd = xaf_item_node(head(cls))
        if (al_eq(al_at(cnd, 0), sym("list")) and pairp(al_at(cnd, 1)) and pairp(tail(al_at(cnd, 1)))):
            pat = xaf_item_node(head(al_at(cnd, 1)))
            pat2 = xaf_disc_strip_spans(pat)
            rmap2 = xaf_disc_del_pat_vars(pat, rmap)
            rest = tail(al_at(cnd, 1))
            if (al_equal(xaf_sym_low(xaf_item_node(head(rest))), ":when") and
                pairp(tail(rest)) and
                pairp(tail(tail(rest)))):
                g2, u1, gc1 = xaf_disc_alpha_node(xaf_item_node(head(tail(rest))), rmap2, used_orig, gcnt)
                bd2, u2, gc2 = xaf_disc_alpha_items(tail(tail(rest)), rmap2, u1, gc1, None)
                nc = xaf_mk_list_node(cons(
                    xaf_mk_item(None, pat2, ""),
                    cons(xaf_mk_sym_item(":when"), cons(xaf_mk_item(None, g2, ""), bd2))
                ), None)
                return xaf_disc_alpha_match_cls(tail(cls), rmap, u2, gc2, cons(xaf_mk_item(None, nc, ""), acc))
            else:
                bd2, u1, gc1 = xaf_disc_alpha_items(rest, rmap2, used_orig, gcnt, None)
                nc = xaf_mk_list_node(cons(xaf_mk_item(None, pat2, ""), bd2), None)
                return xaf_disc_alpha_match_cls(tail(cls), rmap, u1, gc1, cons(xaf_mk_item(None, nc, ""), acc))
        else:
            return xaf_disc_alpha_match_cls(tail(cls), rmap, used_orig, gcnt, cons(xaf_mk_item(None, xaf_disc_strip_spans(cnd), ""), acc))

# Normalize local binders to canonical `vN#` names so structurally identical expressions cluster together.
def xaf_disc_alpha_node(nd, rmap, used_orig, gcnt):
    k = al_at(nd, 0)
    if al_eq(k, sym("atom")):
        if (al_truthy(xaf_is_sym_node(nd)) and (al_at(nd, 2) in rmap)):
            gs = rmap.get(al_at(nd, 2))
            return ([sym("atom"), gs, gs, -1, -1, -1, True], used_orig, gcnt)
        else:
            return ([sym("atom"), al_at(nd, 1), al_at(nd, 2), -1, -1, -1, al_at(nd, 6)], used_orig, gcnt)
    elif al_eq(k, sym("quote")):
        return (xaf_disc_strip_spans(nd), used_orig, gcnt)
    elif al_eq(k, sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return (xaf_mk_list_node(None, None), used_orig, gcnt)
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if al_equal(hn, "quote"):
                return (xaf_disc_strip_spans(nd), used_orig, gcnt)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                b2, r2, u1, g1 = xaf_disc_alpha_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), rmap, rmap, used_orig, gcnt, al_equal(hn, "let*"), None)
                bd2, u2, g2 = xaf_disc_alpha_items(tail(tail(items)), r2, u1, g1, None)
                return (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)
                ), None), u2, g2)
            elif (al_equal(hn, "lambda") and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                ps2, rmap2, u1, g1 = xaf_disc_alpha_params(al_at(xaf_item_node(head(tail(items))), 1), rmap, used_orig, gcnt, None)
                lhdr, lbody = xaf_skip_lambda_header(tail(tail(items)))
                lhdr2 = xaf_disc_strip_spans_items(lhdr, None)
                bd2, u2, g2 = xaf_disc_alpha_items(lbody, rmap2, u1, g1, None)
                return (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, ps2, ""), xaf_append(lhdr2, bd2))
                ), None), u2, g2)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                (xaf_list_len(items) >= 4) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                p2, u1, g1 = xaf_disc_alpha_node(xaf_item_node(nth(2, items)), rmap, used_orig, gcnt)
                vs2, rmap2, u2, g2 = xaf_disc_alpha_params(al_at(xaf_item_node(head(tail(items))), 1), rmap, u1, g1, None)
                bd2, u3, g3 = xaf_disc_alpha_items(tail(tail(tail(items))), rmap2, u2, g2, None)
                return (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, vs2, ""), cons(xaf_mk_item(None, p2, ""), bd2))
                ), None), u3, g3)
            elif (al_equal(hn, "case") and (xaf_list_len(items) >= 2)):
                k2, u1, g1 = xaf_disc_alpha_node(xaf_item_node(head(tail(items))), rmap, used_orig, gcnt)
                c2, u2, g2 = xaf_disc_alpha_case_cls(tail(tail(items)), rmap, u1, g1, None)
                return (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, k2, ""), c2)
                ), None), u2, g2)
            elif (al_equal(hn, "match") and (xaf_list_len(items) >= 2)):
                s2, u1, g1 = xaf_disc_alpha_node(xaf_item_node(head(tail(items))), rmap, used_orig, gcnt)
                c2, u2, g2 = xaf_disc_alpha_match_cls(tail(tail(items)), rmap, u1, g1, None)
                return (xaf_mk_list_node(cons(
                    xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                    cons(xaf_mk_item(None, s2, ""), c2)
                ), None), u2, g2)
            elif al_equal(hn, "recv-match"):
                c2, u1, g1 = xaf_disc_alpha_match_cls(tail(items), rmap, used_orig, gcnt, None)
                return (xaf_mk_list_node(cons(xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""), c2), None), u1, g1)
            else:
                xs2, u1, g1 = xaf_disc_alpha_items(items, rmap, used_orig, gcnt, None)
                return (xaf_mk_list_node(xs2, None), u1, g1)
    else:
        return (xaf_disc_strip_spans(nd), used_orig, gcnt)

# Entry point for alpha-normalizing a candidate site (optionally renaming lambda/bind parameters in scoped mode).
def xaf_disc_alpha_norm(nd, scoped_p):
    nd2, u, g = xaf_disc_alpha_node(nd, (map_put({}, sym("scoped-binders"), True) if al_truthy(scoped_p) else {}), {}, 0)
    return nd2

# Push reversed items as `'enter` frames onto the discovery DFS stack in source order.
def xaf_disc_push_rev_frames(ritems, bound, fctx, stk):
    if (ritems is None):
        return stk
    else:
        return xaf_disc_push_rev_frames(tail(ritems), bound, fctx, cons([sym("enter"), xaf_item_node(head(ritems)), bound, fctx], stk))

# Schedule a list of expression items for left-to-right preorder DFS site extraction.
def xaf_disc_push_items(items, bound, fctx, stk):
    return xaf_disc_push_rev_frames(reverse(items), bound, fctx, stk)

# Collect `(rhs . eval-bound)` pairs and the body scope for `let`/`let*`/`par-let` during site extraction.
def xaf_disc_prep_let_bnds(bitems, eval_bound, cur_bound, seq_p, acc):
    if (bitems is None):
        return (reverse(acc), cur_bound)
    else:
        bnd = xaf_item_node(head(bitems))
        if (al_eq(al_at(bnd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd, 1)), 2)):
            lhs_it = head(al_at(bnd, 1))
            rhs_nd = xaf_item_node(head(tail(al_at(bnd, 1))))
            nm = xaf_bnd_lhs_sym(bnd)
            tag = (sym("uniq") if al_truthy(xaf_lhs_is_uniq_p(xaf_item_node(lhs_it), cur_bound)) else True)
            eb = (cur_bound if al_truthy(seq_p) else eval_bound)
            nb = (cur_bound if (nm is None) else map_put(cur_bound, nm, tag))
            return xaf_disc_prep_let_bnds(tail(bitems), eval_bound, nb, seq_p, cons(cons(rhs_nd, eb), acc))
        else:
            return xaf_disc_prep_let_bnds(tail(bitems), eval_bound, cur_bound, seq_p, acc)

# Push reversed `(node . bound)` pairs onto the discovery DFS stack.
def xaf_disc_push_pairs_rev(rpairs, fctx, stk):
    if (rpairs is None):
        return stk
    else:
        p = head(rpairs)
        return xaf_disc_push_pairs_rev(tail(rpairs), fctx, cons([sym("enter"), head(p), tail(p), fctx], stk))

# Schedule `case` clause body expressions onto the discovery DFS stack.
def xaf_disc_push_case_cls(rcls, bound, fctx, stk):
    if (rcls is None):
        return stk
    else:
        cnd = xaf_item_node(head(rcls))
        if (al_eq(al_at(cnd, 0), sym("list")) and pairp(al_at(cnd, 1))):
            return xaf_disc_push_case_cls(tail(rcls), bound, fctx, xaf_disc_push_items(tail(al_at(cnd, 1)), bound, fctx, stk))
        else:
            return xaf_disc_push_case_cls(tail(rcls), bound, fctx, stk)

# Schedule `match`/`recv-match` clause guards and bodies with pattern variables bound.
def xaf_disc_push_match_cls(rcls, bound, fctx, stk):
    if (rcls is None):
        return stk
    else:
        cnd = xaf_item_node(head(rcls))
        if (al_eq(al_at(cnd, 0), sym("list")) and pairp(al_at(cnd, 1)) and pairp(tail(al_at(cnd, 1)))):
            pat_nd = xaf_item_node(head(al_at(cnd, 1)))
            b1 = xaf_bind_pat_specials(pat_nd, bound)
            b2 = xaf_bind_pat_vars(pat_nd, b1)
            rest = tail(al_at(cnd, 1))
            if (al_equal(xaf_sym_low(xaf_item_node(head(rest))), ":when") and
                pairp(tail(rest)) and
                pairp(tail(tail(rest)))):
                __th_1 = stk
                __th_2 = xaf_disc_push_items(tail(tail(rest)), b2, fctx, __th_1)
                __th_3 = cons([sym("enter"), xaf_item_node(head(tail(rest))), b2, fctx], __th_2)
                return xaf_disc_push_match_cls(tail(rcls), bound, fctx, __th_3)
            else:
                return xaf_disc_push_match_cls(tail(rcls), bound, fctx, xaf_disc_push_items(rest, b2, fctx, stk))
        else:
            return xaf_disc_push_match_cls(tail(rcls), bound, fctx, stk)

# Schedule all test and body expressions of `cond` clauses onto the discovery DFS stack.
def xaf_disc_push_cond_cls(rcls, bound, fctx, stk):
    if (rcls is None):
        return stk
    else:
        cnd = xaf_item_node(head(rcls))
        if al_eq(al_at(cnd, 0), sym("list")):
            return xaf_disc_push_cond_cls(tail(rcls), bound, fctx, xaf_disc_push_items(al_at(cnd, 1), bound, fctx, stk))
        else:
            return xaf_disc_push_cond_cls(tail(rcls), bound, fctx, stk)

# ->> steps: the expander never macro-expands a symbol step head, so never record
# the step node itself as a fold site; only its argument subtrees.
def xaf_disc_push_thread_steps(rsteps, bound, fctx, stk):
    if (rsteps is None):
        return stk
    else:
        snd = xaf_item_node(head(rsteps))
        if (al_eq(al_at(snd, 0), sym("list")) and
            pairp(al_at(snd, 1)) and
            al_truthy(xaf_is_sym_node(xaf_item_node(head(al_at(snd, 1)))))):
            return xaf_disc_push_thread_steps(tail(rsteps), bound, fctx, xaf_disc_push_items(tail(al_at(snd, 1)), bound, fctx, stk))
        elif al_eq(al_at(snd, 0), sym("list")):
            return xaf_disc_push_thread_steps(tail(rsteps), bound, fctx, cons([sym("enter"), snd, bound, fctx], stk))
        else:
            return xaf_disc_push_thread_steps(tail(rsteps), bound, fctx, stk)

# Skip non-expression forms, quotes, contracts, defs, trait/impl declarations, and user/Tier-1 macros during discovery site extraction.
def xaf_disc_skip_form_p(hn, bound):
    return (
        True
        if al_equal(hn, "quote")
        else (
            True
            if al_equal(hn, "quasiquote")
            else (
                True
                if al_equal(hn, "unquote")
                else (
                    True
                    if al_equal(hn, "unquote-splicing")
                    else (
                        True
                        if al_equal(hn, "defmacro")
                        else (
                            True
                            if al_equal(hn, "__xa_vec_lit")
                            else (
                                True
                                if al_equal(hn, "struct")
                                else (
                                    True
                                    if al_equal(hn, "defstruct")
                                    else (
                                        True
                                        if al_equal(hn, "data")
                                        else (
                                            True
                                            if al_equal(hn, "export")
                                            else (
                                                True
                                                if al_equal(hn, "import")
                                                else (
                                                    True
                                                    if al_equal(hn, "extern-c")
                                                    else (
                                                        True
                                                        if al_equal(hn, "export-c")
                                                        else (
                                                            True
                                                            if al_equal(hn, "law")
                                                            else (
                                                                True
                                                                if al_equal(hn, "bidi-law")
                                                                else (
                                                                    True
                                                                    if al_equal(hn, "verify-theorem")
                                                                    else (
                                                                        True
                                                                        if al_equal(hn, "requires")
                                                                        else (
                                                                            True
                                                                            if al_equal(hn, "ensures")
                                                                            else (
                                                                                True
                                                                                if al_equal(hn, "decreases")
                                                                                else (
                                                                                    True
                                                                                    if al_equal(hn, "invariant")
                                                                                    else (
                                                                                        True
                                                                                        if al_equal(hn, "def")
                                                                                        else (
                                                                                            True
                                                                                            if al_equal(hn, "defun")
                                                                                            else (
                                                                                                True
                                                                                                if al_equal(hn, "def-")
                                                                                                else (
                                                                                                    True
                                                                                                    if al_equal(hn, "defun-local")
                                                                                                    else al_or(
                                                                                                        (al_bool((bound.get(hn) is None)) if al_truthy(xaf_trait_impl_head_p(hn)) else None),
                                                                                                        lambda: al_or(xaf_is_user_mac_p(hn, bound), lambda: xaf_is_t1_active_head_p(hn, bound))
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Explicit-stack DFS over expressions inside a file.
# Records raw sites #(file-idx in-id nd bound fctx fn-has-cmts file-has-int) in sites-rev and out-id in out-map[in-id].
def xaf_disc_walk_loop(stk, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map):
    if (stk is None):
        return (seq, sites_rev, out_map)
    else:
        fr = head(stk)
        rem = tail(stk)
        tag = al_at(fr, 0)
        if al_eq(tag, sym("exit")):
            return xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, map_put(out_map, al_at(fr, 1), seq))
        else:
            nd = al_at(fr, 1)
            bound = al_at(fr, 2)
            fctx = al_at(fr, 3)
            k = al_at(nd, 0)
            if (not al_eq(k, sym("list"))):
                return xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map)
            else:
                items = al_at(nd, 1)
                if (items is None):
                    return xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map)
                else:
                    hd = xaf_item_node(head(items))
                    hn = xaf_sym_low(hd)
                    if al_truthy(xaf_disc_skip_form_p(hn, bound)):
                        return xaf_disc_walk_loop(rem, file_idx, fn_has_cmts, file_has_int, seq, sites_rev, out_map)
                    else:
                        in_id = al_wrap((seq + 1))
                        rec_ok = (al_bool((not (hn is None))) and al_bool((not al_truthy(xaf_t2_bad_tmpl_head_p(hd)))))
                        sites2 = (
                            cons([file_idx, in_id, nd, bound, fctx, fn_has_cmts, file_has_int], sites_rev)
                            if al_truthy(rec_ok)
                            else sites_rev
                        )
                        rem1 = cons([sym("exit"), in_id], rem)
                        stk2 = ((
                            lambda rhs_pairs, nb:
                                (
                                    lambda s1:
                                        xaf_disc_push_pairs_rev(reverse(rhs_pairs), fctx, s1)
                                )(xaf_disc_push_items(tail(tail(items)), nb, fctx, rem1))
                        )(*(xaf_disc_prep_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), bound, bound, al_equal(hn, "let*"), None))) if ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                            (xaf_list_len(items) >= 3) and
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) else ((
                            lambda b2:
                                (
                                    lambda s1:
                                        cons([sym("enter"), xaf_item_node(nth(2, items)), bound, fctx], s1)
                                )(xaf_disc_push_items(tail(tail(tail(items))), b2, fctx, rem1))
                        )(xaf_bind_params_map(al_at(xaf_item_node(head(tail(items))), 1), bound)) if ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                            (xaf_list_len(items) >= 4) and
                            al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))) else ((
                            lambda b2:
                                (
                                    lambda _lhdr, lbody:
                                        xaf_disc_push_items(lbody, b2, fctx, rem1)
                                )(*(xaf_skip_lambda_header(tail(tail(items)))))
                        )(xaf_bind_param_spec(xaf_item_node(head(tail(items))), bound)) if (al_equal(hn, "lambda") and
                            (xaf_list_len(items) >= 3) and
                            al_truthy(xaf_param_spec_node_p(xaf_item_node(head(tail(items)))))) else ((
                            lambda s1:
                                cons([sym("enter"), xaf_item_node(head(tail(items))), bound, fctx], s1)
                        )(xaf_disc_push_case_cls(reverse(tail(tail(items))), bound, fctx, rem1)) if (al_equal(hn, "case") and (xaf_list_len(items) >= 2)) else ((
                            lambda s1:
                                cons([sym("enter"), xaf_item_node(head(tail(items))), bound, fctx], s1)
                        )(xaf_disc_push_match_cls(reverse(tail(tail(items))), bound, fctx, rem1)) if (al_equal(hn, "match") and (xaf_list_len(items) >= 2)) else (xaf_disc_push_match_cls(reverse(tail(items)), bound, fctx, rem1) if al_equal(hn, "recv-match") else (xaf_disc_push_cond_cls(reverse(tail(items)), bound, fctx, rem1) if al_equal(hn, "cond") else ((
                            lambda s1:
                                cons([sym("enter"), xaf_item_node(head(tail(items))), bound, fctx], s1)
                        )(xaf_disc_push_thread_steps(reverse(tail(tail(items))), bound, fctx, rem1)) if (al_equal(hn, "->>") and pairp(tail(items))) else xaf_disc_push_items((items if (hn is None) else tail(items)), bound, fctx, rem1)))))))))
                        return xaf_disc_walk_loop(stk2, file_idx, fn_has_cmts, file_has_int, in_id, sites2, out_map)

# Attach each site's DFS exit timestamp (`out-id`) for O(1) non-overlapping match skipping.
def xaf_disc_finalize_sites(raw_sites, out_map, acc):
    if (raw_sites is None):
        return acc
    else:
        s = head(raw_sites)
        in_id = al_at(s, 1)
        out_id = out_map.get(in_id)
        return xaf_disc_finalize_sites(tail(raw_sites), out_map, cons(
            [
                al_at(s, 0),
                in_id,
                (in_id if (out_id is None) else out_id),
                al_at(s, 2),
                al_at(s, 3),
                al_at(s, 4),
                al_at(s, 5),
                al_at(s, 6),
                0
            ],
            acc
        ))

# Collect every symbol occurring anywhere in a file so generated macro names never collide.
def xaf_disc_collect_syms_loop(stk, used):
    if (stk is None):
        return used
    else:
        nd = head(stk)
        rem = tail(stk)
        k = al_at(nd, 0)
        if al_eq(k, sym("atom")):
            if al_truthy(xaf_is_sym_node(nd)):
                return xaf_disc_collect_syms_loop(rem, map_put(used, al_at(nd, 2), True))
            else:
                return xaf_disc_collect_syms_loop(rem, used)
        elif al_eq(k, sym("quote")):
            return xaf_disc_collect_syms_loop(cons(xaf_item_node(al_at(nd, 2)), rem), used)
        elif (al_eq(k, sym("list")) or al_eq(k, sym("vec"))):
            return xaf_disc_collect_syms_loop(xaf_push_item_nodes(al_at(nd, 1), rem), used)
        elif al_eq(k, sym("dot")):
            return xaf_disc_collect_syms_loop(xaf_push_item_nodes(al_at(nd, 1), cons(xaf_item_node(al_at(nd, 2)), rem)), used)
        else:
            return xaf_disc_collect_syms_loop(rem, used)

# Walk top-level definitions in a file, updating import fold contexts and extracting expression sites from function bodies.
def xaf_disc_collect_top_forms(items, bound, fctx, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map):
    if (items is None):
        return (seq, sites_rev, out_map)
    else:
        nd = xaf_item_node(head(items))
        if (al_eq(al_at(nd, 0), sym("list")) and pairp(al_at(nd, 1))):
            xs = al_at(nd, 1)
            hn = xaf_sym_low(xaf_item_node(head(xs)))
            if al_equal(hn, "import"):
                fctx2 = xaf_apply_import_to_fctx(nd, fctx, mmods, mexports, aconf)
                b2 = map_put(bound, "__xaf_fold_ctx__", fctx2)
                return xaf_disc_collect_top_forms(tail(items), b2, fctx2, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map)
            elif (al_truthy(xaf_defun_head_p(hn)) and
                (xaf_list_len(xs) >= 4) and
                al_truthy(xaf_param_spec_node_p(xaf_item_node(nth(2, xs))))):
                hdr_nd = xaf_item_node(head(tail(xs)))
                p_nd = xaf_item_node(nth(2, xs))
                b1 = (
                    map_put(bound, "__xaf_fn_tparams__", xaf_type_hdr_tparams(hdr_nd))
                    if al_eq(al_at(hdr_nd, 0), sym("list"))
                    else bound
                )
                b2 = xaf_bind_param_spec(p_nd, b1)
                fn_has_cmts = xaf_cst_has_cmts_p(nd)
                fn_has_int = xaf_has_internal_sym_loop([nd])
                hdr, rest1 = xaf_skip_defun_header(tail(tail(tail(xs))))
                ctrs, body = xaf_skip_defun_contracts(rest1, None)
                stk0 = xaf_disc_push_items(body, b2, fctx, None)
                seq2, sites2, om2 = xaf_disc_walk_loop(stk0, file_idx, fn_has_cmts, fn_has_int, seq, sites_rev, out_map)
                return xaf_disc_collect_top_forms(tail(items), bound, fctx, mmods, mexports, aconf, file_idx, seq2, sites2, om2)
            else:
                return xaf_disc_collect_top_forms(tail(items), bound, fctx, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map)
        else:
            return xaf_disc_collect_top_forms(tail(items), bound, fctx, mmods, mexports, aconf, file_idx, seq, sites_rev, out_map)

# Parse all input files, extract expression sites with lexical contexts, and collect all used symbol names.
def xaf_disc_parse_all_files(src_pairs, file_idx, acc_sites, used):
    if (src_pairs is None):
        return (True, reverse(acc_sites), used)
    else:
        pair = head(src_pairs)
        path = head(pair)
        src = tail(pair)
        ok, items, trail = xaf_parse_cst(src)
        if (ok is None):
            return (None, ("alien-fmt parse error in " + path + ": " + items), used)
        else:
            has_uq = xaf_items_have_uq_or_imp_loop(items, None)
            init_b = (map_put({}, "__xaf_uq_file__", True) if al_truthy(has_uq) else {})
            b0, mmods, mexports = xaf_collect_macros_with_mods(items, init_b)
            fctx0 = xaf_build_fold_ctx_init(items, None, None)
            aconf = xaf_collect_alias_conflicts(items, mmods, {})
            b1 = map_put(map_put(map_put(map_put(b0, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", al_at(fctx0, 2)), "__xaf_fold_ctx__", fctx0)
            u1 = xaf_put_str_list(map_keys(al_at(fctx0, 2)), xaf_put_str_list(map_keys(al_at(fctx0, 3)), xaf_put_str_list(map_keys(mmods), used)))
            u2 = xaf_disc_collect_syms_loop(xaf_push_item_nodes(items, None), u1)
            seq, sites_rev, out_map = xaf_disc_collect_top_forms(items, b1, fctx0, mmods, mexports, aconf, file_idx, 0, None, {})
            fsites = xaf_disc_finalize_sites(sites_rev, out_map, None)
            acc2 = xaf_rev_append(fsites, acc_sites)
            return xaf_disc_parse_all_files(tail(src_pairs), al_wrap((file_idx + 1)), acc2, u2)

# Produce the skeleton token for an atom (preserving gensyms, booleans, keywords, and optionally short literals).
def xaf_disc_skel_atom(nd, exact_lit_p):
    raw = al_at(nd, 1)
    low = al_at(nd, 2)
    if al_truthy(xaf_is_gs_node_p(nd)):
        return low
    elif (al_equal(low, "nil") or al_equal(low, "t")):
        return low
    elif ((al_len(raw) > 0) and al_num_eq(al_at(raw, 0), 58)):
        return low
    elif ((al_len(raw) > 0) and al_num_eq(al_at(raw, 0), 34)):
        if (al_truthy(exact_lit_p) and (al_len(raw) <= 18)):
            return raw
        else:
            return "$S"
    elif al_truthy(xaf_atom_is_num_p(raw)):
        if al_truthy(exact_lit_p):
            return raw
        else:
            return "$N"
    else:
        return "_"

# Build the skeleton string for a `let`/`let*` binding header.
def xaf_disc_skel_let_bnds(bitems, d, exact_lit_p, mask_rhs_p, acc):
    if (bitems is None):
        return bytes_concat(reverse(acc))
    else:
        bnd = xaf_item_node(head(bitems))
        s = (
            (
                lambda lhs:
                    (
                        lambda rhs:
                            (
                                lambda ls:
                                    (
                                        lambda rs:
                                            ("(" + ls + " " + rs + ")")
                                    )(("_" if al_truthy(mask_rhs_p) else xaf_disc_skel(rhs, al_wrap((d - 1)), exact_lit_p)))
                            )((al_at(lhs, 2) if al_truthy(xaf_is_gs_node_p(lhs)) else "_"))
                    )(xaf_item_node(head(tail(al_at(bnd, 1)))))
            )(xaf_item_node(head(al_at(bnd, 1))))
            if (al_eq(al_at(bnd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd, 1)), 2))
            else "_"
        )
        acc2 = ([s] if (acc is None) else cons(s, cons(" ", acc)))
        return xaf_disc_skel_let_bnds(tail(bitems), d, exact_lit_p, mask_rhs_p, acc2)

# Build the skeleton string for `cond` clauses at a bounded depth.
def xaf_disc_skel_cond_cls(cls, d, exact_lit_p, acc):
    if (cls is None):
        return bytes_concat(reverse(acc))
    else:
        cnd = xaf_item_node(head(cls))
        s = (
            ("(" + xaf_disc_skel_items(al_at(cnd, 1), al_wrap((d - 1)), exact_lit_p, None) + ")")
            if al_eq(al_at(cnd, 0), sym("list"))
            else "_"
        )
        acc2 = ([s] if (acc is None) else cons(s, cons(" ", acc)))
        return xaf_disc_skel_cond_cls(tail(cls), d, exact_lit_p, acc2)

# Build the space-separated skeleton string for a sequence of CST items.
def xaf_disc_skel_items(items, d, exact_lit_p, acc):
    if (items is None):
        return bytes_concat(reverse(acc))
    else:
        s = xaf_disc_skel(xaf_item_node(head(items)), d, exact_lit_p)
        acc2 = ([s] if (acc is None) else cons(s, cons(" ", acc)))
        return xaf_disc_skel_items(tail(items), d, exact_lit_p, acc2)

# Compute a depth-bounded structural skeleton key to bucket potentially anti-unifiable sites.
def xaf_disc_skel(nd, d, exact_lit_p):
    k = al_at(nd, 0)
    if (d <= 0):
        if al_eq(k, sym("atom")):
            low = al_at(nd, 2)
            if (al_truthy(xaf_is_gs_node_p(nd)) or al_equal(low, "nil") or al_equal(low, "t")):
                return low
            else:
                return "_"
        elif (al_eq(k, sym("quote")) and al_equal(al_at(nd, 1), "'")):
            return "'_"
        else:
            return "_"
    elif al_eq(k, sym("atom")):
        return xaf_disc_skel_atom(nd, exact_lit_p)
    elif al_eq(k, sym("quote")):
        if al_equal(al_at(nd, 1), "'"):
            in_ = xaf_item_node(al_at(nd, 2))
            if (al_eq(al_at(in_, 0), sym("atom")) and (al_truthy(exact_lit_p) or (d >= 2))):
                return ("'" + al_at(in_, 1))
            else:
                return "'_"
        else:
            return "_"
    elif al_eq(k, sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return "()"
        else:
            hd = xaf_item_node(head(items))
            hn = xaf_sym_low(hd)
            if al_equal(hn, "quote"):
                if (al_num_eq(xaf_list_len(items), 2) and
                    al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("atom"))):
                    return ("'" + al_at(xaf_item_node(head(tail(items))), 1))
                else:
                    return "'_"
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), d, exact_lit_p, None, None)
                bds = xaf_disc_skel_items(tail(tail(items)), al_wrap((d - 1)), exact_lit_p, None)
                return ("(" + hn + " (" + bs + ") " + bds + ")")
            elif (al_equal(hn, "cond") and pairp(tail(items))):
                return ("(cond " + xaf_disc_skel_cond_cls(tail(items), d, exact_lit_p, None) + ")")
            else:
                hs = (xaf_disc_skel(hd, al_wrap((d - 1)), exact_lit_p) if (hn is None) else al_at(hd, 1))
                as_ = (
                    ""
                    if (tail(items) is None)
                    else (" " + xaf_disc_skel_items(tail(items), al_wrap((d - 1)), exact_lit_p, None))
                )
                return ("(" + hs + as_ + ")")
    else:
        return "_"

# Coarse skeleton focusing on let-body or first-child/if-guard shape.
def xaf_disc_skel_coarse(nd):
    items = al_at(nd, 1)
    hd = xaf_item_node(head(items))
    hn = xaf_sym_low(hd)
    n = xaf_list_len(items)
    if ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
        (n >= 3) and
        al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
        bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), 1, None, True, None)
        bds = xaf_disc_skel_items(tail(tail(items)), 2, None, None)
        return ("1:(" + hn + " (" + bs + ") " + bds + ")")
    elif (al_equal(hn, "if") and al_num_eq(n, 4)):
        ts = xaf_disc_skel(xaf_item_node(head(tail(items))), 1, None)
        s1 = xaf_disc_skel(xaf_item_node(nth(2, items)), 0, None)
        s2 = xaf_disc_skel(xaf_item_node(nth(3, items)), 0, None)
        return ("1:(if " + ts + " " + s1 + " " + s2 + ")")
    elif (n >= 2):
        a0 = xaf_disc_skel(xaf_item_node(head(tail(items))), 1, None)
        return ("1:(" + al_at(hd, 1) + "/" + str(n) + " " + a0 + ")")
    else:
        return None

# Compute an extra shallow skeleton key capturing `let`/`let*` shape and `if`-with-nil/t idioms.
def xaf_disc_skel_extra(nd):
    items = al_at(nd, 1)
    hd = xaf_item_node(head(items))
    hn = xaf_sym_low(hd)
    n = xaf_list_len(items)
    if ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
        (n >= 3) and
        al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
        bs = xaf_disc_skel_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), 1, None, True, None)
        bds = xaf_disc_skel_items(tail(tail(items)), 1, None, None)
        return ("4:(" + hn + " (" + bs + ") " + bds + ")")
    elif (al_equal(hn, "if") and al_num_eq(n, 4)):
        s1 = xaf_disc_skel(xaf_item_node(nth(2, items)), 0, None)
        s2 = xaf_disc_skel(xaf_item_node(nth(3, items)), 0, None)
        if (al_equal(s1, "nil") or al_equal(s2, "nil") or al_equal(s1, "t") or al_equal(s2, "t")):
            return ("4:(if _ " + s1 + " " + s2 + ")")
        else:
            return None
    else:
        return None

# Repeated-arg equality-class key for lists with 2..6 args (catches (* e e) etc.).
# Find the earliest index of a structurally equal argument to assign repetition equivalence classes.
def xaf_disc_find_eq_arg(nd, seen, idx):
    if (seen is None):
        return -1
    elif al_truthy(xaf_node_struct_eq(nd, head(seen))):
        return idx
    else:
        return xaf_disc_find_eq_arg(nd, tail(seen), al_wrap((idx + 1)))

# Encode repeated-argument positions (e.g., `0,0`) for calls with 2-6 arguments, or nil if none repeat.
def xaf_disc_rep_classes(args, seen, next_c, has_dup, acc):
    if (args is None):
        if al_truthy(has_dup):
            return bytes_concat(reverse(acc))
        else:
            return None
    else:
        nd = xaf_item_node(head(args))
        found = xaf_disc_find_eq_arg(nd, seen, 0)
        sep = ("" if (acc is None) else ",")
        if (found >= 0):
            return xaf_disc_rep_classes(tail(args), seen, next_c, True, cons((sep + str(found)), acc))
        else:
            return xaf_disc_rep_classes(tail(args), xaf_append(seen, [nd]), al_wrap((next_c + 1)), has_dup, cons((sep + str(next_c)), acc))

# Build a repeated-argument bucket key (catching patterns like `(* e e)` across distinct subtrees).
def xaf_disc_skel_rep(nd):
    items = al_at(nd, 1)
    n = xaf_list_len(items)
    if ((n >= 3) and (n <= 7)):
        cls = xaf_disc_rep_classes(tail(items), None, 0, None, None)
        if (cls is None):
            return None
        else:
            return ("R:" + al_at(xaf_item_node(head(items)), 1) + "/" + str(n) + ":" + cls)
    else:
        return None

# Insert an expression instance into a skeleton bucket while preserving first-seen key order.
def xaf_disc_add_bucket(bmap, bkeys, key, inst):
    if (key is None):
        return (bmap, bkeys)
    elif (key in bmap):
        return (map_put(bmap, key, cons(inst, bmap.get(key))), bkeys)
    else:
        return (map_put(bmap, key, [inst]), cons(key, bkeys))

# Build a `head#arity` index key to narrow whole-program match counting to compatible sites.
def xaf_disc_head_arity_key(nd):
    items = al_at(nd, 1)
    hn = xaf_sym_low(xaf_item_node(head(items)))
    return (hn + "#" + str(xaf_list_len(items)))

# Reverse each accumulated candidate-site list into source order and prepend its count for O(1) bucket pruning during discovery.
def xaf_disc_finalize_site_idx(ks, site_idx):
    if (ks is None):
        return site_idx
    else:
        k = head(ks)
        rs = site_idx.get(k)
        fs = reverse(rs)
        return xaf_disc_finalize_site_idx(tail(ks), map_put(site_idx, k, cons(xaf_list_len(fs), fs)))

# Secondary exact index key for sites whose child-1 is a non-empty list with symbol head or an atom.
def xaf_disc_site_subkey(hak, nd):
    its = al_at(nd, 1)
    if (not pairp(tail(its))):
        return None
    else:
        c1 = xaf_item_node(head(tail(its)))
        k = al_at(c1, 0)
        if al_eq(k, sym("atom")):
            return (hak + ":A:" + al_at(c1, 2))
        elif (al_eq(k, sym("list")) and pairp(al_at(c1, 1))):
            hd = xaf_item_node(head(al_at(c1, 1)))
            if al_truthy(xaf_is_sym_node(hd)):
                return (hak + ":L:" + str(xaf_list_len(al_at(c1, 1))) + ":" + al_at(hd, 2))
            else:
                return None
        else:
            return None

# Index extracted sites by `head#arity` and assign medium-sized sites to multi-depth skeleton buckets.
def xaf_disc_index_sites(sites, scoped_p, site_idx, bmap, bkeys):
    if (sites is None):
        return (xaf_disc_finalize_site_idx(map_keys(site_idx), site_idx), bmap, reverse(bkeys))
    else:
        s = head(sites)
        nd = al_at(s, 3)
        bound = al_at(s, 4)
        fctx = al_at(s, 5)
        sz = xaf_disc_node_count_capped(nd, 81)
        s2 = (
            [al_at(s, 0), al_at(s, 1), al_at(s, 2), nd, bound, fctx, al_at(s, 6), al_at(s, 7), sz]
            if (sz <= 80)
            else s
        )
        hak = xaf_disc_head_arity_key(nd)
        site_idx1 = map_put(site_idx, hak, cons(s2, al_map_get_or(site_idx, hak, None)))
        subk = xaf_disc_site_subkey(hak, nd)
        site_idx2 = (
            site_idx1
            if (subk is None)
            else map_put(site_idx1, subk, cons(s2, al_map_get_or(site_idx1, subk, None)))
        )
        if ((sz < 5) or (sz > 80)):
            return xaf_disc_index_sites(tail(sites), scoped_p, site_idx2, bmap, bkeys)
        else:
            anorm = xaf_disc_alpha_norm(nd, scoped_p)
            inst = [anorm, bound, fctx]
            k1 = xaf_disc_skel_coarse(anorm)
            k2 = ("2:" + xaf_disc_skel(anorm, 2, None))
            k3 = ("3:" + xaf_disc_skel(anorm, 3, True))
            k4 = xaf_disc_skel_extra(anorm)
            kr = xaf_disc_skel_rep(anorm)
            bm1, bk1 = xaf_disc_add_bucket(bmap, bkeys, k1, inst)
            bm2, bk2 = xaf_disc_add_bucket(bm1, bk1, k2, inst)
            bm3, bk3 = xaf_disc_add_bucket(bm2, bk2, k3, inst)
            bm4, bk4 = xaf_disc_add_bucket(bm3, bk3, k4, inst)
            bm5, bk5 = xaf_disc_add_bucket(bm4, bk4, kr, inst)
            return xaf_disc_index_sites(tail(sites), scoped_p, site_idx2, bm5, bk5)

# Compare two item lists for exact raw-text and structure equality during LGG computation.
def xaf_disc_exact_eq_list(xs, ys):
    if ((xs is None) and (ys is None)):
        return True
    elif ((xs is None) or (ys is None)):
        return None
    elif al_truthy(xaf_disc_exact_eq(xaf_item_node(head(xs)), xaf_item_node(head(ys)))):
        return xaf_disc_exact_eq_list(tail(xs), tail(ys))
    else:
        return None

# Compare two CST nodes for exact raw-text and tag equality (stricter than case-insensitive structural equality).
def xaf_disc_exact_eq(a, b):
    ka = al_at(a, 0)
    kb = al_at(b, 0)
    if (not al_eq(ka, kb)):
        return None
    elif al_eq(ka, sym("atom")):
        return (al_eq(xaf_is_sym_node(a), xaf_is_sym_node(b)) and al_equal(al_at(a, 1), al_at(b, 1)))
    elif al_eq(ka, sym("quote")):
        return (
            xaf_disc_exact_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
            if al_equal(al_at(a, 1), al_at(b, 1))
            else None
        )
    elif (al_eq(ka, sym("list")) or al_eq(ka, sym("vec"))):
        return xaf_disc_exact_eq_list(al_at(a, 1), al_at(b, 1))
    elif al_eq(ka, sym("dot")):
        return (
            xaf_disc_exact_eq(xaf_item_node(al_at(a, 2)), xaf_item_node(al_at(b, 2)))
            if al_truthy(xaf_disc_exact_eq_list(al_at(a, 1), al_at(b, 1)))
            else None
        )
    else:
        return None

# Check whether a generalized LGG node is a placeholder `hole`.
def xaf_disc_is_hole_p(nd):
    return al_eq(al_at(nd, 0), sym("hole"))

# Identify AST nodes (vectors, dotted pairs, quotes/unquotes) that cannot appear literally inside a template.
def xaf_disc_non_tmpl_node_p(nd):
    k = al_at(nd, 0)
    return (
        True
        if al_eq(k, sym("vec"))
        else (
            True
            if al_eq(k, sym("dot"))
            else al_or(
                xaf_is_any_qq_p(nd),
                lambda: al_or(
                    xaf_is_unq_splice_p(nd),
                    lambda: (
                        al_bool((not (xaf_unq_inner(nd) is None))) or
                        (
                            al_eq(k, sym("quote")) and
                            al_bool((not (al_equal(al_at(nd, 1), "'") and al_truthy(xaf_t2_quote_literal_ok_p(nd)))))
                        )
                    )
                )
            )
        )
    )

# Sanitize a list of CST items by replacing non-template nodes with holes.
def xaf_disc_sanitize_items(items, hcnt, acc):
    if (items is None):
        return (reverse(acc), hcnt)
    else:
        nd2, hc2 = xaf_disc_sanitize_init(xaf_item_node(head(items)), hcnt)
        return xaf_disc_sanitize_items(tail(items), hc2, cons(xaf_mk_item(None, nd2, ""), acc))

# Sanitize `let`/`let*` bindings before starting LGG folding, failing on non-template LHS nodes.
def xaf_disc_sanitize_let_bnds(bitems, hcnt, acc):
    if (bitems is None):
        return (True, reverse(acc), hcnt)
    else:
        bnd = xaf_item_node(head(bitems))
        if (al_eq(al_at(bnd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd, 1)), 2)):
            lhs = xaf_item_node(head(al_at(bnd, 1)))
            rhs = xaf_item_node(head(tail(al_at(bnd, 1))))
            if al_truthy(xaf_disc_non_tmpl_node_p(lhs)):
                return (None, None, hcnt)
            else:
                rhs2, hc2 = xaf_disc_sanitize_init(rhs, hcnt)
                nb = xaf_mk_list_node([xaf_mk_item(None, xaf_disc_strip_spans(lhs), ""), xaf_mk_item(None, rhs2, "")], None)
                return xaf_disc_sanitize_let_bnds(tail(bitems), hc2, cons(xaf_mk_item(None, nb, ""), acc))
        else:
            return (None, None, hcnt)

# Convert a bucket's first instance into an initial LGG template with non-template subtrees replaced by holes.
def xaf_disc_sanitize_init(nd, hcnt):
    if al_truthy(xaf_disc_non_tmpl_node_p(nd)):
        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
    elif al_eq(al_at(nd, 0), sym("atom")):
        return ([sym("atom"), al_at(nd, 1), al_at(nd, 2), -1, -1, -1, al_at(nd, 6)], hcnt)
    elif al_eq(al_at(nd, 0), sym("quote")):
        return (xaf_disc_strip_spans(nd), hcnt)
    elif al_eq(al_at(nd, 0), sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return (xaf_mk_list_node(None, None), hcnt)
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if al_equal(hn, "quote"):
                if (al_num_eq(xaf_list_len(items), 2) and
                    al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(items)))))):
                    return (xaf_disc_strip_spans(nd), hcnt)
                else:
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                okb, b2, hc1 = xaf_disc_sanitize_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), hcnt, None)
                if (okb is None):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    bd2, hc2 = xaf_disc_sanitize_items(tail(tail(items)), hc1, None)
                    return (xaf_mk_list_node(cons(
                        xaf_mk_item(None, xaf_disc_strip_spans(xaf_item_node(head(items))), ""),
                        cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)
                    ), None), hc2)
            else:
                xs2, hc1 = xaf_disc_sanitize_items(items, hcnt, None)
                return (xaf_mk_list_node(xs2, None), hc1)
    else:
        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))

# Compute pairwise LGG across two equal-length item lists, aborting if holes exceed 16.
def xaf_disc_lgg_items(aitems, bitems, hcnt, acc):
    if (hcnt > 16):
        return (None, None, hcnt)
    elif ((aitems is None) and (bitems is None)):
        return (True, reverse(acc), hcnt)
    elif ((aitems is None) or (bitems is None)):
        return (None, None, hcnt)
    else:
        n2, hc2 = xaf_disc_lgg_pair(xaf_item_node(head(aitems)), xaf_item_node(head(bitems)), hcnt)
        if (hc2 > 16):
            return (None, None, hc2)
        else:
            return xaf_disc_lgg_items(tail(aitems), tail(bitems), hc2, cons(xaf_mk_item(None, n2, ""), acc))

# Compute pairwise LGG across `let`/`let*` bindings, requiring identical binder symbols on the LHS.
def xaf_disc_lgg_let_bnds(aitems, bitems, hcnt, acc):
    if (hcnt > 16):
        return (None, None, hcnt)
    elif ((aitems is None) and (bitems is None)):
        return (True, reverse(acc), hcnt)
    elif ((aitems is None) or (bitems is None)):
        return (None, None, hcnt)
    else:
        ab = xaf_item_node(head(aitems))
        bb = xaf_item_node(head(bitems))
        if ((not al_eq(al_at(ab, 0), sym("list"))) or
            (not al_eq(al_at(bb, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(ab, 1)), 2)) or
            (not al_num_eq(xaf_list_len(al_at(bb, 1)), 2))):
            return (None, None, hcnt)
        else:
            alhs = xaf_item_node(head(al_at(ab, 1)))
            arhs = xaf_item_node(head(tail(al_at(ab, 1))))
            blhs = xaf_item_node(head(al_at(bb, 1)))
            brhs = xaf_item_node(head(tail(al_at(bb, 1))))
            if (not (al_eq(al_at(alhs, 0), sym("atom")) and
                al_eq(al_at(blhs, 0), sym("atom")) and
                al_eq(xaf_is_sym_node(alhs), xaf_is_sym_node(blhs)) and
                al_equal(al_at(alhs, 1), al_at(blhs, 1)))):
                return (None, None, hcnt)
            else:
                rhs2, hc2 = xaf_disc_lgg_pair(arhs, brhs, hcnt)
                if (hc2 > 16):
                    return (None, None, hc2)
                else:
                    nb = xaf_mk_list_node([
                        xaf_mk_item(None, [sym("atom"), al_at(alhs, 1), al_at(alhs, 2), -1, -1, -1, al_at(alhs, 6)], ""),
                        xaf_mk_item(None, rhs2, "")
                    ], None)
                    return xaf_disc_lgg_let_bnds(tail(aitems), tail(bitems), hc2, cons(xaf_mk_item(None, nb, ""), acc))

# Compute pairwise LGG across `cond` clauses of matching length.
def xaf_disc_lgg_cond_cls(acls, bcls, hcnt, acc):
    if (hcnt > 16):
        return (None, None, hcnt)
    elif ((acls is None) and (bcls is None)):
        return (True, reverse(acc), hcnt)
    elif ((acls is None) or (bcls is None)):
        return (None, None, hcnt)
    else:
        ac = xaf_item_node(head(acls))
        bc = xaf_item_node(head(bcls))
        if ((not al_eq(al_at(ac, 0), sym("list"))) or
            (not al_eq(al_at(bc, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(ac, 1)), xaf_list_len(al_at(bc, 1))))):
            return (None, None, hcnt)
        else:
            okc, xs2, hc2 = xaf_disc_lgg_items(al_at(ac, 1), al_at(bc, 1), hcnt, None)
            if (okc is None):
                return (None, None, hc2)
            else:
                return xaf_disc_lgg_cond_cls(tail(acls), tail(bcls), hc2, cons(xaf_mk_item(None, xaf_mk_list_node(xs2, None), ""), acc))

# Compute pairwise LGG across `case` clauses, requiring identical datum keys.
def xaf_disc_lgg_case_cls(acls, bcls, hcnt, acc):
    if (hcnt > 16):
        return (None, None, hcnt)
    elif ((acls is None) and (bcls is None)):
        return (True, reverse(acc), hcnt)
    elif ((acls is None) or (bcls is None)):
        return (None, None, hcnt)
    else:
        ac = xaf_item_node(head(acls))
        bc = xaf_item_node(head(bcls))
        if ((not al_eq(al_at(ac, 0), sym("list"))) or
            (not al_eq(al_at(bc, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(ac, 1)), xaf_list_len(al_at(bc, 1)))) or
            (al_at(ac, 1) is None) or
            (not al_truthy(xaf_disc_exact_eq(xaf_item_node(head(al_at(ac, 1))), xaf_item_node(head(al_at(bc, 1))))))):
            return (None, None, hcnt)
        else:
            okb, b2, hc2 = xaf_disc_lgg_items(tail(al_at(ac, 1)), tail(al_at(bc, 1)), hcnt, None)
            if (okb is None):
                return (None, None, hc2)
            else:
                nc = xaf_mk_list_node(cons(head(al_at(ac, 1)), b2), None)
                return xaf_disc_lgg_case_cls(tail(acls), tail(bcls), hc2, cons(xaf_mk_item(None, nc, ""), acc))

# Compute Plotkin's least general generalization (anti-unification) of two AST nodes with a 16-hole cap.
def xaf_disc_lgg_pair(a, b, hcnt):
    if al_truthy(xaf_disc_is_hole_p(a)):
        return (a, hcnt)
    elif (al_truthy(xaf_disc_non_tmpl_node_p(a)) or al_truthy(xaf_disc_non_tmpl_node_p(b))):
        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
    elif (not al_eq(al_at(a, 0), al_at(b, 0))):
        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
    elif al_eq(al_at(a, 0), sym("atom")):
        if (al_eq(xaf_is_sym_node(a), xaf_is_sym_node(b)) and al_equal(al_at(a, 1), al_at(b, 1))):
            return ([sym("atom"), al_at(a, 1), al_at(a, 2), -1, -1, -1, al_at(a, 6)], hcnt)
        else:
            return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
    elif al_eq(al_at(a, 0), sym("quote")):
        if (al_equal(al_at(a, 1), "'") and
            al_equal(al_at(b, 1), "'") and
            al_truthy(xaf_t2_quote_literal_ok_p(a)) and
            al_truthy(xaf_disc_exact_eq(a, b))):
            return (xaf_disc_strip_spans(a), hcnt)
        else:
            return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
    elif al_eq(al_at(a, 0), sym("list")):
        aitems = al_at(a, 1)
        bitems = al_at(b, 1)
        if ((aitems is None) and (bitems is None)):
            return (xaf_mk_list_node(None, None), hcnt)
        elif ((aitems is None) or
            (bitems is None) or
            (not al_num_eq(xaf_list_len(aitems), xaf_list_len(bitems)))):
            return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
        else:
            ahd = xaf_item_node(head(aitems))
            bhd = xaf_item_node(head(bitems))
            ahn = xaf_sym_low(ahd)
            bhn = xaf_sym_low(bhd)
            if ((ahn is None) or (bhn is None) or (not al_equal(al_at(ahd, 1), al_at(bhd, 1)))):
                return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
            elif al_equal(ahn, "quote"):
                if (al_num_eq(xaf_list_len(aitems), 2) and
                    al_truthy(xaf_t2_quote_literal_ok_p(xaf_item_node(head(tail(aitems))))) and
                    al_truthy(xaf_disc_exact_eq(a, b))):
                    return (xaf_disc_strip_spans(a), hcnt)
                else:
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
            elif ((al_equal(ahn, "let") or al_equal(ahn, "let*") or al_equal(ahn, "par-let")) and
                (xaf_list_len(aitems) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(aitems))), 0), sym("list")) and
                al_eq(al_at(xaf_item_node(head(tail(bitems))), 0), sym("list"))):
                okb, b2, hc1 = xaf_disc_lgg_let_bnds(al_at(xaf_item_node(head(tail(aitems))), 1), al_at(xaf_item_node(head(tail(bitems))), 1), hcnt, None)
                if (okb is None):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    okbd, bd2, hc2 = xaf_disc_lgg_items(tail(tail(aitems)), tail(tail(bitems)), hc1, None)
                    if (okbd is None):
                        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    else:
                        return (xaf_mk_list_node(cons(
                            xaf_mk_item(None, [sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, True], ""),
                            cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)
                        ), None), hc2)
            elif (al_equal(ahn, "cond") and pairp(tail(aitems))):
                okc, c2, hc1 = xaf_disc_lgg_cond_cls(tail(aitems), tail(bitems), hcnt, None)
                if (okc is None):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    return (xaf_mk_list_node(cons(xaf_mk_item(None, [sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, True], ""), c2), None), hc1)
            elif (al_equal(ahn, "lambda") and
                (xaf_list_len(aitems) >= 3) and
                al_truthy(xaf_disc_exact_eq(xaf_item_node(head(tail(aitems))), xaf_item_node(head(tail(bitems)))))):
                lhdr_a, lbody_a = xaf_skip_lambda_header(tail(tail(aitems)))
                lhdr_b, lbody_b = xaf_skip_lambda_header(tail(tail(bitems)))
                if (not al_truthy(xaf_disc_exact_eq_list(lhdr_a, lhdr_b))):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    okbd, bd2, hc1 = xaf_disc_lgg_items(lbody_a, lbody_b, hcnt, None)
                    if (okbd is None):
                        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    else:
                        return (xaf_mk_list_node(cons(
                            xaf_mk_item(None, [sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, True], ""),
                            cons(head(tail(aitems)), xaf_append(lhdr_a, bd2))
                        ), None), hc1)
            elif ((al_equal(ahn, "mv-let") or al_equal(ahn, "bind")) and
                (xaf_list_len(aitems) >= 4) and
                al_truthy(xaf_disc_exact_eq(xaf_item_node(head(tail(aitems))), xaf_item_node(head(tail(bitems)))))):
                p2, hc1 = xaf_disc_lgg_pair(xaf_item_node(nth(2, aitems)), xaf_item_node(nth(2, bitems)), hcnt)
                if (hc1 > 16):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    okbd, bd2, hc2 = xaf_disc_lgg_items(tail(tail(tail(aitems))), tail(tail(tail(bitems))), hc1, None)
                    if (okbd is None):
                        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    else:
                        return (xaf_mk_list_node(cons(
                            xaf_mk_item(None, [sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, True], ""),
                            cons(head(tail(aitems)), cons(xaf_mk_item(None, p2, ""), bd2))
                        ), None), hc2)
            elif ((al_equal(ahn, "case") or al_equal(ahn, "match")) and (xaf_list_len(aitems) >= 2)):
                k2, hc1 = xaf_disc_lgg_pair(xaf_item_node(head(tail(aitems))), xaf_item_node(head(tail(bitems))), hcnt)
                if (hc1 > 16):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    okc, c2, hc2 = xaf_disc_lgg_case_cls(tail(tail(aitems)), tail(tail(bitems)), hc1, None)
                    if (okc is None):
                        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                    else:
                        return (xaf_mk_list_node(cons(
                            xaf_mk_item(None, [sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, True], ""),
                            cons(xaf_mk_item(None, k2, ""), c2)
                        ), None), hc2)
            elif (al_equal(ahn, "lambda") or
                al_equal(ahn, "mv-let") or
                al_equal(ahn, "bind") or
                al_equal(ahn, "case") or
                al_equal(ahn, "match") or
                al_equal(ahn, "recv-match")):
                return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
            else:
                oka, as2, hc1 = xaf_disc_lgg_items(tail(aitems), tail(bitems), hcnt, None)
                if (oka is None):
                    return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
                else:
                    return (xaf_mk_list_node(cons(xaf_mk_item(None, [sym("atom"), al_at(ahd, 1), ahn, -1, -1, -1, True], ""), as2), None), hc1)
    else:
        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))

# Re-index holes in deterministic left-to-right DFS order so hole IDs are contiguous 0..H-1.
def xaf_disc_reindex_holes_items(items, hcnt, acc):
    if (items is None):
        return (reverse(acc), hcnt)
    else:
        nd2, hc2 = xaf_disc_reindex_holes(xaf_item_node(head(items)), hcnt)
        return xaf_disc_reindex_holes_items(tail(items), hc2, cons(xaf_mk_item(None, nd2, ""), acc))

# Relabel LGG holes sequentially (0..H-1) in deterministic left-to-right DFS order.
def xaf_disc_reindex_holes(nd, hcnt):
    if al_truthy(xaf_disc_is_hole_p(nd)):
        return ([sym("hole"), hcnt], al_wrap((hcnt + 1)))
    elif al_eq(al_at(nd, 0), sym("list")):
        xs2, hc2 = xaf_disc_reindex_holes_items(al_at(nd, 1), hcnt, None)
        return (xaf_mk_list_node(xs2, None), hc2)
    else:
        return (nd, hcnt)

# Fold pairwise LGG over all instances in a bucket and reindex the resulting holes.
def xaf_disc_lgg_fold(cur, rest, hcnt):
    if (al_truthy(xaf_disc_is_hole_p(cur)) or (hcnt > 16)):
        return (None, None, 0)
    elif (rest is None):
        cur2, hc2 = xaf_disc_reindex_holes(cur, 0)
        if ((hc2 >= 1) and (hc2 <= 16) and al_eq(al_at(cur2, 0), sym("list")) and pairp(al_at(cur2, 1))):
            return (True, cur2, hc2)
        else:
            return (None, None, 0)
    else:
        nxt, hc2 = xaf_disc_lgg_pair(cur, al_at(head(rest), 0), hcnt)
        return xaf_disc_lgg_fold(nxt, tail(rest), hc2)

# Generalize a bucket of alpha-normalized instances into a single hole-bearing template.
def xaf_disc_lgg_bucket(insts):
    t0, hc0 = xaf_disc_sanitize_init(al_at(head(insts), 0), 0)
    return xaf_disc_lgg_fold(t0, tail(insts), hc0)

# Track enclosing binding dependencies and exact lexical scope for purity checks.
# Extract hole values and track enclosing gensym/lexical scopes across `let`/`let*` bindings.
def xaf_disc_extract_let_bnds(titems, nitems, gs_map, outer_b, cur_b, seq_p, new_gs, hmap):
    if ((titems is None) and (nitems is None)):
        return (True, hmap, (gs_map if al_truthy(seq_p) else new_gs), cur_b)
    elif ((titems is None) or (nitems is None)):
        return (None, None, None, None)
    else:
        tb = xaf_item_node(head(titems))
        nb = xaf_item_node(head(nitems))
        if ((not al_eq(al_at(tb, 0), sym("list"))) or
            (not al_eq(al_at(nb, 0), sym("list"))) or
            (not al_num_eq(xaf_list_len(al_at(tb, 1)), 2)) or
            (not al_num_eq(xaf_list_len(al_at(nb, 1)), 2))):
            return (None, None, None, None)
        else:
            tlhs = xaf_item_node(head(al_at(tb, 1)))
            trhs = xaf_item_node(head(tail(al_at(tb, 1))))
            nrhs = xaf_item_node(head(tail(al_at(nb, 1))))
            eval_b = (cur_b if al_truthy(seq_p) else outer_b)
            bnm = xaf_bnd_lhs_sym(nb)
            cur_b2 = (cur_b if (bnm is None) else map_put(cur_b, bnm, True))
            ok1, hm1 = xaf_disc_extract_holes(trhs, nrhs, gs_map, eval_b, hmap)
            if (ok1 is None):
                return (None, None, None, None)
            elif al_truthy(xaf_is_gs_node_p(tlhs)):
                gs = al_at(tlhs, 2)
                return xaf_disc_extract_let_bnds(tail(titems), tail(nitems), (map_put(gs_map, gs, True) if al_truthy(seq_p) else gs_map), outer_b, cur_b2, seq_p, map_put(new_gs, gs, True), hm1)
            else:
                return xaf_disc_extract_let_bnds(tail(titems), tail(nitems), gs_map, outer_b, cur_b2, seq_p, new_gs, hm1)

# Recursively extract concrete hole expressions across parallel template and instance item lists.
def xaf_disc_extract_items(titems, nitems, gs_map, cur_b, hmap):
    if ((titems is None) and (nitems is None)):
        return (True, hmap)
    elif ((titems is None) or (nitems is None)):
        return (None, None)
    else:
        ok1, hm1 = xaf_disc_extract_holes(xaf_item_node(head(titems)), xaf_item_node(head(nitems)), gs_map, cur_b, hmap)
        if (ok1 is None):
            return (None, None)
        else:
            return xaf_disc_extract_items(tail(titems), tail(nitems), gs_map, cur_b, hm1)

# Record auto-gensym parameter names from a template `lambda`/`bind` header into the active gensym map.
def xaf_disc_param_gensyms(items, gs_map):
    if (items is None):
        return gs_map
    else:
        param = xaf_item_node(head(items))
        return xaf_disc_param_gensyms(tail(items), (map_put(gs_map, al_at(param, 2), True) if al_truthy(xaf_is_gs_node_p(param)) else gs_map))

# Record any enclosing template gensym symbols referenced inside a hole's concrete expression.
def xaf_disc_note_captures(names, nd, captures):
    if (names is None):
        return captures
    else:
        name = head(names)
        return xaf_disc_note_captures(tail(names), nd, (
            captures
            if ((name in captures) or (not al_truthy(xaf_mentions_sym(nd, name))))
            else map_put(captures, name, True)
        ))

# Extract concrete hole expressions across `match` clauses while extending lexical scope with pattern variables.
def xaf_disc_extract_match_cls(tcls, ncls, gs_map, cur_b, hmap):
    if ((tcls is None) and (ncls is None)):
        return (True, hmap)
    elif ((tcls is None) or (ncls is None)):
        return (None, None)
    else:
        tc = xaf_item_node(head(tcls))
        nc = xaf_item_node(head(ncls))
        if ((not al_eq(al_at(tc, 0), sym("list"))) or
            (not al_eq(al_at(nc, 0), sym("list"))) or
            (al_at(tc, 1) is None) or
            (al_at(nc, 1) is None) or
            (not al_num_eq(xaf_list_len(al_at(tc, 1)), xaf_list_len(al_at(nc, 1))))):
            return (None, None)
        else:
            npat = xaf_item_node(head(al_at(nc, 1)))
            b2 = xaf_bind_pat_vars(npat, cur_b)
            ok1, hm1 = xaf_disc_extract_items(tail(al_at(tc, 1)), tail(al_at(nc, 1)), gs_map, b2, hmap)
            if (ok1 is None):
                return (None, None)
            else:
                return xaf_disc_extract_match_cls(tail(tcls), tail(ncls), gs_map, cur_b, hm1)

# Map each template hole ID to its concrete subtree and lexical bound map, recording any captured template gensyms.
def xaf_disc_extract_holes(tnd, nd, gs_map, cur_b, hmap):
    if al_truthy(xaf_disc_is_hole_p(tnd)):
        next = map_put(hmap, al_at(tnd, 1), cons(nd, cur_b))
        captures = hmap.get(sym("captures"))
        return (True, (
            map_put(next, sym("captures"), xaf_disc_note_captures(map_keys(gs_map), nd, captures))
            if al_truthy(xaf_mentions_any(nd, gs_map))
            else next
        ))
    elif (al_eq(al_at(tnd, 0), sym("list")) and al_eq(al_at(nd, 0), sym("list"))):
        tits = al_at(tnd, 1)
        nits = al_at(nd, 1)
        if ((tits is None) or (not al_num_eq(xaf_list_len(tits), xaf_list_len(nits)))):
            if ((tits is None) and (nits is None)):
                return (True, hmap)
            else:
                return (None, None)
        else:
            thn = xaf_sym_low(xaf_item_node(head(tits)))
            if al_equal(thn, "quote"):
                return (True, hmap)
            elif ((al_equal(thn, "let") or al_equal(thn, "let*") or al_equal(thn, "par-let")) and
                (xaf_list_len(tits) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(tits))), 0), sym("list")) and
                al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list"))):
                okb, hm1, gs2, b2 = xaf_disc_extract_let_bnds(al_at(xaf_item_node(head(tail(tits))), 1), al_at(xaf_item_node(head(tail(nits))), 1), gs_map, cur_b, cur_b, al_equal(thn, "let*"), gs_map, hmap)
                if (okb is None):
                    return (None, None)
                else:
                    return xaf_disc_extract_items(tail(tail(tits)), tail(tail(nits)), gs2, b2, hm1)
            elif (al_equal(thn, "lambda") and
                (xaf_list_len(tits) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list"))):
                b2 = xaf_bind_params_map(al_at(xaf_item_node(head(tail(nits))), 1), cur_b)
                gs2 = xaf_disc_param_gensyms(al_at(xaf_item_node(head(tail(tits))), 1), gs_map)
                _lhdr_t, lbody_t = xaf_skip_lambda_header(tail(tail(tits)))
                _lhdr_n, lbody_n = xaf_skip_lambda_header(tail(tail(nits)))
                return xaf_disc_extract_items(lbody_t, lbody_n, gs2, b2, hmap)
            elif ((al_equal(thn, "mv-let") or al_equal(thn, "bind")) and
                (xaf_list_len(tits) >= 4) and
                al_eq(al_at(xaf_item_node(head(tail(nits))), 0), sym("list"))):
                okp, hm1 = xaf_disc_extract_holes(xaf_item_node(nth(2, tits)), xaf_item_node(nth(2, nits)), gs_map, cur_b, hmap)
                if (okp is None):
                    return (None, None)
                else:
                    b2 = xaf_bind_params_map(al_at(xaf_item_node(head(tail(nits))), 1), cur_b)
                    gs2 = xaf_disc_param_gensyms(al_at(xaf_item_node(head(tail(tits))), 1), gs_map)
                    return xaf_disc_extract_items(tail(tail(tail(tits))), tail(tail(tail(nits))), gs2, b2, hm1)
            elif (al_equal(thn, "match") and (xaf_list_len(tits) >= 2)):
                ok1, hm1 = xaf_disc_extract_holes(xaf_item_node(head(tail(tits))), xaf_item_node(head(tail(nits))), gs_map, cur_b, hmap)
                if (ok1 is None):
                    return (None, None)
                else:
                    return xaf_disc_extract_match_cls(tail(tail(tits)), tail(tail(nits)), gs_map, cur_b, hm1)
            else:
                return xaf_disc_extract_items(tits, nits, gs_map, cur_b, hmap)
    else:
        return (True, hmap)

# Purity-safe repeated-param collapsing across all instances in the bucket.
# Intersect hole purity flags across instances so only holes pure at every site can be merged.
def xaf_disc_update_purity(i, hcnt, hmap, fctx, pmap):
    if (i >= hcnt):
        return pmap
    else:
        prev = pmap.get(i)
        ent = hmap.get(i)
        keep = (xaf_expr_pure_p(head(ent), tail(ent), fctx) if al_truthy(prev) else None)
        return xaf_disc_update_purity(al_wrap((i + 1)), hcnt, hmap, fctx, map_put(pmap, i, keep))

# Initialize all hole purity flags to `t` before intersecting across bucket instances.
# !unique: pmap: (!map i64 bool), -> (!map i64 bool)
def xaf_disc_init_pure_map(i: int, hcnt: int, pmap: dict[int, bool]) -> dict[int, bool]:
    if (i >= hcnt):
        return pmap
    else:
        return xaf_disc_init_pure_map(al_wrap((i + 1)), hcnt, map_put(pmap, i, True))

# Seed candidate mergeable hole pairs `(i . j)` from the first instance where both holes are pure and identical.
def xaf_disc_init_pairs_inner(i, j, hcnt, hmap, pmap, acc):
    if (j >= hcnt):
        return acc
    else:
        ok = (
            (xaf_disc_exact_eq(head(hmap.get(i)), head(hmap.get(j))) if al_truthy(pmap.get(j)) else None)
            if al_truthy(pmap.get(i))
            else None
        )
        return xaf_disc_init_pairs_inner(i, al_wrap((j + 1)), hcnt, hmap, pmap, (cons(cons(i, j), acc) if al_truthy(ok) else acc))

# Collect all initial pure identical hole pairs `(i . j)` across `0 <= i < j < hcnt`.
def xaf_disc_init_pairs_outer(i, hcnt, hmap, pmap, acc):
    if (i >= hcnt):
        return reverse(acc)
    else:
        return xaf_disc_init_pairs_outer(al_wrap((i + 1)), hcnt, hmap, pmap, xaf_disc_init_pairs_inner(i, al_wrap((i + 1)), hcnt, hmap, pmap, acc))

# Retain only hole pairs that remain pure and structurally identical in the current instance.
def xaf_disc_filter_pairs(pairs, hmap, pmap, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        pr = head(pairs)
        h1 = head(pr)
        h2 = tail(pr)
        keep = (
            (xaf_disc_exact_eq(head(hmap.get(h1)), head(hmap.get(h2))) if al_truthy(pmap.get(h2)) else None)
            if al_truthy(pmap.get(h1))
            else None
        )
        return xaf_disc_filter_pairs(tail(pairs), hmap, pmap, (cons(pr, acc) if al_truthy(keep) else acc))

# Extract holes across every bucket instance to compute mergeable pure pairs and captured binders.
def xaf_disc_check_bucket_loop(tnd, insts, hcnt, first_p, pmap, pairs, captures, scoped_p):
    if (insts is None):
        return (True, pairs, captures)
    else:
        inst = head(insts)
        nd = al_at(inst, 0)
        bound = al_at(inst, 1)
        fctx = al_at(inst, 2)
        ok, hmap = xaf_disc_extract_holes(tnd, nd, {}, bound, map_put({}, sym("captures"), captures))
        if ((ok is None) or
            ((not al_truthy(scoped_p)) and (not (map_keys(hmap.get(sym("captures"))) is None)))):
            return (None, None, None)
        else:
            pmap2 = xaf_disc_update_purity(0, hcnt, hmap, fctx, pmap)
            pairs2 = (
                xaf_disc_init_pairs_outer(0, hcnt, hmap, pmap2, None)
                if al_truthy(first_p)
                else xaf_disc_filter_pairs(pairs, hmap, pmap2, None)
            )
            return xaf_disc_check_bucket_loop(tnd, tail(insts), hcnt, None, pmap2, pairs2, hmap.get(sym("captures")), scoped_p)

# Find the earliest canonical hole ID that a repeated pure hole merges into, or -1 if distinct.
def xaf_disc_find_merge_parent(h, pairs):
    if (pairs is None):
        return -1
    elif al_num_eq(tail(head(pairs)), h):
        return head(head(pairs))
    else:
        return xaf_disc_find_merge_parent(h, tail(pairs))

# Assign parameter names `p0..p5` to unique/merged holes, rejecting templates outside 1..6 parameters.
def xaf_disc_assign_params_loop(h, hcnt, pairs, h_to_p, pcnt, params_rev):
    if (h >= hcnt):
        if ((pcnt >= 1) and (pcnt <= 6)):
            return (True, h_to_p, reverse(params_rev))
        else:
            return (None, None, None)
    else:
        par = xaf_disc_find_merge_parent(h, pairs)
        if (par >= 0):
            return xaf_disc_assign_params_loop(al_wrap((h + 1)), hcnt, pairs, map_put(h_to_p, h, h_to_p.get(par)), pcnt, params_rev)
        elif (pcnt >= 6):
            return (None, None, None)
        else:
            pname = ("p" + str(pcnt))
            return xaf_disc_assign_params_loop(al_wrap((h + 1)), hcnt, pairs, map_put(h_to_p, h, pname), al_wrap((pcnt + 1)), cons(pname, params_rev))

# Expose a binder as a syntax argument only when a hole uses it. The macro
# reuses the caller's binder and splices its dependent fragment verbatim.
def xaf_disc_binder_params(names, idx, lifted, params):
    if (names is None):
        return (lifted, params)
    else:
        pname = ("b" + str(idx))
        return xaf_disc_binder_params(tail(names), al_wrap((idx + 1)), map_put(lifted, head(names), pname), cons(pname, params))

# Build a synthetic `,param` unquote node for inserting a macro parameter into a quasiquote template.
def xaf_disc_unquote_param(name):
    return [sym("quote"), ",", xaf_mk_sym_item(name), -1, -1, -1]

# Replace holes and lifted binders with unquoted parameters across a list of template items.
def xaf_disc_fill_holes_items(items, h_to_p, lifted, acc):
    if (items is None):
        return reverse(acc)
    else:
        nd2 = xaf_disc_fill_holes(xaf_item_node(head(items)), h_to_p, lifted)
        return xaf_disc_fill_holes_items(tail(items), h_to_p, lifted, cons(xaf_mk_item(None, nd2, ""), acc))

# Substitute LGG holes and captured scoped binders with `,pN` / `,bN` unquotes to form a macro template.
def xaf_disc_fill_holes(nd, h_to_p, lifted):
    if al_truthy(xaf_disc_is_hole_p(nd)):
        return xaf_disc_unquote_param(h_to_p.get(al_at(nd, 1)))
    elif (al_truthy(xaf_is_gs_node_p(nd)) and (al_at(nd, 2) in lifted)):
        return xaf_disc_unquote_param(lifted.get(al_at(nd, 2)))
    elif (al_eq(al_at(nd, 0), sym("list")) and (not al_equal(xaf_list_head_low(nd), "quote"))):
        return xaf_mk_list_node(xaf_disc_fill_holes_items(al_at(nd, 1), h_to_p, lifted, None), None)
    else:
        return nd

# Canonical renumbering of surviving auto-gensyms to v0#, v1#, ...
# Renumber surviving auto-gensym binders inside `let`/`let*` headers to canonical `v0#`, `v1#`, ... order.
def xaf_disc_renum_let_bnds(bitems, outer_ren, cur_ren, gcnt, seq_p, acc):
    if (bitems is None):
        return (reverse(acc), cur_ren, gcnt)
    else:
        bnd = xaf_item_node(head(bitems))
        if (al_eq(al_at(bnd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd, 1)), 2)):
            lhs = xaf_item_node(head(al_at(bnd, 1)))
            rhs = xaf_item_node(head(tail(al_at(bnd, 1))))
            eval_ren = (cur_ren if al_truthy(seq_p) else outer_ren)
            rhs2, g1 = xaf_disc_renum_gs(rhs, eval_ren, gcnt)
            if al_truthy(xaf_is_gs_node_p(lhs)):
                old = al_at(lhs, 2)
                ngs = ("v" + str(g1) + "#")
                lhs2 = [sym("atom"), ngs, ngs, -1, -1, -1, True]
                nb = xaf_mk_list_node([xaf_mk_item(None, lhs2, ""), xaf_mk_item(None, rhs2, "")], None)
                return xaf_disc_renum_let_bnds(tail(bitems), outer_ren, map_put(cur_ren, old, ngs), al_wrap((g1 + 1)), seq_p, cons(xaf_mk_item(None, nb, ""), acc))
            else:
                nb = xaf_mk_list_node([xaf_mk_item(None, lhs, ""), xaf_mk_item(None, rhs2, "")], None)
                return xaf_disc_renum_let_bnds(tail(bitems), outer_ren, cur_ren, g1, seq_p, cons(xaf_mk_item(None, nb, ""), acc))
        else:
            return xaf_disc_renum_let_bnds(tail(bitems), outer_ren, cur_ren, gcnt, seq_p, cons(head(bitems), acc))

# Apply canonical auto-gensym renumbering across a list of template items.
def xaf_disc_renum_items(items, ren, gcnt, acc):
    if (items is None):
        return (reverse(acc), gcnt)
    else:
        nd2, g1 = xaf_disc_renum_gs(xaf_item_node(head(items)), ren, gcnt)
        return xaf_disc_renum_items(tail(items), ren, g1, cons(xaf_mk_item(None, nd2, ""), acc))

# Renumber surviving auto-gensym parameters in `lambda`/`bind` headers to canonical `vN#` names.
def xaf_disc_renum_params(items, ren, gcnt, acc):
    if (items is None):
        return (xaf_mk_list_node(reverse(acc), None), ren, gcnt)
    else:
        param = xaf_item_node(head(items))
        if al_truthy(xaf_is_gs_node_p(param)):
            gs = ("v" + str(gcnt) + "#")
            return xaf_disc_renum_params(tail(items), map_put(ren, al_at(param, 2), gs), al_wrap((gcnt + 1)), cons(xaf_mk_sym_item(gs), acc))
        else:
            return xaf_disc_renum_params(tail(items), ren, gcnt, cons(head(items), acc))

# Walk a template to canonically renumber remaining auto-gensyms in deterministic DFS order.
def xaf_disc_renum_gs(nd, ren, gcnt):
    if (not (xaf_unq_inner(nd) is None)):
        return (nd, gcnt)
    elif al_eq(al_at(nd, 0), sym("atom")):
        if (al_truthy(xaf_is_gs_node_p(nd)) and (al_at(nd, 2) in ren)):
            ngs = ren.get(al_at(nd, 2))
            return ([sym("atom"), ngs, ngs, -1, -1, -1, True], gcnt)
        else:
            return (nd, gcnt)
    elif al_eq(al_at(nd, 0), sym("quote")):
        return (nd, gcnt)
    elif al_eq(al_at(nd, 0), sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return (nd, gcnt)
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if al_equal(hn, "quote"):
                return (nd, gcnt)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                b2, ren2, g1 = xaf_disc_renum_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), ren, ren, gcnt, al_equal(hn, "let*"), None)
                bd2, g2 = xaf_disc_renum_items(tail(tail(items)), ren2, g1, None)
                return (xaf_mk_list_node(cons(head(items), cons(xaf_mk_item(None, xaf_mk_list_node(b2, None), ""), bd2)), None), g2)
            elif (al_equal(hn, "lambda") and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                params, ren2, g1 = xaf_disc_renum_params(al_at(xaf_item_node(head(tail(items))), 1), ren, gcnt, None)
                lhdr, lbody = xaf_skip_lambda_header(tail(tail(items)))
                body, g2 = xaf_disc_renum_items(lbody, ren2, g1, None)
                return (xaf_mk_list_node(cons(head(items), cons(xaf_mk_item(None, params, ""), xaf_append(lhdr, body))), None), g2)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                (xaf_list_len(items) >= 4) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                producer, g1 = xaf_disc_renum_gs(xaf_item_node(nth(2, items)), ren, gcnt)
                params, ren2, g2 = xaf_disc_renum_params(al_at(xaf_item_node(head(tail(items))), 1), ren, g1, None)
                body, g3 = xaf_disc_renum_items(tail(tail(tail(items))), ren2, g2, None)
                return (xaf_mk_list_node(cons(head(items), cons(xaf_mk_item(None, params, ""), cons(xaf_mk_item(None, producer, ""), body))), None), g3)
            else:
                xs2, g1 = xaf_disc_renum_items(items, ren, gcnt, None)
                return (xaf_mk_list_node(xs2, None), g1)
    else:
        return (nd, gcnt)

# Build a lookup map of a candidate template's declared parameter names.
def xaf_disc_make_pset(params, acc):
    if (params is None):
        return acc
    else:
        return xaf_disc_make_pset(tail(params), map_put(acc, head(params), True))

# Certify a discovered `(params, tmpl)` pair using the same Tier 2 validator used by `--fold-macros`.
def xaf_disc_validate_cand(params, tmpl):
    k = xaf_list_len(params)
    if ((k < 1) or
        (k > 6) or
        (not al_eq(al_at(tmpl, 0), sym("list"))) or
        (al_at(tmpl, 1) is None) or
        al_truthy(xaf_t2_bad_tmpl_head_p(xaf_item_node(head(al_at(tmpl, 1)))))):
        return None
    else:
        pset = xaf_disc_make_pset(params, {})
        fctx0 = [{}, None, {}, {}, None, {}, {}, None, {}]
        okt, used = xaf_t2_validate_tmpl(tmpl, pset, None, {}, fctx0)
        return (xaf_t2_all_params_used_p(params, used) if al_truthy(okt) else None)

# Collect free literal symbols in a candidate template (for non-anaphoric check)
# Collect free literal symbols from `let`/`let*` binding RHSs while adding LHS binders to template-local scope.
def xaf_disc_tmpl_free_let_bnds(bitems, outer_l, cur_l, seq_p, acc):
    if (bitems is None):
        return (cur_l, acc)
    else:
        bnd = xaf_item_node(head(bitems))
        if (al_eq(al_at(bnd, 0), sym("list")) and al_num_eq(xaf_list_len(al_at(bnd, 1)), 2)):
            lhs = xaf_item_node(head(al_at(bnd, 1)))
            rhs = xaf_item_node(head(tail(al_at(bnd, 1))))
            acc1 = xaf_disc_tmpl_free_syms(rhs, (cur_l if al_truthy(seq_p) else outer_l), acc)
            bnm = xaf_bnd_lhs_sym(bnd)
            cur_l2 = (cur_l if (bnm is None) else map_put(cur_l, bnm, True))
            return xaf_disc_tmpl_free_let_bnds(tail(bitems), outer_l, cur_l2, seq_p, acc1)
        else:
            return xaf_disc_tmpl_free_let_bnds(tail(bitems), outer_l, cur_l, seq_p, acc)

# Accumulate free literal symbols across a list of template items.
def xaf_disc_tmpl_free_items(items, tloc, acc):
    if (items is None):
        return acc
    else:
        return xaf_disc_tmpl_free_items(tail(items), tloc, xaf_disc_tmpl_free_syms(xaf_item_node(head(items)), tloc, acc))

# Collect all free literal symbols in a candidate template to filter out anaphoric captures.
def xaf_disc_tmpl_free_syms(nd, tloc, acc):
    if (not (xaf_unq_inner(nd) is None)):
        return acc
    elif al_eq(al_at(nd, 0), sym("quote")):
        return acc
    elif al_eq(al_at(nd, 0), sym("atom")):
        if (al_truthy(xaf_is_sym_node(nd)) and (not al_truthy(xaf_is_gs_node_p(nd)))):
            low = al_at(nd, 2)
            if (al_equal(low, "nil") or
                al_equal(low, "t") or
                al_num_eq(al_at(low, 0), 58) or
                al_num_eq(al_at(low, 0), 33) or
                (low in tloc)):
                return acc
            else:
                return cons(low, acc)
        else:
            return acc
    elif al_eq(al_at(nd, 0), sym("list")):
        items = al_at(nd, 1)
        if (items is None):
            return acc
        else:
            hn = xaf_sym_low(xaf_item_node(head(items)))
            if al_equal(hn, "quote"):
                return acc
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                tloc2, acc1 = xaf_disc_tmpl_free_let_bnds(al_at(xaf_item_node(head(tail(items))), 1), tloc, tloc, al_equal(hn, "let*"), acc)
                return xaf_disc_tmpl_free_items(tail(tail(items)), tloc2, acc1)
            elif (al_equal(hn, "lambda") and
                (xaf_list_len(items) >= 3) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                _lhdr, lbody = xaf_skip_lambda_header(tail(tail(items)))
                return xaf_disc_tmpl_free_items(lbody, xaf_bind_params_map(al_at(xaf_item_node(head(tail(items))), 1), tloc), acc)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                (xaf_list_len(items) >= 4) and
                al_eq(al_at(xaf_item_node(head(tail(items))), 0), sym("list"))):
                acc1 = xaf_disc_tmpl_free_syms(xaf_item_node(nth(2, items)), tloc, acc)
                return xaf_disc_tmpl_free_items(tail(tail(tail(items))), xaf_bind_params_map(al_at(xaf_item_node(head(tail(items))), 1), tloc), acc1)
            else:
                return xaf_disc_tmpl_free_items(items, tloc, acc)
    else:
        return acc

# Test whether any free literal symbol in a template is shadowed by a site's lexical bindings.
def xaf_disc_captures_bound_p(fsyms, bound):
    if (fsyms is None):
        return None
    elif (head(fsyms) in bound):
        return True
    else:
        return xaf_disc_captures_bound_p(tail(fsyms), bound)

# Exact O(1) structural pre-filter on child 1 & child 2 of a template list.
# Returns nil (wildcard) or #(list len head-low) / #(list-len len) / #(atom low).
def xaf_disc_child_flt(tc):
    if (not (xaf_unq_inner(tc) is None)):
        return None
    elif al_eq(al_at(tc, 0), sym("atom")):
        if al_truthy(xaf_is_gs_node_p(tc)):
            return None
        else:
            return [sym("atom"), al_at(tc, 2)]
    elif al_eq(al_at(tc, 0), sym("list")):
        its = al_at(tc, 1)
        if (its is None):
            return [sym("list-len"), 0]
        else:
            hd = xaf_item_node(head(its))
            if ((xaf_unq_inner(hd) is None) and
                al_truthy(xaf_is_sym_node(hd)) and
                (not al_truthy(xaf_is_gs_node_p(hd)))):
                return [sym("list"), xaf_list_len(its), al_at(hd, 2)]
            else:
                return [sym("list-len"), xaf_list_len(its)]
    else:
        return None

# Evaluate a precomputed O(1) structural child filter (`'atom`, `'list`, or `'list-len`) against a candidate CST child node.
def xaf_disc_child_match_p(flt, nc):
    if (flt is None):
        return True
    else:
        fk = al_at(flt, 0)
        if al_eq(fk, sym("atom")):
            return (al_eq(al_at(nc, 0), sym("atom")) and al_equal(al_at(nc, 2), al_at(flt, 1)))
        elif al_eq(fk, sym("list")):
            return (
                (
                    lambda its:
                        (
                            (
                                lambda hd:
                                    (
                                        (al_equal(al_at(hd, 2), al_at(flt, 2)) and al_bool(al_num_eq(xaf_list_len(its), al_at(flt, 1))))
                                        if al_truthy(xaf_is_sym_node(hd))
                                        else None
                                    )
                            )(xaf_item_node(head(its)))
                            if pairp(its)
                            else None
                        )
                )(al_at(nc, 1))
                if al_eq(al_at(nc, 0), sym("list"))
                else None
            )
        else:
            return (
                al_eq(al_at(nc, 0), sym("list")) and
                al_bool(al_num_eq(xaf_list_len(al_at(nc, 1)), al_at(flt, 1)))
            )

# Apply child-1 and child-2 structural pre-filters to reject non-matching macro sites before running the full Tier 2 matcher.
def xaf_disc_node_flt_ok(f1, f2, nd):
    its = al_at(nd, 1)
    return (
        (True if (f2 is None) else xaf_disc_child_match_p(f2, xaf_item_node(nth(2, its))))
        if al_truthy((True if (f1 is None) else xaf_disc_child_match_p(f1, xaf_item_node(head(tail(its))))))
        else None
    )

# Count non-overlapping Tier 2 foldable matches and exact AST node savings across candidate sites.
def xaf_disc_count_matches_loop(spec, fsyms, f1, f2, sites, rem_cnt, min_need, cur_file, skip_until, cnt, savings):
    if (sites is None):
        return (cnt, savings)
    elif (al_wrap((cnt + rem_cnt)) < min_need):
        return (0, 0)
    else:
        s = head(sites)
        fidx = al_at(s, 0)
        in_id = al_at(s, 1)
        out_id = al_at(s, 2)
        nd = al_at(s, 3)
        bound = al_at(s, 4)
        fctx = al_at(s, 5)
        sk = (skip_until if al_num_eq(fidx, cur_file) else -1)
        if ((in_id <= sk) or
            (not al_truthy(xaf_disc_node_flt_ok(f1, f2, nd))) or
            al_truthy(xaf_disc_captures_bound_p(fsyms, bound))):
            return xaf_disc_count_matches_loop(spec, fsyms, f1, f2, tail(sites), al_wrap((rem_cnt - 1)), min_need, fidx, sk, cnt, savings)
        else:
            ok, call_nd, ncnt = xaf_try_one_t2_core(spec, nd, bound, fctx, True, al_at(s, 7), al_at(s, 6), al_at(s, 8))
            if al_truthy(ok):
                old_sz = (al_at(s, 8) if (al_at(s, 8) > 0) else xaf_ast_node_count(nd))
                return xaf_disc_count_matches_loop(spec, fsyms, f1, f2, tail(sites), al_wrap((rem_cnt - 1)), min_need, fidx, out_id, al_wrap((cnt + 1)), al_wrap((savings + al_wrap((old_sz - ncnt)))))
            else:
                return xaf_disc_count_matches_loop(spec, fsyms, f1, f2, tail(sites), al_wrap((rem_cnt - 1)), min_need, fidx, sk, cnt, savings)

# Build the secondary site-index key (`:A:<atom>` or `:L:<len>:<head>`) from a template's child-1 filter to narrow candidate site lookups.
def xaf_disc_tmpl_subkey(hak, f1):
    if (f1 is None):
        return None
    elif al_eq(al_at(f1, 0), sym("atom")):
        return (hak + ":A:" + al_at(f1, 1))
    elif al_eq(al_at(f1, 0), sym("list")):
        return (hak + ":L:" + str(al_at(f1, 1)) + ":" + al_at(f1, 2))
    else:
        return None

# Measure true non-overlapping match count and AST savings for a candidate template using the Tier 2 matcher.
def xaf_disc_count_matches(params, tmpl, site_idx, min_need):
    hak = xaf_disc_head_arity_key(tmpl)
    tits = al_at(tmpl, 1)
    f1 = (xaf_disc_child_flt(xaf_item_node(head(tail(tits)))) if pairp(tail(tits)) else None)
    subk = xaf_disc_tmpl_subkey(hak, f1)
    ent = site_idx.get((hak if (subk is None) else subk))
    if ((ent is None) or (head(ent) < min_need) or al_truthy(xaf_has_internal_sym_loop([tmpl]))):
        return (0, 0)
    else:
        tot = head(ent)
        sites = tail(ent)
        f1_chk = (f1 if (subk is None) else None)
        f2 = (
            xaf_disc_child_flt(xaf_item_node(nth(2, tits)))
            if (pairp(tail(tits)) and pairp(tail(tail(tits))))
            else None
        )
        fsyms = xaf_disc_tmpl_free_syms(tmpl, {}, None)
        spec = ["__xaf_disc_cand__", "__xaf_disc_cand__", params, tmpl]
        return xaf_disc_count_matches_loop(spec, fsyms, f1_chk, f2, sites, tot, min_need, -1, -1, 0, 0)

# Validate, deduplicate, and score a candidate template by MDL net node gain (`savings - def_overhead`).
def xaf_disc_score_template(params, tmpl, site_idx, min_gain, scoped_p, seen, cands):
    if (not al_truthy(xaf_disc_validate_cand(params, tmpl))):
        return (seen, cands)
    else:
        canon = xaf_disc_canon_str(tmpl)
        if (canon in seen):
            return (seen, cands)
        else:
            seen2 = map_put(seen, canon, True)
            arity = xaf_list_len(params)
            tmpl_sz = xaf_ast_node_count(tmpl)
            unit_savings = al_wrap((tmpl_sz - al_wrap((1 + arity))))
            def_ov = al_wrap(((5 if al_truthy(scoped_p) else 4) + al_wrap((arity + tmpl_sz))))
            if ((not al_truthy(scoped_p)) and (unit_savings <= 0)):
                return (seen2, cands)
            else:
                need_gain = al_wrap((min_gain + def_ov))
                min_need = (
                    3
                    if (al_truthy(scoped_p) or (need_gain <= 0))
                    else (
                        lambda ceil_m:
                            (ceil_m if (ceil_m > 3) else 3)
                    )(al_wrap((al_wrap((need_gain + al_wrap((unit_savings - 1)))) // unit_savings)))
                )
                matches, savings = xaf_disc_count_matches(params, tmpl, site_idx, min_need)
                gain = al_wrap(((savings if al_truthy(scoped_p) else al_wrap((matches * unit_savings))) - def_ov))
                if ((matches >= 3) and (gain >= min_gain)):
                    return (seen2, cons([gain, matches, arity, tmpl_sz, canon, params, tmpl], cands))
                else:
                    return (seen2, cands)

# Generalize a family of instances via LGG, collapse pure repeated holes, renumber gensyms, and score the candidate.
def xaf_disc_eval_family(insts, site_idx, min_gain, scoped_p, seen, cands):
    okl, tnd, hcnt = xaf_disc_lgg_bucket(insts)
    if (okl is None):
        return (seen, cands)
    else:
        okp, pairs, captures = xaf_disc_check_bucket_loop(tnd, insts, hcnt, True, xaf_disc_init_pure_map(0, hcnt, {}), None, {}, scoped_p)
        if (okp is None):
            return (seen, cands)
        else:
            oka, h_to_p, params = xaf_disc_assign_params_loop(0, hcnt, pairs, {}, 0, None)
            if (oka is None):
                return (seen, cands)
            else:
                lifted, binders = xaf_disc_binder_params(map_keys(captures), 0, {}, None)
                tmpl0 = xaf_disc_fill_holes(tnd, h_to_p, lifted)
                all_params = xaf_rev_append(binders, params)
                tmpl, gfin = xaf_disc_renum_gs(tmpl0, {}, 0)
                return xaf_disc_score_template(all_params, tmpl, site_idx, min_gain, scoped_p, seen, cands)

# Use at most five evenly spaced seeds, including the endpoints. Each pair
# proposes a template whose support is checked against all eligible sites.
def xaf_disc_sample_seeds(insts, last, pos, picked, acc):
    if al_num_eq(picked, 5):
        return reverse(acc)
    elif al_num_eq(pos, al_wrap((al_wrap((last * picked)) // 4))):
        return xaf_disc_sample_seeds(tail(insts), last, al_wrap((pos + 1)), al_wrap((picked + 1)), cons(head(insts), acc))
    else:
        return xaf_disc_sample_seeds(tail(insts), last, al_wrap((pos + 1)), picked, acc)

# Propose pairwise higher-order templates between one seed and remaining seeds to overcome noisy buckets.
def xaf_disc_eval_seed_pairs(seed, rest, site_idx, min_gain, seen, cands):
    if (rest is None):
        return (seen, cands)
    else:
        seen2, cands2 = xaf_disc_eval_family([seed, head(rest)], site_idx, min_gain, True, seen, cands)
        return xaf_disc_eval_seed_pairs(seed, tail(rest), site_idx, min_gain, seen2, cands2)

# Evaluate all unordered pairs of sampled bucket seeds in higher-order discovery mode.
def xaf_disc_eval_seeds(seeds, site_idx, min_gain, seen, cands):
    if (tail(seeds) is None):
        return (seen, cands)
    else:
        seen2, cands2 = xaf_disc_eval_seed_pairs(head(seeds), tail(seeds), site_idx, min_gain, seen, cands)
        return xaf_disc_eval_seeds(tail(seeds), site_idx, min_gain, seen2, cands2)

# Run template generalization and scoring over every skeleton bucket with at least 3 instances.
def xaf_disc_eval_buckets(bkeys, bmap, site_idx, min_gain, scoped_p, seen, cands):
    if (bkeys is None):
        return cands
    else:
        rinsts = bmap.get(head(bkeys))
        if ((rinsts is None) or (tail(rinsts) is None) or (tail(tail(rinsts)) is None)):
            return xaf_disc_eval_buckets(tail(bkeys), bmap, site_idx, min_gain, scoped_p, seen, cands)
        else:
            insts = reverse(rinsts)
            seen2, cands2 = xaf_disc_eval_family(insts, site_idx, min_gain, scoped_p, seen, cands)
            if (al_truthy(scoped_p) and pairp(tail(tail(tail(insts))))):
                size = xaf_list_len(insts)
                seeds = (insts if (size <= 5) else xaf_disc_sample_seeds(insts, al_wrap((size - 1)), 0, 0, None))
                seen3, cands3 = xaf_disc_eval_seeds(seeds, site_idx, min_gain, seen2, cands2)
                return xaf_disc_eval_buckets(tail(bkeys), bmap, site_idx, min_gain, scoped_p, seen3, cands3)
            else:
                return xaf_disc_eval_buckets(tail(bkeys), bmap, site_idx, min_gain, scoped_p, seen2, cands2)

# Total order comparator ranking candidates by MDL gain DESC, match count DESC, then canonical string ASC.
def xaf_disc_cand_better_p(a: list[Any], b: list[Any]) -> bool:
    ga = al_at(a, 0)
    gb = al_at(b, 0)
    if (ga > gb):
        return True
    elif (ga < gb):
        return None
    else:
        ma = al_at(a, 1)
        mb = al_at(b, 1)
        if (ma > mb):
            return True
        elif (ma < mb):
            return None
        else:
            return al_bool((xaf_disc_str_cmp(al_at(a, 4), al_at(b, 4)) < 0))

# Split a list into two alternating halves for deterministic merge sort.
def xaf_disc_split_loop[A](xs: list[A], left: list[A], right: list[A], toggle: bool):
    if (xs is None):
        return (left, right)
    elif al_truthy(toggle):
        return xaf_disc_split_loop(tail(xs), cons(head(xs), left), right, None)
    else:
        return xaf_disc_split_loop(tail(xs), left, cons(head(xs), right), True)

# Merge two sorted lists under a checked binary comparator.
def xaf_disc_merge_loop[A](xs: list[A], ys: list[A], cmp: XafCmp[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return xaf_rev_append(acc, ys)
    elif (ys is None):
        return xaf_rev_append(acc, xs)
    elif al_truthy(cmp(head(xs), head(ys))):
        return xaf_disc_merge_loop(tail(xs), ys, cmp, cons(head(xs), acc))
    else:
        return xaf_disc_merge_loop(xs, tail(ys), cmp, cons(head(ys), acc))

# Generic deterministic merge sort parameterized by a checked binary comparator.
def xaf_disc_merge_sort[A](xs: list[A], cmp: XafCmp[A]) -> list[A]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        l, r = xaf_disc_split_loop(xs, None, None, True)
        return xaf_disc_merge_loop(xaf_disc_merge_sort(l, cmp), xaf_disc_merge_sort(r, cmp), cmp, None)

# Deterministically merge-sort discovered macro candidates.
def xaf_disc_sort_cands(xs: list[list[Any]]) -> list[list[Any]]:
    return xaf_disc_merge_sort(xs, xaf_disc_cand_better_p)

# Take the top-N highest-ranked items from a list.
def xaf_disc_take_loop[A](xs: list[A], n: int, acc: list[A]) -> list[A]:
    if ((xs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return xaf_disc_take_loop(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# Format a macro parameter list as space-separated names.
def xaf_disc_join_params(params: XafStrList, acc: XafStrList) -> str:
    if (params is None):
        return bytes_concat(reverse(acc))
    else:
        acc2 = ([head(params)] if (acc is None) else cons(head(params), cons(" ", acc)))
        return xaf_disc_join_params(tail(params), acc2)

# Allocate the next `<prefix><idx>` macro name unused anywhere in the input files.
def xaf_disc_next_free_name(prefix: str, idx: int, used: XafStrSet):
    cand = (prefix + str(idx))
    low = string_downcase(cand)
    if (low in used):
        return xaf_disc_next_free_name(prefix, al_wrap((idx + 1)), used)
    else:
        return (cand, al_wrap((idx + 1)), map_put(used, low, True))

# Pretty-print ranked macro candidates as ready-to-paste `(defmacro ...)` blocks with MDL stats.
def xaf_disc_format_cands(cands, prefix, rank, name_idx, used, acc):
    if (cands is None):
        return bytes_concat(reverse(acc))
    else:
        c = head(cands)
        gain = al_at(c, 0)
        matches = al_at(c, 1)
        arity = al_at(c, 2)
        tmpl_sz = al_at(c, 3)
        params = al_at(c, 5)
        tmpl = al_at(c, 6)
        mname, next_idx, used2 = xaf_disc_next_free_name(prefix, name_idx, used)
        pstr = xaf_disc_join_params(params, None)
        qq_nd = [sym("quote"), "`", xaf_mk_item(None, tmpl, ""), -1, -1, -1]
        body_s = xaf_emit_node("", qq_nd, 2)
        block = ("\n\n;; [" + str(rank) + "] gain=" + str(gain) + " matches=" + str(matches) + " arity=" + str(arity) + " tmpl_nodes=" + str(tmpl_sz) + "\n(defmacro " + mname + " (" + pstr + ")\n  " + body_s + ")")
        return xaf_disc_format_cands(tail(cands), prefix, al_wrap((rank + 1)), next_idx, used2, cons(block, acc))

# End-to-end macro discovery pipeline over `(path . src)` pairs returning formatted `defmacro` suggestions.
def xaf_discover_sources(src_pairs: list[tuple[str, str]], dcfg: list[Any]):
    prefix = al_vec_get_or(dcfg, 1, "auto-mac-")
    min_gain = al_vec_get_or(dcfg, 2, 25)
    max_cnt = al_vec_get_or(dcfg, 3, 15)
    scoped_p = al_vec_get_or(dcfg, 4, None)
    if (not al_truthy(xaf_disc_valid_prefix_p(prefix))):
        return (None, ("alien-fmt: invalid --discover-prefix: " + prefix), None)
    else:
        ok, sites, used = xaf_disc_parse_all_files(src_pairs, 0, None, {})
        if (ok is None):
            return (None, sites, None)
        else:
            site_idx, bmap, bkeys = xaf_disc_index_sites(sites, scoped_p, {}, {}, None)
            raw_cands = xaf_disc_eval_buckets(bkeys, bmap, site_idx, min_gain, scoped_p, {}, None)
            sorted = xaf_disc_sort_cands(raw_cands)
            top = xaf_disc_take_loop(sorted, max_cnt, None)
            mode = ("--discover-higher-order" if al_truthy(scoped_p) else "--discover-macros")
            hdr = (";; alien-fmt " + mode + ": " + str(xaf_list_len(top)) + " candidate(s) (files=" + str(xaf_list_len(src_pairs)) + " min_gain=" + str(min_gain) + " max=" + str(max_cnt) + ")")
            out = (hdr + xaf_disc_format_cands(top, prefix, 1, 1, used, None))
            return (True, out, top)

# Read all input file paths into `(path . content)` pairs for multi-file macro discovery.
# !caps: !fs
def xaf_disc_read_files(files: XafStrList, acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (files is None):
        return reverse(acc)
    else:
        path = head(files)
        src = read_file(path)
        return xaf_disc_read_files(tail(files), cons(cons(path, src), acc))

# CLI runner for `--discover-macros` / `--discover-higher-order` that reads files and prints candidates.
# !caps: (!io !fs)
def xaf_discover_files(files: XafStrList, dcfg: list[Any]) -> int:
    src_pairs = xaf_disc_read_files(files, None)
    ok, out, top = xaf_discover_sources(src_pairs, dcfg)
    if (ok is None):
        raise RuntimeError(out)
    else:
        print(out)
        return 0

# Extract every `;` comment outside literals, skipping whole whitespace and atom runs.
# local
def xaf_collect_cmts_loop(s: str, i: int, n: int, acc: XafStrList) -> XafStrList:
    p = bytes_skip_ws(s, i)
    if (p >= n):
        return reverse(acc)
    else:
        c = al_at(s, p)
        if al_num_eq(c, 59):
            nl = bytes_find_byte(s, p, 10)
            end = (n if (nl < 0) else nl)
            txt = xaf_trim_right(al_sub(s, p, end))
            nxt = (n if (nl < 0) else al_wrap((nl + 1)))
            return xaf_collect_cmts_loop(s, nxt, n, cons(txt, acc))
        elif (al_num_eq(c, 34) or al_num_eq(c, 124)):
            ok, end, ls = xaf_skip_lit_loop(s, al_wrap((p + 1)), n, c, 0)
            if al_truthy(ok):
                return xaf_collect_cmts_loop(s, end, n, acc)
            else:
                return reverse(acc)
        else:
            end = bytes_scan_atom(s, p)
            return xaf_collect_cmts_loop(s, (al_wrap((p + 1)) if al_num_eq(p, end) else end), n, acc)

# Verify that formatting neither dropped, altered, nor reordered any shebang line or comment.
def xaf_check_comments_preserved(before: str, after: str) -> bool:
    return (
        True
        if al_equal(before, after)
        else (
            lambda sb_b, sb_a:
                (
                    al_equal(al_sub(before, 0, sb_b), al_sub(after, 0, sb_a)) and
                    al_equal(xaf_collect_cmts_loop(before, sb_b, al_len(before), None), xaf_collect_cmts_loop(after, sb_a, al_len(after), None))
                )
        )(xaf_shebang_end(before), xaf_shebang_end(after))
    )

# Self-test assertion checking exact formatted output, lossless comment preservation, and idempotency.
# !caps: !io
def xaf_st_case(name: str, src: str, expected: str, flags: list[Any]) -> bool:
    ok, chg, out = xaf_format_source(src, flags)
    if (ok is None):
        print(("[FAIL] " + name + ": parse error: " + chg))
        return None
    elif (not al_equal(out, expected)):
        print(("[FAIL] " + name + "\n  expected:\n" + expected + "\n  got:\n" + out))
        return None
    elif (not al_truthy(xaf_check_comments_preserved(src, out))):
        print(("[FAIL] " + name + ": comment mismatch"))
        return None
    else:
        ok2, chg2, out2 = xaf_format_source(out, flags)
        if ((ok2 is None) or (not al_equal(out2, out))):
            print(("[FAIL] " + name + ": not idempotent\n" + out2))
            return None
        else:
            print(("  [PASS] " + name))
            return True

# Self-test assertion verifying parse success, comment preservation, and idempotency without pinning exact layout.
# !caps: !io
def xaf_st_cmt_ok(name: str, src: str, flags: list[Any]) -> bool:
    ok, chg, out = xaf_format_source(src, flags)
    if (ok is None):
        print(("[FAIL] " + name + ": parse error: " + chg))
        return None
    elif (not al_truthy(xaf_check_comments_preserved(src, out))):
        print(("[FAIL] " + name + ": comment mismatch\n  got:\n" + out))
        return None
    else:
        ok2, chg2, out2 = xaf_format_source(out, flags)
        if ((ok2 is None) or (not al_equal(out2, out))):
            print(("[FAIL] " + name + ": not idempotent\n  out1:\n" + out + "\n  out2:\n" + out2))
            return None
        else:
            print(("  [PASS] " + name))
            return True

# Self-test assertion verifying that malformed source is cleanly rejected by the parser.
# !caps: !io
def xaf_st_parse_err(name: str, src: str, flags: list[Any]) -> bool:
    ok, chg, out = xaf_format_source(src, flags)
    if (ok is None):
        print(("  [PASS] " + name))
        return True
    else:
        print(("[FAIL] " + name + ": expected parse error, got ok"))
        return None

# Self-test suite covering Tier 1 (`when`/`unless`/`when-let`/`if-let`) and Tier 2 template macro folding.
# !caps: (!io !fs !exec)
def xaf_run_fold_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    return xaf_all_pass(xaf_st_case("fold-t1-when-single", "(import macros)\n(def f (x)\n  (if (> x 0)\n    (print x)\n    nil))\n", "(import macros)\n(def f (x)\n  (when (> x 0) (print x)))\n", all_fold), xaf_st_case("fold-t1-when-progn", "(import macros)\n(def f (x)\n  (if (> x 0)\n    (progn\n      (a x)\n      (b x))\n    nil))\n", "(import macros)\n(def f (x)\n  (when (> x 0)\n    (a x)\n    (b x)))\n", all_fold), xaf_st_case("fold-t1-unless-single", "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (print x)))\n", "(import macros)\n(def f (x)\n  (unless (= x 0) (print x)))\n", all_fold), xaf_st_case("fold-t1-unless-progn", "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (progn\n      (a x)\n      (b x))))\n", "(import macros)\n(def f (x)\n  (unless (= x 0)\n    (a x)\n    (b x)))\n", all_fold), xaf_st_case("fold-t1-when-let-single", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      nil)))\n", "(import macros)\n(def f (m k)\n  (when-let (v (get m k)) (+ v 1)))\n", all_fold), xaf_st_case("fold-t1-when-let-progn", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (progn\n        (print v)\n        (+ v 1))\n      nil)))\n", "(import macros)\n(def f (m k)\n  (when-let (v (get m k))\n    (print v)\n    (+ v 1)))\n", all_fold), xaf_st_case("fold-t1-if-let", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      0)))\n", "(import macros)\n(def f (m k)\n  (if-let (v (get m k))\n    (+ v 1)\n    0))\n", all_fold), xaf_st_case("fold-t1-qualified-alias", "(import macros :as m)\n(def f (a b tbl k)\n  (list\n    (if a (g1) nil)\n    (if b nil (g2))\n    (let ((v (get tbl k)))\n      (if v (+ v 1) nil))\n    (let ((w (get tbl k)))\n      (if w (+ w 2) 0))))\n", "(import macros :as m)\n(def f (a b tbl k)\n  (list (m/when a (g1))\n    (m/unless b (g2))\n    (m/when-let (v (get tbl k)) (+ v 1))\n    (m/if-let (w (get tbl k))\n      (+ w 2)\n      0)))\n", all_fold), xaf_st_case("fold-t1-only-filter", "(import macros :only (when))\n(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", "(import macros :only (when))\n(def f (a b m k)\n  (list (when a 1)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", all_fold), xaf_st_unchanged("fold-t1-default-flag-off", "(import macros)\n(def f (a m k)\n  (list\n    (if a 1 nil)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", all), xaf_st_unchanged("fold-t1-no-import-macros", "(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) nil))\n    (let ((w (get m k)))\n      (if w (+ w 1) 0))))\n", all_fold), xaf_st_unchanged("fold-t1-if-let-free-in-else-blocked", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (list v))))\n", all_fold), xaf_st_case("fold-t1-shadowed-blocked", "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (if x (progn 1 2) nil))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n", "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (when x (progn 1 2)))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n", all_fold), xaf_st_unchanged("fold-t1-skip-quote-contract-defmacro-vec", "(import macros)\n(defmacro my-m (c)\n  `(if ,c 1 nil))\n(def f ((x int)) -> int\n  (requires (if (> x 0) t nil))\n  (ensures (if (> result 0) t nil))\n  (list '(if x 1 nil) #((if x 1 nil))))\n", all_fold), xaf_st_unchanged("fold-t1-comment-in-discarded-wrapper", "(import macros)\n(def f (c m k)\n  (list\n    (if c\n      (a)\n      ;; keep-else-cmt\n      nil)\n    (if c (a) nil ; keep-eol\n      )\n    (let ((v (get m k))) ; keep-bnds-eol\n      (if v (+ v 1) 0))))\n", all_fold), xaf_st_case("fold-t1-nested-compose-idempotent", "(import macros)\n(def f (a b)\n  (let ((v (if a 1 nil)))\n    (if v\n      (progn\n        (if b nil 2)\n        (let ((x 1))\n          (let ((y 2))\n            (+ v x y))))\n      nil)))\n", "(import macros)\n(def f (a b)\n  (when-let (v (when a 1))\n    (unless b 2)\n    (let* ((x 1)\n           (y 2))\n      (+ v x y))))\n", all_fold), xaf_st_case("fold-t2-1arg-and-2arg", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (+ n 1) (+ (* n 2) (+ y 1))))\n", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (inc1 n) (add-mul n (inc1 y))))\n", all_fold), xaf_st_case("fold-t2-repeated-param-pure-vs-impure", "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (* (+ a 1) (+ a 1)) (* (next-id) (next-id))))\n", "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (sq (+ a 1)) (* (next-id) (next-id))))\n", all_fold), xaf_st_case("fold-t2-keeps-typed-binder-arguments", "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n) (let (((x i64) n)) (+ (* 100 2) 500)))\n", "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n)\n  (bind-some (x i64) n))\n", all_fold), xaf_st_unchanged("fold-t2-keeps-special-form-head-under-shadowing", "(defmacro guarded-lambda (value) `(lambda (fn#) (list (fn# t 120 232) (+ ,value 99) 130)))\n(def demo (n)\n  (lambda (if) (list (if t 120 232) (+ n 99) 130)))\n", all_fold), xaf_st_case("fold-t2-auto-gensym", "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (let ((v (compute y)))\n    (+ v v)))\n", "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (dbl-let (compute y)))\n", all_fold), xaf_st_case("fold-t2-auto-gensym-capture-blocked", "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let ((v 10))\n      (+ v (+ y 1)))))\n", "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let-plus 10 (+ y 1))))\n", all_fold), xaf_st_unchanged("fold-t2-shadowed-macro-and-head-blocked", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (inc1 n)\n  (+ n 1))\n(def g (+ n)\n  (+ n 1))\n", all_fold), xaf_st_cmt_ok("fold-t2-wrapper-comment-preserved", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (a b)\n  (list\n    (+ a ; keep-wrapper-cmt\n       1)\n    (+ (* a ; inside-arg\n          b)\n       1)))\n", all_fold), xaf_st_unchanged("fold-t1-fail-closed-except-and-local-macros", "(import macros :except (when))\n(def f (x)\n  (if x 1 nil))\n", all_fold), xaf_st_case("fold-t1-module-scoping", "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (if x 1 nil)))\n(def top (x)\n  (if x 1 nil))\n", "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (mm/when x 1)))\n(def top (x)\n  (when x 1))\n", all_fold), xaf_st_unchanged("fold-t1-invalid-binders-blocked", "(import macros)\n(def f (m k)\n  (list\n    (let (((v int) (get m k)))\n      (if v (+ v 1) 0))\n    (let ((__xa_v (get m k)))\n      (if __xa_v (+ __xa_v 1) 0))))\n", all_fold), xaf_st_case("fold-t2-gs-bijection-and-literal-collision", "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list\n    (let ((u 1) (v 2))\n      (+ u v))\n    (let ((y 10))\n      (+ y y))\n    (let ((v 10))\n      (+ v y))))\n", "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list (pair-add 1 2)\n    (let ((y 10))\n      (+ y y))\n    (add-y 10)))\n", all_fold), xaf_st_unchanged("fold-t2-invalid-templates-and-cmt-reorder-blocked", "(defmacro bad-rest (x &rest ys) `(+ ,x 1))\n(defmacro bad-spl (xs) `(list ,@xs))\n(defmacro bad-unused (x y) `(+ ,x 1))\n(defmacro bad-gs (x) `(+ free# ,x))\n(defmacro dup (x) `(+ ,x 1))\n(defmacro dup (x) `(+ ,x 2))\n(defmacro rev-sub (a b) `(- ,b ,a))\n(def f (x y)\n  (list (+ x 1) (+ x 2)\n    (- (+ x ; c1\n          1)\n       (+ y ; c2\n          2))))\n", all_fold))

# Count non-overlapping occurrences of a substring to verify folded macro call counts in tests.
def xaf_st_count_substr(hay, needle, pos, acc):
    hit = string_find(hay, needle, pos)
    if (hit < 0):
        return acc
    else:
        return xaf_st_count_substr(hay, needle, al_wrap((hit + al_len(needle))), al_wrap((acc + 1)))

# Self-test helper verifying macro discovery, expected match/arity stats, round-trip folding, and idempotency.
# !caps: !io
def xaf_st_disc_roundtrip(name, src, dcfg, exp_matches, exp_arity, req_substr):
    ok, out, top = xaf_discover_sources([cons("test.aln", src)], dcfg)
    if (ok is None):
        print(("[FAIL] " + name + ": discover error: " + out))
        return None
    elif (top is None):
        print(("[FAIL] " + name + ": no candidates discovered\n" + out))
        return None
    else:
        c0 = head(top)
        gain = al_at(c0, 0)
        matches = al_at(c0, 1)
        arity = al_at(c0, 2)
        pfx = al_at(dcfg, 1)
        mcall = ("(" + pfx + "1 ")
        combined = (out + "\n\n" + src)
        all_fold = (
            [None, None, None, None, True, True]
            if al_truthy(al_at(dcfg, 4))
            else [True, True, True, True, True, None]
        )
        if (not al_num_eq(matches, exp_matches)):
            print(("[FAIL] " + name + ": expected matches=" + str(exp_matches) + " got " + str(matches) + "\n" + out))
            return None
        elif (not al_num_eq(arity, exp_arity)):
            print(("[FAIL] " + name + ": expected arity=" + str(exp_arity) + " got " + str(arity) + "\n" + out))
            return None
        elif (gain <= 0):
            print(("[FAIL] " + name + ": expected gain>0 got " + str(gain)))
            return None
        elif ((al_len(req_substr) > 0) and (string_find(out, req_substr, 0) < 0)):
            print(("[FAIL] " + name + ": missing '" + req_substr + "' in:\n" + out))
            return None
        else:
            fok, fchg, fout = xaf_format_source(combined, all_fold)
            if ((fok is None) or (fchg is None)):
                print(("[FAIL] " + name + ": fold-macros failed or made no change\n" + out))
                return None
            elif (not al_num_eq(xaf_st_count_substr(fout, mcall, 0, 0), exp_matches)):
                print(("[FAIL] " + name + ": expected " + str(exp_matches) + " folded calls, got:\n" + fout))
                return None
            elif (not al_truthy(xaf_check_comments_preserved(combined, fout))):
                print(("[FAIL] " + name + ": comment drift during fold"))
                return None
            else:
                fok2, fchg2, fout2 = xaf_format_source(fout, all_fold)
                if ((fok2 is None) or (not al_equal(fout2, fout))):
                    print(("[FAIL] " + name + ": fold not idempotent"))
                    return None
                else:
                    print(("  [PASS] " + name))
                    return True

# Self-test suite covering LGG discovery, purity-safe collapsing, scoped holes, tie-breaking, and guards.
# !caps: (!io !fs !exec)
def xaf_run_discover_self_tests():
    dcfg1 = [True, "auto-mac-", 10, 1, None]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    higher = [True, "auto-mac-", 1, 1, True]
    return xaf_all_pass(xaf_st_disc_roundtrip("discover-pure-pattern-and-fold", "(def f (a b c d)\n  ;; keep-fn-cmt\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n", dcfg1, 4, 1, "(defmacro auto-mac-1 (p0)"), xaf_st_disc_roundtrip("discover-auto-gensym-let-and-fold", "(def g (x y z w)\n  ;; keep-let-cmt\n  (list\n    (let ((a (f1 x))) (if (null a) 0 (+ a 1)))\n    (let ((b (f2 y))) (if (null b) 0 (+ b 1)))\n    (let ((c (f3 z))) (if (null c) 0 (+ c 1)))\n    (let ((d (f4 w))) (if (null d) 0 (+ d 1)))))\n", dcfg1, 4, 1, "v0#"), xaf_st_disc_roundtrip("discover-impure-no-merge", "(def h (x y z w)\n  (list\n    (if (eq (tick1 x) 0) (+ (tick1 x) 1) -1)\n    (if (eq (tick2 y) 0) (+ (tick2 y) 1) -1)\n    (if (eq (tick3 z) 0) (+ (tick3 z) 1) -1)\n    (if (eq (tick4 w) 0) (+ (tick4 w) 1) -1)))\n", dcfg1, 4, 2, "(defmacro auto-mac-1 (p0 p1)"), xaf_st_disc_roundtrip("discover-pure-repeated-param-merge", "(def p (x y z w)\n  (list\n    (if (eq (+ x 1) 0) (* (+ x 1) 2) -1)\n    (if (eq (- y 2) 0) (* (- y 2) 2) -1)\n    (if (eq (* z 3) 0) (* (* z 3) 2) -1)\n    (if (eq (fx+ w 4) 0) (* (fx+ w 4) 2) -1)))\n", dcfg1, 4, 1, "(defmacro auto-mac-1 (p0)"), xaf_st_disc_roundtrip("discover-scoped-let-hole", "(def demo ()\n  (list\n    (let ((a (list 1 2 3)))\n      (if (and (pairp a) (pairp (cdr a)))\n        (list 'ok (car a) (len a) (+ (len a) 1))\n        (list 'empty nil 0 0)))\n    (let ((b (list 4 5 6)))\n      (if (and (pairp b) (pairp (cdr b)))\n        (list 'ok (car b) (len b) (len (reverse b)))\n        (list 'empty nil 0 0)))\n    (let ((c (list 7 8 9)))\n      (if (and (pairp c) (pairp (cdr c)))\n        (list 'ok (car c) (len c) (* (len c) 2))\n        (list 'empty nil 0 0)))\n    (let ((d (list 10 11 12)))\n      (if (and (pairp d) (pairp (cdr d)))\n        (list 'ok (car d) (len d) (car (reverse d)))\n        (list 'empty nil 0 0)))))\n", higher, 4, 5, "(let ((,b0"), xaf_st_disc_roundtrip("discover-scoped-lambda-hole", "(def f ()\n  (list\n    (lambda (a) (if (and (pairp a) (pairp (cdr a))) (list 'ok (car a) (len a) (+ (len a) 1)) (list 'empty nil 0 0)))\n    (lambda (b) (if (and (pairp b) (pairp (cdr b))) (list 'ok (car b) (len b) (len (reverse b))) (list 'empty nil 0 0)))\n    (lambda (c) (if (and (pairp c) (pairp (cdr c))) (list 'ok (car c) (len c) (* (len c) 2)) (list 'empty nil 0 0)))\n    (lambda (d) (if (and (pairp d) (pairp (cdr d))) (list 'ok (car d) (len d) (car (reverse d))) (list 'empty nil 0 0)))))\n", higher, 4, 2, "(lambda (,b0)"), xaf_st_disc_roundtrip("discover-refine-outlier-bucket", "(def demo (x y z w)\n  (list\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr x))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr y))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr z))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (mod w 8) 10) 20) 30) 41)))\n", higher, 3, 1, "(mod (* (+ (fx+ (fx* (len (reverse (cdr ,p0)))"), xaf_st_disc_roundtrip("discover-fold-before-formatting", "(def demo (a b c d)\n  (list (if (pairp a) (if (pairp (cdr a)) (+ (len a) 1) 0) 0)\n        (if (pairp b) (if (pairp (cdr b)) (+ (len b) 1) 0) 0)\n        (if (pairp c) (if (pairp (cdr c)) (+ (len c) 1) 0) 0)\n        (if (pairp d) (if (pairp (cdr d)) (+ (len d) 1) 0) 0)))\n", higher, 4, 1, "(if (pairp ,p0)"), xaf_st_disc_roundtrip("discover-fold-excludes-shadowing", "(defvar z 2)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) z) (car (cons z a)))\n        (if (pairp b) (+ (len b) z) (car (cons z b)))\n        (if (pairp c) (+ (len c) z) (car (cons z c)))\n        (let ((z 9))\n          (if (pairp d) (+ (len d) z) (car (cons z d))))))\n", higher, 3, 1, "(+ (len ,p0) z)"), (
        lambda src:
            (
                lambda macro:
                    (
                        lambda ok, out, top:
                            (
                                xaf_st_unchanged("discover-blocks-opaque-import-collision", (macro + src), [None, None, None, None, True, True])
                                if (al_truthy(ok) and (top is None))
                                else (print(("[FAIL] discover-blocks-opaque-import-collision:\n" + out)), None)[-1]
                            )
                    )(*(xaf_discover_sources([cons("test.aln", src)], higher)))
            )("(defmacro auto-mac-1 (p0) `(if (pairp ,p0) (+ (len ,p0) 2) (car (cons 3 ,p0))))\n")
    )("(import external)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) 2) (car (cons 3 a)))\n        (if (pairp b) (+ (len b) 2) (car (cons 3 b)))\n        (if (pairp c) (+ (len c) 2) (car (cons 3 c)))\n        (if (pairp d) (+ (len d) 2) (car (cons 3 d)))))\n"), (
        lambda src_skip:
            (
                lambda ok, out, top:
                    (
                        (print("  [PASS] discover-skip-nonexpr-and-wrapper-cmt"), True)[-1]
                        if (al_truthy(ok) and (top is None))
                        else (print(("[FAIL] discover-skip-nonexpr-and-wrapper-cmt: expected 0 cands\n" + out)), None)[-1]
                    )
            )(*(xaf_discover_sources([cons("skip.aln", src_skip)], dcfg_low)))
    )("(defmacro m (x) `(if (null ,x) 0 ,x))\n(def f ((a int) (b int)) -> int\n  (requires (if (null a) 0 a))\n  (ensures (if (null b) 0 b))\n  (list\n    '(if (null a) 0 a)\n    #((if (null a) 0 a) (if (null b) 0 b))\n    (if (null a) 0 a)\n    (if (null b) 0 b)\n    (if (null a) ; wrapper-cmt-1\n      0 a)\n    (if (null b) ; wrapper-cmt-2\n      0 b)))\n"), (
        lambda s1:
            (
                lambda s2:
                    (
                        lambda pairs:
                            (
                                lambda dcfg_c:
                                    (
                                        lambda ok1, out1, top1:
                                            (
                                                lambda ok2, out2, top2:
                                                    (
                                                        (print("  [PASS] discover-deterministic-multifile-prefix-max"), True)[-1]
                                                        if (al_truthy(ok1) and
                                                            al_truthy(ok2) and
                                                            al_equal(out1, out2) and
                                                            al_num_eq(xaf_list_len(top1), 1) and
                                                            (string_find(out1, "(defmacro my-mac-1 ", 0) >= 0) and
                                                            (string_find(out1, "files=2", 0) >= 0))
                                                        else (print(("[FAIL] discover-deterministic-multifile-prefix-max:\n" + out1)), None)[-1]
                                                    )
                                            )(*(xaf_discover_sources(pairs, dcfg_c)))
                                    )(*(xaf_discover_sources(pairs, dcfg_c)))
                            )([True, "my-mac-", 1, 1, None])
                    )([cons("a.aln", s1), cons("b.aln", s2)])
            )("(def f2 (c d)\n  (list\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))\n    (+ (* c 2) 3)\n    (+ (* d 2) 3)))\n")
    )("(def f1 (a b)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (+ (* a 2) 3)\n    (+ (* b 2) 3)))\n"), (
        lambda src_tie:
            (
                lambda ok, out, top:
                    (
                        (print("  [PASS] discover-tiebreak-lexicographic"), True)[-1]
                        if (al_truthy(ok) and
                            al_num_eq(xaf_list_len(top), 2) and
                            al_equal(al_at(head(top), 4), "(za (+ ,p0 1) 2)") and
                            al_equal(al_at(head(tail(top)), 4), "(zb (+ ,p0 1) 2)"))
                        else (print(("[FAIL] discover-tiebreak-lexicographic:\n" + out)), None)[-1]
                    )
            )(*(xaf_discover_sources([cons("tie.aln", src_tie)], dcfg_low)))
    )("(def t1 (a b c d)\n  (list\n    (zb (+ a 1) 2) (zb (+ b 1) 2) (zb (+ c 1) 2) (zb (+ d 1) 2)\n    (za (+ a 1) 2) (za (+ b 1) 2) (za (+ c 1) 2) (za (+ d 1) 2)))\n"))

# Regression suite locking in adversarial-audit fixes for module scoping, capture, gensym bijection, and `->>` safety.
# !caps: (!io !fs !exec)
def xaf_run_audit_regression_tests():
    all_fold = [True, True, True, True, True, None]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    return xaf_all_pass(xaf_st_unchanged("audit-c1-mod-local-t2-blocked", "(def helper (x) (+ x 1000))\n(module m (export run)\n  (def helper (x) (+ x 1))\n  (defmacro inc-h (x) `(helper (+ ,x 2)))\n  (def run () (helper (+ 5 2))))\n", all_fold), xaf_st_unchanged("audit-c1-imported-and-aliased-t2-blocked", "(module foo (export bar) (def bar (x) (+ x 10)))\n(import foo)\n(import foo :as f)\n(defmacro m1 (x) `(bar (+ ,x 1)))\n(defmacro m2 (x) `(f/bar (+ ,x 1)))\n(def main () (list (bar (+ 5 1)) (f/bar (+ 5 1))))\n", all_fold), xaf_st_case("audit-c2-binder-shadows-import-blocked", "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list\n    (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7)) (if bar (+ bar 1) nil))\n    (let ((bar 5)) (+ bar 1))))\n", "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7))\n      (when bar (+ bar 1)))\n    (let ((bar 5)) (+ bar 1))))\n", all_fold), (
        lambda s_t2:
            (
                lambda s_d:
                    (
                        lambda ok1:
                            (
                                lambda dok, dout, dtop:
                                    (
                                        (print("  [PASS] audit-c3-discover-trailing-hash-blocked"), True)[-1]
                                        if (al_truthy(ok1) and al_truthy(dok) and (string_find(dout, ":tag#", 0) < 0))
                                        else (print(("[FAIL] audit-c3-discover-trailing-hash-blocked:\n" + dout)), None)[-1]
                                    )
                            )(*(xaf_discover_sources([cons("c3.aln", s_d)], dcfg_low)))
                    )(xaf_st_unchanged("audit-c3-t2-trailing-hash-blocked", s_t2, all_fold))
            )("(def f (a b c d)\n  (list\n    (list (+ a 2) ':tag# 0)\n    (list (+ b 2) ':tag# 0)\n    (list (+ c 2) ':tag# 0)\n    (list (+ d 2) ':tag# 0)))\n")
    )("(defmacro m (x) `(list ,x :k#))\n(def main () (list 1 :k#))\n"), xaf_st_case("audit-h4-import-source-order", "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (if x 1 nil) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (if x nil 42))\n", "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (when x 1) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (m/unless x 42))\n", all_fold), (
        lambda s_t2:
            (
                lambda s_d:
                    (
                        lambda ok1:
                            (
                                lambda dok, dout, dtop:
                                    (
                                        (print("  [PASS] audit-h5-discover-nested-shadowed-purity"), True)[-1]
                                        if (al_truthy(ok1) and al_truthy(dok) and (string_find(dout, "(list ,p0 ,p0 0 0)", 0) < 0))
                                        else (print(("[FAIL] audit-h5-discover-nested-shadowed-purity:\n" + dout)), None)[-1]
                                    )
                            )(*(xaf_discover_sources([cons("h5.aln", s_d)], dcfg_low)))
                    )(xaf_st_unchanged("audit-h5-t2-nested-shadowed-purity", s_t2, all_fold))
            )("(def f (a b c d)\n  (list\n    (lambda (+) (list (+ a) (+ a) 0 0))\n    (lambda (+) (list (+ b) (+ b) 0 0))\n    (lambda (+) (list (+ c) (+ c) 0 0))\n    (lambda (+) (list (+ d) (+ d) 0 0))))\n")
    )("(defmacro m (x) `(lambda (+) (list ,x ,x 0 0)))\n(def f (a) (lambda (+) (list (+ a) (+ a) 0 0)))\n"), (
        lambda s_col:
            (
                lambda dok, dout, dtop:
                    (
                        (print("  [PASS] audit-h6-discover-collision-free-name"), True)[-1]
                        if (al_truthy(dok) and
                            (string_find(dout, "(defmacro auto-mac-2 (p0)", 0) >= 0) and
                            (string_find(dout, "(defmacro auto-mac-1 ", 0) < 0))
                        else (print(("[FAIL] audit-h6-discover-collision-free-name:\n" + dout)), None)[-1]
                    )
            )(*(xaf_discover_sources([cons("h6.aln", s_col)], [True, "auto-mac-", 10, 1, None])))
    )("(def auto-mac-1 (x) (+ x 99))\n(def f (a b c d)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n"), xaf_st_unchanged("audit-m7-parallel-dup-binder-blocked", "(defmacro m (x y) `(let ((a# ,x) (u ,y)) a#))\n(def f () (let ((u 10) (u 20)) u))\n", all_fold), (
        lambda okb, vb:
            (
                (print("  [PASS] audit-m8-bigint-cli-rejected"), True)[-1]
                if (okb is None)
                else (print("[FAIL] audit-m8-bigint-cli-rejected"), None)[-1]
            )
    )(*(xaf_disc_parse_nonneg_int("999999999999999999999999999"))), (
        lambda s_st:
            (
                lambda s_an:
                    (
                        lambda ok1:
                            (
                                lambda dok, dout, dtop:
                                    (
                                        (print("  [PASS] audit-non-anaphoric-r0-filtered"), True)[-1]
                                        if (al_truthy(ok1) and al_truthy(dok) and (dtop is None))
                                        else (print(("[FAIL] audit-non-anaphoric-r0-filtered:\n" + dout)), None)[-1]
                                    )
                            )(*(xaf_discover_sources([cons("an.aln", s_an)], dcfg_low)))
                    )(xaf_st_unchanged("audit-m9-untyped-struct-shadows-when", s_st, all_fold))
            )("(def f (r0)\n  (list\n    (if (and (not (null r0)) (eq (car r0) 'a)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'b)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'c)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'd)) (cdr r0) nil)))\n")
    )("(import macros)\n(struct when x y)\n(def f (v) (if v 1 nil))\n"), xaf_st_unchanged("audit-r2-h1-anaphoric-mac-t1-blocked", "(import macros)\n(defmacro getv () `v)\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v (+ v 1) (getv))))\n", all_fold), xaf_st_unchanged("audit-r2-h1-anaphoric-mac-t2-blocked", "(defmacro getv () `v)\n(defmacro or2 (e d) `(let ((r# ,e)) (if r# r# ,d)))\n(def k3 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n", all_fold), xaf_st_unchanged("audit-r2-h2-thread-step-not-folded", "(defmacro inc1 (a) `(+ ,a 1))\n(def f () (->> 10 (+ 5 1)))\n", all_fold), (
        lambda s_j:
            (
                lambda ok1, c1, o1:
                    (
                        lambda ok2, c2, o2:
                            (
                                (print("  [PASS] audit-r2-h2-thread-then-fold-idempotent"), True)[-1]
                                if (al_truthy(ok1) and
                                    al_truthy(ok2) and
                                    (c2 is None) and
                                    ((string_find(o1, "->>", 0) < 0) or (string_find(o1, "(inc1", 0) < 0)))
                                else (print(("[FAIL] audit-r2-h2-thread-then-fold-idempotent:\n" + o1 + "\n---\n" + o2)), None)[-1]
                            )
                    )(*(xaf_format_source(o1, all_fold)))
            )(*(xaf_format_source(s_j, all_fold)))
    )("(defmacro inc1 (a) `(+ ,a 1))\n(def f (x)\n  (let* ((a (g x))\n         (a (+ a 1)))\n    (h a)))\n"), xaf_st_unchanged("audit-r2-m3-internal-sym-arg-blocked", "(defmacro pair1 (a) `(cons ,a 1))\n(def f () (cons '__xa_mod_top 1))\n", all_fold), xaf_st_unchanged("audit-r3-h4-template-user-mac-blocked", "(defmacro getv () `v)\n(defmacro or3 (e)\n  `(let ((r# ,e))\n     (if r# r# (list (getv) 0))))\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n", all_fold), xaf_st_unchanged("audit-r3-m5-shadowed-thread-step-not-folded", "(defmacro inc1 (a) `(+ ,a 1))\n(def f (->> x) (->> x (+ 5 1)))\n", all_fold), xaf_st_unchanged("audit-r3-l6-internal-sym-template-blocked", "(defmacro pair1 (a) `(cons ,a '__xa_mod_top))\n(def f () (cons 1 '__xa_mod_top))\n", all_fold), (
        lambda s_up:
            (
                lambda s_bar:
                    (
                        lambda ok1, _o1, t1:
                            (
                                lambda ok2, _o2, t2:
                                    (
                                        (print("  [PASS] audit-r4-h1-upper-bar-internal-sym-discover-blocked"), True)[-1]
                                        if (al_truthy(ok1) and al_truthy(ok2) and (t1 is None) and (t2 is None))
                                        else (print("[FAIL] audit-r4-h1-upper-bar-internal-sym-discover-blocked"), None)[-1]
                                    )
                            )(*(xaf_discover_sources([cons("bar.aln", s_bar)], dcfg_low)))
                    )(*(xaf_discover_sources([cons("up.aln", s_up)], dcfg_low)))
            )("(def f1 (a) (+ (+ a 10) (+ |\\_\\_xa_foo| 20)))\n(def f2 (b) (+ (+ b 10) (+ |\\_\\_xa_bar| 20)))\n(def f3 (c) (+ (+ c 10) (+ |\\_\\_xa_baz| 20)))\n(def f4 (d) (+ (+ d 10) (+ |\\_\\_xa_qux| 20)))\n")
    )("(def f1 (a) (+ (+ a 10) (+ __XA_FOO 20)))\n(def f2 (b) (+ (+ b 10) (+ __XA_BAR 20)))\n(def f3 (c) (+ (+ c 10) (+ __XA_BAZ 20)))\n(def f4 (d) (+ (+ d 10) (+ __XA_QUX 20)))\n"), (
        lambda all_def:
            xaf_all_pass(xaf_st_unchanged("audit-r4-4-cond-bar-t-let-blocked", "(def f (a b)\n  (let ((|t| nil))\n    (if a 1 (if b 2 3))))\n", all_def), xaf_st_unchanged("audit-r4-4-cond-bar-T-param-blocked", "(def f (|T| a b)\n  (if a 1 (if b 2 3)))\n", all_def), xaf_st_unchanged("audit-r4-4-cond-bar-t-test-blocked", "(def f (a b)\n  (if |t| 1 (if b 2 3)))\n", all_def), xaf_st_unchanged("audit-r4-4-fold-iflet-bar-t-blocked", "(import macros)\n(def f (x)\n  (let ((|t| x))\n    (if |t| (+ |t| 1) 99)))\n", all_fold), xaf_st_unchanged("audit-r4-4-fold-iflet-bar-nil-empty-blocked", "(import macros)\n(def f (x)\n  (list\n    (let ((|nil| x)) (if |nil| (+ |nil| 1) 99))\n    (let ((|| x)) (if || (+ || 1) 99))))\n", all_fold), xaf_st_case("audit-rev-h4-bar-pipe-bijective-let", "(def f (x)\n  (let ((|\\|12| x) (|12| 99))\n    (let ((z (+ |\\|12| |12|)))\n      z)))\n", "(def f (x)\n  (let* ((|\\|12| x)\n         (|12| 99)\n         (z (+ |\\|12| |12|)))\n    z))\n", all_def), xaf_st_case("audit-rev-h4-fold-bar-pipe-nil-valid-binder", "(import macros)\n(def f (x)\n  (let ((|\\|nil| x))\n    (if |\\|nil| (+ |\\|nil| 1) 99)))\n", "(import macros)\n(def f (x)\n  (if-let (|\\|nil| x)\n    (+ |\\|nil| 1)\n    99))\n", all_fold), xaf_st_unchanged("audit-sol-4-par-let-inner-macro-not-letstar", "(defmacro get-x () `x)\n(def main ()\n  (let ((x 10))\n    (let ((x 20) (y (get-x)))\n      (list x y))))\n", all_def), xaf_st_unchanged("audit-sol-4-par-let-outer-macro-not-letstar", "(defmacro get-x () `x)\n(def main (x)\n  (let ((x 20) (y (get-x)))\n    (let ((z 30))\n      (list x y z))))\n", all_def))
    )([True, True, True, True, None, None]))

# Regression: the in-place writer must refuse hard-linked and read-only files and leave them untouched.
# !caps: (!io !fs !exec)
def xaf_st_atomic_guards():
    d0 = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_st.XXXXXX\") && printf %s \"$d\""
        ],
        ""
    )
    d = nth(1, d0)
    setup = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; cd \"$1\" && printf old > plain && printf old > hl && ln hl hl2 && printf old > ro && chmod 444 ro",
            "_",
            d
        ],
        ""
    )
    r_plain = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", (d + "/plain")], "new")
    r_hl = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", (d + "/hl")], "new")
    r_ro = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", (d + "/ro")], "new")
    chk = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; cd \"$1\" && [ \"$(cat plain)\" = new ] && [ \"$(cat hl)\" = old ] && [ \"$(cat hl2)\" = old ] && [ \"$(cat ro)\" = old ]",
            "_",
            d
        ],
        ""
    )
    _rm = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; chmod -R -- u+w \"$1\"; rm -rf -- \"$1\"", "_", d],
        ""
    )
    ok = (
        al_bool(al_num_eq(nth(0, setup), 0)) and
        (
            al_bool(al_num_eq(nth(0, r_plain), 0)) and
            (
                al_bool(al_num_eq(nth(0, r_hl), 1)) and
                (al_bool(al_num_eq(nth(0, r_ro), 1)) and al_bool(al_num_eq(nth(0, chk), 0)))
            )
        )
    )
    if al_truthy(ok):
        print("  [PASS] in-place writer refuses hard-linked and read-only files")
        return True
    else:
        print("[FAIL] in-place writer guards (hard link / read-only)")
        return None

# Regression (Sol #1 + Rev-H1): CLI stdout preserves EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair, and separates multi-file stdout.
# !caps: (!io !fs !exec !try)
def xaf_st_shebang_eof_stdout():
    d0 = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_sb.XXXXXX\") && printf %s \"$d\""
        ],
        ""
    )
    d = nth(1, d0)
    self_r = xa_try((lambda : sys_readlink("/proc/self/exe")))
    self_exe = (
        al_at(self_r, 1)
        if (al_eq(al_at(self_r, 0), sym("ok")) and
            stringp(al_at(self_r, 1)) and
            (al_len(al_at(self_r, 1)) > 0))
        else head(sys_argv())
    )
    f_sb = (d + "/shebang.aln")
    f_ok = (d + "/ok.aln")
    f_out = (d + "/out.bin")
    f_cmp = (d + "/cmp.bin")
    u_dir = (d + "/u")
    _w1 = write_file(f_sb, "#!")
    _w2 = write_file(f_ok, "(def f () 1)\n")
    _mu = sys_mkdir(u_dir)
    r_pipe = sys_exec([self_exe, f_sb], "")
    r_file = sys_exec(["/bin/sh", "-c", "\"$1\" \"$2\" > \"$3\"", "_", self_exe, f_sb, f_out], "")
    file_bytes = (read_file(f_out) if al_num_eq(nth(0, r_file), 0) else "")
    r_cmp = sys_exec(
        ["/bin/sh", "-c", "(\"$1\" \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", self_exe, f_sb, f_cmp],
        ""
    )
    cmp_bytes = (read_file(f_cmp) if al_num_eq(nth(0, r_cmp), 0) else "")
    r_unlk = sys_exec(
        [
            "/bin/sh",
            "-c",
            "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
            "_",
            self_exe,
            f_sb,
            u_dir
        ],
        ""
    )
    u_entries = sys_readdir(u_dir)
    r_sock = sys_exec(
        [
            "/bin/sh",
            "-c",
            "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
            "_",
            self_exe,
            f_sb
        ],
        ""
    )
    r_multi = sys_exec([self_exe, f_sb, f_ok], "")
    _rm = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; rm -rf -- \"$1\"", "_", d], "")
    ok = (
        al_bool(al_num_eq(nth(0, d0), 0)) and
        (
            al_bool(al_num_eq(nth(0, r_pipe), 0)) and
            (
                al_equal(nth(1, r_pipe), "#!") and
                (
                    al_bool(al_num_eq(nth(0, r_file), 0)) and
                    (
                        al_equal(file_bytes, "#!") and
                        (
                            al_bool(al_num_eq(nth(0, r_cmp), 0)) and
                            (
                                al_equal(cmp_bytes, "#!AFTER\n") and
                                (
                                    al_bool(al_num_eq(nth(0, r_unlk), 0)) and
                                    (
                                        al_equal(nth(1, r_unlk), "#!") and
                                        (
                                            al_bool((u_entries is None)) and
                                            (
                                                al_bool(al_num_eq(nth(0, r_sock), 0)) and
                                                (al_bool(al_num_eq(nth(0, r_multi), 0)) and al_equal(nth(1, r_multi), "#!\n(def f () 1)\n"))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    if al_truthy(ok):
        print("  [PASS] cli-stdout-preserves-eof-only-shebang")
        return True
    else:
        print(("[FAIL] cli-stdout-preserves-eof-only-shebang (pipe=" + format_sexp(nth(1, r_pipe)) + " file=" + format_sexp(file_bytes) + " cmp=" + format_sexp(cmp_bytes) + " unlk=" + format_sexp(nth(1, r_unlk)) + " u-ent=" + format_sexp(u_entries) + " sock-rc=" + str(nth(0, r_sock)) + " multi=" + format_sexp(nth(1, r_multi)) + ")"))
        return None

# Self-test suite verifying Wave 2 Haskell-style typing parity: type aliases, explicit fn type params, and checked `(fn ...)` types.
# !caps: (!io !fs !exec)
def xaf_run_wave2_typing_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    return xaf_all_pass(xaf_st_unchanged("wave2-type-aliases-top-level", ";; Map variable names to integers.\n(type Env (map str i64))\n\n;; Parameterized table alias.\n(type (Table v) (map str v))\n", all), xaf_st_unchanged("wave2-type-aliases-skip-fold", "(defmacro mk-map (k v) `(map ,k ,v))\n(type Env (map str i64))\n(type (Table v) (map str v))\n(type Pred (fn (i64 str) bool))\n", all_fold), (
        lambda s_disc:
            (
                lambda ok, out, top:
                    (
                        (print("  [PASS] wave2-type-aliases-skip-discover"), True)[-1]
                        if (al_truthy(ok) and (top is None))
                        else (print(("[FAIL] wave2-type-aliases-skip-discover:\n" + out)), None)[-1]
                    )
            )(*(xaf_discover_sources([cons("w2.aln", s_disc)], dcfg_low)))
    )("(type T1 (map str (list i64)))\n(type T2 (map str (list i64)))\n(type T3 (map str (list i64)))\n(type T4 (map str (list i64)))\n"), xaf_st_unchanged("wave2-def-tparams-swap-unchanged", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", all), xaf_st_case("wave2-def-tparams-swap-letstar", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n", all), xaf_st_unchanged("wave2-def-local-tparams-id-unchanged", "(def- (id a) ((x a)) -> a x)\n", all), xaf_st_case("wave2-def-local-tparams-thread", "(def- (pipe-id a) ((x a)) -> a\n  (let* ((y (f1 x))\n         (z (f2 y)))\n    (f3 z)))\n", "(def- (pipe-id a) ((x a)) -> a\n  (->> x\n    f1\n    f2\n    f3))\n", all), xaf_st_case("wave2-defun-and-defun-local-tparams", "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let ((r x))\n    (let ((out r))\n      out)))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (if (null x)\n    (funcall f x)\n    (if (pairp x)\n      (funcall f x)\n      (funcall f x))))\n", "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let* ((r x)\n         (out r))\n    out))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (cond\n    ((null x) (funcall f x))\n    ((pairp x) (funcall f x))\n    (t (funcall f x))))\n", all), xaf_st_case("wave2-checked-fn-types-all-positions", "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let ((v (funcall f)))\n    (let ((w (+ v 1)))\n      w)))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0))))\n      (let ((ys (map-impl xs f)))\n        ys))))\n", "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let* ((v (funcall f))\n         (w (+ v 1)))\n    w))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let* (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0)))\n           (ys (map-impl xs f)))\n      ys)))\n", all), xaf_st_case("wave2-module-types-and-generic-defs", "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x))))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n", "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x)))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n", all), xaf_st_unchanged("wave2-generic-def-shadows-tier1-macro", "(import macros)\n(def (when a) ((x a)) -> a x)\n(def f (c)\n  (if c 1 nil))\n", all_fold), xaf_st_case("wave2-generic-def-registers-local-def", "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (let* ((b (step acc))\n         (c (step b)))\n    (step c)))\n", "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (->> acc\n    step\n    step\n    step))\n", all), xaf_st_unchanged("wave2-ext-import-type-blocks-letstar", "(import ext)\n(def f (a)\n  (let ((x 1) (y (type a)))\n    (let ((z 3))\n      (list x y z))))\n", all), xaf_st_unchanged("wave2-ext-import-type-blocks-if-let", "(import macros)\n(import ext)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (type))))\n", all_fold), xaf_st_case("wave2-expr-type-call-formatted-and-folded", "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type (let ((a x)) (let ((b (+ a 1))) b)))\n    (type (+ x 1))))\n", "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type\n      (let* ((a x)\n             (b (+ a 1)))\n        b))\n    (inc-type x)))\n", all_fold), xaf_st_disc_roundtrip("wave2-expr-type-call-discovered", "(def type (x) (+ x 1))\n(def f (a b c d)\n  (list\n    (type (+ a 1))\n    (type (+ b 1))\n    (type (+ c 1))\n    (type (+ d 1))))\n", [True, "auto-mac-", 1, 15, None], 4, 1, "(defmacro auto-mac-1 (p0)"), xaf_st_case("wave2-multiline-generic-hdr-and-params", "(def (swap a\n           b) ((p (pair a b))\n               (q (pair b a))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x)))))\n", "(def (swap a\n           b)\n  ((p (pair a b))\n   (q (pair b a))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x))))\n", all))

# Self-test suite covering N-08 (->> init peeling borrow/uniqueness order and type alias resolution) and N-09 (bar-quoted symbol vs literal distinction).
# !caps: (!io !fs !exec)
def xaf_run_n08_n09_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    return xaf_all_pass(xaf_st_case("n08-no-peel-alias-borrow-order", "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n", all), xaf_st_case("n08-no-peel-untyped-mid-mentions-sym", "(def f (v)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(def f (v)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n", all), xaf_st_case("n08-no-peel-imported-alias-borrow-and-consume", "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n(def- f2 ((v U)) -> (vec i64)\n  (let* ((a (consume v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n(def- f2 ((v U)) -> (vec i64)\n  (->> (consume v)\n    (step2 10)\n    (step3 20)))\n", all), xaf_st_case("n08-no-peel-transitive-and-param-uniq-aliases", "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (let* ((a (consume1 v))\n         (b (g a)))\n    (h b)))\n(def- use-u ((v (U i64)))\n  (let* ((a (consume2 v))\n         (b (g a)))\n    (h b)))\n(def- use-let ()\n  (let* (((w B) (vec 1 2 3))\n         (a (consume1 w))\n         (b (g a)))\n    (h b)))\n", "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (->> (consume1 v)\n    g\n    h))\n(def- use-u ((v (U i64)))\n  (->> (consume2 v)\n    g\n    h))\n(def- use-let ()\n  (let (((w B) (vec 1 2 3)))\n    (->> (consume1 w)\n      g\n      h)))\n", all), xaf_st_case("n08-no-peel-module-scoped-uniq-aliases", "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (let* ((a (consume v))\n           (b (g a)))\n      (h b)))\n  (def- f2 ((p Priv))\n    (let* ((a (consume p))\n           (b (g a)))\n      (h b))))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (let* ((a (consume-top v))\n         (b (g a)))\n    (h b)))\n", "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (->> (consume v)\n      g\n      h))\n  (def- f2 ((p Priv))\n    (->> (consume p)\n      g\n      h)))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (->> (consume-top v)\n    g\n    h))\n", all), xaf_st_case("n08-cyclic-alias-safe-and-tparam-shadows-alias", "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n(def (f-gen a) ((x a)) -> a\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n", "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (->> x\n    g1\n    g2\n    g3))\n(def (f-gen a) ((x a)) -> a\n  (->> x\n    g1\n    g2\n    g3))\n", all), xaf_st_unchanged("n09-no-fold-bar-quoted-str-sym-vs-str", "(def f ((c1 bool) (c2 bool))\n  (let ((|\"foo\"| 999))\n    (if c1\n      (if c2\n        42\n        |\"foo\"|)\n      \"foo\")))\n", all), xaf_st_unchanged("n09-no-fold-bar-num-sym-vs-num", "(def f ((c1 bool) (c2 bool))\n  (let ((|123| 999))\n    (if c1\n      (if c2\n        42\n        |123|)\n      123)))\n", all), xaf_st_unchanged("n09-no-fold-quoted-bar-str-and-bar-nil", "(def f (c1 c2)\n  (list\n    (if c1 (if c2 42 '|\"foo\"|) '\"foo\")\n    (if c1 (if c2 42 '|123|) '123)\n    (if c1 (if c2 42 |nil|) nil)))\n", all), xaf_st_unchanged("n09-no-fold-t2-macro-bar-str-vs-str", "(defmacro dup (x) `(list ,x ,x))\n(def f ()\n  (let ((|\"foo\"| 999))\n    (list \"foo\" |\"foo\"|)))\n", all_fold), xaf_st_case("n09-fold-same-str-and-same-bar-sym-literals", "(def f (c1 c2)\n  (list\n    (if c1\n      (if c2\n        42\n        \"foo\")\n      \"foo\")\n    (if c1\n      (if c2\n        42\n        '|x|)\n      'x)\n    (if c1\n      (if c2\n        42\n        |t|)\n      t)))\n", "(def f (c1 c2)\n  (list\n    (if (and c1 c2)\n      42\n      \"foo\")\n    (if (and c1 c2)\n      42\n      'x)\n    (if (and c1 c2)\n      42\n      t)))\n", all), (
        (
            lambda ok, its, _tr:
                (
                    lambda a0:
                        (
                            lambda a1:
                                (
                                    lambda a2:
                                        (
                                            lambda a3:
                                                (
                                                    lambda a4:
                                                        (
                                                            lambda a5:
                                                                (
                                                                    lambda a6:
                                                                        (
                                                                            lambda a7:
                                                                                (
                                                                                    lambda a8:
                                                                                        (
                                                                                            lambda chk:
                                                                                                (print((("  [PASS] " if al_truthy(chk) else "[FAIL] ") + "n09-struct-eq-atom-kinds")), chk)[-1]
                                                                                        )((
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (xaf_node_struct_eq(a7, a8) if (not al_truthy(xaf_node_struct_eq(a5, a6))) else None)
                                                                                                            if (not al_truthy(xaf_node_struct_eq(a3, a4)))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xaf_node_struct_eq(a1, a2))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not al_truthy(xaf_node_struct_eq(a0, a1)))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(ok)
                                                                                                else None
                                                                                            ))
                                                                                )(xaf_item_node(nth(8, its)))
                                                                        )(xaf_item_node(nth(7, its)))
                                                                )(xaf_item_node(nth(6, its)))
                                                        )(xaf_item_node(nth(5, its)))
                                                )(xaf_item_node(nth(4, its)))
                                        )(xaf_item_node(nth(3, its)))
                                )(xaf_item_node(nth(2, its)))
                        )(xaf_item_node(nth(1, its)))
                )(xaf_item_node(nth(0, its)))
        )(*(xaf_parse_cst("\"foo\" |\"foo\"| |\"FOO\"| 123 |123| nil |nil| x |x|")))
        if al_truthy(xaf_st_unchanged("n09-nonliteral-bar-x-if-unchanged", "(def f (c1 c2 x)\n  (if c1\n    (if c2\n      42\n      |x|)\n    x))\n", all))
        else None
    ))

# Self-test suite covering Wave-T7 typing & effect enhancements: typed `lambda` with `-> RetType`,
# typed `bind`/`mv-let`, effect-polymorphic `(def (f a !e) ... !e)`, `(? T)`, `(tuple ...)`, `(future T)`,
# `(values ...)`, and 3-arg `(fn ... eff)` across flattening, folding, and macro discovery.
# !caps: (!io !fs !exec)
def xaf_run_wave_t7_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    return xaf_all_pass(xaf_st_unchanged("t7-typed-lambda-unchanged", "(def make-fn () -> (fn (i64 any) (? i64))\n  (lambda ((x i64) y) -> (? i64)\n    (if (null y) nil (+ x y))))\n", all), xaf_st_case("t7-typed-lambda-letstar-and-header", "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let ((a (+ x 1)))\n      (let ((b (* a 2)))\n        #(b \"ok\")))))\n", "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let* ((a (+ x 1))\n           (b (* a 2)))\n      #(b \"ok\"))))\n", all), xaf_st_case("t7-typed-lambda-shadowing-safe", "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (if a 1 (if b 2 3)))))\n", "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n", all), xaf_st_case("t7-typed-bind-and-mvlet-flatten", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let ((x (+ c 1)))\n        (let ((y (+ x d)))\n          y)))))\n", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let* ((x (+ c 1))\n             (y (+ x d)))\n        y))))\n", all), xaf_st_case("t7-typed-bind-shadowing-safe", "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (if a 1 (if b 2 3)))))\n", "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n", all), xaf_st_case("t7-effect-poly-def-and-3arg-fn", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let ((x o))\n    (let ((y x))\n      (match y\n        (None None)\n        ((Some v) (Some (funcall f v)))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let* ((x o)\n         (y x))\n    (match y\n      (None None)\n      ((Some v) (Some (funcall f v))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n", all), xaf_st_unchanged("t7-new-types-no-false-fold", "(defmacro mk-tup (a b) `(tuple ,a ,b))\n(type MaybeInt (? i64))\n(type Triple (tuple i64 str bool))\n(type IntFut (future i64))\n(type AnyFut future)\n(type Cb (fn (i64) str !io))\n(type PureCb (fn () i64 ()))\n(type Ret (values i64 str))\n(def f ((x (? i64))) -> (tuple i64 str)\n  (funcall (lambda ((a (? i64))) -> (tuple i64 str) #(1 \"ok\")) x))\n", all_fold), (
        lambda s_disc:
            (
                lambda ok, out, top:
                    (
                        (print("  [PASS] t7-typed-lambda-skip-discover"), True)[-1]
                        if (al_truthy(ok) and (top is None))
                        else (print(("[FAIL] t7-typed-lambda-skip-discover:\n" + out)), None)[-1]
                    )
            )(*(xaf_discover_sources([cons("t7.aln", s_disc)], dcfg_low)))
    )(("(def f ()\n" + "  (list\n" + "    (lambda ((a i64)) -> (tuple i64 str) #(a \"a\"))\n" + "    (lambda ((b str)) -> (tuple i64 str) #(1 b))\n" + "    (lambda ((c i64) (d str)) -> (tuple i64 str) #(c d))\n" + "    (lambda () -> (tuple i64 str) #(0 \"\"))))\n")), xaf_st_case("t7-ext-import-new-types-thread", "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (let* ((a (step1 x))\n         (b (step2 a)))\n    (step3 b)))\n", "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (->> x\n    step1\n    step2\n    step3))\n", all), xaf_st_case("t7-typed-lambda-and-bind-thread", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (let* ((p (g1 x))\n               (q (g2 p)))\n          (g3 q)))\n      a\n      b)))\n", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (->> x\n          g1\n          g2\n          g3))\n      a\n      b)))\n", all), xaf_st_unchanged("t7-t2-reject-unquote-in-lambda-ret-type", "(defmacro m-splice (k) `(lambda (x) -> (tuple ,@k) (+ x ,k)))\n(def f () (lambda (x) -> (tuple ,@k) (+ x 10)))\n", all_fold), xaf_st_unchanged("w8-fmt1-lambda-ret-mod-local-struct-no-fold", "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> Box (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p Box) (q Box)) -> Box\n    (funcall (lambda (x) -> Box (if (> x 0) p q)) 1)))\n", all_fold), xaf_st_unchanged("w8-fmt1-lambda-ret-compound-mod-local-no-fold", "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> (? (list Box)) (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p (? (list Box))) (q (? (list Box)))) -> (? (list Box))\n    (funcall (lambda (x) -> (? (list Box)) (if (> x 0) p q)) 1)))\n", all_fold), xaf_st_unchanged("w8-fmt2-type-alias-mod-local-no-fold", "(module m\n  (export run)\n  (type MyTy str)\n  (defmacro mk (b)\n    `(lambda ((x MyTy)) (if (null x) ,b x)))\n  (def (run MyTy) ((p MyTy) (q MyTy)) -> MyTy\n    (funcall (lambda ((x MyTy)) (if (null x) q x)) p)))\n", all_fold), xaf_st_unchanged("w8-fmt2-generic-type-alias-mod-local-no-fold", "(module m\n  (export run)\n  (type (MyBox a) (list a))\n  (defmacro mk (b)\n    `(lambda ((x (MyBox i64))) (if (null x) ,b x)))\n  (def (run MyBox) ((p (MyBox i64)) (q (MyBox i64))) -> (MyBox i64)\n    (funcall (lambda ((x (MyBox i64))) (if (null x) q x)) p)))\n", all_fold), xaf_st_unchanged("ffi-extern-c-export-c-cap-preserve", "(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n(def my-norm ((x f64) (y f64)) -> f64 !ffi\n  (c-hypot x y))\n(def pure-add ((a i64) (b i64)) -> i64\n  (+ a b))\n(export-c \"exact_add\" pure-add ((a i64) (b i64)) -> i64)\n", all_fold), xaf_st_unchanged("ffi-v2-c-fn-ffi-callback-preserve", "(extern-c c-apply \"c_apply\" ((f (c-fn ((a i64) (b i64)) -> i64)) (x i64)) -> i64)\n(def add2 ((a i64) (b i64)) -> i64\n  (+ a b))\n(def run ((x i64)) -> i64 !ffi\n  (let* ((cb (ffi-callback add2 ((a i64) (b i64)) -> i64))\n         (r (c-apply cb x)))\n    (c-apply (ffi-callback add2 ((a i64) (b i64)) -> i64) r)))\n", all_fold))

# Pad a fixture by joining identical lines without hand-unrolling the concatenation.
# local
def xaf_st_repeat(n: int, line: str, acc: XafStrList) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return xaf_st_repeat(al_wrap((n - 1)), line, cons(line, acc))

# Keep byte-exact fixture prefixes shared without using the formatter to build expected output.
# local
# !caps: !io
def xaf_st_case_with_prefix(name: str, prefix: str, src: str, expected: str, flags: list[Any]) -> bool:
    return xaf_st_case(name, (prefix + src), (prefix + expected), flags)

# Both discovery modes must leave repeated type syntax out of their candidate sets.
# local
# !caps: !io
def xaf_st_no_type_candidates(name: str, path: str, src: str, low: list[Any], ho: list[Any]) -> bool:
    inputs = [cons(path, src)]
    ok1, out1, top1 = xaf_discover_sources(inputs, low)
    ok2, out2, top2 = xaf_discover_sources(inputs, ho)
    if (al_truthy(ok1) and (top1 is None) and al_truthy(ok2) and (top2 is None)):
        print(("  [PASS] " + name))
        return True
    else:
        print(("[FAIL] " + name + ":\n" + out1 + "\n" + out2))
        return None

# Render a controlled three-step pipeline fixture independent of the formatter under test.
# Rows are (header input first-binding second-binding keep-first); `keep-first` is true for unpeeled inputs.
# macro
def xaf_st_thread_typing(name, flags, prelude, *defs):
    steps = "(def step1 (x) x)\n(def step2 (x) x)\n(def step3 (x) x)\n"
    build = (lambda self, rows, src, expected: (
        [src, expected]
        if (rows is None)
        else (
            lambda row:
                (
                    lambda header:
                        (
                            lambda input:
                                (
                                    lambda binders:
                                        (
                                            lambda b1:
                                                (
                                                    lambda b2:
                                                        (
                                                            lambda keep_first:
                                                                (
                                                                    lambda before:
                                                                        (
                                                                            lambda after:
                                                                                self(self, tail(rows), (src + before), (expected + after))
                                                                        )((header + "\n  (->> " + (("(step1 " + input + ")") if al_truthy(keep_first) else (input + "\n    step1")) + "\n    step2\n    step3))\n"))
                                                                )((header + "\n  (let* ((" + b1 + " (step1 " + input + ")) (" + b2 + " (step2 " + b1 + "))) (step3 " + b2 + ")))\n"))
                                                        )(head(tail(tail(binders))))
                                                )(head(tail(binders)))
                                        )(head(binders))
                                )(tail(tail(row)))
                        )(head(tail(row)))
                )(head(row))
        )(head(rows))
    ))
    parts = build(build, defs, "", "")
    return [sym("xaf-st-case-with-prefix"), name, [sym("cat"), prelude, steps], head(parts), head(tail(parts)), flags]

# Self-test suite covering Wave-T9A typing features: closed unions `(or ...)`, typed actors `(pid M)`,
# and typed `&rest` parameters across idempotent formatting, folding, discovery, and Tier-2 safety.
# !caps: (!io !fs !exec)
def xaf_run_wave_t9a_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    fold_disc = [None, None, None, None, True, True]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    dcfg_ho = [True, "auto-mac-", 1, 15, True]
    return xaf_all_pass(xaf_st_cmt_ok("t9a-idempotent-unions-pids-rest", (";; Leading doc for union type\n" + "(type IntOrStr (or i64 str))\n" + "(type NestedUnion (or i64 ; int arm\n" + "                      (or str bool) ; nested arm\n" + "                      (pid (or i64 str))))\n" + "(type ComplexU (list (map str (? (fn ((pid (or i64 str))) (or bool str))))))\n" + "(def tell ((p (pid i64)) (n i64)) -> bool !actors\n" + "  (pidp p))\n" + "(def sum-all\n" + "  ((a i64) ; first param\n" + "   ;; rest marker\n" + "   &rest ; eol on rest\n" + "   (xs (list (or i64 (or str bool))))) ; eol on rest param\n" + "  ;; lead before arrow\n" + "  -> (or i64\n" + "         (or str (pid (or i64 bool))))\n" + "  (let ((x a))\n" + "    (let ((y (len xs)))\n" + "      (or x (or y 0)))))\n" + "(def- priv-rest ((x (or i64 str)) &rest (xs (list (pid (or i64 str))))) -> (pid (or i64 str))\n" + "  (car xs))\n" + "(defun old-rest ((a i64) &rest (xs (list i64))) -> i64\n" + "  (let ((s a)) (let ((n (len xs))) (+ s n))))\n" + "(defun-local old-local ((p (pid (or i64 str))) &rest (rs (list (or i64 str)))) -> (or i64 str)\n" + "  (funcall (lambda ((k (or i64 (or str bool))) &rest (ys (list i64))) -> (or i64 str)\n" + "             (or k (or (car ys) 0)))\n" + "    (car rs)))\n" + "(defmacro with-rest (a &rest body)\n" + "  `(let ((x# ,a)) ,@body))\n"), all), xaf_st_case("t9a-or-type-preserved-vs-value-flattened", ("(type NestedU (or i64 (or str bool)))\n" + "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" + "(data Msg (Ping (v (or i64 (or str bool)))))\n" + "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "  (let (((y (or i64 (or str bool))) (or x (or 1 2))))\n" + "    (par-let (((z (or i64 (or str bool))) (or y (or 3 4))))\n" + "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool))))) (values z (self))\n" + "        (funcall\n" + "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "            (or k (or w (car rs))))\n" + "          w)))))\n"), ("(type NestedU (or i64 (or str bool)))\n" + "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" + "(data Msg (Ping (v (or i64 (or str bool)))))\n" + "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "  (let (((y (or i64 (or str bool))) (or x 1 2)))\n" + "    (par-let (((z (or i64 (or str bool))) (or y 3 4)))\n" + "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" + "        (values z (self))\n" + "        (funcall\n" + "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "            (or k w (car rs)))\n" + "          w)))))\n"), all), xaf_st_case_with_prefix("t9a-no-false-fold-macros", ("(defmacro wrap-or (x) `(or ,x str bool))\n" + "(defmacro wrap-pid (m) `(pid (or ,m str)))\n" + "(defmacro wrap-list (ty) `(list (or ,ty str)))\n" + "(type U1 (or i64 str bool))\n" + "(type P1 (pid (or i64 str)))\n" + "(type L1 (list (or i64 str)))\n" + "(def f ((x (or i64 str bool)) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 str bool)\n" + "  (let (((y (or i64 str bool)) x))\n" + "    (bind ((z (or i64 str bool)) (q (pid (or i64 str)))) (values y p)\n" + "      (funcall\n" + "        (lambda ((k (or i64 str bool)) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n"), "          (or k str bool))\n        z))))\n", "          (wrap-or k))\n        z))))\n", all_fold), xaf_st_unchanged("t9a-no-false-fold-discovered", ("(defmacro wrap-or (x) `(or ,x (or str bool)))\n" + "(defmacro wrap-pid (m) `(pid (or ,m str)))\n" + "(defmacro wrap-list (ty) `(list (or ,ty str)))\n" + "(type U1 (or i64 (or str bool)))\n" + "(type P1 (pid (or i64 str)))\n" + "(def f ((x (or i64 (or str bool))) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 (or str bool))\n" + "  (let (((y (or i64 (or str bool))) x))\n" + "    (bind ((z (or i64 (or str bool))) (q (pid (or i64 str)))) (values y p)\n" + "      (funcall\n" + "        (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n" + "          q)\n" + "        z))))\n"), fold_disc), (
        lambda s_disc:
            xaf_st_no_type_candidates("t9a-no-false-discover-macros-and-ho", "t9a.aln", s_disc, dcfg_low, dcfg_ho)
    )(("(type U1 (or i64 (or str (pid (or bool i64)))))\n" + "(type U2 (or i64 (or str (pid (or bool i64)))))\n" + "(type U3 (or i64 (or str (pid (or bool i64)))))\n" + "(type U4 (or i64 (or str (pid (or bool i64)))))\n" + "(def f1 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def f2 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def f3 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def f4 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def g (p)\n" + "  (list\n" + "    (lambda ((a (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) a)\n" + "    (lambda ((b (or i64 (or str (pid bool)))) &rest (ys (list (or i64 str)))) -> (or i64 (pid str)) b)\n" + "    (lambda ((c (or i64 (or str (pid bool)))) &rest (zs (list (or i64 str)))) -> (or i64 (pid str)) c)\n" + "    (lambda ((d (or i64 (or str (pid bool)))) &rest (ws (list (or i64 str)))) -> (or i64 (pid str)) d)\n" + "    (let (((a (or i64 (or str (pid bool)))) 1)) a)\n" + "    (let (((b (or i64 (or str (pid bool)))) 2)) b)\n" + "    (let (((c (or i64 (or str (pid bool)))) 3)) c)\n" + "    (let (((d (or i64 (or str (pid bool)))) 4)) d)\n" + "    (par-let (((x (or i64 str)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (par-let (((x (or i64 bool)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (par-let (((x (or i64 f64)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (par-let (((x (or i64 sym)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (bind ((a (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 1 p) a)\n" + "    (bind ((b (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 2 p) b)\n" + "    (bind ((c (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 3 p) c)\n" + "    (bind ((d (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 4 p) d)))\n")), xaf_st_unchanged("t9a-t2-reject-unquoted-and-modlocal-types", ("(module m\n" + "  (export run)\n" + "  (type MyTy str)\n" + "  (defmacro m-unq-param (ty v) `(lambda ((x (or i64 ,ty))) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-unq-let (ty v) `(let (((x (or i64 ,ty)) ,v)) (+ (+ x 1) 2)))\n" + "  (defmacro m-unq-rest (ty v) `(lambda ((a i64) &rest (xs (list ,ty))) (+ (+ a (len xs)) (+ ,v 2))))\n" + "  (defmacro m-unq-ret-or (ty v) `(lambda (x) -> (or i64 ,ty) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-unq-ret-pid (ty v) `(lambda (x) -> (pid ,ty) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-mod-or (v) `(lambda ((x (or MyTy i64))) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-mod-pid (v) `(lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ ,v 2))))\n" + "  (defmacro m-mod-rest (v) `(lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ ,v 2))))\n" + "  (def (run MyTy) ((p MyTy)) -> i64\n" + "    (list\n" + "      (lambda ((x (or i64 MyTy))) (+ (+ x 1) (+ 9 2)))\n" + "      (let (((x (or i64 MyTy)) 10)) (+ (+ x 1) 2))\n" + "      (lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ 9 2)))\n" + "      (lambda (x) -> (or i64 MyTy) (+ (+ x 1) (+ 9 2)))\n" + "      (lambda (x) -> (pid MyTy) (+ (+ x 1) (+ 9 2)))\n" + "      (lambda ((x (or MyTy i64))) (+ (+ x 1) (+ 9 2)))\n" + "      (lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ 9 2))))))\n"), all_fold), xaf_st_unchanged("t9a-t2-reject-invalid-rest-positions", ("(defmacro m-bind-rest (v) `(bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ ,v 2))))\n" + "(defmacro m-bad-rest-pos (v) `(lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ ,v 2))))\n" + "(defmacro m-dangling-rest (v) `(lambda ((a i64) &rest) (+ (+ a 1) (+ ,v 2))))\n" + "(defmacro m-unq-match-rest (r v) `(lambda ((a i64) ,r) (+ (+ a 1) (+ ,v 2))))\n" + "(def f ()\n" + "  (list\n" + "    (bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ 9 2)))\n" + "    (lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ 9 2)))\n" + "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 9 2)))\n" + "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 8 2)))))\n"), all_fold), xaf_st_case("t9a-t2-allow-valid-static-union-pid-rest", ("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n" + "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n" + "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" + "(def f (or pid q)\n" + "  (list\n" + "    (lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ 9 2)))\n" + "    (lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p q))\n" + "    (lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ 9 2)))))\n"), ("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n" + "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n" + "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" + "(def f (or pid q)\n" + "  (list (mk-or 9) (mk-pid q) (mk-rest 9)))\n"), all_fold), xaf_st_thread_typing("t9a-ext-import-union-pid-rest-thread", all, "(import ext)\n(type (OrStr a) (or a str))\n", ("(def f-or ((x (or i64 str))) -> (or i64 str)")("x", "a", "b", None), ("(def f-or-ext ((x (or ExtU str))) -> (or ExtU str)")("x", "a", "b", True), ("(def f-or-alias-ext ((x (OrStr ExtU))) -> (OrStr ExtU)")("x", "a", "b", True), ("(def f-or-uniq ((x (or (!vec i64) str))) -> (or (!vec i64) str)")("x", "a", "b", True), ("(def f-pid ((p (pid i64))) -> (pid i64)")("p", "a", "b", None), ("(def f-rest ((a i64) &rest (xs (list i64))) -> (list i64)")("xs", "p", "q", None)), xaf_st_unchanged("t9a-typed-rest-shadowing-safe", ("(def f-t ((a i64) &rest (t (list i64))) -> i64\n" + "  (if (= a 1) 10 (if (= a 2) 20 (len t))))\n" + "(def f-or ((a i64) &rest (or (list i64))) -> i64\n" + "  (or a (or 1 2)))\n" + "(def f-lam (a b)\n" + "  (lambda ((x i64) &rest (t (list i64))) -> i64\n" + "    (if a 1 (if b 2 (len t)))))\n"), all))

# Self-test suite covering Wave-T9B typing features: effect-parameterized `struct`/`data`/`type`
# headers and their `!io` applications, plus length-indexed vectors `(vec T N)` and
# `(f64-vec N)`..`(u8-vec N)`, across idempotent formatting, folding, discovery, and Tier-2 safety.
# !caps: (!io !fs !exec)
def xaf_run_wave_t9b_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    fold_disc = [None, None, None, None, True, True]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    dcfg_ho = [True, "auto-mac-", 1, 15, True]
    return xaf_all_pass(xaf_st_cmt_ok("t9b-idempotent-effect-params-sized-vecs", (";; Effect-parameterized router and its length-indexed buffers.\n" + "(struct (Router !e) (id i64)) ; eol on struct\n" + "(struct (Route v w !e) ; eol on generic header\n" + "  (k v)\n" + "  (val w))\n" + "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" + "(type (RouteOf a !e) (Route a i64 !e))\n" + "(type RouterIo (Router !io))\n" + "(type Cells (f64-vec 4)) ; four doubles\n" + ";; grid of pairs\n" + "(type Grid (vec (vec i64 2) 3))\n" + "(type Mask (u8-vec 8))\n" + "(type Counts (i64-vec 5))\n" + "(type Mixf (f32-vec 6))\n" + "(type Idx (i32-vec 7))\n" + "(struct Board\n" + "  ;; lead on field\n" + "  (cells (f64-vec 4))\n" + "  (tags (vec str 3))) ; eol on last field\n" + "(def t9b-sum\n" + "  ((b Board) ; the board\n" + "   (r (Router !io))\n" + "   &rest ; eol on rest\n" + "   (cs (list (f64-vec 4)))) ; eol on rest param\n" + "  ;; lead before arrow\n" + "  -> (vec str 3)\n" + "  (let (((xs (vec str 3)) (Board-tags b)))\n" + "    xs))\n" + "(defmacro with-cells (b &rest body)\n" + "  `(let (((cs (f64-vec 4)) (Board-cells ,b))) ,@body))\n"), all), xaf_st_case("t9b-sized-vec-types-preserved-vs-values-flattened", ("(struct (Router !e) (id i64))\n" + "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" + "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n" + "  (let (((cs (f64-vec 4)) (Board-cells b)))\n" + "    (let (((n (i64-vec 5)) (make-counts cs)))\n" + "      (or (len n) (or (len g) 0)))))\n"), ("(struct (Router !e) (id i64))\n" + "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" + "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n" + "  (let* (((cs (f64-vec 4)) (Board-cells b))\n" + "         ((n (i64-vec 5)) (make-counts cs)))\n" + "    (or (len n) (len g) 0)))\n"), all), xaf_st_case("t9b-no-false-fold-macros", ("(defmacro wrap-cells (x) `(vec ,x 3))\n" + "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" + "  (let (((a (f64-vec 4)) cs))\n" + "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n" + "      (funcall\n" + "        (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n" + "        b))))\n"), ("(defmacro wrap-cells (x) `(vec ,x 3))\n" + "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" + "  (let (((a (f64-vec 4)) cs))\n" + "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n" + "      (funcall (mk-sized 9) b))))\n"), all_fold), xaf_st_unchanged("t9b-no-false-fold-discovered", ("(defmacro wrap-cells (x) `(vec ,x 3))\n" + "(defmacro wrap-f64 (n) `(f64-vec ,n))\n" + "(defmacro wrap-eff (e) `(Router ,e))\n" + "(struct (Router !e) (id i64))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" + "  (let (((a (f64-vec 4)) cs))\n" + "    (+ (len a) (len ts))))\n"), fold_disc), (
        lambda s_disc:
            xaf_st_no_type_candidates("t9b-no-false-discover-macros-and-ho", "t9b.aln", s_disc, dcfg_low, dcfg_ho)
    )(("(struct (Router !e) (id i64))\n" + "(type (RouteOf a !e) (Route a i64 !e))\n" + "(type U1 (vec (f64-vec 4) 3))\n" + "(type U2 (vec (f64-vec 4) 3))\n" + "(type U3 (vec (f64-vec 4) 3))\n" + "(type U4 (vec (f64-vec 4) 3))\n" + "(def f1 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def f2 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def f3 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def f4 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def g (p)\n" + "  (list\n" + "    (lambda ((a (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at a 0))\n" + "    (lambda ((b (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at b 0))\n" + "    (lambda ((c (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at c 0))\n" + "    (lambda ((d (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at d 0))))\n")), xaf_st_case_with_prefix("t9b-t2-allow-valid-static-sized-vec-effect-arg", ("(struct (Router !e) (id i64))\n" + "(struct Board (cells (f64-vec 4)))\n" + "(defmacro mk-cells (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" + "(defmacro mk-tags (v) `(lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts ,v)))\n" + "(defmacro mk-grid (v) `(lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ ,v 2))))\n" + "(defmacro mk-let (v) `(let (((cs (f64-vec 4)) (Board-cells ,v))) (len cs)))\n" + "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" + "(defmacro mk-eff (v) `(lambda ((r (Router !io))) -> (Router !io) (if ,v r r)))\n" + "(defmacro mk-evar (v) `(lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ ,v 2))))\n" + "(def f (b q)\n"), ("  (list\n" + "    (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n" + "    (lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts q))\n" + "    (lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ 9 2)))\n" + "    (let (((cs (f64-vec 4)) (Board-cells b))) (len cs))\n" + "    (lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ 9 2)))\n" + "    (lambda ((r (Router !io))) -> (Router !io) (if q r r))\n" + "    (lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ 9 2)))))\n"), ("  (list (mk-cells 9)\n" + "    (mk-tags q)\n" + "    (mk-grid 9)\n" + "    (mk-let b)\n" + "    (mk-rest 9)\n" + "    (mk-eff q)\n" + "    (mk-evar 9)))\n"), all_fold), xaf_st_unchanged("t9b-t2-reject-unquoted-length-and-modlocal", ("(module m\n" + "  (export run)\n" + "  (type MyTy str)\n" + "  (defmacro m-unq-len (n v) `(lambda ((xs (vec i64 ,n))) (+ (+ (len xs) 1) (+ ,v 2))))\n" + "  (defmacro m-unq-elem (ty v) `(lambda ((xs (vec ,ty 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n" + "  (defmacro m-mod-vec (v) `(lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n" + "  (defmacro m-mod-cells (v) `(let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ ,v 2))))\n" + "  (def (run MyTy) ((p MyTy)) -> i64\n" + "    (list\n" + "      (lambda ((xs (vec i64 3))) (+ (+ (len xs) 1) (+ 9 2)))\n" + "      (lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ 9 2)))\n" + "      (let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ 9 2))))))\n"), all_fold), xaf_st_thread_typing("t9b-effect-var-arg-not-unique-thread", all, ("(struct (Router !e) (id i64))\n" + "(type (RouteOf a !e) (Route a i64 !e))\n" + "(struct (Route v w !e) (k v) (val w))\n"), ("(def f-cells ((c (f64-vec 4))) -> (f64-vec 4)")("c", "a", "b", None), ("(def f-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3)")("g", "a", "b", None), ("(def f-router ((r (Router !io))) -> (Router !io)")("r", "a", "b", None), ("(def f-alias ((r (RouteOf str !io))) -> (RouteOf str !io)")("r", "a", "b", None), ("(def f-uniq ((v (!vec i64))) -> (!vec i64)")("v", "a", "b", True)))

# Wave T9C self-tests: `trait`/`impl` declarations and constrained generic headers stay byte-exact,
# lay out one member per line when rebuilt, and are never folded or discovered as macro call sites.
# !caps: (!io !fs !exec)
def xaf_run_wave_t9c_self_tests():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    fold_disc = [None, None, None, None, True, True]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    dcfg_ho = [True, "auto-mac-", 1, 15, True]
    s_canon = (";; Total ordering over one type.\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + ";; Machine integers order by value.\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (cond\n" + "      ((fx< x y) -1)\n" + "      ((fx> x y) 1)\n" + "      (t 0)))\n" + "  (def- eqv ((x i64) (y i64)) -> bool (fx= x y)))\n" + "\n" + ";; Pick the larger of two ordered values, tagging the comparison.\n" + "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" + "  (if (fx> (cmp x y) 0) x y))\n" + "\n" + ";; Equality over one constrained type variable.\n" + "(def (same (a Eq)) ((x a) (y a)) -> bool\n" + "  (eqv x y))\n")
    s_messy_impl = ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + "(impl (Ord i64)\n" + "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n" + "    (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n")
    s_messy_impl_out = ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (cond\n" + "      ((fx< x y) -1)\n" + "      ((fx> x y) 1)\n" + "      (t 0)))\n" + "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n")
    s_trait_impl_macros = ("(defmacro cmp-sig (r)\n" + "  `(cmp ((x a) (y a)) -> ,r))\n" + "(defmacro ord-of (k)\n" + "  `(Ord (map ,k i64)))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(impl (Ord (map str i64))\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(def mirror (f)\n" + "  (list (f (cmp ((x a) (y a)) -> i64)) (f (Ord (map str i64)))))\n")
    s_trait_impl_macros_out = ("(defmacro cmp-sig (r)\n" + "  `(cmp ((x a) (y a)) -> ,r))\n" + "(defmacro ord-of (k)\n" + "  `(Ord (map ,k i64)))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(impl (Ord (map str i64))\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(def mirror (f)\n" + "  (list (f (cmp-sig i64)) (f (ord-of str))))\n")
    s_disc_trait = ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(trait (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(impl (Ord i64)\n" + "  (def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n" + "  (def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n")
    s_disc_def = ("(def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n" + "(def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n")
    return xaf_all_pass(xaf_st_unchanged("t9c-trait-impl-constrained-headers-stable", s_canon, all), xaf_st_unchanged("t9c-trait-impl-constrained-headers-stable-fold", s_canon, all_fold), xaf_st_case("t9c-impl-members-reindent-one-per-line", s_messy_impl, s_messy_impl_out, all), xaf_st_case("t9c-trait-member-never-collapsed-inline", "(trait (Sh a) (def shw ((x a)) -> str (let ((p (pre x))) (let ((q (post p))) (str q)))))\n", ("(trait (Sh a)\n" + "  (def shw ((x a)) -> str\n" + "    (->> x\n" + "      pre\n" + "      post\n" + "      str)))\n"), all), xaf_st_case("t9c-long-trait-impl-header-stays-on-head-line", ("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n" + "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0))))\n" + "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n" + "    (def cmp ((x a) (y b)) -> i64 (let ((p (pre x))) (let ((q (post p))) (fin q)))))\n"), ("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (cond\n" + "      ((fx< x y) -1)\n" + "      ((fx> x y) 1)\n" + "      (t 0))))\n" + "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n" + "  (def cmp ((x a) (y b)) -> i64\n" + "    (->> x\n" + "      pre\n" + "      post\n" + "      fin)))\n"), all), xaf_st_case("t9c-constrained-header-kept-on-def-line", ("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" + "  (let ((c (cmp x y)))\n" + "    (let ((d (sign c)))\n" + "      (if (fx> d 0) x y))))\n" + "(def (same (a Eq)) ((x a) (y a)) -> bool\n" + "  (let ((u (norm x)))\n" + "    (let ((v (norm y)))\n" + "      (eqv u v))))\n"), ("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" + "  (let* ((c (cmp x y))\n" + "         (d (sign c)))\n" + "    (if (fx> d 0) x y)))\n" + "(def (same (a Eq)) ((x a) (y a)) -> bool\n" + "  (let* ((u (norm x))\n" + "         (v (norm y)))\n" + "    (eqv u v)))\n"), all), (
        lambda okf1, chgf1, outf1:
            (
                lambda okf2, chgf2, outf2:
                    (
                        lambda okf3, chgf3, outf3:
                            (
                                (print("  [PASS] t9c-format-twice-equals-once"), True)[-1]
                                if (al_truthy(okf1) and
                                    al_truthy(okf2) and
                                    al_truthy(okf3) and
                                    (not al_equal(outf1, s_messy_impl)) and
                                    al_equal(outf2, outf1) and
                                    al_equal(outf3, outf1))
                                else (print(("[FAIL] t9c-format-twice-equals-once:\n" + outf1 + "\n--\n" + outf2)), None)[-1]
                            )
                    )(*(xaf_format_source(outf2, all)))
            )(*(xaf_format_source(outf1, all)))
    )(*(xaf_format_source(s_messy_impl, all))), xaf_st_case("t9c-no-false-fold-macros-trait-impl", s_trait_impl_macros, s_trait_impl_macros_out, all_fold), xaf_st_case("t9c-no-false-fold-discovered-trait-impl", s_trait_impl_macros, s_trait_impl_macros_out, fold_disc), xaf_st_unchanged("t9c-no-fold-whole-trait-impl-form", ("(defmacro mk-impl (b)\n" + "  `(impl (Ord i64)\n" + "     (def cmp ((x i64) (y i64)) -> i64 ,b)))\n" + "(defmacro mk-trait (nm)\n" + "  `(trait (,nm a)\n" + "     (cmp ((x a) (y a)) -> i64)\n" + "     (eqv ((x a) (y a)) -> bool)))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n"), all_fold), xaf_st_case("t9c-tier2-still-folds-impl-member-body", ("(defmacro inc1 (x)\n" + "  `(+ (* ,x 2) 1))\n" + "(def top-use ((n i64)) -> i64\n" + "  (+ (* n 2) 1))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (+ (* x 2) 1)))\n"), ("(defmacro inc1 (x)\n" + "  `(+ (* ,x 2) 1))\n" + "(def top-use ((n i64)) -> i64\n" + "  (inc1 n))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (inc1 x)))\n"), all_fold), (
        lambda okd1, outd1, topd1:
            (
                lambda okd2, outd2, topd2:
                    (
                        lambda okd3, outd3, topd3:
                            (
                                (print("  [PASS] t9c-no-false-discover-macros-and-ho"), True)[-1]
                                if (al_truthy(okd1) and
                                    (topd1 is None) and
                                    al_truthy(okd2) and
                                    (topd2 is None) and
                                    al_truthy(okd3) and
                                    al_num_eq(xaf_list_len(topd3), 1))
                                else (print(("[FAIL] t9c-no-false-discover-macros-and-ho:\n" + outd1 + "\n" + outd2 + "\n" + outd3)), None)[-1]
                            )
                    )(*(xaf_discover_sources([cons("t9c-def.aln", s_disc_def)], dcfg_low)))
            )(*(xaf_discover_sources([cons("t9c-trait.aln", s_disc_trait)], dcfg_ho)))
    )(*(xaf_discover_sources([cons("t9c-trait.aln", s_disc_trait)], dcfg_low))), xaf_st_thread_typing("t9c-constrained-tparam-is-not-unique", all, "(import other/mod)\n", ("(def (f-plain a) ((c a)) -> a")("c", "p", "q", None), ("(def (f-constrained (a Ord Eq) !e) ((c a)) -> a !e")("c", "p", "q", None)), xaf_st_case("t9c-no-fold-t1-shadowed-by-trait-method", ("(import macros)\n" + "(trait (Guard a) (when ((x a)) -> a))\n" + "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (if (fx> 1 0) (when x) nil))\n" + "(def (other (a Guard)) ((x a)) -> a\n" + "  (let ((v (lookup x)))\n" + "    (if v (+ v 1) 0)))\n"), ("(import macros)\n" + "(trait (Guard a) (when ((x a)) -> a))\n" + "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (if (fx> 1 0) (when x) nil))\n" + "(def (other (a Guard)) ((x a)) -> a\n" + "  (if-let (v (lookup x))\n" + "    (+ v 1)\n" + "    0))\n"), all_fold), xaf_st_case("t9c-fold-t1-when-no-trait-shadow", ("(import macros)\n" + "(trait (Guard a) (grd ((x a)) -> a))\n" + "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (if (fx> 1 0) (grd x) nil))\n"), ("(import macros)\n" + "(trait (Guard a) (grd ((x a)) -> a))\n" + "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (when (fx> 1 0) (grd x)))\n"), all_fold), xaf_st_case_with_prefix("t9c-no-fold-t2-macro-shadowed-by-impl-method", ("(defmacro cmp (x y)\n" + "  `(+ (* ,x 2) ,y))\n" + "(defmacro inc1 (x)\n" + "  `(+ (* ,x 3) 1))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(def (use-it (a Ord)) ((x i64) (y i64)) -> i64\n"), "  (list (+ (* x 2) y) (+ (* y 3) 1)))\n", "  (list (+ (* x 2) y) (inc1 y)))\n", all_fold), xaf_st_unchanged("t9c-no-fold-t2-shadowed-by-module-trait-method", ("(defmacro cmp (x y)\n" + "  `(+ (* ,x 2) ,y))\n" + "(module m\n" + "  (trait (Ord a)\n" + "    (cmp ((x a) (y a)) -> i64))\n" + "  (def use-m ((x i64) (y i64)) -> i64\n" + "    (+ (* x 2) y)))\n" + "(def use-top ((x i64) (y i64)) -> i64\n" + "  (+ (* x 2) y))\n"), all_fold), xaf_st_case("t9c-lexically-bound-trait-impl-names-still-formatted", ("(def uses-trait-var () -> i64\n" + "  (let ((trait (lambda (x y) (fx+ x y)))\n" + "        (impl (lambda (x y) (fx* x y))))\n" + "    (let ((a (trait 1 (if (fx> 2 1) 3 (if (fx> 1 0) 4 5)))))\n" + "      (impl a 2))))\n"), ("(def uses-trait-var () -> i64\n" + "  (let* ((trait (lambda (x y) (fx+ x y)))\n" + "         (impl (lambda (x y) (fx* x y)))\n" + "         (a\n" + "           (trait 1\n" + "             (cond\n" + "               ((fx> 2 1) 3)\n" + "               ((fx> 1 0) 4)\n" + "               (t 5)))))\n" + "    (impl a 2)))\n"), all), xaf_st_case("t9c-impl-member-spellings-and-rest-params", ("(impl (Ex i64)\n" + "  (def m1 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (def- m2 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (defun m3 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (defun-local m4 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (def m5 args (let ((p (f1 args))) (let ((q (f2 p))) (f3 q)))))\n"), ("(impl (Ex i64)\n" + "  (def m1 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (def- m2 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (defun m3 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (defun-local m4 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (def m5 args\n" + "    (->> args\n" + "      f1\n" + "      f2\n" + "      f3)))\n"), all), xaf_st_case("t9c-impl-member-effect-var-not-unique", ("(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(impl (Ord i64)\n" + "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n" + "    (let* ((p (step1 r)) (q (step2 p))) (step3 q))))\n"), ("(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(impl (Ord i64)\n" + "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n" + "    (->> r\n" + "      step1\n" + "      step2\n" + "      step3)))\n"), all), xaf_st_unchanged("w10-def-nil-params-preserves-return-type-and-contracts", ("(defmacro my-vec (a) `(or ,a (vec ,a 4)))\n" + "(def f nil -> (or i64 (vec i64 4))\n" + "  (ensures (if (> result 0) t (if (= result 0) t nil)))\n" + "  (vec 1 2 3 4))\n" + "(def g () -> (fn () (or i64 (vec i64 4)))\n" + "  (lambda nil -> (or i64 (vec i64 4))\n" + "    (vec 1 2 3 4)))\n"), all_fold), xaf_st_case_with_prefix("w10-def-nil-params-still-formats-body", "(def f nil -> (or i64 (or str bool))\n  (requires (and (> 1 0) (and (> 2 0) t)))\n", "  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all), (
        lambda _ok, items, _tr:
            (
                lambda dot_nd:
                    (
                        lambda emitted:
                            (
                                lambda ok:
                                    (
                                        (print("  [PASS] w10-emit-synthetic-dot-node"), True)[-1]
                                        if al_truthy(ok)
                                        else (print(("[FAIL] w10-emit-synthetic-dot-node: got=" + emitted)), None)[-1]
                                    )
                            )(al_equal(emitted, "(a b . c)"))
                    )(xaf_emit_node("", dot_nd, 0))
            )(xaf_disc_strip_spans(xaf_item_node(head(items))))
    )(*(xaf_parse_cst("(a b . c)"))), xaf_st_thread_typing("w10-stream-prescan-def-evar-parity", all, xaf_st_repeat(60, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", None), ("(def (run-e !e) ((r (fn () i64 !e))) -> i64 !e")("r", "p", "q", None)))

# Wave T11 self-tests: `int`/`num` types, `:super` supertraits, default `def` trait methods,
# and parameterized `impl` headers stay clean, idempotent, and free of false folding or discovery.
# !caps: (!io !fs !exec)
def xaf_run_wave_t11_self_tests():
    return xaf_all_pass(xaf_st_t11_types(), xaf_st_t11_supertraits(), xaf_st_t11_param_impls(), xaf_st_t11_headers(), xaf_st_t11_idempotence(), xaf_st_t11_impl_members())

# Wave T11 part 1: `int` and `num` in every type position stay byte-identical, call positions still format
# and thread, and neither macro folding nor type discovery fires on repeated type syntax.
# !caps: (!io !fs !exec)
def xaf_st_t11_types():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    dcfg_ho = [True, "auto-mac-", 1, 15, True]
    s_int_num_types = ("(type BigInt int)\n" + "(type Qty num)\n" + "(type OptInt (? int))\n" + "(type IntOrStr (or int str))\n" + "(type NumFn (fn (int) num))\n" + "(type IntNumTup (tuple int num))\n" + "(type IntNumVals (values int num))\n" + "(type Containers (pair (list int) (pair (vec num) (pair (map str int) (pvec int)))))\n" + "(struct Ledger (id int) (bal num) (tags (map str int)))\n" + "(struct Counter (val num))\n" + "(data Measure\n" + "  (Exact (n int))\n" + "  (Approx (v num))\n" + "  (Batch (xs (vec num)) (ys (pvec int))))\n" + "(def f1 ((a int) (b num) (c (? int)) (d (or int str))) -> (values int num)\n" + "  (let* (((x int) a)\n" + "         ((y num) b))\n" + "    (values x y)))\n" + "(def- f2 ((xs (list int)) (vs (vec num)) (m (map str int)) (p (pvec int)) (g (fn (int) num))) -> (tuple int num)\n" + "  (bind ((k int) (v num)) (f1 (car xs) (at vs 0) nil (car xs))\n" + "    (mv-let ((u int) (w num)) (values k (funcall g k))\n" + "      (list u w (len m) (len p)))))\n" + "(defun f3 ((x int) &rest (rs (list int))) -> (or int str)\n" + "  (let (((n int) (len rs)))\n" + "    (+ x n)))\n" + "(defun-local f4 ((f (fn (int) num))) -> (fn (int) num)\n" + "  (lambda ((z int)) -> num\n" + "    (funcall f z)))\n" + "(def f5 () -> (fn () int)\n" + "  (lambda nil -> int 0))\n")
    return xaf_all_pass(xaf_st_unchanged("t11-int-num-all-type-positions-unchanged", s_int_num_types, all), xaf_st_case("t11-int-call-position-still-formatted-and-threaded", ("(import other/mod)\n" + "(def to-int-chain ((x num)) -> int\n" + "  (let ((a (str x)))\n" + "    (let ((b (int a)))\n" + "      (str b))))\n" + "(def parse-pair ((s str) (n int)) -> (values int num)\n" + "  (let (((v int) (int s)))\n" + "    (let (((w num) (+ v n)))\n" + "      (values v w))))\n"), ("(import other/mod)\n" + "(def to-int-chain ((x num)) -> int\n" + "  (->> x\n" + "    str\n" + "    int\n" + "    str))\n" + "(def parse-pair ((s str) (n int)) -> (values int num)\n" + "  (let* (((v int) (int s))\n" + "         ((w num) (+ v n)))\n" + "    (values v w)))\n"), all), xaf_st_case_with_prefix("t11-int-num-no-false-fold-macros", ("(defmacro wrap-list (x) `(list (list ,x)))\n" + "(defmacro wrap-vec (x) `(vec (vec ,x)))\n" + "(defmacro wrap-or (x) `(or ,x str bool))\n" + "(defmacro to-int-inc (x) `(+ (int ,x) 1))\n" + "(type IntList (list (list int)))\n" + "(type NumVec (vec (vec num)))\n" + "(type IntOrStr (or int str bool))\n" + "(struct Box (xs (list (list int))) (vs (vec (vec num))) (u (or int str bool)))\n" + "(data Val (IV (n int)) (NV (v num)) (LV (xs (list (list int)))))\n" + "(def f ((a (list (list int))) (b (vec (vec num))) (c (or int str bool)) &rest (rs (list (list int)))) -> (fn (int) num)\n" + "  (let (((y (or int str bool)) c))\n" + "    (bind ((p (list (list int))) (q (vec (vec num)))) (values a b)\n" + "      (lambda ((z int)) -> num\n"), "        (list (+ (int z) 1) (or y str bool))))))\n", "        (list (to-int-inc z) (wrap-or y))))))\n", all_fold), (
        lambda s_disc:
            xaf_st_no_type_candidates("t11-int-num-no-false-discover-macros-and-ho", "t11-types.aln", s_disc, dcfg_low, dcfg_ho)
    )(("(type T1 (list int))\n" + "(type T2 (list int))\n" + "(type T3 (vec num))\n" + "(type T4 (vec num))\n" + "(type T5 (or int str))\n" + "(type T6 (or int str))\n" + "(type T7 (fn (int) num))\n" + "(type T8 (fn (int) num))\n" + "(def f1 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 1 2))\n" + "(def f2 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 3 4))\n" + "(def f3 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 5 6))\n" + "(def f4 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 7 8))\n" + "(def g ()\n" + "  (list\n" + "    (lambda nil -> (list int) nil)\n" + "    (lambda nil -> (list int) nil)\n" + "    (lambda nil -> (vec num) (vec))\n" + "    (lambda nil -> (vec num) (vec))))\n")))

# Wave T11 part 2: single and multiple `:super` supertrait headers stay unchanged, default trait-method
# bodies still flatten, header comments survive, and a default method never shadows a macro of the same name.
# !caps: (!io !fs !exec)
def xaf_st_t11_supertraits():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    s_super_canon = ("(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (fx< (cmp x y) 0)))\n" + "\n" + "(trait (PrettyOrd a) :super ((Eq a) (Show a))\n" + "  (pord ((x a) (y a)) -> i64)\n" + "  (def show-cmp ((x a) (y a)) -> str\n" + "    (str (pord x y))))\n")
    return xaf_all_pass(xaf_st_unchanged("t11-supertrait-single-and-multi-unchanged", s_super_canon, all), xaf_st_case("t11-supertrait-default-method-flattened-bodyless-kept", ("(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" + "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r)))\n" + "  (def sign ((x a) (y a)) -> i64 (if (fx< (cmp x y) 0) -1 (if (fx> (cmp x y) 0) 1 0))))\n" + "(trait (RichOrd a) :super ((Eq a) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64)\n" + "  (def pipe ((x a)) -> str (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"), ("(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (let* ((c (cmp x y))\n" + "           (r (fx< c 0)))\n" + "      r))\n" + "  (def sign ((x a) (y a)) -> i64\n" + "    (cond\n" + "      ((fx< (cmp x y) 0) -1)\n" + "      ((fx> (cmp x y) 0) 1)\n" + "      (t 0))))\n" + "(trait (RichOrd a) :super ((Eq a) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64)\n" + "  (def pipe ((x a)) -> str\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3)))\n"), all), xaf_st_case("t11-supertrait-header-comments-preserved", ("(trait (Ord a) :super (Eq a) ; extends Eq\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n" + "(trait (ShowOrd a)\n" + "  ;; requires both Eq and Show\n" + "  :super ((Eq a) (Show a))\n" + "  (def tag ((x a)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"), ("(trait (Ord a) :super (Eq a) ; extends Eq\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (let* ((c (cmp x y))\n" + "           (r (fx< c 0)))\n" + "      r)))\n" + "(trait (ShowOrd a)\n" + "  ;; requires both Eq and Show\n" + "  :super ((Eq a) (Show a))\n" + "  (def tag ((x a)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3)))\n"), all), xaf_st_case("t11-default-trait-method-shadows-t1-and-t2-not-super", ("(import macros)\n" + "(defmacro lt (a b) `(< (* ,a 2) ,b))\n" + "(defmacro clone (x) `(+ (* ,x 3) 1))\n" + "(trait (Guard a) :super (Clone a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def when ((x a)) -> a x)\n" + "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n" + "(def use-sites ((x i64) (y i64)) -> (list any)\n" + "  (list\n" + "    (if (fx> x 0) (when x) nil)\n" + "    (let ((v (lookup x)))\n" + "      (if v (+ v 1) 0))\n" + "    (< (* x 2) y)\n" + "    (+ (* x 3) 1)))\n"), ("(import macros)\n" + "(defmacro lt (a b) `(< (* ,a 2) ,b))\n" + "(defmacro clone (x) `(+ (* ,x 3) 1))\n" + "(trait (Guard a) :super (Clone a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def when ((x a)) -> a x)\n" + "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n" + "(def use-sites ((x i64) (y i64)) -> (list any)\n" + "  (list (if (fx> x 0) (when x) nil)\n" + "    (if-let (v (lookup x))\n" + "      (+ v 1)\n" + "      0)\n" + "    (< (* x 2) y)\n" + "    (clone x)))\n"), all_fold))

# Wave T11 part 3: parameterized `impl` headers stay unchanged while their member bodies transform, an empty
# parameterized impl is kept, and no trait or impl name is mistaken for a macro or a type parameter.
# !caps: (!io !fs !exec)
def xaf_st_t11_param_impls():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    return xaf_all_pass(xaf_st_case("t11-param-impl-headers-unchanged-bodies-transformed", ("(struct (Box a) (val a))\n" + "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (if (null xs) -1 (if (null ys) 1 0))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x (Box a)) (y (Box a))) -> i64 (let ((vx (Box-val x))) (let ((vy (Box-val y))) (cmp vx vy)))))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"), ("(struct (Box a) (val a))\n" + "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (cond\n" + "      ((null xs) -1)\n" + "      ((null ys) 1)\n" + "      (t 0))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" + "    (->> p1\n" + "      f1\n" + "      f2\n" + "      f3)))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n" + "    (let* ((vx (Box-val x))\n" + "           (vy (Box-val y)))\n" + "      (cmp vx vy))))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str\n" + "    (let* ((s (to-str t))\n" + "           (r (wrap s)))\n" + "      r)))\n"), all), xaf_st_case("t11-param-impl-empty-and-no-false-trait-shadow", ("(struct Counter (val num))\n" + "(defmacro ord (x) `(+ (* ,x 2) 1))\n" + "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n" + "(defmacro Counter-num (x) `(+ ,x 99))\n" + "(impl ((a Ord)) (Ord (list a)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def f ((x i64) (y i64)) -> (list i64)\n" + "  (list (+ (* x 2) 1) (- (* x 3) y) (+ x 99)))\n"), ("(struct Counter (val num))\n" + "(defmacro ord (x) `(+ (* ,x 2) 1))\n" + "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n" + "(defmacro Counter-num (x) `(+ ,x 99))\n" + "(impl ((a Ord)) (Ord (list a)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def f ((x i64) (y i64)) -> (list i64)\n" + "  (list (ord x) (- (* x 3) y) (Counter-num x)))\n"), all_fold), xaf_st_case("t11-tparam-in-trait-default-and-param-impl-not-unique", ("(import other/mod)\n" + "(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def norm ((x a)) -> a\n" + "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x a) (y a)) -> i64\n" + "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n"), ("(import other/mod)\n" + "(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def norm ((x a)) -> a\n" + "    (->> x\n" + "      step1\n" + "      step2\n" + "      step3)))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x a) (y a)) -> i64\n" + "    (->> x\n" + "      step1\n" + "      step2\n" + "      step3)))\n"), all))

# Wave T11 part 4: macro folding inside trait and parameterized impl headers folds only real call sites, and
# neither discovery mode proposes a candidate from a repeated supertrait header or default-method body.
# !caps: (!io !fs !exec)
def xaf_st_t11_headers():
    all_fold = [True, True, True, True, True, None]
    fold_disc = [None, None, None, None, True, True]
    dcfg_low = [True, "auto-mac-", 1, 15, None]
    dcfg_ho = [True, "auto-mac-", 1, 15, True]
    return xaf_all_pass((
        lambda s_hdr_fold:
            (
                lambda s_hdr_fold_out:
                    (
                        lambda s_hdr_disc_out:
                            (
                                lambda ok1, _c1, out1:
                                    (
                                        lambda ok2, _c2, out2:
                                            (
                                                (print("  [PASS] t11-no-false-fold-macros-and-discovered-new-headers"), True)[-1]
                                                if (al_truthy(ok1) and
                                                    al_equal(out1, s_hdr_fold_out) and
                                                    al_truthy(ok2) and
                                                    al_equal(out2, s_hdr_disc_out))
                                                else (print(("[FAIL] t11-no-false-fold-macros-and-discovered-new-headers:\n" + out1 + "\n--\n" + out2)), None)[-1]
                                            )
                                    )(*(xaf_format_source(s_hdr_fold, fold_disc)))
                            )(*(xaf_format_source(s_hdr_fold, all_fold)))
                    )(("(defmacro super-eq (a) `(Eq (list ,a)))\n" + "(defmacro ord-list (a) `(Ord (list ,a)))\n" + "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" + "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" + "(trait (Ord a) :super (Eq (list a))\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n" + "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def mirror (f)\n" + "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n"))
            )(("(defmacro super-eq (a) `(Eq (list ,a)))\n" + "(defmacro ord-list (a) `(Ord (list ,a)))\n" + "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" + "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" + "(trait (Ord a) :super (Eq (list a))\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def bump ((x i64)) -> i64\n" + "    (inc1 x)))\n" + "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (inc1 (len xs))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def mirror (f)\n" + "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n"))
    )(("(defmacro super-eq (a) `(Eq (list ,a)))\n" + "(defmacro ord-list (a) `(Ord (list ,a)))\n" + "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" + "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" + "(trait (Ord a) :super (Eq (list a))\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n" + "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def mirror (f)\n" + "  (list (f (Eq (list a))) (f (Ord (list a))) (f (Ord (pair a b)))))\n")), (
        lambda s_disc_hdrs:
            xaf_st_no_type_candidates("t11-no-false-discover-new-headers-and-defaults", "t11-hdrs.aln", s_disc_hdrs, dcfg_low, dcfg_ho)
    )(("(trait (Ord1 a) :super (Eq a)\n" + "  (c1 ((x a) (y a)) -> i64)\n" + "  (def d1 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" + "(trait (Ord2 a) :super ((Eq a) (Show a))\n" + "  (c2 ((x a) (y a)) -> i64)\n" + "  (def d2 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def m1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def m2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n")))

# Wave T11 part 5: formatting every construct of the wave twice equals formatting it once, with and without
# folding, and stream mode over a padded source agrees byte for byte with the whole-file run.
# !caps: (!io !fs !exec)
def xaf_st_t11_idempotence():
    all = [True, True, True, True, None, None]
    all_fold = [True, True, True, True, True, None]
    s_idemp_all = ("(type Qty num)\n" + "(type IntPair (tuple int num))\n" + "(struct (Box a) (val a) (cnt int) (wt num))\n" + "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (let ((c (cmp x y)))\n" + "      (let ((r (fx< c 0)))\n" + "        r))))\n" + "(trait (RichOrd a) :super ((Eq a) (Show a))\n" + "  (rcmp ((x a) (y a)) -> int)\n" + "  (def rtag ((x a) (y a)) -> int\n" + "    (if (fx< (rcmp x y) 0) -1 (if (fx> (rcmp x y) 0) 1 0))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (let ((n (len xs)))\n" + "      (let ((m (len ys)))\n" + "        (fx- n m)))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" + "    (let ((a1 (step1 p1)))\n" + "      (let ((a2 (step2 a1)))\n" + "        (step3 a2)))))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n" + "    (let ((vx (Box-val x)))\n" + "      (let ((vy (Box-val y)))\n" + "        (cmp vx vy)))))\n" + "(def parse-num ((s str) (k num)) -> int\n" + "  (let ((n (int s)))\n" + "    (let ((m (+ n k)))\n" + "      (int m))))\n")
    return xaf_all_pass((
        lambda ok1, _c1, out1:
            (
                lambda ok2, chg2, out2:
                    (
                        lambda ok3, chg3, out3:
                            (
                                lambda okf1, _cf1, outf1:
                                    (
                                        lambda okf2, chgf2, outf2:
                                            (
                                                (print("  [PASS] t11-idempotent-twice-equals-once-all-constructs"), True)[-1]
                                                if (al_truthy(ok1) and
                                                    al_truthy(ok2) and
                                                    al_truthy(ok3) and
                                                    al_truthy(okf1) and
                                                    al_truthy(okf2) and
                                                    (not al_equal(out1, s_idemp_all)) and
                                                    (not al_truthy(chg2)) and
                                                    al_equal(out2, out1) and
                                                    (not al_truthy(chg3)) and
                                                    al_equal(out3, out1) and
                                                    (not al_truthy(chgf2)) and
                                                    al_equal(outf2, outf1))
                                                else (print(("[FAIL] t11-idempotent-twice-equals-once-all-constructs:\n" + out1 + "\n--\n" + out2)), None)[-1]
                                            )
                                    )(*(xaf_format_source(outf1, all_fold)))
                            )(*(xaf_format_source(s_idemp_all, all_fold)))
                    )(*(xaf_format_source(out2, all)))
            )(*(xaf_format_source(out1, all)))
    )(*(xaf_format_source(s_idemp_all, all))), (
        lambda pad:
            (
                lambda big_src:
                    (
                        lambda ok1, chg1, out1:
                            (
                                lambda ok2, chg2, out2:
                                    (
                                        lambda ok_sm, _cs, out_sm:
                                            (
                                                (print("  [PASS] t11-stream-mode-parity-all-constructs"), True)[-1]
                                                if (al_truthy(ok1) and
                                                    al_truthy(chg1) and
                                                    al_truthy(ok2) and
                                                    (not al_truthy(chg2)) and
                                                    al_truthy(ok_sm) and
                                                    al_equal(out1, (pad + out_sm)) and
                                                    al_equal(out2, out1))
                                                else (print(("[FAIL] t11-stream-mode-parity-all-constructs:\n" + out1)), None)[-1]
                                            )
                                    )(*(xaf_format_source(s_idemp_all, all)))
                            )(*(xaf_format_source(out1, all)))
                    )(*(xaf_format_source(big_src, all)))
            )((pad + s_idemp_all))
    )(xaf_st_repeat(60, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", None)))

# Wave T11 part 6: a macro call or a non-`def` form as an impl's first member stays a member rather than
# becoming a header item, and every parameterized impl cons shape is classified the same way on a reformat.
# !caps: (!io !fs !exec)
def xaf_st_t11_impl_members():
    all = [True, True, True, True, None, None]
    return xaf_all_pass((
        lambda s_in, s_out:
            (
                lambda ok1, chg1, out1:
                    (
                        lambda ok2, chg2, out2:
                            (
                                (print("  [PASS] t11-concrete-impl-macro-first-member-stays-member"), True)[-1]
                                if (al_truthy(ok1) and
                                    al_truthy(chg1) and
                                    al_equal(out1, s_out) and
                                    al_truthy(ok2) and
                                    (not al_truthy(chg2)) and
                                    al_equal(out2, out1))
                                else (print(("[FAIL] t11-concrete-impl-macro-first-member-stays-member:\n" + out1)), None)[-1]
                            )
                    )(*(xaf_format_source(out1, all)))
            )(*(xaf_format_source(s_in, all)))
    )(("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n" + "(impl (Ord i64)\n" + "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n" + "  (def lt ((x i64) (y i64)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n"), ("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n" + "(impl (Ord i64)\n" + "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n" + "  (def lt ((x i64) (y i64)) -> bool\n" + "    (let* ((c (cmp x y))\n" + "           (r (fx< c 0)))\n" + "      r)))\n")), (
        lambda s_in, s_out:
            (
                lambda ok1, chg1, out1:
                    (
                        lambda ok2, chg2, out2:
                            (
                                (print("  [PASS] t11-concrete-impl-nondef-first-member-stays-member"), True)[-1]
                                if (al_truthy(ok1) and
                                    al_truthy(chg1) and
                                    al_equal(out1, s_out) and
                                    al_truthy(ok2) and
                                    (not al_truthy(chg2)) and
                                    al_equal(out2, out1))
                                else (print(("[FAIL] t11-concrete-impl-nondef-first-member-stays-member:\n" + out1)), None)[-1]
                            )
                    )(*(xaf_format_source(out1, all)))
            )(*(xaf_format_source(s_in, all)))
    )(("(impl (Ord Pt)\n" + "  (with-defaults (cmp eqv))\n" + "  (def lt ((x Pt) (y Pt)) -> bool (if (fx< (cmp x y) 0) t (if (fx> (cmp x y) 0) nil nil))))\n" + "(impl (Ord (Box i64))\n" + "  (note-impl \"box\")\n" + "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64 (let ((a (Box-val x))) (let ((b (Box-val y))) (fx- a b)))))\n"), ("(impl (Ord Pt)\n" + "  (with-defaults (cmp eqv))\n" + "  (def lt ((x Pt) (y Pt)) -> bool\n" + "    (cond\n" + "      ((fx< (cmp x y) 0) t)\n" + "      ((fx> (cmp x y) 0) nil)\n" + "      (t nil))))\n" + "(impl (Ord (Box i64))\n" + "  (note-impl \"box\")\n" + "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64\n" + "    (let* ((a (Box-val x))\n" + "           (b (Box-val y)))\n" + "      (fx- a b))))\n")), (
        lambda s_in, s_out:
            (
                lambda ok1, chg1, out1:
                    (
                        lambda ok2, chg2, out2:
                            (
                                (print("  [PASS] t11-param-impl-cons-shape-classified-and-idempotent"), True)[-1]
                                if (al_truthy(ok1) and
                                    al_truthy(chg1) and
                                    al_equal(out1, s_out) and
                                    al_truthy(ok2) and
                                    (not al_truthy(chg2)) and
                                    al_equal(out2, out1))
                                else (print(("[FAIL] t11-param-impl-cons-shape-classified-and-idempotent:\n" + out1)), None)[-1]
                            )
                    )(*(xaf_format_source(out1, all)))
            )(*(xaf_format_source(s_in, all)))
    )(("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (gen-eq t)\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (let ((n (len xs))) (let ((m (len ys))) (fx- n m)))))\n" + "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n" + "(impl ((a)) (Show (Box a))\n" + "  (def show ((x (Box a))) -> str (let ((s (to-str x))) (let ((r (wrap s))) r))))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"), ("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (gen-eq t)\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (let* ((n (len xs))\n" + "           (m (len ys)))\n" + "      (fx- n m))))\n" + "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" + "    (->> p1\n" + "      f1\n" + "      f2\n" + "      f3)))\n" + "(impl ((a)) (Show (Box a))\n" + "  (def show ((x (Box a))) -> str\n" + "    (let* ((s (to-str x))\n" + "           (r (wrap s)))\n" + "      r)))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str\n" + "    (let* ((s (to-str t))\n" + "           (r (wrap s)))\n" + "      r)))\n")))

# Master `--self-test` suite exercising flattening, comment preservation, reader parity, atomic writes, folding, and discovery.
# !caps: (!io !fs !exec !try)
def xaf_run_self_test():
    all = [True, True, True, True, None, None]
    ok = xaf_all_pass(xaf_st_case("nested-let-to-letstar", "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n", all), xaf_st_case("buf-chain-to-thread", "(def emit (acc)\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      (xa-rt-epi-onto buf))))\n", "(def emit (acc)\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    (xa-op2 \"and-ri\" 1 31)\n    xa-rt-epi-onto))\n", all), xaf_st_case("linear-renamed-chain-to-thread", "(def emit2 (mod)\n  (let ((m1 (xa-cmod-emit (list 1 11 0) mod)))\n    (let ((m2 (xa-cmod-emit (list 2 10 4 0) m1)))\n      (xa-cmod-emit (list 3 4 0 2) m2))))\n", "(def emit2 (mod)\n  (->> mod\n    (xa-cmod-emit (list 1 11 0))\n    (xa-cmod-emit (list 2 10 4 0))\n    (xa-cmod-emit (list 3 4 0 2))))\n", all), xaf_st_case("preserve-comments-in-thread", "(def emitc (acc)\n  ;; start\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    ;; middle\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      ;; end\n      (xa-op1 \"jmp\" \"done\" buf))))\n", "(def emitc (acc)\n  ;; start\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    ;; middle\n    (xa-op2 \"and-ri\" 1 31)\n    ;; end\n    (xa-op1 \"jmp\" \"done\")))\n", all), xaf_st_case("elseif-to-cond", "(def g (x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      30)))\n", "(def g (x)\n  (cond\n    ((= x 1) 10)\n    ((= x 2) 20)\n    (t 30)))\n", all), xaf_st_case("then-guard-to-and", "(def h (a b)\n  (if a\n    (if b\n      42\n      nil)\n    nil))\n", "(def h (a b)\n  (if (and a b)\n    42\n    nil))\n", all), xaf_st_unchanged("no-corrupt-par-let-shadow", "(def s (a)\n  (let ((a 1) (b a))\n    (let ((c (+ a b)))\n      c)))\n", all), xaf_st_unchanged("no-cond-when-t-shadowed", "(def st (t x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      t)))\n", all), xaf_st_case("no-thread-when-double-use", "(def dbl (acc)\n  (let ((b (f acc)))\n    (let ((b (g b b)))\n      (h b))))\n", "(def dbl (acc)\n  (let* ((b (f acc))\n         (b (g b b)))\n    (h b)))\n", all), xaf_st_unchanged("skip-quoted-code", "(def q ()\n  '(let ((a 1)) (let ((b 2)) (if a (if b 1 2) 3))))\n", all), xaf_st_case("no-peel-impure-init-order", "(def ord (a)\n  (let ((b (f (err1 a) (err2 a))))\n    (let ((b (g b)))\n      (h b))))\n", "(def ord (a)\n  (->> (f (err1 a) (err2 a))\n    g\n    h))\n", all), xaf_st_case("nested-call-unwrap-in-thread", "(def nest (acc)\n  (let ((buf (xa-rt-data-q \"a\" 0 acc)))\n    (let ((buf (xa-rt-data-q \"c\" 0 (xa-rt-data-q \"b\" 0 buf))))\n      (xa-rt-data-q \"d\" 0 buf))))\n", "(def nest (acc)\n  (->> acc\n    (xa-rt-data-q \"a\" 0)\n    (xa-rt-data-q \"b\" 0)\n    (xa-rt-data-q \"c\" 0)\n    (xa-rt-data-q \"d\" 0)))\n", all), xaf_st_case("flatten-nested-and-or", "(def ao (a b c d)\n  (and a (and b (or c (or d nil)))))\n", "(def ao (a b c d)\n  (and a b (or c d nil)))\n", all), xaf_st_unchanged("no-splice-empty-and", "(def ea (a)\n  (and a (and)))\n", all), xaf_st_unchanged("quote-delim-after-atom", "(def q2 (a)\n  (list a'(if c1 (if c2 1 2) 3)))\n", all), xaf_st_cmt_ok("head-item-comment-preserved", "(def ; head-cmt\n  f (x)\n  (let ((a x))\n    (let ((b a))\n      b)))\n", all), xaf_st_cmt_ok("elseif-els-eol-and-trail-order", "(def f (x)\n  (if (= x 1)\n    10 ; thn1\n    (if (= x 2)\n      20\n      30 ; inner-els\n      ; inner-trail\n      ) ; els-eol\n    ; outer-trail\n    ))\n", all), xaf_st_cmt_ok("let-bnds-eol-and-trail-order", "(def f (x)\n  (let ((a x)) ; outer-bnds-eol\n    (let ((b a)) ; inner-bnds-eol\n      (+ a b)\n      ; inner-trail\n      )\n    ; outer-trail\n    ))\n", all), xaf_st_cmt_ok("thread-bnds-eol-and-trail-preserved", "(def f (acc)\n  (let ((buf (g1 acc))) ; b1-eol\n    (let ((buf (g2 buf))) ; b2-eol\n      (g3 buf)\n      ; t-inner\n      )\n    ; t-outer\n    ))\n", all), xaf_st_cmt_ok("if-and-andor-comments-preserved", "(def f (a b c)\n  (list\n    (if a ; tst1-eol\n      (if b ; tst2-eol\n        42\n        nil)\n      nil)\n    (and a (and ; spliced-hd\n      b c ; inner-trail\n      ) ; outer-trail\n      )))\n", all), xaf_all_pass(xaf_st_cmt_ok("nested-quote-comment", "(def nq ()\n  ' ; q1\n  'a)\n", all), xaf_st_parse_err("reject-dotted-vec", "(def dv () #(1 . 2))\n", all)), xaf_st_cmt_ok("cond-test-leading-comment", "(def f (x)\n  (if\n    ;; tst-lead\n    (= x 1)\n    10\n    (if (= x 2) 20 30)))\n", all), xaf_st_unchanged("skip-const-vec-literal", "(def main ()\n  #((let ((a 1)) (let ((b 2)) (+ a b))) (if a 1 (if b 2 3))))\n", all), xaf_st_case("preserve-contracts-no-cond", "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let ((a x))\n    (let ((b a))\n      b)))\n", "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let* ((a x)\n         (b a))\n    b))\n", all), xaf_st_case("no-peel-unique-producer", "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (let* ((a (consume (vec 1 2 3)))\n         (b (g a)))\n    (h b)))\n", "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (->> (consume (vec 1 2 3))\n    g\n    h))\n", all), xaf_st_case("no-peel-unique-param", "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (let* ((a (consume v))\n         (b (g a)))\n    (h b)))\n", "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (->> (consume v)\n    g\n    h))\n", all), xaf_st_case("no-thread-when-shadowed", "(def f ((->> i64) (x i64)) -> i64\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (- b 3))))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n", "(def f ((->> i64) (x i64)) -> i64\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (- b 3)))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n", all), xaf_st_unchanged("no-letstar-when-shadowed", "(def f (let* x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n", all), xaf_st_unchanged("no-cond-and-thread-in-match-shadow", "(def g (x a b y)\n  (list\n    (match x\n      ((Mk cond) (if a 1 (if b 2 3))))\n    (match x\n      ((Mk and) (if a (if b 1 nil) nil)))\n    (match x\n      ((Mk ->>) (let* ((p (g1 y)) (q (g2 p))) (g3 q))))))\n", all), xaf_st_case("preserve-quasiquote-unquote-splice", "(def qq (x xs)\n  (let ((a x))\n    (let ((b `(1 ,a ,@xs)))\n      b)))\n", "(def qq (x xs)\n  (let* ((a x)\n         (b `(1 ,a ,@xs)))\n    b))\n", all), xaf_st_unchanged("preserve-defmacro-and-calls", "(defmacro my-let-ok (bnds &rest body)\n  `(let ((r# ,(car bnds))) (if r# (progn ,@body) nil)))\n(def f (x)\n  (my-let-ok (x) (let ((a 1)) (let ((b 2)) (+ a b)))))\n", all), xaf_st_unchanged("no-thread-user-macro-call", "(defmacro mstep (x) `(+ ,x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mstep b)))\n    (g2 b)))\n", all), xaf_st_unchanged("no-thread-mod-qualified-and-aliased-macro", "(module mm (export mstep) (defmacro mstep (x) `(+ ,x 1)))\n(import mm :as a)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mm/mstep b)))\n    (g2 b)))\n(def g (acc)\n  (let* ((b (g1 acc))\n         (b (a/mstep b)))\n    (g2 b)))\n", all), xaf_st_unchanged("no-thread-external-import-call", "(import extmod)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (extmod/mstep b)))\n    (g2 b)))\n", all), xaf_st_case("mod-private-macro-does-not-leak", "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (step b)))\n    (g2 b)))\n", "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (->> acc\n    g1\n    step\n    g2))\n", all), xaf_st_case("bar-symbols-with-delimiters-kept-verbatim", "(def f (x)\n  (let ((a |x ; y|))\n    (let ((b (g |)| |\"| a)))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a |x ; y|)\n         (b (g |)| |\"| a)))\n    (+ a b)))\n", all), xaf_st_case("bar-symbol-mentions-its-plain-name", "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n", "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n", all), xaf_st_case("multiline-bar-symbol-never-reindented", "(def f (x)\n  (let ((a |p;\n  q|))\n    (let ((b a))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a |p;\n  q|)\n         (b a))\n    (+ a b)))\n", all), (
        (
            (
                xaf_st_parse_err("reject-dotted-vec-after-bar", "(def f () #(|a| . 2))\n", all)
                if al_truthy(xaf_st_parse_err("reject-unterminated-bar", "(def f () |abc)\n", all))
                else None
            )
            if al_truthy((
                lambda s:
                    (
                        lambda ok:
                            (True if al_truthy(ok) else (print("[FAIL] comment scanner token boundaries"), None)[-1])
                    )(al_equal(xaf_collect_cmts_loop(s, 0, al_len(s), None), ["; first", "; second", "; third"]))
            )(" \t\r\npre|mid ; first  \r\n|escaped\\|;inside| ; second\n\"escaped\\\";inside\nnext\" ; third\n"))
            else None
        )
        if al_truthy(xaf_st_cmt_ok("comment-after-bar-with-quote", "(def f (x)\n  (list |a\"b| x)) ; real\n", all))
        else None
    ), (
        xaf_st_cmt_ok("comment-between-dot-and-tail", "(def f () '(a . ; c\n b))\n", all)
        if al_truthy(xaf_st_case("dot-is-ordinary-unless-penultimate-in-list", "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n", "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n", all))
        else None
    ), (
        lambda ok:
            (print((("  [PASS] " if al_truthy(ok) else "[FAIL] ") + "number-grammar-matches-reader")), ok)[-1]
    )((
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        al_bool((not al_truthy(xaf_atom_is_num_p("+5")))) and
                                        (
                                            al_bool((not al_truthy(xaf_atom_is_num_p("1.")))) and
                                            (
                                                al_bool((not al_truthy(xaf_atom_is_num_p(".5")))) and
                                                (
                                                    al_bool((not al_truthy(xaf_atom_is_num_p("1abc")))) and
                                                    (
                                                        al_bool((not al_truthy(xaf_atom_is_num_p("-")))) and
                                                        (
                                                            al_bool((not al_truthy(xaf_atom_is_num_p("1e")))) and
                                                            (
                                                                al_bool((not al_truthy(xaf_atom_is_num_p("1.2.3")))) and
                                                                (
                                                                    al_bool((not al_truthy(xaf_atom_is_num_p("0x1f")))) and
                                                                    al_bool((not al_truthy(xaf_atom_is_num_p("1e+"))))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                    if al_truthy(xaf_atom_is_num_p("5"))
                                    else None
                                )
                                if al_truthy(xaf_atom_is_num_p("-5"))
                                else None
                            )
                            if al_truthy(xaf_atom_is_num_p("2E-3"))
                            else None
                        )
                        if al_truthy(xaf_atom_is_num_p("1e5"))
                        else None
                    )
                    if al_truthy(xaf_atom_is_num_p("-0.0"))
                    else None
                )
                if al_truthy(xaf_atom_is_num_p("+1.5"))
                else None
            )
            if al_truthy(xaf_atom_is_num_p("1.5"))
            else None
        )), (
        lambda ok:
            (print((("  [PASS] " if al_truthy(ok) else "[FAIL] ") + "bar-symbol-keys")), ok)[-1]
    )((
            al_equal(xaf_bar_low("|X|"), "x") and
            (
                al_equal(xaf_bar_low("|nil|"), "|nil") and
                (
                    al_equal(xaf_bar_low("|T|"), "t") and
                    (
                        al_equal(xaf_bar_low("|12|"), "|12") and
                        (
                            al_equal(xaf_bar_low("||"), "|") and
                            (
                                al_equal(xaf_bar_low("|.|"), "|.") and
                                (
                                    al_equal(xaf_bar_low("|\\|12|"), "||12") and
                                    (
                                        al_equal(xaf_bar_low("|\\|nil|"), "||nil") and
                                        (
                                            al_equal(xaf_bar_low("|\\|.|"), "||.") and
                                            (
                                                al_equal(xaf_bar_low("|\\||"), "||") and
                                                (
                                                    al_equal(xaf_bar_low("|\"foo\"|"), "|\"foo\"") and
                                                    (
                                                        al_equal(xaf_bar_low("|\\|\"foo\"|"), "||\"foo\"") and
                                                        (
                                                            al_equal(xaf_bar_low("|\"|"), "|\"") and
                                                            (al_equal(xaf_bar_low("|a\\|b|"), "a|b") and al_equal(xaf_bar_low("|a\\nb|"), "a\nb"))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )), xaf_st_case("no-thread-kw-macro-and-compiler-macros", "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n", "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n", all), (
        (
            xaf_st_case("no-capture-explicit-quasiquote-quote-unquote", "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n", all)
            if al_truthy(xaf_st_case("no-capture-nested-quasiquote-quote-unquote", "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n", all))
            else None
        )
        if al_truthy(xaf_st_case("no-capture-quasiquote-quote-unquote-let", "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n", all))
        else None
    ), (
        xaf_st_case("no-thread-nested-quasiquote-quote-unquote", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n", all)
        if al_truthy(xaf_st_case("no-thread-quasiquote-quote-unquote", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n", all))
        else None
    ), xaf_st_case("param-uniq-containers-no-thread", "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n", "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n", all), xaf_st_case("stdlib-helpers-and-macros-exports", "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n", "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n", all), (
        (
            (
                (
                    (
                        xaf_st_parse_err("reject-shebang-after-space-with-unclosed", " #!/bin/sh (\n(def f () 1)\n", all)
                        if al_truthy(xaf_st_case("no-promote-leading-nl-hashbang-atom-with-bar-bs", "\n#!a|b\\c ; note\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "|#!a\\|b\\\\c| ; note\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))
                        else None
                    )
                    if al_truthy(xaf_st_case("no-promote-leading-space-hashbang-atom", " #!/bin/sh\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "|#!/bin/sh|\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))
                    else None
                )
                if al_truthy(xaf_st_case("preserve-shebang-only-no-newline", "#!/usr/bin/env alien-run", "#!/usr/bin/env alien-run", all))
                else None
            )
            if al_truthy(xaf_st_case("preserve-shebang-blank-and-weird-chars", "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))
            else None
        )
        if al_truthy(xaf_st_case("preserve-shebang-line-on-rewrite", "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n", "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n", all))
        else None
    ), xaf_st_atomic_guards(), xaf_st_shebang_eof_stdout(), xaf_st_cli_discovery_modes(), xaf_run_fold_self_tests(), xaf_run_discover_self_tests(), xaf_run_audit_regression_tests(), xaf_run_wave2_typing_self_tests(), xaf_run_n08_n09_self_tests(), xaf_run_wave_t7_self_tests(), xaf_run_wave_t9a_self_tests(), xaf_run_wave_t9b_self_tests(), xaf_run_wave_t9c_self_tests(), xaf_run_wave_t11_self_tests())
    if al_truthy(ok):
        print("[PASS] alien-fmt self-test: 242/242 cases passed")
        return 0
    else:
        print("[FAIL] alien-fmt self-test failed")
        raise RuntimeError("alien-fmt self-test failed")

# Write formatted source bytes directly to stdout (fd 1) without appending an extraneous trailing newline.
# !caps: !io
def xaf_write_stdout(s: str):
    if al_num_eq(al_len(s), 0):
        return None
    else:
        return write_stdout(s)

# Check via shell test whether a path is a symlink or non-regular file so `-i` refuses to clobber it.
# !caps: !exec
def xaf_not_regular_p(path: str) -> bool:
    ex = sys_exec(
        ["/bin/sh", "-c", "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then exit 0; else exit 1; fi", "_", path],
        ""
    )
    return al_bool(al_num_eq(nth(0, ex), 0))

# POSIX shell prelude shared with alien/alien-run (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
# runs GNU `stat -c FMT` or the BSD `stat -f` translation, `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`),
# and `cp_mode` copies a mode (`chmod --reference`); the other helpers are unused here.
def xaf_sh_portable_fns() -> str:
    return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; "

# Return the POSIX shell script that safely writes via temp-file + chmod + atomic rename with symlink/hardlink/RO guards.
def xaf_atomic_script() -> str:
    return ("PATH=/usr/bin:/bin; " + xaf_sh_portable_fns() + "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then echo \"alien-fmt: refusing to overwrite symlink or non-regular file: $1\" >&2; exit 1; fi; if [ \"$(st %h -- \"$1\")\" != 1 ]; then echo \"alien-fmt: refusing to rewrite a file with multiple hard links (rename would break the link): $1\" >&2; exit 1; fi; case \"$(st %A -- \"$1\")\" in ??w*) ;; *) echo \"alien-fmt: refusing to overwrite a read-only file: $1\" >&2; exit 1;; esac; d=$(dirname -- \"$1\"); b=$(basename -- \"$1\"); t=$(mktemp -- \"$d/.${b}.fmt.XXXXXX\") || exit 1; cat > \"$t\" && cp_mode \"$1\" \"$t\" && mv_t \"$t\" \"$1\" || { rm -f -- \"$t\"; exit 1; }")

# Atomically replace a regular file in place with formatted output via `xaf-atomic-script`.
# !caps: (!fs !exec)
def xaf_write_atomic(path: str, out: str) -> bool:
    ex = sys_exec(["/bin/sh", "-c", xaf_atomic_script(), "_", path], out)
    rc = nth(0, ex)
    if al_num_eq(rc, 0):
        return True
    else:
        raise RuntimeError(("alien-fmt write error for " + path + ": " + xaf_trim_right(nth(2, ex))))

# Format, check, or atomically rewrite each CLI input file while enforcing comment preservation.
# !caps: (!io !fs !exec)
def xaf_process_files(files: XafStrList, in_place, check_only, flags: list[Any], changed_cnt: int) -> int:
    if (files is None):
        if (al_truthy(check_only) and (changed_cnt > 0)):
            raise RuntimeError(("alien-fmt --check: " + str(changed_cnt) + " file(s) need formatting"))
        else:
            return 0
    else:
        path = head(files)
        if (al_truthy(in_place) and al_truthy(xaf_not_regular_p(path))):
            raise RuntimeError(("alien-fmt: refusing to format symlink or non-regular file in place: " + path))
        else:
            src = read_file(path)
            ok, chg, out = xaf_format_source(src, flags)
            if (ok is None):
                raise RuntimeError(("alien-fmt parse error in " + path + ": " + chg))
            elif ((not al_eq(src, out)) and (not al_truthy(xaf_check_comments_preserved(src, out)))):
                raise RuntimeError(("alien-fmt internal error: comment drift in " + path))
            elif al_truthy(check_only):
                if al_truthy(chg):
                    print(("[DIFF] " + path))
                    return xaf_process_files(tail(files), in_place, check_only, flags, al_wrap((changed_cnt + 1)))
                else:
                    return xaf_process_files(tail(files), in_place, check_only, flags, changed_cnt)
            elif al_truthy(in_place):
                if al_truthy(chg):
                    xaf_write_atomic(path, out)
                    print(("[FMT] " + path + " (" + str(al_len(src)) + " -> " + str(al_len(out)) + " B)"))
                    return xaf_process_files(tail(files), in_place, check_only, flags, al_wrap((changed_cnt + 1)))
                else:
                    return xaf_process_files(tail(files), in_place, check_only, flags, changed_cnt)
            else:
                has_more = al_bool((not (tail(files) is None)))
                if (al_truthy(has_more) and (al_len(out) > 0) and (not al_num_eq(al_at(out, -1), 10))):
                    xaf_write_stdout((out + "\n"))
                else:
                    xaf_write_stdout(out)
                return xaf_process_files(tail(files), in_place, check_only, flags, changed_cnt)

# Collect all remaining arguments after `--` as literal file paths.
def xaf_parse_cli_files(args: XafStrList, files: XafStrList) -> XafStrList:
    if (args is None):
        return reverse(files)
    else:
        return xaf_parse_cli_files(tail(args), cons(head(args), files))

# Treat a following option as a missing discovery value, not as a prefix or number.
def xaf_disc_value_missing_p(args):
    if (tail(args) is None):
        return True
    else:
        next = head(tail(args))
        return (
            al_equal(next, "-i") or
            (
                al_equal(next, "-h") or
                (
                    al_bool((al_len(next) >= 2)) and
                    (al_bool(al_num_eq(al_at(next, 0), 45)) and al_bool(al_num_eq(al_at(next, 1), 45)))
                )
            )
        )

# Parse CLI flags (`-i`, `--check`, `--self-test`, `--no-*`, `--fold-*`, `--discover-*`) and file arguments.
# Slot 6 of dcfg records explicit tuning (slots 4/5 track higher-order vs standard discovery), independently of the tuning values or the discovery mode.
def xaf_parse_cli(args, in_place, check_only, self_test, flags, dcfg, files):
    if (args is None):
        return [in_place, check_only, self_test, flags, reverse(files), dcfg]
    else:
        a = head(args)
        if al_equal(a, "--"):
            return [in_place, check_only, self_test, flags, xaf_parse_cli_files(tail(args), files), dcfg]
        elif (al_equal(a, "-h") or al_equal(a, "--help")):
            return [sym("help"), None, None, flags, None, dcfg]
        elif (al_equal(a, "-i") or al_equal(a, "--in-place")):
            return xaf_parse_cli(tail(args), True, check_only, self_test, flags, dcfg, files)
        elif al_equal(a, "--check"):
            return xaf_parse_cli(tail(args), in_place, True, self_test, flags, dcfg, files)
        elif al_equal(a, "--self-test"):
            return xaf_parse_cli(tail(args), in_place, check_only, True, flags, dcfg, files)
        elif al_equal(a, "--no-letstar"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 0, None), dcfg, files)
        elif al_equal(a, "--no-thread"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 1, None), dcfg, files)
        elif al_equal(a, "--no-cond"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 2, None), dcfg, files)
        elif al_equal(a, "--no-and"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 3, None), dcfg, files)
        elif al_equal(a, "--fold-macros"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, map_put(flags, 4, True), dcfg, files)
        elif al_equal(a, "--fold-discovered"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, [None, None, None, None, True, True], dcfg, files)
        elif al_equal(a, "--discover-macros"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, flags, map_put(map_put(dcfg, 0, True), 5, True), files)
        elif al_equal(a, "--discover-higher-order"):
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, flags, map_put(map_put(dcfg, 0, True), 4, True), files)
        elif al_equal(a, "--discover-prefix"):
            if al_truthy(xaf_disc_value_missing_p(args)):
                return [sym("usage-error"), "--discover-prefix requires an argument", None, flags, None, dcfg]
            else:
                pfx = head(tail(args))
                if (not al_truthy(xaf_disc_valid_prefix_p(pfx))):
                    return [sym("usage-error"), ("invalid --discover-prefix: " + pfx), None, flags, None, dcfg]
                else:
                    return xaf_parse_cli(tail(tail(args)), in_place, check_only, self_test, flags, map_put(map_put(dcfg, 1, pfx), 6, True), files)
        elif (al_equal(a, "--discover-min-gain") or al_equal(a, "--discover-max")):
            if al_truthy(xaf_disc_value_missing_p(args)):
                return [sym("usage-error"), (a + " requires an argument"), None, flags, None, dcfg]
            else:
                ok, v = xaf_disc_parse_nonneg_int(head(tail(args)))
                if (ok is None):
                    return [sym("usage-error"), ("invalid " + a + ": " + head(tail(args))), None, flags, None, dcfg]
                else:
                    slot = (2 if al_equal(a, "--discover-min-gain") else 3)
                    return xaf_parse_cli(tail(tail(args)), in_place, check_only, self_test, flags, map_put(map_put(dcfg, slot, v), 6, True), files)
        elif ((al_len(a) > 1) and al_num_eq(al_at(a, 0), 45)):
            return [sym("usage-error"), ("unknown option: " + a), None, flags, None, dcfg]
        else:
            return xaf_parse_cli(tail(args), in_place, check_only, self_test, flags, dcfg, cons(a, files))

# Return the one-line CLI usage summary for `alien-fmt`.
def xaf_usage_line() -> str:
    return "Usage: alien-fmt [--self-test | -i | --check | --discover-macros | --discover-higher-order] [--no-letstar] [--no-thread] [--no-cond] [--no-and] [--fold-macros | --fold-discovered] [--discover-prefix <pfx>] [--discover-min-gain <n>] [--discover-max <n>] [--] <file.aln ...>"

# Print full CLI help text describing formatting, folding, and discovery options.
# !caps: !io
def xaf_print_help() -> int:
    print(xaf_usage_line())
    print("  -i, --in-place   Rewrite files in place (atomic rename; refuses symlinks, non-regular files,")
    print("                   read-only files and files with more than one hard link)")
    print("  --check          Report files that need formatting; exit 1 if any")
    print("  --self-test      Run the built-in self-test")
    print("  --fold-macros    Fold repeated shapes into lib/macros.aln (Tier 1) and in-file macros (Tier 2) calls")
    print("  --fold-discovered  Fold the macros defined at the top of the input (see --discover-macros) back into the code")
    print("  --discover-macros / --discover-higher-order  Choose one; cannot combine with -i, --check, or formatting flags")
    print("  --discover-prefix <pfx>, --discover-min-gain <n>, --discover-max <n>  Tune macro discovery")
    print("  --help, -h       Show this help message")
    return 0

# Reports CLI usage errors without a Lisp backtrace.
# !caps: !io
def xaf_cli_error(msg: str) -> int:
    print_err(("alien-fmt: " + msg + " (try --help)"))
    return 2

# Parse argv using shared CLI defaults; discovery tracks explicit mode/tuning even when values equal defaults.
def xaf_cli_config(args):
    return xaf_parse_cli(args, None, None, None, [True, True, True, True, None, None], [None, "auto-mac-", 25, 15, None, None, None], None)

# Reject combinations that would silently ignore a requested CLI action or setting.
def xaf_cli_mode_error(in_place, check_only, self_test, flags, dcfg, files):
    formatting = (
        True
        if (not al_truthy(al_at(flags, 0)))
        else (
            True
            if (not al_truthy(al_at(flags, 1)))
            else (
                True
                if (not al_truthy(al_at(flags, 2)))
                else (True if (not al_truthy(al_at(flags, 3))) else al_at(flags, 4))
            )
        )
    )
    discovery = al_at(dcfg, 0)
    tuning = al_at(dcfg, 6)
    if (al_truthy(self_test) and
        (al_truthy(in_place) or
            al_truthy(check_only) or
            al_truthy(discovery) or
            al_truthy(tuning) or
            al_truthy(formatting) or
            (not (files is None)))):
        return "--self-test cannot be combined with formatting, discovery, or file arguments"
    elif (al_truthy(in_place) and al_truthy(check_only)):
        return "-i/--in-place and --check are mutually exclusive"
    elif (al_truthy(al_at(dcfg, 4)) and al_truthy(al_at(dcfg, 5))):
        return "--discover-macros and --discover-higher-order are mutually exclusive"
    elif (al_truthy(tuning) and (not al_truthy(discovery))):
        return "discovery tuning requires --discover-macros or --discover-higher-order"
    elif (al_truthy(discovery) and
        (al_truthy(in_place) or al_truthy(check_only) or al_truthy(formatting))):
        return "macro discovery cannot be combined with -i/--in-place, --check, or formatting flags"
    elif ((files is None) and
        (al_truthy(in_place) or al_truthy(check_only) or al_truthy(discovery) or al_truthy(formatting))):
        return "at least one input file is required"
    else:
        return None

# Check self-test conflicts at the parser boundary to avoid recursively invoking the self-test on failure.
def xaf_st_self_test_conflict_p(args):
    cfg = xaf_cli_config(cons("--self-test", args))
    return al_equal(xaf_cli_mode_error(al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 3), al_at(cfg, 5), al_at(cfg, 4)), "--self-test cannot be combined with formatting, discovery, or file arguments")

# Checks that discovery cannot mask a conflicting check, rewrite, fold, or self-test request.
# !caps: (!io !fs-ro !exec)
def xaf_st_cli_discovery_modes():
    self = sys_readlink("/proc/self/exe")
    r_check = sys_exec([self, "--check", "--discover-macros", "unused.aln"], "")
    r_write = sys_exec([self, "-i", "--discover-higher-order", "unused.aln"], "")
    r_fold = sys_exec([self, "--fold-discovered", "--discover-macros", "unused.aln"], "")
    r_both = sys_exec([self, "--discover-macros", "--discover-higher-order", "unused.aln"], "")
    r_reversed = sys_exec([self, "--discover-higher-order", "--discover-macros", "unused.aln"], "")
    r_tuning = sys_exec([self, "--discover-prefix", "foo", "unused.aln"], "")
    r_empty = sys_exec([self, "--check"], "")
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
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        al_bool(al_num_eq(nth(0, r_empty), 2)) and
                                                                        al_bool((string_find(nth(2, r_empty), "at least one input file is required", 0) >= 0))
                                                                    )
                                                                    if al_truthy(xaf_st_self_test_conflict_p(["--discover-min-gain", "25"]))
                                                                    else None
                                                                )
                                                                if al_truthy(xaf_st_self_test_conflict_p(["--discover-prefix", "foo"]))
                                                                else None
                                                            )
                                                            if al_truthy(xaf_st_self_test_conflict_p(["--no-letstar"]))
                                                            else None
                                                        )
                                                        if al_truthy(xaf_st_self_test_conflict_p(["--discover-macros"]))
                                                        else None
                                                    )
                                                    if (string_find(nth(2, r_tuning), "discovery tuning requires", 0) >= 0)
                                                    else None
                                                )
                                                if al_num_eq(nth(0, r_tuning), 2)
                                                else None
                                            )
                                            if al_equal(nth(2, r_reversed), nth(2, r_both))
                                            else None
                                        )
                                        if al_num_eq(nth(0, r_reversed), 2)
                                        else None
                                    )
                                    if (string_find(nth(2, r_both), "mutually exclusive", 0) >= 0)
                                    else None
                                )
                                if al_num_eq(nth(0, r_both), 2)
                                else None
                            )
                            if (string_find(nth(2, r_fold), "macro discovery cannot be combined", 0) >= 0)
                            else None
                        )
                        if al_num_eq(nth(0, r_fold), 2)
                        else None
                    )
                    if (string_find(nth(2, r_write), "macro discovery cannot be combined", 0) >= 0)
                    else None
                )
                if al_num_eq(nth(0, r_write), 2)
                else None
            )
            if (string_find(nth(2, r_check), "macro discovery cannot be combined", 0) >= 0)
            else None
        )
        if al_num_eq(nth(0, r_check), 2)
        else None
    )
    print((("  [PASS] " if al_truthy(ok) else "[FAIL] ") + "cli-discovery-modes-and-empty-check"))
    return ok

# Top-level `alien-fmt` CLI entrypoint dispatching help, self-test, macro discovery, and file formatting.
# !caps: (!io !fs !exec !try)
def xa_cli_main() -> int:
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    cfg = xaf_cli_config(args)
    in_place = al_at(cfg, 0)
    check_only = al_at(cfg, 1)
    self_test = al_at(cfg, 2)
    flags = al_at(cfg, 3)
    files = al_at(cfg, 4)
    dcfg = al_at(cfg, 5)
    if al_eq(in_place, sym("help")):
        return xaf_print_help()
    elif al_eq(in_place, sym("usage-error")):
        return xaf_cli_error(check_only)
    else:
        err = xaf_cli_mode_error(in_place, check_only, self_test, flags, dcfg, files)
        if al_truthy(err):
            return xaf_cli_error(err)
        elif al_truthy(self_test):
            return xaf_run_self_test()
        elif (files is None):
            print(xaf_usage_line())
            return 0
        elif al_truthy(al_at(dcfg, 0)):
            return xaf_discover_files(files, dcfg)
        else:
            return xaf_process_files(files, in_place, check_only, flags, 0)

