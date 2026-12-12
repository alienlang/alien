# [Alien pure view (python) | 161 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Derives a literal "(" without embedding raw unbalanced parens in Stage-0 source strings.
def xa_std_lparen():
    return string_ref("()", 0)

# Derives a literal ")" without embedding raw unbalanced parens in Stage-0 source strings.
def xa_std_rparen():
    return string_ref("()", 1)

# Merges adjacent string pairs in one pass for O(N log N) balanced-tree string concatenation.
def xa_std_join_pass(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (tail(xs) is None):
        return reverse(cons(head(xs), acc))
    else:
        m = (head(xs) + nth(1, xs))
        return xa_std_join_pass(tail(tail(xs)), cons(m, acc))

# Joins a list of string chunks in one linear O(N) pass via native string-join.
def xa_std_join_chunks(xs):
    return string_join(xs, "")

# Reverses an accumulated chunk list and joins it in one linear O(N) pass via native string-join.
def xa_std_join_rev(rxs):
    return string_join(reverse(rxs), "")

# Builds an indentation string in 8-space chunks then single spaces to minimize conses.
def xa_std_spaces_loop(n, acc):
    if (n <= 0):
        return xa_std_join_rev(acc)
    elif (n >= 8):
        return xa_std_spaces_loop((n - 8), cons("        ", acc))
    else:
        return xa_std_spaces_loop((n - 1), cons(" ", acc))

# Returns a string of n ASCII spaces for pretty-printer indentation.
def xa_std_spaces(n):
    return xa_std_spaces_loop(n, None)

# Tail-recursively counts list elements for pretty-printer arity dispatch.
def xa_std_list_len_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_std_list_len_loop(tail(xs), (acc + 1))

# Checks whether a value is nil-terminated so dotted pairs are formatted flat instead of as special forms.
def xa_std_proper_list_p(v):
    if (v is None):
        return True
    elif pairp(v):
        return xa_std_proper_list_p(tail(v))
    else:
        return None

# Maps backslash, quote, newline, tab, and CR byte codes to Lisp string escapes; passes others through.
def xa_std_esc_char(cc, ch):
    if al_equal(cc, 92):
        return "\\\\"
    elif al_equal(cc, 34):
        return "\\\""
    elif al_equal(cc, 10):
        return "\\n"
    elif al_equal(cc, 9):
        return "\\t"
    elif al_equal(cc, 13):
        return "\\r"
    else:
        return ch

# Scans ahead to the next byte needing string escaping so plain runs can be sliced verbatim.
def xa_std_esc_run(s, idx, lim):
    if (idx >= lim):
        return idx
    else:
        cc = al_at(s, idx)
        if (al_num_eq(cc, 92) or
            al_num_eq(cc, 34) or
            al_num_eq(cc, 10) or
            al_num_eq(cc, 9) or
            al_num_eq(cc, 13)):
            return idx
        else:
            return xa_std_esc_run(s, al_wrap((idx + 1)), lim)

# Alternates raw string slices with escaped characters and appends the closing quote at lim.
def xa_std_esc_loop(s, idx, lim, acc):
    e = xa_std_esc_run(s, idx, lim)
    acc2 = (cons(al_sub(s, idx, e), acc) if (e > idx) else acc)
    if (e >= lim):
        return xa_std_join_rev(cons("\"", acc2))
    else:
        return xa_std_esc_loop(s, al_wrap((e + 1)), lim, cons(xa_std_esc_char(al_at(s, e), None), acc2))

# Formats a string as a double-quoted, backslash-escaped Lisp literal.
def xa_std_escape_str(s):
    return xa_std_esc_loop(s, 0, al_len(s), ["\""])

# Recognizes 2-element (quote x) lists so the formatter prints them concisely as 'x.
def xa_std_is_quote_form(v):
    if (pairp(v) is None):
        return None
    else:
        hd = head(v)
        if (not al_equal(hd, sym("quote"))):
            return None
        else:
            tl = tail(v)
            if (pairp(tl) is None):
                return None
            else:
                return al_bool((tail(tl) is None))

# Splits a proper or improper list into (values reversed-elements final-tail) iteratively.
def xa_std_collect_list(cur, acc: list[Any]) -> tuple[list[Any], Any]:
    if pairp(cur):
        return xa_std_collect_list(tail(cur), cons(head(cur), acc))
    else:
        return (acc, cur)

# Pushes formatter jobs in print order; tag 2 emits a leading space before its datum.
def xa_std_push_rev_elems(relems, stk):
    if (relems is None):
        return stk
    else:
        itm = head(relems)
        nxt = tail(relems)
        if (nxt is None):
            return cons(cons(1, itm), stk)
        else:
            return xa_std_push_rev_elems(nxt, cons(cons(2, itm), stk))

# Formats a cons cell as 'x for quote forms or schedules its parenthesized/dotted elements on the worklist.
def xa_std_fmt_pair(item, stk, out, lp, rp):
    if al_truthy(xa_std_is_quote_form(item)):
        return xa_std_fmt_loop(cons(cons(1, nth(1, item)), stk), cons("'", out), lp, rp)
    else:
        relems, tail_2 = xa_std_collect_list(item, None)
        s1 = cons(cons(0, rp), stk)
        s2 = xa_std_fmt_pair_tail(tail_2, s1)
        s3 = xa_std_push_rev_elems(relems, s2)
        return xa_std_fmt_loop(s3, cons(lp, out), lp, rp)

# Pushes " . " and a non-nil dotted tail onto the formatter worklist before the closing paren.
def xa_std_fmt_pair_tail(tail_2, stk):
    if (tail_2 is None):
        return stk
    else:
        s1 = cons(cons(1, tail_2), stk)
        return cons(cons(0, " . "), s1)

# Iterative formatter worklist: raw text (0), datum (1), or space then datum (2).
# Unknown runtime handles use builtin format-sexp.
def xa_std_fmt_loop(stk, out, lp, rp):
    if (stk is None):
        return xa_std_join_rev(out)
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        item = tail(top)
        out1 = (cons(" ", out) if al_num_eq(tag, 2) else out)
        if al_num_eq(tag, 0):
            return xa_std_fmt_loop(rem, cons(item, out1), lp, rp)
        elif (item is None):
            return xa_std_fmt_loop(rem, cons("nil", out1), lp, rp)
        elif symbolp(item):
            return xa_std_fmt_loop(rem, cons(xa_std_sym_repr(str(item)), out1), lp, rp)
        elif numberp(item):
            return xa_std_fmt_loop(rem, cons(str(item), out1), lp, rp)
        elif stringp(item):
            return xa_std_fmt_loop(rem, cons(xa_std_escape_str(item), out1), lp, rp)
        elif pairp(item):
            return xa_std_fmt_pair(item, rem, out1, lp, rp)
        else:
            return xa_std_fmt_loop(rem, cons(format_sexp(item), out1), lp, rp)

# Tail-recursive single-line S-expression serializer safe on arbitrarily deep structures.
def xa_std_format_sexp(val):
    lp = xa_std_lparen()
    rp = xa_std_rparen()
    job = cons(1, val)
    return xa_std_fmt_loop([job], None, lp, rp)

# Pushes reversed subforms onto the pretty-printer stack with a shared column indent and separator.
def xa_std_push_pretty_rev(ritems, ind, sep, stk):
    if (ritems is None):
        return stk
    else:
        itm = head(ritems)
        __th_1 = stk
        __th_2 = cons([1, itm, ind], __th_1)
        __th_3 = cons([0, sep, 0], __th_2)
        return xa_std_push_pretty_rev(tail(ritems), ind, sep, __th_3)

# Joins single-line representations of a defun body with spaces to test whether it fits in 88 columns.
def xa_std_fmt_defun_flat(xs, acc):
    if (xs is None):
        return xa_std_join_rev(acc)
    else:
        s = xa_std_format_sexp(head(xs))
        nxt = tail(xs)
        if (nxt is None):
            return xa_std_join_rev(cons(s, acc))
        else:
            return xa_std_fmt_defun_flat(nxt, cons(" ", cons(s, acc)))

# Formats (defun ...) flat when within 88 columns, otherwise breaks body forms at ind + 2.
def xa_std_pr_defun(val, ind, stk, out, lp, rp):
    nm = xa_std_format_sexp(nth(1, val))
    ps = nth(2, val)
    body = tail(tail(tail(val)))
    pstr = xa_std_pr_params(ps, lp, rp)
    hdr = (lp + ("defun " + (nm + (" " + pstr))))
    bflat = xa_std_fmt_defun_flat(body, None)
    flat = (hdr + (" " + (bflat + rp)))
    totlen = (al_len(flat) + ind)
    if (totlen <= 88):
        return xa_std_pr_loop(stk, cons(flat, out), lp, rp)
    else:
        nind = (ind + 2)
        pad = ("\n" + xa_std_spaces(nind))
        s1 = cons([0, rp, 0], stk)
        s2 = xa_std_push_pretty_rev(reverse(body), nind, pad, s1)
        return xa_std_pr_loop(s2, cons(hdr, out), lp, rp)

# Formats a defun parameter list as () when empty instead of nil.
def xa_std_pr_params(ps, lp, rp):
    if (ps is None):
        return (lp + rp)
    else:
        return xa_std_format_sexp(ps)

# Multi-line layout for let aligning bindings at ind + 6 and body forms at ind + 2.
def xa_std_pr_let(val, ind, stk, out, lp, rp):
    bnds = nth(1, val)
    body = tail(tail(val))
    bindind = (ind + 6)
    bodyind = (ind + 2)
    bpad = ("\n" + xa_std_spaces(bindind))
    pad = ("\n" + xa_std_spaces(bodyind))
    s1 = cons([0, rp, 0], stk)
    s2 = xa_std_push_pretty_rev(reverse(body), bodyind, pad, s1)
    s3 = cons([0, rp, 0], s2)
    s4 = xa_std_push_pretty_rev(reverse(tail(bnds)), bindind, bpad, s3)
    s5 = cons([1, head(bnds), bindind], s4)
    open = (lp + ("let " + lp))
    return xa_std_pr_loop(s5, cons(open, out), lp, rp)

# Multi-line layout for if placing the test at ind + 4 and then/else branches at ind + 2.
def xa_std_pr_if(val, ind, stk, out, lp, rp):
    tst = nth(1, val)
    thn = nth(2, val)
    r3 = tail(tail(tail(val)))
    pad = ("\n" + xa_std_spaces((ind + 2)))
    s1 = cons([0, rp, 0], stk)
    s2 = xa_std_pr_if_alt(r3, (ind + 2), pad, s1)
    s3 = cons([1, thn, (ind + 2)], s2)
    s4 = cons([0, pad, 0], s3)
    s5 = cons([1, tst, (ind + 4)], s4)
    open = (lp + "if ")
    return xa_std_pr_loop(s5, cons(open, out), lp, rp)

# Pushes the optional else branch of an if form onto the pretty-printer worklist when present.
def xa_std_pr_if_alt(r3, ind, pad, stk):
    if (r3 is None):
        return stk
    else:
        s1 = cons([1, head(r3), ind], stk)
        return cons([0, pad, 0], s1)

# Generic multi-line layout placing each argument of a head form (progn/list/and/or/catch-return) at ind + 2.
def xa_std_pr_block(name, items, ind, stk, out, lp, rp):
    nind = (ind + 2)
    pad = ("\n" + xa_std_spaces(nind))
    s1 = cons([0, rp, 0], stk)
    s2 = xa_std_push_pretty_rev(reverse(items), nind, pad, s1)
    open = (lp + name)
    return xa_std_pr_loop(s2, cons(open, out), lp, rp)

# Multi-line layout for while keeping the condition inline at ind + 7 and indenting body forms at ind + 2.
def xa_std_pr_while(val, ind, stk, out, lp, rp):
    cond = nth(1, val)
    body = tail(tail(val))
    nind = (ind + 2)
    pad = ("\n" + xa_std_spaces(nind))
    s1 = cons([0, rp, 0], stk)
    s2 = xa_std_push_pretty_rev(reverse(body), nind, pad, s1)
    s3 = cons([1, cond, (ind + 7)], s2)
    open = (lp + "while ")
    return xa_std_pr_loop(s3, cons(open, out), lp, rp)

# Chooses between 88-column single-line output and form-specific multi-line layouts.
def xa_std_pr_dispatch(val, ind, stk, out, lp, rp):
    hd = head(val)
    n = xa_std_list_len_loop(val, 0)
    if (al_equal(hd, sym("defun")) and (n >= 4)):
        return xa_std_pr_defun(val, ind, stk, out, lp, rp)
    else:
        flat = xa_std_format_sexp(val)
        totlen = (al_len(flat) + ind)
        if (totlen <= 88):
            return xa_std_pr_loop(stk, cons(flat, out), lp, rp)
        elif (al_equal(hd, sym("let")) and (n >= 3) and pairp(nth(1, val))):
            return xa_std_pr_let(val, ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("if")) and al_equal(n, 3)):
            return xa_std_pr_if(val, ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("if")) and al_equal(n, 4)):
            return xa_std_pr_if(val, ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("list")) and (n >= 4)):
            return xa_std_pr_block("list", tail(val), ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("catch-return")) and (n >= 2)):
            return xa_std_pr_block("catch-return", tail(val), ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("while")) and (n >= 3)):
            return xa_std_pr_while(val, ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("progn")) and (n >= 2)):
            return xa_std_pr_block("progn", tail(val), ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("and")) and (n >= 3)):
            return xa_std_pr_block("and", tail(val), ind, stk, out, lp, rp)
        elif (al_equal(hd, sym("or")) and (n >= 3)):
            return xa_std_pr_block("or", tail(val), ind, stk, out, lp, rp)
        else:
            return xa_std_pr_loop(stk, cons(flat, out), lp, rp)

# Iterative worklist driver (tag 0 = raw text, tag 1 = form + indent) for 88-column pretty-printing.
def xa_std_pr_loop(stk, out, lp, rp):
    if (stk is None):
        return xa_std_join_rev(out)
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        val = nth(1, top)
        ind = nth(2, top)
        if al_equal(tag, 0):
            return xa_std_pr_loop(rem, cons(val, out), lp, rp)
        elif (pairp(val) is None):
            return xa_std_pr_loop(rem, cons(xa_std_format_sexp(val), out), lp, rp)
        elif (xa_std_proper_list_p(val) is None):
            return xa_std_pr_loop(rem, cons(xa_std_format_sexp(val), out), lp, rp)
        else:
            return xa_std_pr_dispatch(val, ind, rem, out, lp, rp)

# Pretty-prints top-level forms separated by blank lines with a single trailing newline.
def xa_std_format_prog_loop(forms, acc, lp, rp):
    if (forms is None):
        return xa_std_join_rev(cons("\n", acc))
    else:
        job = [1, head(forms), 0]
        fstr = xa_std_pr_loop([job], None, lp, rp)
        nxt = tail(forms)
        if (nxt is None):
            return xa_std_format_prog_loop(nxt, cons(fstr, acc), lp, rp)
        else:
            return xa_std_format_prog_loop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp)

# Formats a list of top-level forms into an 88-column program string, or "" when empty.
def xa_std_format_program(forms):
    if (forms is None):
        return ""
    else:
        lp = xa_std_lparen()
        rp = xa_std_rparen()
        return xa_std_format_prog_loop(forms, None, lp, rp)

# Recognizes ASCII whitespace bytes (space, LF, tab, CR) for the Lisp tokenizer.
def xa_std_is_ws(cc):
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 10)) or (al_bool(al_num_eq(cc, 9)) or al_bool(al_num_eq(cc, 13))))
    )

# Advances past contiguous ASCII whitespace in a tight 3-argument loop (Stage-0 compliant).
def xa_std_skip_ws(s: str, idx: int, n: int) -> int:
    if (idx >= n):
        return idx
    else:
        cc = al_at(s, idx)
        if (al_num_eq(cc, 32) or al_num_eq(cc, 10) or al_num_eq(cc, 9) or al_num_eq(cc, 13)):
            return xa_std_skip_ws(s, al_wrap((idx + 1)), n)
        else:
            return idx

# Recognizes whitespace and punctuation that terminate a bare atom. The mask marks bytes
# 9, 10, 13, 32, 34, 39, 40, 41, 44, 59; backtick (96) is outside fixnum-mask range.
def xa_std_is_delim(cc):
    return (
        (al_bool((cc < 60)) and al_bool((not al_num_eq(((576482214255011328 >> (cc & 63)) & 1), 0)))) or
        al_bool(al_num_eq(cc, 96))
    )

# Advances past a ';' line comment up to (without consuming) the terminating LF or EOF.
def xa_std_skip_comment(s, idx, n):
    end = string_find(s, "\n", idx)
    if (end < 0):
        return n
    else:
        return end

# Scans from after a bare atom's first byte to its delimiter or EOF, with inlined delimiter test.
def xa_std_scan_atom(s: str, idx: int, n: int) -> int:
    if (idx >= n):
        return idx
    else:
        cc = al_at(s, idx)
        if (cc > 96):
            return xa_std_scan_atom(s, al_wrap((idx + 1)), n)
        elif (cc >= 60):
            if al_num_eq(cc, 96):
                return idx
            else:
                return xa_std_scan_atom(s, al_wrap((idx + 1)), n)
        elif al_num_eq(((576482214255011328 >> (cc & 63)) & 1), 0):
            return xa_std_scan_atom(s, al_wrap((idx + 1)), n)
        else:
            return idx

# Decodes single-character escape codes (n, t, r, ", \), passing unrecognized escaped chars literally.
def xa_std_unesc(ch):
    if al_equal(ch, "n"):
        return "\n"
    elif al_equal(ch, "t"):
        return "\t"
    elif al_equal(ch, "r"):
        return "\r"
    elif al_equal(ch, "\""):
        return "\""
    elif al_equal(ch, "\\"):
        return "\\"
    else:
        return ch

# Scans a string or |symbol| body up to its closing delimiter or backslash without allocating slices.
def xa_std_scan_run(s, idx, n, term):
    if (idx >= n):
        return idx
    else:
        cc = al_at(s, idx)
        if (al_num_eq(cc, term) or al_num_eq(cc, 92)):
            return idx
        else:
            return xa_std_scan_run(s, al_wrap((idx + 1)), n, term)

# Scans a delimited string (34) or |symbol| (124) into (values next-idx text), or (values nil msg) if unterminated.
def xa_std_scan_str(s: str, idx: int, n: int, acc: list[Any], term: int) -> tuple[int | None, str]:
    e = xa_std_scan_run(s, idx, n, term)
    acc2 = (cons(al_sub(s, idx, e), acc) if (e > idx) else acc)
    if (al_wrap((e + 1)) >= n):
        if ((e < n) and al_num_eq(al_at(s, e), term)):
            return (al_wrap((e + 1)), xa_std_join_rev(acc2))
        else:
            return xa_std_unclosed_token(term)
    elif al_num_eq(al_at(s, e), term):
        return (al_wrap((e + 1)), xa_std_join_rev(acc2))
    else:
        return xa_std_scan_str(s, al_wrap((e + 2)), n, cons(xa_std_unesc(string_ref(s, al_wrap((e + 1)))), acc2), term)

# Consumes one backslash-escaped character; kept for bootstrap stdlib parity (xa-std-scan-str is self-tail-recursive).
def xa_std_scan_str_esc(s: str, idx: int, n: int, acc: list[Any], term: int) -> tuple[int | None, str]:
    return xa_std_scan_str(s, al_wrap((idx + 2)), n, cons(xa_std_unesc(string_ref(s, al_wrap((idx + 1)))), acc), term)

# Slices one delimited token with no temporary chunk list on the common unescaped path.
def xa_std_read_delimited(s: str, idx: int, n: int, term: int) -> tuple[int | None, str]:
    end = xa_std_scan_run(s, idx, n, term)
    if (end >= n):
        return xa_std_unclosed_token(term)
    elif al_num_eq(al_at(s, end), term):
        return (al_wrap((end + 1)), al_sub(s, idx, end))
    elif (al_wrap((end + 1)) >= n):
        return xa_std_unclosed_token(term)
    else:
        return xa_std_scan_str(s, al_wrap((end + 2)), n, cons(
            xa_std_unesc(string_ref(s, al_wrap((end + 1)))),
            ([al_sub(s, idx, end)] if (end > idx) else None)
        ), term)

# Reads one string token, preserving its case and bytes.
def xa_std_tok_str(s: str, idx: int, n: int) -> tuple[int | None, str]:
    return xa_std_read_delimited(s, idx, n, 34)

# Reads one bar symbol token; the caller interns the text after a successful read.
def xa_std_tok_bar(s: str, idx: int, n: int) -> tuple[int | None, str]:
    return xa_std_read_delimited(s, idx, n, 124)

# Advances from the start of a comment's body to EOF or the next line.
def xa_std_tok_comment(s: str, idx: int, n: int) -> int:
    end = xa_std_skip_comment(s, idx, n)
    if (end < n):
        return al_wrap((end + 1))
    else:
        return n

# Selects the same diagnostic at EOF whether or not the token contained escapes.
def xa_std_unclosed_token(term: int) -> tuple[int | None, str]:
    return (None, ("Unterminated string literal" if al_num_eq(term, 34) else "Unterminated |symbol|"))

# Checks the suffix for lexical errors, which take precedence over an earlier structural error.
# Kept under the tokenizer's name so an older compiler can bootstrap this stdlib.
def xa_std_tok_loop(s: str, idx: int, n: int, msg: str) -> tuple[str, Any]:
    if (idx >= n):
        return [sym("err"), msg]
    else:
        cc = al_at(s, idx)
        next = al_wrap((idx + 1))
        if al_num_eq(cc, 59):
            return xa_std_tok_loop(s, xa_std_skip_comment(s, next, n), n, msg)
        elif (al_num_eq(cc, 34) or al_num_eq(cc, 124)):
            nidx, sv = xa_std_read_delimited(s, next, n, cc)
            if (nidx is None):
                return [sym("err"), sv]
            else:
                return xa_std_tok_loop(s, nidx, n, msg)
        elif (al_num_eq(cc, 44) and (next < n) and al_num_eq(al_at(s, next), 64)):
            return xa_std_tok_loop(s, al_wrap((next + 1)), n, msg)
        elif al_truthy(xa_std_is_delim(cc)):
            return xa_std_tok_loop(s, next, n, msg)
        else:
            return xa_std_tok_loop(s, xa_std_scan_atom(s, next, n), n, msg)

# Checks that every byte in [idx, n) is an ASCII decimal digit '0'..'9'.
def xa_std_all_digits(s: str, idx: int, n: int) -> bool:
    if (idx >= n):
        return True
    else:
        cc = al_at(s, idx)
        if ((cc < 48) or (cc > 57)):
            return None
        else:
            return xa_std_all_digits(s, al_wrap((idx + 1)), n)

# Recognizes base-10 integer literals (optional leading '-' followed by one or more digits).
def xa_std_is_int_str(s: str) -> bool:
    n = al_len(s)
    return (
        xa_std_all_digits(s, (1 if ((n > 1) and al_num_eq(al_at(s, 0), 45)) else 0), n)
        if (n > 0)
        else None
    )

# ---- f64 literal syntax ----
# An atom token is an f64 literal iff it is  [+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?  with at least one of
# the fraction / the exponent present and nothing left over (1.5  -0.5  1e5  1.0e+22  2E-3).  "1." ".5" "1e" "e5"
# "1.2.3" "0x1f" "a.b" "1/2" stay symbols; inf / nan have no literal.  Value: xa-std-f64-parse (correctly rounded).
# Validates an optional [eE][+-]?DIGITS exponent suffix, returning -1 if malformed or i unchanged if absent.
def xa_std_fl_exp_end(s, i, n):
    if ((i < n) and (al_equal(al_at(s, i), 101) or al_equal(al_at(s, i), 69))):
        j = (
            (i + 2)
            if (((i + 1) < n) and (al_equal(al_at(s, (i + 1)), 45) or al_equal(al_at(s, (i + 1)), 43)))
            else (i + 1)
        )
        k = xa_std_f64_scan_digits(s, j, n)
        if al_equal(k, j):
            return -1
        else:
            return k
    else:
        return i

# Tests whether an atom matches the exact f64 literal grammar (digits with fraction and/or exponent).
def xa_std_fl_lit_p(s):
    n = al_len(s)
    c0 = (al_at(s, 0) if (n > 0) else 0)
    i1 = (1 if (al_equal(c0, 45) or al_equal(c0, 43)) else 0)
    e1 = xa_std_f64_scan_digits(s, i1, n)
    if al_equal(e1, i1):
        return None
    else:
        dot = (al_bool((e1 < n)) and al_equal(al_at(s, e1), 46))
        e2 = (xa_std_f64_scan_digits(s, (e1 + 1), n) if al_truthy(dot) else e1)
        if (al_truthy(dot) and al_equal(e2, (e1 + 1))):
            return None
        else:
            e3 = xa_std_fl_exp_end(s, e2, n)
            return ((dot if al_truthy(dot) else al_bool((e3 > e2))) if al_equal(e3, n) else None)

# Folds up to 18 ASCII decimal digits directly from s[idx..end) without slicing; returns -1 on any non-digit.
def xa_std_parse_fixnum(s: str, idx: int, end: int, acc: int) -> int:
    if (idx >= end):
        return acc
    else:
        d = al_wrap((al_at(s, idx) - 48))
        if ((d >= 0) and (d <= 9)):
            return xa_std_parse_fixnum(s, al_wrap((idx + 1)), end, al_wrap((al_wrap((acc * 10)) + d)))
        else:
            return -1

# Converts an atom span with zero heap allocation for t, nil, +, -, and <=18-digit fixnums.
def xa_std_parse_atom(s, idx, end, cc):
    n = al_wrap((end - idx))
    if ((cc >= 48) and (cc <= 57)):
        if al_num_eq(n, 1):
            return al_wrap((cc - 48))
        elif (n <= 18):
            v = xa_std_parse_fixnum(s, al_wrap((idx + 1)), end, al_wrap((cc - 48)))
            if (v >= 0):
                return v
            else:
                text = al_sub(s, idx, end)
                if al_truthy(xa_std_fl_lit_p(text)):
                    return xa_std_f64_parse(text)
                else:
                    return string_to_symbol(text)
        else:
            text = al_sub(s, idx, end)
            if al_truthy(xa_std_is_int_str(text)):
                return al_int(text)
            elif al_truthy(xa_std_fl_lit_p(text)):
                return xa_std_f64_parse(text)
            else:
                return string_to_symbol(text)
    elif al_num_eq(cc, 45):
        if al_num_eq(n, 1):
            return sym("-")
        elif (n <= 19):
            v = xa_std_parse_fixnum(s, al_wrap((idx + 1)), end, 0)
            if (v >= 0):
                return al_wrap((0 - v))
            else:
                text = al_sub(s, idx, end)
                if al_truthy(xa_std_fl_lit_p(text)):
                    return xa_std_f64_parse(text)
                else:
                    return string_to_symbol(text)
        else:
            text = al_sub(s, idx, end)
            if al_truthy(xa_std_is_int_str(text)):
                return al_int(text)
            elif al_truthy(xa_std_fl_lit_p(text)):
                return xa_std_f64_parse(text)
            else:
                return string_to_symbol(text)
    elif (al_num_eq(n, 1) and (al_num_eq(cc, 116) or al_num_eq(cc, 84))):
        return True
    elif (al_num_eq(n, 3) and
        (al_num_eq(cc, 110) or al_num_eq(cc, 78)) and
        al_truthy((
            lambda c1, c2:
                (
                    (al_bool(al_num_eq(c1, 105)) or al_bool(al_num_eq(c1, 73))) and
                    (al_bool(al_num_eq(c2, 108)) or al_bool(al_num_eq(c2, 76)))
                )
        )(al_at(s, al_wrap((idx + 1))), al_at(s, al_wrap((idx + 2)))))):
        return None
    elif al_num_eq(cc, 43):
        if al_num_eq(n, 1):
            return sym("+")
        else:
            text = al_sub(s, idx, end)
            if al_truthy(xa_std_fl_lit_p(text)):
                return xa_std_f64_parse(text)
            else:
                return string_to_symbol(text)
    elif (al_num_eq(n, 1) and al_num_eq(cc, 46)):
        return xa_std_dot_marker()
    else:
        return string_to_symbol(al_sub(s, idx, end))

# Wraps a datum in accumulated reader-prefix symbols (quote/quasiquote/unquote*) from innermost out.
def xa_std_wrap_quotes(val, pfxs):
    if (pfxs is None):
        return val
    else:
        return xa_std_wrap_quotes([head(pfxs), val], tail(pfxs))

# A bare unescaped "." token is read as the dotted-pair marker: an f64 NaN, a value no other token can produce (there is
# no NaN literal). Where it is not the penultimate item of a list it turns back into the symbol '.; the quoted token
# |.| and (quote .) are ordinary symbols and never mark a dot.
def xa_std_dot_marker():
    return al_div(float(f64(0)), float(f64(0)))

# Identifies the NaN dotted-pair sentinel via x != x (unique because NaN has no reader literal).
def xa_std_dot_p(x):
    if f64p(x):
        return al_bool((not al_num_eq(x, x)))
    else:
        return None

# Restores a dotted-pair sentinel to the ordinary symbol '. when not acting as a cons separator.
def xa_std_undot(x):
    if al_truthy(xa_std_dot_p(x)):
        return sym(".")
    else:
        return x

# Reverses accumulated frame elements into forward order while turning any stray dot sentinels into '.
def xa_std_fix_dots(ritems, acc):
    if (ritems is None):
        return acc
    else:
        return xa_std_fix_dots(tail(ritems), cons(xa_std_undot(head(ritems)), acc))

# Folds reversed head items onto an explicit dotted tail while normalizing any stray dot sentinels.
def xa_std_build_list_rev(ritems, acc):
    if (ritems is None):
        return acc
    else:
        return xa_std_build_list_rev(tail(ritems), cons(xa_std_undot(head(ritems)), acc))

# Checks whether a reversed frame has >= 3 items with a bare dot sentinel in penultimate position.
def xa_std_dot_penult_p(ritems):
    return (
        (
            (xa_std_dot_p(nth(1, ritems)) if pairp(tail(tail(ritems))) else None)
            if pairp(tail(ritems))
            else None
        )
        if pairp(ritems)
        else None
    )

# Closes a (...) frame into a dotted pair list when penultimate is a bare dot, else a proper list.
def xa_std_close_list(ritems):
    if al_truthy(xa_std_dot_penult_p(ritems)):
        return xa_std_build_list_rev(tail(tail(ritems)), xa_std_undot(head(ritems)))
    else:
        return xa_std_fix_dots(ritems, None)

# Closes a vector after the caller has rejected dotted-pair syntax.
def xa_std_close_vec(items: list[Any]):
    return vec(*(xa_std_fix_dots(items, None)))

# Constructs the active frame's value: dot-free frames use native reverse directly without scanning for sentinels.
def xa_std_close_frame(kind: int, items: list[Any]):
    if al_num_eq(kind, 1):
        return reverse(items)
    elif al_num_eq(kind, 2):
        return vec(*reverse(items))
    elif al_num_eq(kind, 5):
        return xa_std_close_list(items)
    else:
        return xa_std_close_vec(items)

# Finalizes the top-level frame or reports an unmatched opening delimiter or prefix.
def xa_std_parse_end(items, pfx, parents) -> tuple[str, Any]:
    if ((not (parents is None)) or (not (pfx is None))):
        return [sym("err"), "Unclosed '(' or '#(' or dangling quote"]
    else:
        return [sym("ok"), xa_std_fix_dots(items, None)]

# Wraps pending prefixes and adds a non-dot value to the current frame (kept for bootstrap stdlib parity).
def xa_std_attach(val, s: str, idx: int, n: int, items, pfx, kind: int, parents) -> tuple[str, Any]:
    v = (val if (pfx is None) else xa_std_wrap_quotes(val, pfx))
    return xa_std_parse_loop(s, idx, n, cons(v, items), None, kind, parents)

# Closes the active frame (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
def xa_std_parse_rparen(s: str, idx: int, n: int, items, pfx, kind: int, parents) -> tuple[str, Any]:
    if (parents is None):
        return xa_std_tok_loop(s, idx, n, "Unexpected ')'")
    elif (not (pfx is None)):
        return xa_std_tok_loop(s, idx, n, "Dangling quote before ')'")
    elif (al_num_eq(kind, 6) and al_truthy(xa_std_dot_penult_p(items))):
        return xa_std_tok_loop(s, idx, n, "Dotted pair syntax not allowed inside vector literal")
    else:
        val = xa_std_close_frame(kind, items)
        parent = head(parents)
        head_2 = head(parent)
        ppfx = tail(parent)
        v = (val if (ppfx is None) else xa_std_wrap_quotes(val, ppfx))
        return xa_std_parse_loop(s, idx, n, cons(v, tail(head_2)), None, head(head_2), tail(parents))

# Reads an escaped string or symbol (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack).
def xa_std_parse_delimited(s: str, idx: int, n: int, items, pfx, kind: int, parents, cc: int) -> tuple[str, Any]:
    nidx, sv = xa_std_read_delimited(s, idx, n, cc)
    if (nidx is None):
        return [sym("err"), sv]
    else:
        val = (string_to_symbol(sv) if al_num_eq(cc, 124) else sv)
        v = (val if (pfx is None) else xa_std_wrap_quotes(val, pfx))
        return xa_std_parse_loop(s, nidx, n, cons(v, items), None, kind, parents)

# Reads directly into reversed frame elements; bit 2 of kind marks frames containing a bare '.' sentinel.
# Strictly self-tail-recursive so Wasm32 `--wasm-no-tail-call` parses arbitrarily large inputs in O(1) stack.
def xa_std_parse_loop(s: str, idx: int, n: int, items, pfx, kind: int, parents) -> tuple[str, Any]:
    idx_2 = xa_std_skip_ws(s, idx, n)
    if (idx_2 >= n):
        if ((parents is None) and (pfx is None) and al_num_eq(kind, 0)):
            return [sym("ok"), reverse(items)]
        else:
            return xa_std_parse_end(items, pfx, parents)
    else:
        cc = al_at(s, idx_2)
        next = al_wrap((idx_2 + 1))
        if al_num_eq(cc, 40):
            return xa_std_parse_loop(s, next, n, None, None, 1, cons(cons(cons(kind, items), pfx), parents))
        elif al_num_eq(cc, 41):
            if (parents is None):
                return xa_std_tok_loop(s, next, n, "Unexpected ')'")
            elif (not (pfx is None)):
                return xa_std_tok_loop(s, next, n, "Dangling quote before ')'")
            elif (al_num_eq(kind, 6) and al_truthy(xa_std_dot_penult_p(items))):
                return xa_std_tok_loop(s, next, n, "Dotted pair syntax not allowed inside vector literal")
            else:
                val = xa_std_close_frame(kind, items)
                parent = head(parents)
                head_2 = head(parent)
                ppfx = tail(parent)
                v = (val if (ppfx is None) else xa_std_wrap_quotes(val, ppfx))
                return xa_std_parse_loop(s, next, n, cons(v, tail(head_2)), None, head(head_2), tail(parents))
        elif al_num_eq(cc, 59):
            return xa_std_parse_loop(s, xa_std_skip_comment(s, next, n), n, items, pfx, kind, parents)
        elif (al_num_eq(cc, 35) and (next < n) and al_num_eq(al_at(s, next), 40)):
            return xa_std_parse_loop(s, al_wrap((next + 1)), n, None, None, 2, cons(cons(cons(kind, items), pfx), parents))
        elif al_num_eq(cc, 39):
            return xa_std_parse_loop(s, next, n, items, cons(sym("quote"), pfx), kind, parents)
        elif al_num_eq(cc, 96):
            return xa_std_parse_loop(s, next, n, items, cons(sym("quasiquote"), pfx), kind, parents)
        elif al_num_eq(cc, 44):
            if ((next < n) and al_num_eq(al_at(s, next), 64)):
                return xa_std_parse_loop(s, al_wrap((next + 1)), n, items, cons(sym("unquote-splicing"), pfx), kind, parents)
            else:
                return xa_std_parse_loop(s, next, n, items, cons(sym("unquote"), pfx), kind, parents)
        elif (al_num_eq(cc, 34) or al_num_eq(cc, 124)):
            nidx, sv = xa_std_read_delimited(s, next, n, cc)
            if (nidx is None):
                return [sym("err"), sv]
            else:
                val = (string_to_symbol(sv) if al_num_eq(cc, 124) else sv)
                v = (val if (pfx is None) else xa_std_wrap_quotes(val, pfx))
                return xa_std_parse_loop(s, nidx, n, cons(v, items), None, kind, parents)
        else:
            end = xa_std_scan_atom(s, next, n)
            if (al_num_eq(end, next) and al_num_eq(cc, 46)):
                if (pfx is None):
                    return xa_std_parse_loop(s, end, n, cons(xa_std_dot_marker(), items), None, (kind | 4), parents)
                else:
                    return xa_std_parse_loop(s, end, n, cons(xa_std_wrap_quotes(sym("."), pfx), items), None, kind, parents)
            else:
                val = xa_std_parse_atom(s, idx_2, end, cc)
                v = (val if (pfx is None) else xa_std_wrap_quotes(val, pfx))
                return xa_std_parse_loop(s, end, n, cons(v, items), None, kind, parents)

# Pure shared reader core, skipping a line-0 shebang and returning #(ok forms) or #(err msg).
def xa_std_parse_lisp_try(src) -> tuple[str, Any]:
    n = al_len(src)
    start = (xa_std_tok_comment(src, 2, n) if ((n >= 2) and al_truthy(string_eq_at(src, 0, "#!"))) else 0)
    return xa_std_parse_loop(src, start, n, None, None, 0, None)

# Tail-recursive Lisp reader that raises the shared reader's syntax diagnostic.
def xa_std_parse_lisp(src) -> list[Any]:
    r = xa_std_parse_lisp_try(src)
    if al_eq(r[0], sym("ok")):
        return r[1]
    else:
        raise RuntimeError(r[1])

# ---- Symbol printing: |bars| only when the plain name would not read back as the same symbol ----
# A plain symbol prints as its name. A name that is empty, "nil", integer-like (xa-std-is-int-str), float-like (xa-std-fl-lit-p), ".",
# starts with "#", or contains whitespace / ( ) ; ' " ` , | \ prints as |name| with "|" and "\" escaped
# as \| and \\ (every other byte raw). Both readers read |...| (at the start of a token) as that symbol.
# Tests whether a byte requires bar quoting, using the same delimiter set as the reader.
def xa_std_sym_bad_char(cc):
    return al_or(xa_std_is_delim(cc), lambda: (al_bool(al_num_eq(cc, 124)) or al_bool(al_num_eq(cc, 92))))

# Scans a symbol's bytes to detect any character that forces |...| bar-quoting.
def xa_std_sym_scan(s, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_std_sym_bad_char(al_at(s, i))):
        return True
    else:
        return xa_std_sym_scan(s, (i + 1), n)

# Decides whether a symbol must print with bars to round-trip as a symbol.
def xa_std_sym_needs_bar(s):
    n = al_len(s)
    cc = (0 if al_num_eq(n, 0) else al_at(s, 0))
    return (
        True
        if al_num_eq(n, 0)
        else (
            True
            if al_num_eq(cc, 35)
            else (
                True
                if (al_num_eq(cc, 46) and al_num_eq(n, 1))
                else (
                    True
                    if al_equal(s, "nil")
                    else al_or(
                        (
                            al_or(xa_std_is_int_str(s), lambda: xa_std_fl_lit_p(s))
                            if (al_num_eq(cc, 45) or al_num_eq(cc, 43) or ((cc >= 48) and (cc <= 57)))
                            else None
                        ),
                        lambda: xa_std_sym_scan(s, 0, n)
                    )
                )
            )
        )
    )

# Scans ahead inside a bar-quoted symbol name to the next '|' or '\' requiring a backslash escape.
def xa_std_sym_bar_run(s, i, n):
    if (i >= n):
        return i
    else:
        cc = al_at(s, i)
        if (al_equal(cc, 124) or al_equal(cc, 92)):
            return i
        else:
            return xa_std_sym_bar_run(s, (i + 1), n)

# Wraps a symbol name in |...| while escaping only '|' and '\' and slicing plain spans verbatim.
def xa_std_sym_bar_esc(s, i, n, acc):
    e = xa_std_sym_bar_run(s, i, n)
    acc2 = (cons(al_sub(s, i, e), acc) if (e > i) else acc)
    if (e >= n):
        return xa_std_join_rev(cons("|", acc2))
    else:
        return xa_std_sym_bar_esc(s, (e + 1), n, cons(("\\|" if al_equal(al_at(s, e), 124) else "\\\\"), acc2))

# Returns a symbol's round-trip-safe printed form, bar-quoting only when plain syntax would misparse.
def xa_std_sym_repr(s):
    if al_truthy(xa_std_sym_needs_bar(s)):
        return xa_std_sym_bar_esc(s, 0, al_len(s), ["|"])
    else:
        return s

# ---- exact big-integer helper for the f64 parser fallback (f64 -> text is native: Ryu in the runtime, rt_ryu) ----
# Tail-recursive exponentiation by squaring for exact BigInt powers of 2 and 10.
def xa_std_pow(b, n, acc):
    if (n <= 0):
        return acc
    elif al_equal((n % 2), 1):
        return xa_std_pow((b * b), al_div(n, 2), (acc * b))
    else:
        return xa_std_pow((b * b), al_div(n, 2), acc)

# Returns exact 2^64 as an f64 for 64-bit exponent steps in xa-std-f64-ldexp.
def xa_std_f_two64():
    return (f64(4294967296) * f64(4294967296))

# ---- string -> f64, correctly rounded (nearest, ties to even): the exact fallback of the f64 parser. The runtime's fast
# path handles <= 15 digits with |exponent| <= 22; everything else goes to the native Eisel-Lemire (rt_el_scan), which
# hands the rare undecided cases (subnormals, values within rounding distance of a halfway point) here through the
# hook xfn___xa_f64_parse ----
# Computes the bit-length of a positive integer one bit at a time once below 2^64.
def xa_std_bitlen_lo(n, acc):
    if (n < 1):
        return acc
    else:
        return xa_std_bitlen_lo(al_div(n, 2), (acc + 1))

# Computes exact BigInt bit-length in 64-bit chunks before falling through to xa-std-bitlen-lo.
def xa_std_bitlen(n, acc, p64):
    if (n >= p64):
        return xa_std_bitlen(al_div(n, p64), (acc + 64), p64)
    else:
        return xa_std_bitlen_lo(n, acc)

# Scales an exact ratio (num/den) by 2^k, shifting numerator for k >= 0 or denominator for k < 0.
def xa_std_nd_scaled(num, den, k: int) -> tuple[Any, Any]:
    if (k >= 0):
        return ((num * xa_std_pow(2, k, 1)), den)
    else:
        return (num, (den * xa_std_pow(2, (0 - k), 1)))

# Multiplies an f64 by 2^(-k) using exact power-of-two steps (2^64 and 2) without introducing rounding error.
def xa_std_f64_ldexp(x, k):
    if (k >= 64):
        return xa_std_f64_ldexp(al_div(float(x), float(xa_std_f_two64())), (k - 64))
    elif (k >= 1):
        return xa_std_f64_ldexp(al_div(float(x), float(f64(2))), (k - 1))
    elif (k <= -64):
        return xa_std_f64_ldexp((x * xa_std_f_two64()), (k + 64))
    elif (k <= -1):
        return xa_std_f64_ldexp((x * f64(2)), (k + 1))
    else:
        return x

# Scales the rounded 53-bit significand q by 2^(-k) and applies sign, overflowing to +-inf past 2^1024.
def xa_std_f64_build(q, k, neg):
    x = (f64("inf") if ((xa_std_bitlen_lo(q, 0) - k) > 1024) else xa_std_f64_ldexp(f64(q), k))
    if al_truthy(neg):
        return (x * f64(-1))
    else:
        return x

# Rounds exact scaled ratio (num/den)*2^k via IEEE-754 nearest-even before assembling the f64.
def xa_std_f64_round(num, den, k: int, neg):
    nn, dd = xa_std_nd_scaled(num, den, k)
    q = al_div(nn, dd)
    r2 = ((nn % dd) * 2)
    return xa_std_f64_build(((q + 1) if (r2 > dd) else (q if (r2 < dd) else ((q + 1) if al_equal((q % 2), 1) else q))), k, neg)

# Picks the binary shift placing num/den into the 53-bit normal significand band (clamping at subnormal 1074).
def xa_std_f64_from_ratio(num, den, neg):
    p64 = xa_std_pow(2, 64, 1)
    k0 = (52 - (xa_std_bitlen(num, 0, p64) - xa_std_bitlen(den, 0, p64)))
    nn, dd = xa_std_nd_scaled(num, den, k0)
    k1 = ((k0 + 1) if (al_div(nn, dd) < 4503599627370496) else k0)
    return xa_std_f64_round(num, den, (1074 if (k1 > 1074) else k1), neg)

# Converts decimal d * 10^e to f64, short-circuiting guaranteed overflow/underflow before exact BigInt scaling.
def xa_std_f64_conv(d, e, l, neg):
    if (((l - 1) + e) >= 309):
        if al_truthy(neg):
            return f64("-inf")
        else:
            return f64("inf")
    elif ((l + e) <= -326):
        if al_truthy(neg):
            return (f64(0) * f64(-1))
        else:
            return f64(0)
    elif (e >= 0):
        return xa_std_f64_from_ratio((d * xa_std_pow(10, e, 1)), 1, neg)
    else:
        return xa_std_f64_from_ratio(d, xa_std_pow(10, (0 - e), 1), neg)

# Advances past leading ASCII whitespace before parsing an f64 string.
def xa_std_f64_skipws(s, i, n):
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if (al_equal(c, 32) or al_equal(c, 9) or al_equal(c, 10) or al_equal(c, 13)):
            return xa_std_f64_skipws(s, (i + 1), n)
        else:
            return i

# Scans a maximal contiguous run of ASCII decimal digits and returns the stopping index.
def xa_std_f64_scan_digits(s, i, n):
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xa_std_f64_scan_digits(s, (i + 1), n)
        else:
            return i

# Parses an unsigned exponent, saturating past 10^14 to avoid huge BigInt exponents while preserving overflow/underflow.
def xa_std_f64_exp_val(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xa_std_f64_exp_val(s, (i + 1), n, (acc if (acc > 100000000000000) else ((acc * 10) + (c - 48))))
        else:
            return acc

# Parses an optional signed [eE][+-]?DIGITS exponent suffix, returning 0 if absent.
def xa_std_f64_exp(s, i, n):
    if ((i < n) and (al_equal(al_at(s, i), 101) or al_equal(al_at(s, i), 69))):
        c = (al_at(s, (i + 1)) if ((i + 1) < n) else 0)
        if al_equal(c, 45):
            return (0 - xa_std_f64_exp_val(s, (i + 2), n, 0))
        elif al_equal(c, 43):
            return xa_std_f64_exp_val(s, (i + 2), n, 0)
        else:
            return xa_std_f64_exp_val(s, (i + 1), n, 0)
    else:
        return 0

# Advances past leading '0' characters in the concatenated decimal significand.
def xa_std_f64_lead0(s, i, n):
    if ((i < n) and al_equal(al_at(s, i), 48)):
        return xa_std_f64_lead0(s, (i + 1), n)
    else:
        return i

# Checks whether any truncated trailing digit is nonzero to compute the sticky rounding digit.
def xa_std_f64_any_nz(s, i, n):
    if (i >= n):
        return None
    elif al_equal(al_at(s, i), 48):
        return xa_std_f64_any_nz(s, (i + 1), n)
    else:
        return True

# Normalizes decimal significand digits (preserving -0.0) and truncates past 800 digits with a sticky digit.
def xa_std_f64_from_digits(all, f, ex, neg):
    nl = al_len(all)
    z = xa_std_f64_lead0(all, 0, nl)
    if (z >= nl):
        if al_truthy(neg):
            return (f64(0) * f64(-1))
        else:
            return f64(0)
    else:
        sig = (nl - z)
        if (sig > 800):
            d = al_int((al_sub(all, z, (z + 800)) + ("1" if al_truthy(xa_std_f64_any_nz(all, (z + 800), nl)) else "0")))
            return xa_std_f64_conv(d, ((ex - f) + (sig - 801)), 801, neg)
        else:
            return xa_std_f64_conv(al_int(al_sub(all, z, nl)), (ex - f), sig, neg)

# Exact round-to-nearest-even decimal string to f64 parser backing parse-lisp and runtime hook xfn___xa_f64_parse.
def xa_std_f64_parse(s):
    n = al_len(s)
    i0 = xa_std_f64_skipws(s, 0, n)
    c0 = (al_at(s, i0) if (i0 < n) else 0)
    i1 = ((i0 + 1) if (al_equal(c0, 45) or al_equal(c0, 43)) else i0)
    e1 = xa_std_f64_scan_digits(s, i1, n)
    dot = (al_bool((e1 < n)) and al_equal(al_at(s, e1), 46))
    e2 = (xa_std_f64_scan_digits(s, (e1 + 1), n) if al_truthy(dot) else e1)
    fs = (al_sub(s, (e1 + 1), e2) if al_truthy(dot) else "")
    return xa_std_f64_from_digits((al_sub(s, i1, e1) + fs), al_len(fs), xa_std_f64_exp(s, e2, n), (al_equal(c0, 45) and (al_bool((e1 > i1)) or al_bool((e2 > (e1 + 1))))))

# Maps a 4-bit nibble (0..15) to its lowercase hex digit for JSON \u00xx escapes.
def xa_std_jx_hex(d):
    return al_sub("0123456789abcdef", d, al_wrap((d + 1)))

# Encodes a single byte as a JSON \u00xx escape sequence.
def xa_std_jx_u00(c):
    return ("\\u00" + (xa_std_jx_hex((c >> 4)) + xa_std_jx_hex((c & 15))))

# Tests whether byte i is a valid UTF-8 continuation byte (0x80..0xBF).
def xa_std_jx_cont(s, i, n):
    if (i < n):
        b = al_at(s, i)
        return (al_bool((b >= 128)) and al_bool((b < 192)))
    else:
        return None

# Checks that byte i is in bounds and within [lo, hi] for UTF-8 boundary validation.
def xa_std_jx_in(s, i, n, lo, hi):
    if (i < n):
        b = al_at(s, i)
        return (al_bool((b >= lo)) and al_bool((b <= hi)))
    else:
        return None

# Validates a 4-byte UTF-8 sequence (0xF0..0xF4), rejecting overlong encodings and > U+10FFFF.
def xa_std_jx_seq4(s, i, n, c):
    return (
        (
            xa_std_jx_cont(s, al_wrap((i + 3)), n)
            if al_truthy(xa_std_jx_cont(s, al_wrap((i + 2)), n))
            else None
        )
        if al_truthy((xa_std_jx_in(s, al_wrap((i + 1)), n, 144, 191) if al_num_eq(c, 240) else (xa_std_jx_in(s, al_wrap((i + 1)), n, 128, 143) if al_num_eq(c, 244) else xa_std_jx_cont(s, al_wrap((i + 1)), n))))
        else None
    )

# Validates a 3-byte UTF-8 sequence (0xE0..0xEF), rejecting overlong encodings and UTF-16 surrogates.
def xa_std_jx_seq3(s, i, n, c):
    if al_num_eq(c, 224):
        return (
            xa_std_jx_cont(s, al_wrap((i + 2)), n)
            if al_truthy(xa_std_jx_in(s, al_wrap((i + 1)), n, 160, 191))
            else None
        )
    elif al_num_eq(c, 237):
        return (
            xa_std_jx_cont(s, al_wrap((i + 2)), n)
            if al_truthy(xa_std_jx_in(s, al_wrap((i + 1)), n, 128, 159))
            else None
        )
    else:
        return (
            xa_std_jx_cont(s, al_wrap((i + 2)), n)
            if al_truthy(xa_std_jx_cont(s, al_wrap((i + 1)), n))
            else None
        )

# Returns the byte width (2, 3, or 4) of a valid multi-byte UTF-8 sequence at i, or 0 if invalid.
def xa_std_jx_seq(s, i, n, c):
    if ((c >= 194) and (c <= 223)):
        if al_truthy(xa_std_jx_cont(s, al_wrap((i + 1)), n)):
            return 2
        else:
            return 0
    elif ((c >= 224) and (c <= 239)):
        if al_truthy(xa_std_jx_seq3(s, i, n, c)):
            return 3
        else:
            return 0
    elif ((c >= 240) and (c <= 244) and al_truthy(xa_std_jx_seq4(s, i, n, c))):
        return 4
    else:
        return 0

# Escapes JSON-special ASCII bytes and control characters (< 0x20) while passing printable ASCII raw.
def xa_std_jx_ascii(s, i, c):
    if al_num_eq(c, 34):
        return "\\\""
    elif al_num_eq(c, 92):
        return "\\\\"
    elif al_num_eq(c, 10):
        return "\\n"
    elif al_num_eq(c, 13):
        return "\\r"
    elif al_num_eq(c, 9):
        return "\\t"
    elif (c < 32):
        return xa_std_jx_u00(c)
    else:
        return al_sub(s, i, al_wrap((i + 1)))

# Scans a run of ordinary ASCII for the compiler's JSON writer, outside the embedded stdlib interface.
def xa_json_ascii_end(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if ((c < 32) or (c >= 128) or al_num_eq(c, 34) or al_num_eq(c, 92)):
            return i
        else:
            return xa_json_ascii_end(s, al_wrap((i + 1)), n)

# Walks string bytes, preserving valid multi-byte UTF-8 and escaping control or invalid bytes as \u00xx.
def xa_std_jx_loop(s, i, n, acc):
    if (i >= n):
        return xa_std_join_rev(acc)
    else:
        c = al_at(s, i)
        if ((c >= 32) and (c < 128) and (not al_num_eq(c, 34)) and (not al_num_eq(c, 92))):
            end = xa_json_ascii_end(s, al_wrap((i + 1)), n)
            return xa_std_jx_loop(s, end, n, cons(al_sub(s, i, end), acc))
        elif (c < 128):
            return xa_std_jx_loop(s, al_wrap((i + 1)), n, cons(xa_std_jx_ascii(s, i, c), acc))
        else:
            k = xa_std_jx_seq(s, i, n, c)
            if (k > 0):
                return xa_std_jx_loop(s, al_wrap((i + k)), n, cons(al_sub(s, i, al_wrap((i + k))), acc))
            else:
                return xa_std_jx_loop(s, al_wrap((i + 1)), n, cons(xa_std_jx_u00(c), acc))

# Serializes an Alien string as a double-quoted, UTF-8-safe JSON string literal.
def xa_std_json_str(s):
    return ("\"" + (xa_std_jx_loop(s, 0, al_len(s), None) + "\""))

# --- map-keys canonical order -------------------------------------------------------------------------------------
# (map-keys m) hands the raw HAMT key list (whose order depends on the per-process hash seed) to xa-std-sort-keys
# through the runtime hook xfn___xa_sort_keys. Canonical order: integers (fixnum/BigInt, numeric), f64 (numeric,
# -0.0 before +0.0, NaN last), strings (bytewise), symbols (by name, bytewise), nil, pairs (car then cdr), vectors
# (length, then elements), maps (size, then sorted key list, then values in that key order), slices (bytes), i64-vecs
# (length, then elements), f64-vecs (11), f32-vecs (12), i32-vecs (13), u8-vecs (14) by kind rank, length, then
# elements, and every other handle (pids, futures, closures) at rank 10 by printed form. Note: pure Lisp here has no
# f64->bits builtin, so distinct NaN payloads and closures with identical printed forms tie; Stage-0 VM orders f64/NaN
# ties by raw IEEE bits and handle ties by stable per-object ID.
# Identifies an f64-vec by its "#<f64-vec:" printed prefix where no dedicated Lisp predicate exists.
def xa_std_f64v_name_p(s):
    if (al_len(s) >= 10):
        return al_equal(al_sub(s, 0, 10), "#<f64-vec:")
    else:
        return None

# Classifies remaining types without fast predicates (slices, packed typed vectors, handles, f64) via format-sexp.
def xa_std_kr_tail(v):
    s = format_sexp(v)
    c = al_at(s, 0)
    n = al_len(s)
    if al_num_eq(c, 34):
        return 8
    elif al_num_eq(c, 35):
        if al_truthy(xa_std_f64v_name_p(s)):
            return 11
        elif ((n >= 10) and al_equal(al_sub(s, 0, 10), "#<f32-vec:")):
            return 12
        elif ((n >= 10) and al_equal(al_sub(s, 0, 10), "#<i32-vec:")):
            return 13
        elif ((n >= 9) and al_equal(al_sub(s, 0, 9), "#<u8-vec:")):
            return 14
        else:
            return 10
    else:
        return 1

# Assigns each Alien value its canonical type rank (0..14) for deterministic map-keys ordering.
def xa_std_kr(v):
    if stringp(v):
        return 2
    elif numberp(v):
        return 0
    elif symbolp(v):
        return 3
    elif (v is None):
        return 4
    elif pairp(v):
        return 5
    elif vecp(v):
        return 6
    elif mapp(v):
        return 7
    elif isinstance(v, list):
        return 9
    else:
        return xa_std_kr_tail(v)

# Three-way numeric comparator (-1, 0, 1) for exact integers (fixnums and BigInts).
def xa_std_cmp_num(a, b):
    if (a < b):
        return -1
    elif (a > b):
        return 1
    else:
        return 0

# Total three-way f64 order placing -0.0 before +0.0 (via reciprocal sign) and NaN last.
def xa_std_cmp_f64(a, b):
    if (a < b):
        return -1
    elif (a > b):
        return 1
    elif al_num_eq(a, b):
        if al_num_eq(a, f64(0)):
            ra = al_div(float(f64(1)), float(a))
            rb = al_div(float(f64(1)), float(b))
            if (ra < rb):
                return -1
            elif (ra > rb):
                return 1
            else:
                return 0
        else:
            return 0
    elif al_num_eq(a, a):
        return -1
    elif al_num_eq(b, b):
        return 1
    else:
        return 0

# Tail-recursive unsigned bytewise comparison over [i, lim), returning -1, 1, or 0 on tie.
def xa_std_cmp_str_loop(a, b, i, lim):
    if (i >= lim):
        return 0
    else:
        d = al_wrap((al_at(a, i) - al_at(b, i)))
        if al_num_eq(d, 0):
            return xa_std_cmp_str_loop(a, b, al_wrap((i + 1)), lim)
        elif (d < 0):
            return -1
        else:
            return 1

# Stage-0 prefix comparator stub delegating to bytewise xa-std-cmp-str-loop (embedded stdlib uses bytes-u32-at).
def xa_std_cmp_str_u32(a, b, i, lim):
    return xa_std_cmp_str_loop(a, b, i, lim)

# Unsigned bytewise three-way string comparator with eq and byte-0 fast paths.
def xa_std_cmp_str(a, b):
    if al_eq(a, b):
        return 0
    else:
        na = al_len(a)
        nb = al_len(b)
        if (na > 0):
            if (nb > 0):
                d0 = al_wrap((al_at(a, 0) - al_at(b, 0)))
                if al_num_eq(d0, 0):
                    lim = (na if (na < nb) else nb)
                    c = (xa_std_cmp_str_u32(a, b, 1, lim) if (lim >= 5) else xa_std_cmp_str_loop(a, b, 1, lim))
                    if al_num_eq(c, 0):
                        if (na < nb):
                            return -1
                        elif (na > nb):
                            return 1
                        else:
                            return 0
                    else:
                        return c
                elif (d0 < 0):
                    return -1
                else:
                    return 1
            else:
                return 1
        elif al_num_eq(nb, 0):
            return 0
        else:
            return -1

# Element-wise integer comparator for equal-length packed integer vectors (i64/i32/u8-vec).
def xa_std_pk_loop(r, a, b, i, n):
    if (i >= n):
        return 0
    else:
        va = (al_vec_ref(a, i) if al_num_eq(r, 9) else al_at(a, i))
        vb = (al_vec_ref(b, i) if al_num_eq(r, 9) else al_at(b, i))
        c = xa_std_cmp_num(va, vb)
        if al_num_eq(c, 0):
            return xa_std_pk_loop(r, a, b, al_wrap((i + 1)), n)
        else:
            return c

# Compares packed integer vectors by length first, then element-wise.
def xa_std_pk_cmp(r, a, b):
    la = (al_len(a) if al_num_eq(r, 9) else al_len(a))
    lb = (al_len(b) if al_num_eq(r, 9) else al_len(b))
    if (la < lb):
        return -1
    elif (la > lb):
        return 1
    else:
        return xa_std_pk_loop(r, a, b, 0, la)

# Dispatches same-rank comparisons for atomic ranks (int, f64, str, symbol name, nil).
def xa_std_atom_cmp(r, a, b):
    if al_num_eq(r, 2):
        return xa_std_cmp_str(a, b)
    elif al_num_eq(r, 0):
        return xa_std_cmp_num(a, b)
    elif al_num_eq(r, 3):
        return xa_std_cmp_str(str(a), str(b))
    elif al_num_eq(r, 1):
        return xa_std_cmp_f64(a, b)
    else:
        return 0

# Pushes paired vector elements in reverse index order onto the worklist so index 0 compares first.
def xa_std_push_elems(a, b, i, acc):
    if (i < 0):
        return acc
    else:
        return xa_std_push_elems(a, b, al_wrap((i - 1)), cons(cons(al_vec_ref(a, i), al_vec_ref(b, i)), acc))

# Collects map values aligned with its sorted key list for canonical map-to-map comparison.
def xa_std_map_vals(m, ks, acc):
    if (ks is None):
        return reverse(acc)
    else:
        return xa_std_map_vals(m, tail(ks), cons(m.get(head(ks)), acc))

# Compares two vectors by length first, then schedules element pairs on the comparison stack.
def xa_std_kcmp_vec(a, b, la, lb, rest):
    if (la < lb):
        return -1
    elif (la > lb):
        return 1
    else:
        return xa_std_kcmp_loop(xa_std_push_elems(a, b, al_wrap((la - 1)), rest))

# Compares two maps by size, then by sorted key lists, then by values in that canonical key order.
def xa_std_kcmp_map(a, b, rest):
    la = al_len(a)
    lb = al_len(b)
    if (la < lb):
        return -1
    elif (la > lb):
        return 1
    else:
        ka = map_keys(a)
        kb = map_keys(b)
        return xa_std_kcmp_loop(cons(cons(ka, kb), cons(cons(xa_std_map_vals(a, ka, None), xa_std_map_vals(b, kb, None)), rest)))

# Element-wise total f64 comparator for equal-length packed float vectors (f64/f32-vec).
def xa_std_fv_loop(r, a, b, i, n):
    if (i >= n):
        return 0
    else:
        va = (al_vec_ref(a, i) if al_num_eq(r, 11) else al_at(a, i))
        vb = (al_vec_ref(b, i) if al_num_eq(r, 11) else al_at(b, i))
        c = xa_std_cmp_f64(va, vb)
        if al_num_eq(c, 0):
            return xa_std_fv_loop(r, a, b, al_wrap((i + 1)), n)
        else:
            return c

# Compares packed float vectors by length first, then element-wise via xa-std-cmp-f64.
def xa_std_fv_cmp(r, a, b):
    la = (al_len(a) if al_num_eq(r, 11) else al_len(a))
    lb = (al_len(b) if al_num_eq(r, 11) else al_len(b))
    if (la < lb):
        return -1
    elif (la > lb):
        return 1
    else:
        return xa_std_fv_loop(r, a, b, 0, la)

# Compares packed numeric vectors, slices, and opaque handles, continuing the stack on ties.
def xa_std_kcmp_raw(r, a, b, rest):
    c = (xa_std_pk_cmp(r, a, b) if (al_num_eq(r, 9) or al_num_eq(r, 13) or al_num_eq(r, 14)) else (xa_std_fv_cmp(r, a, b) if (al_num_eq(r, 11) or al_num_eq(r, 12)) else xa_std_cmp_str(str(a), str(b))))
    if al_num_eq(c, 0):
        return xa_std_kcmp_loop(rest)
    else:
        return c

# Expands same-rank compound keys (pair, vec, map) onto the worklist or delegates to xa-std-kcmp-raw.
def xa_std_kcmp_step(r, a, b, rest):
    if al_num_eq(r, 5):
        return xa_std_kcmp_loop(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rest)))
    elif al_num_eq(r, 6):
        return xa_std_kcmp_vec(a, b, al_len(a), al_len(b), rest)
    elif al_num_eq(r, 7):
        return xa_std_kcmp_map(a, b, rest)
    else:
        return xa_std_kcmp_raw(r, a, b, rest)

# Iterative worklist comparator over (a . b) pairs preventing stack overflow on deeply nested keys.
def xa_std_kcmp_loop(stk):
    if (stk is None):
        return 0
    else:
        pr = head(stk)
        a = head(pr)
        b = tail(pr)
        if (stringp(a) and stringp(b)):
            c = xa_std_cmp_str(a, b)
            if al_num_eq(c, 0):
                return xa_std_kcmp_loop(tail(stk))
            else:
                return c
        else:
            ra = xa_std_kr(a)
            rb = xa_std_kr(b)
            if (ra < rb):
                return -1
            elif (ra > rb):
                return 1
            elif (ra < 5):
                c = xa_std_atom_cmp(ra, a, b)
                if al_num_eq(c, 0):
                    return xa_std_kcmp_loop(tail(stk))
                else:
                    return c
            else:
                return xa_std_kcmp_step(ra, a, b, tail(stk))

# Each key is classified once (decorated as (rank aux . key), aux = the printed/raw bytes or the number to compare) so the
# merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.
def xa_std_deco(k):
    r = xa_std_kr(k)
    return cons(
        r,
        cons(
            (str(k) if al_num_eq(r, 3) else (str(k) if al_num_eq(r, 8) else (str(k) if al_num_eq(r, 10) else k))),
            k
        )
    )

# Dispatches using the ranks already computed when decorating the keys.
def xa_std_dcmp_aux(r: int, x, y) -> int:
    a = head(tail(x))
    b = head(tail(y))
    if (al_num_eq(r, 2) or al_num_eq(r, 3) or al_num_eq(r, 8) or al_num_eq(r, 10)):
        return xa_std_cmp_str(a, b)
    elif al_num_eq(r, 0):
        return xa_std_cmp_num(a, b)
    elif al_num_eq(r, 1):
        return xa_std_cmp_f64(a, b)
    elif al_num_eq(r, 4):
        return 0
    else:
        return xa_std_kcmp_step(r, a, b, None)

# Three-way comparator on (rank aux . key) tuples comparing rank before delegating to xa-std-dcmp-aux.
def xa_std_dcmp(x, y):
    rx = head(x)
    ry = head(y)
    if (rx < ry):
        return -1
    elif (rx > ry):
        return 1
    else:
        return xa_std_dcmp_aux(rx, x, y)

# Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields
# descending runs and vice versa, so no per-pass reverse is needed (dir is 1 for ascending runs, -1 for descending).
# Tail-recursively reverses the remaining elements of a merge run onto the accumulator.
def xa_std_ms_rev_onto(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_std_ms_rev_onto(tail(xs), cons(head(xs), acc))

# Merges two sorted runs of direction dir (1 asc / -1 desc) into one reversed-direction run without extra reversing.
def xa_std_ms_merge(a, b, acc, dir):
    if (a is None):
        return xa_std_ms_rev_onto(b, acc)
    elif (b is None):
        return xa_std_ms_rev_onto(a, acc)
    elif al_truthy((
        lambda c:
            (al_bool((c <= 0)) if al_num_eq(dir, 1) else al_bool((c >= 0)))
    )(xa_std_dcmp(head(a), head(b)))):
        return xa_std_ms_merge(tail(a), b, cons(head(a), acc), dir)
    else:
        return xa_std_ms_merge(a, tail(b), cons(head(b), acc), dir)

# Merges adjacent pairs of runs in one bottom-up pass, reversing any odd trailing run to match the flipped direction.
def xa_std_ms_pass(runs, dir, acc):
    if (runs is None):
        return acc
    elif (tail(runs) is None):
        return cons(reverse(head(runs)), acc)
    else:
        return xa_std_ms_pass(tail(tail(runs)), dir, cons(xa_std_ms_merge(head(runs), head(tail(runs)), None, dir), acc))

# Strips (rank aux . key) decoration while reversing a descending run into final ascending order.
def xa_std_undeco_rev(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_std_undeco_rev(tail(xs), cons(tail(tail(head(xs))), acc))

# Iterates alternating-direction bottom-up merge passes until one run remains, then undecorates to ascending order.
def xa_std_ms_loop(runs, dir):
    if (tail(runs) is None):
        return xa_std_undeco_rev((reverse(head(runs)) if al_num_eq(dir, 1) else head(runs)), None)
    else:
        return xa_std_ms_loop(xa_std_ms_pass(runs, dir, None), al_wrap((0 - dir)))

# Initializes tiny decorated sorts with singleton runs in the original reversed order.
def xa_std_ms_singles(ks, acc):
    if (ks is None):
        return acc
    else:
        return xa_std_ms_singles(tail(ks), cons(cons(xa_std_deco(head(ks)), None), acc))

# Seeds the decorated sort after its first merge pass, preserving that pass's tie order.
def xa_std_ms_pairs(ks, acc):
    if (ks is None):
        return reverse(acc)
    else:
        tail_2 = tail(ks)
        a = xa_std_deco(head(ks))
        b = xa_std_deco(head(tail_2))
        run = ([a, b] if (xa_std_dcmp(b, a) <= 0) else [b, a])
        return xa_std_ms_pairs(tail(tail_2), cons(run, acc))

# With an odd count, the first merge pass would leave the original first key as a singleton.
def xa_std_sort_decorated(ks):
    runs = (
        xa_std_ms_pairs(ks, None)
        if al_num_eq((al_len(ks) & 1), 0)
        else xa_std_ms_pairs(tail(ks), [[xa_std_deco(head(ks))]])
    )
    return xa_std_ms_loop(runs, -1)

# Tests whether every key in ks is a string so map-keys can use the undecorated string fast path.
def xa_std_all_str_p(xs):
    if (xs is None):
        return True
    elif stringp(head(xs)):
        return xa_std_all_str_p(tail(xs))
    else:
        return None

# Sorts a 2-key list directly with zero allocations when already ordered and no decoration overhead.
def xa_std_sort2(a, b, ks):
    if (stringp(a) and stringp(b)):
        if (xa_std_cmp_str(a, b) <= 0):
            return ks
        else:
            return cons(b, cons(a, None))
    elif (numberp(a) and numberp(b)):
        if (a <= b):
            return ks
        else:
            return cons(b, cons(a, None))
    elif (xa_std_kcmp_loop(cons(cons(a, b), None)) <= 0):
        return ks
    else:
        return cons(b, cons(a, None))

# Sorts 3 string keys ascending with 2-3 comparisons; returns ks unallocated when already sorted.
def xa_std_sort3_str(a, b, c, ks):
    if (xa_std_cmp_str(a, b) <= 0):
        if (xa_std_cmp_str(b, c) <= 0):
            return ks
        elif (xa_std_cmp_str(a, c) <= 0):
            return cons(a, cons(c, cons(b, None)))
        else:
            return cons(c, cons(a, cons(b, None)))
    elif (xa_std_cmp_str(a, c) <= 0):
        return cons(b, cons(a, cons(c, None)))
    elif (xa_std_cmp_str(b, c) <= 0):
        return cons(b, cons(c, cons(a, None)))
    else:
        return cons(c, cons(b, cons(a, None)))

# Sorts 3 string keys descending into 3 cons cells for zero-reverse merge in the 7-key fast path.
def xa_std_sort3_str_desc(a, b, c):
    if (xa_std_cmp_str(a, b) <= 0):
        if (xa_std_cmp_str(b, c) <= 0):
            return cons(c, cons(b, cons(a, None)))
        elif (xa_std_cmp_str(a, c) <= 0):
            return cons(b, cons(c, cons(a, None)))
        else:
            return cons(b, cons(a, cons(c, None)))
    elif (xa_std_cmp_str(a, c) <= 0):
        return cons(c, cons(a, cons(b, None)))
    elif (xa_std_cmp_str(b, c) <= 0):
        return cons(a, cons(c, cons(b, None)))
    else:
        return cons(a, cons(b, cons(c, None)))

# Sorts 4 string keys ascending with 4-5 comparisons and exactly 4 cons cells.
def xa_std_sort4_str(a, b, c, d):
    ab = al_bool((xa_std_cmp_str(a, b) <= 0))
    lo1 = (a if al_truthy(ab) else b)
    hi1 = (b if al_truthy(ab) else a)
    cd = al_bool((xa_std_cmp_str(c, d) <= 0))
    lo2 = (c if al_truthy(cd) else d)
    hi2 = (d if al_truthy(cd) else c)
    if (xa_std_cmp_str(lo1, lo2) <= 0):
        if (xa_std_cmp_str(hi1, lo2) <= 0):
            return cons(lo1, cons(hi1, cons(lo2, cons(hi2, None))))
        elif (xa_std_cmp_str(hi1, hi2) <= 0):
            return cons(lo1, cons(lo2, cons(hi1, cons(hi2, None))))
        else:
            return cons(lo1, cons(lo2, cons(hi2, cons(hi1, None))))
    elif (xa_std_cmp_str(hi2, lo1) <= 0):
        return cons(lo2, cons(hi2, cons(lo1, cons(hi1, None))))
    elif (xa_std_cmp_str(hi2, hi1) <= 0):
        return cons(lo2, cons(lo1, cons(hi2, cons(hi1, None))))
    else:
        return cons(lo2, cons(lo1, cons(hi1, cons(hi2, None))))

# Sorts 4 string keys descending so merging two descending runs yields ascending order with zero reverse.
def xa_std_sort4_str_desc(a, b, c, d):
    ab = al_bool((xa_std_cmp_str(a, b) <= 0))
    lo1 = (a if al_truthy(ab) else b)
    hi1 = (b if al_truthy(ab) else a)
    cd = al_bool((xa_std_cmp_str(c, d) <= 0))
    lo2 = (c if al_truthy(cd) else d)
    hi2 = (d if al_truthy(cd) else c)
    if (xa_std_cmp_str(lo1, lo2) <= 0):
        if (xa_std_cmp_str(hi1, lo2) <= 0):
            return cons(hi2, cons(lo2, cons(hi1, cons(lo1, None))))
        elif (xa_std_cmp_str(hi1, hi2) <= 0):
            return cons(hi2, cons(hi1, cons(lo2, cons(lo1, None))))
        else:
            return cons(hi1, cons(hi2, cons(lo2, cons(lo1, None))))
    elif (xa_std_cmp_str(hi2, lo1) <= 0):
        return cons(hi1, cons(lo1, cons(hi2, cons(lo2, None))))
    elif (xa_std_cmp_str(hi2, hi1) <= 0):
        return cons(hi1, cons(hi2, cons(lo1, cons(lo2, None))))
    else:
        return cons(hi2, cons(hi1, cons(lo1, cons(lo2, None))))

# Merges two ascending string runs into one descending run onto acc without decoration.
def xa_std_sms_merge_asc(a, b, acc):
    if (a is None):
        return xa_std_ms_rev_onto(b, acc)
    elif (b is None):
        return xa_std_ms_rev_onto(a, acc)
    elif (xa_std_cmp_str(head(a), head(b)) <= 0):
        return xa_std_sms_merge_asc(tail(a), b, cons(head(a), acc))
    else:
        return xa_std_sms_merge_asc(a, tail(b), cons(head(b), acc))

# Merges two descending string runs into one ascending run onto acc without decoration or final reverse.
def xa_std_sms_merge_desc(a, b, acc):
    if (a is None):
        return xa_std_ms_rev_onto(b, acc)
    elif (b is None):
        return xa_std_ms_rev_onto(a, acc)
    elif (xa_std_cmp_str(head(a), head(b)) >= 0):
        return xa_std_sms_merge_desc(tail(a), b, cons(head(a), acc))
    else:
        return xa_std_sms_merge_desc(a, tail(b), cons(head(b), acc))

# Merges adjacent pairs of ascending string runs into descending runs in one bottom-up pass.
def xa_std_sms_pass_asc(runs, acc):
    if (runs is None):
        return acc
    elif (tail(runs) is None):
        return cons(reverse(head(runs)), acc)
    else:
        return xa_std_sms_pass_asc(tail(tail(runs)), cons(xa_std_sms_merge_asc(head(runs), head(tail(runs)), None), acc))

# Merges adjacent pairs of descending string runs into ascending runs in one bottom-up pass.
def xa_std_sms_pass_desc(runs, acc):
    if (runs is None):
        return acc
    elif (tail(runs) is None):
        return cons(reverse(head(runs)), acc)
    else:
        return xa_std_sms_pass_desc(tail(tail(runs)), cons(xa_std_sms_merge_desc(head(runs), head(tail(runs)), None), acc))

# Alternates ascending and descending undecorated string merge passes until one ascending run remains.
def xa_std_sms_loop(runs, asc):
    if (tail(runs) is None):
        if al_truthy(asc):
            return head(runs)
        else:
            return reverse(head(runs))
    elif al_truthy(asc):
        return xa_std_sms_loop(xa_std_sms_pass_asc(runs, None), None)
    else:
        return xa_std_sms_loop(xa_std_sms_pass_desc(runs, None), True)

# Chunks a string key list into pre-sorted ascending 4-element runs to skip the first two merge passes.
def xa_std_sms_runs4(ks, acc):
    if (ks is None):
        return acc
    else:
        a = head(ks)
        t1 = tail(ks)
        if (t1 is None):
            return cons(ks, acc)
        else:
            b = head(t1)
            t2 = tail(t1)
            if (t2 is None):
                return cons((ks if (xa_std_cmp_str(a, b) <= 0) else cons(b, cons(a, None))), acc)
            else:
                c = head(t2)
                t3 = tail(t2)
                if (t3 is None):
                    return cons(xa_std_sort3_str(a, b, c, ks), acc)
                else:
                    return xa_std_sms_runs4(tail(t3), cons(xa_std_sort4_str(a, b, c, head(t3)), acc))

# Sorts an all-string key list of length >= 5 using zero-reverse 2-run merge for 5..8 keys and 4-run merge sort above.
def xa_std_sort_str_keys(a, b, c, d, r4):
    e = head(r4)
    t5 = tail(r4)
    if (t5 is None):
        return xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), r4, None)
    else:
        f = head(t5)
        t6 = tail(t5)
        if (t6 is None):
            return xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), (r4 if (xa_std_cmp_str(e, f) >= 0) else cons(f, cons(e, None))), None)
        else:
            g = head(t6)
            t7 = tail(t6)
            if (t7 is None):
                return xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), xa_std_sort3_str_desc(e, f, g), None)
            elif (tail(t7) is None):
                return xa_std_sms_merge_desc(xa_std_sort4_str_desc(a, b, c, d), xa_std_sort4_str_desc(e, f, g, head(t7)), None)
            else:
                return xa_std_sms_loop(xa_std_sms_runs4(r4, cons(xa_std_sort4_str(a, b, c, d), None)), True)

# Compares two pairs directly with eq and string fast paths before falling back to the iterative worklist.
def xa_std_cmp_pair(a, b):
    if al_eq(a, b):
        return 0
    else:
        ah = head(a)
        bh = head(b)
        if al_eq(ah, bh):
            at = tail(a)
            bt = tail(b)
            if al_eq(at, bt):
                return 0
            elif (stringp(at) and stringp(bt)):
                return xa_std_cmp_str(at, bt)
            else:
                return xa_std_kcmp_loop(cons(cons(at, bt), None))
        elif (stringp(ah) and stringp(bh)):
            c = xa_std_cmp_str(ah, bh)
            if al_num_eq(c, 0):
                return xa_std_kcmp_loop(cons(cons(tail(a), tail(b)), None))
            else:
                return c
        else:
            return xa_std_kcmp_loop(cons(cons(ah, bh), cons(cons(tail(a), tail(b)), None)))

# Compares equal-length vectors from index i with eq and string fast paths, falling back to the iterative worklist.
def xa_std_cmp_vec_at(a, b, i, n):
    if (i >= n):
        return 0
    else:
        av = al_vec_ref(a, i)
        bv = al_vec_ref(b, i)
        next = al_wrap((i + 1))
        if al_eq(av, bv):
            return xa_std_cmp_vec_at(a, b, next, n)
        elif (stringp(av) and stringp(bv)):
            c = xa_std_cmp_str(av, bv)
            if al_num_eq(c, 0):
                return xa_std_cmp_vec_at(a, b, next, n)
            else:
                return c
        else:
            return xa_std_kcmp_loop(xa_std_push_elems(a, b, al_wrap((n - 1)), None))

# Compares two vectors directly by length then elements without rank decoration overhead.
def xa_std_cmp_vec(a, b):
    if al_eq(a, b):
        return 0
    else:
        la = al_len(a)
        lb = al_len(b)
        if (la < lb):
            return -1
        elif (la > lb):
            return 1
        else:
            return xa_std_cmp_vec_at(a, b, 0, la)

# Merges two same-rank undecorated runs of direction dir (1 asc / -1 desc) into a reversed-direction run.
def xa_std_rms_merge(r, a, b, acc, dir):
    if (a is None):
        return xa_std_ms_rev_onto(b, acc)
    elif (b is None):
        return xa_std_ms_rev_onto(a, acc)
    elif al_truthy((
        lambda c:
            (al_bool((c <= 0)) if al_num_eq(dir, 1) else al_bool((c >= 0)))
    )((xa_std_cmp_pair(head(a), head(b)) if al_num_eq(r, 5) else (xa_std_cmp_vec(head(a), head(b)) if al_num_eq(r, 6) else (xa_std_cmp_num(head(a), head(b)) if al_num_eq(r, 0) else xa_std_cmp_f64(head(a), head(b))))))):
        return xa_std_rms_merge(r, tail(a), b, cons(head(a), acc), dir)
    else:
        return xa_std_rms_merge(r, a, tail(b), cons(head(b), acc), dir)

# Merges adjacent pairs of undecorated same-rank runs in one bottom-up pass.
def xa_std_rms_pass(r, runs, dir, acc):
    if (runs is None):
        return acc
    elif (tail(runs) is None):
        return cons(reverse(head(runs)), acc)
    else:
        return xa_std_rms_pass(r, tail(tail(runs)), dir, cons(xa_std_rms_merge(r, head(runs), head(tail(runs)), None, dir), acc))

# Alternates bottom-up merge passes over same-rank runs until one ascending list remains.
def xa_std_rms_loop(r, runs, dir):
    if (tail(runs) is None):
        if al_num_eq(dir, 1):
            return head(runs)
        else:
            return reverse(head(runs))
    else:
        return xa_std_rms_loop(r, xa_std_rms_pass(r, runs, dir, None), al_wrap((0 - dir)))

# Pairs raw keys into descending 2-element runs to skip pass 1 of undecorated same-rank merge sort.
def xa_std_rms_pairs(r, ks, acc):
    if (ks is None):
        return acc
    else:
        a = head(ks)
        t1 = tail(ks)
        if (t1 is None):
            return cons(ks, acc)
        else:
            b = head(t1)
            c = (xa_std_cmp_pair(a, b) if al_num_eq(r, 5) else (xa_std_cmp_vec(a, b) if al_num_eq(r, 6) else (xa_std_cmp_num(a, b) if al_num_eq(r, 0) else xa_std_cmp_f64(a, b))))
            return xa_std_rms_pairs(r, tail(t1), cons(([b, a] if (c <= 0) else [a, b]), acc))

# Sorts a homogeneous same-rank bucket without allocating decoration tuples.
def xa_std_sort_rank(r, ks):
    if ((ks is None) or (tail(ks) is None)):
        return ks
    else:
        return xa_std_rms_loop(r, xa_std_rms_pairs(r, ks, None), -1)

# Concatenates two sorted rank buckets without copying when either side is empty.
def xa_std_cat_bucket(a, b):
    if (a is None):
        return b
    elif (b is None):
        return a
    else:
        return append(a, b)

# Partitions mixed keys by canonical type rank in one pass, sorts each non-empty bucket undecorated, and joins them.
def xa_std_bucket_loop(ks, b0, b1, b2, b3, b4, b5, b6, b7):
    if (ks is None):
        __th_1 = (b7 if ((b7 is None) or (tail(b7) is None)) else xa_std_sort_decorated(b7))
        __th_2 = xa_std_cat_bucket(xa_std_sort_rank(6, b6), __th_1)
        __th_3 = xa_std_cat_bucket(xa_std_sort_rank(5, b5), __th_2)
        __th_4 = xa_std_cat_bucket(b4, __th_3)
        __th_5 = xa_std_cat_bucket((b3 if ((b3 is None) or (tail(b3) is None)) else xa_std_sort_decorated(b3)), __th_4)
        __th_6 = xa_std_cat_bucket(xa_std_sort_keys(b2), __th_5)
        __th_7 = xa_std_cat_bucket(xa_std_sort_rank(1, b1), __th_6)
        return xa_std_cat_bucket(xa_std_sort_rank(0, b0), __th_7)
    else:
        k = head(ks)
        rest = tail(ks)
        if stringp(k):
            return xa_std_bucket_loop(rest, b0, b1, cons(k, b2), b3, b4, b5, b6, b7)
        elif numberp(k):
            return xa_std_bucket_loop(rest, cons(k, b0), b1, b2, b3, b4, b5, b6, b7)
        elif symbolp(k):
            return xa_std_bucket_loop(rest, b0, b1, b2, cons(k, b3), b4, b5, b6, b7)
        elif pairp(k):
            return xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, cons(k, b5), b6, b7)
        elif vecp(k):
            return xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, b5, cons(k, b6), b7)
        elif (k is None):
            return xa_std_bucket_loop(rest, b0, b1, b2, b3, cons(k, b4), b5, b6, b7)
        elif f64p(k):
            return xa_std_bucket_loop(rest, b0, cons(k, b1), b2, b3, b4, b5, b6, b7)
        else:
            return xa_std_bucket_loop(rest, b0, b1, b2, b3, b4, b5, b6, cons(k, b7))

# Runtime hook (xfn___xa_sort_keys) sorting raw HAMT map-keys into deterministic canonical order.
def xa_std_sort_keys(ks):
    if (ks is None):
        return None
    else:
        t1 = tail(ks)
        if (t1 is None):
            return ks
        else:
            a = head(ks)
            b = head(t1)
            t2 = tail(t1)
            if (t2 is None):
                return xa_std_sort2(a, b, ks)
            else:
                c = head(t2)
                t3 = tail(t2)
                if (t3 is None):
                    if (stringp(a) and stringp(b) and stringp(c)):
                        return xa_std_sort3_str(a, b, c, ks)
                    else:
                        return xa_std_bucket_loop(ks, None, None, None, None, None, None, None, None)
                else:
                    d = head(t3)
                    t4 = tail(t3)
                    if (t4 is None):
                        if (stringp(a) and stringp(b) and stringp(c) and stringp(d)):
                            return xa_std_sort4_str(a, b, c, d)
                        else:
                            return xa_std_bucket_loop(ks, None, None, None, None, None, None, None, None)
                    elif (stringp(a) and stringp(b) and stringp(c) and stringp(d) and al_truthy(xa_std_all_str_p(t4))):
                        return xa_std_sort_str_keys(a, b, c, d, t4)
                    else:
                        return xa_std_bucket_loop(ks, None, None, None, None, None, None, None, None)

