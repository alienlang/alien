# [Alien pure view (python) | 766 fns, 0 structs | 71 effectful]
# effects: sys-exec=26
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

# Hygienic Result short-circuiting binders for (cons t val) / (cons nil err).
# macro
def xao_let_ok(bnds, *body):
    if (bnds is None):
        if (body is None):
            return None
        elif (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xao-let-ok"), tail(bnds), *body]]]]

# Hygienic Result short-circuiting binder that invokes a custom error handler on failure.
# macro
def xao_let_ok_or(err_fn, bnds, *body):
    if (bnds is None):
        if (body is None):
            return None
        elif (tail(body) is None):
            return head(body)
        else:
            return [sym("progn"), *body]
    else:
        b = head(bnds)
        return [sym("let"), [[sym("res#"), nth(1, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [err_fn, [sym("cdr"), sym("res#")]], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xao-let-ok-or"), err_fn, tail(bnds), *body]]]]

# Checked fixnum binary constant-folding helper (single-eval, zero capture).
# macro
def xao_fold_fx_bin(op, a, b):
    return [sym("let"), [[sym("a#"), a], [sym("b#"), b]], [sym("if"), [sym("and"), [sym("xao-fixnum-fits"), sym("a#")], [sym("xao-fixnum-fits"), sym("b#")]], [sym("xao-fold-fixnum-result"), [op, sym("a#"), sym("b#")]], [sym("cons"), None, None]]]

# Concise law builder: quotes name, vars, lhs, rhs, fwd-pure, bwd-pure.
# macro
def xao_def_law(name, is_bidi, vars, lhs, rhs, *opts):
    fp = al_list_head_or(opts, None)
    bp = (head(tail(opts)) if (pairp(opts) and pairp(tail(opts))) else None)
    fr = (nth(2, opts) if (pairp(opts) and pairp(tail(opts)) and pairp(tail(tail(opts)))) else None)
    br = (
        nth(3, opts)
        if (pairp(opts) and
            pairp(tail(opts)) and
            pairp(tail(tail(opts))) and
            pairp(tail(tail(tail(opts)))))
        else None
    )
    return [sym("xao-make-law-ex"), [sym("quote"), name], is_bidi, [sym("quote"), vars], [sym("quote"), lhs], [sym("quote"), rhs], [sym("quote"), fp], [sym("quote"), bp], fr, br]

# Eager self-test runner (runs every form without short-circuiting) + kept check.
# macro
def xao_all_pass(*forms):
    if (forms is None):
        return [sym("not"), None]
    elif (tail(forms) is None):
        return head(forms)
    else:
        return [sym("let"), [[sym("ok#"), head(forms)], [sym("rest#"), [sym("xao-all-pass"), *tail(forms)]]], [sym("and"), sym("ok#"), sym("rest#")]]

# Self-test helper asserting that an expression survives optimization unchanged.
# macro
def xao_st_kept(name, expr, laws):
    return [sym("let"), [[sym("e#"), expr]], [sym("xao-st-check-opt"), name, sym("e#"), sym("e#"), laws]]

# Discovered pure macro (via alien-fmt --discover-macros)
# Check that a form is a proper list of an exact length.
# macro
def xao_list_len_eq(xs, n):
    return [sym("fx="), [sym("xao-proper-list-len"), xs], n]

# List of strings.
type XaoStrList = list[str]

# List of symbols.
type XaoSymList = list[str]

# List of integer e-node / e-class IDs.
type XaoIntList = list[int]

# List of rewrite guard requirements ((var . kind) pairs).
type XaoReqList = list[tuple[str, str]]

# Set of string keys (type parameter scopes, seen theorem/binder names, visited module paths).
type XaoStrSet = dict[str, bool]

# Unique linear builder for string sets.
type XaoUniqStrSet = dict[str, bool]

# Set of symbol keys (built-in law names, relevant ops, impure functions, macro names).
type XaoSymSet = dict[str, bool]

# Unique linear builder for symbol sets.
type XaoUniqSymSet = dict[str, bool]

# Lexical/top-level shadow set: key present means the name is not the builtin; value `t` marks a genuine value
# binding, `'type` a struct/ADT type name that names no runtime value (referencing it traps).
type XaoShadowSet = dict[Any, Any]

# Unique linear builder for lexical/top-level shadow sets (same `t` vs `'type` value convention).
type XaoUniqShadowSet = dict[Any, Any]

# Set of integer node/class IDs (reduced markers, visited extraction classes).
type XaoIntSet = dict[int, bool]

# Unique linear builder for integer ID sets.
type XaoUniqIntSet = dict[int, bool]

# Union-find parent table mapping e-node/e-class IDs to parent IDs.
type XaoIntMap = dict[int, int]

# Unique linear builder for union-find parent tables.
type XaoUniqIntMap = dict[int, int]

# Substitution environment mapping pattern variable symbols to e-class/e-node IDs.
type XaoSymIntMap = dict[str, int]

# Unique linear builder for pattern-variable-to-ID environments.
type XaoUniqSymIntMap = dict[str, int]

# Symbol-keyed map to strings (Lean 4 certificate variable-to-term environment).
type XaoSymStrMap = dict[str, str]

# Symbol-keyed map to arbitrary values (known int/fix/list var info, sexp substitution envs, pred envs).
type XaoSymAnyMap = dict[str, Any]

# Name-indexed map of compiled rewrite law vectors.
type XaoLawMap = dict[str, list[Any]]

# Unique linear builder for name-indexed law maps.
type XaoUniqLawMap = dict[str, list[Any]]

# E-graph raw node table mapping e-node IDs to node-data vectors.
type XaoRawTable = dict[int, list[Any]]

# E-graph hash-cons table mapping canonical e-nodes to canonical e-node IDs.
type XaoHconsMap = dict[Any, int]

# Unique linear builder for e-graph hash-cons tables.
type XaoUniqHconsMap = dict[Any, int]

# E-graph class membership table mapping root class IDs to member node ID lists.
type XaoClassMap = dict[int, XaoIntList]

# Unique linear builder for e-graph class membership tables.
type XaoUniqClassMap = dict[int, XaoIntList]

# Operator index mapping operator symbols to lists of canonical e-node IDs.
type XaoOpnidsMap = dict[str, XaoIntList]

# Unique linear builder for operator-to-node-ID indices.
type XaoUniqOpnidsMap = dict[str, XaoIntList]

# Operator index mapping operator symbols to lists of directed rewrite rule vectors.
type XaoOpRulesMap = dict[str, list[list[Any]]]

# Sparse extraction costs for graphs too large for the packed table.
type XaoSparseCosts = dict[int, tuple[int, int]]

# Unique builder preserves the same cost and node tie-breaks beyond the packed capacity.
type XaoUniqSparseCosts = dict[int, tuple[int, int]]

# Proof-graph adjacency table mapping e-node IDs to incident edge records.
type XaoAdjMap = dict[int, list[list[Any]]]

# Unique linear builder for proof-graph adjacency tables.
type XaoUniqAdjMap = dict[int, list[list[Any]]]

# BFS parent table mapping visited e-node IDs to (parent-nid . (fwd-p . edge)) records.
type XaoBfsParMap = dict[int, tuple[int, tuple[bool, list[Any]]]]

# Unique linear builder for BFS parent tables.
type XaoUniqBfsParMap = dict[int, tuple[int, tuple[bool, list[Any]]]]

# Module export table mapping lowercased module names to exported shadow symbol sets.
type XaoModExports = dict[str, XaoShadowSet]

# CLI options map keyed by option name strings.
type XaoOptsMap = dict[str, Any]

# Write text to stdout without duplicating a trailing newline.
# !caps: !io
def xao_write_stdout(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif al_num_eq(al_at(s, -1), 10):
        return print(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return print(s)

# Write text to stderr, falling back to stdout if /dev/stderr is absent.
# !caps: (!io !fs)
def xao_write_stderr(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif (not (sys_stat("/dev/stderr") is None)):
        if al_num_eq(al_at(s, -1), 10):
            return print_err(al_sub(s, 0, al_wrap((n - 1))))
        else:
            return print_err(s)
    else:
        return xao_write_stdout(s)

# Report a fatal xa_opt CLI error to stderr and return exit code 1.
# !caps: (!io !fs)
def xao_err(msg: str) -> int:
    xao_write_stderr(("xa_opt: error: " + msg + "\n"))
    return 1

# Tail-recursively prepend reversed list elements onto a tail (proper list or dotted atom) without stack growth.
def xao_rev_append(rxs, tail_2):
    if (rxs is None):
        return tail_2
    else:
        return xao_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Concatenate two proper lists in O(n) via tail-recursive reverse-append.
def xao_append_fast[A](xs: list[A], ys: list[A]) -> list[A]:
    return xao_rev_append(reverse(xs), ys)

# Check that a value is a proper list whose every element satisfies a checked predicate.
def xao_proper_list_all_p(xs, pred: Callable[[Any], bool]) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(pred(head(xs)))):
        return xao_proper_list_all_p(tail(xs), pred)
    else:
        return None

# Tail-recursive proper-list length counter returning -1 on dotted lists.
def xao_proper_list_len_loop(xs, acc: int) -> int:
    if (xs is None):
        return acc
    elif pairp(xs):
        return xao_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Return the length of a proper list, or -1 if the value is improper/dotted.
def xao_proper_list_len(xs) -> int:
    return xao_proper_list_len_loop(xs, 0)

# Return true if a value is a non-nil symbol.
def xao_non_nil_sym_p(x) -> bool:
    return (symbolp(x) and al_bool((not (x is None))))

# Verify that every element of a proper list is a symbol (used for law variable lists).
def xao_all_symbols_p(xs) -> bool:
    return xao_proper_list_all_p(xs, symbolp)

# Verify that every element of a proper list is a non-nil symbol (for function and type parameter headers).
def xao_all_non_nil_syms_p(xs) -> bool:
    return xao_proper_list_all_p(xs, xao_non_nil_sym_p)

# Return true if a symbol is a valid effect parameter (!e, not a builtin cap, !pure, or unique base).
def xao_eparam_sym_p(x) -> bool:
    return (
        (
            lambda raw:
                (
                    (
                        (
                            lambda low:
                                (
                                    al_bool((not al_truthy(xao_cap_name_valid_p(low)))) and
                                    (al_bool((not al_equal(low, "pure"))) and al_bool((not al_truthy(xao_type_fbip_base_p(low)))))
                                )
                        )(string_downcase(al_sub(raw, 1, al_len(raw))))
                        if al_num_eq(al_at(raw, 0), 33)
                        else None
                    )
                    if (al_len(raw) > 1)
                    else None
                )
        )(str(x))
        if al_truthy(xao_non_nil_sym_p(x))
        else None
    )

# Validate generic type and effect parameter symbols in a function header, rejecting empty, duplicate, and invalid ! names.
def xao_fn_hdr_params_valid_loop(xs, seen) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    else:
        p = head(xs)
        if (not al_truthy(xao_non_nil_sym_p(p))):
            return None
        else:
            low = string_downcase(str(p))
            if al_num_eq(al_len(low), 0):
                return None
            elif (low in seen):
                return None
            elif (al_num_eq(al_at(low, 0), 33) and (not al_truthy(xao_eparam_sym_p(p)))):
                return None
            else:
                return xao_fn_hdr_params_valid_loop(tail(xs), map_put(seen, low, True))

# Tail-recursively extract either value type params (want-eff=nil) or effect params (want-eff=t) from a header tail.
def xao_fn_hdr_filter_params_loop(xs, want_eff: bool, acc):
    if (xs is None):
        return reverse(acc)
    else:
        p = head(xs)
        is_eff = xao_sym_bang_p(p)
        return xao_fn_hdr_filter_params_loop(tail(xs), want_eff, (cons(p, acc) if al_eq(is_eff, want_eff) else acc))

# Validate a def/def-/defun/defun-local header: a non-empty symbol or (name p1 ...) of unique type/effect params.
def xao_fn_hdr_valid_p(hdr):
    if (al_truthy(xao_non_nil_sym_p(hdr)) and (al_len(str(hdr)) > 0)):
        return True
    elif (pairp(hdr) and
        al_truthy(xao_proper_list_p(hdr)) and
        al_truthy(xao_non_nil_sym_p(head(hdr))) and
        (al_len(str(head(hdr))) > 0) and
        pairp(tail(hdr)) and
        al_truthy(xao_fn_hdr_params_valid_loop(tail(hdr), {}))):
        return True
    else:
        return None

# Extract the function name symbol from a plain or parameterized (name p1 ...) function header, or nil if invalid.
def xao_fn_hdr_name(hdr):
    if al_truthy(xao_fn_hdr_valid_p(hdr)):
        if pairp(hdr):
            return head(hdr)
        else:
            return hdr
    else:
        return None

# Extract value type parameters (excluding !e effect params) from a parameterized function header, or nil.
def xao_fn_hdr_tparams(hdr):
    if (pairp(hdr) and al_truthy(xao_fn_hdr_valid_p(hdr))):
        return xao_fn_hdr_filter_params_loop(tail(hdr), None, None)
    else:
        return None

# Extract !e effect parameters from a parameterized function header, or nil.
def xao_fn_hdr_eparams(hdr):
    if (pairp(hdr) and al_truthy(xao_fn_hdr_valid_p(hdr))):
        return xao_fn_hdr_filter_params_loop(tail(hdr), True, None)
    else:
        return None

# Prepend an element onto a list only if not already present (preserving membership uniqueness).
def xao_add_uniq_elem[A](x: A, xs: list[A]) -> list[A]:
    if al_truthy(member(x, xs)):
        return xs
    else:
        return cons(x, xs)

# Prepend a symbol onto a list only if not already present.
def xao_add_uniq_sym(s: str, xs: XaoSymList) -> XaoSymList:
    return xao_add_uniq_elem(s, xs)

# Check whether an integer falls within Alien's signed 61-bit tagged fixnum range.
def xao_fixnum_fits(n):
    return (numberp(n) and (al_bool((n >= -1152921504606846976)) and al_bool((n <= 1152921504606846975))))

# Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
# !caps: !io
def xao_ms_since(t0):
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return al_div(dt, 1000000)

# Format a nanosecond duration as milliseconds with one decimal place.
def xao_format_ms(dt_ns):
    safe_dt = (0 if (dt_ns < 0) else dt_ns)
    tenths = al_div((safe_dt + 50000), 100000)
    whole = al_div(tenths, 10)
    frac = (tenths % 10)
    return (str(whole) + "." + str(frac))

# Accumulate an unsigned decimal integer from ASCII digit bytes, returning nil on invalid bytes.
def xao_parse_uint_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xao_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        else:
            return None

# Parse a non-empty unsigned decimal string for CLI integer flags (--iters, --node-cap).
def xao_parse_uint(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    else:
        return xao_parse_uint_loop(s, 0, n, 0)

# Find the index of the final '/' byte in a path string, or -1 if none.
def xao_last_slash(s, i):
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xao_last_slash(s, al_wrap((i - 1)))

# Return the parent directory of a file path (used to locate sibling imported modules).
def xao_dirname(path):
    n = al_len(path)
    idx = xao_last_slash(path, al_wrap((n - 1)))
    if (idx < 0):
        return "."
    elif al_num_eq(idx, 0):
        return "/"
    else:
        return al_sub(path, 0, idx)

# Join a directory path and filename with a single slash separator.
def xao_path_join(dir, name):
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, -1), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Return true if path exists and is not a directory according to sys-stat.
# !caps: !fs-ro
def xao_regular_file_p(path):
    st = sys_stat(path)
    return (al_bool((not (st is None))) and al_bool((not al_truthy(nth(3, st)))))

# Stat a path safely under xa-try, returning #(ok stat) on success or #(err msg) on I/O errors (EACCES/ELOOP).
# !caps: (!fs-ro !try)
def xao_try_stat(path: str):
    return xa_try((lambda : sys_stat(path)))

# Probe whether path is an existing regular file, returning t, nil, or 'err on a stat I/O failure.
# !caps: (!fs-ro !try)
def xao_mod_file_probe(path: str):
    r = xao_try_stat(path)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return sym("err")
    else:
        st = al_at(r, 1)
        return (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 32768)))

# Return true if path exists and is a regular file (S_IFREG) according to sys-stat.
# !caps: (!fs-ro !try)
def xao_mod_file_p(path: str) -> bool:
    return al_eq(xao_mod_file_probe(path), True)

# Return true if path exists and is a directory according to sys-stat, failing closed on stat I/O errors.
# !caps: (!fs-ro !try)
def xao_dir_p(path: str) -> bool:
    r = xao_try_stat(path)
    if (not al_eq(al_at(r, 0), sym("ok"))):
        return None
    else:
        st = al_at(r, 1)
        return (al_bool((not (st is None))) and al_bool((not (nth(3, st) is None))))

# Byte-scan loop checking for ASCII control bytes (< 32 or 127) in CLI paths.
def xao_has_bad_path_ctrl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if ((c < 32) or al_num_eq(c, 127)):
            return True
        else:
            return xao_has_bad_path_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a CLI path contains ASCII control bytes.
def xao_has_bad_path_ctrl_p(s: str) -> bool:
    return xao_has_bad_path_ctrl_loop(s, 0, al_len(s))

# Validate every --lib-dir entry is non-empty, control-char-free, and an existing directory; return nil or an error message.
# !caps: (!fs-ro !try)
def xao_validate_lib_dirs(dirs: XaoStrList) -> Any:
    if (dirs is None):
        return None
    else:
        ld = head(dirs)
        if (al_num_eq(al_len(ld), 0) or al_truthy(xao_has_bad_path_ctrl_p(ld))):
            return ("--lib-dir is invalid: " + ld)
        elif (not al_truthy(xao_dir_p(ld))):
            return ("--lib-dir is not an existing directory: " + ld)
        else:
            return xao_validate_lib_dirs(tail(dirs))

# Return true if path is a regular file with at least one execute permission bit set.
# !caps: !fs-ro
def xao_executable_p(path):
    st = sys_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Push vector elements in reverse index order onto an explicit traversal stack.
def xao_push_vec_elems[A](v: list[A], idx: int, stk: list[A]) -> list[A]:
    if (idx < 0):
        return stk
    else:
        return xao_push_vec_elems(v, al_wrap((idx - 1)), cons(al_at(v, idx), stk))

# Count atom children directly and queue only nested lists, treating a dotted tail as another atom.
def xao_ast_size_spine(xs, stk, acc: int) -> int:
    if (xs is None):
        return xao_ast_size_loop(stk, acc)
    elif (not pairp(xs)):
        return xao_ast_size_loop(stk, al_wrap((acc + 1)))
    else:
        e = head(xs)
        if (pairp(e) and (not al_eq(head(e), sym("quote")))):
            return xao_ast_size_spine(tail(xs), cons(e, stk), acc)
        else:
            return xao_ast_size_spine(tail(xs), stk, al_wrap((acc + 1)))

# Count queued, unquoted lists without allocating worklist cells for their atoms.
def xao_ast_size_loop(stk, acc: int) -> int:
    if (stk is None):
        return acc
    else:
        return xao_ast_size_spine(head(stk), tail(stk), acc)

# Compute the AST node count of a single expression for cost and stats reporting.
def xao_ast_size(expr) -> int:
    if (pairp(expr) and (not al_eq(head(expr), sym("quote")))):
        return xao_ast_size_spine(expr, None, 0)
    else:
        return 1

# Sum AST node counts across a list of top-level forms.
def xao_prog_ast_size_loop(forms, acc):
    if (forms is None):
        return acc
    else:
        return xao_prog_ast_size_loop(tail(forms), al_wrap((acc + xao_ast_size(head(forms)))))

# Compute total AST node count across an entire program for --stats.
def xao_prog_ast_size(forms):
    return xao_prog_ast_size_loop(forms, 0)

# f64 literals. The e-graph hash-conses leaves with `equal`, which identifies 0.0 with -0.0 (and never matches NaN), so
# a raw f64 atom would let two different literals share one e-class. Literals are therefore carried through the
# optimizer as the pure private call (%f64 "<canonical text>") -- distinct text, distinct leaf -- and turned back into
# f64 atoms by xao-fl-dec before anything is printed. No built-in law rewrites an f64 expression: every arithmetic law
# demands a proven fixnum/integer operand, and the folder only folds integer literals.
def xao_fl_enc(s):
    return [sym("%f64"), f64_to_str(f64(s))]

# Recognize the internal (%f64 "<text>") wrapper used to keep float leaves distinct in the e-graph.
def xao_fl_form_p(x):
    return (
        pairp(x) and
        (
            al_eq(head(x), sym("%f64")) and
            (pairp(tail(x)) and (stringp(head(tail(x))) and al_bool((tail(tail(x)) is None))))
        )
    )

# The encoding must be unforgeable: user symbols whose name starts with "%f64" are escaped by inserting a "~" after that
# prefix ("%f64" -> "%f64~", "%f64~" -> "%f64~~", "%f64x" -> "%f64~x"), so the bare symbol %f64 (and the print-time
# sentinels %f64pinf / %f64ninf) can only ever come from the encoder itself. Escaping is injective and undone on decode.
def xao_f64_pfx_p(n, k):
    return (
        stringp(n) and
        (
            al_bool((al_len(n) >= k)) and
            (
                al_bool(al_num_eq(al_at(n, 0), 37)) and
                (
                    al_bool(al_num_eq(al_at(n, 1), 102)) and
                    (
                        al_bool(al_num_eq(al_at(n, 2), 54)) and
                        (
                            al_bool(al_num_eq(al_at(n, 3), 52)) and
                            (al_bool(al_num_eq(k, 4)) or al_bool(al_num_eq(al_at(n, 4), 126)))
                        )
                    )
                )
            )
        )
    )

# Fast byte-scan helper looking for any `%f64` substring starting at `i` via `bytes-find-byte` on `'%'`.
def xao_str_has_f64_pfx_loop(s, i, n):
    if (al_wrap((i + 4)) > n):
        return None
    else:
        hit = bytes_find_byte(s, i, 37)
        if ((hit < 0) or (al_wrap((hit + 4)) > n)):
            return None
        elif (al_num_eq(al_at(s, al_wrap((hit + 1))), 102) and
            al_num_eq(al_at(s, al_wrap((hit + 2))), 54) and
            al_num_eq(al_at(s, al_wrap((hit + 3))), 52)):
            return True
        else:
            return xao_str_has_f64_pfx_loop(s, al_wrap((hit + 1)), n)

# Quick pre-check for whether serialized text contains `%f64` so the print-mode float fixup pass can be skipped when absent.
def xao_str_has_f64_pfx_p(s):
    return xao_str_has_f64_pfx_loop(s, 0, al_len(s))

# Escape user symbols starting with "%f64" by inserting '~' so the internal float wrapper is unforgeable.
def xao_esc_sym(x):
    n = str(x)
    if al_truthy(xao_f64_pfx_p(n, 4)):
        return string_to_symbol(("%f64~" + al_sub(n, 4, al_len(n))))
    else:
        return x

# Undo the "%f64~" escape on user symbols when decoding ASTs back to external form.
def xao_unesc_sym(x):
    n = str(x)
    if al_truthy(xao_f64_pfx_p(n, 5)):
        return string_to_symbol(("%f64" + al_sub(n, 5, al_len(n))))
    else:
        return x

# Decoders. mode 1 ("compare"): real f64 atoms (inf included), symbols unescaped -- equals the compiler reader's output.
# mode 0 ("print"): +-inf become the symbols %f64pinf / %f64ninf and escaped symbols stay escaped; xao-format-out then
# prints and rewrites those tokens to the literals 1e999 / -1e999 (format-program would print a bare, unreadable inf).
def xao_fl_lit(text, mode):
    if (al_num_eq(mode, 0) and al_equal(text, "inf")):
        return sym("%f64pinf")
    elif (al_num_eq(mode, 0) and al_equal(text, "-inf")):
        return sym("%f64ninf")
    else:
        return f64(text)

# Check whether any element of a vector AST node requires float-wrapper decoding or `%f64~` symbol unescaping.
def xao_needs_dec_vec_p(v, i, mode):
    if (i < 0):
        return None
    elif al_truthy(xao_needs_dec_loop([al_at(v, i)], mode)):
        return True
    else:
        return xao_needs_dec_vec_p(v, al_wrap((i - 1)), mode)

# Worklist scan checking whether an AST contains any `%f64` float wrapper (or escaped `%f64~` symbol in compare mode) so unchanged trees avoid rebuilding.
def xao_needs_dec_loop(stk, mode):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if al_truthy(xao_fl_form_p(x)):
            return True
        elif pairp(x):
            return xao_needs_dec_loop(cons(head(x), cons(tail(x), rem)), mode)
        elif vecp(x):
            if al_truthy(xao_needs_dec_vec_p(x, al_wrap((al_len(x) - 1)), mode)):
                return True
            else:
                return xao_needs_dec_loop(rem, mode)
        elif (al_num_eq(mode, 1) and symbolp(x) and al_truthy(xao_f64_pfx_p(str(x), 5))):
            return True
        else:
            return xao_needs_dec_loop(rem, mode)

# Decode (%f64 ...) wrappers and escaped symbols across a proper or dotted list.
def xao_fl_dec_list(x, acc, mode):
    if al_truthy(xao_fl_form_p(x)):
        return xao_rev_append(acc, xao_fl_lit(head(tail(x)), mode))
    elif pairp(x):
        return xao_fl_dec_list(tail(x), cons(xao_fl_dec_m_core(head(x), mode), acc), mode)
    else:
        return xao_rev_append(acc, xao_fl_dec_m_core(x, mode))

# Decode (%f64 ...) wrappers and escaped symbols across every element of a vector literal.
def xao_fl_dec_vec(v, i, acc, mode):
    if (i < 0):
        return vec(*acc)
    else:
        return xao_fl_dec_vec(v, al_wrap((i - 1)), cons(xao_fl_dec_m_core(al_at(v, i), mode), acc), mode)

# Recursively decode `(%f64 <text>)` wrappers back into `f64` literals (or print sentinels) and unescape `%f64~` symbols in compare mode.
def xao_fl_dec_m_core(x, mode):
    if al_truthy(xao_fl_form_p(x)):
        return xao_fl_lit(head(tail(x)), mode)
    elif pairp(x):
        return xao_fl_dec_list(x, None, mode)
    elif vecp(x):
        return xao_fl_dec_vec(x, al_wrap((al_len(x) - 1)), None, mode)
    elif (al_num_eq(mode, 1) and symbolp(x)):
        return xao_unesc_sym(x)
    else:
        return x

# Recursively decode internal float wrappers and symbol escapes in compare (1) or print (0) mode.
def xao_fl_dec_m(x, mode):
    if al_truthy(xao_needs_dec_loop([x], mode)):
        return xao_fl_dec_m_core(x, mode)
    else:
        return x

# Decode an optimizer AST back into compiler-equivalent S-expressions with real f64 atoms.
def xao_fl_dec(x):
    return xao_fl_dec_m(x, 1)

# ---- print-back: format-program on the print-mode tree, then a string/|sym|-aware token rewrite ----
# Return true if a byte delimits S-expression atoms during print-back token fixup.
def xao_tok_delim_p(c):
    return (
        al_bool(al_num_eq(c, 32)) or
        (
            al_bool(al_num_eq(c, 9)) or
            (
                al_bool(al_num_eq(c, 10)) or
                (
                    al_bool(al_num_eq(c, 13)) or
                    (
                        al_bool(al_num_eq(c, 40)) or
                        (
                            al_bool(al_num_eq(c, 41)) or
                            (
                                al_bool(al_num_eq(c, 59)) or
                                (
                                    al_bool(al_num_eq(c, 34)) or
                                    (al_bool(al_num_eq(c, 39)) or (al_bool(al_num_eq(c, 44)) or al_bool(al_num_eq(c, 96))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Advance past a line comment up to the terminating newline or end of text.
def xao_skip_comment(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_num_eq(al_at(s, i), 10):
        return i
    else:
        return xao_skip_comment(s, al_wrap((i + 1)), n)

# Scan forward to the next delimiter byte to isolate one printed atom token.
def xao_tok_end(s, i, n):
    if ((i < n) and (not al_truthy(xao_tok_delim_p(al_at(s, i))))):
        return xao_tok_end(s, al_wrap((i + 1)), n)
    else:
        return i

# Scan past a double-quoted string literal (honoring backslash escapes) during print-back fixup.
def xao_str_end(s, i, n):
    if (i >= n):
        return n
    elif al_num_eq(al_at(s, i), 92):
        return xao_str_end(s, al_wrap((i + 2)), n)
    elif al_num_eq(al_at(s, i), 34):
        return al_wrap((i + 1))
    else:
        return xao_str_end(s, al_wrap((i + 1)), n)

# Scan past a |...| bar-quoted symbol (honoring backslash escapes), returning -1 if unterminated.
def xao_bar_end(s, i, n):
    if (i >= n):
        return -1
    elif al_num_eq(al_at(s, i), 92):
        return xao_bar_end(s, al_wrap((i + 2)), n)
    elif al_num_eq(al_at(s, i), 124):
        return al_wrap((i + 1))
    else:
        return xao_bar_end(s, al_wrap((i + 1)), n)

# Rewrite print-mode inf sentinels to readable 1e999/-1e999 literals and unescape %f64~ atoms.
def xao_rewrite_atom(tok):
    if al_equal(tok, "%f64pinf"):
        return "1e999"
    elif al_equal(tok, "%f64ninf"):
        return "-1e999"
    elif al_truthy(xao_f64_pfx_p(tok, 5)):
        return ("%f64" + al_sub(tok, 5, al_len(tok)))
    else:
        return tok

# Append the pending unmodified source slice followed by a rewritten token into the string-builder accumulator.
def xao_fixup_flush(s, start, end, repl, acc):
    acc1 = (cons(al_sub(s, start, end), acc) if (end > start) else acc)
    return cons(repl, acc1)

# String- and |sym|-aware post-pass rewriting print-mode float sentinels without altering literal text.
def xao_fixup_loop(s, i, n, start, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(start, 0)):
            return s
        else:
            acc1 = (cons(al_sub(s, start, n), acc) if (start < n) else acc)
            return bytes_concat(reverse(acc1))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return xao_fixup_loop(s, xao_str_end(s, al_wrap((i + 1)), n), n, start, acc)
        elif al_num_eq(c, 59):
            return xao_fixup_loop(s, xao_skip_comment(s, al_wrap((i + 1)), n), n, start, acc)
        elif al_num_eq(c, 124):
            e = xao_bar_end(s, al_wrap((i + 1)), n)
            if (e < 0):
                return xao_fixup_loop(s, n, n, start, acc)
            elif ((al_wrap((e - i)) >= 7) and
                al_num_eq(al_at(s, al_wrap((i + 1))), 37) and
                al_num_eq(al_at(s, al_wrap((i + 2))), 102) and
                al_num_eq(al_at(s, al_wrap((i + 3))), 54) and
                al_num_eq(al_at(s, al_wrap((i + 4))), 52) and
                al_num_eq(al_at(s, al_wrap((i + 5))), 126)):
                repl = ("|%f64" + al_sub(s, al_wrap((i + 6)), al_wrap((e - 1))) + "|")
                return xao_fixup_loop(s, e, n, e, xao_fixup_flush(s, start, i, repl, acc))
            else:
                return xao_fixup_loop(s, e, n, start, acc)
        elif al_truthy(xao_tok_delim_p(c)):
            return xao_fixup_loop(s, al_wrap((i + 1)), n, start, acc)
        elif al_num_eq(c, 37):
            e = xao_tok_end(s, i, n)
            tok = al_sub(s, i, e)
            rtok = xao_rewrite_atom(tok)
            if al_eq(rtok, tok):
                return xao_fixup_loop(s, e, n, start, acc)
            else:
                return xao_fixup_loop(s, e, n, e, xao_fixup_flush(s, start, i, rtok, acc))
        else:
            return xao_fixup_loop(s, xao_tok_end(s, i, n), n, start, acc)

# Render optimized AST forms to readable Alien source with exact f64 and escaped-symbol round-tripping.
def xao_format_out(forms):
    txt = format_program(xao_fl_dec_m(forms, 0))
    if al_truthy(xao_str_has_f64_pfx_p(txt)):
        return xao_fixup_loop(txt, 0, al_len(txt), 0, None)
    else:
        return txt

# Reader: the compiler's own builtin parse-lisp (authoritative: |...| symbols, strings, comments, #( ), quotes, dots and
# f64 literals all tokenize exactly as the compiler does). f64 atoms are then carried as (%f64 "text") leaves (see above).
def xao_needs_enc_vec_p(v, i, check_sym):
    if (i < 0):
        return None
    elif al_truthy(xao_needs_enc_loop([al_at(v, i)], check_sym)):
        return True
    else:
        return xao_needs_enc_vec_p(v, al_wrap((i - 1)), check_sym)

# Worklist scan checking whether an AST contains any `f64` value (or `%f64`-prefixed symbol when `check-sym` is set) so float-free trees skip encoding.
def xao_needs_enc_loop(stk, check_sym):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if pairp(x):
            return xao_needs_enc_loop(cons(head(x), cons(tail(x), rem)), check_sym)
        elif f64p(x):
            return True
        elif (al_truthy(check_sym) and symbolp(x)):
            if al_truthy(xao_f64_pfx_p(str(x), 4)):
                return True
            else:
                return xao_needs_enc_loop(rem, check_sym)
        elif vecp(x):
            if al_truthy(xao_needs_enc_vec_p(x, al_wrap((al_len(x) - 1)), check_sym)):
                return True
            else:
                return xao_needs_enc_loop(rem, check_sym)
        else:
            return xao_needs_enc_loop(rem, check_sym)

# Encode raw f64 atoms and %f64-prefixed symbols across proper and dotted lists after parsing.
def xao_enc_list(x, acc):
    if pairp(x):
        return xao_enc_list(tail(x), cons(xao_enc_core(head(x)), acc))
    else:
        return xao_rev_append(acc, (xao_fl_enc(x) if f64p(x) else xao_enc_core(x)))

# Encode raw f64 atoms and %f64-prefixed symbols across every element of a parsed vector.
def xao_enc_vec(v, i, acc):
    if (i < 0):
        return vec(*acc)
    else:
        return xao_enc_vec(v, al_wrap((i - 1)), cons(xao_enc_core(al_at(v, i)), acc))

# Recursively wrap `f64` literals as `(%f64 <text>)` and escape `%f64`-prefixed user symbols so floats stay exact and unforgeable in the e-graph.
def xao_enc_core(x):
    if pairp(x):
        return xao_enc_list(x, None)
    elif vecp(x):
        return xao_enc_vec(x, al_wrap((al_len(x) - 1)), None)
    elif f64p(x):
        return [sym("%f64"), f64_to_str(x)]
    elif symbolp(x):
        return xao_esc_sym(x)
    else:
        return x

# Encode an AST for e-graph rewriting only when a fast pre-scan finds floats or (if `check-sym`) `%f64`-prefixed symbols.
def xao_enc_with_hint(x, check_sym):
    if al_truthy(xao_needs_enc_loop([x], check_sym)):
        return xao_enc_core(x)
    else:
        return x

# Walk parsed S-expressions to wrap f64 atoms in (%f64 text) and escape colliding %f64 symbols.
def xao_enc(x):
    return xao_enc_with_hint(x, True)

# Unquoted dotted code (a . b) is not a program the optimizer can walk: return the first offending form, else nil.
def xao_proper_list_p(l):
    if (l is None):
        return True
    elif pairp(l):
        return xao_proper_list_p(tail(l))
    else:
        return None

# Push the elements of a list onto the improper-check worklist as (form . qq-depth) items.
def xao_improper_push(xs, d: int, stk):
    if pairp(xs):
        return xao_improper_push(tail(xs), d, cons(cons(head(xs), d), stk))
    else:
        return stk

# Push the elements of a vector (quasiquote templates evaluate unquotes inside #(...)) at qq depth d.
def xao_improper_push_vec(v, i: int, d: int, stk):
    if (i < 0):
        return stk
    else:
        return xao_improper_push_vec(v, al_wrap((i - 1)), d, cons(cons(al_at(v, i), d), stk))

# True when a code list spine is proper and does not end in an encoded dotted float tail (the reader's (a . 1.5)).
def xao_code_spine_ok_p(l) -> bool:
    if (l is None):
        return True
    elif (not pairp(l)):
        return None
    elif al_truthy(xao_fl_form_p(l)):
        return None
    else:
        return xao_code_spine_ok_p(tail(l))

# Accept a defmacro parameter list that is proper or ends in a dotted rest symbol `(a . rest)`, as the compiler does
# (an encoded dotted float tail `(a . 1.5)` is not a rest symbol).
def xao_macro_params_ok_p(ps):
    if (ps is None):
        return True
    elif al_truthy(xao_fl_form_p(ps)):
        return None
    elif pairp(ps):
        return xao_macro_params_ok_p(tail(ps))
    else:
        return (symbolp(ps) and al_bool((not al_eq(ps, True))))

# Push case/match/recv-match clauses as code while skipping their data slots (case keys, match patterns); a
# recv-match `((:after ms) ...)` head is code. Returns the new worklist, or (nil . clause) for a malformed clause.
def xao_improper_push_clauses(cls, kind: str, stk):
    if (not pairp(cls)):
        return cons(True, stk)
    elif (not pairp(head(cls))):
        return xao_improper_push_clauses(tail(cls), kind, stk)
    else:
        cl = head(cls)
        after_p = (
            al_eq(kind, sym("recv-match")) and
            (
                pairp(head(cl)) and
                (symbolp(head(head(cl))) and al_equal(string_downcase(str(head(head(cl)))), ":after"))
            )
        )
        if (not al_truthy(xao_code_spine_ok_p(cl))):
            return cons(None, cl)
        else:
            return xao_improper_push_clauses(tail(cls), kind, xao_improper_push((cl if al_truthy(after_p) else tail(cl)), 0, stk))

# Check one quasiquote template node at depth d >= 1: dotted data is fine, (unquote x) at depth 1 is code again.
def xao_improper_qq(x, d: int, rest, macros: Any):
    hd = head(x)
    if al_eq(hd, sym("quasiquote")):
        if al_truthy(xao_code_spine_ok_p(tail(x))):
            return xao_improper_loop(xao_improper_push(tail(x), al_wrap((d + 1)), rest), macros)
        else:
            return x
    elif (al_eq(hd, sym("unquote")) or al_eq(hd, sym("unquote-splicing"))):
        if al_truthy(xao_code_spine_ok_p(tail(x))):
            return xao_improper_loop(xao_improper_push(tail(x), al_wrap((d - 1)), rest), macros)
        else:
            return x
    else:
        return xao_improper_loop(cons(cons(head(x), d), cons(cons(tail(x), d), rest)), macros)

# Iterative worklist of (form . qq-depth) items: depth 0 is code where dotted lists are rejected, depth > 0 is
# quasiquote template data (dotted allowed). Data slots are skipped: quote, case keys, match patterns, defmacro rest
# params and the arguments of calls headed by a name in `macros`.
def xao_improper_loop(stack, macros: Any):
    if (stack is None):
        return None
    else:
        it = head(stack)
        x = head(it)
        d = tail(it)
        rest = tail(stack)
        if vecp(x):
            return xao_improper_loop((xao_improper_push_vec(x, al_wrap((al_len(x) - 1)), d, rest) if (d > 0) else rest), macros)
        elif (not pairp(x)):
            return xao_improper_loop(rest, macros)
        elif al_truthy(xao_fl_form_p(x)):
            return xao_improper_loop(rest, macros)
        elif (d > 0):
            return xao_improper_qq(x, d, rest, macros)
        elif al_eq(head(x), sym("quote")):
            if al_truthy(xao_code_spine_ok_p(tail(x))):
                return xao_improper_loop(rest, macros)
            else:
                return x
        elif al_eq(head(x), sym("quasiquote")):
            return xao_improper_qq(x, 0, rest, macros)
        elif (al_eq(head(x), sym("defmacro")) and
            al_truthy(xao_code_spine_ok_p(x)) and
            pairp(tail(x)) and
            pairp(tail(tail(x)))):
            if al_truthy(xao_macro_params_ok_p(nth(2, x))):
                return xao_improper_loop(xao_improper_push(tail(tail(tail(x))), 0, rest), macros)
            else:
                return nth(2, x)
        elif (al_eq(head(x), sym("case")) or
            al_eq(head(x), sym("match")) or
            al_eq(head(x), sym("recv-match"))):
            if (not al_truthy(xao_code_spine_ok_p(x))):
                return x
            else:
                recv = al_eq(head(x), sym("recv-match"))
                stk1 = (cons(cons(head(tail(x)), 0), rest) if ((not al_truthy(recv)) and pairp(tail(x))) else rest)
                pc = xao_improper_push_clauses((tail(x) if al_truthy(recv) else (tail(tail(x)) if pairp(tail(x)) else None)), head(x), stk1)
                if al_truthy(head(pc)):
                    return xao_improper_loop(tail(pc), macros)
                else:
                    return tail(pc)
        elif (symbolp(head(x)) and al_truthy(xao_reader_macro_p(head(x), macros))):
            if al_truthy(xao_code_spine_ok_p(x)):
                return xao_improper_loop(rest, macros)
            else:
                return x
        else:
            return xao_improper_walk(x, rest, x, macros)

# Traverse one code list spine looking for a non-nil dotted tail outside quote.
def xao_improper_walk(l, rest, whole, macros: Any):
    if pairp(l):
        if al_truthy(xao_fl_form_p(l)):
            return whole
        else:
            return xao_improper_walk(tail(l), cons(cons(head(l), 0), rest), whole, macros)
    elif (l is None):
        return xao_improper_loop(rest, macros)
    else:
        return whole

# Return the first improper (dotted) code form in a program treating calls to `macros` as data, or nil if none.
def xao_improper_code_m(forms: list[Any], macros: Any):
    return xao_improper_loop(xao_improper_push(forms, 0, None), macros)

# Return the first unquoted improper (dotted) code form in a program (no macro knowledge), or nil if none.
def xao_improper_code(forms):
    return xao_improper_code_m(forms, {})

# the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
def xao_lc_first(msg):
    if (stringp(msg) and (al_len(msg) > 0)):
        return (string_downcase(al_sub(msg, 0, 1)) + al_sub(msg, 1, al_len(msg)))
    else:
        return msg

# Parse Alien source via pure builtin try-parse-lisp and encode f64 leaves for the e-graph.
def xao_parse_lisp(src: str) -> tuple[bool, Any]:
    r = try_parse_lisp(src)
    if al_eq(al_at(r, 0), sym("ok")):
        return cons(True, xao_enc_with_hint(al_at(r, 1), al_bool((bytes_find_byte(src, 0, 37) >= 0))))
    else:
        return cons(None, xao_lc_first(al_at(r, 1)))

# Thread-last (->>) step heads the compiler's xa-mac-thread-bad-head-p rejects (One Reader parity; a bound `t` is a
# valid step, only `nil` is refused separately).
def xao_thread_bad_head_p(hn: str) -> bool:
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
                                                                                                                                                        (al_equal(hn, "unquote") or (al_equal(hn, "unquote-splicing") or al_equal(hn, "defmacro")))
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Validate ->> steps across a list of expressions, returning the first error string or nil.
def xao_check_thread_list(xs, macros: Any):
    if (xs is None):
        return None
    else:
        err = xao_check_thread_expr(head(xs), macros)
        if (err is None):
            return xao_check_thread_list(tail(xs), macros)
        else:
            return err

# Validate ->> steps inside unquoted expressions nested within a quasiquoted vector literal.
def xao_check_thread_qq_vec(v, i: int, n: int, depth: int, macros: Any):
    if (i >= n):
        return None
    else:
        err = xao_check_thread_qq(al_at(v, i), depth, macros)
        if (err is None):
            return xao_check_thread_qq_vec(v, al_wrap((i + 1)), n, depth, macros)
        else:
            return err

# Validate ->> steps inside unquoted expressions nested within a quasiquoted list.
def xao_check_thread_qq_list(xs, depth: int, macros: Any):
    if (xs is None):
        return None
    else:
        err = xao_check_thread_qq(head(xs), depth, macros)
        if (err is None):
            return xao_check_thread_qq_list(tail(xs), depth, macros)
        else:
            return err

# Track quasiquote nesting depth and validate ->> forms only when unquoted back to depth 0.
def xao_check_thread_qq(e, depth: int, macros: Any):
    if vecp(e):
        return xao_check_thread_qq_vec(e, 0, al_len(e), depth, macros)
    elif (not pairp(e)):
        return None
    elif al_truthy(xao_fl_form_p(e)):
        return None
    elif (symbolp(head(e)) and al_eq(head(e), sym("quasiquote"))):
        if al_truthy(xao_proper_list_p(tail(e))):
            return xao_check_thread_qq_list(tail(e), al_wrap((depth + 1)), macros)
        else:
            return None
    elif (symbolp(head(e)) and
        (al_eq(head(e), sym("unquote")) or al_eq(head(e), sym("unquote-splicing")))):
        if al_truthy(xao_proper_list_p(tail(e))):
            if (depth <= 1):
                return xao_check_thread_list(tail(e), macros)
            else:
                return xao_check_thread_qq_list(tail(e), al_wrap((depth - 1)), macros)
        else:
            return None
    else:
        err = xao_check_thread_qq(head(e), depth, macros)
        if (err is None):
            return xao_check_thread_qq(tail(e), depth, macros)
        else:
            return err

# Validate every pipeline step of a ->> form against forbidden heads and malformed step shapes. The compiler never
# macro-expands a step head, so step arguments are code even when the head names a macro.
def xao_check_thread_steps(steps, macros: Any):
    if (steps is None):
        return None
    else:
        st = head(steps)
        if symbolp(st):
            if ((st is None) or al_truthy(xao_thread_bad_head_p(string_downcase(str(st))))):
                return ("Invalid ->> step: " + format_sexp(xao_fl_dec(st)))
            else:
                return xao_check_thread_steps(tail(steps), macros)
        elif (pairp(st) and (not al_truthy(xao_fl_form_p(st))) and al_truthy(xao_proper_list_p(st))):
            shd = head(st)
            if ((pairp(shd) and (not al_truthy(xao_fl_form_p(shd)))) or
                (symbolp(shd) and
                    (not (shd is None)) and
                    (not al_truthy(xao_thread_bad_head_p(string_downcase(str(shd))))))):
                err = xao_check_thread_list(st, macros)
                if (err is None):
                    return xao_check_thread_steps(tail(steps), macros)
                else:
                    return err
            else:
                return ("Invalid ->> step: " + format_sexp(xao_fl_dec(st)))
        else:
            return ("Invalid ->> step: " + format_sexp(xao_fl_dec(st)))

# Validate ->> steps in the RHS expressions of let/let*/par-let bindings.
def xao_check_thread_bnds(bnds, macros: Any):
    if (bnds is None):
        return None
    else:
        b = head(bnds)
        if (pairp(b) and al_truthy(xao_proper_list_p(b)) and al_num_eq(xao_proper_list_len(b), 2)):
            err = xao_check_thread_expr(head(tail(b)), macros)
            if (err is None):
                return xao_check_thread_bnds(tail(bnds), macros)
            else:
                return err
        else:
            return xao_check_thread_bnds(tail(bnds), macros)

# Validate ->> steps across all clauses of a cond form.
def xao_check_thread_cond(cls, macros: Any):
    if (cls is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl))):
            err = xao_check_thread_list(cl, macros)
            if (err is None):
                return xao_check_thread_cond(tail(cls), macros)
            else:
                return err
        else:
            return xao_check_thread_cond(tail(cls), macros)

# Validate ->> steps across case branch bodies while skipping match key lists.
def xao_check_thread_case(cls, macros: Any):
    if (cls is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl))):
            err = xao_check_thread_list(tail(cl), macros)
            if (err is None):
                return xao_check_thread_case(tail(cls), macros)
            else:
                return err
        else:
            return xao_check_thread_case(tail(cls), macros)

# Validate ->> steps across match :when guards and clause bodies while skipping patterns.
def xao_check_thread_match(cls, macros: Any):
    if (cls is None):
        return None
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl))):
            rest = tail(cl)
            if (symbolp(head(rest)) and
                al_equal(string_downcase(str(head(rest))), ":when") and
                pairp(tail(rest)) and
                pairp(tail(tail(rest)))):
                err = xao_check_thread_expr(head(tail(rest)), macros)
                if (err is None):
                    err2 = xao_check_thread_list(tail(tail(rest)), macros)
                    if (err2 is None):
                        return xao_check_thread_match(tail(cls), macros)
                    else:
                        return err2
                else:
                    return err
            else:
                err = xao_check_thread_list(rest, macros)
                if (err is None):
                    return xao_check_thread_match(tail(cls), macros)
                else:
                    return err
        else:
            return xao_check_thread_match(tail(cls), macros)

# Validate ->> steps across recv-match timeout expressions, :when guards, and branch bodies.
def xao_check_thread_recv(cls, macros: Any):
    if (cls is None):
        return None
    else:
        cl = head(cls)
        if (not (pairp(cl) and al_truthy(xao_proper_list_p(cl)))):
            return xao_check_thread_recv(tail(cls), macros)
        elif (pairp(head(cl)) and
            symbolp(head(head(cl))) and
            al_truthy((
                lambda kw:
                    (al_equal(kw, ":after") or al_equal(kw, ":timeout"))
            )(string_downcase(str(head(head(cl))))))):
            err = (xao_check_thread_expr(head(tail(head(cl))), macros) if pairp(tail(head(cl))) else None)
            if (err is None):
                err2 = xao_check_thread_list(tail(cl), macros)
                if (err2 is None):
                    return xao_check_thread_recv(tail(cls), macros)
                else:
                    return err2
            else:
                return err
        else:
            err = xao_check_thread_match([cl], macros)
            if (err is None):
                return xao_check_thread_recv(tail(cls), macros)
            else:
                return err

# Validate ->> forms recursively within an expression, respecting quoting and special binding forms; the
# arguments of a known macro call are unevaluated syntax handed to the macro, so they are never checked.
def xao_check_thread_expr(expr, macros: Any):
    if (not pairp(expr)):
        return None
    elif al_truthy(xao_fl_form_p(expr)):
        return None
    elif (not al_truthy(xao_proper_list_p(expr))):
        return None
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xao_check_thread_list(expr, macros)
        elif al_truthy(xao_reader_macro_p(hd, macros)):
            return None
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return None
            elif al_equal(hn, "quasiquote"):
                if pairp(args):
                    return xao_check_thread_qq(head(args), 1, macros)
                else:
                    return None
            elif al_equal(hn, "->>"):
                if (args is None):
                    return "Syntax error: ->> requires at least 1 argument"
                else:
                    err = xao_check_thread_expr(head(args), macros)
                    if (err is None):
                        return xao_check_thread_steps(tail(args), macros)
                    else:
                        return err
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                pairp(args) and
                al_truthy(xao_proper_list_p(head(args)))):
                err = xao_check_thread_bnds(head(args), macros)
                if (err is None):
                    return xao_check_thread_list(tail(args), macros)
                else:
                    return err
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and pairp(args) and pairp(tail(args))):
                err = xao_check_thread_expr(head(tail(args)), macros)
                if (err is None):
                    return xao_check_thread_list(tail(tail(args)), macros)
                else:
                    return err
            elif (al_equal(hn, "lambda") and pairp(args)):
                rest = tail(args)
                if (pairp(rest) and
                    symbolp(head(rest)) and
                    al_equal(string_downcase(str(head(rest))), "->") and
                    pairp(tail(rest)) and
                    pairp(tail(tail(rest)))):
                    return xao_check_thread_list(tail(tail(rest)), macros)
                else:
                    return xao_check_thread_list(rest, macros)
            elif al_equal(hn, "cond"):
                return xao_check_thread_cond(args, macros)
            elif (al_equal(hn, "case") and pairp(args)):
                err = xao_check_thread_expr(head(args), macros)
                if (err is None):
                    return xao_check_thread_case(tail(args), macros)
                else:
                    return err
            elif (al_equal(hn, "match") and pairp(args)):
                err = xao_check_thread_expr(head(args), macros)
                if (err is None):
                    return xao_check_thread_match(tail(args), macros)
                else:
                    return err
            elif al_equal(hn, "recv-match"):
                return xao_check_thread_recv(args, macros)
            else:
                return xao_check_thread_list(args, macros)

# Validate ->> steps inside inline parameter refinement predicates.
def xao_check_thread_params(ps, macros: Any):
    if (ps is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and al_truthy(xao_proper_list_p(p)) and al_num_eq(xao_proper_list_len(p), 3)):
            err = xao_check_thread_expr(nth(2, p), macros)
            if (err is None):
                return xao_check_thread_params(tail(ps), macros)
            else:
                return err
        else:
            return xao_check_thread_params(tail(ps), macros)

# Validate ->> steps in a defun tail with in-scope type/effect params: at most one `-> ret` (its refinement predicate
# checked) and one capability slot are skipped exactly like xao-split-def-parts, then the whole remaining tail is code.
def xao_check_thread_def_rest_with_eff(rest, tpset, epset, macros: Any):
    has_ret = (
        pairp(rest) and
        (
            symbolp(head(rest)) and
            (
                al_equal(string_downcase(str(head(rest))), "->") and
                (pairp(tail(rest)) and pairp(tail(tail(rest))))
            )
        )
    )
    pred = (
        tail(xao_split_ret_refinement_with_eff(head(tail(rest)), tpset, epset))
        if al_truthy(has_ret)
        else None
    )
    err0 = (None if (pred is None) else xao_check_thread_expr(pred, macros))
    rem0 = (tail(tail(rest)) if al_truthy(has_ret) else rest)
    rem1 = (
        tail(rem0)
        if (pairp(rem0) and pairp(tail(rem0)) and al_truthy(xao_cap_slot_p(head(rem0))))
        else rem0
    )
    if (err0 is None):
        return xao_check_thread_list(rem1, macros)
    else:
        return err0

# Validate ->> steps in a defun tail without enclosing effect parameters.
def xao_check_thread_def_rest_with(rest, tpset, macros: Any):
    return xao_check_thread_def_rest_with_eff(rest, tpset, None, macros)

# Validate ->> steps across all top-level and module forms, skipping type/struct/data/import/export declarations
# and the unevaluated arguments of calls to the known macros in `macros`.
def xao_check_thread_top(forms, macros: Any):
    if (forms is None):
        return None
    else:
        f = head(forms)
        err = (xao_check_thread_expr(f, macros) if ((not pairp(f)) or (not al_truthy(xao_proper_list_p(f))) or (not symbolp(head(f)))) else (
            lambda hn:
                (None if (al_equal(hn, "struct") or
                    al_equal(hn, "defstruct") or
                    al_equal(hn, "data") or
                    al_equal(hn, "type") or
                    al_equal(hn, "import") or
                    al_equal(hn, "export")) else (xao_check_thread_top(tail(tail(f)), macros) if (al_equal(hn, "module") and pairp(tail(f))) else ((
                    lambda tpset:
                        (
                            lambda epset:
                                (
                                    lambda pe:
                                        (
                                            xao_check_thread_def_rest_with_eff(tail(tail(tail(f))), tpset, epset, macros)
                                            if (pe is None)
                                            else pe
                                        )
                                )(xao_check_thread_params(nth(2, f), macros))
                        )(xao_eparams_set(xao_fn_hdr_eparams(head(tail(f))), {}))
                )(xao_tparams_set(xao_fn_hdr_tparams(head(tail(f))), {})) if ((al_equal(hn, "def") or
                        al_equal(hn, "defun") or
                        al_equal(hn, "def-") or
                        al_equal(hn, "defun-local")) and
                    (xao_proper_list_len(f) >= 4) and
                    al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) and
                    al_truthy(xao_proper_list_p(nth(2, f)))) else (xao_check_thread_list(tail(tail(tail(f))), macros) if (al_equal(hn, "defmacro") and (xao_proper_list_len(f) >= 4)) else (xao_check_thread_list(tail(tail(tail(f))), macros) if ((al_equal(hn, "law") or al_equal(hn, "bidi-law") or al_equal(hn, "verify-theorem")) and
                    (xao_proper_list_len(f) >= 5)) else (xao_check_thread_expr(nth(2, f), macros) if (al_equal(hn, "defvar") and al_num_eq(xao_proper_list_len(f), 3)) else xao_check_thread_expr(f, macros)))))))
        )(string_downcase(str(head(f)))))
        if (err is None):
            return xao_check_thread_top(tail(forms), macros)
        else:
            return err

# Clean error message for the first improper (dotted) code form found by xao-improper-code-m.
def xao_improper_msg(bad) -> str:
    if (pairp(bad) and al_eq(head(bad), sym("quote"))):
        return "malformed quote: improper argument list"
    else:
        return ("improper (dotted) list outside quote: " + format_sexp(xao_fl_dec(bad)))

# The lenient reader treats every non-reserved symbol in the input as a possible macro head.
# Check that case on demand rather than collecting, sorting and filtering the whole symbol set.
def xao_reader_macro_p(hd, macros: Any) -> bool:
    if (macros is None):
        return (al_bool((not (hd is None))) and al_bool((not al_truthy(xao_macro_reserved_p(hd)))))
    else:
        return al_bool((hd in macros))

# Reader core: builtin parse plus a first, lenient dotted-code check (any non-reserved head may be a macro, so only
# special-form structure is checked), enough for import resolution to walk the forms safely.
def xao_parse_program_raw(src: str) -> tuple[bool, Any]:
    r = xao_parse_lisp(src)
    if (head(r) is None):
        return r
    else:
        bad = xao_improper_code_m(tail(r), None)
        if (bad is None):
            return r
        else:
            return cons(None, xao_improper_msg(bad))

# Names the compiler refuses as defmacro names (xa-umac-reserved-p), so a call headed by one is never a macro call.
def xao_macro_reserved_p(s) -> bool:
    hn = string_downcase(str(s))
    n = al_len(hn)
    return (
        al_equal(hn, "nil") or
        (
            al_equal(hn, "t") or
            (
                al_equal(hn, "quote") or
                (
                    al_equal(hn, "quasiquote") or
                    (
                        al_equal(hn, "unquote") or
                        (
                            al_equal(hn, "unquote-splicing") or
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
                                                                                                        al_equal(hn, "defmacro") or
                                                                                                        (
                                                                                                            al_equal(hn, "struct") or
                                                                                                            (
                                                                                                                al_equal(hn, "defstruct") or
                                                                                                                (
                                                                                                                    al_equal(hn, "data") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "module") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "import") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "export") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "law") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "bidi-law") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "verify-theorem") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "requires") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "ensures") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(hn, "decreases") or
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
                                                                                                                                                                                                    (al_bool((n >= 5)) and al_equal(al_sub(hn, 0, 5), "__xa_")) or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (al_bool((n >= 6)) and al_equal(al_sub(hn, 0, 6), "__xam_")) or
                                                                                                                                                                                                        (al_bool((n >= 7)) and al_equal(al_sub(hn, 0, 7), "xa-std-"))
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Post-resolution source checks (dotted code, then ->> shapes) outside macro-call arguments; returns an error or nil.
# When the guard keeps the program verbatim (unresolved import, external or local strict mode) any non-reserved head
# may be an unseen macro, so only special-form structure is checked.
def xao_check_res(forms: list[Any], src: str, res: list[Any]) -> Any:
    sc = xao_mg_scan_toplevel(forms, None, al_at(res, 0))
    fc = al_or(al_at(res, 1), lambda: al_or(al_at(res, 4), lambda: head(sc)))
    macros = (None if al_truthy(fc) else tail(sc))
    bad = (None if al_truthy(fc) else xao_improper_code_m(forms, macros))
    if (not (bad is None)):
        return xao_improper_msg(bad)
    elif (not (al_truthy(xao_str_contains_p(src, ">>")) or al_truthy(xao_str_contains_p(src, "|")))):
        return None
    else:
        return xao_check_thread_top(forms, macros)

# Program reader: like xao-parse-lisp, but unquoted dotted code and malformed ->> are clean errors. File-system
# free: in-file macros are known and any import counts as unresolved (the CLI uses xao-parse-program-file).
def xao_parse_program(src: str) -> tuple[bool, Any]:
    r = xao_parse_program_raw(src)
    if (head(r) is None):
        return r
    else:
        forms = tail(r)
        res = [
            xao_mg_collect(forms, None, None, {}),
            al_bool((not (xao_mg_imports(forms, None) is None))),
            None,
            None,
            None
        ]
        err = xao_check_res(forms, src, res)
        if (err is None):
            return r
        else:
            return cons(None, err)

# Conservative pure (non-effectful) allowlist: ops with no side effects,
# I/O, actor, JIT, or mutation. Totality / trap-freedom is tracked separately
# by xao-total-expr-p so partial pure ops (car, f32-vec-ref, *-get-or,
# list-head-or, try-parse-lisp, etc.) are never dropped or reordered across traps.
def xao_pure_op_p(sym_2):
    __xar_case_k = sym_2
    if al_equal(__xar_case_k, sym("+")):
        return True
    elif al_equal(__xar_case_k, sym("-")):
        return True
    elif al_equal(__xar_case_k, sym("*")):
        return True
    elif al_equal(__xar_case_k, sym("fx+")):
        return True
    elif al_equal(__xar_case_k, sym("fx-")):
        return True
    elif al_equal(__xar_case_k, sym("fx*")):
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
    elif al_equal(__xar_case_k, sym("eq")):
        return True
    elif al_equal(__xar_case_k, sym("equal")):
        return True
    elif al_equal(__xar_case_k, sym("not")):
        return True
    elif al_equal(__xar_case_k, sym("null")):
        return True
    elif al_equal(__xar_case_k, sym("pairp")):
        return True
    elif al_equal(__xar_case_k, sym("numberp")):
        return True
    elif al_equal(__xar_case_k, sym("stringp")):
        return True
    elif al_equal(__xar_case_k, sym("symbolp")):
        return True
    elif al_equal(__xar_case_k, sym("vecp")):
        return True
    elif al_equal(__xar_case_k, sym("mapp")):
        return True
    elif al_equal(__xar_case_k, sym("pidp")):
        return True
    elif al_equal(__xar_case_k, sym("cons")):
        return True
    elif al_equal(__xar_case_k, sym("list")):
        return True
    elif al_equal(__xar_case_k, sym("vec")):
        return True
    elif al_equal(__xar_case_k, sym("car")):
        return True
    elif al_equal(__xar_case_k, sym("cdr")):
        return True
    elif al_equal(__xar_case_k, sym("len")):
        return True
    elif al_equal(__xar_case_k, sym("length")):
        return True
    elif al_equal(__xar_case_k, sym("string-length")):
        return True
    elif al_equal(__xar_case_k, sym("vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("map-len")):
        return True
    elif al_equal(__xar_case_k, sym("map-get-or")):
        return True
    elif al_equal(__xar_case_k, sym("get-or")):
        return True
    elif al_equal(__xar_case_k, sym("vec-get-or")):
        return True
    elif al_equal(__xar_case_k, sym("pvec-get-or")):
        return True
    elif al_equal(__xar_case_k, sym("list-head-or")):
        return True
    elif al_equal(__xar_case_k, sym("try-parse-lisp")):
        return True
    elif al_equal(__xar_case_k, sym("f64")):
        return True
    elif al_equal(__xar_case_k, sym("%f64")):
        return True
    elif al_equal(__xar_case_k, sym("f64+")):
        return True
    elif al_equal(__xar_case_k, sym("f64-")):
        return True
    elif al_equal(__xar_case_k, sym("f64*")):
        return True
    elif al_equal(__xar_case_k, sym("f64<")):
        return True
    elif al_equal(__xar_case_k, sym("f64>")):
        return True
    elif al_equal(__xar_case_k, sym("f64=")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-make")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-from-list")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("f64-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-ref")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-set")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-dot")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-add")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-scale")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vec-sum")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-make")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vec-from-list")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vecp")):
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
    elif al_equal(__xar_case_k, sym("u8-vecp")):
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
    else:
        return None

# Return true if a symbol starts with '!' (capability tag or linear type sigil).
def xao_sym_bang_p(x):
    return (
        (lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Check whether a type annotation names an integer type (i64, int, or fixnum).
def xao_int_type_p(ty):
    return (
        (
            lambda s:
                (al_equal(s, "i64") or (al_equal(s, "int") or al_equal(s, "fixnum")))
        )(string_downcase(str(ty)))
        if symbolp(ty)
        else None
    )

# Check whether a type annotation names a list type (bare list or parameterized (list T)).
def xao_list_type_p(ty):
    return (
        (symbolp(ty) and al_equal(string_downcase(str(ty)), "list")) or
        (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), "list")))
    )

# Extract the bound variable symbol from an untyped or typed let/let* binding pair (rejecting `&rest` and malformed shapes).
def xao_bind_var_sym(b):
    if (not pairp(b)):
        return None
    elif (head(b) is None):
        return sym("__xa_nil_sym")
    elif (symbolp(head(b)) and (not al_truthy(xao_rest_kw_p(head(b))))):
        return head(b)
    elif (pairp(head(b)) and al_truthy(xao_list_len_eq(head(b), 2)) and (head(head(b)) is None)):
        return sym("__xa_nil_sym")
    elif (pairp(head(b)) and
        al_truthy(xao_list_len_eq(head(b), 2)) and
        symbolp(head(head(b))) and
        (not al_truthy(xao_rest_kw_p(head(head(b)))))):
        return head(head(b))
    else:
        return None

# Extract the optional type annotation from a typed let/let* binding pair.
def xao_bind_var_type(b):
    if (pairp(b) and pairp(head(b)) and pairp(tail(head(b))) and (tail(tail(head(b))) is None)):
        return head(tail(head(b)))
    else:
        return None

# Return true if a form is the `&rest` variadic parameter keyword symbol.
def xao_rest_kw_p(x) -> bool:
    return (al_equal(string_downcase(str(x)), "&rest") if al_truthy(xao_non_nil_sym_p(x)) else None)

# Return true if a declared type annotation is non-empty and not a plain integer type (i64, int, fixnum).
def xao_non_int_type_p(ty) -> bool:
    return (al_bool((not (ty is None))) and al_bool((not al_truthy(xao_int_type_p(ty)))))

# Extract the parameter symbol from a bare, typed, or refined function parameter spec, skipping `&rest`.
def xao_param_sym(p):
    if (p is None):
        return sym("__xa_nil_sym")
    elif al_truthy(xao_rest_kw_p(p)):
        return None
    elif symbolp(p):
        return p
    elif (pairp(p) and
        ((head(p) is None) or symbolp(head(p))) and
        (not al_truthy(xao_rest_kw_p(head(p)))) and
        pairp(tail(p)) and
        ((tail(tail(p)) is None) or (pairp(tail(tail(p))) and (tail(tail(tail(p))) is None)))):
        if (head(p) is None):
            return sym("__xa_nil_sym")
        else:
            return head(p)
    else:
        return None

# Extract the optional type annotation from a typed or refined function parameter spec.
def xao_param_type(p):
    if (pairp(p) and
        ((head(p) is None) or symbolp(head(p))) and
        (not al_truthy(xao_rest_kw_p(head(p)))) and
        pairp(tail(p)) and
        ((tail(tail(p)) is None) or (pairp(tail(tail(p))) and (tail(tail(tail(p))) is None)))):
        return head(tail(p))
    else:
        return None

# Record all parameter names from a parameter list into the lexical shadow map.
def xao_shadow_add_params(params: list[Any], shadow: XaoShadowSet) -> XaoShadowSet:
    if (params is None):
        return shadow
    else:
        ps = xao_param_sym(head(params))
        if (ps is None):
            return xao_shadow_add_params(tail(params), shadow)
        else:
            return xao_shadow_add_params(tail(params), map_put(shadow, ps, True))

# Record a list of bound variable symbols (including nil sentinel) into the lexical shadow map.
def xao_shadow_add_syms(syms: list[Any], shadow: XaoShadowSet) -> XaoShadowSet:
    if (syms is None):
        return shadow
    else:
        s = head(syms)
        if (s is None):
            return xao_shadow_add_syms(tail(syms), map_put(shadow, sym("__xa_nil_sym"), True))
        elif symbolp(s):
            return xao_shadow_add_syms(tail(syms), map_put(shadow, s, True))
        else:
            return xao_shadow_add_syms(tail(syms), shadow)

# Remove shadowed symbols from the known integer/list/non-int type environment.
def xao_intvars_del_syms(syms: list[Any], iv: XaoSymAnyMap) -> XaoSymAnyMap:
    if (syms is None):
        return iv
    else:
        s = head(syms)
        if symbolp(s):
            return xao_intvars_del_syms(tail(syms), map_del(iv, s))
        else:
            return xao_intvars_del_syms(tail(syms), iv)

# Mark setq-mutated symbols as `'non-int` so mutation invalidates integer/list facts and blocks i64 laws on reassigned variables.
def xao_intvars_del_mut_syms(syms: list[Any], iv: XaoSymAnyMap) -> XaoSymAnyMap:
    if (syms is None):
        return iv
    else:
        s = head(syms)
        if symbolp(s):
            return xao_intvars_del_mut_syms(tail(syms), map_put(iv, s, sym("non-int")))
        else:
            return xao_intvars_del_mut_syms(tail(syms), iv)

# Mark a list of newly bound pattern or binder symbols as `'non-int` in the type environment.
def xao_intvars_mark_non_int_syms(syms: list[Any], iv: XaoSymAnyMap) -> XaoSymAnyMap:
    if (syms is None):
        return iv
    else:
        s = head(syms)
        if symbolp(s):
            return xao_intvars_mark_non_int_syms(tail(syms), map_put(iv, s, sym("non-int")))
        else:
            return xao_intvars_mark_non_int_syms(tail(syms), iv)

# Remove parameter names from the known integer/list type environment on inner binder entry.
def xao_intvars_del_params(params: list[Any], iv: XaoSymAnyMap) -> XaoSymAnyMap:
    if (params is None):
        return iv
    else:
        ps = xao_param_sym(head(params))
        if (ps is None):
            return xao_intvars_del_params(tail(params), iv)
        else:
            return xao_intvars_del_params(tail(params), map_del(iv, ps))

# Tail-recursive binder parameter environment updater tracking `&rest` so both typed and bare rest params are marked `'non-int`.
def xao_intvars_update_binder_params_loop(params: list[Any], iv: XaoSymAnyMap, after_rest: bool) -> XaoSymAnyMap:
    if (params is None):
        return iv
    else:
        p = head(params)
        if al_truthy(xao_rest_kw_p(p)):
            return xao_intvars_update_binder_params_loop(tail(params), iv, True)
        else:
            ps = xao_param_sym(p)
            pt = xao_param_type(p)
            if (ps is None):
                return xao_intvars_update_binder_params_loop(tail(params), iv, after_rest)
            else:
                return xao_intvars_update_binder_params_loop(tail(params), (
                    map_put(iv, ps, sym("non-int"))
                    if (al_truthy(after_rest) or al_truthy(xao_non_int_type_p(pt)))
                    else map_del(iv, ps)
                ), after_rest)

# Update the type environment on lambda or bind/mv-let entry: drop outer facts and mark rest or non-int binders as `'non-int`.
def xao_intvars_update_binder_params(params: list[Any], iv: XaoSymAnyMap) -> XaoSymAnyMap:
    return xao_intvars_update_binder_params_loop(params, iv, None)

# Collect variable symbols bound by a match/recv-match pattern, skipping wildcards and literals. A bare
# top-level `else` clause head is the catch-all and binds nothing; an `else` nested in a pattern is a variable.
def xao_collect_match_pat_vars(pat, acc):
    if al_eq(pat, sym("else")):
        return acc
    else:
        return xao_collect_match_subpat_vars(pat, acc)

# Collect variable symbols bound by a (sub-)pattern, where every symbol except `_`, `nil` and `t` binds.
def xao_collect_match_subpat_vars(pat, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        if al_eq(pat, sym("_")):
            return acc
        else:
            return cons(pat, acc)
    elif pairp(pat):
        if (symbolp(head(pat)) and
            (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit")))):
            return acc
        else:
            return xao_collect_match_pat_vars_list(tail(pat), acc)
    else:
        return acc

# Collect bound pattern variables across a proper or dotted list of sub-patterns.
def xao_collect_match_pat_vars_list(pats, acc):
    if (pats is None):
        return acc
    elif pairp(pats):
        return xao_collect_match_pat_vars_list(tail(pats), xao_collect_match_subpat_vars(head(pats), acc))
    else:
        return xao_collect_match_subpat_vars(pats, acc)

# Iteratively scan expressions (skipping quote) for variables mutated by setq so type facts are invalidated.
def xao_collect_setq_vars_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if (not pairp(e)):
            return xao_collect_setq_vars_loop(rem, acc)
        else:
            hd = head(e)
            if (not symbolp(hd)):
                return xao_collect_setq_vars_loop(xao_push_vec_or_pair(e, rem), acc)
            elif (al_eq(hd, sym("setq")) and pairp(tail(e)) and symbolp(head(tail(e)))):
                return xao_collect_setq_vars_loop(xao_push_vec_or_pair(tail(tail(e)), rem), cons(head(tail(e)), acc))
            else:
                return xao_collect_setq_vars_loop(xao_push_vec_or_pair(tail(e), rem), acc)

# Push elements of a list or dotted pair onto an iterative traversal stack.
def xao_push_vec_or_pair(xs, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xao_push_vec_or_pair(tail(xs), cons(head(xs), stk))
    else:
        return cons(xs, stk)

# Collect all variable symbols targeted by setq anywhere within a single expression.
def xao_collect_setq_vars(expr, acc):
    return xao_collect_setq_vars_loop([expr], acc)

# Collect all variable symbols targeted by setq across a sequence of expressions.
def xao_collect_setq_vars_list(exprs, acc):
    return xao_collect_setq_vars_loop(xao_push_vec_or_pair(exprs, None), acc)

# Recognize built-in Alien type names to distinguish them from user-defined structs.
def xao_builtin_type_name_p(s):
    return (
        al_equal(s, "any") or
        (
            al_equal(s, "val") or
            (
                al_equal(s, "t") or
                (
                    al_equal(s, "nil") or
                    (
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
                                                                                                                al_equal(s, "pair") or
                                                                                                                (
                                                                                                                    al_equal(s, "list") or
                                                                                                                    (
                                                                                                                        al_equal(s, "fn") or
                                                                                                                        (
                                                                                                                            al_equal(s, "function") or
                                                                                                                            (
                                                                                                                                al_equal(s, "values") or
                                                                                                                                (
                                                                                                                                    al_equal(s, "struct") or
                                                                                                                                    (al_equal(s, "future") or (al_equal(s, "tuple") or (al_equal(s, "?") or al_equal(s, "or"))))
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Recognize container base types eligible for the ! uniqueness prefix.
def xao_type_fbip_base_p(s):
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

# Recognize built-in parameterized type constructors (vec, !vec, list, pvec, map, !map, pair, values, fn, struct, ?, tuple, future, pid, or).
def xao_builtin_type_ctor_p(s):
    return (
        al_equal(s, "vec") or
        (
            al_equal(s, "!vec") or
            (
                al_equal(s, "list") or
                (
                    al_equal(s, "pvec") or
                    (
                        al_equal(s, "map") or
                        (
                            al_equal(s, "!map") or
                            (
                                al_equal(s, "pair") or
                                (
                                    al_equal(s, "values") or
                                    (
                                        al_equal(s, "fn") or
                                        (
                                            al_equal(s, "struct") or
                                            (
                                                al_equal(s, "?") or
                                                (al_equal(s, "tuple") or (al_equal(s, "future") or (al_equal(s, "pid") or al_equal(s, "or"))))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Extract the effect-parameter set from either a bare `epset` map or a `(epset . aliases)` type context pair.
def xao_tctx_epset(tctx):
    if pairp(tctx):
        return head(tctx)
    else:
        return tctx

# Extract the type-alias map from a `(epset . aliases)` type context pair, or nil for a bare `epset` map.
def xao_tctx_aliases(tctx):
    if pairp(tctx):
        return tail(tctx)
    else:
        return None

# Build a compact `(epset . aliases)` type context pair (nil when both components are absent).
def xao_make_tctx(epset, aliases):
    if ((epset is None) and (aliases is None)):
        return None
    else:
        return cons(epset, aliases)

# Iterative worklist checking that an `(or ...)` union contains at least one non-nil member after flattening nested `(or ...)`.
def xao_or_has_non_nil_loop(stk) -> bool:
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (e is None):
            return xao_or_has_non_nil_loop(rem)
        elif (pairp(e) and
            al_truthy(xao_proper_list_p(e)) and
            symbolp(head(e)) and
            (not (head(e) is None)) and
            al_equal(string_downcase(str(head(e))), "or")):
            return xao_or_has_non_nil_loop(xao_append_fast(tail(e), rem))
        else:
            return True

# Return true if a union member list contains at least one non-nil type member (rejecting all-nil `(or nil nil)`).
def xao_or_has_non_nil_p(args) -> bool:
    return xao_or_has_non_nil_loop(args)

# Lowercase a list of type-parameter symbols into a string list for generic alias instantiation.
def xao_lower_syms_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xao_lower_syms_loop(tail(xs), cons(string_downcase(str(head(xs))), acc))

# Push type arguments onto an explicit validation worklist tagged with inner-argument context.
def xao_push_targs_tag[A, B](xs: list[A], tag: B, stk: list[tuple[A, B]]) -> list[tuple[A, B]]:
    if (xs is None):
        return stk
    else:
        return xao_push_targs_tag(tail(xs), tag, cons(cons(head(xs), tag), stk))

# Push type arguments onto the alias-aware validation worklist, preserving each item's subst, visiting set, and depth.
def xao_push_targs_ctx(xs, tag, subst, visiting, depth: int, stk):
    if (xs is None):
        return stk
    else:
        return xao_push_targs_ctx(tail(xs), tag, subst, visiting, depth, cons([head(xs), tag, subst, visiting, depth], stk))

# Convert a legacy `(expr . intarg)` stack list into alias-aware worklist entries.
def xao_lift_targs_stk(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        it = head(xs)
        return xao_lift_targs_stk(tail(xs), cons([head(it), tail(it), None, {}, 0], acc))

# Bind generic alias parameters to their concrete argument expressions, capturing the caller's substitution map per arg.
def xao_bind_alias_subst(aparams, args, caller_subst, acc):
    if ((aparams is None) and (args is None)):
        return cons(True, acc)
    elif ((aparams is None) or (args is None)):
        return cons(None, acc)
    else:
        return xao_bind_alias_subst(tail(aparams), tail(args), caller_subst, map_put(acc, head(aparams), cons(head(args), caller_subst)))

# Follow top-level `(type ...)` aliases (with cycle and depth guard) to test whether a type resolves to `list` or `(list T)`.
def xao_expand_alias_for_list_loop(ty, aliases, visiting, depth: int) -> bool:
    if al_truthy(xao_list_type_p(ty)):
        return True
    elif ((aliases is None) or (depth >= 32)):
        return None
    elif (symbolp(ty) and (not (ty is None))):
        s = string_downcase(str(ty))
        if ((s in visiting) or (not (s in aliases))):
            return None
        else:
            entry = aliases.get(s)
            if (head(entry) is None):
                return xao_expand_alias_for_list_loop(tail(entry), aliases, map_put(visiting, s, True), al_wrap((depth + 1)))
            else:
                return None
    elif (pairp(ty) and
        al_truthy(xao_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None))):
        s = string_downcase(str(head(ty)))
        argc = xao_proper_list_len(tail(ty))
        if ((s in visiting) or (not (s in aliases))):
            return None
        else:
            entry = aliases.get(s)
            if al_num_eq(argc, xao_proper_list_len(head(entry))):
                return xao_expand_alias_for_list_loop(tail(entry), aliases, map_put(visiting, s, True), al_wrap((depth + 1)))
            else:
                return None
    else:
        return None

# Return true when `ty` is directly a list type or expands via `aliases` to `list` or `(list T)`.
def xao_expand_alias_for_list_p(ty, aliases) -> bool:
    return xao_expand_alias_for_list_loop(ty, aliases, {}, 0)

# Return true if a lowercased name is reserved and cannot be redefined by `(type ...)`.
def xao_reserved_type_alias_name_p(s: str) -> bool:
    return al_or(
        xao_builtin_type_name_p(s),
        lambda: al_or(
            xao_builtin_type_ctor_p(s),
            lambda: (
                al_equal(s, "_") or
                (
                    al_equal(s, "data") or
                    (al_equal(s, "module") or (al_equal(s, "import") or al_equal(s, "type")))
                )
            )
        )
    )

# Explicit-stack validator checking well-formedness, arity, effect specs, and validation-only `(type ...)` alias expansion.
def xao_type_expr_loop_eff_ctx(stk, tpset, epset, allow_user, aliases):
    if (stk is None):
        return True
    else:
        item = head(stk)
        expr = al_at(item, 0)
        intarg = al_at(item, 1)
        subst = al_at(item, 2)
        visiting = al_at(item, 3)
        depth = al_at(item, 4)
        rem = tail(stk)
        if (expr is None):
            if al_eq(intarg, sym("or")):
                return xao_type_expr_loop_eff_ctx(rem, tpset, epset, allow_user, aliases)
            else:
                return None
        elif (symbolp(expr) and (not (expr is None))):
            s = string_downcase(str(expr))
            if ((not (subst is None)) and (s in subst)):
                if (depth >= 32):
                    return None
                else:
                    bnd = subst.get(s)
                    return xao_type_expr_loop_eff_ctx(cons([head(bnd), intarg, tail(bnd), visiting, al_wrap((depth + 1))], rem), tpset, epset, allow_user, aliases)
            elif ((al_len(s) >= 1) and al_num_eq(al_at(s, 0), 33)):
                if ((intarg is None) and
                    (al_len(s) > 1) and
                    al_truthy(xao_type_fbip_base_p(al_sub(s, 1, al_len(s))))):
                    return xao_type_expr_loop_eff_ctx(rem, tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_truthy(xao_builtin_type_name_p(s)):
                if (al_equal(s, "values") or
                    al_equal(s, "struct") or
                    al_equal(s, "t") or
                    al_equal(s, "nil") or
                    al_equal(s, "?") or
                    al_equal(s, "tuple") or
                    al_equal(s, "or")):
                    return None
                else:
                    return xao_type_expr_loop_eff_ctx(rem, tpset, epset, allow_user, aliases)
            elif ((not (tpset is None)) and (s in tpset)):
                return xao_type_expr_loop_eff_ctx(rem, tpset, epset, allow_user, aliases)
            elif ((not (aliases is None)) and (s in aliases)):
                if ((depth >= 32) or (s in visiting)):
                    return None
                else:
                    entry = aliases.get(s)
                    if (not (head(entry) is None)):
                        return None
                    else:
                        return xao_type_expr_loop_eff_ctx(cons([tail(entry), intarg, None, map_put(visiting, s, True), al_wrap((depth + 1))], rem), tpset, epset, allow_user, aliases)
            elif (al_truthy(allow_user) and
                (al_len(s) > 0) and
                (not al_equal(s, "_")) and
                (not al_equal(s, "data")) and
                (not al_equal(s, "module")) and
                (not al_equal(s, "import")) and
                (not al_equal(s, "type"))):
                return xao_type_expr_loop_eff_ctx(rem, tpset, epset, allow_user, aliases)
            else:
                return None
        elif (pairp(expr) and
            al_truthy(xao_proper_list_p(expr)) and
            symbolp(head(expr)) and
            (not (head(expr) is None))):
            hd = head(expr)
            s = string_downcase(str(hd))
            args = tail(expr)
            argc = xao_proper_list_len(args)
            if al_equal(s, "!vec"):
                if ((intarg is None) and al_num_eq(argc, 1)):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_equal(s, "!map"):
                if ((intarg is None) and al_num_eq(argc, 2)):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif (al_equal(s, "vec") or
                al_equal(s, "list") or
                al_equal(s, "pvec") or
                al_equal(s, "?") or
                al_equal(s, "future") or
                al_equal(s, "pid")):
                if al_num_eq(argc, 1):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_equal(s, "or"):
                if ((argc >= 2) and al_truthy(xao_or_has_non_nil_p(args))):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), sym("or"), subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif (al_equal(s, "map") or al_equal(s, "pair")):
                if al_num_eq(argc, 2):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_equal(s, "values"):
                if ((intarg is None) and (argc >= 1)):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_equal(s, "tuple"):
                if (argc >= 1):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_equal(s, "struct"):
                if (al_num_eq(argc, 1) and
                    symbolp(head(args)) and
                    (not (head(args) is None)) and
                    (al_len(str(head(args))) > 0) and
                    (not al_truthy(xao_sym_bang_p(head(args))))):
                    return xao_type_expr_loop_eff_ctx(rem, tpset, epset, allow_user, aliases)
                else:
                    return None
            elif al_equal(s, "fn"):
                if (al_num_eq(argc, 2) and al_truthy(xao_proper_list_p(head(args)))):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(head(args)), True, subst, visiting, depth, cons([head(tail(args)), True, subst, visiting, depth], rem)), tpset, epset, allow_user, aliases)
                elif (al_num_eq(argc, 3) and
                    al_truthy(xao_proper_list_p(head(args))) and
                    al_truthy(xao_valid_fn_eff_spec_p(nth(2, args), epset))):
                    return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(head(args)), True, subst, visiting, depth, cons([head(tail(args)), True, subst, visiting, depth], rem)), tpset, epset, allow_user, aliases)
                else:
                    return None
            elif ((not (aliases is None)) and (s in aliases)):
                if ((depth >= 32) or (s in visiting)):
                    return None
                else:
                    entry = aliases.get(s)
                    aparams = head(entry)
                    arhs = tail(entry)
                    bs = xao_bind_alias_subst(aparams, args, subst, {})
                    if ((aparams is None) or (head(bs) is None)):
                        return None
                    else:
                        return xao_type_expr_loop_eff_ctx(cons([arhs, intarg, tail(bs), map_put(visiting, s, True), al_wrap((depth + 1))], rem), tpset, epset, allow_user, aliases)
            elif (al_truthy(allow_user) and
                (argc >= 1) and
                (al_len(s) > 0) and
                (not al_num_eq(al_at(s, 0), 33)) and
                (not al_truthy(xao_builtin_type_name_p(s))) and
                (not al_equal(s, "_")) and
                (not al_equal(s, "data")) and
                (not al_equal(s, "module")) and
                (not al_equal(s, "import")) and
                (not al_equal(s, "type")) and
                (not al_truthy(xao_ret_pred_head_p(expr))) and
                (not al_truthy(xao_pure_op_p(hd))) and
                (not al_truthy(xao_special_opaque_head_p(hd))) and
                (not al_truthy(xao_defun_head_p(hd))) and
                (not al_eq(hd, sym("if")))):
                return xao_type_expr_loop_eff_ctx(xao_push_targs_ctx(reverse(args), True, subst, visiting, depth, rem), tpset, epset, allow_user, aliases)
            else:
                return None
        else:
            return None

# Explicit-stack validator checking syntactic well-formedness, arity, and effect specs of surface type expressions (accepting bare `epset` or `(epset . aliases)`).
def xao_type_expr_loop_eff(stk, tpset, tctx, allow_user):
    return xao_type_expr_loop_eff_ctx(xao_lift_targs_stk(stk, None), tpset, xao_tctx_epset(tctx), allow_user, xao_tctx_aliases(tctx))

# Explicit-stack validator checking syntactic well-formedness and arity of surface type expressions without effect vars.
def xao_type_expr_loop(stk, tpset, allow_user):
    return xao_type_expr_loop_eff(stk, tpset, None, allow_user)

# Check whether an expression is a well-formed surface type within type-parameter scope `tpset` and effect/alias context `tctx`.
def xao_type_expr_p_with_eff(expr, tpset, tctx, allow_user):
    return xao_type_expr_loop_eff([cons(expr, None)], tpset, tctx, allow_user)

# Check whether an expression is a well-formed built-in/parameterized type within type-parameter scope `tpset`.
def xao_type_expr_p_with(expr, tpset, allow_user):
    return xao_type_expr_loop_eff([cons(expr, None)], tpset, None, allow_user)

# Collect top-level `(type hdr rhs)` declarations into an alias map, rejecting malformed headers or reserved names.
def xao_collect_type_aliases_loop(forms, aliases):
    if (forms is None):
        return cons(True, aliases)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_eq(head(f), sym("type"))):
            if (not (al_truthy(xao_proper_list_p(f)) and
                al_truthy(xao_list_len_eq(f, 3)) and
                al_truthy(xao_type_hdr_valid_p(head(tail(f)))))):
                return cons(None, aliases)
            else:
                hdr = head(tail(f))
                name = string_downcase(str(xao_type_hdr_name(hdr)))
                tps = xao_lower_syms_loop(xao_type_hdr_tparams(hdr), None)
                rhs = nth(2, f)
                if al_truthy(xao_reserved_type_alias_name_p(name)):
                    return cons(None, aliases)
                else:
                    return xao_collect_type_aliases_loop(tail(forms), map_put(aliases, name, cons(tps, rhs)))
        else:
            return xao_collect_type_aliases_loop(tail(forms), aliases)

# Build a lowercased string set from a list of lowercased type-parameter names.
def xao_str_list_to_set(xs, acc):
    if (xs is None):
        return acc
    else:
        return xao_str_list_to_set(tail(xs), map_put(acc, head(xs), True))

# Validate every collected `(type ...)` alias RHS for syntax, non-cyclicity, and nested `!unique` / union rules.
def xao_validate_type_aliases_loop(ks, aliases) -> bool:
    if (ks is None):
        return True
    else:
        k = head(ks)
        entry = aliases.get(k)
        tpset = xao_str_list_to_set(head(entry), {})
        rhs = tail(entry)
        if al_truthy(xao_type_expr_loop_eff_ctx([[rhs, None, None, map_put({}, k, True), 0]], tpset, None, True, aliases)):
            return xao_validate_type_aliases_loop(tail(ks), aliases)
        else:
            return None

# Collect and validate all `(type ...)` declarations in `forms` over `base-aliases`, returning `(ok-p . aliases)`.
def xao_collect_and_validate_aliases(forms, base_aliases):
    r = xao_collect_type_aliases_loop(forms, base_aliases)
    if (head(r) is None):
        return r
    else:
        al = tail(r)
        if al_truthy(xao_validate_type_aliases_loop(map_keys(al), al)):
            return cons(True, al)
        else:
            return cons(None, al)

# Explicit-stack walk checking whether an expression contains an unquoted reference to `result` (excluding `(Result T ...)` ADT type heads).
def xao_ret_mentions_result_loop(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if (symbolp(expr) and (not (expr is None))):
            if al_equal(string_downcase(str(expr)), "result"):
                return True
            else:
                return xao_ret_mentions_result_loop(rem)
        elif pairp(expr):
            hd = head(expr)
            if (symbolp(hd) and
                (not (hd is None)) and
                al_truthy((
                    lambda hs:
                        (al_equal(hs, "quote") or (al_equal(hs, "__xa_vec_lit") or al_equal(hs, "%f64")))
                )(string_downcase(str(hd))))):
                return xao_ret_mentions_result_loop(rem)
            elif (symbolp(hd) and
                (not (hd is None)) and
                al_equal(string_downcase(str(hd)), "result") and
                pairp(tail(expr)) and
                al_truthy(xao_proper_list_p(tail(expr))) and
                al_truthy(xao_type_expr_loop_eff(xao_push_targs_tag(reverse(tail(expr)), True, None), None, None, True))):
                return xao_ret_mentions_result_loop(cons(tail(expr), rem))
            else:
                return xao_ret_mentions_result_loop(cons(head(expr), cons(tail(expr), rem)))
        else:
            return xao_ret_mentions_result_loop(rem)

# Return true when a return-annotation subform mentions `result` unquoted (indicating a refinement predicate).
def xao_ret_mentions_result_p(expr):
    return xao_ret_mentions_result_loop([expr])

# Recognize known refinement predicate heads to distinguish refinements from nested parameterized types.
def xao_ret_pred_head_p(p0):
    return (
        (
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
                                                                                                                        al_equal(s, "pidp") or
                                                                                                                        (
                                                                                                                            al_equal(s, "numberp") or
                                                                                                                            (al_equal(s, "stringp") or (al_equal(s, "symbolp") or al_equal(s, "->>")))
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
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
                if (not (head(p0) is None))
                else None
            )
            if symbolp(head(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Tail-recursive check whether an `(or ...)` form contains an expression/predicate branch (including nested call arguments or defined functions in `val-env`) rather than type arguments.
def xao_or_looks_like_pred_loop(stk, val_env) -> bool:
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (numberp(e) or stringp(e) or al_eq(e, True) or al_truthy(xao_fl_form_p(e))):
            return True
        elif (e is None):
            return xao_or_looks_like_pred_loop(rem, val_env)
        elif symbolp(e):
            if al_equal(string_downcase(str(e)), "result"):
                return True
            else:
                return xao_or_looks_like_pred_loop(rem, val_env)
        elif (pairp(e) and al_truthy(xao_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None))):
            hd = head(e)
            hs = string_downcase(str(hd))
            if al_equal(hs, "or"):
                return xao_or_looks_like_pred_loop(xao_append_fast(tail(e), rem), val_env)
            elif (al_truthy(xao_ret_pred_head_p(e)) or
                al_truthy(xao_pure_op_p(hd)) or
                al_truthy(xao_special_opaque_head_p(hd)) or
                al_truthy(xao_defun_head_p(hd)) or
                al_eq(hd, sym("if"))):
                return True
            elif al_equal(hs, "fn"):
                return xao_or_looks_like_pred_loop(rem, val_env)
            elif ((not (val_env is None)) and
                (not al_truthy(xao_builtin_type_ctor_p(hs))) and
                al_eq(al_map_get_or(val_env, hd, None), True)):
                return True
            else:
                return xao_or_looks_like_pred_loop(xao_append_fast(tail(e), rem), val_env)
        else:
            return True

# Return true when an `(or ...)` return subform looks like a boolean refinement predicate rather than a union type.
def xao_or_looks_like_pred_with_p(p0, val_env) -> bool:
    return xao_or_looks_like_pred_loop(tail(p0), val_env)

# Return true when an `(or ...)` return subform looks like a boolean refinement predicate without value-scope lookup.
def xao_or_looks_like_pred_p(p0) -> bool:
    return xao_or_looks_like_pred_loop(tail(p0), None)

# Distinguish a refinement predicate from a nested type argument using optional `val-env` for defined predicate functions.
def xao_ret_is_pred_with_p(p0, _tpset, _epset, val_env) -> bool:
    if al_truthy(xao_ret_mentions_result_p(p0)):
        return True
    elif (pairp(p0) and
        al_truthy(xao_proper_list_p(p0)) and
        symbolp(head(p0)) and
        (not (head(p0) is None)) and
        al_equal(string_downcase(str(head(p0))), "or")):
        return xao_or_looks_like_pred_with_p(p0, val_env)
    else:
        return xao_ret_pred_head_p(p0)

# Distinguish a refinement predicate from a nested type argument, treating type-like `(or ...)` forms as union types so invalid unions stay in the base type.
def xao_ret_is_pred_p(p0, tpset, epset) -> bool:
    return xao_ret_is_pred_with_p(p0, tpset, epset, None)

# Validate generic type parameters in a struct, data, or type header, rejecting empty, ! effect, and duplicate params.
def xao_type_hdr_params_valid_loop(xs, seen) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    else:
        p = head(xs)
        if (not (al_truthy(xao_non_nil_sym_p(p)) and (not al_truthy(xao_sym_bang_p(p))))):
            return None
        else:
            low = string_downcase(str(p))
            if (al_num_eq(al_len(low), 0) or (low in seen)):
                return None
            else:
                return xao_type_hdr_params_valid_loop(tail(xs), map_put(seen, low, True))

# Validate a struct, data, or type declaration header (rejecting empty names and !e effect parameters).
def xao_type_hdr_valid_p(hdr) -> bool:
    if (al_truthy(xao_non_nil_sym_p(hdr)) and
        (al_len(str(hdr)) > 0) and
        (not al_truthy(xao_sym_bang_p(hdr)))):
        return True
    elif (pairp(hdr) and
        al_truthy(xao_proper_list_p(hdr)) and
        al_truthy(xao_non_nil_sym_p(head(hdr))) and
        (al_len(str(head(hdr))) > 0) and
        (not al_truthy(xao_sym_bang_p(head(hdr)))) and
        pairp(tail(hdr)) and
        al_truthy(xao_type_hdr_params_valid_loop(tail(hdr), {}))):
        return True
    else:
        return None

# Extract the type name symbol from a valid plain or generic struct/data/type header, or nil if invalid.
def xao_type_hdr_name(hdr):
    if al_truthy(xao_type_hdr_valid_p(hdr)):
        if pairp(hdr):
            return head(hdr)
        else:
            return hdr
    else:
        return None

# Extract the list of generic type parameters from a valid parameterized struct/data/type header, or nil.
def xao_type_hdr_tparams(hdr):
    if (pairp(hdr) and al_truthy(xao_type_hdr_valid_p(hdr))):
        return tail(hdr)
    else:
        return None

# Split a return spec into (base-type . pred-or-nil), respecting parameterized containers, unions, pids, type/effect scopes, aliases, and defined predicate functions in `val-env`.
def xao_split_ret_refinement_with_ctx(rawret, tpset, epset, val_env):
    if (pairp(rawret) and al_truthy(xao_list_len_eq(rawret, 2)) and pairp(head(tail(rawret)))):
        t0 = head(rawret)
        p0 = head(tail(rawret))
        if (symbolp(t0) and (not (t0 is None))):
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "struct") or
                al_equal(ts, "?") or
                al_equal(ts, "tuple") or
                al_equal(ts, "or")):
                return cons(rawret, None)
            elif (al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "future") or
                al_equal(ts, "pid")):
                if al_truthy(xao_ret_is_pred_with_p(p0, tpset, epset, val_env)):
                    return cons(t0, p0)
                else:
                    return cons(rawret, None)
            elif (al_truthy(xao_sym_bang_p(t0)) or
                al_truthy(xao_builtin_type_name_p(ts)) or
                ((not (tpset is None)) and (ts in tpset))):
                return cons(t0, p0)
            elif al_truthy(xao_ret_is_pred_with_p(p0, tpset, epset, val_env)):
                return cons(t0, p0)
            elif (pairp(p0) and
                symbolp(head(p0)) and
                (not (head(p0) is None)) and
                al_equal(string_downcase(str(head(p0))), "or")):
                return cons(rawret, None)
            elif al_truthy(xao_type_expr_loop_eff([cons(p0, True)], tpset, epset, True)):
                return cons(rawret, None)
            else:
                return cons(t0, p0)
        else:
            return cons(t0, p0)
    else:
        return cons(rawret, None)

# Split a return spec into (base-type . pred-or-nil), respecting parameterized containers, unions, pids, type params, and effect params.
def xao_split_ret_refinement_with_eff(rawret, tpset, epset):
    return xao_split_ret_refinement_with_ctx(rawret, tpset, epset, None)

# Split a return spec into (base-type . pred-or-nil), respecting parameterized containers and in-scope type params.
def xao_split_ret_refinement_with(rawret, tpset):
    return xao_split_ret_refinement_with_eff(rawret, tpset, None)

# Strip a refinement predicate from a return-type spec within type- and effect-parameter scopes.
def xao_split_ret_base_type_with_eff(rawret, tpset, epset):
    return head(xao_split_ret_refinement_with_eff(rawret, tpset, epset))

# Strip a refinement predicate from a return-type spec within type-parameter scope `tpset`.
def xao_split_ret_base_type_with(rawret, tpset):
    return head(xao_split_ret_refinement_with_eff(rawret, tpset, None))

# Strip a refinement predicate from a return-type spec to obtain its underlying base type.
def xao_split_ret_base_type(rawret):
    return head(xao_split_ret_refinement_with_eff(rawret, None, None))

# Detect user-defined struct (or unresolved type-param) return types within type- and effect-parameter scopes.
def xao_user_struct_ret_p_with_eff(ret_ty, tpset, epset):
    base = xao_split_ret_base_type_with_eff(ret_ty, tpset, epset)
    if (base is None):
        return None
    elif al_truthy(xao_sym_bang_p(base)):
        return None
    elif symbolp(base):
        return al_bool((not al_truthy(xao_builtin_type_name_p(string_downcase(str(base))))))
    elif (pairp(base) and symbolp(head(base))):
        hs = string_downcase(str(head(base)))
        return (al_equal(hs, "struct") or al_bool((not al_truthy(xao_builtin_type_ctor_p(hs)))))
    else:
        return None

# Detect user-defined struct (or unresolved type-param) return types whose i64 params may carry BigInts.
def xao_user_struct_ret_p_with(ret_ty, tpset):
    return xao_user_struct_ret_p_with_eff(ret_ty, tpset, None)

# Detect user-defined struct return types without enclosing function type parameters.
def xao_user_struct_ret_p(ret_ty):
    return xao_user_struct_ret_p_with_eff(ret_ty, None, None)

# True when a def header prefix carries an (ensures ...) contract.
def xao_prefix_has_ensures_p(prefix) -> bool:
    if (not pairp(prefix)):
        return None
    elif (pairp(head(prefix)) and
        symbolp(head(head(prefix))) and
        al_equal(string_downcase(str(head(head(prefix)))), "ensures")):
        return True
    else:
        return xao_prefix_has_ensures_p(tail(prefix))

# Declared return class enabling the root exception: a plain i64/int/fixnum, str/string, f64/float or sym/symbol
# return type on a non-generic def with a single body form and no ensures clause; nil otherwise.
def xao_def_root_class(fhdr, prefix, body):
    rt = xao_prefix_ret_type(prefix)
    if ((rt is None) or
        (not symbolp(rt)) or
        pairp(fhdr) or
        (not al_truthy(xao_list_len_eq(body, 1))) or
        al_truthy(xao_prefix_has_ensures_p(prefix))):
        return None
    else:
        s = string_downcase(str(rt))
        if (al_equal(s, "i64") or al_equal(s, "int") or al_equal(s, "fixnum")):
            return sym("i64")
        elif (al_equal(s, "str") or al_equal(s, "string")):
            return sym("str")
        elif (al_equal(s, "f64") or al_equal(s, "float")):
            return sym("f64")
        elif (al_equal(s, "sym") or al_equal(s, "symbol")):
            return sym("sym")
        else:
            return None

# Optimize a single-form def body as the return-position root with declared class root-k; same result shape as
# xao-opt-expr-list.
def xao_opt_root_body(e, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, root_k):
    oe, _steps, ok, chg, pcert = xao_optimize_expr_rec_k(e, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, root_k)
    return ([oe], ok, chg, [pcert])

# Extract the declared return type after '->' from a parsed def/defun header prefix.
def xao_prefix_ret_type(prefix):
    if (pairp(prefix) and
        symbolp(head(prefix)) and
        al_equal(string_downcase(str(head(prefix))), "->") and
        pairp(tail(prefix))):
        return head(tail(prefix))
    else:
        return None

# Tail-recursive parameter info collector tracking `&rest` so both typed and bare rest params are marked `'non-int`.
def xao_split_param_info_loop(params, shadow, iv, allow_big, after_rest: bool):
    if (params is None):
        return (shadow, iv)
    else:
        p = head(params)
        if al_truthy(xao_rest_kw_p(p)):
            return xao_split_param_info_loop(tail(params), shadow, iv, allow_big, True)
        else:
            ps = xao_param_sym(p)
            pt = xao_param_type(p)
            if (ps is None):
                return xao_split_param_info_loop(tail(params), shadow, iv, allow_big, after_rest)
            else:
                sh1 = map_put(shadow, ps, True)
                iv1 = (map_put(iv, ps, sym("non-int")) if al_truthy(after_rest) else (map_put(iv, ps, (sym("int") if al_truthy(allow_big) else sym("fix"))) if al_truthy(xao_int_type_p(pt)) else (map_put(iv, ps, sym("non-int")) if al_truthy(xao_non_int_type_p(pt)) else map_del(iv, ps))))
                return xao_split_param_info_loop(tail(params), sh1, iv1, allow_big, after_rest)

# Extend lexical shadow and known integer/non-int type maps from a defun's parameter list (skipping `&rest`).
def xao_split_param_info(params, shadow, iv, allow_big):
    return xao_split_param_info_loop(params, shadow, iv, allow_big, None)

# Return true if a form head introduces a top-level function definition (defun, defun-local, def, def-).
def xao_defun_head_p(sym_2):
    return (
        al_eq(sym_2, sym("defun")) or
        (al_eq(sym_2, sym("defun-local")) or (al_eq(sym_2, sym("def")) or al_eq(sym_2, sym("def-"))))
    )

# Separate leading (requires ...), (ensures ...), and (decreases ...) clauses from a function body.
def xao_split_contracts_loop(rem, prefix):
    if (pairp(rem) and pairp(tail(rem)) and pairp(head(rem)) and symbolp(head(head(rem)))):
        hn = string_downcase(str(head(head(rem))))
        if (al_equal(hn, "requires") or al_equal(hn, "ensures") or al_equal(hn, "decreases")):
            return xao_split_contracts_loop(tail(rem), cons(head(rem), prefix))
        else:
            return (reverse(prefix), rem)
    else:
        return (reverse(prefix), rem)

# Check whether a lowercased capability name after '!' is a valid Alien effect capability.
def xao_cap_name_valid_p(low):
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

# Validate a single capability symbol such as !io, !fs-ro, or !dyn.
def xao_valid_cap_sym_p(sym_2) -> bool:
    return (
        (
            lambda raw:
                (lambda low: xao_cap_name_valid_p(low))(string_downcase(al_sub(raw, 1, al_len(raw))))
        )(str(sym_2))
        if al_truthy(xao_sym_bang_p(sym_2))
        else None
    )

# Validate a capability symbol or an in-scope effect variable !e declared in `epset`.
def xao_valid_cap_sym_with_p(sym_2, epset) -> bool:
    return al_or(
        xao_valid_cap_sym_p(sym_2),
        lambda: (
            (al_bool((not (epset is None))) and al_bool((string_downcase(str(sym_2)) in epset)))
            if al_truthy(xao_eparam_sym_p(sym_2))
            else None
        )
    )

# Validate that every element in a parenthesized capability list is a valid builtin cap or in-scope effect variable.
def xao_valid_cap_list_with_p(xs, epset) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xao_valid_cap_sym_with_p(head(xs), epset))):
        return xao_valid_cap_list_with_p(tail(xs), epset)
    else:
        return None

# Validate that every element in a parenthesized capability list is a valid builtin capability symbol.
def xao_valid_cap_list_p(xs) -> bool:
    return xao_proper_list_all_p(xs, xao_valid_cap_sym_p)

# Recognize a valid def-header capability spec (single cap/!e or non-empty list of caps/!e) under effect scope `epset`.
def xao_valid_cap_spec_with_p(c0, epset) -> bool:
    return al_or(
        xao_valid_cap_sym_with_p(c0, epset),
        lambda: (xao_valid_cap_list_with_p(c0, epset) if pairp(c0) else None)
    )

# Recognize a valid single capability symbol or list of capability symbols in a def header.
def xao_valid_cap_spec_p(c0):
    return xao_valid_cap_spec_with_p(c0, None)

# Validate the 3rd-argument effect spec of (fn (A ...) R eff): (), !pure, !cap/!e, or (!c1 !e).
def xao_valid_fn_eff_spec_p(eff, epset) -> bool:
    if (eff is None):
        return True
    elif (symbolp(eff) and al_equal(string_downcase(str(eff)), "!pure")):
        return True
    elif al_truthy(xao_valid_cap_sym_with_p(eff, epset)):
        return True
    elif (pairp(eff) and al_truthy(xao_valid_cap_list_with_p(eff, epset))):
        return True
    else:
        return None

# Capability slot exactly as the compiler's xa-defun-split-cap reads it: any `!` symbol or a list headed by one
# (invalid names are its error to report, never body expressions to optimize).
def xao_cap_slot_p(c0) -> bool:
    return al_or(xao_sym_bang_p(c0), lambda: (xao_sym_bang_p(head(c0)) if pairp(c0) else None))

# Return true if a parsed def header prefix includes a capability or effect-variable clause.
def xao_prefix_has_cap_p(prefix, epset) -> bool:
    rem = (
        tail(tail(prefix))
        if (pairp(prefix) and
            symbolp(head(prefix)) and
            al_equal(string_downcase(str(head(prefix))), "->") and
            pairp(tail(prefix)))
        else prefix
    )
    return (
        al_or(xao_valid_cap_spec_with_p(head(rem), epset), lambda: xao_cap_slot_p(head(rem)))
        if pairp(rem)
        else None
    )

# Split optional return type, capability spec, and contract clauses from a defun's executable body, mirroring the
# compiler's xa-split-defun-sig + xa-split-defun-contracts.
def xao_split_def_parts(rest):
    has_ret = (
        pairp(rest) and
        (
            symbolp(head(rest)) and
            (
                al_equal(string_downcase(str(head(rest))), "->") and
                (pairp(tail(rest)) and pairp(tail(tail(rest))))
            )
        )
    )
    pre0 = ([head(tail(rest)), head(rest)] if al_truthy(has_ret) else None)
    rem0 = (tail(tail(rest)) if al_truthy(has_ret) else rest)
    has_cap = ((xao_cap_slot_p(head(rem0)) if pairp(tail(rem0)) else None) if pairp(rem0) else None)
    pre1 = (cons(head(rem0), pre0) if al_truthy(has_cap) else pre0)
    rem1 = (tail(rem0) if al_truthy(has_cap) else rem0)
    return xao_split_contracts_loop(rem1, pre1)

# Split optional return type, capability/effect spec, and contract clauses from a defun's body under `epset`.
def xao_split_def_parts_with(rest, _epset):
    return xao_split_def_parts(rest)

# Def-tail item some compiler pass may read as header syntax: `->`, a capability slot, or a contract form. The module
# rewriter (xa-mod-rw-contracts-body) peels a leading contract even when no body form follows it.
def xao_hdr_like_p(x) -> bool:
    return (
        True
        if (symbolp(x) and al_equal(str(x), "->"))
        else al_or(
            xao_cap_slot_p(x),
            lambda: (
                (
                    (
                        lambda hn:
                            (al_equal(hn, "requires") or (al_equal(hn, "ensures") or al_equal(hn, "decreases")))
                    )(string_downcase(str(head(x))))
                    if symbolp(head(x))
                    else None
                )
                if pairp(x)
                else None
            )
        )
    )

# Keep a rewritten def tail parsing as before: a first body form newly turned into header-like syntax gets the original
# first form back, and if the compiler's header split still differs the whole original body is kept.
def xao_def_body_keep_header(prefix, body, obody):
    n0 = xao_proper_list_len(prefix)
    ob1 = (
        cons(head(body), tail(obody))
        if (pairp(obody) and
            al_truthy(xao_hdr_like_p(head(obody))) and
            (not al_truthy(xao_hdr_like_p(head(body)))))
        else obody
    )
    p1, _b1 = xao_split_def_parts(xao_append_fast(prefix, ob1))
    if al_num_eq(xao_proper_list_len(p1), n0):
        return ob1
    else:
        ob2 = cons(head(body), tail(obody))
        p2, _b2 = xao_split_def_parts(xao_append_fast(prefix, ob2))
        if al_num_eq(xao_proper_list_len(p2), n0):
            return ob2
        else:
            return body

# Validate a type annotation appearing in a lambda param or bind/mv-let binder under effect scope `epset`, rejecting ! unique types.
def xao_binder_type_ok_with_p(ty, epset) -> bool:
    return xao_type_expr_loop_eff([cons(ty, True)], None, epset, True)

# Validate a type annotation appearing in a lambda param or bind/mv-let binder without effect params, rejecting ! unique types.
def xao_binder_type_ok_p(ty) -> bool:
    return xao_binder_type_ok_with_p(ty, None)

# Validate one bare or typed (sym T) binder for lambda or bind/mv-let under effect scope `epset` (rejecting ! unique types and `&rest`).
def xao_valid_typed_binder_with_p(b, epset) -> bool:
    if ((b is None) or (symbolp(b) and (not al_truthy(xao_rest_kw_p(b))))):
        return True
    elif (pairp(b) and
        al_truthy(xao_list_len_eq(b, 2)) and
        ((head(b) is None) or (symbolp(head(b)) and (not al_truthy(xao_rest_kw_p(head(b))))))):
        return xao_binder_type_ok_with_p(head(tail(b)), epset)
    else:
        return None

# Validate one bare or typed (sym T) binder for lambda or bind/mv-let without effect params (rejecting ! unique types).
def xao_valid_typed_binder_p(b) -> bool:
    return xao_valid_typed_binder_with_p(b, None)

# Validate a proper list of mixed bare and typed (sym T) binders under effect scope `epset`.
def xao_valid_typed_binders_with_p(bs, epset) -> bool:
    if (bs is None):
        return True
    elif (pairp(bs) and al_truthy(xao_valid_typed_binder_with_p(head(bs), epset))):
        return xao_valid_typed_binders_with_p(tail(bs), epset)
    else:
        return None

# Validate a proper list of mixed bare and typed (sym T) binders for lambda or bind/mv-let without effect params.
def xao_valid_typed_binders_p(bs) -> bool:
    return xao_valid_typed_binders_with_p(bs, None)

# Validate a trailing `&rest` parameter spec (`xs`, `(xs (list T))`, `(xs list)`, aliased list types, or refined in def), rejecting `t`, `&rest`, non-list, or `!unique` types.
def xao_valid_rest_param_with_p(p, allow_ref: bool, tpset, epset) -> bool:
    if (al_truthy(xao_non_nil_sym_p(p)) and (not al_eq(p, True)) and (not al_truthy(xao_rest_kw_p(p)))):
        return True
    elif (pairp(p) and
        al_truthy(xao_proper_list_p(p)) and
        al_truthy(xao_non_nil_sym_p(head(p))) and
        (not al_eq(head(p), True)) and
        (not al_truthy(xao_rest_kw_p(head(p))))):
        n = xao_proper_list_len(p)
        return (
            (
                xao_type_expr_loop_eff([cons(head(tail(p)), True)], tpset, epset, True)
                if al_truthy(xao_expand_alias_for_list_p(head(tail(p)), xao_tctx_aliases(epset)))
                else None
            )
            if al_truthy((True if al_num_eq(n, 2) else (al_bool(al_num_eq(n, 3)) if al_truthy(allow_ref) else None)))
            else None
        )
    else:
        return None

# Validate one fixed def/defun parameter spec (bare, typed `(sym T)`, or refined `(sym T pred)`) under type/effect scopes.
def xao_valid_def_param_with_p(p, tpset, epset) -> bool:
    if ((p is None) or (symbolp(p) and (not al_truthy(xao_rest_kw_p(p))))):
        return True
    elif (pairp(p) and
        al_truthy(xao_proper_list_p(p)) and
        ((head(p) is None) or (symbolp(head(p)) and (not al_truthy(xao_rest_kw_p(head(p))))))):
        n = xao_proper_list_len(p)
        return (
            xao_type_expr_p_with_eff(head(tail(p)), tpset, epset, True)
            if (al_num_eq(n, 2) or al_num_eq(n, 3))
            else None
        )
    else:
        return None

# Check whether a parameter name duplicates a prior non-`_` parameter (case-insensitively) and extend `seen`.
def xao_param_seen_add(p, seen: XaoStrSet) -> tuple[bool, XaoStrSet]:
    ps = xao_param_sym(p)
    if (ps is None):
        return cons(None, seen)
    else:
        low = string_downcase(str(ps))
        if al_equal(low, "_"):
            return cons(True, seen)
        elif (low in seen):
            return cons(None, seen)
        else:
            return cons(True, map_put(seen, low, True))

# Tail-recursive parser for fixed parameters plus an optional trailing `&rest <param>` entry, rejecting duplicate parameter names.
def xao_parse_params_loop(rem, allow_ref: bool, allow_uniq: bool, tpset, epset, seen: XaoStrSet, acc):
    if (rem is None):
        return (True, reverse(acc), None)
    elif (not pairp(rem)):
        return (None, None, None)
    else:
        p = head(rem)
        if al_truthy(xao_rest_kw_p(p)):
            if (pairp(tail(rem)) and
                (tail(tail(rem)) is None) and
                al_truthy(xao_valid_rest_param_with_p(head(tail(rem)), allow_ref, tpset, epset)) and
                al_truthy(head(xao_param_seen_add(head(tail(rem)), seen)))):
                return (True, reverse(acc), head(tail(rem)))
            else:
                return (None, None, None)
        else:
            ok = (
                xao_valid_def_param_with_p(p, tpset, epset)
                if al_truthy(allow_uniq)
                else xao_valid_typed_binder_with_p(p, epset)
            )
            if (ok is None):
                return (None, None, None)
            else:
                sr = xao_param_seen_add(p, seen)
                if (head(sr) is None):
                    return (None, None, None)
                else:
                    return xao_parse_params_loop(tail(rem), allow_ref, allow_uniq, tpset, epset, tail(sr), cons(p, acc))

# Parse and validate a function or lambda parameter list into `(values ok-p fixed-params rest-param)`, accepting trailing `&rest (xs (list T))`.
def xao_parse_params_with(params, allow_ref: bool, allow_uniq: bool, tpset, epset):
    if (not al_truthy(xao_proper_list_p(params))):
        return (None, None, None)
    else:
        return xao_parse_params_loop(params, allow_ref, allow_uniq, tpset, epset, {}, None)

# Parse and validate a parameter list with def-style options (refinements and top-level `!unique` allowed, trailing `&rest (xs (list T))` supported).
def xao_parse_params(params):
    return xao_parse_params_with(params, True, True, None, None)

# Validate a lambda parameter list under effect scope `epset`, accepting typed binders and optional trailing `&rest (xs (list T))`.
def xao_valid_lambda_params_with_p(params, epset) -> bool:
    ok, _fps, _rp = xao_parse_params_with(params, None, None, None, epset)
    return ok

# Split a lambda form into (values valid-p params ret-prefix body) under effect scope `epset`, validating typed/rest params and optional -> RetType.
def xao_split_lambda_parts_with(expr, epset):
    if (not (pairp(expr) and
        al_truthy(xao_proper_list_p(expr)) and
        (xao_proper_list_len(expr) >= 3) and
        al_truthy(xao_proper_list_p(head(tail(expr)))) and
        al_truthy(xao_valid_lambda_params_with_p(head(tail(expr)), epset)))):
        return (None, None, None, None)
    else:
        params = head(tail(expr))
        rest = tail(tail(expr))
        if (pairp(rest) and symbolp(head(rest)) and al_equal(string_downcase(str(head(rest))), "->")):
            if (pairp(tail(rest)) and
                pairp(tail(tail(rest))) and
                al_truthy(xao_binder_type_ok_with_p(head(tail(rest)), epset))):
                return (True, params, [head(rest), head(tail(rest))], tail(tail(rest)))
            else:
                return (None, None, None, None)
        else:
            return (True, params, None, rest)

# Split a lambda form into (values valid-p params ret-prefix body) without enclosing effect params.
def xao_split_lambda_parts(expr):
    return xao_split_lambda_parts_with(expr, None)

# Return true if a lambda form has valid (non-unique) typed/bare params and optional -> RetType under `epset`.
def xao_valid_lambda_form_with_p(expr, epset) -> bool:
    ok, _ps, _rp, _body = xao_split_lambda_parts_with(expr, epset)
    return ok

# Return true if a lambda form has valid (non-unique) typed/bare params and a valid optional -> RetType before a non-empty body.
def xao_valid_lambda_form_p(expr) -> bool:
    return xao_valid_lambda_form_with_p(expr, None)

# Push let/par-let binding RHS expressions with their enclosing shadow map onto the purity worklist.
def xao_push_bind_vals_sh(binds, sh, stk):
    if (binds is None):
        return stk
    else:
        b = head(binds)
        if (pairp(b) and pairp(tail(b))):
            return xao_push_bind_vals_sh(tail(binds), sh, cons(cons(head(tail(b)), sh), stk))
        else:
            return xao_push_bind_vals_sh(tail(binds), sh, stk)

# Add all variable names bound by a let/par-let binding list to the shadow map.
def xao_extend_bind_shadow(binds, sh):
    if (binds is None):
        return sh
    else:
        vs = xao_bind_var_sym(head(binds))
        if (vs is None):
            return xao_extend_bind_shadow(tail(binds), sh)
        else:
            return xao_extend_bind_shadow(tail(binds), map_put(sh, vs, True))

# Push let* binding RHSes and body onto the purity worklist while incrementally updating shadowing.
def xao_push_letstar_sh(binds, sh, body, stk):
    if (binds is None):
        return xao_push_exprs_sh(body, sh, stk)
    else:
        b = head(binds)
        vs = xao_bind_var_sym(b)
        stk1 = (cons(cons(head(tail(b)), sh), stk) if (pairp(b) and pairp(tail(b))) else stk)
        sh1 = (sh if (vs is None) else map_put(sh, vs, True))
        return xao_push_letstar_sh(tail(binds), sh1, body, stk1)

# Push a list of expressions paired with a shared shadow map onto the purity worklist.
def xao_push_exprs_sh[A, B](exprs: list[A], sh: B, stk: list[tuple[A, B]]) -> list[tuple[A, B]]:
    if (exprs is None):
        return stk
    else:
        return xao_push_exprs_sh(tail(exprs), sh, cons(cons(head(exprs), sh), stk))

# Push all subexpressions of cond clauses onto the purity worklist.
def xao_push_cond_clauses_sh(clauses, sh, stk):
    if (clauses is None):
        return stk
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl))):
            return xao_push_cond_clauses_sh(tail(clauses), sh, xao_push_exprs_sh(cl, sh, stk))
        else:
            return xao_push_cond_clauses_sh(tail(clauses), sh, stk)

# Push case branch body expressions (skipping literal match keys) onto the purity worklist.
def xao_push_case_clauses_sh(clauses, sh, stk):
    if (clauses is None):
        return stk
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl))):
            return xao_push_case_clauses_sh(tail(clauses), sh, xao_push_exprs_sh(tail(cl), sh, stk))
        else:
            return xao_push_case_clauses_sh(tail(clauses), sh, stk)

# Return true if an expression is a non-zero integer literal (making / and mod safe from division by zero).
def xao_nonzero_int_lit_p(x):
    return (numberp(x) and (al_bool((not f64p(x))) and al_bool((not al_num_eq(x, 0)))))

# Validate one let/let*/par-let binding pair `(var rhs)` or `((var T) rhs)` under type/effect scopes (allowing top-level `!unique`, rejecting `&rest` and invalid types).
def xao_valid_let_bind_with_p(b, tpset, epset) -> bool:
    if (not (pairp(b) and al_truthy(xao_list_len_eq(b, 2)))):
        return None
    else:
        lhs = head(b)
        if ((lhs is None) or (symbolp(lhs) and (not al_truthy(xao_rest_kw_p(lhs))))):
            return True
        elif (pairp(lhs) and
            al_truthy(xao_list_len_eq(lhs, 2)) and
            ((head(lhs) is None) or (symbolp(head(lhs)) and (not al_truthy(xao_rest_kw_p(head(lhs))))))):
            return xao_type_expr_p_with_eff(head(tail(lhs)), tpset, epset, True)
        else:
            return None

# Verify that a let/let*/par-let binding list has valid binder shapes and valid type annotations under `tpset`/`epset`.
def xao_valid_let_binds_with_p(binds, tpset, epset) -> bool:
    if (binds is None):
        return True
    elif (not pairp(binds)):
        return None
    elif al_truthy(xao_valid_let_bind_with_p(head(binds), tpset, epset)):
        return xao_valid_let_binds_with_p(tail(binds), tpset, epset)
    else:
        return None

# Verify that a let/let* binding list consists solely of well-formed 2-element (var rhs) or ((var T) rhs) entries.
def xao_valid_let_binds_p(binds) -> bool:
    return xao_valid_let_binds_with_p(binds, None, None)

# Verify that every cond clause is a non-empty proper list.
def xao_valid_cond_clauses_p(clauses):
    if (clauses is None):
        return True
    elif (not pairp(clauses)):
        return None
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl))):
            return xao_valid_cond_clauses_p(tail(clauses))
        else:
            return None

# Verify that every case clause is a proper list with at least a key and body expression.
def xao_valid_case_clauses_p(clauses):
    if (clauses is None):
        return True
    elif (not pairp(clauses)):
        return None
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl))):
            return xao_valid_case_clauses_p(tail(clauses))
        else:
            return None

# Split a match/recv-match clause into pattern, optional :when guard, and body expressions.
def xao_split_match_clause(cl):
    pat = head(cl)
    crest = tail(cl)
    if (pairp(crest) and
        symbolp(head(crest)) and
        al_equal(string_downcase(str(head(crest))), ":when") and
        pairp(tail(crest)) and
        pairp(tail(tail(crest)))):
        return (pat, True, head(tail(crest)), tail(tail(crest)), head(crest))
    else:
        return (pat, None, None, crest, None)

# Verify that every match clause is well-formed, including any :when guard and body.
def xao_valid_match_clauses_p(clauses):
    if (clauses is None):
        return True
    elif (not pairp(clauses)):
        return None
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl))):
            crest = tail(cl)
            if (pairp(crest) and symbolp(head(crest)) and al_equal(string_downcase(str(head(crest))), ":when")):
                if (pairp(tail(crest)) and pairp(tail(tail(crest)))):
                    return xao_valid_match_clauses_p(tail(clauses))
                else:
                    return None
            else:
                return xao_valid_match_clauses_p(tail(clauses))
        else:
            return None

# Push match guards and bodies onto the purity worklist with pattern-bound variables shadowed.
def xao_push_match_clauses_sh(clauses, sh, stk):
    if (clauses is None):
        return stk
    else:
        cl = head(clauses)
        pat, has_g, guard, body, _wkw = xao_split_match_clause(cl)
        pvars = xao_collect_match_pat_vars(pat, None)
        csh = xao_shadow_add_syms(pvars, sh)
        stk1 = xao_push_exprs_sh(body, csh, stk)
        stk2 = (cons(cons(guard, csh), stk1) if al_truthy(has_g) else stk1)
        return xao_push_match_clauses_sh(tail(clauses), sh, stk2)

# Iterative shadow-, impurity-, and type-context-aware classifier certifying expressions are non-effectful (totality is checked separately by xao-total-expr-ctx-p).
def xao_pure_expr_loop_ctx(stk, impure_fns, tctx):
    if (stk is None):
        return True
    else:
        item = head(stk)
        expr = head(item)
        sh = tail(item)
        rem = tail(stk)
        if (not pairp(expr)):
            return xao_pure_expr_loop_ctx(rem, impure_fns, tctx)
        else:
            hd = head(expr)
            if (not symbolp(hd)):
                return None
            elif al_eq(hd, sym("quote")):
                return xao_pure_expr_loop_ctx(rem, impure_fns, tctx)
            elif al_eq(hd, sym("lambda")):
                if al_truthy(xao_valid_lambda_form_with_p(expr, tctx)):
                    return xao_pure_expr_loop_ctx(rem, impure_fns, tctx)
                else:
                    return None
            elif (al_eq(hd, sym("recv-match")) or
                al_eq(hd, sym("module")) or
                al_eq(hd, sym("import")) or
                al_eq(hd, sym("future")) or
                al_eq(hd, sym("->>"))):
                return None
            elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))) and pairp(tail(expr))):
                binds = head(tail(expr))
                body = tail(tail(expr))
                if (al_truthy(xao_proper_list_p(binds)) and
                    al_truthy(xao_proper_list_p(body)) and
                    al_truthy(xao_valid_let_binds_with_p(binds, None, tctx))):
                    bsh = xao_extend_bind_shadow(binds, sh)
                    stk1 = xao_push_exprs_sh(body, bsh, rem)
                    stk2 = xao_push_bind_vals_sh(binds, sh, stk1)
                    return xao_pure_expr_loop_ctx(stk2, impure_fns, tctx)
                else:
                    return None
            elif (al_eq(hd, sym("let*")) and pairp(tail(expr))):
                binds = head(tail(expr))
                body = tail(tail(expr))
                if (al_truthy(xao_proper_list_p(binds)) and
                    al_truthy(xao_proper_list_p(body)) and
                    al_truthy(xao_valid_let_binds_with_p(binds, None, tctx))):
                    return xao_pure_expr_loop_ctx(xao_push_letstar_sh(binds, sh, body, rem), impure_fns, tctx)
                else:
                    return None
            elif ((al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and
                pairp(tail(expr)) and
                pairp(tail(tail(expr)))):
                vars = head(tail(expr))
                rhs = nth(2, expr)
                body = tail(tail(tail(expr)))
                if (al_truthy(xao_proper_list_p(vars)) and
                    al_truthy(xao_proper_list_p(body)) and
                    pairp(body) and
                    al_truthy(xao_valid_typed_binders_with_p(vars, tctx))):
                    bsh = xao_shadow_add_params(vars, sh)
                    stk1 = xao_push_exprs_sh(body, bsh, rem)
                    return xao_pure_expr_loop_ctx(cons(cons(rhs, sh), stk1), impure_fns, tctx)
                else:
                    return None
            elif al_eq(hd, sym("cond")):
                if (al_truthy(xao_proper_list_p(tail(expr))) and al_truthy(xao_valid_cond_clauses_p(tail(expr)))):
                    return xao_pure_expr_loop_ctx(xao_push_cond_clauses_sh(tail(expr), sh, rem), impure_fns, tctx)
                else:
                    return None
            elif (al_eq(hd, sym("case")) and pairp(tail(expr))):
                if (al_truthy(xao_proper_list_p(tail(tail(expr)))) and
                    al_truthy(xao_valid_case_clauses_p(tail(tail(expr))))):
                    scrut = head(tail(expr))
                    stk1 = xao_push_case_clauses_sh(tail(tail(expr)), sh, rem)
                    return xao_pure_expr_loop_ctx(cons(cons(scrut, sh), stk1), impure_fns, tctx)
                else:
                    return None
            elif (al_eq(hd, sym("match")) and pairp(tail(expr))):
                if (al_truthy(xao_proper_list_p(tail(tail(expr)))) and
                    al_truthy(xao_valid_match_clauses_p(tail(tail(expr))))):
                    scrut = head(tail(expr))
                    stk1 = xao_push_match_clauses_sh(tail(tail(expr)), sh, rem)
                    return xao_pure_expr_loop_ctx(cons(cons(scrut, sh), stk1), impure_fns, tctx)
                else:
                    return None
            elif (al_eq(hd, sym("if")) or
                al_eq(hd, sym("and")) or
                al_eq(hd, sym("or")) or
                al_eq(hd, sym("progn")) or
                al_eq(hd, sym("with-arena"))):
                if al_truthy(xao_proper_list_p(tail(expr))):
                    return xao_pure_expr_loop_ctx(xao_push_exprs_sh(tail(expr), sh, rem), impure_fns, tctx)
                else:
                    return None
            elif ((hd in sh) or ((not (impure_fns is None)) and (hd in impure_fns))):
                return None
            elif ((al_eq(hd, sym("/")) or al_eq(hd, sym("mod"))) and
                al_truthy(xao_list_len_eq(tail(expr), 2)) and
                al_truthy(xao_nonzero_int_lit_p(nth(2, expr)))):
                return xao_pure_expr_loop_ctx(xao_push_exprs_sh(tail(expr), sh, rem), impure_fns, tctx)
            elif al_truthy(xao_pure_op_p(hd)):
                if al_truthy(xao_proper_list_p(tail(expr))):
                    return xao_pure_expr_loop_ctx(xao_push_exprs_sh(tail(expr), sh, rem), impure_fns, tctx)
                else:
                    return None
            else:
                return None

# Iterative shadow- and impurity-aware classifier certifying expressions are non-effectful without extra effect/alias context.
def xao_pure_expr_loop(stk, impure_fns):
    return xao_pure_expr_loop_ctx(stk, impure_fns, None)

# Check expression purity under a given lexical shadow map, impure-function set, and effect/alias context `tctx`.
def xao_pure_expr_sh_ctx_p(expr, sh, impure_fns, tctx):
    return xao_pure_expr_loop_ctx([cons(expr, sh)], impure_fns, tctx)

# Check expression purity under a given lexical shadow map and interprocedural impure-function set.
def xao_pure_expr_sh_p(expr, sh, impure_fns):
    return xao_pure_expr_loop_ctx([cons(expr, sh)], impure_fns, None)

# Check expression purity with an empty shadow map and a given interprocedural impure-function set.
def xao_pure_expr_with_p(expr, impure_fns):
    return xao_pure_expr_loop_ctx([cons(expr, {})], impure_fns, None)

# Check expression purity using only built-in pure operators and empty shadowing.
def xao_pure_expr_p(expr):
    return xao_pure_expr_loop_ctx([cons(expr, {})], None, None)

# Inter-procedural impurity fixpoint across top-level def/defun forms with `(type ...)` alias scope `aliases`.
def xao_scan_defuns_impure_pass_mod_a(forms: list[Any], mod_pfx, imp: XaoSymSet, chg: bool, aliases) -> tuple[bool, XaoSymSet]:
    if (forms is None):
        return cons(chg, imp)
    else:
        f = head(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            (xao_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            mpfx = string_downcase(str(head(tail(f))))
            mar = xao_collect_and_validate_aliases(tail(tail(f)), ({} if (aliases is None) else aliases))
            mal = (tail(mar) if al_truthy(head(mar)) else aliases)
            sub = xao_scan_defuns_impure_pass_mod_a(tail(tail(f)), mpfx, imp, chg, mal)
            return xao_scan_defuns_impure_pass_mod_a(tail(forms), mod_pfx, tail(sub), (chg if al_truthy(chg) else head(sub)), aliases)
        elif (pairp(f) and
            al_truthy(xao_defun_head_p(head(f))) and
            (xao_proper_list_len(f) >= 4) and
            al_truthy(xao_fn_hdr_valid_p(head(tail(f))))):
            fhdr = head(tail(f))
            fname = xao_fn_hdr_name(fhdr)
            eparams = xao_fn_hdr_eparams(fhdr)
            epset = xao_eparams_set(eparams, {})
            tctx = xao_make_tctx(epset, aliases)
            qsym = (
                fname
                if (mod_pfx is None)
                else string_to_symbol((mod_pfx + "/" + string_downcase(str(fname))))
            )
            params = nth(2, f)
            if ((fname in imp) and (qsym in imp)):
                return xao_scan_defuns_impure_pass_mod_a(tail(forms), mod_pfx, imp, chg, aliases)
            else:
                pre, body = xao_split_def_parts_with(tail(tail(tail(f))), epset)
                tpset = xao_tparams_set(xao_fn_hdr_tparams(fhdr), {})
                pok = (lambda ok, _fps, _rp: ok)(*(xao_parse_params_with(params, True, True, tpset, tctx)))
                sh = (xao_shadow_add_params(params, {}) if al_truthy(pok) else {})
                has_eff = (True if (not (eparams is None)) else xao_prefix_has_cap_p(pre, epset))
                if (al_truthy(pok) and
                    (has_eff is None) and
                    al_truthy(xao_pure_expr_loop_ctx(xao_push_exprs_sh(body, sh, None), imp, tctx))):
                    return xao_scan_defuns_impure_pass_mod_a(tail(forms), mod_pfx, imp, chg, aliases)
                else:
                    return xao_scan_defuns_impure_pass_mod_a(tail(forms), mod_pfx, map_put(map_put(imp, fname, True), qsym, True), True, aliases)
        else:
            return xao_scan_defuns_impure_pass_mod_a(tail(forms), mod_pfx, imp, chg, aliases)

# Inter-procedural impurity fixpoint across top-level def/defun forms without pre-collected aliases.
def xao_scan_defuns_impure_pass_mod(forms: list[Any], mod_pfx, imp: XaoSymSet, chg: bool) -> tuple[bool, XaoSymSet]:
    return xao_scan_defuns_impure_pass_mod_a(forms, mod_pfx, imp, chg, None)

# Run one top-level pass marking functions with impure bodies in the interprocedural impurity map.
def xao_scan_defuns_impure_pass_a(forms: list[Any], imp: XaoSymSet, chg: bool, aliases) -> tuple[bool, XaoSymSet]:
    return xao_scan_defuns_impure_pass_mod_a(forms, None, imp, chg, aliases)

# Run one top-level pass marking functions with impure bodies without alias context.
def xao_scan_defuns_impure_pass(forms: list[Any], imp: XaoSymSet, chg: bool) -> tuple[bool, XaoSymSet]:
    return xao_scan_defuns_impure_pass_mod_a(forms, None, imp, chg, None)

# Iterate the interprocedural impurity scan until fixed point or pass cap with alias context `aliases`.
def xao_find_impure_defuns_loop_a(forms: list[Any], imp: XaoSymSet, lim: int, aliases) -> XaoSymSet:
    if (lim <= 0):
        return imp
    else:
        res = xao_scan_defuns_impure_pass_a(forms, imp, None, aliases)
        if (head(res) is None):
            return tail(res)
        else:
            return xao_find_impure_defuns_loop_a(forms, tail(res), al_wrap((lim - 1)), aliases)

# Compute the set of top-level and module-qualified functions that may have side effects under `aliases`.
def xao_find_impure_defuns_with(forms: list[Any], aliases) -> XaoSymSet:
    return xao_find_impure_defuns_loop_a(forms, {}, 16, aliases)

# Compute the set of top-level and module-qualified functions that may have side effects (auto-collecting top-level aliases).
def xao_find_impure_defuns(forms: list[Any]) -> XaoSymSet:
    ar = xao_collect_and_validate_aliases(forms, {})
    return xao_find_impure_defuns_loop_a(forms, {}, 16, (tail(ar) if al_truthy(head(ar)) else None))

# Recursively compile each argument pattern of an operator application pattern.
def xao_compile_pat_args(args, vars, acc):
    if (args is None):
        return reverse(acc)
    else:
        return xao_compile_pat_args(tail(args), vars, cons(xao_compile_pat(head(args), vars), acc))

# Compile an S-expression rewrite pattern into tagged pvar, plit, and papp nodes.
def xao_compile_pat(sexp, vars):
    if (symbolp(sexp) and al_truthy(member(sexp, vars))):
        return cons(sym("pvar"), sexp)
    elif (not pairp(sexp)):
        return cons(sym("plit"), sexp)
    elif (symbolp(head(sexp)) and al_eq(head(sexp), sym("quote"))):
        return cons(sym("plit"), sexp)
    elif (symbolp(head(sexp)) and al_truthy(xao_proper_list_p(sexp))):
        return [sym("papp"), head(sexp), xao_compile_pat_args(tail(sexp), vars, None)]
    else:
        return cons(sym("plit"), sexp)

# Collect pattern variables in left-to-right pre-order to detect reordering, duplication, or drops.
def xao_pat_var_seq_loop(stk, acc):
    if (stk is None):
        return reverse(acc)
    else:
        p = head(stk)
        rem = tail(stk)
        tag = head(p)
        if al_eq(tag, sym("pvar")):
            return xao_pat_var_seq_loop(rem, cons(tail(p), acc))
        elif al_eq(tag, sym("papp")):
            return xao_pat_var_seq_loop(xao_append_fast(nth(2, p), rem), acc)
        else:
            return xao_pat_var_seq_loop(rem, acc)

# Return the ordered sequence of pattern variable occurrences in a compiled pattern.
def xao_pat_var_seq(pat):
    return xao_pat_var_seq_loop([pat], None)

# Count total nodes in a compiled pattern using an explicit stack.
def xao_pat_size_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        p = head(stk)
        rem = tail(stk)
        if al_eq(head(p), sym("papp")):
            return xao_pat_size_loop(xao_append_fast(nth(2, p), rem), al_wrap((acc + 1)))
        else:
            return xao_pat_size_loop(rem, al_wrap((acc + 1)))

# Return the AST node size of a compiled pattern for tiered rewrite scheduling.
def xao_pat_size(pat):
    return xao_pat_size_loop([pat], 0)

# Deduplicate a list of symbols while preserving first-occurrence order.
def xao_uniq_syms_loop(xs: XaoSymList, acc: XaoSymList) -> XaoSymList:
    if (xs is None):
        return reverse(acc)
    else:
        return xao_uniq_syms_loop(tail(xs), xao_add_uniq_sym(head(xs), acc))

# Check that every required element appears in a list of available elements.
def xao_all_in_list_p[A](need: list[A], have: list[A]) -> bool:
    if (need is None):
        return True
    elif al_truthy(member(head(need), have)):
        return xao_all_in_list_p(tail(need), have)
    else:
        return None

# Construct a compiled 11-slot rewrite law vector with explicit purity and type/totality guards.
def xao_make_law_ex(name: str, is_bidi: bool, vars: XaoSymList, lhs_sexp, rhs_sexp, fpure: XaoSymList, bpure: XaoSymList, fwd_reqs: XaoReqList, bwd_reqs: XaoReqList) -> list[Any]:
    plhs = xao_compile_pat(lhs_sexp, vars)
    prhs = xao_compile_pat(rhs_sexp, vars)
    lseq = xao_pat_var_seq(plhs)
    rseq = xao_pat_var_seq(prhs)
    luniq = xao_uniq_syms_loop(lseq, None)
    runiq = xao_uniq_syms_loop(rseq, None)
    allv = xao_uniq_syms_loop(xao_append_fast(luniq, runiq), None)
    lsz = xao_pat_size(plhs)
    rsz = xao_pat_size(prhs)
    return [name, is_bidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, fwd_reqs, bwd_reqs]

# Build (var . total) guard requirements for every variable in `vars`.
def xao_total_reqs_for_vars(vars: XaoSymList, acc: XaoReqList) -> XaoReqList:
    if (vars is None):
        return reverse(acc)
    else:
        return xao_total_reqs_for_vars(tail(vars), cons(cons(head(vars), sym("total")), acc))

# Construct a custom rewrite law vector, requiring purity and totality for any variable reordered, dropped, or duplicated.
def xao_make_law(name: str, is_bidi: bool, vars: XaoSymList, lhs_sexp, rhs_sexp) -> list[Any]:
    plhs = xao_compile_pat(lhs_sexp, vars)
    prhs = xao_compile_pat(rhs_sexp, vars)
    lseq = xao_pat_var_seq(plhs)
    rseq = xao_pat_var_seq(prhs)
    luniq = xao_uniq_syms_loop(lseq, None)
    runiq = xao_uniq_syms_loop(rseq, None)
    allv = xao_uniq_syms_loop(xao_append_fast(luniq, runiq), None)
    same_seq = al_equal(lseq, rseq)
    fpure = (None if al_truthy(same_seq) else allv)
    bpure = (None if al_truthy(same_seq) else allv)
    treqs = (None if al_truthy(same_seq) else xao_total_reqs_for_vars(allv, None))
    lsz = xao_pat_size(plhs)
    rsz = xao_pat_size(prhs)
    return [name, is_bidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, treqs, treqs]

# Return the symbol name of a compiled rewrite law.
def xao_law_name(law: list[Any]) -> str:
    return al_at(law, 0)

# Return true if a compiled rewrite law is bidirectional.
def xao_law_bidi(law: list[Any]) -> bool:
    return al_at(law, 1)

# Return the deduplicated pattern variable list of a compiled law.
def xao_law_vars(law: list[Any]) -> XaoSymList:
    return al_at(law, 2)

# Return the compiled LHS pattern of a rewrite law.
def xao_law_lhs(law: list[Any]):
    return al_at(law, 3)

# Return the compiled RHS pattern of a rewrite law.
def xao_law_rhs(law: list[Any]):
    return al_at(law, 4)

# Return the list of pattern variables that must be pure for forward (LHS->RHS) application.
def xao_law_fwd_pure(law: list[Any]) -> XaoSymList:
    return al_at(law, 5)

# Return the list of pattern variables that must be pure for backward (RHS->LHS) application.
def xao_law_bwd_pure(law: list[Any]) -> XaoSymList:
    return al_at(law, 6)

# Return the compiled LHS pattern node size.
def xao_law_lhs_sz(law: list[Any]) -> int:
    return al_at(law, 7)

# Return the compiled RHS pattern node size.
def xao_law_rhs_sz(law: list[Any]) -> int:
    return al_at(law, 8)

# Return type/totality guard requirements for forward (LHS->RHS) law application.
def xao_law_fwd_reqs(law: list[Any]) -> XaoReqList:
    if (al_len(law) >= 11):
        return al_at(law, 9)
    else:
        return None

# Return type/totality guard requirements for backward (RHS->LHS) law application.
def xao_law_bwd_reqs(law: list[Any]) -> XaoReqList:
    return al_vec_get_or(law, 10, None)

# Reject unsafe rewrite directions with bare-variable LHS or unbound RHS variables.
def xao_dir_safe_p(pat, repl) -> bool:
    if al_eq(head(pat), sym("pvar")):
        return None
    else:
        lv = xao_pat_var_seq(pat)
        rv = xao_pat_var_seq(repl)
        return xao_all_in_list_p(rv, lv)

# Insert compiled laws into a linear HAMT map keyed by law name.
def xao_build_law_map_loop(laws: list[list[Any]], m: XaoUniqLawMap) -> XaoUniqLawMap:
    if (laws is None):
        return m
    else:
        law = head(laws)
        return xao_build_law_map_loop(tail(laws), map_put(m, xao_law_name(law), law))

# Build a name-indexed lookup map of compiled rewrite laws for the proof verifier and cert emitter.
def xao_build_law_map(laws: list[list[Any]]) -> XaoLawMap:
    return xao_build_law_map_loop(laws, {})

# Parse and structurally validate one custom (law ...) or (bidi-law ...) S-expression.
def xao_parse_law_form(form):
    if (not (pairp(form) and al_truthy(xao_list_len_eq(form, 5)))):
        return cons(None, ("invalid law form (expected 5 elements): " + format_sexp(form)))
    else:
        hd = nth(0, form)
        name = nth(1, form)
        vars = nth(2, form)
        lhs = nth(3, form)
        rhs = nth(4, form)
        if (not (al_eq(hd, sym("law")) or al_eq(hd, sym("bidi-law")))):
            return cons(None, ("expected law or bidi-law, got: " + format_sexp(hd)))
        elif (not symbolp(name)):
            return cons(None, ("law name must be symbol: " + format_sexp(name)))
        elif (not (al_truthy(xao_proper_list_p(vars)) and al_truthy(xao_all_symbols_p(vars)))):
            return cons(None, ("law vars must be symbol list: " + format_sexp(vars)))
        else:
            is_bidi = al_eq(hd, sym("bidi-law"))
            law = xao_make_law(name, is_bidi, vars, lhs, rhs)
            if (not al_truthy(xao_dir_safe_p(xao_law_lhs(law), xao_law_rhs(law)))):
                return cons(None, ("unsafe law LHS->RHS (bare var or unbound RHS var): " + str(name)))
            elif (al_truthy(is_bidi) and (not al_truthy(xao_dir_safe_p(xao_law_rhs(law), xao_law_lhs(law))))):
                return cons(None, ("unsafe bidi-law RHS->LHS: " + str(name)))
            else:
                return cons(True, law)

# Randomised differential sanity check for USER-SUPPLIED laws.  Both sides are evaluated
# with the runtime's integer semantics: + - * are unbounded integers, fx+ fx- fx* wrap to the signed 61-bit
# fixnum range exactly like the native fx ops, fxand/fxor/fxxor act on 61-bit values.  Variables are sampled
# from 0, +-1, small values, powers of two up to 2^62 (and +-1 around them), values around the fixnum limits and
# pseudo-random 61-bit integers.  A law whose sides are evaluable and ever differ is rejected.  Laws using any
# operator or literal we cannot evaluate here are not checked (trusted; a per-law note is printed on stderr).
# This is a sanity filter, NOT a proof.
# Compute 2^k as an exact integer for 61-bit fixnum wraparound and differential law sampling.
def xao_ls_pow2(k):
    if (k <= 0):
        return 1
    elif (k < 60):
        return al_wrap((1 << (k & 63)))
    elif al_num_eq(k, 60):
        return 1152921504606846976
    elif al_num_eq(k, 61):
        return 2305843009213693952
    elif al_num_eq(k, 62):
        return 4611686018427387904
    else:
        return (2 * xao_ls_pow2(al_wrap((k - 1))))

# Wrap an unbounded integer into Alien's signed 61-bit fixnum range for differential law testing.
def xao_ls_fix_wrap(v):
    return (((v + 1152921504606846976) % 2305843009213693952) - 1152921504606846976)

# Return true if an operator is a 61-bit wrapping/bitwise fixnum op handled by the law sanity checker.
def xao_ls_fix_op_p(op):
    return (
        al_eq(op, sym("fx+")) or
        (
            al_eq(op, sym("fx-")) or
            (
                al_eq(op, sym("fx*")) or
                (al_eq(op, sym("fxand")) or (al_eq(op, sym("fxor")) or al_eq(op, sym("fxxor"))))
            )
        )
    )

# Evaluate all argument patterns under a sampled integer environment, short-circuiting if unevaluable.
def xao_ls_eval_args(args, env, acc):
    if (args is None):
        return reverse(acc)
    else:
        r = xao_ls_eval(head(args), env)
        if (r is None):
            return None
        else:
            return xao_ls_eval_args(tail(args), env, cons(tail(r), acc))

# Fold variadic unbounded +, -, or * across evaluated integer arguments in the law sanity checker.
def xao_ls_fold(op, xs, acc):
    if (xs is None):
        return acc
    elif al_eq(op, sym("+")):
        return xao_ls_fold(op, tail(xs), (acc + head(xs)))
    elif al_eq(op, sym("-")):
        return xao_ls_fold(op, tail(xs), (acc - head(xs)))
    elif al_eq(op, sym("*")):
        return xao_ls_fold(op, tail(xs), (acc * head(xs)))
    else:
        return acc

# Apply exact integer or 61-bit wrapping fixnum semantics during differential custom-law testing.
def xao_ls_apply(op, vs):
    if (vs is None):
        return None
    elif ((al_eq(op, sym("+")) or al_eq(op, sym("-")) or al_eq(op, sym("*"))) and (tail(vs) is None)):
        if al_eq(op, sym("-")):
            return cons(True, (0 - head(vs)))
        else:
            return cons(True, head(vs))
    elif (al_eq(op, sym("+")) or al_eq(op, sym("-")) or al_eq(op, sym("*"))):
        return cons(True, xao_ls_fold(op, tail(vs), head(vs)))
    elif al_truthy(xao_ls_fix_op_p(op)):
        if (pairp(tail(vs)) and (tail(tail(vs)) is None)):
            a = xao_ls_fix_wrap(head(vs))
            b = xao_ls_fix_wrap(head(tail(vs)))
            return cons(
                True,
                (xao_ls_fix_wrap((a + b)) if al_eq(op, sym("fx+")) else (xao_ls_fix_wrap((a - b)) if al_eq(op, sym("fx-")) else (xao_ls_fix_wrap((a * b)) if al_eq(op, sym("fx*")) else ((a & b) if al_eq(op, sym("fxand")) else ((a | b) if al_eq(op, sym("fxor")) else (a ^ b))))))
            )
        else:
            return None
    else:
        return None

# pat: compiled pattern; returns (cons t int) or nil when not evaluable
def xao_ls_eval(pat, env):
    tag = head(pat)
    if al_eq(tag, sym("pvar")):
        v = env.get(tail(pat))
        if (v is None):
            return None
        else:
            return cons(True, head(v))
    elif al_eq(tag, sym("plit")):
        if al_truthy(xao_int_lit_p(tail(pat))):
            return cons(True, tail(pat))
        else:
            return None
    elif al_eq(tag, sym("papp")):
        vs = xao_ls_eval_args(nth(2, pat), env, None)
        if ((vs is None) and (not (nth(2, pat) is None))):
            return None
        else:
            return xao_ls_apply(nth(1, pat), vs)
    else:
        return None

# first thing in pat the evaluator cannot handle (operator name / literal text), or nil
def xao_ls_unsupported_args(args):
    if (args is None):
        return None
    else:
        r = xao_ls_unsupported(head(args))
        if al_truthy(r):
            return r
        else:
            return xao_ls_unsupported_args(tail(args))

# Return the first operator or non-integer literal in a pattern that the differential law checker cannot evaluate.
def xao_ls_unsupported(pat):
    tag = head(pat)
    if al_eq(tag, sym("pvar")):
        return None
    elif al_eq(tag, sym("plit")):
        if al_truthy(xao_int_lit_p(tail(pat))):
            return None
        else:
            return format_sexp(tail(pat))
    elif al_eq(tag, sym("papp")):
        op = nth(1, pat)
        if (al_eq(op, sym("+")) or
            al_eq(op, sym("-")) or
            al_eq(op, sym("*")) or
            al_truthy(xao_ls_fix_op_p(op))):
            return xao_ls_unsupported_args(nth(2, pat))
        else:
            return str(op)
    else:
        return "?"

# value pool for sampling: index -> integer
def xao_ls_special(k):
    m = (k % 12)
    if al_num_eq(m, 0):
        return 0
    elif al_num_eq(m, 1):
        return 1
    elif al_num_eq(m, 2):
        return -1
    elif al_num_eq(m, 3):
        return 1152921504606846975
    elif al_num_eq(m, 4):
        return -1152921504606846976
    elif al_num_eq(m, 5):
        return 1152921504606846974
    elif al_num_eq(m, 6):
        return -1152921504606846975
    elif al_num_eq(m, 7):
        return 2305843009213693952
    elif al_num_eq(m, 8):
        return 4611686018427387904
    elif al_num_eq(m, 9):
        return 2
    elif al_num_eq(m, 10):
        return -2
    else:
        return 1073741824

# Sample a single integer test value spanning small ints, fixnum boundaries, powers of two, and random 61-bit values.
def xao_ls_sample(s2, s3):
    kind = (al_div(s2, 16) % 5)
    sel = (al_div(s2, 4096) % 4096)
    if al_num_eq(kind, 0):
        return ((sel % 41) - 20)
    elif al_num_eq(kind, 1):
        return xao_ls_special(sel)
    elif al_num_eq(kind, 2):
        p = xao_ls_pow2((sel % 63))
        d = ((al_div(sel, 64) % 3) - 1)
        v = (p + d)
        if al_num_eq((al_div(sel, 256) % 2), 0):
            return v
        else:
            return (0 - v)
    elif al_num_eq(kind, 3):
        return xao_ls_fix_wrap(((s3 * 1073741824) + s2))
    else:
        return ((sel % 9) - 4)

# Generate a deterministic pseudo-random integer assignment for all pattern variables of a custom law.
def xao_ls_assign(vars, seed, env):
    if (vars is None):
        return env
    else:
        s2 = (((seed * 1103515245) + 12345) % 2147483648)
        s3 = (((s2 * 1103515245) + 12345) % 2147483648)
        v = xao_ls_sample(s2, s3)
        return xao_ls_assign(tail(vars), s3, map_put(env, head(vars), [v]))

# Run one differential trial comparing LHS and RHS values of a custom law (1=eq, -1=differ, 0=unevaluable).
def xao_ls_trial(law, i):
    env = xao_ls_assign(xao_law_vars(law), (977 + (i * 7919)), {})
    l = xao_ls_eval(xao_law_lhs(law), env)
    r = xao_ls_eval(xao_law_rhs(law), env)
    if ((l is None) or (r is None)):
        return 0
    elif al_num_eq(tail(l), tail(r)):
        return 1
    else:
        return -1

# returns nil when ok / not checkable, else an error string
def xao_law_sanity_loop(law, i, n):
    if (i >= n):
        return None
    else:
        r = xao_ls_trial(law, i)
        if al_num_eq(r, -1):
            return ("custom law " + str(xao_law_name(law)) + " rejected: its two sides differ on an integer assignment (randomised differential check)")
        elif al_num_eq(r, 0):
            return None
        else:
            return xao_law_sanity_loop(law, al_wrap((i + 1)), n)

# Run 512 randomized differential integer trials to reject blatantly unsound custom rewrite laws.
def xao_law_sanity(law):
    return xao_law_sanity_loop(law, 0, 512)

# stderr note for a law the check cannot evaluate (it stays trusted)
# !caps: (!io !fs)
def xao_law_unchecked_note(law):
    u = (
        lambda a:
            (a if al_truthy(a) else xao_ls_unsupported(xao_law_rhs(law)))
    )(xao_ls_unsupported(xao_law_lhs(law)))
    if (u is None):
        return None
    else:
        return xao_write_stderr(("custom law " + str(xao_law_name(law)) + ": not checked (uses unsupported operator " + u + "); trusted\n"))

# Parse custom law forms, rejecting built-in name collisions and laws failing the differential sanity check.
def xao_parse_law_forms_loop(forms: list[Any], bmap: XaoSymSet, acc: list[list[Any]]) -> tuple[bool, Any]:
    if (forms is None):
        return cons(True, reverse(acc))
    else:
        return xao_let_ok(law(xao_parse_law_form(head(forms)))(), (
            lambda lname:
                (
                    cons(None, ("custom law name collides with built-in law: " + str(lname)))
                    if (al_eq(lname, sym("const-fold")) or (lname in bmap))
                    else (
                        lambda bad:
                            (
                                xao_parse_law_forms_loop(tail(forms), bmap, cons(law, acc))
                                if (bad is None)
                                else cons(None, bad)
                            )
                    )(xao_law_sanity(law))
                )
        )(xao_law_name(law)))

# Parse and sanity-check a list of custom law forms against the built-in law name table, rejecting improper/dotted lists.
def xao_parse_law_forms(forms: list[Any]) -> tuple[bool, Any]:
    bad = xao_improper_code(forms)
    if (not (bad is None)):
        return cons(None, ("invalid law form (improper/dotted list not allowed): " + format_sexp(bad)))
    else:
        return xao_parse_law_forms_loop(forms, xao_builtin_law_names_map(), None)

# Read, parse, and sanity-check a custom --laws file.
# !caps: (!fs-ro !try)
def xao_load_laws_file(path: str) -> tuple[bool, Any]:
    if (not al_truthy(xao_regular_file_p(path))):
        return cons(None, ("laws file not found: " + path))
    else:
        rd = xa_try((lambda : read_file(path)))
        if (not al_eq(al_at(rd, 0), sym("ok"))):
            return cons(None, ("cannot read file: " + path))
        else:
            pres = xao_parse_lisp(al_at(rd, 1))
            if (head(pres) is None):
                return cons(None, ("failed to parse laws file " + path + ": " + tail(pres)))
            else:
                return xao_parse_law_forms(tail(pres))

# Emit the name-only view from the same declarations without expanding the law forms.
# macro
def xao_law_suite_names(*laws):
    if (laws is None):
        return None
    else:
        return [sym("cons"), [sym("quote"), head(tail(head(laws)))], [sym("xao-law-suite-names"), *tail(laws)]]

# Preserve the original law construction while deriving the name list from the same declarations.
# macro
def xao_builtin_law_suite(bindings, *laws):
    return [sym("progn"), [sym("def"), sym("xao-builtin-law-names"), None, [sym("xao-law-suite-names"), *laws]], [sym("def"), sym("xao-builtin-laws"), None, [sym("let"), bindings, [sym("list"), *laws]]]]

xao_builtin_law_suite((rx_fix([cons(sym("x"), sym("fix"))]))(
    rx_tint([cons(sym("x"), sym("total-int"))]),
    rx_tfix([cons(sym("x"), sym("total-fix"))]),
    rxy_fix_int([cons(sym("x"), sym("fix")), cons(sym("y"), sym("total-int"))]),
    rxy_tint([cons(sym("x"), sym("total-int")), cons(sym("y"), sym("total-int"))]),
    rxy_fix([cons(sym("x"), sym("fix")), cons(sym("y"), sym("total-fix"))]),
    rxy_tfix([cons(sym("x"), sym("total-fix")), cons(sym("y"), sym("total-fix"))]),
    rxyz_tint(
        [
            cons(sym("x"), sym("total-int")),
            cons(sym("y"), sym("total-int")),
            cons(sym("z"), sym("total-int"))
        ]
    ),
    rxyz_tfix(
        [
            cons(sym("x"), sym("total-fix")),
            cons(sym("y"), sym("total-fix")),
            cons(sym("z"), sym("total-fix"))
        ]
    ),
    rc_total([cons(sym("c"), sym("total"))]),
    rxs_total([cons(sym("xs"), sym("total"))]),
    rab_total([cons(sym("a"), sym("total")), cons(sym("b"), sym("total"))])
), xao_def_law(add_zero_r, None, x(), (x + 0), x, None, None, rx_fix), xao_def_law(add_zero_l, None, x(), (0 + x), x, None, None, rx_fix), xao_def_law(sub_zero_r, None, x(), (x - 0), x, None, None, rx_fix), xao_def_law(sub_self, None, x(), (x - x), 0, x(), None, rx_tint), xao_def_law(mul_one_r, None, x(), (x * 1), x, None, None, rx_fix), xao_def_law(mul_one_l, None, x(), (1 * x), x, None, None, rx_fix), xao_def_law(mul_zero_r, None, x(), (x * 0), 0, x(), None, rx_tint), xao_def_law(mul_zero_l, None, x(), (0 * x), 0, x(), None, rx_tint), xao_def_law(add_sub_cancel, None, x(y), ((x - y) + y), x, y(), None, rxy_fix_int), xao_def_law(sub_add_cancel, None, x(y), ((x + y) - y), x, y(), None, rxy_fix_int), xao_def_law(fxadd_zero_r, None, x(), al_wrap((x + 0)), x, None, None, rx_fix), xao_def_law(fxadd_zero_l, None, x(), al_wrap((0 + x)), x, None, None, rx_fix), xao_def_law(fxsub_zero_r, None, x(), al_wrap((x - 0)), x, None, None, rx_fix), xao_def_law(fxsub_self, None, x(), al_wrap((x - x)), 0, x(), None, rx_tfix), xao_def_law(fxadd_sub_cancel, None, x(y), al_wrap((al_wrap((x - y)) + y)), x, y(), None, rxy_fix), xao_def_law(fxsub_add_cancel, None, x(y), al_wrap((al_wrap((x + y)) - y)), x, y(), None, rxy_fix), xao_def_law(fxmul_one_r, None, x(), al_wrap((x * 1)), x, None, None, rx_fix), xao_def_law(fxmul_one_l, None, x(), al_wrap((1 * x)), x, None, None, rx_fix), xao_def_law(fxmul_zero_r, None, x(), al_wrap((x * 0)), 0, x(), None, rx_tfix), xao_def_law(fxmul_zero_l, None, x(), al_wrap((0 * x)), 0, x(), None, rx_tfix), xao_def_law(fxmul_2_r, None, x(), al_wrap((x * 2)), al_wrap((x << 1))), xao_def_law(fxmul_4_r, None, x(), al_wrap((x * 4)), al_wrap((x << 2))), xao_def_law(fxmul_8_r, None, x(), al_wrap((x * 8)), al_wrap((x << 3))), xao_def_law(fxmul_2_l, None, x(), al_wrap((2 * x)), al_wrap((x << 1))), xao_def_law(fxmul_4_l, None, x(), al_wrap((4 * x)), al_wrap((x << 2))), xao_def_law(fxmul_8_l, None, x(), al_wrap((8 * x)), al_wrap((x << 3))), xao_def_law(fxand_zero_r, None, x(), (x & 0), 0, x(), None, rx_tfix), xao_def_law(fxand_zero_l, None, x(), (0 & x), 0, x(), None, rx_tfix), xao_def_law(fxor_zero_r, None, x(), (x | 0), x, None, None, rx_fix), xao_def_law(fxor_zero_l, None, x(), (0 | x), x, None, None, rx_fix), xao_def_law(fxxor_zero_r, None, x(), (x ^ 0), x, None, None, rx_fix), xao_def_law(fxxor_zero_l, None, x(), (0 ^ x), x, None, None, rx_fix), xao_def_law(fxxor_self, None, x(), (x ^ x), 0, x(), None, rx_tfix), xao_def_law(fxshl_zero, None, x(), al_wrap((x << 0)), x, None, None, rx_fix), xao_def_law(fxshr_zero, None, x(), (x >> 0), x, None, None, rx_fix), xao_def_law(add_comm, True, x(y), (x + y), (y + x), x(y), x(y), rxy_tint, rxy_tint), xao_def_law(add_assoc, True, x(y, z), ((x + y) + z), (x + (y + z)), x(y, z), x(y, z), rxyz_tint, rxyz_tint), xao_def_law(mul_comm, True, x(y), (x * y), (y * x), x(y), x(y), rxy_tint, rxy_tint), xao_def_law(mul_distrib, True, x(y, z), (x * (y + z)), ((x * y) + (x * z)), x(y, z), x(y, z), rxyz_tint, rxyz_tint), xao_def_law(fxadd_comm, True, x(y), al_wrap((x + y)), al_wrap((y + x)), x(y), x(y), rxy_tfix, rxy_tfix), xao_def_law(fxadd_assoc, True, x(y, z), al_wrap((al_wrap((x + y)) + z)), al_wrap((x + al_wrap((y + z)))), x(y, z), x(y, z), rxyz_tfix, rxyz_tfix), xao_def_law(fxmul_comm, True, x(y), al_wrap((x * y)), al_wrap((y * x)), x(y), x(y), rxy_tfix, rxy_tfix), xao_def_law(fxmul_distrib, True, x(y, z), al_wrap((x * al_wrap((y + z)))), al_wrap((al_wrap((x * y)) + al_wrap((x * z)))), x(y, z), x(y, z), rxyz_tfix, rxyz_tfix), xao_def_law(if_true, None, a(b), (a if True else b), a), xao_def_law(if_false, None, a(b), (a if al_truthy(None) else b), b), xao_def_law(if_same, None, c(a), (a if al_truthy(c) else a), a, c(a), None, rc_total), xao_def_law(and_true, None, x(), (x if True else None), x), xao_def_law(and_false, None, x(), (x if al_truthy(None) else None), None), xao_def_law(or_false, None, x(), (None if al_truthy(None) else x), x), xao_def_law(or_true, None, x(), (True if True else x), True), xao_def_law(append_nil_l, None, xs(), append(None, xs), xs, None, None, rxs_total), xao_def_law(car_cons, None, a(b), head(cons(a, b)), a, b(), None, rab_total), xao_def_law(cdr_cons, None, a(b), tail(cons(a, b)), b, a(), None, rab_total))

# Return true if an operator supports constant folding in the e-graph and proof verifier: fixnum ops only, since the
# compiler types generic + - * results as `any` and a folded i64 literal could expose a static type error.
def xao_const_fold_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("fx+")):
        return True
    elif al_equal(__xar_case_k, sym("fx-")):
        return True
    elif al_equal(__xar_case_k, sym("fx*")):
        return True
    else:
        return None

# Folding to a boxed literal can change identity through constant pooling.
def xao_fold_fixnum_result(r):
    if al_truthy(xao_fixnum_fits(r)):
        return cons(True, r)
    else:
        return cons(None, None)

# Evaluate a binary fixnum-op constant fold when both operands are integers and the result fits in a tagged fixnum
# (generic + - * never fold: see xao-const-fold-op-p).
def xao_eval_const_fold(op, a, b):
    if (not (al_truthy(xao_int_lit_p(a)) and al_truthy(xao_int_lit_p(b)))):
        return cons(None, None)
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("fx+")):
            return xao_fold_fx_bin(_plus_, a, b)
        elif al_equal(__xar_case_k, sym("fx-")):
            return xao_fold_fx_bin(_, a, b)
        elif al_equal(__xar_case_k, sym("fx*")):
            return xao_fold_fx_bin(_star_, a, b)
        else:
            return cons(None, None)

# Generic + - * fold for the root exception and proof emission only (the compiler types generic arithmetic as `any`,
# so a folded fixnum literal is safe only where the declared return type is i64).
def xao_eval_generic_fold(op, a, b):
    if (not (al_truthy(xao_int_lit_p(a)) and al_truthy(xao_int_lit_p(b)))):
        return cons(None, None)
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("+")):
            return xao_fold_fixnum_result((a + b))
        elif al_equal(__xar_case_k, sym("-")):
            return xao_fold_fixnum_result((a - b))
        elif al_equal(__xar_case_k, sym("*")):
            return xao_fold_fixnum_result((a * b))
        else:
            return cons(None, None)

# Match a list of compiled patterns pointwise against a list of S-expression arguments.
def xao_match_sexp_list(pats, exprs, env):
    if ((pats is None) and (exprs is None)):
        return cons(True, env)
    elif ((pats is None) or (exprs is None)):
        return None
    else:
        r1 = xao_match_sexp(head(pats), head(exprs), env)
        if (r1 is None):
            return None
        else:
            return xao_match_sexp_list(tail(pats), tail(exprs), tail(r1))

# Match a compiled law pattern against a concrete S-expression for zero-trust proof step verification.
def xao_match_sexp(pat, expr, env):
    tag = head(pat)
    if al_eq(tag, sym("pvar")):
        v = tail(pat)
        if (v in env):
            if al_equal(env.get(v), expr):
                return cons(True, env)
            else:
                return None
        else:
            return cons(True, map_put(env, v, expr))
    elif al_eq(tag, sym("plit")):
        if al_equal(tail(pat), expr):
            return cons(True, env)
        else:
            return None
    elif al_eq(tag, sym("papp")):
        if (pairp(expr) and
            symbolp(head(expr)) and
            al_eq(head(expr), nth(1, pat)) and
            al_truthy(xao_proper_list_p(tail(expr)))):
            return xao_match_sexp_list(nth(2, pat), tail(expr), env)
        else:
            return None
    else:
        return None

# Instantiate a list of compiled argument patterns under a matched substitution environment.
def xao_subst_sexp_list(pats, env, acc):
    if (pats is None):
        return cons(True, reverse(acc))
    else:
        return xao_let_ok((v(xao_subst_sexp(head(pats), env)))(), xao_subst_sexp_list(tail(pats), env, cons(v, acc)))

# Instantiate a compiled RHS pattern under a matched substitution environment to check a proof step.
def xao_subst_sexp(pat, env):
    tag = head(pat)
    if al_eq(tag, sym("pvar")):
        v = tail(pat)
        if (v in env):
            return cons(True, env.get(v))
        else:
            return cons(None, None)
    elif al_eq(tag, sym("plit")):
        return cons(True, tail(pat))
    elif al_eq(tag, sym("papp")):
        return xao_let_ok((args(xao_subst_sexp_list(nth(2, pat), env, None)))(), cons(True, cons(nth(1, pat), args)))
    else:
        return cons(None, None)

# Return true if an expression is an exact integer literal (excluding f64 floats).
def xao_int_lit_p(expr):
    return (numberp(expr) and al_bool((not f64p(expr))))

# Return true if a variable is statically known to hold a 61-bit fixnum.
def xao_var_is_fix_p(s: str, int_vars: XaoSymAnyMap) -> bool:
    k = al_map_get_or(int_vars, s, None)
    return (al_eq(k, sym("fix")) or al_eq(k, True))

# Return true if a variable is statically known to hold an exact integer (fixnum or BigInt).
def xao_var_is_int_p(s: str, int_vars: XaoSymAnyMap) -> bool:
    k = al_map_get_or(int_vars, s, None)
    return (al_eq(k, sym("int")) or (al_eq(k, sym("fix")) or al_eq(k, True)))

# Return true if a variable is statically known to hold a proper list.
def xao_var_is_list_p(s: str, int_vars: XaoSymAnyMap) -> bool:
    return al_eq(al_map_get_or(int_vars, s, None), sym("list"))

# Return the final element of a non-empty proper list.
def xao_last_elem[A](xs: list[A]) -> A:
    if (tail(xs) is None):
        return head(xs)
    else:
        return xao_last_elem(tail(xs))

# Return true if an operator is one of the 61-bit fixnum arithmetic or bitwise ops.
def xao_fix_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("fx+")):
        return True
    elif al_equal(__xar_case_k, sym("fx-")):
        return True
    elif al_equal(__xar_case_k, sym("fx*")):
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

# Return true if a unary operator always returns an integer when it does not trap.
def xao_int_ret1_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("len")):
        return True
    elif al_equal(__xar_case_k, sym("length")):
        return True
    elif al_equal(__xar_case_k, sym("string-length")):
        return True
    elif al_equal(__xar_case_k, sym("vec-len")):
        return True
    elif al_equal(__xar_case_k, sym("map-len")):
        return True
    elif al_equal(__xar_case_k, sym("char-code")):
        return True
    else:
        return None

# Verify that every argument expression produces an exact integer result.
def xao_int_expr_list_p(args, shadow, int_vars):
    if (args is None):
        return True
    elif al_truthy(xao_int_result_p(head(args), shadow, int_vars)):
        return xao_int_expr_list_p(tail(args), shadow, int_vars)
    else:
        return None

# Conservatively prove that an expression evaluates to an exact integer whenever it does not trap.
def xao_int_result_p(expr, shadow, int_vars):
    if al_truthy(xao_int_lit_p(expr)):
        return True
    elif symbolp(expr):
        return xao_var_is_int_p(expr, int_vars)
    elif (pairp(expr) and symbolp(head(expr)) and al_truthy(xao_proper_list_p(expr))):
        op = head(expr)
        alen = xao_proper_list_len(tail(expr))
        if (op in shadow):
            return None
        elif al_truthy(xao_fix_op_p(op)):
            return (al_bool(al_num_eq(alen, 2)) or (al_eq(op, sym("fx-")) and al_bool(al_num_eq(alen, 1))))
        elif al_truthy(xao_int_ret1_op_p(op)):
            return al_bool(al_num_eq(alen, 1))
        elif (al_eq(op, sym("+")) or al_eq(op, sym("-")) or al_eq(op, sym("*"))):
            return (
                xao_int_expr_list_p(tail(expr), shadow, int_vars)
                if (al_num_eq(alen, 2) or (al_eq(op, sym("-")) and al_num_eq(alen, 1)))
                else None
            )
        else:
            return None
    else:
        return None

# Conservatively prove that an expression evaluates to a 61-bit fixnum (safe for eq identity preservation).
def xao_fix_result_p(expr, shadow, int_vars):
    if al_truthy(xao_int_lit_p(expr)):
        return xao_fixnum_fits(expr)
    elif symbolp(expr):
        return xao_var_is_fix_p(expr, int_vars)
    elif (pairp(expr) and symbolp(head(expr)) and al_truthy(xao_proper_list_p(expr))):
        op = head(expr)
        alen = xao_proper_list_len(tail(expr))
        return (
            (
                (al_bool(al_num_eq(alen, 2)) or (al_eq(op, sym("fx-")) and al_bool(al_num_eq(alen, 1))))
                if al_truthy(xao_fix_op_p(op))
                else None
            )
            if (not (op in shadow))
            else None
        )
    else:
        return None

# Verify that every expression in a list is both total (trap-free) and produces a 61-bit fixnum.
def xao_total_fix_list_p(args, shadow, int_vars):
    if (args is None):
        return True
    elif al_truthy(xao_total_fix_p(head(args), shadow, int_vars)):
        return xao_total_fix_list_p(tail(args), shadow, int_vars)
    else:
        return None

# Prove that an expression evaluates without trapping to a 61-bit fixnum.
def xao_total_fix_p(expr, shadow, int_vars):
    if al_truthy(xao_int_lit_p(expr)):
        return xao_fixnum_fits(expr)
    elif symbolp(expr):
        return xao_var_is_fix_p(expr, int_vars)
    elif (pairp(expr) and symbolp(head(expr)) and al_truthy(xao_proper_list_p(expr))):
        op = head(expr)
        args = tail(expr)
        if ((op in shadow) or (not al_truthy(xao_fix_op_p(op)))):
            return None
        else:
            alen = xao_proper_list_len(args)
            return (
                xao_total_fix_list_p(args, shadow, int_vars)
                if (al_num_eq(alen, 2) or (al_eq(op, sym("fx-")) and al_num_eq(alen, 1)))
                else None
            )
    else:
        return None

# Verify that every expression in a list is both total (trap-free) and produces an exact integer.
def xao_total_int_list_p(args, shadow, int_vars):
    if (args is None):
        return True
    elif al_truthy(xao_total_int_p(head(args), shadow, int_vars)):
        return xao_total_int_list_p(tail(args), shadow, int_vars)
    else:
        return None

# Prove that an expression evaluates without trapping to an exact integer.
def xao_total_int_p(expr, shadow, int_vars):
    if al_truthy(xao_int_lit_p(expr)):
        return True
    elif symbolp(expr):
        return xao_var_is_int_p(expr, int_vars)
    elif (pairp(expr) and symbolp(head(expr)) and al_truthy(xao_proper_list_p(expr))):
        op = head(expr)
        args = tail(expr)
        if (op in shadow):
            return None
        elif (al_eq(op, sym("+")) or al_eq(op, sym("-")) or al_eq(op, sym("*"))):
            alen = xao_proper_list_len(args)
            return (
                xao_total_int_list_p(args, shadow, int_vars)
                if (al_num_eq(alen, 2) or (al_eq(op, sym("-")) and al_num_eq(alen, 1)))
                else None
            )
        elif al_truthy(xao_fix_op_p(op)):
            alen = xao_proper_list_len(args)
            return (
                xao_total_fix_list_p(args, shadow, int_vars)
                if (al_num_eq(alen, 2) or (al_eq(op, sym("fx-")) and al_num_eq(alen, 1)))
                else None
            )
        else:
            return None
    else:
        return None

# Conservatively prove that an expression produces a proper list whenever it does not trap.
def xao_list_result_p(expr, shadow, int_vars):
    if (expr is None):
        return al_bool((not (sym("__xa_nil_sym") in shadow)))
    elif symbolp(expr):
        return xao_var_is_list_p(expr, int_vars)
    elif (pairp(expr) and symbolp(head(expr)) and al_truthy(xao_proper_list_p(expr))):
        op = head(expr)
        if al_eq(op, sym("quote")):
            return (xao_proper_list_p(head(tail(expr))) if al_truthy(xao_list_len_eq(expr, 2)) else None)
        elif (op in shadow):
            return None
        elif al_eq(op, sym("list")):
            return True
        elif al_eq(op, sym("reverse")):
            return xao_list_len_eq(tail(expr), 1)
        elif al_eq(op, sym("cons")):
            return (
                xao_list_result_p(nth(2, expr), shadow, int_vars)
                if al_truthy(xao_list_len_eq(tail(expr), 2))
                else None
            )
        elif al_eq(op, sym("append")):
            args = tail(expr)
            if (args is None):
                return True
            else:
                return xao_list_result_p(xao_last_elem(args), shadow, int_vars)
        else:
            return None
    else:
        return None

# Return true if a unary type/boolean predicate never traps on any Alien value.
def xao_total_pred1_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("not")):
        return True
    elif al_equal(__xar_case_k, sym("null")):
        return True
    elif al_equal(__xar_case_k, sym("pairp")):
        return True
    elif al_equal(__xar_case_k, sym("numberp")):
        return True
    elif al_equal(__xar_case_k, sym("stringp")):
        return True
    elif al_equal(__xar_case_k, sym("symbolp")):
        return True
    elif al_equal(__xar_case_k, sym("vecp")):
        return True
    elif al_equal(__xar_case_k, sym("mapp")):
        return True
    elif al_equal(__xar_case_k, sym("pidp")):
        return True
    elif al_equal(__xar_case_k, sym("f64p")):
        return True
    elif al_equal(__xar_case_k, sym("f32-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("f64-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("i32-vecp")):
        return True
    elif al_equal(__xar_case_k, sym("u8-vecp")):
        return True
    else:
        return None

# Return true if an operator is a binary exact-integer comparison (<, >, <=, >=, =).
def xao_total_cmp_int_op_p(op):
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
    else:
        return None

# Return true if an operator is a binary fixnum comparison (fx<, fx>, fx<=, fx>=, fx=).
def xao_total_cmp_fix_op_p(op):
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

# Verify that every expression in a list is guaranteed not to trap under type/effect context `tctx`.
def xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx):
    if (args is None):
        return True
    elif al_truthy(xao_total_expr_ctx_p(head(args), shadow, int_vars, tctx)):
        return xao_total_expr_list_ctx_p(tail(args), shadow, int_vars, tctx)
    else:
        return None

# Conservatively prove that an expression terminates without trapping and references only in-scope variables under `tctx`.
def xao_total_expr_ctx_p(expr, shadow, int_vars, tctx):
    if (not pairp(expr)):
        if (symbolp(expr) and (not al_eq(expr, True)) and (not (expr is None))):
            ivk = al_map_get_or(int_vars, expr, None)
            return (
                al_eq(al_map_get_or(shadow, expr, None), True) or
                (al_bool((not (ivk is None))) and al_bool((not al_eq(ivk, sym("non-int")))))
            )
        else:
            return True
    elif (not (symbolp(head(expr)) and al_truthy(xao_proper_list_p(expr)))):
        return None
    else:
        op = head(expr)
        args = tail(expr)
        if al_eq(op, sym("quote")):
            return xao_list_len_eq(args, 1)
        elif al_eq(op, sym("if")):
            alen = xao_proper_list_len(args)
            return (
                xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx)
                if (al_num_eq(alen, 2) or al_num_eq(alen, 3))
                else None
            )
        elif (al_eq(op, sym("and")) or al_eq(op, sym("or")) or al_eq(op, sym("progn"))):
            return xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx)
        elif (op in shadow):
            return None
        else:
            alen = xao_proper_list_len(args)
            if al_truthy(xao_total_pred1_op_p(op)):
                return (xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx) if al_num_eq(alen, 1) else None)
            elif (al_eq(op, sym("eq")) or
                al_eq(op, sym("equal")) or
                al_eq(op, sym("cons")) or
                al_eq(op, sym("append"))):
                return (xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx) if al_num_eq(alen, 2) else None)
            elif al_eq(op, sym("reverse")):
                return (xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx) if al_num_eq(alen, 1) else None)
            elif (al_eq(op, sym("list")) or al_eq(op, sym("vec"))):
                return xao_total_expr_list_ctx_p(args, shadow, int_vars, tctx)
            elif (al_eq(op, sym("+")) or al_eq(op, sym("-")) or al_eq(op, sym("*"))):
                return (
                    xao_total_int_list_p(args, shadow, int_vars)
                    if (al_num_eq(alen, 2) or (al_eq(op, sym("-")) and al_num_eq(alen, 1)))
                    else None
                )
            elif al_truthy(xao_total_cmp_int_op_p(op)):
                return (xao_total_int_list_p(args, shadow, int_vars) if al_num_eq(alen, 2) else None)
            elif al_truthy(xao_fix_op_p(op)):
                return (
                    xao_total_fix_list_p(args, shadow, int_vars)
                    if (al_num_eq(alen, 2) or (al_eq(op, sym("fx-")) and al_num_eq(alen, 1)))
                    else None
                )
            elif al_truthy(xao_total_cmp_fix_op_p(op)):
                return (xao_total_fix_list_p(args, shadow, int_vars) if al_num_eq(alen, 2) else None)
            else:
                return None

# Conservatively prove that an expression terminates without trapping and references only in-scope variables (default empty type context).
def xao_total_expr_p(expr, shadow, int_vars):
    return xao_total_expr_ctx_p(expr, shadow, int_vars, None)

# Dispatch a law's type/totality guard kind under type/effect context `tctx`.
def xao_expr_satisfies_req_ctx_p(e, kind, shadow, int_vars, tctx):
    if al_eq(kind, sym("int")):
        return xao_int_result_p(e, shadow, int_vars)
    elif al_eq(kind, sym("fix")):
        return xao_fix_result_p(e, shadow, int_vars)
    elif al_eq(kind, sym("total-int")):
        return xao_total_int_p(e, shadow, int_vars)
    elif al_eq(kind, sym("total-fix")):
        return xao_total_fix_p(e, shadow, int_vars)
    elif al_eq(kind, sym("list")):
        return xao_list_result_p(e, shadow, int_vars)
    elif al_eq(kind, sym("total")):
        return xao_total_expr_ctx_p(e, shadow, int_vars, tctx)
    else:
        return None

# Dispatch a law's type/totality guard kind (int, fix, total-int, total-fix, list, total) on an expression.
def xao_expr_satisfies_req_p(e, kind, shadow, int_vars):
    return xao_expr_satisfies_req_ctx_p(e, kind, shadow, int_vars, None)

# Return true if any pattern in a list references a lexically shadowed operator or literal symbol.
def xao_pat_uses_shadow_list_p(pats, shadow):
    if (pats is None):
        return None
    elif al_truthy(xao_pat_uses_shadow_p(head(pats), shadow)):
        return True
    else:
        return xao_pat_uses_shadow_list_p(tail(pats), shadow)

# Check whether a compiled law pattern mentions any shadowed operator, t, or nil binding.
def xao_pat_uses_shadow_p(pat, shadow):
    if ((shadow is None) or al_num_eq(al_len(shadow), 0)):
        return None
    else:
        tag = head(pat)
        if al_eq(tag, sym("papp")):
            return (True if (nth(1, pat) in shadow) else xao_pat_uses_shadow_list_p(nth(2, pat), shadow))
        elif al_eq(tag, sym("plit")):
            v = tail(pat)
            if (v is None):
                return al_bool((sym("__xa_nil_sym") in shadow))
            elif symbolp(v):
                return al_bool((v in shadow))
            else:
                return None
        else:
            return None

# Verify that every matched variable requiring purity bound a pure expression under type/effect context `tctx`.
def xao_check_env_pure_ctx(pvars, env, impure_fns, shadow, tctx):
    if (pvars is None):
        return True
    else:
        v = head(pvars)
        if (not (v in env)):
            return None
        elif al_truthy(xao_pure_expr_sh_ctx_p(env.get(v), shadow, impure_fns, tctx)):
            return xao_check_env_pure_ctx(tail(pvars), env, impure_fns, shadow, tctx)
        else:
            return None

# Verify that every matched variable requiring purity bound a pure expression.
def xao_check_env_pure(pvars, env, impure_fns, shadow):
    return xao_check_env_pure_ctx(pvars, env, impure_fns, shadow, None)

# Verify that every matched variable satisfies its law's type and totality guard requirements under `tctx`.
def xao_check_env_reqs_ctx(reqs, env, shadow, int_vars, tctx):
    if (reqs is None):
        return True
    else:
        rq = head(reqs)
        v = head(rq)
        kind = tail(rq)
        if (not (v in env)):
            return None
        elif al_truthy(xao_expr_satisfies_req_ctx_p(env.get(v), kind, shadow, int_vars, tctx)):
            return xao_check_env_reqs_ctx(tail(reqs), env, shadow, int_vars, tctx)
        else:
            return None

# Verify that every matched variable satisfies its law's type and totality guard requirements.
def xao_check_env_reqs(reqs, env, shadow, int_vars):
    return xao_check_env_reqs_ctx(reqs, env, shadow, int_vars, None)

# Built-in laws whose result is statically narrower than the redex: the compiler types and/or forms, car/cdr of a
# cons, (append nil x) and generic + - * results as `any`, while the result is a typed variable or literal, so the
# rewrite could expose a static type error in typed or dead code.
def xao_type_narrowing_law_p(rname) -> bool:
    return (
        al_eq(rname, sym("and-true")) or
        (
            al_eq(rname, sym("and-false")) or
            (
                al_eq(rname, sym("or-false")) or
                (
                    al_eq(rname, sym("or-true")) or
                    (
                        al_eq(rname, sym("append-nil-l")) or
                        (
                            al_eq(rname, sym("car-cons")) or
                            (
                                al_eq(rname, sym("cdr-cons")) or
                                (
                                    al_eq(rname, sym("add-zero-r")) or
                                    (
                                        al_eq(rname, sym("add-zero-l")) or
                                        (
                                            al_eq(rname, sym("sub-zero-r")) or
                                            (
                                                al_eq(rname, sym("sub-self")) or
                                                (
                                                    al_eq(rname, sym("mul-one-r")) or
                                                    (
                                                        al_eq(rname, sym("mul-one-l")) or
                                                        (
                                                            al_eq(rname, sym("mul-zero-r")) or
                                                            (
                                                                al_eq(rname, sym("mul-zero-l")) or
                                                                (al_eq(rname, sym("add-sub-cancel")) or al_eq(rname, sym("sub-add-cancel")))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Static class the compiler certainly gives an if branch: fixnum literals, fixnum-kind variables (i64/int/fixnum
# parameters, fixnum lets) and fixnum/length ops are i64, other literals have their own class; nil means unknown.
def xao_branch_class(e, shadow, int_vars: XaoSymAnyMap):
    if al_truthy(xao_int_lit_p(e)):
        if al_truthy(xao_fixnum_fits(e)):
            return sym("i64")
        else:
            return sym("bigint")
    elif symbolp(e):
        if al_eq(al_map_get_or(int_vars, e, None), sym("fix")):
            return sym("i64")
        else:
            return None
    elif numberp(e):
        return sym("f64")
    elif stringp(e):
        return sym("str")
    elif al_truthy(xao_fl_form_p(e)):
        return sym("f64")
    elif (not (pairp(e) and symbolp(head(e)) and al_truthy(xao_proper_list_p(e)))):
        return None
    elif al_eq(head(e), sym("quote")):
        if (al_truthy(xao_list_len_eq(e, 2)) and symbolp(head(tail(e))) and (not (head(tail(e)) is None))):
            return sym("sym")
        else:
            return None
    elif (head(e) in shadow):
        return None
    elif al_truthy(xao_fix_op_p(head(e))):
        if (al_truthy(xao_list_len_eq(e, 3)) or
            (al_eq(head(e), sym("fx-")) and al_truthy(xao_list_len_eq(e, 2)))):
            return sym("i64")
        else:
            return None
    elif al_truthy(xao_int_ret1_op_p(head(e))):
        if al_truthy(xao_list_len_eq(e, 2)):
            return sym("i64")
        else:
            return None
    else:
        return None

# An if-true/if-false rewrite keeps the static type only when both branches are equal or share a certain class
# (the compiler types (if t a b) as the join of both branches, `any` when they differ).
def xao_if_branches_same_class_p(a, b, shadow, int_vars: XaoSymAnyMap) -> bool:
    return (
        True
        if al_equal(a, b)
        else (
            lambda ca:
                (al_bool((not (ca is None))) and al_eq(ca, xao_branch_class(b, shadow, int_vars)))
        )(xao_branch_class(a, shadow, int_vars))
    )

# Literal, quoted symbol or fixnum variable: statically valid and bound, so dropping it never hides an unbound name
# or a bad call that made the original fail to compile.
def xao_trivial_term_p(e, shadow, int_vars: XaoSymAnyMap) -> bool:
    return (
        (True if (not pairp(e)) else al_or(xao_fl_form_p(e), lambda: al_eq(head(e), sym("quote"))))
        if (not (xao_branch_class(e, shadow, int_vars) is None))
        else None
    )

# if-true/if-false: the kept and dropped branches must share a certain class (the compiler joins them) and the dropped
# branch must be trivial, or both branches equal.
def xao_if_drop_ok_p(kept, dropped, shadow, int_vars: XaoSymAnyMap) -> bool:
    return (
        True
        if al_equal(kept, dropped)
        else (
            xao_if_branches_same_class_p(kept, dropped, shadow, int_vars)
            if al_truthy(xao_trivial_term_p(dropped, shadow, int_vars))
            else None
        )
    )

# Root exception: at the root of a def body declaring a plain return type of class k, a narrowing rewrite whose result
# certainly has class k passes the return check, and callers only see the declaration; car/cdr-cons drop trivially.
def xao_root_narrow_ok_p(rname, env, res, shadow, int_vars: XaoSymAnyMap, k) -> bool:
    return (
        (
            ((xao_trivial_term_p(env.get(sym("b")), shadow, int_vars) if (sym("b") in env) else None) if al_eq(rname, sym("car-cons")) else ((xao_trivial_term_p(env.get(sym("a")), shadow, int_vars) if (sym("a") in env) else None) if al_eq(rname, sym("cdr-cons")) else True))
            if al_eq(xao_branch_class(res, shadow, int_vars), k)
            else None
        )
        if (not (k is None))
        else None
    )

# Return true if a built-in rewrite law is an i64/integer-specific algebraic rule.
def xao_i64_law_p(rname) -> bool:
    return (
        al_eq(rname, sym("fxmul-2-r")) or
        (
            al_eq(rname, sym("fxmul-4-r")) or
            (
                al_eq(rname, sym("fxmul-8-r")) or
                (
                    al_eq(rname, sym("fxmul-2-l")) or
                    (
                        al_eq(rname, sym("fxmul-4-l")) or
                        (
                            al_eq(rname, sym("fxmul-8-l")) or
                            (
                                al_eq(rname, sym("fxadd-zero-r")) or
                                (
                                    al_eq(rname, sym("fxadd-zero-l")) or
                                    (
                                        al_eq(rname, sym("fxsub-zero-r")) or
                                        (
                                            al_eq(rname, sym("fxsub-self")) or
                                            (
                                                al_eq(rname, sym("fxadd-sub-cancel")) or
                                                (
                                                    al_eq(rname, sym("fxsub-add-cancel")) or
                                                    (
                                                        al_eq(rname, sym("fxmul-one-r")) or
                                                        (
                                                            al_eq(rname, sym("fxmul-one-l")) or
                                                            (
                                                                al_eq(rname, sym("fxmul-zero-r")) or
                                                                (
                                                                    al_eq(rname, sym("fxmul-zero-l")) or
                                                                    (
                                                                        al_eq(rname, sym("fxand-zero-r")) or
                                                                        (
                                                                            al_eq(rname, sym("fxand-zero-l")) or
                                                                            (
                                                                                al_eq(rname, sym("fxor-zero-r")) or
                                                                                (
                                                                                    al_eq(rname, sym("fxor-zero-l")) or
                                                                                    (
                                                                                        al_eq(rname, sym("fxxor-zero-r")) or
                                                                                        (
                                                                                            al_eq(rname, sym("fxxor-zero-l")) or
                                                                                            (
                                                                                                al_eq(rname, sym("fxxor-self")) or
                                                                                                (
                                                                                                    al_eq(rname, sym("fxshl-zero")) or
                                                                                                    (
                                                                                                        al_eq(rname, sym("fxshr-zero")) or
                                                                                                        (
                                                                                                            al_eq(rname, sym("fxadd-comm")) or
                                                                                                            (
                                                                                                                al_eq(rname, sym("fxadd-assoc")) or
                                                                                                                (
                                                                                                                    al_eq(rname, sym("fxmul-comm")) or
                                                                                                                    (
                                                                                                                        al_eq(rname, sym("fxmul-distrib")) or
                                                                                                                        (
                                                                                                                            al_eq(rname, sym("add-zero-r")) or
                                                                                                                            (
                                                                                                                                al_eq(rname, sym("add-zero-l")) or
                                                                                                                                (
                                                                                                                                    al_eq(rname, sym("sub-zero-r")) or
                                                                                                                                    (
                                                                                                                                        al_eq(rname, sym("sub-self")) or
                                                                                                                                        (
                                                                                                                                            al_eq(rname, sym("mul-one-r")) or
                                                                                                                                            (
                                                                                                                                                al_eq(rname, sym("mul-one-l")) or
                                                                                                                                                (
                                                                                                                                                    al_eq(rname, sym("mul-zero-r")) or
                                                                                                                                                    (
                                                                                                                                                        al_eq(rname, sym("mul-zero-l")) or
                                                                                                                                                        (
                                                                                                                                                            al_eq(rname, sym("add-sub-cancel")) or
                                                                                                                                                            (
                                                                                                                                                                al_eq(rname, sym("sub-add-cancel")) or
                                                                                                                                                                (
                                                                                                                                                                    al_eq(rname, sym("add-comm")) or
                                                                                                                                                                    (
                                                                                                                                                                        al_eq(rname, sym("add-assoc")) or
                                                                                                                                                                        (al_eq(rname, sym("mul-comm")) or al_eq(rname, sym("mul-distrib")))
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Push a list of expressions paired with a shared `(sh, iv)` environment onto the non-int analysis worklist.
def xao_push_ni_exprs(xs, sh, iv, stk):
    if (xs is None):
        return stk
    else:
        return xao_push_ni_exprs(tail(xs), sh, iv, cons([head(xs), sh, iv], stk))

# Push result-position cond clause tails onto the non-int worklist and report whether a catch-all clause was seen.
def xao_push_ni_cond(clauses, sh, iv, stk, has_ca):
    if (clauses is None):
        return cons(has_ca, stk)
    else:
        cl = head(clauses)
        if (not (pairp(cl) and al_truthy(xao_proper_list_p(cl)))):
            return cons(None, None)
        else:
            tst = head(cl)
            ca = (
                has_ca
                if al_truthy(has_ca)
                else ((xao_cond_marker_p(tst) if (not (tst in sh)) else None) if symbolp(tst) else None)
            )
            return xao_push_ni_cond(tail(clauses), sh, iv, cons([xao_last_elem(cl), sh, iv], stk), ca)

# Push result-position case clause tails onto the non-int worklist and report whether an else/t catch-all clause was seen.
def xao_push_ni_case(clauses, sh, iv, stk, has_ca):
    if (clauses is None):
        return cons(has_ca, stk)
    else:
        cl = head(clauses)
        if (not (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl)))):
            return cons(None, None)
        else:
            ca = (has_ca if al_truthy(has_ca) else (al_eq(head(cl), sym("else")) or al_eq(head(cl), True)))
            return xao_push_ni_case(tail(clauses), sh, iv, cons([xao_last_elem(tail(cl)), sh, iv], stk), ca)

# Push result-position match clause tails onto the non-int worklist, marking pattern vars `'non-int` when scrutinee may be non-int.
def xao_push_ni_match(clauses, sh, iv, scrut_ni: bool, stk):
    if (clauses is None):
        return cons(True, stk)
    else:
        cl = head(clauses)
        if (not (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl)))):
            return cons(None, None)
        else:
            pat, _hg, _g, body, _wkw = xao_split_match_clause(cl)
            if (body is None):
                return cons(None, None)
            else:
                pvars = xao_collect_match_pat_vars(pat, None)
                csh = xao_shadow_add_syms(pvars, sh)
                civ = (
                    xao_intvars_mark_non_int_syms(pvars, iv)
                    if al_truthy(scrut_ni)
                    else xao_intvars_del_syms(pvars, iv)
                )
                return xao_push_ni_match(tail(clauses), sh, iv, scrut_ni, cons([xao_last_elem(body), csh, civ], stk))

# Propagate positional `'non-int` facts from `(values e1 ...)` into `bind`/`mv-let` binders.
def xao_bind_mv_values_loop(vars, vals, shadow, eval_iv, target_iv, tctx):
    if (vars is None):
        return target_iv
    else:
        v = head(vars)
        ps = xao_param_sym(v)
        pt = xao_param_type(v)
        has_val = pairp(vals)
        nvals = (tail(vals) if al_truthy(has_val) else None)
        if (ps is None):
            return xao_bind_mv_values_loop(tail(vars), nvals, shadow, eval_iv, target_iv, tctx)
        else:
            iv1 = (
                map_put(target_iv, ps, sym("non-int"))
                if (al_truthy(xao_non_int_type_p(pt)) or
                    (not al_truthy(has_val)) or
                    al_truthy(xao_expr_may_be_non_int_ctx_p(head(vals), shadow, eval_iv, tctx)))
                else map_del(target_iv, ps)
            )
            return xao_bind_mv_values_loop(tail(vars), nvals, shadow, eval_iv, iv1, tctx)

# Propagate non-int status from a single-expression `bind`/`mv-let` RHS into its binders.
def xao_bind_mv_single_loop(vars, rhs_ni: bool, target_iv):
    if (vars is None):
        return target_iv
    else:
        v = head(vars)
        ps = xao_param_sym(v)
        pt = xao_param_type(v)
        if (ps is None):
            return xao_bind_mv_single_loop(tail(vars), rhs_ni, target_iv)
        else:
            iv1 = (
                map_put(target_iv, ps, sym("non-int"))
                if (al_truthy(rhs_ni) or al_truthy(xao_non_int_type_p(pt)))
                else map_del(target_iv, ps)
            )
            return xao_bind_mv_single_loop(tail(vars), rhs_ni, iv1)

# Update `target-iv` for `bind`/`mv-let` binders, propagating union/pid/non-int status precisely from `(values ...)` or single-expr RHS.
def xao_bind_update_mv_intvars(vars, rhs, shadow, eval_iv, target_iv, tctx):
    if (pairp(rhs) and
        al_truthy(xao_proper_list_p(rhs)) and
        al_eq(head(rhs), sym("values")) and
        (not (sym("values") in shadow))):
        return xao_bind_mv_values_loop(vars, tail(rhs), shadow, eval_iv, target_iv, tctx)
    else:
        return xao_bind_mv_single_loop(vars, xao_expr_may_be_non_int_ctx_p(rhs, shadow, eval_iv, tctx), target_iv)

# Conservative tail-recursive worklist checking whether an expression may evaluate to a non-integer value under type/effect context `tctx`.
def xao_expr_may_be_non_int_loop_ctx(stk, tctx) -> bool:
    if (stk is None):
        return None
    else:
        item = head(stk)
        e = al_at(item, 0)
        sh = al_at(item, 1)
        iv = al_at(item, 2)
        rem = tail(stk)
        if al_truthy(xao_int_lit_p(e)):
            return xao_expr_may_be_non_int_loop_ctx(rem, tctx)
        elif ((e is None) or al_eq(e, True) or stringp(e) or f64p(e) or al_truthy(xao_fl_form_p(e))):
            return True
        elif symbolp(e):
            k = al_map_get_or(iv, e, None)
            if (al_eq(k, sym("non-int")) or al_eq(k, sym("list"))):
                return True
            else:
                return xao_expr_may_be_non_int_loop_ctx(rem, tctx)
        elif (not (pairp(e) and al_truthy(xao_proper_list_p(e)) and symbolp(head(e)))):
            return True
        else:
            hd = head(e)
            args = tail(e)
            if al_truthy(xao_int_result_p(e, sh, iv)):
                return xao_expr_may_be_non_int_loop_ctx(rem, tctx)
            elif (hd in sh):
                return True
            elif al_eq(hd, sym("if")):
                if al_truthy(xao_list_len_eq(args, 3)):
                    return xao_expr_may_be_non_int_loop_ctx(cons([head(tail(args)), sh, iv], cons([nth(2, args), sh, iv], rem)), tctx)
                else:
                    return True
            elif (al_eq(hd, sym("progn")) or al_eq(hd, sym("with-arena")) or al_eq(hd, sym("catch-return"))):
                if pairp(args):
                    return xao_expr_may_be_non_int_loop_ctx(cons([xao_last_elem(args), sh, iv], rem), tctx)
                else:
                    return True
            elif al_eq(hd, sym("or")):
                if pairp(args):
                    return xao_expr_may_be_non_int_loop_ctx(xao_push_ni_exprs(args, sh, iv, rem), tctx)
                else:
                    return True
            elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))) and
                (xao_proper_list_len(e) >= 3) and
                al_truthy(xao_proper_list_p(head(tail(e)))) and
                al_truthy(xao_valid_let_binds_with_p(head(tail(e)), None, tctx))):
                bnds = head(tail(e))
                body = tail(tail(e))
                muts = xao_collect_setq_vars_list(body, xao_binds_rhs_setq_syms(bnds, None))
                iv0 = xao_intvars_del_mut_syms(muts, iv)
                bsh, biv0 = xao_let_update_envs_ctx(bnds, sh, iv0, sh, iv0, tctx)
                biv = xao_intvars_del_mut_syms(muts, biv0)
                return xao_expr_may_be_non_int_loop_ctx(cons([xao_last_elem(body), bsh, biv], rem), tctx)
            elif (al_eq(hd, sym("let*")) and
                (xao_proper_list_len(e) >= 3) and
                al_truthy(xao_proper_list_p(head(tail(e)))) and
                al_truthy(xao_valid_let_binds_with_p(head(tail(e)), None, tctx))):
                bnds = head(tail(e))
                body = tail(tail(e))
                muts = xao_collect_setq_vars_list(body, xao_binds_rhs_setq_syms(bnds, None))
                iv0 = xao_intvars_del_mut_syms(muts, iv)
                bsh, biv = xao_letstar_final_envs_ctx(bnds, sh, iv0, muts, tctx)
                return xao_expr_may_be_non_int_loop_ctx(cons([xao_last_elem(body), bsh, biv], rem), tctx)
            elif ((al_eq(hd, sym("bind")) or al_eq(hd, sym("mv-let"))) and
                (xao_proper_list_len(e) >= 4) and
                al_truthy(xao_proper_list_p(head(tail(e)))) and
                al_truthy(xao_valid_typed_binders_with_p(head(tail(e)), tctx))):
                vars = head(tail(e))
                rhs = nth(2, e)
                body = tail(tail(tail(e)))
                bsh = xao_shadow_add_params(vars, sh)
                iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(rhs, None), iv)
                biv = xao_bind_update_mv_intvars(vars, rhs, sh, iv, iv0, tctx)
                return xao_expr_may_be_non_int_loop_ctx(cons([xao_last_elem(body), bsh, biv], rem), tctx)
            elif al_eq(hd, sym("cond")):
                r = xao_push_ni_cond(args, sh, iv, rem, None)
                if al_truthy(head(r)):
                    return xao_expr_may_be_non_int_loop_ctx(tail(r), tctx)
                else:
                    return True
            elif (al_eq(hd, sym("case")) and pairp(args)):
                iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(head(args), None), iv)
                r = xao_push_ni_case(tail(args), sh, iv0, rem, None)
                if al_truthy(head(r)):
                    return xao_expr_may_be_non_int_loop_ctx(tail(r), tctx)
                else:
                    return True
            elif (al_eq(hd, sym("match")) and pairp(args) and pairp(tail(args))):
                scrut = head(args)
                scrut_ni = xao_expr_may_be_non_int_ctx_p(scrut, sh, iv, tctx)
                iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(scrut, None), iv)
                r = xao_push_ni_match(tail(args), sh, iv0, scrut_ni, rem)
                if al_truthy(head(r)):
                    return xao_expr_may_be_non_int_loop_ctx(tail(r), tctx)
                else:
                    return True
            else:
                return True

# Return true if an expression may evaluate to a non-i64 value under type/effect context `tctx`.
def xao_expr_may_be_non_int_ctx_p(e, shadow, int_vars: XaoSymAnyMap, tctx) -> bool:
    return xao_expr_may_be_non_int_loop_ctx([[e, shadow, int_vars]], tctx)

# Return true if an expression may evaluate to a non-i64 value (default empty type context).
def xao_expr_may_be_non_int_p(e, shadow, int_vars: XaoSymAnyMap) -> bool:
    return xao_expr_may_be_non_int_loop_ctx([[e, shadow, int_vars]], None)

# Return true if any law-matched substitution entry maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
def xao_env_has_non_int_ctx_p(ks, env, shadow, int_vars: XaoSymAnyMap, tctx) -> bool:
    if (ks is None):
        return None
    elif al_truthy(xao_expr_may_be_non_int_ctx_p(env.get(head(ks)), shadow, int_vars, tctx)):
        return True
    else:
        return xao_env_has_non_int_ctx_p(tail(ks), env, shadow, int_vars, tctx)

# Return true if any law-matched substitution entry maps to a potentially non-i64 expression under `shadow` and `int-vars`.
def xao_env_has_non_int_p(ks, env, shadow, int_vars: XaoSymAnyMap) -> bool:
    return xao_env_has_non_int_ctx_p(ks, env, shadow, int_vars, None)

# Static-type guard for one law instance under type/effect context `tctx`.
def xao_law_type_ok_k_ctx_p(rname, env, res, shadow, int_vars: XaoSymAnyMap, k, tctx) -> bool:
    if (al_truthy(xao_i64_law_p(rname)) and
        al_truthy(xao_env_has_non_int_ctx_p(map_keys(env), env, shadow, int_vars, tctx))):
        return None
    elif al_eq(k, sym("untyped")):
        return True
    elif al_truthy(xao_type_narrowing_law_p(rname)):
        return xao_root_narrow_ok_p(rname, env, res, shadow, int_vars, k)
    elif al_eq(rname, sym("if-true")):
        return (
            (
                xao_if_drop_ok_p(env.get(sym("a")), env.get(sym("b")), shadow, int_vars)
                if (sym("b") in env)
                else None
            )
            if (sym("a") in env)
            else None
        )
    elif al_eq(rname, sym("if-false")):
        return (
            (
                xao_if_drop_ok_p(env.get(sym("b")), env.get(sym("a")), shadow, int_vars)
                if (sym("b") in env)
                else None
            )
            if (sym("a") in env)
            else None
        )
    else:
        return True

# Static-type guard for one law instance (default empty type context).
def xao_law_type_ok_k_p(rname, env, res, shadow, int_vars: XaoSymAnyMap, k) -> bool:
    return xao_law_type_ok_k_ctx_p(rname, env, res, shadow, int_vars, k, None)

# Independently verify a single root-level rewrite step (const-fold or forward/backward law) with full guards.
def xao_verify_root_step(sub_from, sub_to, rule_name, dir, law_map, impure_fns, shadow, int_vars):
    return xao_verify_root_step_k_ctx(sub_from, sub_to, rule_name, dir, law_map, impure_fns, shadow, int_vars, None, None)

# Root step verifier under type mode `k` and effect/alias context `tctx`.
def xao_verify_root_step_k_ctx(sub_from, sub_to, rule_name, dir, law_map, impure_fns, shadow, int_vars, k, tctx):
    if al_eq(rule_name, sym("const-fold")):
        if (al_eq(dir, sym("fwd")) and
            pairp(sub_from) and
            al_truthy(xao_list_len_eq(sub_from, 3)) and
            symbolp(head(sub_from)) and
            (not (head(sub_from) in shadow))):
            ev0 = xao_eval_const_fold(nth(0, sub_from), nth(1, sub_from), nth(2, sub_from))
            ev = (
                ev0
                if (al_truthy(head(ev0)) or (not (al_eq(k, sym("i64")) or al_eq(k, sym("untyped")))))
                else xao_eval_generic_fold(nth(0, sub_from), nth(1, sub_from), nth(2, sub_from))
            )
            return ((numberp(sub_to) and al_equal(tail(ev), sub_to)) if al_truthy(head(ev)) else None)
        else:
            return None
    elif (not (rule_name in law_map)):
        return None
    else:
        law = law_map.get(rule_name)
        if (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(law), shadow)) or
            al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(law), shadow))):
            return None
        elif al_eq(dir, sym("fwd")):
            m = xao_match_sexp(xao_law_lhs(law), sub_from, {})
            if (m is None):
                return None
            else:
                env = tail(m)
                if (not (al_truthy(xao_check_env_pure_ctx(xao_law_fwd_pure(law), env, impure_fns, shadow, tctx)) and
                    al_truthy(xao_check_env_reqs_ctx(xao_law_fwd_reqs(law), env, shadow, int_vars, tctx)) and
                    al_truthy(xao_law_type_ok_k_ctx_p(rule_name, env, sub_to, shadow, int_vars, k, tctx)))):
                    return None
                else:
                    inst = xao_subst_sexp(xao_law_rhs(law), env)
                    return (al_equal(tail(inst), sub_to) if al_truthy(head(inst)) else None)
        elif (al_eq(dir, sym("bwd")) and al_truthy(xao_law_bidi(law))):
            m = xao_match_sexp(xao_law_rhs(law), sub_from, {})
            if (m is None):
                return None
            else:
                env = tail(m)
                if (not (al_truthy(xao_check_env_pure_ctx(xao_law_bwd_pure(law), env, impure_fns, shadow, tctx)) and
                    al_truthy(xao_check_env_reqs_ctx(xao_law_bwd_reqs(law), env, shadow, int_vars, tctx)) and
                    al_truthy(xao_law_type_ok_k_ctx_p(rule_name, env, sub_to, shadow, int_vars, k, tctx)))):
                    return None
                else:
                    inst = xao_subst_sexp(xao_law_lhs(law), env)
                    return (al_equal(tail(inst), sub_to) if al_truthy(head(inst)) else None)
        else:
            return None

# Root step verifier under type mode k (see xao-law-type-ok-k-p) without extra effect/alias context.
def xao_verify_root_step_k(sub_from, sub_to, rule_name, dir, law_map, impure_fns, shadow, int_vars, k):
    return xao_verify_root_step_k_ctx(sub_from, sub_to, rule_name, dir, law_map, impure_fns, shadow, int_vars, k, None)

# Find exact single differing pair in two equal-length lists; returns (nil) if 0 or >1 diffs,
# or (cons t (cons a b)) if exactly 1 diff.
def xao_find_single_diff_loop(xs, ys, found):
    if ((xs is None) and (ys is None)):
        if (found is None):
            return None
        else:
            return cons(True, found)
    elif ((not pairp(xs)) or (not pairp(ys))):
        return None
    elif al_equal(head(xs), head(ys)):
        return xao_find_single_diff_loop(tail(xs), tail(ys), found)
    elif (not (found is None)):
        return None
    else:
        return xao_find_single_diff_loop(tail(xs), tail(ys), cons(head(xs), head(ys)))

# Find the unique differing binding RHS between two structurally identical let binding lists.
def xao_find_single_bind_diff(b1, b2, found):
    if ((b1 is None) and (b2 is None)):
        if (found is None):
            return None
        else:
            return cons(True, found)
    elif ((not pairp(b1)) or (not pairp(b2))):
        return None
    else:
        p1 = head(b1)
        p2 = head(b2)
        if (not (pairp(p1) and
            pairp(p2) and
            al_truthy(xao_list_len_eq(p1, 2)) and
            al_truthy(xao_list_len_eq(p2, 2)) and
            al_equal(head(p1), head(p2)))):
            return None
        elif al_equal(head(tail(p1)), head(tail(p2))):
            return xao_find_single_bind_diff(tail(b1), tail(b2), found)
        elif (not (found is None)):
            return None
        else:
            return xao_find_single_bind_diff(tail(b1), tail(b2), cons(head(tail(p1)), head(tail(p2))))

# Infer fix/int/list/non-int type knowledge for a binding under `tctx`, respecting declared non-int annotations and RHS non-int propagation.
def xao_bind_update_intvars_into_ctx(b, shadow, eval_iv, target_iv, tctx):
    vs = xao_bind_var_sym(b)
    if (vs is None):
        return target_iv
    else:
        has_rhs = (xao_list_len_eq(b, 2) if pairp(b) else None)
        bt = xao_bind_var_type(b)
        if al_truthy(xao_non_int_type_p(bt)):
            if (al_truthy(has_rhs) and
                al_truthy(xao_list_type_p(bt)) and
                al_truthy(xao_list_result_p(head(tail(b)), shadow, eval_iv))):
                return map_put(target_iv, vs, sym("list"))
            else:
                return map_put(target_iv, vs, sym("non-int"))
        elif (al_truthy(has_rhs) and al_truthy(xao_fix_result_p(head(tail(b)), shadow, eval_iv))):
            return map_put(target_iv, vs, sym("fix"))
        elif (al_truthy(has_rhs) and al_truthy(xao_int_result_p(head(tail(b)), shadow, eval_iv))):
            return map_put(target_iv, vs, sym("int"))
        elif (al_truthy(has_rhs) and al_truthy(xao_list_result_p(head(tail(b)), shadow, eval_iv))):
            return map_put(target_iv, vs, sym("list"))
        elif (al_truthy(has_rhs) and
            al_truthy(xao_expr_may_be_non_int_ctx_p(head(tail(b)), shadow, eval_iv, tctx))):
            return map_put(target_iv, vs, sym("non-int"))
        else:
            return map_del(target_iv, vs)

# Infer fix/int/list/non-int type knowledge for a binding without extra effect/alias context.
def xao_bind_update_intvars_into(b, shadow, eval_iv, target_iv):
    return xao_bind_update_intvars_into_ctx(b, shadow, eval_iv, target_iv, None)

# Update an integer/list type environment in place from one let* binding under `tctx`.
def xao_bind_update_intvars_ctx(b, shadow, iv, tctx):
    return xao_bind_update_intvars_into_ctx(b, shadow, iv, iv, tctx)

# Update an integer/list type environment in place from one let* binding.
def xao_bind_update_intvars(b, shadow, iv):
    return xao_bind_update_intvars_into_ctx(b, shadow, iv, iv, None)

# Extend shadow and type environments for a parallel let/par-let body under `tctx`.
def xao_let_update_envs_ctx(binds, shadow, iv, bsh, biv, tctx):
    if (binds is None):
        return (bsh, biv)
    else:
        b = head(binds)
        vs = xao_bind_var_sym(b)
        if (vs is None):
            return xao_let_update_envs_ctx(tail(binds), shadow, iv, bsh, biv, tctx)
        else:
            return xao_let_update_envs_ctx(tail(binds), shadow, iv, map_put(bsh, vs, True), xao_bind_update_intvars_into_ctx(b, shadow, iv, biv, tctx), tctx)

# Extend shadow and type environments for a parallel let/par-let body using the outer evaluation scope.
def xao_let_update_envs(binds, shadow, iv, bsh, biv):
    return xao_let_update_envs_ctx(binds, shadow, iv, bsh, biv, None)

# Advance shadow and type environments through sequential let* bindings up to a target binding.
def xao_letstar_step_envs(binds, target_b, shadow, iv):
    if (binds is None):
        return (shadow, iv)
    else:
        b = head(binds)
        vs = xao_bind_var_sym(b)
        if al_equal(b, target_b):
            return (shadow, iv)
        else:
            sh1 = (shadow if (vs is None) else map_put(shadow, vs, True))
            iv1 = xao_bind_update_intvars(b, shadow, iv)
            return xao_letstar_step_envs(tail(binds), target_b, sh1, iv1)

# Find the single differing expression in two lists while invalidating type facts for preceding setq mutations.
def xao_find_single_diff_prefix(xs, ys, iv, found):
    if ((xs is None) and (ys is None)):
        if (found is None):
            return None
        else:
            return cons(True, found)
    elif ((not pairp(xs)) or (not pairp(ys))):
        return None
    elif al_equal(head(xs), head(ys)):
        iv1 = (xao_intvars_del_mut_syms(xao_collect_setq_vars(head(xs), None), iv) if (found is None) else iv)
        return xao_find_single_diff_prefix(tail(xs), tail(ys), iv1, found)
    elif (not (found is None)):
        return None
    else:
        return xao_find_single_diff_prefix(tail(xs), tail(ys), iv, [head(xs), head(ys), iv])

# Find the single differing binding RHS while invalidating type facts for earlier binding setqs.
def xao_find_single_bind_diff_iv(b1, b2, iv, found):
    if ((b1 is None) and (b2 is None)):
        if (found is None):
            return None
        else:
            return cons(True, found)
    elif ((not pairp(b1)) or (not pairp(b2))):
        return None
    else:
        p1 = head(b1)
        p2 = head(b2)
        if (not (pairp(p1) and
            pairp(p2) and
            al_truthy(xao_list_len_eq(p1, 2)) and
            al_truthy(xao_list_len_eq(p2, 2)) and
            al_equal(head(p1), head(p2)))):
            return None
        elif al_equal(head(tail(p1)), head(tail(p2))):
            iv1 = (
                xao_intvars_del_mut_syms(xao_collect_setq_vars(head(tail(p1)), None), iv)
                if (found is None)
                else iv
            )
            return xao_find_single_bind_diff_iv(tail(b1), tail(b2), iv1, found)
        elif (not (found is None)):
            return None
        else:
            return xao_find_single_bind_diff_iv(tail(b1), tail(b2), iv, [head(tail(p1)), head(tail(p2)), iv])

# Find the single differing let* binding RHS while tracking sequential shadowing, setq invalidation, and `tctx`.
def xao_find_letstar_bind_diff_ctx(b1, b2, shadow, iv, muts, found, tctx):
    if ((b1 is None) and (b2 is None)):
        if (found is None):
            return None
        else:
            return cons(True, found)
    elif ((not pairp(b1)) or (not pairp(b2))):
        return None
    else:
        p1 = head(b1)
        p2 = head(b2)
        if (not (pairp(p1) and
            pairp(p2) and
            al_truthy(xao_list_len_eq(p1, 2)) and
            al_truthy(xao_list_len_eq(p2, 2)) and
            al_equal(head(p1), head(p2)))):
            return None
        elif al_equal(head(tail(p1)), head(tail(p2))):
            vs = xao_bind_var_sym(p1)
            sh1 = (shadow if (vs is None) else map_put(shadow, vs, True))
            iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(head(tail(p1)), None), iv)
            iv1 = xao_intvars_del_mut_syms(muts, xao_bind_update_intvars_ctx(p1, shadow, iv0, tctx))
            return xao_find_letstar_bind_diff_ctx(tail(b1), tail(b2), sh1, iv1, muts, found, tctx)
        elif (not (found is None)):
            return None
        else:
            rec = [head(tail(p1)), head(tail(p2)), shadow, iv]
            return xao_find_letstar_bind_diff_ctx(tail(b1), tail(b2), shadow, iv, muts, rec, tctx)

# Find the single differing let* binding RHS without extra effect/alias context.
def xao_find_letstar_bind_diff(b1, b2, shadow, iv, muts, found):
    return xao_find_letstar_bind_diff_ctx(b1, b2, shadow, iv, muts, found, None)

# Compute the shadow and type environments active in a let* body after all sequential bindings under `tctx`.
def xao_letstar_final_envs_ctx(binds, shadow, iv, muts, tctx):
    if (binds is None):
        return (shadow, iv)
    else:
        b = head(binds)
        vs = xao_bind_var_sym(b)
        sh1 = (shadow if (vs is None) else map_put(shadow, vs, True))
        iv0 = (
            xao_intvars_del_mut_syms(xao_collect_setq_vars(head(tail(b)), None), iv)
            if (pairp(b) and pairp(tail(b)))
            else iv
        )
        iv1 = xao_intvars_del_mut_syms(muts, xao_bind_update_intvars_ctx(b, shadow, iv0, tctx))
        return xao_letstar_final_envs_ctx(tail(binds), sh1, iv1, muts, tctx)

# Compute the shadow and type environments active in a let* body after all sequential bindings.
def xao_letstar_final_envs(binds, shadow, iv, muts):
    return xao_letstar_final_envs_ctx(binds, shadow, iv, muts, None)

# Collect all variables mutated by setq inside the RHS expressions of a binding list.
def xao_binds_rhs_setq_syms(binds, acc):
    if (binds is None):
        return acc
    else:
        b = head(binds)
        if (pairp(b) and pairp(tail(b))):
            return xao_binds_rhs_setq_syms(tail(binds), xao_collect_setq_vars(head(tail(b)), acc))
        else:
            return xao_binds_rhs_setq_syms(tail(binds), acc)

# Zero-trust congruence step verifier locating the single rewritten subterm across scoping, control forms, and effect/alias context `tctx`.
def xao_verify_one_step_ctx_eff(from_, to, rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx):
    if al_equal(from_, to):
        return None
    elif al_truthy(xao_verify_root_step_k_ctx(from_, to, rule_name, dir, law_map, impure_fns, shadow, int_vars, None, tctx)):
        return True
    elif (not (pairp(from_) and
        pairp(to) and
        al_truthy(xao_proper_list_p(from_)) and
        al_truthy(xao_proper_list_p(to)) and
        symbolp(head(from_)) and
        al_eq(head(from_), head(to)))):
        return None
    else:
        hd = head(from_)
        if al_eq(hd, sym("quote")):
            return None
        elif al_eq(hd, sym("defvar")):
            return None
        elif al_eq(hd, sym("->>")):
            return None
        elif (al_eq(hd, sym("future")) and
            al_truthy(xao_list_len_eq(from_, 2)) and
            al_truthy(xao_list_len_eq(to, 2))):
            return xao_verify_one_step_ctx_eff(head(tail(from_)), head(tail(to)), rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))) and
            (xao_proper_list_len(from_) >= 3) and
            al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to)))):
            b1 = head(tail(from_))
            b2 = head(tail(to))
            body1 = tail(tail(from_))
            body2 = tail(tail(to))
            if al_equal(b1, b2):
                if (not (al_truthy(xao_proper_list_p(b1)) and al_truthy(xao_valid_let_binds_with_p(b1, None, tctx)))):
                    return None
                else:
                    muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None))
                    iv0 = xao_intvars_del_mut_syms(muts, int_vars)
                    bsh, biv0 = xao_let_update_envs_ctx(b1, shadow, iv0, shadow, iv0, tctx)
                    biv = xao_intvars_del_mut_syms(muts, biv0)
                    d = xao_find_single_diff_prefix(body1, body2, biv, None)
                    return (
                        (
                            lambda rec:
                                xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, bsh, al_at(rec, 2), tctx)
                        )(tail(d))
                        if (not (d is None))
                        else None
                    )
            elif al_equal(body1, body2):
                if (not (al_truthy(xao_proper_list_p(b1)) and al_truthy(xao_valid_let_binds_with_p(b1, None, tctx)))):
                    return None
                else:
                    muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None))
                    iv0 = xao_intvars_del_mut_syms(muts, int_vars)
                    d = xao_find_single_bind_diff_iv(b1, b2, iv0, None)
                    return (
                        (
                            lambda rec:
                                xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2), tctx)
                        )(tail(d))
                        if (not (d is None))
                        else None
                    )
            else:
                return None
        elif (al_eq(hd, sym("let*")) and
            (xao_proper_list_len(from_) >= 3) and
            al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to)))):
            b1 = head(tail(from_))
            b2 = head(tail(to))
            body1 = tail(tail(from_))
            body2 = tail(tail(to))
            if al_equal(b1, b2):
                if (not (al_truthy(xao_proper_list_p(b1)) and al_truthy(xao_valid_let_binds_with_p(b1, None, tctx)))):
                    return None
                else:
                    muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None))
                    iv0 = xao_intvars_del_mut_syms(muts, int_vars)
                    bsh, biv = xao_letstar_final_envs_ctx(b1, shadow, iv0, muts, tctx)
                    d = xao_find_single_diff_prefix(body1, body2, biv, None)
                    return (
                        (
                            lambda rec:
                                xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, bsh, al_at(rec, 2), tctx)
                        )(tail(d))
                        if (not (d is None))
                        else None
                    )
            elif al_equal(body1, body2):
                if (not (al_truthy(xao_proper_list_p(b1)) and al_truthy(xao_valid_let_binds_with_p(b1, None, tctx)))):
                    return None
                else:
                    muts = xao_collect_setq_vars_list(body1, xao_binds_rhs_setq_syms(b1, None))
                    iv0 = xao_intvars_del_mut_syms(muts, int_vars)
                    d = xao_find_letstar_bind_diff_ctx(b1, b2, shadow, iv0, muts, None, tctx)
                    return (
                        (
                            lambda rec:
                                xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, al_at(rec, 2), al_at(rec, 3), tctx)
                        )(tail(d))
                        if (not (d is None))
                        else None
                    )
            else:
                return None
        elif al_eq(hd, sym("lambda")):
            if (not ((xao_proper_list_len(from_) >= 3) and
                al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to))))):
                return None
            else:
                ok1, ps1, rpre1, body1 = xao_split_lambda_parts_with(from_, tctx)
                ok2, ps2, rpre2, body2 = xao_split_lambda_parts_with(to, tctx)
                if (not (al_truthy(ok1) and al_truthy(ok2) and al_equal(ps1, ps2) and al_equal(rpre1, rpre2))):
                    return None
                else:
                    psh = xao_shadow_add_params(ps1, shadow)
                    muts = xao_collect_setq_vars_list(body1, None)
                    piv = xao_intvars_del_mut_syms(muts, xao_intvars_update_binder_params(ps1, int_vars))
                    d = xao_find_single_diff_prefix(body1, body2, piv, None)
                    return (
                        (
                            lambda rec:
                                xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, psh, al_at(rec, 2), tctx)
                        )(tail(d))
                        if (not (d is None))
                        else None
                    )
        elif (al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))):
            if (not ((xao_proper_list_len(from_) >= 4) and
                al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to))) and
                al_equal(head(tail(from_)), head(tail(to))) and
                al_truthy(xao_proper_list_p(head(tail(from_)))) and
                al_truthy(xao_valid_typed_binders_with_p(head(tail(from_)), tctx)))):
                return None
            else:
                rhs1 = nth(2, from_)
                rhs2 = nth(2, to)
                body1 = tail(tail(tail(from_)))
                body2 = tail(tail(tail(to)))
                if al_equal(body1, body2):
                    return xao_verify_one_step_ctx_eff(rhs1, rhs2, rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx)
                elif al_equal(rhs1, rhs2):
                    bsh = xao_shadow_add_params(head(tail(from_)), shadow)
                    iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(rhs1, None), int_vars)
                    biv = xao_bind_update_mv_intvars(head(tail(from_)), rhs1, shadow, int_vars, iv0, tctx)
                    d = xao_find_single_diff_prefix(body1, body2, biv, None)
                    return (
                        (
                            lambda rec:
                                xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, bsh, al_at(rec, 2), tctx)
                        )(tail(d))
                        if (not (d is None))
                        else None
                    )
                else:
                    return None
        elif (al_eq(hd, sym("case")) and
            (xao_proper_list_len(from_) >= 2) and
            al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to)))):
            s1 = head(tail(from_))
            s2 = head(tail(to))
            cs1 = tail(tail(from_))
            cs2 = tail(tail(to))
            if al_equal(cs1, cs2):
                return xao_verify_one_step_ctx_eff(s1, s2, rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx)
            elif al_equal(s1, s2):
                d = xao_find_single_diff_loop(cs1, cs2, None)
                if (d is None):
                    return None
                else:
                    c1 = head(tail(d))
                    c2 = tail(tail(d))
                    if (not (pairp(c1) and
                        pairp(c2) and
                        al_truthy(xao_proper_list_p(c1)) and
                        al_truthy(xao_proper_list_p(c2)) and
                        pairp(tail(c1)) and
                        pairp(tail(c2)) and
                        al_equal(head(c1), head(c2)))):
                        return None
                    else:
                        iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars(s1, None), int_vars)
                        db = xao_find_single_diff_prefix(tail(c1), tail(c2), iv0, None)
                        return (
                            (
                                lambda rec:
                                    xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2), tctx)
                            )(tail(db))
                            if (not (db is None))
                            else None
                        )
            else:
                return None
        elif ((al_eq(hd, sym("match")) or al_eq(hd, sym("recv-match"))) and
            (xao_proper_list_len(from_) >= (2 if al_eq(hd, sym("match")) else 1)) and
            al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to)))):
            is_m = al_eq(hd, sym("match"))
            s1 = (head(tail(from_)) if al_truthy(is_m) else None)
            s2 = (head(tail(to)) if al_truthy(is_m) else None)
            cs1 = (tail(tail(from_)) if al_truthy(is_m) else tail(from_))
            cs2 = (tail(tail(to)) if al_truthy(is_m) else tail(to))
            if (al_truthy(is_m) and al_equal(cs1, cs2)):
                return xao_verify_one_step_ctx_eff(s1, s2, rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx)
            elif ((not al_truthy(is_m)) or al_equal(s1, s2)):
                d = xao_find_single_diff_loop(cs1, cs2, None)
                if (d is None):
                    return None
                else:
                    c1 = head(tail(d))
                    c2 = tail(tail(d))
                    if (not (pairp(c1) and
                        pairp(c2) and
                        al_truthy(xao_proper_list_p(c1)) and
                        al_truthy(xao_proper_list_p(c2)) and
                        pairp(tail(c1)) and
                        pairp(tail(c2)))):
                        return None
                    elif ((not al_truthy(is_m)) and
                        pairp(head(c1)) and
                        pairp(head(c2)) and
                        symbolp(head(head(c1))) and
                        al_equal(string_downcase(str(head(head(c1)))), ":after") and
                        al_equal(head(head(c1)), head(head(c2)))):
                        a1 = head(c1)
                        a2 = head(c2)
                        if (al_equal(tail(c1), tail(c2)) and
                            pairp(tail(a1)) and
                            pairp(tail(a2)) and
                            al_equal(tail(tail(a1)), tail(tail(a2)))):
                            return xao_verify_one_step_ctx_eff(head(tail(a1)), head(tail(a2)), rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx)
                        elif al_equal(a1, a2):
                            iv0 = xao_intvars_del_mut_syms(xao_collect_setq_vars_list(tail(a1), None), int_vars)
                            db = xao_find_single_diff_prefix(tail(c1), tail(c2), iv0, None)
                            return (
                                (
                                    lambda rec:
                                        xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2), tctx)
                                )(tail(db))
                                if (not (db is None))
                                else None
                            )
                        else:
                            return None
                    elif (not al_equal(head(c1), head(c2))):
                        return None
                    else:
                        pvars = xao_collect_match_pat_vars(head(c1), None)
                        csh = xao_shadow_add_syms(pvars, shadow)
                        scrut_ni = (True if (not al_truthy(is_m)) else xao_expr_may_be_non_int_ctx_p(s1, shadow, int_vars, tctx))
                        iv0 = (
                            xao_intvars_del_mut_syms(xao_collect_setq_vars(s1, None), int_vars)
                            if al_truthy(is_m)
                            else int_vars
                        )
                        civ = (
                            xao_intvars_mark_non_int_syms(pvars, iv0)
                            if al_truthy(scrut_ni)
                            else xao_intvars_del_syms(pvars, iv0)
                        )
                        db = xao_find_single_diff_prefix(tail(c1), tail(c2), civ, None)
                        return (
                            (
                                (
                                    lambda rec:
                                        xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, csh, al_at(rec, 2), tctx)
                                )(tail(db))
                                if (not (symbolp(head(al_at(tail(db), 0))) and
                                    al_equal(string_downcase(str(head(al_at(tail(db), 0)))), ":when")))
                                else None
                            )
                            if (not (db is None))
                            else None
                        )
            else:
                return None
        elif (al_eq(hd, sym("cond")) and al_truthy(xao_list_len_eq(from_, xao_proper_list_len(to)))):
            d = xao_find_single_diff_prefix(tail(from_), tail(to), int_vars, None)
            if (d is None):
                return None
            else:
                drec = tail(d)
                c1 = al_at(drec, 0)
                c2 = al_at(drec, 1)
                iv0 = al_at(drec, 2)
                if (not (pairp(c1) and
                    pairp(c2) and
                    al_truthy(xao_proper_list_p(c1)) and
                    al_truthy(xao_proper_list_p(c2)) and
                    al_truthy(xao_list_len_eq(c1, xao_proper_list_len(c2))))):
                    return None
                else:
                    dc = xao_find_single_diff_prefix(c1, c2, iv0, None)
                    if (dc is None):
                        return None
                    else:
                        crec = tail(dc)
                        if (al_equal(al_at(crec, 0), head(c1)) and (al_eq(head(c1), sym("else")) or al_eq(head(c1), True))):
                            return None
                        else:
                            return xao_verify_one_step_ctx_eff(al_at(crec, 0), al_at(crec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(crec, 2), tctx)
        elif al_eq(hd, sym("while")):
            iv_w = xao_intvars_del_mut_syms(xao_collect_setq_vars_list(tail(from_), None), int_vars)
            d = xao_find_single_diff_loop(tail(from_), tail(to), None)
            return (
                xao_verify_one_step_ctx_eff(head(tail(d)), tail(tail(d)), rule_name, dir, law_map, impure_fns, shadow, iv_w, tctx)
                if (not (d is None))
                else None
            )
        elif (al_eq(hd, sym("setq")) and
            al_truthy(xao_list_len_eq(from_, 3)) and
            al_truthy(xao_list_len_eq(to, 3)) and
            al_equal(head(tail(from_)), head(tail(to)))):
            return xao_verify_one_step_ctx_eff(nth(2, from_), nth(2, to), rule_name, dir, law_map, impure_fns, shadow, int_vars, tctx)
        else:
            d = xao_find_single_diff_prefix(tail(from_), tail(to), int_vars, None)
            return (
                (
                    lambda rec:
                        xao_verify_one_step_ctx_eff(al_at(rec, 0), al_at(rec, 1), rule_name, dir, law_map, impure_fns, shadow, al_at(rec, 2), tctx)
                )(tail(d))
                if (not (d is None))
                else None
            )

# Zero-trust congruence step verifier without extra effect/alias context.
def xao_verify_one_step_ctx(from_, to, rule_name, dir, law_map, impure_fns, shadow, int_vars):
    return xao_verify_one_step_ctx_eff(from_, to, rule_name, dir, law_map, impure_fns, shadow, int_vars, None)

# Verify a single equational rewrite step under empty lexical shadow and type environments.
def xao_verify_one_step(from_, to, rule_name, dir, law_map, impure_fns):
    return xao_verify_one_step_ctx_eff(from_, to, rule_name, dir, law_map, impure_fns, {}, {}, None)

# Replay and verify a sequential chain of proof steps from source expression to target expression.
def xao_verify_chain_loop(cur, target, steps, law_map, impure_fns, shadow, int_vars):
    return xao_verify_chain_loop_k_ctx(cur, target, steps, law_map, impure_fns, shadow, int_vars, None, None)

# Chain verifier for a def body root of declared class `k` under effect/alias context `tctx`.
def xao_verify_chain_loop_k_ctx(cur, target, steps, law_map, impure_fns, shadow, int_vars, k, tctx):
    if (steps is None):
        return al_equal(cur, target)
    else:
        st = head(steps)
        sfrom = nth(0, st)
        sto = nth(1, st)
        srule = nth(2, st)
        sdir = nth(3, st)
        if (not al_equal(cur, sfrom)):
            return None
        elif (not (al_truthy(xao_verify_one_step_ctx_eff(sfrom, sto, srule, sdir, law_map, impure_fns, shadow, int_vars, tctx)) or
            ((not (k is None)) and
                al_truthy(xao_verify_root_step_k_ctx(sfrom, sto, srule, sdir, law_map, impure_fns, shadow, int_vars, k, tctx))))):
            return None
        else:
            return xao_verify_chain_loop_k_ctx(sto, target, tail(steps), law_map, impure_fns, shadow, int_vars, k, tctx)

# Chain verifier for a def body root of declared class k without extra effect/alias context.
def xao_verify_chain_loop_k(cur, target, steps, law_map, impure_fns, shadow, int_vars, k):
    return xao_verify_chain_loop_k_ctx(cur, target, steps, law_map, impure_fns, shadow, int_vars, k, None)

# Independently verify an entire e-graph proof certificate under a lexical shadow and type context.
def xao_verify_rewrite_ctx(orig_expr, opt_expr, proof_steps, laws, impure_fns, shadow, int_vars):
    if (proof_steps is None):
        return al_equal(orig_expr, opt_expr)
    else:
        law_map = xao_build_law_map(laws)
        return xao_verify_chain_loop(orig_expr, opt_expr, proof_steps, law_map, impure_fns, shadow, int_vars)

# Independently verify an equational proof certificate with an interprocedural impure-function map.
def xao_verify_rewrite_with(orig_expr, opt_expr, proof_steps, laws, impure_fns):
    return xao_verify_rewrite_ctx(orig_expr, opt_expr, proof_steps, laws, impure_fns, {}, {})

# Independently verify an equational proof certificate under default empty environments.
def xao_verify_rewrite(orig_expr, opt_expr, proof_steps, laws):
    return xao_verify_rewrite_ctx(orig_expr, opt_expr, proof_steps, laws, None, {}, {})

# Construct an empty 8-slot HAMT-backed e-graph state vector.
def xao_eg_empty():
    return [0, {}, {}, {}, {}, None, {}, {}]

# Return the next fresh e-node ID counter from an e-graph.
def xao_eg_next(eg: list[Any]) -> int:
    return al_at(eg, 0)

# Return the union-find parent HAMT from an e-graph.
def xao_eg_uf(eg: list[Any]) -> XaoIntMap:
    return al_at(eg, 1)

# Return the node-ID to node-data HAMT from an e-graph.
def xao_eg_raw(eg: list[Any]) -> XaoRawTable:
    return al_at(eg, 2)

# Return the canonical e-node hash-consing HAMT from an e-graph.
def xao_eg_hcons(eg: list[Any]) -> XaoHconsMap:
    return al_at(eg, 3)

# Return the root class-ID to member node-ID list HAMT from an e-graph.
def xao_eg_classes(eg: list[Any]) -> XaoClassMap:
    return al_at(eg, 4)

# Return the accumulated proof-edge list recording every union and congruence merge.
def xao_eg_pedges(eg: list[Any]) -> list[list[Any]]:
    return al_at(eg, 5)

# Return the HAMT of node IDs marked reduced by directional rewrites (for extraction tie-breaking).
def xao_eg_reduced(eg: list[Any]) -> XaoIntSet:
    return al_at(eg, 6)

# Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching.
def xao_eg_opnids(eg: list[Any]) -> XaoOpnidsMap:
    return al_at(eg, 7)

# Return the (leaf ...) or (app op args) e-node shape from a node-data record.
def xao_nd_enode(nd: list[Any]):
    return al_at(nd, 0)

# Return the concrete representative S-expression stored in a node-data record.
def xao_nd_expr(nd: list[Any]):
    return al_at(nd, 1)

# Return the cached AST size stored in a node-data record.
def xao_nd_size(nd: list[Any]) -> int:
    return al_at(nd, 2)

# Return the cached purity flag stored in a node-data record.
def xao_nd_pure(nd: list[Any]):
    return al_at(nd, 3)

# Follow union-find parent links in the HAMT to find an e-class's canonical root ID.
def xao_find(cid: int, uf: XaoIntMap) -> int:
    par = uf.get(cid)
    if (par is None):
        return cid
    else:
        return xao_find(par, uf)

# Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching.
def xao_list_len_eq_fast(xs, n: int) -> bool:
    if al_num_eq(n, 2):
        return (pairp(xs) and (pairp(tail(xs)) and al_bool((tail(tail(xs)) is None))))
    elif al_num_eq(n, 1):
        return (pairp(xs) and al_bool((tail(xs) is None)))
    elif al_num_eq(n, 3):
        return (
            pairp(xs) and
            (pairp(tail(xs)) and (pairp(tail(tail(xs))) and al_bool((tail(tail(tail(xs))) is None))))
        )
    elif al_num_eq(n, 0):
        return al_bool((xs is None))
    else:
        return xao_list_len_eq(xs, n)

# Return true when every e-class ID in `args` is already a union-find root, letting e-node canonicalization skip list allocation.
def xao_canon_args_same_p(args: XaoIntList, uf: XaoIntMap) -> bool:
    if (args is None):
        return True
    elif (not (head(args) in uf)):
        return xao_canon_args_same_p(tail(args), uf)
    else:
        return None

# Canonicalize a list of child e-node IDs via union-find lookup.
def xao_canon_args_loop(args: XaoIntList, uf: XaoIntMap, acc: XaoIntList) -> XaoIntList:
    if (args is None):
        return reverse(acc)
    else:
        return xao_canon_args_loop(tail(args), uf, cons(xao_find(head(args), uf), acc))

# Canonicalize common unary and binary nodes in one root pass; retain the original key if nothing changes.
def xao_canon_enode(enode, uf: XaoIntMap):
    if (al_eq(head(enode), sym("leaf")) or al_num_eq(al_len(uf), 0)):
        return enode
    else:
        args = head(tail(tail(enode)))
        if (args is None):
            return enode
        elif (tail(args) is None):
            a = head(args)
            r = xao_find(a, uf)
            if al_num_eq(a, r):
                return enode
            else:
                return [sym("app"), head(tail(enode)), [r]]
        elif (tail(tail(args)) is None):
            a = head(args)
            b = head(tail(args))
            ra = xao_find(a, uf)
            rb = xao_find(b, uf)
            if (al_num_eq(a, ra) and al_num_eq(b, rb)):
                return enode
            else:
                return [sym("app"), head(tail(enode)), [ra, rb]]
        elif al_truthy(xao_canon_args_same_p(args, uf)):
            return enode
        else:
            return [sym("app"), head(tail(enode)), xao_canon_args_loop(args, uf, None)]

# Reconstruct argument expressions, total AST size, and combined purity from child node IDs.
def xao_build_expr_args(cids: XaoIntList, rawtbl: XaoRawTable, acc_exprs: list[Any], acc_sz: int, all_pure) -> tuple[list[Any], int, Any]:
    if (cids is None):
        return (reverse(acc_exprs), acc_sz, all_pure)
    else:
        nd = rawtbl.get(head(cids))
        nsz = xao_nd_size(nd)
        np = xao_nd_pure(nd)
        next_sz = (-1 if ((acc_sz < 0) or (nsz < 0)) else al_wrap((acc_sz + nsz)))
        next_p = (None if ((all_pure is None) or (np is None)) else (sym("lazy") if (al_eq(all_pure, sym("lazy")) or al_eq(np, sym("lazy"))) else True))
        return xao_build_expr_args(tail(cids), rawtbl, cons(xao_nd_expr(nd), acc_exprs), next_sz, next_p)

# Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node.
def xao_enode_to_ndata(enode, rawtbl: XaoRawTable, impure_fns, shadow: XaoShadowSet) -> list[Any]:
    if al_eq(head(enode), sym("leaf")):
        v = tail(enode)
        if (not pairp(v)):
            return [enode, v, 1, True]
        else:
            return [enode, v, -1, sym("lazy")]
    else:
        op = nth(1, enode)
        cids = nth(2, enode)
        aexprs, asz, apure = xao_build_expr_args(cids, rawtbl, None, 1, True)
        expr = cons(op, aexprs)
        op_pure = (
            (
                (
                    al_or(
                        xao_pure_op_p(op),
                        lambda: (
                            (
                                xao_nonzero_int_lit_p(head(tail(aexprs)))
                                if al_truthy(xao_list_len_eq_fast(aexprs, 2))
                                else None
                            )
                            if (al_eq(op, sym("/")) or al_eq(op, sym("mod")))
                            else None
                        )
                    )
                    if (not ((not (impure_fns is None)) and (op in impure_fns)))
                    else None
                )
                if (not (op in shadow))
                else None
            )
            if (not (apure is None))
            else None
        )
        pure = (apure if al_truthy(op_pure) else None)
        return [enode, expr, asz, pure]

# Register a newly interned operator application node ID in the op-indexed HAMT.
def xao_add_opnid(op: str, nid: int, op_nids: XaoOpnidsMap) -> XaoOpnidsMap:
    old = al_map_get_or(op_nids, op, None)
    return map_put(op_nids, op, cons(nid, old))

# Linear-map variant registering an operator node ID during congruence-closure rebuild.
def xao_add_opnid_lin(op: str, nid: int, op_nids: XaoUniqOpnidsMap) -> XaoUniqOpnidsMap:
    old = al_map_get_or(op_nids, op, None)
    return map_put(op_nids, op, cons(nid, old))

# Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match.
def xao_intern_fresh(enode, cn, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[int, list[Any]]:
    nid = xao_eg_next(eg)
    nd = xao_enode_to_ndata(enode, xao_eg_raw(eg), impure_fns, shadow)
    nraw = map_put(xao_eg_raw(eg), nid, nd)
    nhc = map_put(xao_eg_hcons(eg), cn, nid)
    ncls = map_put(xao_eg_classes(eg), nid, [nid])
    nop = (
        xao_add_opnid(nth(1, enode), nid, xao_eg_opnids(eg))
        if al_eq(head(enode), sym("app"))
        else xao_eg_opnids(eg)
    )
    neg = [al_wrap((nid + 1)), xao_eg_uf(eg), nraw, nhc, ncls, xao_eg_pedges(eg), xao_eg_reduced(eg), nop]
    return (nid, neg)

# Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge.
def xao_intern_existing(enode, oldnid: int, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[int, list[Any]]:
    if al_eq(head(enode), sym("leaf")):
        return (oldnid, eg)
    else:
        rawtbl = xao_eg_raw(eg)
        oldnd = rawtbl.get(oldnid)
        if al_equal(xao_nd_enode(oldnd), enode):
            return (oldnid, eg)
        else:
            nd = xao_enode_to_ndata(enode, rawtbl, impure_fns, shadow)
            if al_equal(xao_nd_expr(oldnd), xao_nd_expr(nd)):
                return (oldnid, eg)
            else:
                nid = xao_eg_next(eg)
                uf = xao_eg_uf(eg)
                root = xao_find(oldnid, uf)
                nuf = map_put(uf, nid, root)
                nraw = map_put(rawtbl, nid, nd)
                edge = [nid, oldnid, sym("cong"), None, None]
                npf = cons(edge, xao_eg_pedges(eg))
                neg = [
                    al_wrap((nid + 1)),
                    nuf,
                    nraw,
                    xao_eg_hcons(eg),
                    xao_eg_classes(eg),
                    npf,
                    xao_eg_reduced(eg),
                    xao_eg_opnids(eg)
                ]
                return (nid, neg)

# Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ.
def xao_intern_raw(enode, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[int, list[Any]]:
    cn = xao_canon_enode(enode, xao_eg_uf(eg))
    hit = al_map_get_or(xao_eg_hcons(eg), cn, -1)
    if (hit >= 0):
        return xao_intern_existing(enode, hit, eg, impure_fns, shadow)
    else:
        return xao_intern_fresh(enode, cn, eg, impure_fns, shadow)

# Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph.
def xao_special_opaque_head_p(sym_2):
    __xar_case_k = sym_2
    if al_equal(__xar_case_k, sym("quote")):
        return True
    elif al_equal(__xar_case_k, sym("quasiquote")):
        return True
    elif al_equal(__xar_case_k, sym("unquote")):
        return True
    elif al_equal(__xar_case_k, sym("unquote-splicing")):
        return True
    elif al_equal(__xar_case_k, sym("let")):
        return True
    elif al_equal(__xar_case_k, sym("par-let")):
        return True
    elif al_equal(__xar_case_k, sym("let*")):
        return True
    elif al_equal(__xar_case_k, sym("->>")):
        return True
    elif al_equal(__xar_case_k, sym("future")):
        return True
    elif al_equal(__xar_case_k, sym("lambda")):
        return True
    elif al_equal(__xar_case_k, sym("mv-let")):
        return True
    elif al_equal(__xar_case_k, sym("bind")):
        return True
    elif al_equal(__xar_case_k, sym("match")):
        return True
    elif al_equal(__xar_case_k, sym("recv-match")):
        return True
    elif al_equal(__xar_case_k, sym("with-arena")):
        return True
    elif al_equal(__xar_case_k, sym("module")):
        return True
    elif al_equal(__xar_case_k, sym("import")):
        return True
    elif al_equal(__xar_case_k, sym("cond")):
        return True
    elif al_equal(__xar_case_k, sym("case")):
        return True
    elif al_equal(__xar_case_k, sym("progn")):
        return True
    elif al_equal(__xar_case_k, sym("while")):
        return True
    elif al_equal(__xar_case_k, sym("catch-return")):
        return True
    elif al_equal(__xar_case_k, sym("return-val")):
        return True
    elif al_equal(__xar_case_k, sym("setq")):
        return True
    elif al_equal(__xar_case_k, sym("defvar")):
        return True
    else:
        return None

# Recursively intern a list of argument expressions into the e-graph.
def xao_add_expr_list(args, eg, impure_fns, shadow, acc):
    if (args is None):
        return (reverse(acc), eg)
    else:
        cid, eg1 = xao_add_expr(head(args), eg, impure_fns, shadow)
        return xao_add_expr_list(tail(args), eg1, impure_fns, shadow, cons(cid, acc))

# Lower a concrete S-expression bottom-up into e-nodes, stopping at opaque or shadowed heads.
def xao_add_expr(expr, eg, impure_fns, shadow):
    if ((not pairp(expr)) or
        (not symbolp(head(expr))) or
        (not al_truthy(xao_proper_list_p(expr))) or
        al_truthy(xao_special_opaque_head_p(head(expr))) or
        (head(expr) in shadow)):
        return xao_intern_raw(cons(sym("leaf"), expr), eg, impure_fns, shadow)
    else:
        op = head(expr)
        args = tail(expr)
        cids, eg1 = xao_add_expr_list(args, eg, impure_fns, shadow, None)
        return xao_intern_raw([sym("app"), op, cids], eg1, impure_fns, shadow)

# Link distinct, already resolved roots without repeating union-find lookups. Keep the lowest root ID.
def xao_union_roots(r1: int, r2: int, edge, eg: list[Any]) -> list[Any]:
    uf = xao_eg_uf(eg)
    nuf = (map_put(uf, r2, r1) if (r1 < r2) else map_put(uf, r1, r2))
    npf = cons(edge, xao_eg_pedges(eg))
    return [
        xao_eg_next(eg),
        nuf,
        xao_eg_raw(eg),
        xao_eg_hcons(eg),
        xao_eg_classes(eg),
        npf,
        xao_eg_reduced(eg),
        xao_eg_opnids(eg)
    ]

# Merge congruent nodes unless an earlier merge in the same batch already linked their roots.
def xao_union(u: int, v: int, edge, eg: list[Any]) -> list[Any]:
    uf = xao_eg_uf(eg)
    r1 = xao_find(u, uf)
    r2 = xao_find(v, uf)
    if al_num_eq(r1, r2):
        return eg
    else:
        return xao_union_roots(r1, r2, edge, eg)

# Congruence closure rebuild (HAMT-accelerated, 100% tail-recursive)
# Compress all union-find parent pointers directly to their canonical roots after congruence closure.
def xao_flatten_uf_loop(keys: XaoIntList, uf: XaoIntMap, acc: XaoUniqIntMap) -> XaoUniqIntMap:
    if (keys is None):
        return acc
    else:
        k = head(keys)
        r = xao_find(k, uf)
        if al_num_eq(k, r):
            return xao_flatten_uf_loop(tail(keys), uf, acc)
        else:
            return xao_flatten_uf_loop(tail(keys), uf, map_put(acc, k, r))

# Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes.
def xao_maybe_queue_merge(kept: int, dup: int, uf: XaoIntMap, merges: list[tuple[int, int]]) -> list[tuple[int, int]]:
    r1 = xao_find(kept, uf)
    r2 = xao_find(dup, uf)
    if al_num_eq(r1, r2):
        return merges
    else:
        return cons(cons(kept, dup), merges)

# Re-canonicalize old keys, propagating reduced flags and collecting collisions in the same order.
# Resolving a previously resolved child is equivalent because unions only link roots.
def xao_rebuild_scan_loop(keys: list[Any], oldhc: XaoHconsMap, uf: XaoIntMap, newhc: XaoUniqHconsMap, merges: list[tuple[int, int]], red: XaoIntSet) -> tuple[XaoHconsMap, list[tuple[int, int]], XaoIntSet]:
    if (keys is None):
        return (newhc, merges, red)
    else:
        k = head(keys)
        nid = oldhc.get(k)
        cn = xao_canon_enode(k, uf)
        hit = newhc.get(cn)
        if (hit is None):
            return xao_rebuild_scan_loop(tail(keys), oldhc, uf, map_put(newhc, cn, nid), merges, red)
        elif (nid < hit):
            newhc2: XaoUniqHconsMap = map_put(newhc, cn, nid)
            nred = (map_put(red, nid, True) if (hit in red) else red)
            nmerges = xao_maybe_queue_merge(nid, hit, uf, merges)
            return xao_rebuild_scan_loop(tail(keys), oldhc, uf, newhc2, nmerges, nred)
        else:
            nred = (map_put(red, hit, True) if (nid in red) else red)
            nmerges = xao_maybe_queue_merge(hit, nid, uf, merges)
            return xao_rebuild_scan_loop(tail(keys), oldhc, uf, newhc, nmerges, nred)

# Union every colliding node pair discovered during rebuild with an explicit 'cong proof edge.
def xao_apply_cong_merges(merges: list[tuple[int, int]], eg: list[Any]) -> list[Any]:
    if (merges is None):
        return eg
    else:
        mp = head(merges)
        u = head(mp)
        v = tail(mp)
        edge = [u, v, sym("cong"), None, None]
        eg1 = xao_union(u, v, edge, eg)
        return xao_apply_cong_merges(tail(merges), eg1)

# Rebuild class and operator buckets directly from canonical keys, keeping their member order.
def xao_build_classes_loop(keys: list[Any], hc: XaoHconsMap, uf: XaoIntMap, cls: XaoUniqClassMap, opnids: XaoUniqOpnidsMap) -> tuple[XaoClassMap, XaoOpnidsMap]:
    if (keys is None):
        return (cls, opnids)
    else:
        k = head(keys)
        nid = hc.get(k)
        cid = xao_find(nid, uf)
        old_c = cls.get(cid)
        ncls: XaoUniqClassMap = map_put(cls, cid, cons(nid, old_c))
        nop: XaoUniqOpnidsMap = (xao_add_opnid_lin(head(tail(k)), nid, opnids) if al_eq(head(k), sym("app")) else opnids)
        return xao_build_classes_loop(tail(keys), hc, uf, ncls, nop)

# Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur.
def xao_rebuild(eg: list[Any]) -> list[Any]:
    uf = xao_eg_uf(eg)
    hc = xao_eg_hcons(eg)
    rawtbl = xao_eg_raw(eg)
    newhc, merges, nred = xao_rebuild_scan_loop(map_keys(hc), hc, uf, {}, None, xao_eg_reduced(eg))
    eg1 = [xao_eg_next(eg), uf, rawtbl, newhc, xao_eg_classes(eg), xao_eg_pedges(eg), nred, xao_eg_opnids(eg)]
    if (not (merges is None)):
        return xao_rebuild(xao_apply_cong_merges(merges, eg1))
    else:
        flatuf = xao_flatten_uf_loop(map_keys(uf), uf, {})
        ncls, nop = xao_build_classes_loop(map_keys(newhc), newhc, flatuf, {}, {})
        return [xao_eg_next(eg1), flatuf, rawtbl, newhc, ncls, xao_eg_pedges(eg1), nred, nop]

# E-matching (op-indexed via HAMT op-nids!)
# Bind or unify a pattern variable against an e-class ID during e-matching.
def xao_ematch_pvar(v: str, cid: int, env: XaoSymIntMap) -> list[XaoSymIntMap]:
    hit = env.get(v)
    if (hit is None):
        return [map_put(env, v, cid)]
    elif al_num_eq(hit, cid):
        return [env]
    else:
        return None

# Match a literal leaf pattern against an e-class via hash-cons lookup.
def xao_ematch_plit(val, cid: int, env: XaoSymIntMap, eg: list[Any]) -> list[XaoSymIntMap]:
    hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), val), -1)
    if (hit < 0):
        return None
    elif al_num_eq(xao_find(hit, xao_eg_uf(eg)), cid):
        return [env]
    else:
        return None

# Extend a list of partial match environments against one argument pattern and child e-class.
def xao_ematch_arg_envs(pat, cid: int, envs: list[XaoSymIntMap], eg: list[Any], acc: list[XaoSymIntMap]) -> list[XaoSymIntMap]:
    if (envs is None):
        return acc
    else:
        hits = xao_ematch_pat(pat, cid, head(envs), eg)
        return xao_ematch_arg_envs(pat, cid, tail(envs), eg, xao_rev_append(hits, acc))

# E-match a sequence of argument patterns against an e-node's child e-classes.
def xao_ematch_args(pats: list[Any], cids: XaoIntList, envs: list[XaoSymIntMap], eg: list[Any]) -> list[XaoSymIntMap]:
    if ((pats is None) and (cids is None)):
        return envs
    elif ((pats is None) or (cids is None) or (envs is None)):
        return None
    elif (tail(envs) is None):
        pat = head(pats)
        tag = head(pat)
        env = head(envs)
        uf = xao_eg_uf(eg)
        rc = xao_find(head(cids), uf)
        if al_eq(tag, sym("pvar")):
            v = tail(pat)
            hit = env.get(v)
            if (hit is None):
                return xao_ematch_args(tail(pats), tail(cids), [map_put(env, v, rc)], eg)
            elif al_num_eq(hit, rc):
                return xao_ematch_args(tail(pats), tail(cids), envs, eg)
            else:
                return None
        elif al_eq(tag, sym("plit")):
            hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), tail(pat)), -1)
            if ((hit >= 0) and al_num_eq(xao_find(hit, uf), rc)):
                return xao_ematch_args(tail(pats), tail(cids), envs, eg)
            else:
                return None
        else:
            nenvs = xao_ematch_pat(pat, rc, env, eg)
            return xao_ematch_args(tail(pats), tail(cids), nenvs, eg)
    else:
        rc = xao_find(head(cids), xao_eg_uf(eg))
        nenvs = xao_ematch_arg_envs(head(pats), rc, envs, eg, None)
        return xao_ematch_args(tail(pats), tail(cids), nenvs, eg)

# Scan member e-nodes of an e-class matching a nested operator application pattern.
def xao_ematch_app_nids(op: str, pargs: list[Any], parglen: int, nids: XaoIntList, env: XaoSymIntMap, eg: list[Any], acc: list[XaoSymIntMap]) -> list[XaoSymIntMap]:
    if (nids is None):
        return acc
    else:
        nid = head(nids)
        enode = xao_nd_enode(xao_eg_raw(eg).get(nid))
        if (al_eq(head(enode), sym("app")) and
            al_eq(nth(1, enode), op) and
            al_truthy(xao_list_len_eq_fast(nth(2, enode), parglen))):
            hits = xao_ematch_args(pargs, nth(2, enode), [env], eg)
            return xao_ematch_app_nids(op, pargs, parglen, tail(nids), env, eg, xao_rev_append(hits, acc))
        else:
            return xao_ematch_app_nids(op, pargs, parglen, tail(nids), env, eg, acc)

# E-match a compiled pattern node against an e-class, returning all consistent variable bindings.
def xao_ematch_pat(pat, cid: int, env: XaoSymIntMap, eg: list[Any]) -> list[XaoSymIntMap]:
    tag = head(pat)
    if al_eq(tag, sym("pvar")):
        return xao_ematch_pvar(tail(pat), cid, env)
    elif al_eq(tag, sym("plit")):
        return xao_ematch_plit(tail(pat), cid, env, eg)
    elif al_eq(tag, sym("papp")):
        op = head(tail(pat))
        pargs = head(tail(tail(pat)))
        nids = al_map_get_or(xao_eg_classes(eg), cid, None)
        if (nids is None):
            return None
        else:
            return xao_ematch_app_nids(op, pargs, xao_proper_list_len(pargs), nids, env, eg, None)
    else:
        return None

# Look up existing canonical e-class IDs for every argument of a candidate RHS pattern.
def xao_rhs_resolve_args(pats: list[Any], env: XaoSymIntMap, eg: list[Any], acc: XaoIntList) -> tuple[bool, XaoIntList]:
    if (pats is None):
        return cons(True, reverse(acc))
    else:
        rc = xao_rhs_resolve(head(pats), env, eg)
        if (rc is None):
            return cons(None, None)
        else:
            return xao_rhs_resolve_args(tail(pats), env, eg, cons(rc, acc))

# Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped.
def xao_rhs_resolve(repl, env: XaoSymIntMap, eg: list[Any]):
    tag = head(repl)
    if al_eq(tag, sym("pvar")):
        c = al_map_get_or(env, tail(repl), -1)
        if (c < 0):
            return None
        else:
            return xao_find(c, xao_eg_uf(eg))
    elif al_eq(tag, sym("plit")):
        hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), tail(repl)), -1)
        if (hit < 0):
            return None
        else:
            return xao_find(hit, xao_eg_uf(eg))
    elif al_eq(tag, sym("papp")):
        ra = xao_rhs_resolve_args(nth(2, repl), env, eg, None)
        if (head(ra) is None):
            return None
        else:
            hit = al_map_get_or(xao_eg_hcons(eg), [sym("app"), nth(1, repl), tail(ra)], -1)
            if (hit < 0):
                return None
            else:
                return xao_find(hit, xao_eg_uf(eg))
    else:
        return None

# Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs)
def xao_queue_envs(envs, cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, acc):
    if (envs is None):
        return acc
    else:
        env = head(envs)
        rcid = xao_rhs_resolve(repl, env, eg)
        if ((not (rcid is None)) and al_num_eq(rcid, cid)):
            return xao_queue_envs(tail(envs), cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, acc)
        else:
            m = [cid, env, pat, repl, rname, dir, is_bidi, pure_vars, reqs]
            return xao_queue_envs(tail(envs), cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, cons(m, acc))

# Run e-matching from every op-indexed root e-node matching a law's top-level operator.
def xao_ematch_root_nids(nids, pargs, parglen, pat, repl, rname, dir, is_bidi, pure_vars, reqs, empty_env, eg, acc):
    if (nids is None):
        return acc
    else:
        nid = head(nids)
        enode = xao_nd_enode(xao_eg_raw(eg).get(nid))
        args = head(tail(tail(enode)))
        if al_truthy(xao_list_len_eq_fast(args, parglen)):
            cid = xao_find(nid, xao_eg_uf(eg))
            envs = xao_ematch_args(pargs, args, [empty_env], eg)
            nacc = xao_queue_envs(envs, cid, pat, repl, rname, dir, is_bidi, pure_vars, reqs, eg, acc)
            return xao_ematch_root_nids(tail(nids), pargs, parglen, pat, repl, rname, dir, is_bidi, pure_vars, reqs, empty_env, eg, nacc)
        else:
            return xao_ematch_root_nids(tail(nids), pargs, parglen, pat, repl, rname, dir, is_bidi, pure_vars, reqs, empty_env, eg, acc)

# Collect non-redundant matches, skipping unavailable heads or literals before scanning e-classes.
def xao_ematch_rule_dir(dr: list[Any], empty_env: XaoSymIntMap, eg: list[Any], shadow: XaoShadowSet) -> list[list[Any]]:
    pat = al_at(dr, 2)
    tag = head(pat)
    hc = xao_eg_hcons(eg)
    repl = al_at(dr, 3)
    if al_eq(tag, sym("papp")):
        nids = xao_eg_opnids(eg).get(head(tail(pat)))
        if ((nids is None) or
            (not al_truthy(xao_all_match_literals_p(al_at(dr, 10), hc))) or
            al_truthy(xao_pat_uses_shadow_p(pat, shadow)) or
            al_truthy(xao_pat_uses_shadow_p(repl, shadow))):
            return None
        else:
            return xao_ematch_root_nids(nids, head(tail(tail(pat))), al_at(dr, 9), pat, repl, al_at(dr, 4), al_at(dr, 5), al_at(dr, 6), al_at(dr, 7), al_at(dr, 8), empty_env, eg, None)
    elif al_eq(tag, sym("plit")):
        hit = hc.get(cons(sym("leaf"), tail(pat)))
        if ((hit is None) or
            al_truthy(xao_pat_uses_shadow_p(pat, shadow)) or
            al_truthy(xao_pat_uses_shadow_p(repl, shadow))):
            return None
        else:
            cid = xao_find(hit, xao_eg_uf(eg))
            return xao_queue_envs([empty_env], cid, pat, repl, al_at(dr, 4), al_at(dr, 5), al_at(dr, 6), al_at(dr, 7), al_at(dr, 8), eg, None)
    else:
        return None

# Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching.
def xao_comm_swap_p(lhs, rhs) -> bool:
    if (not (al_eq(head(lhs), sym("papp")) and
        al_eq(head(rhs), sym("papp")) and
        al_eq(nth(1, lhs), nth(1, rhs)))):
        return None
    else:
        la = nth(2, lhs)
        ra = nth(2, rhs)
        return (
            (
                (
                    al_eq(head(nth(0, la)), sym("pvar")) and
                    (
                        al_eq(head(nth(1, la)), sym("pvar")) and
                        (al_equal(nth(0, la), nth(1, ra)) and al_equal(nth(1, la), nth(0, ra)))
                    )
                )
                if al_truthy(xao_list_len_eq_fast(ra, 2))
                else None
            )
            if al_truthy(xao_list_len_eq_fast(la, 2))
            else None
        )

# Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
# eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
def xao_rule_tier(is_bidi: bool, lsz: int, rsz: int) -> int:
    if (not al_truthy(is_bidi)):
        return 1
    elif (rsz <= lsz):
        return 2
    else:
        return 3

# Record cheap atomic literal keys that must exist before an application pattern can match.
# Leave compound literals to the matcher so a precheck cannot force a deep structural lookup.
def xao_dir_literal_keys(pats: list[Any], acc: list[Any]) -> list[Any]:
    if (pats is None):
        return acc
    else:
        p = head(pats)
        __xar_case_k = head(p)
        if al_equal(__xar_case_k, sym("plit")):
            v = tail(p)
            return xao_dir_literal_keys(tail(pats), (
                cons(cons(sym("leaf"), v), acc)
                if (symbolp(v) or numberp(v) or (v is None) or al_eq(v, True))
                else acc
            ))
        elif al_equal(__xar_case_k, sym("papp")):
            return xao_dir_literal_keys(tail(pats), xao_dir_literal_keys(head(tail(tail(p))), acc))
        else:
            return xao_dir_literal_keys(tail(pats), acc)

# A missing literal prevents all matches; present literals still need the normal class and shadow checks.
def xao_all_match_literals_p(keys: list[Any], hc: XaoHconsMap) -> bool:
    return (
        True
        if (keys is None)
        else (xao_all_match_literals_p(tail(keys), hc) if (head(keys) in hc) else None)
    )

# Pack one directed rewrite rule with its precomputed arity and literal keys for fast dispatch.
def xao_make_dir_rule(ridx: int, tier: int, pat, repl, rname: str, dir: str, is_bidi: bool, pure_vars: XaoSymList, reqs: XaoReqList) -> list[Any]:
    pargs = (head(tail(tail(pat))) if al_eq(head(pat), sym("papp")) else None)
    return [
        ridx,
        tier,
        pat,
        repl,
        rname,
        dir,
        is_bidi,
        pure_vars,
        reqs,
        xao_proper_list_len(pargs),
        xao_dir_literal_keys(pargs, None)
    ]

# Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant.
def xao_index_add_dr(dr: list[Any], op_rules: XaoOpRulesMap, lit_rules: list[list[Any]], rel_ops: XaoSymSet) -> tuple[XaoOpRulesMap, list[list[Any]], XaoSymSet]:
    pat = al_at(dr, 2)
    tag = head(pat)
    if al_eq(tag, sym("papp")):
        op = nth(1, pat)
        old = al_map_get_or(op_rules, op, None)
        return (map_put(op_rules, op, cons(dr, old)), lit_rules, map_put(rel_ops, op, True))
    elif al_eq(tag, sym("plit")):
        return (op_rules, cons(dr, lit_rules), rel_ops)
    else:
        return (op_rules, lit_rules, rel_ops)

# Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order.
# !unique: dst: (!map k (list v)), -> (!map k (list v))
def xao_reverse_map_lists[K, V](ks: list[K], src: dict[K, list[V]], dst: dict[K, list[V]]) -> dict[K, list[V]]:
    if (ks is None):
        return dst
    else:
        key = head(ks)
        return xao_reverse_map_lists(tail(ks), src, map_put(dst, key, reverse(al_map_get_or(src, key, None))))

# Seed the relevant-operator map with the constant-foldable fixnum ops (`fx+`, `fx-`, `fx*`) so pure fixnum
# arithmetic always enters the e-graph.
def xao_add_cf_ops(m: XaoSymSet) -> XaoSymSet:
    return map_put(map_put(map_put(m, sym("fx+"), True), sym("fx-"), True), sym("fx*"), True)

# Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name.
def xao_build_law_index_loop(laws: list[list[Any]], ridx: int, op_rules: XaoOpRulesMap, lit_rules: list[list[Any]], rel_ops: XaoSymSet, law_map: XaoUniqLawMap) -> list[Any]:
    if (laws is None):
        rev_op = xao_reverse_map_lists(map_keys(op_rules), op_rules, {})
        return [sym("law-idx"), rev_op, reverse(lit_rules), xao_add_cf_ops(rel_ops), law_map, {}]
    else:
        law = head(laws)
        rname = xao_law_name(law)
        is_bidi = xao_law_bidi(law)
        lhs = xao_law_lhs(law)
        rhs = xao_law_rhs(law)
        lsz = xao_law_lhs_sz(law)
        rsz = xao_law_rhs_sz(law)
        lm1: XaoUniqLawMap = map_put(law_map, rname, law)
        dr_fwd = xao_make_dir_rule(ridx, xao_rule_tier(is_bidi, lsz, rsz), lhs, rhs, rname, sym("fwd"), is_bidi, xao_law_fwd_pure(law), xao_law_fwd_reqs(law))
        or1, lr1, ro1 = xao_index_add_dr(dr_fwd, op_rules, lit_rules, rel_ops)
        if (al_truthy(is_bidi) and (not al_truthy(xao_comm_swap_p(lhs, rhs)))):
            dr_bwd = xao_make_dir_rule(al_wrap((ridx + 1)), xao_rule_tier(True, rsz, lsz), rhs, lhs, rname, sym("bwd"), True, xao_law_bwd_pure(law), xao_law_bwd_reqs(law))
            or2, lr2, ro2 = xao_index_add_dr(dr_bwd, or1, lr1, ro1)
            return xao_build_law_index_loop(tail(laws), al_wrap((ridx + 2)), or2, lr2, ro2, lm1)
        else:
            return xao_build_law_index_loop(tail(laws), al_wrap((ridx + 2)), or1, lr1, ro1, lm1)

# Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name.
def xao_build_law_index(laws: list[list[Any]]) -> list[Any]:
    return xao_build_law_index_loop(laws, 0, {}, None, {}, {})

# Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand.
def xao_ensure_law_index(laws) -> list[Any]:
    if (vecp(laws) and al_eq(al_at(laws, 0), sym("law-idx"))):
        return laws
    else:
        return xao_build_law_index(laws)

# Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators.
def xao_merge_two_dr(a: list[list[Any]], b: list[list[Any]], acc: list[list[Any]]) -> list[list[Any]]:
    if (a is None):
        return xao_rev_append(acc, b)
    elif (b is None):
        return xao_rev_append(acc, a)
    elif (al_at(head(a), 0) < al_at(head(b), 0)):
        return xao_merge_two_dr(tail(a), b, cons(head(a), acc))
    else:
        return xao_merge_two_dr(a, tail(b), cons(head(b), acc))

# K-way fold that merges active per-operator directed-rule lists into one index-ordered stream.
def xao_merge_dr_lists(lists: list[list[list[Any]]], acc: list[list[Any]]) -> list[list[Any]]:
    if (lists is None):
        return acc
    else:
        return xao_merge_dr_lists(tail(lists), xao_merge_two_dr(acc, head(lists), None))

# Gather directed-rule buckets for unshadowed operators actually present in the current e-graph.
def xao_collect_active_dr_lists(ops: XaoSymList, op_rules: XaoOpRulesMap, shadow: XaoShadowSet, acc: list[list[list[Any]]]) -> list[list[list[Any]]]:
    if (ops is None):
        return acc
    else:
        op = head(ops)
        if (op in shadow):
            return xao_collect_active_dr_lists(tail(ops), op_rules, shadow, acc)
        else:
            rs = al_map_get_or(op_rules, op, None)
            if (rs is None):
                return xao_collect_active_dr_lists(tail(ops), op_rules, shadow, acc)
            else:
                return xao_collect_active_dr_lists(tail(ops), op_rules, shadow, cons(rs, acc))

# Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues.
def xao_match_active_drs(drs, empty_env, eg, shadow, t1, t2, t3):
    if (drs is None):
        if ((t1 is None) and (t2 is None) and (t3 is None)):
            return None
        else:
            return xao_append_fast(reverse(t1), xao_append_fast(reverse(t2), reverse(t3)))
    else:
        dr = head(drs)
        tier = al_at(dr, 1)
        hits = xao_ematch_rule_dir(dr, empty_env, eg, shadow)
        if (hits is None):
            return xao_match_active_drs(tail(drs), empty_env, eg, shadow, t1, t2, t3)
        elif al_num_eq(tier, 1):
            return xao_match_active_drs(tail(drs), empty_env, eg, shadow, xao_rev_append(hits, t1), t2, t3)
        elif al_num_eq(tier, 2):
            return xao_match_active_drs(tail(drs), empty_env, eg, shadow, t1, xao_rev_append(hits, t2), t3)
        else:
            return xao_match_active_drs(tail(drs), empty_env, eg, shadow, t1, t2, xao_rev_append(hits, t3))

# Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`.
def xao_collect_matches_indexed(law_idx, eg, shadow):
    op_rules = al_at(law_idx, 1)
    lit_rules = al_at(law_idx, 2)
    empty_env = al_at(law_idx, 5)
    rlists0 = (None if (lit_rules is None) else [lit_rules])
    rlists = xao_collect_active_dr_lists(map_keys(xao_eg_opnids(eg)), op_rules, shadow, rlists0)
    if (rlists is None):
        return None
    elif (tail(rlists) is None):
        return xao_match_active_drs(head(rlists), empty_env, eg, shadow, None, None, None)
    else:
        merged = xao_merge_dr_lists(tail(rlists), head(rlists))
        return xao_match_active_drs(merged, empty_env, eg, shadow, None, None, None)

# Concretize matched env vars -> smallest AST-size nid in each e-class
def xao_nd_size_eval(nd):
    sz = xao_nd_size(nd)
    if (sz >= 0):
        return sz
    else:
        return xao_ast_size(xao_nd_expr(nd))

# Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID).
def xao_scan_min_nid(nids: XaoIntList, bnid: int, bsz: int, rawtbl: XaoRawTable) -> int:
    if (nids is None):
        return bnid
    else:
        n = head(nids)
        sz = xao_nd_size_eval(rawtbl.get(n))
        if ((sz < bsz) or (al_num_eq(sz, bsz) and (n < bnid))):
            return xao_scan_min_nid(tail(nids), n, sz, rawtbl)
        else:
            return xao_scan_min_nid(tail(nids), bnid, bsz, rawtbl)

# Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation.
def xao_pick_min_nid(cid: int, eg: list[Any]) -> int:
    rcid = xao_find(cid, xao_eg_uf(eg))
    nids = al_map_get_or(xao_eg_classes(eg), rcid, None)
    if (nids is None):
        return rcid
    elif (tail(nids) is None):
        return head(nids)
    else:
        rawtbl = xao_eg_raw(eg)
        n0 = head(nids)
        return xao_scan_min_nid(tail(nids), n0, xao_nd_size_eval(rawtbl.get(n0)), rawtbl)

# Map every matched pattern variable from its e-class ID to a minimal concrete node ID.
def xao_concretize_env_loop(keys: XaoSymList, env: XaoSymIntMap, eg: list[Any], acc: XaoUniqSymIntMap) -> XaoUniqSymIntMap:
    if (keys is None):
        return acc
    else:
        v = head(keys)
        cid = env.get(v)
        nid = xao_pick_min_nid(cid, eg)
        return xao_concretize_env_loop(tail(keys), env, eg, map_put(acc, v, nid))

# Verify cached purity of all concretized pattern variables required pure by a rewrite rule under `tctx`.
def xao_check_cenv_pure_ctx(pvars: XaoSymList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, impure_fns, tctx) -> bool:
    if (pvars is None):
        return True
    else:
        v = head(pvars)
        nid = al_map_get_or(cenv, v, -1)
        if (nid < 0):
            return None
        else:
            nd = rawtbl.get(nid)
            p = xao_nd_pure(nd)
            if al_eq(p, True):
                return xao_check_cenv_pure_ctx(tail(pvars), cenv, rawtbl, shadow, impure_fns, tctx)
            elif ((p is None) and (tctx is None)):
                return None
            elif al_truthy(xao_pure_expr_sh_ctx_p(xao_nd_expr(nd), shadow, impure_fns, tctx)):
                return xao_check_cenv_pure_ctx(tail(pvars), cenv, rawtbl, shadow, impure_fns, tctx)
            else:
                return None

# Verify cached purity of all concretized pattern variables required pure by a rewrite rule.
def xao_check_cenv_pure(pvars: XaoSymList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, impure_fns) -> bool:
    return xao_check_cenv_pure_ctx(pvars, cenv, rawtbl, shadow, impure_fns, None)

# Verify type and totality guards on the concrete expressions chosen for a matched rewrite under `tctx`.
def xao_check_cenv_reqs_ctx(reqs: XaoReqList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap, tctx) -> bool:
    if (reqs is None):
        return True
    else:
        rq = head(reqs)
        v = head(rq)
        kind = tail(rq)
        nid = al_map_get_or(cenv, v, -1)
        if (nid < 0):
            return None
        else:
            nd = rawtbl.get(nid)
            if (nd is None):
                return None
            elif al_truthy(xao_expr_satisfies_req_ctx_p(xao_nd_expr(nd), kind, shadow, int_vars, tctx)):
                return xao_check_cenv_reqs_ctx(tail(reqs), cenv, rawtbl, shadow, int_vars, tctx)
            else:
                return None

# Verify type and totality guards on the concrete expressions chosen for a matched rewrite.
def xao_check_cenv_reqs(reqs: XaoReqList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap) -> bool:
    return xao_check_cenv_reqs_ctx(reqs, cenv, rawtbl, shadow, int_vars, None)

# Concrete expression of every bound law variable of a concretized e-match.
def xao_cenv_exprs(ks, cenv: XaoSymIntMap, rawtbl: XaoRawTable, acc):
    if (ks is None):
        return acc
    else:
        nd = rawtbl.get(cenv.get(head(ks)))
        return xao_cenv_exprs(tail(ks), cenv, rawtbl, (acc if (nd is None) else map_put(acc, head(ks), xao_nd_expr(nd))))

# Return true if any concretized e-match variable maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
def xao_cenv_has_non_int_ctx_p(ks, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap, tctx) -> bool:
    if (ks is None):
        return None
    else:
        nd = rawtbl.get(cenv.get(head(ks)))
        if ((not (nd is None)) and
            al_truthy(xao_expr_may_be_non_int_ctx_p(xao_nd_expr(nd), shadow, int_vars, tctx))):
            return True
        else:
            return xao_cenv_has_non_int_ctx_p(tail(ks), cenv, rawtbl, shadow, int_vars, tctx)

# Return true if any concretized e-match variable maps to a potentially non-i64 expression under `shadow` and `int-vars`.
def xao_cenv_has_non_int_p(ks, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap) -> bool:
    return xao_cenv_has_non_int_ctx_p(ks, cenv, rawtbl, shadow, int_vars, None)

# E-graph form of xao-law-type-ok-k-ctx-p on the match's concrete expressions under `tctx`.
def xao_match_type_ok_ctx_p(rname, repl, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap, k, tctx) -> bool:
    if (al_truthy(xao_i64_law_p(rname)) and
        al_truthy(xao_cenv_has_non_int_ctx_p(map_keys(cenv), cenv, rawtbl, shadow, int_vars, tctx))):
        return None
    elif (al_truthy(xao_type_narrowing_law_p(rname)) and (k is None)):
        return None
    elif (al_truthy(xao_type_narrowing_law_p(rname)) or
        al_eq(rname, sym("if-true")) or
        al_eq(rname, sym("if-false"))):
        xenv = xao_cenv_exprs(map_keys(cenv), cenv, rawtbl, {})
        res = xao_subst_sexp(repl, xenv)
        return (
            xao_law_type_ok_k_ctx_p(rname, xenv, tail(res), shadow, int_vars, k, tctx)
            if al_truthy(head(res))
            else None
        )
    else:
        return True

# E-graph form of xao-law-type-ok-k-p without extra effect/alias context.
def xao_match_type_ok_p(rname, repl, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, int_vars: XaoSymAnyMap, k) -> bool:
    return xao_match_type_ok_ctx_p(rname, repl, cenv, rawtbl, shadow, int_vars, k, None)

# Recursively intern substituted argument patterns into the e-graph.
def xao_intern_subst_list(pats: list[Any], cenv: XaoSymIntMap, eg: list[Any], impure_fns, shadow: XaoShadowSet, acc: XaoIntList) -> tuple[XaoIntList, list[Any]]:
    if (pats is None):
        return (reverse(acc), eg)
    else:
        cid, eg1 = xao_intern_subst(head(pats), cenv, eg, impure_fns, shadow)
        return xao_intern_subst_list(tail(pats), cenv, eg1, impure_fns, shadow, cons(cid, acc))

# Instantiate and intern a compiled pattern under a concrete node-ID substitution.
def xao_intern_subst(pat, cenv: XaoSymIntMap, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[int, list[Any]]:
    tag = head(pat)
    if al_eq(tag, sym("pvar")):
        return (cenv.get(tail(pat)), eg)
    elif al_eq(tag, sym("plit")):
        return xao_intern_raw(cons(sym("leaf"), tail(pat)), eg, impure_fns, shadow)
    elif al_eq(tag, sym("papp")):
        cids, eg1 = xao_intern_subst_list(nth(2, pat), cenv, eg, impure_fns, shadow, None)
        return xao_intern_raw([sym("app"), nth(1, pat), cids], eg1, impure_fns, shadow)
    else:
        return (0, eg)

# Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties.
def xao_mark_reduced(nid: int, eg: list[Any]) -> list[Any]:
    nd = xao_eg_raw(eg).get(nid)
    cn = xao_canon_enode(xao_nd_enode(nd), xao_eg_uf(eg))
    target = al_map_get_or(xao_eg_hcons(eg), cn, nid)
    return [
        xao_eg_next(eg),
        xao_eg_uf(eg),
        xao_eg_raw(eg),
        xao_eg_hcons(eg),
        xao_eg_classes(eg),
        xao_eg_pedges(eg),
        map_put(xao_eg_reduced(eg), target, True),
        xao_eg_opnids(eg)
    ]

# Guard-check, concretize, intern, and union one e-match under the node cap and effect/alias context `tctx`.
def xao_apply_one_match_ctx(m, node_cap, eg, impure_fns, shadow, int_vars, rctx, tctx):
    hardcap = al_wrap((node_cap * 4))
    if ((node_cap <= 0) or (xao_eg_next(eg) >= hardcap)):
        return (None, eg)
    else:
        cid = xao_find(al_at(m, 0), xao_eg_uf(eg))
        env = al_at(m, 1)
        pat = al_at(m, 2)
        repl = al_at(m, 3)
        rname = al_at(m, 4)
        dir = al_at(m, 5)
        is_bidi = al_at(m, 6)
        pvars = al_at(m, 7)
        reqs = al_at(m, 8)
        rcid = xao_rhs_resolve(repl, env, eg)
        if ((not (rcid is None)) and al_num_eq(rcid, cid)):
            return (None, eg)
        elif ((rcid is None) and (al_len(xao_eg_hcons(eg)) >= node_cap)):
            return (None, eg)
        else:
            cenv = xao_concretize_env_loop(map_keys(env), env, eg, {})
            if (not (al_truthy(xao_check_cenv_pure_ctx(pvars, cenv, xao_eg_raw(eg), shadow, impure_fns, tctx)) and
                al_truthy(xao_check_cenv_reqs_ctx(reqs, cenv, xao_eg_raw(eg), shadow, int_vars, tctx)) and
                al_truthy(xao_match_type_ok_ctx_p(rname, repl, cenv, xao_eg_raw(eg), shadow, int_vars, (
                    tail(rctx)
                    if ((not (rctx is None)) and al_num_eq(cid, xao_find(head(rctx), xao_eg_uf(eg))))
                    else None
                ), tctx)))):
                return (None, eg)
            else:
                nidl, eg1 = xao_intern_subst(pat, cenv, eg, impure_fns, shadow)
                nidr, eg2 = xao_intern_subst(repl, cenv, eg1, impure_fns, shadow)
                eg3 = (eg2 if al_truthy(is_bidi) else xao_mark_reduced(nidl, eg2))
                rl = xao_find(nidl, xao_eg_uf(eg3))
                rr = xao_find(nidr, xao_eg_uf(eg3))
                if al_num_eq(rl, rr):
                    return (None, eg3)
                else:
                    edge = [nidl, nidr, sym("rule"), rname, dir]
                    return (True, xao_union_roots(rl, rr, edge, eg3))

# Guard-check, concretize, intern, and union one e-match without extra effect/alias context.
def xao_apply_one_match(m, node_cap, eg, impure_fns, shadow, int_vars, rctx):
    return xao_apply_one_match_ctx(m, node_cap, eg, impure_fns, shadow, int_vars, rctx, None)

# Apply a batch of tiered e-matches to the e-graph under `tctx` and report whether any union occurred.
def xao_apply_matches_loop_ctx(matches, node_cap, eg, impure_fns, shadow, int_vars, rctx, tctx, chg):
    if (matches is None):
        return (chg, eg)
    else:
        schg, eg1 = xao_apply_one_match_ctx(head(matches), node_cap, eg, impure_fns, shadow, int_vars, rctx, tctx)
        return xao_apply_matches_loop_ctx(tail(matches), node_cap, eg1, impure_fns, shadow, int_vars, rctx, tctx, (chg if al_truthy(chg) else schg))

# Apply a batch of tiered e-matches to the e-graph and report whether any union occurred.
def xao_apply_matches_loop(matches, node_cap, eg, impure_fns, shadow, int_vars, rctx, chg):
    return xao_apply_matches_loop_ctx(matches, node_cap, eg, impure_fns, shadow, int_vars, rctx, None, chg)

# Safe constant folding pass inside e-graph saturation
# Find an exact integer literal leaf node inside an e-class for constant folding.
def xao_find_num_nid(nids: XaoIntList, rawtbl: XaoRawTable):
    if (nids is None):
        return None
    else:
        nid = head(nids)
        enode = xao_nd_enode(rawtbl.get(nid))
        if (al_eq(head(enode), sym("leaf")) and al_truthy(xao_int_lit_p(tail(enode)))):
            return nid
        else:
            return xao_find_num_nid(tail(nids), rawtbl)

# Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals.
def xao_try_fold_nid(op: str, nid: int, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[bool, list[Any]]:
    return xao_try_fold_nid_g(op, nid, node_cap, eg, impure_fns, shadow, None)

# Constant-fold one e-node; gen selects the generic + - * evaluator (root exception only) over the fixnum one.
def xao_try_fold_nid_g(op: str, nid: int, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet, gen) -> tuple[bool, list[Any]]:
    if ((node_cap <= 0) or (op in shadow) or (xao_eg_next(eg) >= al_wrap((node_cap * 4)))):
        return (None, eg)
    else:
        enode = xao_nd_enode(xao_eg_raw(eg).get(nid))
        args = nth(2, enode)
        if (not al_truthy(xao_list_len_eq(args, 2))):
            return (None, eg)
        else:
            uf = xao_eg_uf(eg)
            cls = xao_eg_classes(eg)
            rawtbl = xao_eg_raw(eg)
            c1 = xao_find(nth(0, args), uf)
            c2 = xao_find(nth(1, args), uf)
            n1 = xao_find_num_nid(al_map_get_or(cls, c1, None), rawtbl)
            n2 = xao_find_num_nid(al_map_get_or(cls, c2, None), rawtbl)
            if ((n1 is None) or (n2 is None)):
                return (None, eg)
            else:
                v1 = xao_nd_expr(rawtbl.get(n1))
                v2 = xao_nd_expr(rawtbl.get(n2))
                ev = (xao_eval_generic_fold(op, v1, v2) if al_truthy(gen) else xao_eval_const_fold(op, v1, v2))
                if (head(ev) is None):
                    return (None, eg)
                else:
                    res = tail(ev)
                    rcid = xao_find(nid, uf)
                    hit = al_map_get_or(xao_eg_hcons(eg), cons(sym("leaf"), res), -1)
                    if ((hit >= 0) and al_num_eq(xao_find(hit, uf), rcid)):
                        return (None, eg)
                    elif ((hit < 0) and (al_len(xao_eg_hcons(eg)) >= node_cap)):
                        return (None, eg)
                    else:
                        nidl, eg1 = xao_intern_raw([sym("app"), op, [n1, n2]], eg, impure_fns, shadow)
                        nidr, eg2 = xao_intern_raw(cons(sym("leaf"), res), eg1, impure_fns, shadow)
                        eg3 = xao_mark_reduced(nidl, eg2)
                        rl = xao_find(nidl, xao_eg_uf(eg3))
                        rr = xao_find(nidr, xao_eg_uf(eg3))
                        if al_num_eq(rl, rr):
                            return (None, eg3)
                        else:
                            edge = [nidl, nidr, sym("const-fold"), sym("const-fold"), sym("fwd")]
                            return (True, xao_union_roots(rl, rr, edge, eg3))

# Attempt constant folding across all e-nodes indexed under one arithmetic operator.
def xao_fold_op_nids(op: str, nids: XaoIntList, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet, chg: bool) -> tuple[bool, list[Any]]:
    if (nids is None):
        return (chg, eg)
    else:
        schg, eg1 = xao_try_fold_nid(op, head(nids), node_cap, eg, impure_fns, shadow)
        return xao_fold_op_nids(op, tail(nids), node_cap, eg1, impure_fns, shadow, (chg if al_truthy(chg) else schg))

# Run constant folding across all foldable unshadowed arithmetic operators.
def xao_const_fold_ops_loop(ops: XaoSymList, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet, chg: bool) -> tuple[bool, list[Any]]:
    if (ops is None):
        return (chg, eg)
    else:
        op = head(ops)
        nids = (None if (op in shadow) else al_map_get_or(xao_eg_opnids(eg), op, None))
        if (nids is None):
            return xao_const_fold_ops_loop(tail(ops), node_cap, eg, impure_fns, shadow, chg)
        else:
            schg, eg1 = xao_fold_op_nids(op, nids, node_cap, eg, impure_fns, shadow, None)
            return xao_const_fold_ops_loop(tail(ops), node_cap, eg1, impure_fns, shadow, (chg if al_truthy(chg) else schg))

# Execute one saturation constant-folding pass over the fixnum ops fx+, fx- and fx* (see xao-const-fold-op-p).
def xao_const_fold_pass(node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[bool, list[Any]]:
    return xao_const_fold_ops_loop([sym("fx+"), sym("fx-"), sym("fx*")], node_cap, eg, impure_fns, shadow, None)

# Generic + - * folding restricted to the root e-class of a def body root whose declared return class is i64.
def xao_root_fold_pass(rctx, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[bool, list[Any]]:
    if ((rctx is None) or (not al_eq(tail(rctx), sym("i64")))):
        return (None, eg)
    else:
        return xao_root_fold_ops([sym("+"), sym("-"), sym("*")], head(rctx), node_cap, eg, impure_fns, shadow, None)

# Fold the root-class nodes of each unshadowed generic op in turn.
def xao_root_fold_ops(ops, root_nid: int, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet, chg: bool) -> tuple[bool, list[Any]]:
    if (ops is None):
        return (chg, eg)
    else:
        nids = (None if (head(ops) in shadow) else al_map_get_or(xao_eg_opnids(eg), head(ops), None))
        schg, eg1 = xao_root_fold_nids(head(ops), nids, root_nid, node_cap, eg, impure_fns, shadow, None)
        return xao_root_fold_ops(tail(ops), root_nid, node_cap, eg1, impure_fns, shadow, (chg if al_truthy(chg) else schg))

# Fold only those nodes of one generic op that sit in the root e-class.
def xao_root_fold_nids(op: str, nids: XaoIntList, root_nid: int, node_cap: int, eg: list[Any], impure_fns, shadow: XaoShadowSet, chg: bool) -> tuple[bool, list[Any]]:
    if (nids is None):
        return (chg, eg)
    elif al_num_eq(xao_find(head(nids), xao_eg_uf(eg)), xao_find(root_nid, xao_eg_uf(eg))):
        schg, eg1 = xao_try_fold_nid_g(op, head(nids), node_cap, eg, impure_fns, shadow, True)
        return xao_root_fold_nids(op, tail(nids), root_nid, node_cap, eg1, impure_fns, shadow, (chg if al_truthy(chg) else schg))
    else:
        return xao_root_fold_nids(op, tail(nids), root_nid, node_cap, eg, impure_fns, shadow, chg)

# Check if an e-class already contains an unreduced leaf node (minimum possible cost).
def xao_root_const_opt_loop(nids: XaoIntList, rawtbl: XaoRawTable, red: XaoIntSet) -> bool:
    if (nids is None):
        return None
    else:
        nid = head(nids)
        enode = xao_nd_enode(rawtbl.get(nid))
        if (al_eq(head(enode), sym("leaf")) and (not (nid in red))):
            return True
        else:
            return xao_root_const_opt_loop(tail(nids), rawtbl, red)

# Short-circuit saturation early once the root e-class contains an irreducible leaf.
def xao_root_optimal_p(root_nid: int, eg: list[Any]) -> bool:
    rcid = xao_find(root_nid, xao_eg_uf(eg))
    nids = al_map_get_or(xao_eg_classes(eg), rcid, None)
    return xao_root_const_opt_loop(nids, xao_eg_raw(eg), xao_eg_reduced(eg))

# Drive equality saturation under effect/alias context `tctx` until fixed point, leaf optimality, or cap.
def xao_sat_loop_ctx(eg, root_nid, law_idx, iter, max_iters, node_cap, impure_fns, shadow, int_vars, rctx, tctx):
    if ((max_iters <= 0) or (node_cap <= 0) or (iter >= max_iters)):
        return (iter, eg)
    elif al_truthy(xao_root_optimal_p(root_nid, eg)):
        return (iter, eg)
    else:
        matches = xao_collect_matches_indexed(law_idx, eg, shadow)
        fchg0, eg0 = xao_const_fold_pass(node_cap, eg, impure_fns, shadow)
        gchg, eg1 = xao_root_fold_pass(rctx, node_cap, eg0, impure_fns, shadow)
        mchg, eg2 = xao_apply_matches_loop_ctx(matches, node_cap, eg1, impure_fns, shadow, int_vars, rctx, tctx, None)
        if (not (al_truthy(fchg0) or al_truthy(gchg) or al_truthy(mchg))):
            return (iter, eg2)
        else:
            eg3 = xao_rebuild(eg2)
            return xao_sat_loop_ctx(eg3, root_nid, law_idx, al_wrap((iter + 1)), max_iters, node_cap, impure_fns, shadow, int_vars, rctx, tctx)

# Drive equality saturation without extra effect/alias context.
def xao_sat_loop(eg, root_nid, law_idx, iter, max_iters, node_cap, impure_fns, shadow, int_vars, rctx):
    return xao_sat_loop_ctx(eg, root_nid, law_idx, iter, max_iters, node_cap, impure_fns, shadow, int_vars, rctx, None)

# Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
#   leaf/constants: 10 (1)
#   fxshl/fxshr:    10 (1)
#   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
#   general calls:  30 (3)
#   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
def xao_op_cost(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("fxshl")):
        return 10
    elif al_equal(__xar_case_k, sym("fxshr")):
        return 10
    elif al_equal(__xar_case_k, sym("+")):
        return 20
    elif al_equal(__xar_case_k, sym("-")):
        return 20
    elif al_equal(__xar_case_k, sym("fx+")):
        return 20
    elif al_equal(__xar_case_k, sym("fx-")):
        return 20
    elif al_equal(__xar_case_k, sym("fxand")):
        return 20
    elif al_equal(__xar_case_k, sym("fxor")):
        return 20
    elif al_equal(__xar_case_k, sym("fxxor")):
        return 20
    elif al_equal(__xar_case_k, sym("not")):
        return 20
    elif al_equal(__xar_case_k, sym("car")):
        return 20
    elif al_equal(__xar_case_k, sym("cdr")):
        return 20
    elif al_equal(__xar_case_k, sym("fx*")):
        return 40
    elif al_equal(__xar_case_k, sym("*")):
        return 40
    elif al_equal(__xar_case_k, sym("/")):
        return 40
    elif al_equal(__xar_case_k, sym("mod")):
        return 40
    elif al_equal(__xar_case_k, sym("fx/")):
        return 40
    elif al_equal(__xar_case_k, sym("fxmod")):
        return 40
    elif al_equal(__xar_case_k, sym("reverse")):
        return 40
    elif al_equal(__xar_case_k, sym("append")):
        return 40
    else:
        return 30

# Relax in the original class/member order, indexing each class's cost and chosen node in two packed slots.
# !unique: costs: !i64-vec, -> !i64-vec
def xao_cost_relax_all(all_ckeys: XaoIntList, ckeys: XaoIntList, nids: XaoIntList, cid: int, cur_nid: int, cur_args: XaoIntList, cur_acc: int, cls: XaoClassMap, costs: list[int], uf: XaoIntMap, rawtbl: XaoRawTable, red: XaoIntSet, chg: bool, lim: int) -> list[int]:
    if (not (cur_args is None)):
        rc = xao_find(head(cur_args), uf)
        cost = al_at(costs, al_wrap((rc * 2)))
        sum_2 = al_wrap((cur_acc + cost))
        if ((cost < 0) or (sum_2 < 0)):
            return xao_cost_relax_all(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
        else:
            return xao_cost_relax_all(all_ckeys, ckeys, nids, cid, cur_nid, tail(cur_args), sum_2, cls, costs, uf, rawtbl, red, chg, lim)
    elif (cur_acc >= 0):
        slot = al_wrap((cid * 2))
        cur = al_at(costs, slot)
        best_slot = al_wrap((slot + 1))
        if ((cur < 0) or
            (cur_acc < cur) or
            (al_num_eq(cur_acc, cur) and (cur_nid < al_at(costs, best_slot)))):
            c1: list[int] = map_put(costs, slot, cur_acc)  # !unique
            return xao_cost_relax_all(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, map_put(c1, best_slot, cur_nid), uf, rawtbl, red, True, lim)
        else:
            return xao_cost_relax_all(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
    elif (not (nids is None)):
        nid = head(nids)
        enode = xao_nd_enode(rawtbl.get(nid))
        pen = (1 if (nid in red) else 0)
        if al_eq(head(enode), sym("leaf")):
            return xao_cost_relax_all(all_ckeys, ckeys, tail(nids), cid, nid, None, al_wrap((10 + pen)), cls, costs, uf, rawtbl, red, chg, lim)
        else:
            base = al_wrap((xao_op_cost(head(tail(enode))) + pen))
            return xao_cost_relax_all(all_ckeys, ckeys, tail(nids), cid, nid, head(tail(tail(enode))), base, cls, costs, uf, rawtbl, red, chg, lim)
    elif (not (ckeys is None)):
        ncid = head(ckeys)
        return xao_cost_relax_all(all_ckeys, tail(ckeys), cls.get(ncid), ncid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
    elif ((chg is None) or (lim <= 1)):
        return costs
    else:
        return xao_cost_relax_all(all_ckeys, all_ckeys, None, 0, 0, None, -1, cls, costs, uf, rawtbl, red, None, al_wrap((lim - 1)))

# Relax extraction costs for very large graphs without requiring one contiguous vector.
def xao_cost_relax_sparse(all_ckeys: XaoIntList, ckeys: XaoIntList, nids: XaoIntList, cid: int, cur_nid: int, cur_args: XaoIntList, cur_acc: int, cls: XaoClassMap, costs: XaoUniqSparseCosts, uf: XaoIntMap, rawtbl: XaoRawTable, red: XaoIntSet, chg: bool, lim: int) -> XaoUniqSparseCosts:
    if (not (cur_args is None)):
        rc = xao_find(head(cur_args), uf)
        entry = costs.get(rc)
        sum_2 = (-1 if (entry is None) else al_wrap((cur_acc + head(entry))))
        if (sum_2 < 0):
            return xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
        else:
            return xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, cur_nid, tail(cur_args), sum_2, cls, costs, uf, rawtbl, red, chg, lim)
    elif (cur_acc >= 0):
        cur = costs.get(cid)
        if ((cur is None) or
            (cur_acc < head(cur)) or
            (al_num_eq(cur_acc, head(cur)) and (cur_nid < tail(cur)))):
            return xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, map_put(costs, cid, cons(cur_acc, cur_nid)), uf, rawtbl, red, True, lim)
        else:
            return xao_cost_relax_sparse(all_ckeys, ckeys, nids, cid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
    elif (not (nids is None)):
        nid = head(nids)
        enode = xao_nd_enode(rawtbl.get(nid))
        pen = (1 if (nid in red) else 0)
        if al_eq(head(enode), sym("leaf")):
            return xao_cost_relax_sparse(all_ckeys, ckeys, tail(nids), cid, nid, None, al_wrap((10 + pen)), cls, costs, uf, rawtbl, red, chg, lim)
        else:
            base = al_wrap((xao_op_cost(head(tail(enode))) + pen))
            return xao_cost_relax_sparse(all_ckeys, ckeys, tail(nids), cid, nid, head(tail(tail(enode))), base, cls, costs, uf, rawtbl, red, chg, lim)
    elif (not (ckeys is None)):
        ncid = head(ckeys)
        return xao_cost_relax_sparse(all_ckeys, tail(ckeys), cls.get(ncid), ncid, 0, None, -1, cls, costs, uf, rawtbl, red, chg, lim)
    elif ((chg is None) or (lim <= 1)):
        return costs
    else:
        return xao_cost_relax_sparse(all_ckeys, all_ckeys, None, 0, 0, None, -1, cls, costs, uf, rawtbl, red, None, al_wrap((lim - 1)))

# Use two packed slots per node ID for ordinary graphs; keep a sparse fallback for large inputs.
def xao_compute_costs(eg: list[Any]) -> Any:
    cls = xao_eg_classes(eg)
    ckeys = map_keys(cls)
    lim = al_wrap((al_len(cls) + 2))
    n = xao_eg_next(eg)
    uf = xao_eg_uf(eg)
    raw = xao_eg_raw(eg)
    red = xao_eg_reduced(eg)
    if (n > 65536):
        return xao_cost_relax_sparse(ckeys, ckeys, None, 0, 0, None, -1, cls, {}, uf, raw, red, None, lim)
    else:
        costs: list[int] = ([-1] * (al_wrap((n * 2))))  # !unique
        return xao_cost_relax_all(ckeys, ckeys, None, 0, 0, None, -1, cls, costs, uf, raw, red, None, lim)

# Read the chosen node from either representation, or -1 when no candidate resolved.
def xao_cost_best_nid(costs, cid: int) -> int:
    if isinstance(costs, list):
        slot = al_wrap((al_wrap((cid * 2)) + 1))
        if (slot < al_len(costs)):
            return al_at(costs, slot)
        else:
            return -1
    else:
        entry = costs.get(cid)
        if (entry is None):
            return -1
        else:
            return tail(entry)

# Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
# Recursively extract optimal concrete child node IDs for an extracted operator application.
def xao_extract_args_loop(args: XaoIntList, costs: Any, eg: list[Any], vis: XaoIntSet, impure_fns, shadow: XaoShadowSet, acc: XaoIntList) -> tuple[XaoIntList, list[Any]]:
    if (args is None):
        return (reverse(acc), eg)
    else:
        bcid, eg1 = xao_extract_best(head(args), costs, eg, vis, impure_fns, shadow)
        return xao_extract_args_loop(tail(args), costs, eg1, vis, impure_fns, shadow, cons(bcid, acc))

# Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation.
def xao_extract_best(cid: int, costs: Any, eg: list[Any], vis: XaoIntSet, impure_fns, shadow: XaoShadowSet) -> tuple[int, list[Any]]:
    rcid = xao_find(cid, xao_eg_uf(eg))
    bnid = xao_cost_best_nid(costs, rcid)
    if ((bnid < 0) or (rcid in vis)):
        return (xao_pick_min_nid(rcid, eg), eg)
    else:
        nd = xao_eg_raw(eg).get(bnid)
        if (nd is None):
            return (xao_pick_min_nid(rcid, eg), eg)
        else:
            enode = xao_nd_enode(nd)
            if al_eq(head(enode), sym("leaf")):
                return (bnid, eg)
            else:
                vis2 = map_put(vis, rcid, True)
                bcids, eg1 = xao_extract_args_loop(nth(2, enode), costs, eg, vis2, impure_fns, shadow, None)
                return xao_intern_raw([sym("app"), nth(1, enode), bcids], eg1, impure_fns, shadow)

# Spanning-forest proof explanation (HAMT adjacency + BFS + general N-ary congruence lifting)
# Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
def xao_flip_dir(dir: str) -> str:
    if al_eq(dir, sym("fwd")):
        return sym("bwd")
    else:
        return sym("fwd")

# Add a directed edge entry to the proof-graph adjacency map.
def xao_add_adj(u: int, v: int, fwd_p: bool, edge: list[Any], adj: XaoAdjMap) -> XaoAdjMap:
    old = al_map_get_or(adj, u, None)
    return map_put(adj, u, cons([v, fwd_p, edge], old))

# Linear-map variant adding a directed edge entry while constructing the proof-graph adjacency table.
def xao_add_adj_lin(u: int, v: int, fwd_p: bool, edge: list[Any], adj: XaoUniqAdjMap) -> XaoUniqAdjMap:
    old = al_map_get_or(adj, u, None)
    return map_put(adj, u, cons([v, fwd_p, edge], old))

# Build an undirected adjacency HAMT from all recorded rule, const-fold, and congruence proof edges.
def xao_build_adj_loop(pf: list[list[Any]], adj: XaoUniqAdjMap) -> XaoUniqAdjMap:
    if (pf is None):
        return adj
    else:
        edge = head(pf)
        u = al_at(edge, 0)
        v = al_at(edge, 1)
        adj1: XaoUniqAdjMap = xao_add_adj_lin(u, v, True, edge, adj)
        adj2: XaoUniqAdjMap = xao_add_adj_lin(v, u, None, edge, adj1)
        return xao_build_adj_loop(tail(pf), adj2)

# Reconstruct the shortest proof-edge path from BFS parent pointers.
def xao_trace_bfs(node: int, par: XaoBfsParMap, acc: list[tuple[bool, list[Any]]]) -> list[tuple[bool, list[Any]]]:
    hit = par.get(node)
    if (hit is None):
        return acc
    else:
        return xao_trace_bfs(head(hit), par, cons(tail(hit), acc))

# Two-stack BFS loop over the e-graph proof adjacency graph to find a shortest rewrite witness path from source to extracted e-node.
def xao_bfs_step(nbrs: list[list[Any]], cur: int, qfront: XaoIntList, qback: XaoIntList, dst: int, adj: XaoAdjMap, vis: XaoUniqIntSet, par: XaoUniqBfsParMap) -> list[tuple[bool, list[Any]]]:
    if (not (nbrs is None)):
        rec = head(nbrs)
        nb = al_at(rec, 0)
        if (nb in vis):
            return xao_bfs_step(tail(nbrs), cur, qfront, qback, dst, adj, vis, par)
        else:
            nvis: XaoUniqIntSet = map_put(vis, nb, True)
            steprec = cons(cur, cons(al_at(rec, 1), al_at(rec, 2)))
            npar: XaoUniqBfsParMap = map_put(par, nb, steprec)
            if al_num_eq(nb, dst):
                return xao_trace_bfs(dst, npar, None)
            else:
                return xao_bfs_step(tail(nbrs), cur, qfront, cons(nb, qback), dst, adj, nvis, npar)
    elif (not (qfront is None)):
        ncur = head(qfront)
        return xao_bfs_step(al_map_get_or(adj, ncur, None), ncur, tail(qfront), qback, dst, adj, vis, par)
    elif (not (qback is None)):
        nf = reverse(qback)
        return xao_bfs_step(al_map_get_or(adj, head(nf), None), head(nf), tail(nf), None, dst, adj, vis, par)
    else:
        return None

# Find a shortest sequence of proof edges connecting two node IDs in the proof forest.
def xao_bfs_path(src: int, dst: int, adj: XaoAdjMap) -> list[tuple[bool, list[Any]]]:
    if al_num_eq(src, dst):
        return None
    else:
        v0: XaoUniqIntSet = map_put({}, src, True)
        return xao_bfs_step(al_map_get_or(adj, src, None), src, None, None, dst, adj, v0, {})

# Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting.
def xao_exprs_of_nids(nids, rawtbl, acc):
    if (nids is None):
        return reverse(acc)
    else:
        return xao_exprs_of_nids(tail(nids), rawtbl, cons(xao_nd_expr(rawtbl.get(head(nids))), acc))

# Lift sub-expression rewrite steps into an enclosing N-ary operator application context.
def xao_lift_arg_steps(op, rev_prefix, suffix, steps, acc):
    if (steps is None):
        return reverse(acc)
    else:
        st = head(steps)
        sfrom = nth(0, st)
        sto = nth(1, st)
        srule = nth(2, st)
        sdir = nth(3, st)
        nfrom = cons(op, xao_rev_append(rev_prefix, cons(sfrom, suffix)))
        nto = cons(op, xao_rev_append(rev_prefix, cons(sto, suffix)))
        return xao_lift_arg_steps(op, rev_prefix, suffix, tail(steps), cons([nfrom, nto, srule, sdir], acc))

# Lift only changed arguments, carrying a reversed output list so each lifted step is appended once.
def xao_expand_cong_args(op, a_rem, b_rem, rev_prefix, adj, rawtbl, depth, rev_steps):
    if ((a_rem is None) or (b_rem is None)):
        return reverse(rev_steps)
    else:
        ai = head(a_rem)
        bi = head(b_rem)
        tail_a = tail(a_rem)
        tail_b = tail(b_rem)
        sub = xao_explain_nodes(ai, bi, adj, rawtbl, al_wrap((depth - 1)))
        next = (
            rev_steps
            if (sub is None)
            else xao_rev_append(xao_lift_arg_steps(op, rev_prefix, xao_exprs_of_nids(tail_a, rawtbl, None), sub, None), rev_steps)
        )
        bexpr = xao_nd_expr(rawtbl.get(bi))
        return xao_expand_cong_args(op, tail_a, tail_b, cons(bexpr, rev_prefix), adj, rawtbl, depth, next)

# Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion).
def xao_expand_one_edge(fwd_p, edge, adj, rawtbl, depth):
    kind = al_at(edge, 2)
    u = al_at(edge, 0)
    v = al_at(edge, 1)
    if (al_eq(kind, sym("rule")) or al_eq(kind, sym("const-fold"))):
        src = (u if al_truthy(fwd_p) else v)
        dst = (v if al_truthy(fwd_p) else u)
        rname = al_at(edge, 3)
        dir = (al_at(edge, 4) if al_truthy(fwd_p) else xao_flip_dir(al_at(edge, 4)))
        tu = xao_nd_expr(rawtbl.get(src))
        tv = xao_nd_expr(rawtbl.get(dst))
        if al_equal(tu, tv):
            return None
        else:
            return [[tu, tv, rname, dir]]
    else:
        n1 = (u if al_truthy(fwd_p) else v)
        n2 = (v if al_truthy(fwd_p) else u)
        e1 = xao_nd_enode(rawtbl.get(n1))
        e2 = xao_nd_enode(rawtbl.get(n2))
        if (al_eq(head(e1), sym("app")) and al_eq(head(e2), sym("app"))):
            return xao_expand_cong_args(nth(1, e1), nth(2, e1), nth(2, e2), None, adj, rawtbl, depth, None)
        else:
            return None

# Flatten proof edges in order without re-copying the accumulated prefix on each edge.
def xao_expand_path(path, adj, rawtbl, depth, rev_steps):
    if (path is None):
        return reverse(rev_steps)
    else:
        rec = head(path)
        sub = xao_expand_one_edge(head(rec), tail(rec), adj, rawtbl, depth)
        return xao_expand_path(tail(path), adj, rawtbl, depth, xao_rev_append(sub, rev_steps))

# Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap.
def xao_explain_nodes(u, v, adj, rawtbl, depth):
    if (al_num_eq(u, v) or (depth <= 0)):
        return None
    else:
        tu = xao_nd_expr(rawtbl.get(u))
        tv = xao_nd_expr(rawtbl.get(v))
        if al_equal(tu, tv):
            return None
        else:
            path = xao_bfs_path(u, v, adj)
            return xao_expand_path(path, adj, rawtbl, depth, None)

# Locate a later proof step returning to an already-seen expression so redundant cycles can be cut.
def xao_find_loop_tail(target, steps):
    if (steps is None):
        return None
    elif al_equal(nth(1, head(steps)), target):
        return cons(True, tail(steps))
    else:
        return xao_find_loop_tail(target, tail(steps))

# Excise redundant rewrite loops from a generated proof step chain.
def xao_prune_steps(steps, acc):
    if (steps is None):
        return reverse(acc)
    else:
        st = head(steps)
        loop = xao_find_loop_tail(nth(0, st), steps)
        if (not (loop is None)):
            return xao_prune_steps(tail(loop), acc)
        else:
            return xao_prune_steps(tail(steps), cons(st, acc))

# Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes.
def xao_explain(src, dst, eg):
    adj = xao_build_adj_loop(xao_eg_pedges(eg), {})
    rawsteps = xao_explain_nodes(src, dst, adj, xao_eg_raw(eg), 64)
    return xao_prune_steps(rawsteps, None)

# Drop laws referencing any lexically shadowed symbol before proof verification.
def xao_filter_unshadowed_laws_loop(laws, shadow, acc):
    if (laws is None):
        return reverse(acc)
    else:
        law = head(laws)
        if (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(law), shadow)) or
            al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(law), shadow))):
            return xao_filter_unshadowed_laws_loop(tail(laws), shadow, acc)
        else:
            return xao_filter_unshadowed_laws_loop(tail(laws), shadow, cons(law, acc))

# Filter the law list to only unshadowed laws, short-circuiting when the shadow map is empty.
def xao_filter_unshadowed_laws(laws, shadow):
    if ((shadow is None) or al_num_eq(al_len(shadow), 0)):
        return laws
    else:
        return xao_filter_unshadowed_laws_loop(laws, shadow, None)

# Iterative pre-scan checking whether an expression calls any unshadowed law-indexed or constant-foldable operator so irrelevant expressions bypass e-graph building.
def xao_expr_has_relevant_op_loop(stk, rel_ops, shadow):
    if (stk is None):
        return None
    else:
        cur = head(stk)
        rem = tail(stk)
        if ((not pairp(cur)) or
            (not symbolp(head(cur))) or
            (not al_truthy(xao_proper_list_p(cur))) or
            al_truthy(xao_special_opaque_head_p(head(cur))) or
            (head(cur) in shadow)):
            return xao_expr_has_relevant_op_loop(rem, rel_ops, shadow)
        elif (head(cur) in rel_ops):
            return True
        else:
            return xao_expr_has_relevant_op_loop(xao_rev_append(tail(cur), rem), rel_ops, shadow)

# Root-to-lambda operator paths in pre-order (quoted data skipped), one reversed head list per literal lambda.
def xao_lambda_paths_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        it = head(stk)
        e = head(it)
        path = tail(it)
        rem = tail(stk)
        if ((not pairp(e)) or al_truthy(xao_fl_form_p(e))):
            return xao_lambda_paths_loop(rem, acc)
        elif (al_eq(head(e), sym("quote")) or al_eq(head(e), sym("quasiquote"))):
            return xao_lambda_paths_loop(rem, acc)
        else:
            p2 = cons((head(e) if symbolp(head(e)) else sym("xao-call")), path)
            return xao_lambda_paths_loop(xao_push_path_items(e, p2, rem), (cons(path, acc) if al_eq(head(e), sym("lambda")) else acc))

# Push every element of a (possibly dotted) list with the same parent path onto the lambda-path worklist.
def xao_push_path_items(xs, path, stk):
    if pairp(xs):
        return xao_push_path_items(tail(xs), path, cons(cons(head(xs), path), stk))
    elif (xs is None):
        return stk
    else:
        return cons(cons(xs, path), stk)

# A rewrite must not move, duplicate, drop or create a literal `(lambda ...)`: the compiler checks literal lambdas
# statically in call heads, typed bindings and fn-typed arguments (and xa-try exempts them), so that can change compilation.
def xao_lambda_moved_p(expr, cand) -> bool:
    return al_bool((not al_equal(xao_lambda_paths_loop([cons(expr, None)], None), xao_lambda_paths_loop([cons(cand, None)], None))))

# Heads whose slot 0 the compiler reads as a constructor tag: a quoted '__pvec / '__struct_* symbol or an ADT tag
# number there makes the call a pvec, struct or data value statically.
def xao_vec_like_head_p(h) -> bool:
    return (
        al_eq(h, sym("vec")) or
        (al_eq(h, sym("__xa_raw_f64_struct")) or al_eq(h, sym("__xa_raw_i64_struct")))
    )

# Literal that may act as a constructor tag (number, string, float or quoted form); variables and calls never do.
def xao_tag_lit_p(x) -> bool:
    if pairp(x):
        return (True if al_eq(head(x), sym("quote")) else xao_fl_form_p(x))
    else:
        return al_bool((not symbolp(x)))

# Printed keys of the literal slot-0 tags of every vec-like call (quoted data skipped), one per call.
def xao_vec_tags_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if ((not pairp(e)) or al_truthy(xao_fl_form_p(e))):
            return xao_vec_tags_loop(rem, acc)
        elif (al_eq(head(e), sym("quote")) or al_eq(head(e), sym("quasiquote"))):
            return xao_vec_tags_loop(rem, acc)
        else:
            return xao_vec_tags_loop(xao_push_vec_or_pair(e, rem), (
                cons(format_sexp(head(tail(e))), acc)
                if (al_truthy(xao_vec_like_head_p(head(e))) and
                    pairp(tail(e)) and
                    al_truthy(xao_tag_lit_p(head(tail(e)))))
                else acc
            ))

# Count how many times each key occurs in a list of strings.
def xao_count_keys(ks, m: dict[str, int]):
    if (ks is None):
        return m
    else:
        return xao_count_keys(tail(ks), map_put(m, head(ks), al_wrap((al_map_get_or(m, head(ks), 0) + 1))))

# True when a rewrite puts a literal into the tag slot of more vec-like calls than before (F1: a folded '__pvec,
# '__struct_* or ADT number would retype a plain (vec ...) and can break compilation).
def xao_vec_tag_created_p(expr, cand) -> bool:
    kc = xao_vec_tags_loop([cand], None)
    return (
        (
            lambda me, mc:
                xao_some_key_grew_p(map_keys(mc), mc, me)
        )(xao_count_keys(xao_vec_tags_loop([expr], None), {}), xao_count_keys(kc, {}))
        if (not (kc is None))
        else None
    )

# True when some key has a larger count in `mc` than in `me`.
def xao_some_key_grew_p(ks, mc, me) -> bool:
    if (ks is None):
        return None
    elif (mc.get(head(ks)) > al_map_get_or(me, head(ks), 0)):
        return True
    else:
        return xao_some_key_grew_p(tail(ks), mc, me)

# Keep a vec-like call's original slot-0 argument when its separate optimization produced a new literal (F1).
def xao_keep_vec_tag(hd, args, oargs):
    if (al_truthy(xao_vec_like_head_p(hd)) and
        pairp(args) and
        pairp(oargs) and
        al_truthy(xao_tag_lit_p(head(oargs))) and
        (not al_equal(head(oargs), head(args)))):
        return cons(head(args), tail(oargs))
    else:
        return oargs

# Return the cheapest possible root member directly: only a leaf or zero-argument shift can cost 10.
# The smallest node ID still wins ties, exactly as in extraction. All other candidates need relaxation.
# local
def xao_cost10_member(nids: XaoIntList, raw: XaoRawTable, red: XaoIntSet, best: int) -> int:
    if (nids is None):
        return best
    else:
        nid = head(nids)
        if (((best >= 0) and (nid >= best)) or (nid in red)):
            return xao_cost10_member(tail(nids), raw, red, best)
        else:
            enode = xao_nd_enode(raw.get(nid))
            return xao_cost10_member(tail(nids), raw, red, (
                nid
                if (al_eq(head(enode), sym("leaf")) or
                    ((head(tail(tail(enode))) is None) and
                        (al_eq(head(tail(enode)), sym("fxshl")) or al_eq(head(tail(enode)), sym("fxshr")))))
                else best
            ))

# Resolve the known lower bound without a whole-graph table; otherwise use normal cycle-safe extraction.
# local
def xao_extract_root(root_nid: int, eg: list[Any], impure_fns, shadow: XaoShadowSet) -> tuple[int, list[Any]]:
    cid = xao_find(root_nid, xao_eg_uf(eg))
    best = xao_cost10_member(xao_eg_classes(eg).get(cid), xao_eg_raw(eg), xao_eg_reduced(eg), -1)
    if (best >= 0):
        return (best, eg)
    else:
        return xao_extract_best(cid, xao_compute_costs(eg), eg, {}, impure_fns, shadow)

# Run proof-carrying e-graph saturation on a single expression (with opaque subforms already optimized)
# Returns (values opt-expr steps verified-p changed-p)
def xao_egraph_optimize_single(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars):
    return xao_egraph_optimize_single_k(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, None)

# E-graph optimization under root class `k` and effect/alias context `tctx`.
def xao_egraph_optimize_single_k_ctx(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, k, tctx):
    if ((not pairp(expr)) or
        (not symbolp(head(expr))) or
        (not al_truthy(xao_proper_list_p(expr))) or
        al_truthy(xao_special_opaque_head_p(head(expr))) or
        (head(expr) in shadow)):
        return (expr, None, True, None)
    else:
        law_idx = xao_ensure_law_index(laws)
        lit_rules = al_at(law_idx, 2)
        rel_ops = al_at(law_idx, 3)
        if ((lit_rules is None) and
            (not al_truthy(xao_expr_has_relevant_op_loop([expr], rel_ops, shadow)))):
            return (expr, None, True, None)
        else:
            ares = (
                lambda root_nid, eg1:
                    (
                        lambda _iters, eg2:
                            (
                                None
                                if (xao_eg_pedges(eg2) is None)
                                else (
                                    lambda best_nid, eg3:
                                        (
                                            lambda nd:
                                                (
                                                    None
                                                    if (nd is None)
                                                    else (
                                                        lambda cand:
                                                            (
                                                                None
                                                                if (al_equal(cand, expr) or
                                                                    al_truthy(xao_lambda_moved_p(expr, cand)) or
                                                                    al_truthy(xao_vec_tag_created_p(expr, cand)))
                                                                else (
                                                                    lambda steps:
                                                                        (
                                                                            lambda ok:
                                                                                ([cand, steps] if al_truthy(ok) else 0)
                                                                        )((
                                                                                al_equal(expr, cand)
                                                                                if (steps is None)
                                                                                else xao_verify_chain_loop_k_ctx(expr, cand, steps, al_at(law_idx, 4), impure_fns, shadow, int_vars, k, tctx)
                                                                            ))
                                                                )(xao_explain(root_nid, best_nid, eg3))
                                                            )
                                                    )(xao_nd_expr(nd))
                                                )
                                        )(xao_eg_raw(eg3).get(best_nid))
                                )(*(xao_extract_root(root_nid, eg2, impure_fns, shadow)))
                            )
                    )(*(xao_sat_loop_ctx(eg1, root_nid, law_idx, 0, max_iters, node_cap, impure_fns, shadow, int_vars, (None if (k is None) else cons(root_nid, k)), tctx)))
            )(*(xao_add_expr(expr, xao_eg_empty(), impure_fns, shadow)))
            if (ares is None):
                return (expr, None, True, None)
            elif vecp(ares):
                return (al_at(ares, 0), al_at(ares, 1), True, True)
            else:
                return (expr, None, None, None)

# E-graph optimization where k (nil or the declared return class) marks expr as a def body root for the root exception.
def xao_egraph_optimize_single_k(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, k):
    return xao_egraph_optimize_single_k_ctx(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, k, None)

# Recursive bottom-up optimizer preserving quote, let/let* bindings, lambda params,
# mv-let vars, case keys, setq target, etc., while tracking lexical shadowing, types & proof certs.
# Extract non-nil per-binding proof certificates from a list of let/let* binding cert records.
def xao_bcerts_pcerts(bcerts, acc):
    if (bcerts is None):
        return reverse(acc)
    else:
        bc = head(bcerts)
        if ((not (bc is None)) and (not (al_at(bc, 3) is None))):
            return xao_bcerts_pcerts(tail(bcerts), cons(al_at(bc, 3), acc))
        else:
            return xao_bcerts_pcerts(tail(bcerts), acc)

# Remove any variables mutated by `setq` inside `expr` from the known-integer-variable map (preserving `'non-int` guards).
def xao_drop_setq_iv(expr, has_setq, iv):
    if ((has_setq is None) or al_num_eq(al_len(iv), 0)):
        return iv
    else:
        return xao_intvars_del_mut_syms(xao_collect_setq_vars(expr, None), iv)

# Remove variables mutated by `setq` across a list of expressions from the known-integer-variable map (preserving `'non-int` guards).
def xao_drop_setq_iv_list(exprs, has_setq, iv):
    if ((has_setq is None) or al_num_eq(al_len(iv), 0)):
        return iv
    else:
        return xao_intvars_del_mut_syms(xao_collect_setq_vars_list(exprs, None), iv)

# Optimize a sequence of expressions in order while invalidating type facts after any setq.
def xao_opt_expr_list(exprs, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, acc, certs, all_ok, any_chg):
    if (exprs is None):
        return (reverse(acc), all_ok, any_chg, reverse(certs))
    else:
        oe, steps, ok, chg, pcert = xao_optimize_expr_rec(head(exprs), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
        iv1 = xao_drop_setq_iv(head(exprs), has_setq, int_vars)
        return xao_opt_expr_list(tail(exprs), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(oe, acc), cons(pcert, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))

# Optimize parallel let/par-let binding RHS expressions and collect per-binding proof certs.
def xao_opt_bindings(binds, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, acc, bcerts, all_ok, any_chg):
    if (binds is None):
        return (reverse(acc), all_ok, any_chg, reverse(bcerts))
    else:
        b = head(binds)
        if (pairp(b) and al_truthy(xao_list_len_eq_fast(b, 2))):
            ov, steps, ok, chg, pcert = xao_optimize_expr_rec(head(tail(b)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
            iv1 = xao_drop_setq_iv(head(tail(b)), has_setq, int_vars)
            bc = [xao_bind_var_sym(b), head(tail(b)), ov, pcert, head(b)]
            return xao_opt_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons([head(b), ov], acc), cons(bc, bcerts), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xao_opt_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(b, acc), cons(None, bcerts), all_ok, any_chg)

# Optimize sequential let* binding RHSes while incrementally updating lexical shadow and type maps.
def xao_opt_letstar_bindings(binds, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, muts, acc, bcerts, all_ok, any_chg):
    if (binds is None):
        return (reverse(acc), shadow, int_vars, [all_ok, any_chg, reverse(bcerts)])
    else:
        b = head(binds)
        if (pairp(b) and al_truthy(xao_list_len_eq_fast(b, 2))):
            ov, steps, ok, chg, pcert = xao_optimize_expr_rec(head(tail(b)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
            nb = [head(b), ov]
            vs = xao_bind_var_sym(nb)
            sh1 = (shadow if (vs is None) else map_put(shadow, vs, True))
            iv0 = xao_drop_setq_iv(head(tail(b)), has_setq, int_vars)
            iv1 = (
                xao_bind_update_intvars_ctx(nb, shadow, iv0, epset)
                if (muts is None)
                else xao_intvars_del_mut_syms(muts, xao_bind_update_intvars_ctx(nb, shadow, iv0, epset))
            )
            bc = [vs, head(tail(b)), ov, pcert, head(b)]
            return xao_opt_letstar_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, sh1, iv1, has_setq, epset, muts, cons(nb, acc), cons(bc, bcerts), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xao_opt_letstar_bindings(tail(binds), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, muts, cons(b, acc), cons(None, bcerts), all_ok, any_chg)

# Symbols the compiler reads as a cond catch-all test (t, else, otherwise when not bound): a rewritten test must
# never become one, since an unbound `else` is an error as an expression but a catch-all as a test.
def xao_cond_marker_p(x) -> bool:
    return (
        (
            lambda s:
                (al_equal(s, "t") or (al_equal(s, "else") or al_equal(s, "otherwise")))
        )(string_downcase(str(x)))
        if symbolp(x)
        else None
    )

# The match/recv-match guard marker (`:when`, compared case-insensitively like the compiler).
def xao_when_kw_p(x) -> bool:
    return (symbolp(x) and al_equal(string_downcase(str(x)), ":when"))

# Guardless clause body after optimization: a first form rewritten into the `:when` marker would be re-read as a
# guard, so the original first form (never `:when` in a valid guardless clause) is put back.
def xao_guardless_body_fix(body, obody):
    if (pairp(obody) and
        al_truthy(xao_when_kw_p(head(obody))) and
        (not al_truthy(xao_when_kw_p(head(body))))):
        return cons(head(body), tail(obody))
    else:
        return obody

# Optimize cond clause tests and bodies while preserving else/t markers and tracking setq mutations.
def xao_opt_cond_clauses(clauses, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, acc, certs, all_ok, any_chg):
    if (clauses is None):
        return (reverse(acc), all_ok, any_chg, [sym("opaque"), certs])
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl))):
            iv1 = xao_drop_setq_iv_list(cl, has_setq, int_vars)
            if (pairp(tail(cl)) and (al_eq(head(cl), sym("else")) or al_eq(head(cl), True))):
                obody, ok, chg, bcerts = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
                return xao_opt_cond_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(cons(head(cl), obody), acc), xao_append_fast(bcerts, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
            else:
                ocl0, ok, chg0, ccerts = xao_opt_expr_list(cl, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
                ocl = (
                    cons(head(cl), tail(ocl0))
                    if ((not al_equal(head(ocl0), head(cl))) and al_truthy(xao_cond_marker_p(head(ocl0))))
                    else ocl0
                )
                chg = ((al_eq(ocl, ocl0) or al_bool((not al_equal(ocl, cl)))) if al_truthy(chg0) else None)
                ccerts1 = (ccerts if al_eq(ocl, ocl0) else cons(None, tail(ccerts)))
                return xao_opt_cond_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, cons(ocl, acc), xao_append_fast(ccerts1, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xao_opt_cond_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)

# Optimize case branch bodies while keeping literal dispatch keys untouched.
def xao_opt_case_clauses(clauses, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, acc, certs, all_ok, any_chg):
    if (clauses is None):
        return (reverse(acc), all_ok, any_chg, [sym("opaque"), certs])
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl))):
            obody, ok, chg, bcerts = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
            return xao_opt_case_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(head(cl), obody), acc), xao_append_fast(bcerts, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xao_opt_case_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)

# Optimize match :when guards and bodies with pattern-bound variables shadowed (and marked `'non-int` when scrutinee may be non-int).
def xao_opt_match_clauses(clauses, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, scrut_ni: bool, acc, certs, all_ok, any_chg):
    if (clauses is None):
        return (reverse(acc), all_ok, any_chg, [sym("opaque"), certs])
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl)) and pairp(tail(cl))):
            pat, has_g, guard, body, wkw = xao_split_match_clause(cl)
            pvars = xao_collect_match_pat_vars(pat, None)
            csh = xao_shadow_add_syms(pvars, shadow)
            civ = (
                xao_intvars_mark_non_int_syms(pvars, int_vars)
                if al_truthy(scrut_ni)
                else xao_intvars_del_syms(pvars, int_vars)
            )
            if al_truthy(has_g):
                og, _gs, ok1, chg1, gpc = xao_optimize_expr_rec(guard, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset)
                civ1 = xao_drop_setq_iv(guard, has_setq, civ)
                obody, ok2, chg2, bcerts = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ1, has_setq, epset, None, None, True, None)
                return xao_opt_match_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, scrut_ni, cons(cons(pat, cons(wkw, cons(og, obody))), acc), xao_append_fast(cons(gpc, bcerts), certs), ((ok2 if al_truthy(ok1) else None) if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else (chg1 if al_truthy(chg1) else chg2)))
            else:
                obody0, ok, chg0, bcerts = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset, None, None, True, None)
                obody = xao_guardless_body_fix(body, obody0)
                chg = ((al_eq(obody, obody0) or al_bool((not al_equal(obody, body)))) if al_truthy(chg0) else None)
                bcerts1 = (bcerts if al_eq(obody, obody0) else cons(None, tail(bcerts)))
                return xao_opt_match_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, scrut_ni, cons(cons(pat, obody), acc), xao_append_fast(bcerts1, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
        else:
            return xao_opt_match_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, scrut_ni, cons(cl, acc), certs, all_ok, any_chg)

# Optimize recv-match timeout expressions, :when guards, and branch bodies while respecting pattern bindings.
def xao_opt_recv_clauses(clauses, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, acc, certs, all_ok, any_chg):
    if (clauses is None):
        return (reverse(acc), all_ok, any_chg, [sym("opaque"), certs])
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xao_proper_list_p(cl))):
            if (pairp(head(cl)) and
                symbolp(head(head(cl))) and
                al_equal(string_downcase(str(head(head(cl)))), ":after")):
                a0 = head(cl)
                has_to = pairp(tail(a0))
                if al_truthy(has_to):
                    oto, _ts, ok1, chg1, tpc = xao_optimize_expr_rec(head(tail(a0)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
                    iv1 = xao_drop_setq_iv(head(tail(a0)), has_setq, int_vars)
                    obody, ok2, chg2, bcerts = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, None, None, True, None)
                    na0 = cons(head(a0), cons(oto, tail(tail(a0))))
                    return xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(na0, obody), acc), xao_append_fast(cons(tpc, bcerts), certs), ((ok2 if al_truthy(ok1) else None) if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else (chg1 if al_truthy(chg1) else chg2)))
                else:
                    obody, ok, chg, bcerts = xao_opt_expr_list(tail(cl), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
                    return xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(a0, obody), acc), xao_append_fast(bcerts, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
            elif pairp(tail(cl)):
                pat, has_g, guard, body, wkw = xao_split_match_clause(cl)
                pvars = xao_collect_match_pat_vars(pat, None)
                csh = xao_shadow_add_syms(pvars, shadow)
                civ = xao_intvars_mark_non_int_syms(pvars, int_vars)
                if al_truthy(has_g):
                    og, _gs, ok1, chg1, gpc = xao_optimize_expr_rec(guard, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset)
                    civ1 = xao_drop_setq_iv(guard, has_setq, civ)
                    obody, ok2, chg2, bcerts = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ1, has_setq, epset, None, None, True, None)
                    return xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(pat, cons(wkw, cons(og, obody))), acc), xao_append_fast(cons(gpc, bcerts), certs), ((ok2 if al_truthy(ok1) else None) if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else (chg1 if al_truthy(chg1) else chg2)))
                else:
                    obody0, ok, chg0, bcerts = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, csh, civ, has_setq, epset, None, None, True, None)
                    obody = xao_guardless_body_fix(body, obody0)
                    chg = ((al_eq(obody, obody0) or al_bool((not al_equal(obody, body)))) if al_truthy(chg0) else None)
                    bcerts1 = (bcerts if al_eq(obody, obody0) else cons(None, tail(bcerts)))
                    return xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cons(pat, obody), acc), xao_append_fast(bcerts1, certs), (ok if al_truthy(all_ok) else None), (any_chg if al_truthy(any_chg) else chg))
            else:
                return xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)
        else:
            return xao_opt_recv_clauses(tail(clauses), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, cons(cl, acc), certs, all_ok, any_chg)

# Single-pass classification of a regular call's subexpressions:
#   0 = no special/shadowed descendant AND no relevant law/const-fold op (skip completely!)
#   1 = no special/shadowed descendant, HAS relevant op (run e-graph directly)
#   2 = HAS special/shadowed descendant (optimize children bottom-up first)
def xao_classify_expr_loop(stk, rel_ops, shadow, has_rel):
    if (stk is None):
        if al_truthy(has_rel):
            return 1
        else:
            return 0
    else:
        cur = head(stk)
        rem = tail(stk)
        if (not pairp(cur)):
            return xao_classify_expr_loop(rem, rel_ops, shadow, has_rel)
        else:
            hd = head(cur)
            if (not symbolp(hd)):
                return 2
            elif al_eq(hd, sym("quote")):
                return xao_classify_expr_loop(rem, rel_ops, shadow, has_rel)
            elif (al_truthy(xao_special_opaque_head_p(hd)) or (hd in shadow)):
                return 2
            elif al_truthy(xao_proper_list_p(tail(cur))):
                return xao_classify_expr_loop(xao_rev_append(tail(cur), rem), rel_ops, shadow, (has_rel if al_truthy(has_rel) else al_bool((hd in rel_ops))))
            else:
                return 2

# Bottom-up AST optimizer preserving special forms, lexical shadowing, setq invalidation, effect scope, and proof certs.
def xao_optimize_expr_rec(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset):
    return xao_optimize_expr_rec_k(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None)

# xao-optimize-expr-rec where root-k (nil or a declared return class) applies the root exception to expr itself only;
# every nested call goes through xao-optimize-expr-rec, so no subexpression can narrow.
def xao_optimize_expr_rec_k(expr, laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, root_k):
    if ((not pairp(expr)) or (not al_truthy(xao_proper_list_p(expr)))):
        return (expr, None, True, None, None)
    else:
        hd = head(expr)
        if (not symbolp(hd)):
            iv1 = xao_drop_setq_iv(hd, has_setq, int_vars)
            oargs, ok2, chg2, acerts = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, iv1, has_setq, epset, None, None, True, None)
            return ((cons(hd, oargs) if al_truthy(chg2) else expr), None, ok2, chg2, ([sym("opaque"), cons(None, acerts)] if al_truthy(chg2) else None))
        elif (al_eq(hd, sym("quote")) or
            al_eq(hd, sym("quasiquote")) or
            al_eq(hd, sym("unquote")) or
            al_eq(hd, sym("unquote-splicing"))):
            return (expr, None, True, None, None)
        elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))) and (xao_proper_list_len(expr) >= 3)):
            if (not (al_truthy(xao_proper_list_p(head(tail(expr)))) and
                al_truthy(xao_valid_let_binds_with_p(head(tail(expr)), None, epset)))):
                return (expr, None, True, None, None)
            else:
                muts = (
                    xao_collect_setq_vars_list(tail(tail(expr)), xao_binds_rhs_setq_syms(head(tail(expr)), None))
                    if al_truthy(has_setq)
                    else None
                )
                iv0 = (int_vars if (muts is None) else xao_intvars_del_mut_syms(muts, int_vars))
                obinds, ok1, chg1, bcerts = xao_opt_bindings(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, iv0, has_setq, epset, None, None, True, None)
                bsh, biv0 = xao_let_update_envs_ctx(obinds, shadow, iv0, shadow, iv0, epset)
                biv = (biv0 if (muts is None) else xao_intvars_del_mut_syms(muts, biv0))
                obody, ok2, chg2, body_certs = xao_opt_expr_list(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, bsh, biv, has_setq, epset, None, None, True, None)
                anyc = (chg1 if al_truthy(chg1) else chg2)
                pc = (None if (not al_truthy(anyc)) else ([sym("let"), bcerts, head(body_certs)] if (al_eq(hd, sym("let")) and
                    al_truthy(xao_list_len_eq_fast(obody, 1)) and
                    al_truthy(xao_valid_let_binds_with_p(head(tail(expr)), None, epset))) else [sym("opaque"), xao_append_fast(xao_bcerts_pcerts(bcerts, None), body_certs)]))
                return ((cons(hd, cons(obinds, obody)) if al_truthy(anyc) else expr), None, (ok2 if al_truthy(ok1) else None), anyc, pc)
        elif al_eq(hd, sym("par-let")):
            return (expr, None, True, None, None)
        elif (al_eq(hd, sym("future")) and al_truthy(xao_list_len_eq_fast(expr, 2))):
            obody, _fsteps, ok, chg, fpc = xao_optimize_expr_rec(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
            return (([sym("future"), obody] if al_truthy(chg) else expr), None, ok, chg, ([sym("opaque"), [fpc]] if al_truthy(chg) else None))
        elif al_eq(hd, sym("future")):
            return (expr, None, True, None, None)
        elif al_eq(hd, sym("->>")):
            return (expr, None, True, None, None)
        elif (al_eq(hd, sym("let*")) and (xao_proper_list_len(expr) >= 3)):
            if (not (al_truthy(xao_proper_list_p(head(tail(expr)))) and
                al_truthy(xao_valid_let_binds_with_p(head(tail(expr)), None, epset)))):
                return (expr, None, True, None, None)
            else:
                muts = (
                    xao_collect_setq_vars_list(tail(tail(expr)), xao_binds_rhs_setq_syms(head(tail(expr)), None))
                    if al_truthy(has_setq)
                    else None
                )
                iv0 = (int_vars if (muts is None) else xao_intvars_del_mut_syms(muts, int_vars))
                obinds, bsh, biv, binfo = xao_opt_letstar_bindings(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, iv0, has_setq, epset, muts, None, None, True, None)
                ok1 = al_at(binfo, 0)
                chg1 = al_at(binfo, 1)
                bcerts = al_at(binfo, 2)
                obody, ok2, chg2, body_certs = xao_opt_expr_list(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, bsh, biv, has_setq, epset, None, None, True, None)
                anyc = (chg1 if al_truthy(chg1) else chg2)
                pc = (None if (not al_truthy(anyc)) else ([sym("let*"), bcerts, head(body_certs)] if (al_truthy(xao_list_len_eq_fast(obody, 1)) and
                    al_truthy(xao_valid_let_binds_with_p(head(tail(expr)), None, epset))) else [sym("opaque"), xao_append_fast(xao_bcerts_pcerts(bcerts, None), body_certs)]))
                return ((cons(sym("let*"), cons(obinds, obody)) if al_truthy(anyc) else expr), None, (ok2 if al_truthy(ok1) else None), anyc, pc)
        elif al_eq(hd, sym("lambda")):
            lok, params, rpre, body = xao_split_lambda_parts_with(expr, epset)
            if (lok is None):
                return (expr, None, True, None, None)
            else:
                psh = xao_shadow_add_params(params, shadow)
                piv0 = xao_intvars_update_binder_params(params, int_vars)
                piv = xao_drop_setq_iv_list(body, has_setq, piv0)
                obody0, ok, chg0, certs0 = xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, psh, piv, has_setq, epset, None, None, True, None)
                hijack = (
                    (
                        al_bool((rpre is None)) and
                        (
                            pairp(obody0) and
                            (
                                symbolp(head(obody0)) and
                                (
                                    al_equal(string_downcase(str(head(obody0))), "->") and
                                    al_bool((not (symbolp(head(body)) and al_equal(string_downcase(str(head(body))), "->"))))
                                )
                            )
                        )
                    )
                    if al_truthy(chg0)
                    else None
                )
                obody = (cons(head(body), tail(obody0)) if al_truthy(hijack) else obody0)
                chg = (
                    (al_bool((not al_truthy(hijack))) or al_bool((not al_equal(obody, body))))
                    if al_truthy(chg0)
                    else None
                )
                certs = ((cons(None, tail(certs0)) if al_truthy(chg) else None) if al_truthy(hijack) else certs0)
                return ((cons(sym("lambda"), cons(params, xao_append_fast(rpre, obody))) if al_truthy(chg) else expr), None, ok, chg, ([sym("opaque"), certs] if al_truthy(chg) else None))
        elif (al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))):
            if (not ((xao_proper_list_len(expr) >= 4) and
                al_truthy(xao_proper_list_p(head(tail(expr)))) and
                al_truthy(xao_valid_typed_binders_with_p(head(tail(expr)), epset)))):
                return (expr, None, True, None, None)
            else:
                orhs, rsteps, ok1, chg1, rpc = xao_optimize_expr_rec(nth(2, expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
                bsh = xao_shadow_add_params(head(tail(expr)), shadow)
                iv0 = xao_drop_setq_iv(nth(2, expr), has_setq, int_vars)
                biv = xao_bind_update_mv_intvars(head(tail(expr)), nth(2, expr), shadow, int_vars, iv0, epset)
                obody, ok2, chg2, bcerts = xao_opt_expr_list(tail(tail(tail(expr))), laws, max_iters, node_cap, impure_fns, bsh, biv, has_setq, epset, None, None, True, None)
                anyc = (chg1 if al_truthy(chg1) else chg2)
                return ((cons(hd, cons(head(tail(expr)), cons(orhs, obody))) if al_truthy(anyc) else expr), None, (ok2 if al_truthy(ok1) else None), anyc, ([sym("opaque"), cons(rpc, bcerts)] if al_truthy(anyc) else None))
        elif al_eq(hd, sym("cond")):
            ocl, ok, chg, cpc = xao_opt_cond_clauses(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
            return ((cons(sym("cond"), ocl) if al_truthy(chg) else expr), None, ok, chg, (cpc if al_truthy(chg) else None))
        elif (al_eq(hd, sym("case")) and (xao_proper_list_len(expr) >= 2)):
            oscrut, ssteps, ok1, chg1, spc = xao_optimize_expr_rec(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
            civ = xao_drop_setq_iv(head(tail(expr)), has_setq, int_vars)
            ocl, ok2, chg2, cpc = xao_opt_case_clauses(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, civ, has_setq, epset, None, None, True, None)
            anyc = (chg1 if al_truthy(chg1) else chg2)
            return ((cons(sym("case"), cons(oscrut, ocl)) if al_truthy(anyc) else expr), None, (ok2 if al_truthy(ok1) else None), anyc, ([sym("opaque"), [spc, cpc]] if al_truthy(anyc) else None))
        elif (al_eq(hd, sym("match")) and (xao_proper_list_len(expr) >= 2)):
            oscrut, ssteps, ok1, chg1, spc = xao_optimize_expr_rec(head(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
            scrut_ni = xao_expr_may_be_non_int_ctx_p(head(tail(expr)), shadow, int_vars, epset)
            iv0 = xao_drop_setq_iv(head(tail(expr)), has_setq, int_vars)
            ocl, ok2, chg2, cpc = xao_opt_match_clauses(tail(tail(expr)), laws, max_iters, node_cap, impure_fns, shadow, iv0, has_setq, epset, scrut_ni, None, None, True, None)
            anyc = (chg1 if al_truthy(chg1) else chg2)
            return ((cons(sym("match"), cons(oscrut, ocl)) if al_truthy(anyc) else expr), None, (ok2 if al_truthy(ok1) else None), anyc, ([sym("opaque"), [spc, cpc]] if al_truthy(anyc) else None))
        elif (al_eq(hd, sym("recv-match")) and (xao_proper_list_len(expr) >= 1)):
            ocl, ok, chg, cpc = xao_opt_recv_clauses(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
            return ((cons(sym("recv-match"), ocl) if al_truthy(chg) else expr), None, ok, chg, (cpc if al_truthy(chg) else None))
        elif (al_eq(hd, sym("module")) or al_eq(hd, sym("import"))):
            return (expr, None, True, None, None)
        elif al_eq(hd, sym("while")):
            iv_w = xao_drop_setq_iv_list(tail(expr), has_setq, int_vars)
            oargs, ok, chg, certs = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, iv_w, has_setq, epset, None, None, True, None)
            return ((cons(sym("while"), oargs) if al_truthy(chg) else expr), None, ok, chg, ([sym("opaque"), certs] if al_truthy(chg) else None))
        elif (al_eq(hd, sym("progn")) or
            al_eq(hd, sym("with-arena")) or
            al_eq(hd, sym("catch-return")) or
            al_eq(hd, sym("return-val"))):
            oargs, ok, chg, certs = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
            return ((cons(hd, oargs) if al_truthy(chg) else expr), None, ok, chg, ([sym("opaque"), certs] if al_truthy(chg) else None))
        elif (al_eq(hd, sym("setq")) and al_truthy(xao_list_len_eq_fast(expr, 3))):
            ov, vsteps, ok, chg, vpc = xao_optimize_expr_rec(nth(2, expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset)
            return (([sym("setq"), head(tail(expr)), ov] if al_truthy(chg) else expr), None, ok, chg, ([sym("opaque"), [vpc]] if al_truthy(chg) else None))
        elif al_eq(hd, sym("defvar")):
            return (expr, None, True, None, None)
        elif (hd in shadow):
            oargs0, ok, chg0, certs0 = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
            oargs = xao_keep_vec_tag(hd, tail(expr), oargs0)
            chg = (al_bool((not al_equal(oargs, tail(expr)))) if al_truthy(chg0) else None)
            certs = (certs0 if al_eq(oargs, oargs0) else cons(None, tail(certs0)))
            return ((cons(hd, oargs) if al_truthy(chg) else expr), None, ok, chg, ([sym("opaque"), certs] if al_truthy(chg) else None))
        else:
            law_idx = xao_ensure_law_index(laws)
            lit_rules = al_at(law_idx, 2)
            rel_ops = al_at(law_idx, 3)
            cls = xao_classify_expr_loop(tail(expr), rel_ops, shadow, al_bool((hd in rel_ops)))
            if (al_num_eq(cls, 0) and (lit_rules is None)):
                return (expr, None, True, None, None)
            elif al_num_eq(cls, 2):
                oargs0, ok1, chg10, arg_certs0 = xao_opt_expr_list(tail(expr), laws, max_iters, node_cap, impure_fns, shadow, int_vars, has_setq, epset, None, None, True, None)
                oargs = xao_keep_vec_tag(hd, tail(expr), oargs0)
                chg1 = (al_bool((not al_equal(oargs, tail(expr)))) if al_truthy(chg10) else None)
                arg_certs = (arg_certs0 if al_eq(oargs, oargs0) else cons(None, tail(arg_certs0)))
                rebuilt = (cons(hd, oargs) if al_truthy(chg1) else expr)
                iv_outer = xao_drop_setq_iv_list(oargs, has_setq, int_vars)
                opt2, steps2, ok2, chg2 = xao_egraph_optimize_single_k_ctx(rebuilt, law_idx, max_iters, node_cap, impure_fns, shadow, iv_outer, root_k, epset)
                anyc = (chg1 if al_truthy(chg1) else chg2)
                return (opt2, steps2, (ok2 if al_truthy(ok1) else None), anyc, ([sym("app"), hd, tail(expr), oargs, arg_certs, steps2] if al_truthy(anyc) else None))
            else:
                opt1, steps1, ok1, chg1 = xao_egraph_optimize_single_k_ctx(expr, law_idx, max_iters, node_cap, impure_fns, shadow, int_vars, root_k, epset)
                return (opt1, steps1, ok1, chg1, ([sym("steps"), steps1] if al_truthy(chg1) else None))

# Public single-expression entry returning (values opt-expr steps verified-p)
def xao_optimize_expr(expr, laws, max_iters, node_cap):
    law_idx = xao_ensure_law_index(laws)
    has_setq = al_bool((not (xao_collect_setq_vars(expr, None) is None)))
    opt, steps, ok, chg, _pc = xao_optimize_expr_rec(expr, law_idx, max_iters, node_cap, None, {}, {}, has_setq, None)
    return (opt, steps, ok)

# Insert both a symbol and its lowercased form into a linear top-level shadow map.
def xao_put_sym_both(acc: XaoUniqShadowSet, s) -> XaoUniqShadowSet:
    if (not symbolp(s)):
        return acc
    else:
        st = str(s)
        low = string_downcase(st)
        return map_put(map_put(acc, s, True), string_to_symbol(low), True)

# Insert a struct/ADT type name as a type-only shadow entry: it shadows the builtin op but names no runtime value,
# so an existing value binding `t` (a def, defvar or variant of the same name) is never downgraded to `'type`.
def xao_put_sym_type(acc: XaoUniqShadowSet, s) -> XaoUniqShadowSet:
    if (not symbolp(s)):
        return acc
    else:
        low = string_to_symbol(string_downcase(str(s)))
        sv = al_map_get_or(acc, s, None)
        m1: XaoUniqShadowSet = (acc if al_eq(sv, True) else map_put(acc, s, sym("type")))
        lv = al_map_get_or(m1, low, None)
        if al_eq(lv, True):
            return m1
        else:
            return map_put(m1, low, sym("type"))

# Add auto-generated struct accessor (S-field) and updater (S-with-field) names to the top-level shadow map.
def xao_shadow_struct_fields(sn: str, fields: list[Any], acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (fields is None):
        return acc
    else:
        fld = head(fields)
        fsym = (head(fld) if pairp(fld) else fld)
        if (not symbolp(fsym)):
            return xao_shadow_struct_fields(sn, tail(fields), acc)
        else:
            fstr = str(fsym)
            m1: XaoUniqShadowSet = xao_put_sym_both(acc, string_to_symbol((sn + "-" + fstr)))
            m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol((sn + "-with-" + fstr)))
            return xao_shadow_struct_fields(sn, tail(fields), m2)

# Add auto-generated ADT variant field accessor (V-field) names to the top-level shadow map.
def xao_shadow_data_var_fields(vn: str, fields: list[Any], acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (fields is None):
        return acc
    else:
        fld = head(fields)
        fsym = (head(fld) if pairp(fld) else fld)
        if (not symbolp(fsym)):
            return xao_shadow_data_var_fields(vn, tail(fields), acc)
        else:
            return xao_shadow_data_var_fields(vn, tail(fields), xao_put_sym_both(acc, string_to_symbol((vn + "-" + str(fsym)))))

# Add ADT variant constructors, predicates (V-p), and field accessors to the top-level shadow map.
def xao_shadow_data_variants(vs: list[Any], acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (vs is None):
        return acc
    else:
        v = head(vs)
        if symbolp(v):
            vstr = str(v)
            m1: XaoUniqShadowSet = xao_put_sym_both(acc, v)
            m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol((vstr + "-p")))
            return xao_shadow_data_variants(tail(vs), m2)
        elif (pairp(v) and symbolp(head(v))):
            vstr = str(head(v))
            m1: XaoUniqShadowSet = xao_put_sym_both(acc, head(v))
            m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol((vstr + "-p")))
            m3: XaoUniqShadowSet = (xao_shadow_data_var_fields(vstr, tail(v), m2) if al_truthy(xao_proper_list_p(tail(v))) else m2)
            return xao_shadow_data_variants(tail(vs), m3)
        else:
            return xao_shadow_data_variants(tail(vs), acc)

# Recognize built-in field type annotations to disambiguate single-field vs parenthesized struct definitions.
def xao_known_field_type_p(x) -> bool:
    return al_or(
        xao_int_type_p(x),
        lambda: al_or(
            xao_list_type_p(x),
            lambda: al_or(
                xao_sym_bang_p(x),
                lambda: al_or(
                    (
                        (
                            lambda s:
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
                                                                    al_equal(s, "any") or
                                                                    (
                                                                        al_equal(s, "val") or
                                                                        (
                                                                            al_equal(s, "map") or
                                                                            (
                                                                                al_equal(s, "vec") or
                                                                                (
                                                                                    al_equal(s, "vector") or
                                                                                    (
                                                                                        al_equal(s, "pvec") or
                                                                                        (
                                                                                            al_equal(s, "i64-vec") or
                                                                                            (
                                                                                                al_equal(s, "f64-vec") or
                                                                                                (
                                                                                                    al_equal(s, "f32-vec") or
                                                                                                    (
                                                                                                        al_equal(s, "i32-vec") or
                                                                                                        (
                                                                                                            al_equal(s, "u8-vec") or
                                                                                                            (
                                                                                                                al_equal(s, "pid") or
                                                                                                                (
                                                                                                                    al_equal(s, "slice") or
                                                                                                                    (
                                                                                                                        al_equal(s, "pair") or
                                                                                                                        (al_equal(s, "future") or (al_equal(s, "fn") or al_equal(s, "function")))
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                        )(string_downcase(str(x)))
                        if symbolp(x)
                        else None
                    ),
                    lambda: (
                        (
                            (symbolp(head(x)) and al_bool((not (head(x) is None))))
                            if al_truthy(xao_proper_list_p(x))
                            else None
                        )
                        if pairp(x)
                        else None
                    )
                )
            )
        )
    )

# Collect generic struct type parameter names into a lowercase set for field-list disambiguation.
def xao_tparams_set(tps: list[Any], acc: XaoUniqStrSet) -> XaoUniqStrSet:
    if (tps is None):
        return acc
    elif symbolp(head(tps)):
        return xao_tparams_set(tail(tps), map_put(acc, string_downcase(str(head(tps))), True))
    else:
        return xao_tparams_set(tail(tps), acc)

# Collect function effect parameter names (!e) into a lowercase string set for cap and fn-effect validation.
def xao_eparams_set(eps: list[Any], acc: XaoUniqStrSet) -> XaoUniqStrSet:
    return xao_tparams_set(eps, acc)

# Extract the field specification list from either flat or parenthesized struct/defstruct syntax.
def xao_extract_struct_fields_with(r2, tpset: XaoStrSet):
    if (r2 is None):
        return None
    elif ((tail(r2) is None) and pairp(head(r2))):
        f0 = head(r2)
        if pairp(head(f0)):
            return f0
        elif (al_truthy(xao_list_len_eq(f0, 2)) and
            (al_truthy(xao_known_field_type_p(head(tail(f0)))) or
                (symbolp(head(tail(f0))) and (string_downcase(str(head(tail(f0)))) in tpset)))):
            return r2
        else:
            return f0
    else:
        return r2

# Extract struct field specifications with an empty generic type-parameter set.
def xao_extract_struct_fields(r2):
    return xao_extract_struct_fields_with(r2, {})

# Collect all top-level definitions (defuns, defvars, structs, ADTs, and module-qualified names) that shadow builtins.
def xao_collect_top_shadow(forms: list[Any], acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (not (pairp(f) and symbolp(head(f)) and pairp(tail(f)))):
            return xao_collect_top_shadow(tail(forms), acc)
        else:
            hd = head(f)
            if (al_truthy(xao_defun_head_p(hd)) and al_truthy(xao_fn_hdr_valid_p(head(tail(f))))):
                return xao_collect_top_shadow(tail(forms), xao_put_sym_both(acc, xao_fn_hdr_name(head(tail(f)))))
            elif (al_eq(hd, sym("defvar")) and symbolp(head(tail(f)))):
                return xao_collect_top_shadow(tail(forms), xao_put_sym_both(acc, head(tail(f))))
            elif (al_eq(hd, sym("defstruct")) or al_eq(hd, sym("struct"))):
                sn_sym = xao_type_hdr_name(head(tail(f)))
                if (sn_sym is None):
                    return xao_collect_top_shadow(tail(forms), acc)
                else:
                    sn = str(sn_sym)
                    tpset = xao_tparams_set(xao_type_hdr_tparams(head(tail(f))), {})
                    fields = xao_extract_struct_fields_with(tail(tail(f)), tpset)
                    m1: XaoUniqShadowSet = xao_put_sym_type(acc, sn_sym)
                    m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(("make-" + sn)))
                    m3: XaoUniqShadowSet = xao_put_sym_both(m2, string_to_symbol((sn + "-p")))
                    m4: XaoUniqShadowSet = xao_shadow_struct_fields(sn, fields, m3)
                    return xao_collect_top_shadow(tail(forms), m4)
            elif al_eq(hd, sym("data")):
                tn_sym = xao_type_hdr_name(head(tail(f)))
                if (tn_sym is None):
                    return xao_collect_top_shadow(tail(forms), acc)
                else:
                    tn = str(tn_sym)
                    m1: XaoUniqShadowSet = xao_put_sym_type(acc, tn_sym)
                    m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol((tn + "-p")))
                    m3: XaoUniqShadowSet = (
                        xao_shadow_data_variants(tail(tail(f)), m2)
                        if al_truthy(xao_proper_list_p(tail(tail(f))))
                        else m2
                    )
                    return xao_collect_top_shadow(tail(forms), m3)
            elif (al_eq(hd, sym("module")) and symbolp(head(tail(f)))):
                mpfx = string_downcase(str(head(tail(f))))
                sub = xao_collect_top_shadow(tail(tail(f)), {})
                acc1: XaoUniqShadowSet = xao_shadow_prefix_all(map_keys(sub), sub, mpfx, acc)
                return xao_collect_top_shadow(tail(forms), acc1)
            else:
                return xao_collect_top_shadow(tail(forms), acc)

# Add module-qualified (mod/sym) shadow-only entries for every symbol defined inside a module.
# Marked `'type` (non-`t`) so unexported/unimported qualified names block builtin rewrites without becoming droppable total values.
def xao_shadow_prefix_all(ks: list[Any], sub, mpfx: str, acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (ks is None):
        return acc
    else:
        s = head(ks)
        q = string_to_symbol((mpfx + "/" + string_downcase(str(s))))
        return xao_shadow_prefix_all(tail(ks), sub, mpfx, map_put(acc, q, sym("type")))

# Insert shadow-only (`'type`) entries from `ks` into `dst` without downgrading existing proven value bindings (`t`).
def xao_shadow_merge_op_only_loop(ks: list[Any], dst: XaoShadowSet) -> XaoShadowSet:
    if (ks is None):
        return dst
    else:
        k = head(ks)
        return xao_shadow_merge_op_only_loop(tail(ks), (dst if al_eq(al_map_get_or(dst, k, None), True) else map_put(dst, k, sym("type"))))

# Merge operator-shadowing entries from `extra` into `base` without claiming imported/external symbols are droppable values.
def xao_shadow_merge_op_only(base: XaoShadowSet, extra: XaoShadowSet) -> XaoShadowSet:
    return xao_shadow_merge_op_only_loop(map_keys(extra), base)

# Insert entries from `src` into `dst`, setting `t` for value bindings and `'type` for shadow-only entries without downgrading existing `t` bindings.
def xao_shadow_merge_preserve_loop(ks: list[Any], src: XaoShadowSet, dst: XaoShadowSet) -> XaoShadowSet:
    if (ks is None):
        return dst
    else:
        k = head(ks)
        v = src.get(k)
        ndst = (map_put(dst, k, True) if al_eq(v, True) else (dst if al_eq(al_map_get_or(dst, k, None), True) else map_put(dst, k, sym("type"))))
        return xao_shadow_merge_preserve_loop(tail(ks), src, ndst)

# Merge shadow entries from `extra` into `base`, preserving existing `t` value bindings while keeping shadow-only `'type` entries non-`t`.
def xao_shadow_merge_preserve_val(base: XaoShadowSet, extra: XaoShadowSet) -> XaoShadowSet:
    return xao_shadow_merge_preserve_loop(map_keys(extra), extra, base)

# Copy all entries from one map into another over an explicit key list.
def xao_shadow_merge_loop[K, V](ks: list[K], src: dict[K, V], dst: dict[K, V]) -> dict[K, V]:
    if (ks is None):
        return dst
    else:
        return xao_shadow_merge_loop(tail(ks), src, map_put(dst, head(ks), src.get(head(ks))))

# Merge two maps without mutating either input (entries in `b` override `a`).
def xao_shadow_merge[K, V](a: dict[K, V], b: dict[K, V]) -> dict[K, V]:
    return xao_shadow_merge_loop(map_keys(b), b, a)

# Check whether a rewritten defun can emit a complete Lean 4 soundness theorem
def xao_defun_certifiable_p(params, allow_big, orig_body, opt_body, body_certs, chg, ok, psh, bmap):
    if ((chg is None) or
        (ok is None) or
        (not al_truthy(xao_list_len_eq(orig_body, 1))) or
        (not al_truthy(xao_list_len_eq(opt_body, 1))) or
        (not al_truthy(xao_list_len_eq(body_certs, 1)))):
        return None
    else:
        pok, _binders, vmap, _pmap = xao_build_param_cert_envs(params, allow_big, {}, None, {}, {})
        if (pok is None):
            return None
        else:
            e_orig = head(orig_body)
            e_opt = head(opt_body)
            pc = head(body_certs)
            return (
                xao_cert_pcert_ok_p(e_orig, e_opt, pc, vmap, psh, bmap)
                if (not al_equal(e_orig, e_opt))
                else None
            )

# Gather explicitly exported symbol names from (export ...) forms inside a module body.
def xao_collect_mod_body_exps(body: list[Any], exps: XaoShadowSet, has_exp: bool) -> tuple[bool, XaoShadowSet]:
    if (body is None):
        return cons(has_exp, exps)
    else:
        f = head(body)
        if (pairp(f) and al_eq(head(f), sym("export")) and al_truthy(xao_proper_list_p(f))):
            return xao_collect_mod_body_exps(tail(body), xao_append_syms_to_map(tail(f), exps), True)
        else:
            return xao_collect_mod_body_exps(tail(body), exps, has_exp)

# Shared-map variant inserting both a symbol and its lowercased spelling into a shadow/export map.
def xao_put_sym_both_shared(acc: XaoShadowSet, s) -> XaoShadowSet:
    if (not symbolp(s)):
        return acc
    else:
        st = str(s)
        low = string_downcase(st)
        return map_put(map_put(acc, s, True), string_to_symbol(low), True)

# Insert a list of symbol names (both exact and lowercased) into a shared shadow/export map.
def xao_append_syms_to_map(xs: list[Any], acc: XaoShadowSet) -> XaoShadowSet:
    if (xs is None):
        return acc
    elif symbolp(head(xs)):
        return xao_append_syms_to_map(tail(xs), xao_put_sym_both_shared(acc, head(xs)))
    else:
        return xao_append_syms_to_map(tail(xs), acc)

# Re-kind one explicit export/import name against the defining module's own shadow map, returning `t` only for
# genuine defined value bindings and `'type` (shadow-only) for types or missing names.
def xao_export_kind(s, own):
    if (al_eq(al_map_get_or(own, s, None), True) or
        al_eq(al_map_get_or(own, string_to_symbol(string_downcase(str(s))), None), True)):
        return True
    else:
        return sym("type")

# Carry each key of an explicit (export ...) map over at the kind the module body actually defines it with.
def xao_rekind_exports_loop(ks: list[Any], own, acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xao_rekind_exports_loop(tail(ks), own, map_put(acc, k, xao_export_kind(k, own)))

# Project an explicit module export map onto the module body's definition kinds: an exported struct/ADT type name
# names no runtime value, so importers must not treat it as a bound value.
def xao_rekind_exports(exps, own) -> XaoShadowSet:
    return xao_rekind_exports_loop(map_keys(exps), own, {})

# Insert an (import ... :only (...)) name list into a shadow map, marking a symbol as a bound value (`t`) only
# when the module explicitly exports it as a value; otherwise adding a shadow-only `'type` entry.
def xao_append_only_syms(xs: list[Any], emap, acc: XaoShadowSet) -> XaoShadowSet:
    if (xs is None):
        return acc
    elif symbolp(head(xs)):
        s = head(xs)
        low = string_to_symbol(string_downcase(str(s)))
        is_val = (al_bool((not (emap is None))) and al_eq(xao_export_kind(s, emap), True))
        a1 = (map_put(acc, s, True) if al_truthy(is_val) else (acc if al_eq(al_map_get_or(acc, s, None), True) else map_put(acc, s, sym("type"))))
        a2 = (map_put(a1, low, True) if al_truthy(is_val) else (a1 if al_eq(al_map_get_or(a1, low, None), True) else map_put(a1, low, sym("type"))))
        return xao_append_only_syms(tail(xs), emap, a2)
    else:
        return xao_append_only_syms(tail(xs), emap, acc)

# Collect per-module exported symbol sets while keeping exportless modules shadow-only (`'type`).
def xao_collect_mod_exports_with_imps(forms: list[Any], acc: XaoModExports) -> XaoModExports:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            (xao_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            mname = string_downcase(str(head(tail(f))))
            er = xao_collect_mod_body_exps(tail(tail(f)), {}, None)
            emap = (
                xao_rekind_exports(tail(er), xao_collect_top_shadow(tail(tail(f)), {}))
                if al_truthy(head(er))
                else xao_shadow_merge_op_only({}, xao_apply_imports_in_body(tail(tail(f)), acc, xao_collect_top_shadow(tail(tail(f)), {})))
            )
            return xao_collect_mod_exports_with_imps(tail(forms), map_put(acc, mname, emap))
        else:
            return xao_collect_mod_exports_with_imps(tail(forms), acc)

# Return true if `forms` contains a top-level `(module <mname> ...)` matching `mname` case-insensitively.
def xao_has_top_module_p(forms: list[Any], mname: str) -> bool:
    if (forms is None):
        return None
    elif (pairp(head(forms)) and
        al_eq(head(head(forms)), sym("module")) and
        (xao_proper_list_len(head(forms)) >= 2) and
        symbolp(head(tail(head(forms)))) and
        al_equal(string_downcase(str(head(tail(head(forms))))), mname)):
        return True
    else:
        return xao_has_top_module_p(tail(forms), mname)

# Merge exported symbol tables from an externally imported module file (wrapped or bare) into `mod-exps`.
def xao_collect_ext_mod_exports(ext_forms: list[Any], mname: str, mod_exps: XaoModExports) -> XaoModExports:
    me0 = xao_collect_mod_exports(ext_forms, mod_exps)
    me1 = xao_collect_mod_exports_with_imps(ext_forms, me0)
    if al_truthy(xao_has_top_module_p(ext_forms, mname)):
        return me1
    else:
        er = xao_collect_mod_body_exps(ext_forms, {}, None)
        emap = (
            xao_rekind_exports(tail(er), xao_collect_top_shadow(ext_forms, {}))
            if al_truthy(head(er))
            else xao_shadow_merge_op_only({}, xao_apply_imports_in_body(ext_forms, me1, xao_collect_top_shadow(ext_forms, {})))
        )
        return map_put(me1, mname, emap)

# Map each in-file module name to its exported symbol table (keeping exportless modules shadow-only `'type`).
def xao_collect_mod_exports(forms: list[Any], acc: XaoModExports) -> XaoModExports:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            (xao_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            mname = string_downcase(str(head(tail(f))))
            er = xao_collect_mod_body_exps(tail(tail(f)), {}, None)
            own = xao_collect_top_shadow(tail(tail(f)), {})
            emap = (
                xao_rekind_exports(tail(er), own)
                if al_truthy(head(er))
                else xao_shadow_merge_op_only({}, own)
            )
            return xao_collect_mod_exports(tail(forms), map_put(acc, mname, emap))
        else:
            return xao_collect_mod_exports(tail(forms), acc)

# Check whether a byte is a valid leading character of a module or alias segment (ASCII letter or underscore).
def xao_mod_seg_start_p(c: int) -> bool:
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Check whether a byte is valid inside a module or alias segment (alphanumeric, underscore, or hyphen).
def xao_mod_seg_char_p(c: int) -> bool:
    return al_or(
        xao_mod_seg_start_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Tail-recursively validate remaining bytes of a single module alias segment.
def xao_valid_mod_seg_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(xao_mod_seg_char_p(al_at(s, i))):
        return xao_valid_mod_seg_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Validate a single module alias segment (1..64 bytes, leading letter/underscore, rest alphanumeric/_/-).
def xao_valid_mod_seg_p(s: str) -> bool:
    n = al_len(s)
    return (
        (
            (xao_valid_mod_seg_loop(s, 1, n) if al_truthy(xao_mod_seg_start_p(al_at(s, 0))) else None)
            if (n <= 64)
            else None
        )
        if (n >= 1)
        else None
    )

# Tail-recursively validate 1..8 dot-separated module segments with safe identifier characters.
def xao_valid_mod_name_loop(s: str, i: int, n: int, seg_len: int, seg_cnt: int) -> bool:
    if (i >= n):
        return (al_bool((seg_len > 0)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if (al_num_eq(seg_len, 0) or (seg_cnt >= 8)):
                return None
            else:
                return xao_valid_mod_name_loop(s, al_wrap((i + 1)), n, 0, al_wrap((seg_cnt + 1)))
        elif al_num_eq(seg_len, 0):
            if al_truthy(xao_mod_seg_start_p(c)):
                return xao_valid_mod_name_loop(s, al_wrap((i + 1)), n, 1, seg_cnt)
            else:
                return None
        elif al_truthy(xao_mod_seg_char_p(c)):
            return xao_valid_mod_name_loop(s, al_wrap((i + 1)), n, al_wrap((seg_len + 1)), seg_cnt)
        else:
            return None

# Enforce Alien module name syntax (1..64 bytes, 1..8 dotted identifier segments), blocking path traversal.
def xao_valid_mod_name_p(s: str) -> bool:
    n = al_len(s)
    return ((xao_valid_mod_name_loop(s, 0, n, 0, 1) if (n <= 64) else None) if (n >= 1) else None)

# Tail-recursively split a validated dotted module name on '.' into relative path segments.
def xao_split_mod_segs_loop(s: str, i: int, n: int, start: int, acc: XaoStrList) -> XaoStrList:
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), 46):
        return xao_split_mod_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(al_sub(s, start, i), acc))
    else:
        return xao_split_mod_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Map a validated dotted module name like "sub.evil" to its relative file path "sub/evil.aln".
def xao_mod_name_to_relpath(name: str) -> str:
    return (xao_join(xao_split_mod_segs_loop(name, 0, al_len(name), 0, None), "/") + ".aln")

# Return true if every element of an :only symbol list is a symbol without a '/' separator.
def xao_all_syms_no_slash_p(xs: list[Any]) -> bool:
    if (xs is None):
        return True
    elif (symbolp(head(xs)) and (not al_truthy(xao_str_has_slash(str(head(xs)))))):
        return xao_all_syms_no_slash_p(tail(xs))
    else:
        return None

# Strictly parse Alien (import mod [:as alias] [:only (...)]) options, returning #(ok-p alias has-only only-list).
def xao_parse_import_opts_strict(opts: list[Any], alias, has_only: bool, only_list: list[Any]) -> list[Any]:
    if (opts is None):
        return [True, alias, has_only, only_list]
    else:
        k = head(opts)
        if (not symbolp(k)):
            return [None, None, None, None]
        else:
            ks = string_downcase(str(k))
            if al_equal(ks, ":as"):
                if ((not (alias is None)) or (not pairp(tail(opts))) or (not symbolp(head(tail(opts))))):
                    return [None, None, None, None]
                else:
                    al = string_downcase(str(head(tail(opts))))
                    if al_truthy(xao_valid_mod_seg_p(al)):
                        return xao_parse_import_opts_strict(tail(tail(opts)), al, has_only, only_list)
                    else:
                        return [None, None, None, None]
            elif al_equal(ks, ":only"):
                if (al_truthy(has_only) or
                    (not pairp(tail(opts))) or
                    (not al_truthy(xao_proper_list_p(head(tail(opts))))) or
                    (not al_truthy(xao_all_syms_no_slash_p(head(tail(opts)))))):
                    return [None, None, None, None]
                else:
                    return xao_parse_import_opts_strict(tail(tail(opts)), alias, True, head(tail(opts)))
            else:
                return [None, None, None, None]

# Extend the lexical shadow map with any unqualified names brought into scope by an (import ...) form.
def xao_apply_import_shadow(imp_form, mod_exps: XaoModExports, shadow: XaoShadowSet) -> XaoShadowSet:
    if (not (pairp(imp_form) and
        al_eq(head(imp_form), sym("import")) and
        pairp(tail(imp_form)) and
        symbolp(head(tail(imp_form))))):
        return shadow
    else:
        mname = string_downcase(str(head(tail(imp_form))))
        opts = (
            xao_parse_import_opts_strict(tail(tail(imp_form)), None, None, None)
            if al_truthy(xao_proper_list_p(tail(tail(imp_form))))
            else [None, None, None, None]
        )
        opts_ok = al_at(opts, 0)
        alias = al_at(opts, 1)
        has_only = al_at(opts, 2)
        only_list = al_at(opts, 3)
        if (opts_ok is None):
            return shadow
        elif (not (alias is None)):
            return shadow
        elif al_truthy(has_only):
            return xao_append_only_syms(only_list, mod_exps.get(mname), shadow)
        else:
            emap = mod_exps.get(mname)
            if (emap is None):
                return shadow
            else:
                return xao_shadow_merge_preserve_val(shadow, emap)

# Apply all (import ...) forms inside a module body to build its effective shadow map.
def xao_apply_imports_in_body(body: list[Any], mod_exps: XaoModExports, shadow: XaoShadowSet) -> XaoShadowSet:
    if (body is None):
        return shadow
    else:
        f = head(body)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            return xao_apply_imports_in_body(tail(body), mod_exps, xao_apply_import_shadow(f, mod_exps, shadow))
        else:
            return xao_apply_imports_in_body(tail(body), mod_exps, shadow)

# True when some used step names a law that is not a built-in (user-supplied, unchecked).
# Verified counts carry custom-law defuns as 1000000 each; decoded in xao-optimize-program-cert-ex.
def xao_any_custom_name_p(names: XaoStrList, bmap: XaoSymSet) -> bool:
    if (names is None):
        return None
    elif (not (string_to_symbol(head(names)) in bmap)):
        return True
    else:
        return xao_any_custom_name_p(tail(names), bmap)

# Return true if any proof certificate in a function's body used a non-built-in custom law.
def xao_certs_use_custom_p(certs: list[Any], bmap: XaoSymSet) -> bool:
    lnames, _snames = xao_pcert_list_collect_rules(certs, None, None)
    return xao_any_custom_name_p(lnames, bmap)

# Filter a shadow map to ONLY symbols that Lean cert validation/proof emission can ever consult
# (the 34 ops in xao-cert-op-info plus list/let/let*/t/__xa_nil_sym and any builtin/law ops).
# Avoids copying O(N_defuns) top-shadow entries inside every cert record across pmap-vec workers!
def xao_cert_shadow_keys() -> list[Any]:
    return [
        sym("+"),
        sym("-"),
        sym("*"),
        sym("fx+"),
        sym("fx-"),
        sym("fx*"),
        sym("fxand"),
        sym("fxor"),
        sym("fxxor"),
        sym("fxshl"),
        sym("fxshr"),
        sym("fx<"),
        sym("fx>"),
        sym("fx<="),
        sym("fx>="),
        sym("fx="),
        sym("<"),
        sym(">"),
        sym("<="),
        sym(">="),
        sym("="),
        sym("equal"),
        sym("not"),
        sym("null"),
        sym("pairp"),
        sym("numberp"),
        sym("car"),
        sym("cdr"),
        sym("reverse"),
        sym("cons"),
        sym("append"),
        sym("and"),
        sym("or"),
        sym("if"),
        sym("list"),
        sym("let"),
        sym("let*"),
        True,
        sym("__xa_nil_sym"),
        sym("/"),
        sym("mod"),
        sym("eq"),
        sym("stringp"),
        sym("symbolp"),
        sym("vecp"),
        sym("mapp"),
        sym("pidp"),
        sym("f64p"),
        sym("f32-vecp"),
        sym("f64-vecp"),
        sym("i32-vecp"),
        sym("u8-vecp"),
        sym("len"),
        sym("length"),
        sym("string-length"),
        sym("vec-len"),
        sym("map-len"),
        sym("char-code"),
        sym("vec"),
        sym("quote"),
        sym("lambda"),
        sym("progn")
    ]

# Retain only keys from `ks` that appear in shadow map `sh` when building a minimal certificate shadow map,
# carrying each key's kind (`t` value binding vs `'type`) across unchanged.
def xao_narrow_cert_shadow_loop(ks: list[Any], sh: XaoShadowSet, acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if (k in sh):
            return xao_narrow_cert_shadow_loop(tail(ks), sh, map_put(acc, k, al_map_get_or(sh, k, True)))
        else:
            return xao_narrow_cert_shadow_loop(tail(ks), sh, acc)

# Project a scope's shadow map onto the fixed set of certificate-relevant operator names so Lean proof certificates stay compact.
def xao_narrow_cert_shadow(sh) -> XaoShadowSet:
    if ((sh is None) or al_num_eq(al_len(sh), 0)):
        return {}
    else:
        return xao_narrow_cert_shadow_loop(xao_cert_shadow_keys(), sh, {})

# Check whether an already-split return base type names a user-defined struct, ADT, or type parameter.
def xao_user_struct_base_p(base) -> bool:
    if (base is None):
        return None
    elif al_truthy(xao_sym_bang_p(base)):
        return None
    elif symbolp(base):
        return al_bool((not al_truthy(xao_builtin_type_name_p(string_downcase(str(base))))))
    elif (pairp(base) and symbolp(head(base))):
        hs = string_downcase(str(head(base)))
        return (al_equal(hs, "struct") or al_bool((not al_truthy(xao_builtin_type_ctor_p(hs)))))
    else:
        return None

# Pure per-defun optimizer with `(type ...)` alias map `aliases`, returning (values opt-form dcnt rcnt vcnt crecs-list).
def xao_opt_one_defun_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap, aliases):
    kw = nth(0, f)
    fhdr = nth(1, f)
    fname = xao_fn_hdr_name(fhdr)
    tpset = xao_tparams_set(xao_fn_hdr_tparams(fhdr), {})
    epset = xao_eparams_set(xao_fn_hdr_eparams(fhdr), {})
    tctx = xao_make_tctx(epset, aliases)
    params = nth(2, f)
    rest = tail(tail(tail(f)))
    pok, _fps, _rp = xao_parse_params_with(params, True, True, tpset, tctx)
    if (pok is None):
        return (f, 1, 0, 0, None)
    else:
        prefix, body = xao_split_def_parts_with(rest, epset)
        rawret = xao_prefix_ret_type(prefix)
        rbase = (
            None
            if (rawret is None)
            else head(xao_split_ret_refinement_with_ctx(rawret, tpset, tctx, top_shadow))
        )
        rok = (True if (rawret is None) else xao_type_expr_p_with_eff(rbase, tpset, tctx, True))
        if (rok is None):
            return (f, 1, 0, 0, None)
        else:
            allow_big = xao_user_struct_base_p(rbase)
            psh, piv0 = xao_split_param_info(params, top_shadow, {}, allow_big)
            setq_vars = xao_collect_setq_vars_list(body, None)
            has_setq = al_bool((not (setq_vars is None)))
            piv = (xao_intvars_del_mut_syms(setq_vars, piv0) if al_truthy(has_setq) else piv0)
            obody0, ok, chg0, body_certs0 = (
    lambda root_k:
        (
            xao_opt_expr_list(body, laws, max_iters, node_cap, impure_fns, psh, piv, has_setq, tctx, None, None, True, None)
            if (root_k is None)
            else xao_opt_root_body(head(body), laws, max_iters, node_cap, impure_fns, psh, piv, has_setq, tctx, root_k)
        )
)(xao_def_root_class(fhdr, prefix, body))
            obody = (xao_def_body_keep_header(prefix, body, obody0) if al_truthy(chg0) else obody0)
            chg = ((al_eq(obody, obody0) or al_bool((not al_equal(obody, body)))) if al_truthy(chg0) else None)
            body_certs = (body_certs0 if al_eq(obody, obody0) else (None if al_eq(obody, body) else cons(None, tail(body_certs0))))
            cert_psh = (xao_narrow_cert_shadow(psh) if (al_truthy(require_lean_cert) and al_truthy(chg)) else None)
            revert_p = (
                (
                    al_bool((not al_truthy(xao_defun_certifiable_p(params, allow_big, body, obody, body_certs, chg, ok, cert_psh, bmap))))
                    if al_truthy(chg)
                    else None
                )
                if al_truthy(require_lean_cert)
                else None
            )
            use_obody = (body if al_truthy(revert_p) else obody)
            use_certs = (None if al_truthy(revert_p) else body_certs)
            use_chg = (None if al_truthy(revert_p) else chg)
            use_ok = (True if al_truthy(revert_p) else ok)
            nf = (
                f
                if (al_truthy(revert_p) or (chg is None))
                else cons(kw, cons(fhdr, cons(params, xao_append_fast(prefix, use_obody))))
            )
            nrcnt = (1 if al_truthy(use_chg) else 0)
            custom_p = (
                (xao_certs_use_custom_p(body_certs, bmap) if al_truthy(use_ok) else None)
                if al_truthy(use_chg)
                else None
            )
            nvcnt = (0 if (not (al_truthy(use_chg) and al_truthy(use_ok))) else (1000000 if al_truthy(custom_p) else 1))
            crecs = (
                [[fname, params, allow_big, body, use_obody, use_certs, use_chg, use_ok, cert_psh, piv]]
                if (al_truthy(require_lean_cert) and al_truthy(use_chg) and al_truthy(use_ok))
                else None
            )
            return (nf, 1, nrcnt, nvcnt, crecs)

# Pure per-defun optimizer without pre-collected aliases.
def xao_opt_one_defun_form(f, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap):
    return xao_opt_one_defun_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap, None)

# Pure per-form optimizer with alias map `aliases`, returning (values opt-form dcnt rcnt vcnt crecs-list).
def xao_opt_one_top_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, aliases):
    if al_truthy(xao_opt_module_form_p(f)):
        mar = xao_collect_and_validate_aliases(tail(tail(f)), ({} if (aliases is None) else aliases))
        if (head(mar) is None):
            return (f, xao_count_defuns(tail(tail(f)), 0), 0, 0, None)
        else:
            mod_shadow = xao_shadow_merge(top_shadow, xao_collect_top_shadow(tail(tail(f)), {}))
            mobody, mcnts, mcrecs = xao_opt_program_loop_ex_a(tail(tail(f)), laws, max_iters, node_cap, impure_fns, mod_shadow, mod_exps, require_lean_cert, bmap, allow_par, tail(mar))
            return (cons(sym("module"), cons(head(tail(f)), mobody)), al_at(mcnts, 0), al_at(mcnts, 1), al_at(mcnts, 2), mcrecs)
    elif (pairp(f) and
        al_truthy(xao_defun_head_p(head(f))) and
        (xao_proper_list_len(f) >= 4) and
        al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) and
        al_truthy(xao_proper_list_p(nth(2, f)))):
        return xao_opt_one_defun_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap, aliases)
    else:
        return (f, 0, 0, 0, None)

# Pure per-form optimizer returning (values opt-form dcnt rcnt vcnt crecs-list)
def xao_opt_one_top_form(f, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par):
    return xao_opt_one_top_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, None)

# Packed single-form task wrapper returning (vec opt-form dcnt rcnt vcnt crecs-list)
def xao_opt_one_form_task(f, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap):
    nf, dd, dr, dv, fcrecs = xao_opt_one_top_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, {}, require_lean_cert, bmap, None, None)
    return [nf, dd, dr, dv, fcrecs]

# Sequential program loop with alias map `aliases`, returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs).
def xao_opt_program_seq_loop_m_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, aliases, acc, crecs, dcnt, rcnt, vcnt):
    if (forms is None):
        return (reverse(acc), [dcnt, rcnt, vcnt], reverse(crecs))
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            nshadow = xao_apply_import_shadow(f, mod_exps, top_shadow)
            return xao_opt_program_seq_loop_m_a(tail(forms), laws, max_iters, node_cap, impure_fns, nshadow, mod_exps, require_lean_cert, bmap, allow_par, aliases, cons(f, acc), crecs, dcnt, rcnt, vcnt)
        else:
            nf, dd, dr, dv, fcrecs = xao_opt_one_top_form_a(f, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, aliases)
            return xao_opt_program_seq_loop_m_a(tail(forms), laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, aliases, cons(nf, acc), (crecs if (fcrecs is None) else xao_rev_append(fcrecs, crecs)), al_wrap((dcnt + dd)), al_wrap((rcnt + dr)), al_wrap((vcnt + dv)))

# Sequential program loop returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs)
def xao_opt_program_seq_loop_m(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, acc, crecs, dcnt, rcnt, vcnt):
    return xao_opt_program_seq_loop_m_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, None, acc, crecs, dcnt, rcnt, vcnt)

# Sequential whole-program optimization driver collecting in-file module exports first.
def xao_opt_program_seq_loop(forms, laws, max_iters, node_cap, impure_fns, top_shadow, require_lean_cert, bmap, allow_par, acc, crecs, dcnt, rcnt, vcnt):
    ar = xao_collect_and_validate_aliases(forms, {})
    if (head(ar) is None):
        return (forms, [xao_count_defuns(forms, 0), 0, 0], None)
    else:
        return xao_opt_program_seq_loop_m_a(forms, xao_ensure_law_index(laws), max_iters, node_cap, impure_fns, top_shadow, xao_collect_mod_exports(forms, {}), require_lean_cert, bmap, allow_par, tail(ar), acc, crecs, dcnt, rcnt, vcnt)

# Pre-tag each top-level form with its effective shadow map across sequential (import ...) forms
def xao_pair_forms_with_shadow(forms, shadow, mod_exps, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            nshadow = xao_apply_import_shadow(f, mod_exps, shadow)
            return xao_pair_forms_with_shadow(tail(forms), nshadow, mod_exps, cons(cons(shadow, f), acc))
        else:
            return xao_pair_forms_with_shadow(tail(forms), shadow, mod_exps, cons(cons(shadow, f), acc))

# Optimize a chunk of shadow-tagged top-level forms sequentially under `aliases` and accumulate counts and proof records.
def xao_opt_pforms_seq_loop_a(pforms, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, aliases, acc, crecs, dcnt, rcnt, vcnt):
    if (pforms is None):
        return (reverse(acc), [dcnt, rcnt, vcnt], reverse(crecs))
    else:
        pf = head(pforms)
        fshadow = head(pf)
        f = tail(pf)
        nf, dd, dr, dv, fcrecs = xao_opt_one_top_form_a(f, laws, max_iters, node_cap, impure_fns, fshadow, mod_exps, require_lean_cert, bmap, None, aliases)
        return xao_opt_pforms_seq_loop_a(tail(pforms), laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, aliases, cons(nf, acc), (crecs if (fcrecs is None) else xao_rev_append(fcrecs, crecs)), al_wrap((dcnt + dd)), al_wrap((rcnt + dr)), al_wrap((vcnt + dv)))

# Worker entrypoint optimizing one AST-weighted chunk of top-level forms under `aliases` for pmap-vec parallel execution.
def xao_opt_program_chunk_a(pforms, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, aliases):
    oforms, cnts, crecs = xao_opt_pforms_seq_loop_a(pforms, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, aliases, None, None, 0, 0, 0)
    return [oforms, cnts, crecs]

# Worker entrypoint optimizing one AST-weighted chunk of top-level forms without pre-collected aliases.
def xao_opt_program_chunk(pforms, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap):
    return xao_opt_program_chunk_a(pforms, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, None)

# AST-weighted 4-chunk deterministic splitter for balanced 4-core pmap-vec dispatch
# Estimate optimization work weight for a top-level form using its AST size (defuns and modules weighted, others 1).
def xao_form_opt_weight(f) -> int:
    if (pairp(f) and (al_truthy(xao_defun_head_p(head(f))) or al_eq(head(f), sym("module")))):
        return al_wrap((xao_ast_size(f) + 1))
    else:
        return 1

# Annotate each item with its integer optimization weight using a checked weight function and sum the total weight.
def xao_weigh_items_loop[A](items: list[A], weight_fn: Callable[[A], int], tot: int, acc: list[tuple[int, A]]) -> tuple[int, list[tuple[int, A]]]:
    if (items is None):
        return (tot, reverse(acc))
    else:
        it = head(items)
        w = weight_fn(it)
        return xao_weigh_items_loop(tail(items), weight_fn, al_wrap((tot + w)), cons(cons(w, it), acc))

# Strip weight prefixes from a list of weighted items.
def xao_unwrap_wforms_loop[A, B](wforms: list[tuple[A, B]], acc: list[B]) -> list[B]:
    if (wforms is None):
        return reverse(acc)
    else:
        return xao_unwrap_wforms_loop(tail(wforms), cons(tail(head(wforms)), acc))

# Greedily slice a prefix of weighted items closest to a target weight budget.
def xao_take_weight_chunk[A](wforms: list[tuple[int, A]], target: int, cur_w: int, acc: list[A]) -> tuple[list[A], list[tuple[int, A]], int]:
    if (wforms is None):
        return (reverse(acc), None, cur_w)
    else:
        item = head(wforms)
        w = head(item)
        f = tail(item)
        nw = al_wrap((cur_w + w))
        if ((not (acc is None)) and (nw > target) and (al_wrap((nw - target)) > al_wrap((target - cur_w)))):
            return (reverse(acc), wforms, cur_w)
        else:
            return xao_take_weight_chunk(tail(wforms), target, nw, cons(f, acc))

# Partition items into 4 weight-balanced deterministic chunks using a checked weight function.
def xao_split_4_chunks_by[A](items: list[A], weight_fn: Callable[[A], int]) -> list[list[A]]:
    tot, wforms0 = xao_weigh_items_loop(items, weight_fn, 0, None)
    t0 = al_div(tot, 4)
    ch0, rem1, w0 = xao_take_weight_chunk(wforms0, t0, 0, None)
    remw1 = al_wrap((tot - w0))
    t1 = al_div(remw1, 3)
    ch1, rem2, w1 = xao_take_weight_chunk(rem1, t1, 0, None)
    remw2 = al_wrap((remw1 - w1))
    t2 = al_div(remw2, 2)
    ch2, rem3, _w2 = xao_take_weight_chunk(rem2, t2, 0, None)
    ch3 = xao_unwrap_wforms_loop(rem3, None)
    return [ch0, ch1, ch2, ch3]

# Partition shadow-tagged top-level forms into 4 AST-balanced deterministic chunks for 4-core pmap-vec optimization.
def xao_split_4_chunks(pforms: list[tuple[XaoShadowSet, Any]]) -> list[list[tuple[XaoShadowSet, Any]]]:
    return xao_split_4_chunks_by(pforms, (lambda pf: xao_form_opt_weight(tail(pf))))

# Run a checked worker function across a vector of work chunks in parallel via pmap-vec.
def xao_pmap_chunks[A, B](worker: Callable[[A], B], chunks: list[A]) -> list[B]:
    return pmap_vec(worker, chunks)

# Reassemble optimized forms, rewrite/verification counts, and Lean cert records from 4 parallel chunks in exact order.
def xao_merge_chunk_results(res: list[list[Any]]) -> tuple[list[Any], list[Any], list[list[Any]]]:
    r0 = al_at(res, 0)
    r1 = al_at(res, 1)
    r2 = al_at(res, 2)
    r3 = al_at(res, 3)
    c0 = al_at(r0, 1)
    c1 = al_at(r1, 1)
    c2 = al_at(r2, 1)
    c3 = al_at(r3, 1)
    dcnt = al_wrap((al_wrap((al_at(c0, 0) + al_at(c1, 0))) + al_wrap((al_at(c2, 0) + al_at(c3, 0)))))
    rcnt = al_wrap((al_wrap((al_at(c0, 1) + al_at(c1, 1))) + al_wrap((al_at(c2, 1) + al_at(c3, 1)))))
    vcnt = al_wrap((al_wrap((al_at(c0, 2) + al_at(c1, 2))) + al_wrap((al_at(c2, 2) + al_at(c3, 2)))))
    oforms = xao_append_fast(al_at(r0, 0), xao_append_fast(al_at(r1, 0), xao_append_fast(al_at(r2, 0), al_at(r3, 0))))
    crecs = xao_append_fast(al_at(r0, 2), xao_append_fast(al_at(r1, 2), xao_append_fast(al_at(r2, 2), al_at(r3, 2))))
    return (oforms, [dcnt, rcnt, vcnt], crecs)

# Detect whether a program contains any top-level `import` form so parallel chunking knows whether per-form import shadowing must be precomputed.
def xao_has_top_import_p(forms: list[Any]) -> bool:
    if (forms is None):
        return None
    elif (pairp(head(forms)) and al_eq(head(head(forms)), sym("import"))):
        return True
    else:
        return xao_has_top_import_p(tail(forms))

# Optimize one chunk of top-level forms sharing a uniform `top-shadow` map and `aliases`.
def xao_opt_forms_chunk_uniform_a(forms: list[Any], laws, max_iters: int, node_cap: int, impure_fns, top_shadow: XaoShadowSet, mod_exps: XaoModExports, require_lean_cert: bool, bmap: XaoSymSet, aliases) -> list[Any]:
    oforms, cnts, crecs = xao_opt_program_seq_loop_m_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, None, aliases, None, None, 0, 0, 0)
    return [oforms, cnts, crecs]

# Optimize one chunk of top-level forms sharing a uniform `top-shadow` map without pre-collected aliases.
def xao_opt_forms_chunk_uniform(forms: list[Any], laws, max_iters: int, node_cap: int, impure_fns, top_shadow: XaoShadowSet, mod_exps: XaoModExports, require_lean_cert: bool, bmap: XaoSymSet) -> list[Any]:
    return xao_opt_forms_chunk_uniform_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, None)

# Partition plain top-level forms into 4 weight-balanced chunks for parallel optimization via `pmap-vec`.
def xao_split_4_chunks_plain(forms: list[Any]) -> list[list[Any]]:
    return xao_split_4_chunks_by(forms, xao_form_opt_weight)

# Whole-program optimizer with alias map `aliases`, returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs).
def xao_opt_program_loop_ex_a(forms: list[Any], laws, max_iters: int, node_cap: int, impure_fns, top_shadow: XaoShadowSet, mod_exps: XaoModExports, require_lean_cert: bool, bmap: XaoSymSet, allow_par: bool, aliases):
    if ((allow_par is None) or (xao_proper_list_len(forms) < 8)):
        return xao_opt_program_seq_loop_m_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, aliases, None, None, 0, 0, 0)
    elif al_truthy(xao_has_top_import_p(forms)):
        __th_1 = None
        __th_2 = xao_pair_forms_with_shadow(forms, top_shadow, mod_exps, __th_1)
        __th_3 = xao_split_4_chunks(__th_2)
        __th_4 = xao_pmap_chunks((lambda ch: xao_opt_program_chunk_a(ch, laws, max_iters, node_cap, impure_fns, mod_exps, require_lean_cert, bmap, aliases)), __th_3)
        return xao_merge_chunk_results(__th_4)
    else:
        __th_1 = forms
        __th_2 = xao_split_4_chunks_plain(__th_1)
        __th_3 = xao_pmap_chunks((lambda ch: xao_opt_forms_chunk_uniform_a(ch, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, aliases)), __th_2)
        return xao_merge_chunk_results(__th_3)

# Whole-program optimizer without pre-collected aliases, returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs).
def xao_opt_program_loop_ex(forms: list[Any], laws, max_iters: int, node_cap: int, impure_fns, top_shadow: XaoShadowSet, mod_exps: XaoModExports, require_lean_cert: bool, bmap: XaoSymSet, allow_par: bool):
    return xao_opt_program_loop_ex_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, allow_par, None)

# Top-level program optimization loop with module-export resolution and parallel dispatch enabled.
def xao_opt_program_loop(forms: list[Any], laws, max_iters: int, node_cap: int, impure_fns, top_shadow: XaoShadowSet, require_lean_cert: bool, bmap: XaoSymSet):
    ar = xao_collect_and_validate_aliases(forms, {})
    if (head(ar) is None):
        return (forms, [xao_count_defuns(forms, 0), 0, 0], None)
    else:
        return xao_opt_program_loop_ex_a(forms, laws, max_iters, node_cap, impure_fns, top_shadow, xao_collect_mod_exports(forms, {}), require_lean_cert, bmap, True, tail(ar))

# Optimize a whole program under an initial `top-shadow` map and return rewritten forms, node/rewrite statistics, and Lean certificate records.
def xao_optimize_program_cert_with_shadow_ex(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, top_shadow: XaoShadowSet, mod_exps: XaoModExports):
    orig_nodes = xao_prog_ast_size(forms)
    ar = xao_collect_and_validate_aliases(forms, {})
    if (head(ar) is None):
        return (forms, [xao_count_defuns(forms, 0), 0, 0, orig_nodes, orig_nodes, 0], None)
    else:
        aliases = tail(ar)
        impure_fns = xao_find_impure_defuns_with(forms, aliases)
        law_idx = xao_ensure_law_index(laws)
        bmap = xao_builtin_law_names_map()
        oforms, cnts, crecs = xao_opt_program_loop_ex_a(forms, law_idx, max_iters, node_cap, impure_fns, top_shadow, mod_exps, require_lean_cert, bmap, True, aliases)
        rcnt = al_at(cnts, 1)
        opt_nodes = (orig_nodes if al_num_eq(rcnt, 0) else xao_prog_ast_size(oforms))
        return (oforms, [
            al_at(cnts, 0),
            rcnt,
            (al_at(cnts, 2) % 1000000),
            orig_nodes,
            opt_nodes,
            al_div(al_at(cnts, 2), 1000000)
        ], crecs)

# Optimize a whole program under a given `top-shadow` map while computing in-file module exports on demand.
def xao_optimize_program_cert_with_shadow(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, top_shadow: XaoShadowSet):
    return xao_optimize_program_cert_with_shadow_ex(forms, laws, max_iters, node_cap, require_lean_cert, top_shadow, xao_collect_mod_exports(forms, {}))

# Run whole-program optimization with impurity/shadow analysis, decoding verified vs unverified-custom rewrite counts.
def xao_optimize_program_cert_ex(forms, laws, max_iters, node_cap, require_lean_cert):
    return xao_optimize_program_cert_with_shadow(forms, laws, max_iters, node_cap, require_lean_cert, xao_collect_top_shadow(forms, {}))

# Optimize a program while enforcing Lean 4 certificateability (reverting uncertifiable rewrites).
def xao_optimize_program_cert(forms, laws, max_iters, node_cap):
    return xao_optimize_program_cert_ex(forms, laws, max_iters, node_cap, True)

# Optimize a program without requiring Lean 4 certificate emission, returning forms and summary counts.
def xao_optimize_program(forms, laws, max_iters, node_cap):
    oforms, sv, _crecs = xao_optimize_program_cert_ex(forms, laws, max_iters, node_cap, None)
    return (oforms, al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4))

# Search byte strings with the native scanner rather than walking candidate offsets in Alien.
def xao_str_contains_p(hay: str, needle: str) -> bool:
    return (al_bool(al_num_eq(al_len(needle), 0)) or al_bool((string_find(hay, needle, 0) >= 0)))

# Test a literal prefix without slicing or walking its bytes in Alien.
def xao_str_starts_with_p(s: str, pfx: str) -> bool:
    return string_eq_at(s, 0, pfx)

# Concatenate certificate fragments with the native separator-aware builder.
def xao_join(items: XaoStrList, sep: str) -> str:
    return string_join(items, sep)

# Identify Lean 4 reserved keywords and forbidden proof tokens (sorry, axiom, native_decide) for identifier escaping.
def xao_lean_keyword_p(s):
    return (
        al_equal(s, "def") or
        (
            al_equal(s, "end") or
            (
                al_equal(s, "if") or
                (
                    al_equal(s, "then") or
                    (
                        al_equal(s, "else") or
                        (
                            al_equal(s, "match") or
                            (
                                al_equal(s, "with") or
                                (
                                    al_equal(s, "let") or
                                    (
                                        al_equal(s, "in") or
                                        (
                                            al_equal(s, "do") or
                                            (
                                                al_equal(s, "fun") or
                                                (
                                                    al_equal(s, "by") or
                                                    (
                                                        al_equal(s, "where") or
                                                        (
                                                            al_equal(s, "import") or
                                                            (
                                                                al_equal(s, "namespace") or
                                                                (
                                                                    al_equal(s, "theorem") or
                                                                    (
                                                                        al_equal(s, "lemma") or
                                                                        (
                                                                            al_equal(s, "inductive") or
                                                                            (
                                                                                al_equal(s, "structure") or
                                                                                (
                                                                                    al_equal(s, "class") or
                                                                                    (
                                                                                        al_equal(s, "instance") or
                                                                                        (
                                                                                            al_equal(s, "return") or
                                                                                            (
                                                                                                al_equal(s, "for") or
                                                                                                (
                                                                                                    al_equal(s, "partial") or
                                                                                                    (
                                                                                                        al_equal(s, "mutual") or
                                                                                                        (
                                                                                                            al_equal(s, "open") or
                                                                                                            (
                                                                                                                al_equal(s, "variable") or
                                                                                                                (
                                                                                                                    al_equal(s, "section") or
                                                                                                                    (
                                                                                                                        al_equal(s, "private") or
                                                                                                                        (
                                                                                                                            al_equal(s, "protected") or
                                                                                                                            (
                                                                                                                                al_equal(s, "abbrev") or
                                                                                                                                (
                                                                                                                                    al_equal(s, "axiom") or
                                                                                                                                    (
                                                                                                                                        al_equal(s, "opaque") or
                                                                                                                                        (
                                                                                                                                            al_equal(s, "example") or
                                                                                                                                            (
                                                                                                                                                al_equal(s, "have") or
                                                                                                                                                (
                                                                                                                                                    al_equal(s, "show") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(s, "from") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(s, "calc") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(s, "try") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(s, "deriving") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(s, "extends") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(s, "true") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(s, "false") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(s, "type") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(s, "prop") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(s, "at") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(s, "of") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(s, "to") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(s, "is") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(s, "as") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(s, "noncomputable") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(s, "forall") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(s, "exists") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(s, "sorry") or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(s, "admit") or
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_equal(s, "sorryAx") or
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_equal(s, "unsafe") or
                                                                                                                                                                                                                                        (al_equal(s, "extern") or (al_equal(s, "implemented_by") or al_equal(s, "native_decide")))
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Check whether a byte is valid in an ASCII Lean 4 identifier (letter, digit, or underscore).
def xao_lean_ident_char_p(c):
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        (
            (al_bool((c >= 65)) and al_bool((c <= 90))) or
            ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 95)))
        )
    )

# Map non-identifier Alien symbol punctuation to readable, injective Lean 4 identifier suffixes.
def xao_lean_san_char(c):
    if al_num_eq(c, 45):
        return "_"
    elif al_num_eq(c, 63):
        return "_p"
    elif al_num_eq(c, 33):
        return "_bang"
    elif al_num_eq(c, 43):
        return "_plus"
    elif al_num_eq(c, 42):
        return "_star"
    elif al_num_eq(c, 47):
        return "_slash"
    elif al_num_eq(c, 61):
        return "_eq"
    elif al_num_eq(c, 60):
        return "_lt"
    elif al_num_eq(c, 62):
        return "_gt"
    else:
        return ("_c" + str(c) + "_")

# Sanitize every character of an Alien symbol into valid Lean 4 identifier syntax.
def xao_lean_san_loop(s, i, n, start, acc):
    if (i >= n):
        if ((acc is None) and al_num_eq(start, 0)):
            return s
        else:
            acc1 = (cons(al_sub(s, start, n), acc) if (start < n) else acc)
            return bytes_concat(reverse(acc1))
    else:
        c = al_at(s, i)
        if al_truthy(xao_lean_ident_char_p(c)):
            return xao_lean_san_loop(s, al_wrap((i + 1)), n, start, acc)
        else:
            acc1 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
            return xao_lean_san_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xao_lean_san_char(c), acc1))

# Convert an Alien symbol into a hygienic Lean 4 identifier avoiding keywords and internal _lv_/_xa_ prefixes.
def xao_lean_ident(sym_2):
    raw = (str(sym_2) if symbolp(sym_2) else sym_2)
    san = xao_lean_san_loop(raw, 0, al_len(raw), 0, None)
    san1 = ("v_empty" if al_num_eq(al_len(san), 0) else san)
    c0 = al_at(san1, 0)
    san2 = (("v_" + san1) if ((c0 >= 48) and (c0 <= 57)) else san1)
    san3 = (
        ("u" + san2)
        if (al_truthy(xao_str_starts_with_p(san2, "_lv_")) or
            al_truthy(xao_str_starts_with_p(san2, "_hlv_")) or
            al_truthy(xao_str_starts_with_p(san2, "_xa_")))
        else san2
    )
    if al_truthy(xao_lean_keyword_p(san3)):
        return (san3 + "_v")
    else:
        return san3

# Sanitize a built-in law name to match its theorem name (law_<name>_sound) in alien_opt_rules.lean.
def xao_lean_law_ident(sym_2):
    s = str(sym_2)
    return xao_lean_san_loop(s, 0, al_len(s), 0, None)

# Format an integer literal for Lean 4, parenthesizing negative values.
def xao_lean_int(n):
    if (n < 0):
        return ("(" + str(n) + ")")
    else:
        return str(n)

# Escape quotes, backslashes, and control characters for Lean 4 string literals.
def xao_lean_esc_loop(s, i, n, start, acc):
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
            return xao_lean_esc_loop(s, al_wrap((i + 1)), n, start, acc)
        else:
            acc1 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
            return xao_lean_esc_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(esc, acc1))

# Format a string as a double-quoted Lean 4 literal.
def xao_lean_str(s):
    return ("\"" + xao_lean_esc_loop(s, 0, al_len(s), 0, None) + "\"")

# Prepend a string to a list only if not already present (preserving manifest uniqueness).
def xao_add_uniq_str(s: str, xs: XaoStrList) -> XaoStrList:
    return xao_add_uniq_elem(s, xs)

# Collect distinct law names and step rule names referenced in a rewrite step chain.
def xao_collect_steps_rules(steps, laws_acc, steps_acc):
    if (steps is None):
        return (laws_acc, steps_acc)
    else:
        st = head(steps)
        rname = nth(2, st)
        rs = str(rname)
        sacc1 = xao_add_uniq_str(rs, steps_acc)
        lacc1 = (laws_acc if al_eq(rname, sym("const-fold")) else xao_add_uniq_str(rs, laws_acc))
        return xao_collect_steps_rules(tail(steps), lacc1, sacc1)

# Collect used law and step names across a list of structured proof certificates.
def xao_pcert_list_collect_rules(pcs, laws_acc, steps_acc):
    if (pcs is None):
        return (laws_acc, steps_acc)
    else:
        l1, s1 = xao_pcert_collect_rules(head(pcs), laws_acc, steps_acc)
        return xao_pcert_list_collect_rules(tail(pcs), l1, s1)

# Collect used law and step names from per-binding proof certificates.
def xao_bcerts_collect_rules(bcerts, laws_acc, steps_acc):
    if (bcerts is None):
        return (laws_acc, steps_acc)
    else:
        bc = head(bcerts)
        if (bc is None):
            return xao_bcerts_collect_rules(tail(bcerts), laws_acc, steps_acc)
        else:
            l1, s1 = xao_pcert_collect_rules(al_at(bc, 3), laws_acc, steps_acc)
            return xao_bcerts_collect_rules(tail(bcerts), l1, s1)

# Recursively traverse a structured proof certificate (steps, let, let*, app, opaque) to list used rules.
def xao_pcert_collect_rules(pc, laws_acc, steps_acc):
    if (pc is None):
        return (laws_acc, steps_acc)
    else:
        tag = al_at(pc, 0)
        if al_eq(tag, sym("steps")):
            return xao_collect_steps_rules(al_at(pc, 1), laws_acc, steps_acc)
        elif (al_eq(tag, sym("let*")) or al_eq(tag, sym("let"))):
            l1, s1 = xao_bcerts_collect_rules(al_at(pc, 1), laws_acc, steps_acc)
            return xao_pcert_collect_rules(al_at(pc, 2), l1, s1)
        elif al_eq(tag, sym("app")):
            l1, s1 = xao_pcert_list_collect_rules(al_at(pc, 4), laws_acc, steps_acc)
            return xao_collect_steps_rules(al_at(pc, 5), l1, s1)
        elif al_eq(tag, sym("opaque")):
            return xao_pcert_list_collect_rules(al_at(pc, 1), laws_acc, steps_acc)
        else:
            return (laws_acc, steps_acc)

# Aggregate all law and step names used across every certified defun record for the Lean 4 manifest.
def xao_collect_crecs_rules(crecs, laws_acc, steps_acc):
    if (crecs is None):
        return (reverse(laws_acc), reverse(steps_acc))
    else:
        rec = head(crecs)
        l1, s1 = xao_pcert_list_collect_rules(al_at(rec, 5), laws_acc, steps_acc)
        return xao_collect_crecs_rules(tail(crecs), l1, s1)

# Insert the declared built-in law names into a linear lookup map.
def xao_builtin_law_names_map_loop(names: XaoSymList, m: XaoUniqSymSet) -> XaoUniqSymSet:
    if (names is None):
        return m
    else:
        return xao_builtin_law_names_map_loop(tail(names), map_put(m, head(names), True))

# Build the membership map of kernel-certified built-in law names without recompiling the law suite.
def xao_builtin_law_names_map() -> XaoSymSet:
    return xao_builtin_law_names_map_loop(xao_builtin_law_names(), {})

# Map each Alien operator supported by AlienOptRules to its arity and Lean 4 evaluator function name.
def xao_cert_op_info(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("+")):
        return cons(2, "evalAdd")
    elif al_equal(__xar_case_k, sym("-")):
        return cons(2, "evalSub")
    elif al_equal(__xar_case_k, sym("*")):
        return cons(2, "evalMul")
    elif al_equal(__xar_case_k, sym("fx+")):
        return cons(2, "evalFxAdd")
    elif al_equal(__xar_case_k, sym("fx-")):
        return cons(2, "evalFxSub")
    elif al_equal(__xar_case_k, sym("fx*")):
        return cons(2, "evalFxMul")
    elif al_equal(__xar_case_k, sym("fxand")):
        return cons(2, "evalFxAnd")
    elif al_equal(__xar_case_k, sym("fxor")):
        return cons(2, "evalFxOr")
    elif al_equal(__xar_case_k, sym("fxxor")):
        return cons(2, "evalFxXor")
    elif al_equal(__xar_case_k, sym("fxshl")):
        return cons(2, "evalFxShl")
    elif al_equal(__xar_case_k, sym("fxshr")):
        return cons(2, "evalFxShr")
    elif al_equal(__xar_case_k, sym("fx<")):
        return cons(2, "evalFxLt")
    elif al_equal(__xar_case_k, sym("fx>")):
        return cons(2, "evalFxGt")
    elif al_equal(__xar_case_k, sym("fx<=")):
        return cons(2, "evalFxLe")
    elif al_equal(__xar_case_k, sym("fx>=")):
        return cons(2, "evalFxGe")
    elif al_equal(__xar_case_k, sym("fx=")):
        return cons(2, "evalFxEq")
    elif al_equal(__xar_case_k, sym("<")):
        return cons(2, "evalLt")
    elif al_equal(__xar_case_k, sym(">")):
        return cons(2, "evalGt")
    elif al_equal(__xar_case_k, sym("<=")):
        return cons(2, "evalLe")
    elif al_equal(__xar_case_k, sym(">=")):
        return cons(2, "evalGe")
    elif al_equal(__xar_case_k, sym("=")):
        return cons(2, "evalNumEq")
    elif al_equal(__xar_case_k, sym("equal")):
        return cons(2, "evalEqual")
    elif al_equal(__xar_case_k, sym("not")):
        return cons(1, "evalNot")
    elif al_equal(__xar_case_k, sym("null")):
        return cons(1, "evalNull")
    elif al_equal(__xar_case_k, sym("pairp")):
        return cons(1, "evalPairp")
    elif al_equal(__xar_case_k, sym("numberp")):
        return cons(1, "evalNumberp")
    elif al_equal(__xar_case_k, sym("car")):
        return cons(1, "evalCar")
    elif al_equal(__xar_case_k, sym("cdr")):
        return cons(1, "evalCdr")
    elif al_equal(__xar_case_k, sym("reverse")):
        return cons(1, "evalReverse")
    elif al_equal(__xar_case_k, sym("cons")):
        return cons(2, "evalCons")
    elif al_equal(__xar_case_k, sym("append")):
        return cons(2, "evalAppend")
    elif al_equal(__xar_case_k, sym("and")):
        return cons(2, "evalAnd")
    elif al_equal(__xar_case_k, sym("or")):
        return cons(2, "evalOr")
    elif al_equal(__xar_case_k, sym("if")):
        return cons(3, "evalIf")
    else:
        return None

# Verify that every argument expression lies within the Lean 4 certificateable fragment.
def xao_cert_expr_list_ok_p(args, vmap, shadow):
    if (args is None):
        return True
    elif al_truthy(xao_cert_expr_ok_p(head(args), vmap, shadow)):
        return xao_cert_expr_list_ok_p(tail(args), vmap, shadow)
    else:
        return None

# Validate let/let* bindings for Lean 4 certificate emission while updating bound-variable and shadow maps.
def xao_cert_let_binds_ok_p(binds, vmap, shadow, seq_p, vmap_out, shadow_out):
    if (binds is None):
        return (True, vmap_out, shadow_out)
    else:
        b = head(binds)
        if (not (pairp(b) and al_truthy(xao_list_len_eq(b, 2)))):
            return (None, vmap_out, shadow_out)
        else:
            vs = xao_bind_var_sym(b)
            if ((vs is None) or
                al_eq(vs, sym("__xa_nil_sym")) or
                (not al_truthy(xao_cert_expr_ok_p(head(tail(b)), vmap, shadow)))):
                return (None, vmap_out, shadow_out)
            else:
                vm1 = map_put(vmap_out, vs, True)
                sh1 = map_put(shadow_out, vs, True)
                if al_truthy(seq_p):
                    return xao_cert_let_binds_ok_p(tail(binds), vm1, sh1, True, vm1, sh1)
                else:
                    return xao_cert_let_binds_ok_p(tail(binds), vmap, shadow, None, vm1, sh1)

# Check whether an expression can be faithfully translated into AlienOptRules Lean 4 terms.
def xao_cert_expr_ok_p(expr, vmap, shadow):
    if (expr is None):
        return al_bool((not (sym("__xa_nil_sym") in shadow)))
    elif al_eq(expr, True):
        return al_bool((not (True in shadow)))
    elif al_truthy(xao_int_lit_p(expr)):
        return True
    elif symbolp(expr):
        return al_bool((expr in vmap))
    elif (not (pairp(expr) and al_truthy(xao_proper_list_p(expr)) and symbolp(head(expr)))):
        return None
    else:
        hd = head(expr)
        args = tail(expr)
        if ((al_eq(hd, sym("let")) or al_eq(hd, sym("let*"))) and
            al_truthy(xao_list_len_eq(expr, 3)) and
            al_truthy(xao_proper_list_p(head(tail(expr))))):
            ok, vm2, sh2 = xao_cert_let_binds_ok_p(head(tail(expr)), vmap, shadow, al_eq(hd, sym("let*")), vmap, shadow)
            return (xao_cert_expr_ok_p(nth(2, expr), vm2, sh2) if al_truthy(ok) else None)
        elif (hd in shadow):
            return None
        elif al_eq(hd, sym("list")):
            return xao_cert_expr_list_ok_p(args, vmap, shadow)
        else:
            info = xao_cert_op_info(hd)
            return (
                (
                    xao_cert_expr_list_ok_p(args, vmap, shadow)
                    if al_truthy(xao_list_len_eq(args, head(info)))
                    else None
                )
                if (not (info is None))
                else None
            )

# Verify that every step in a proof chain uses only built-in/const-fold rules and certificateable terms.
def xao_cert_steps_ok_p(steps, vmap, shadow, bmap):
    if (steps is None):
        return True
    else:
        st = head(steps)
        sfrom = nth(0, st)
        sto = nth(1, st)
        srule = nth(2, st)
        if ((al_eq(srule, sym("const-fold")) or (srule in bmap)) and
            al_truthy(xao_cert_expr_ok_p(sfrom, vmap, shadow)) and
            al_truthy(xao_cert_expr_ok_p(sto, vmap, shadow))):
            return xao_cert_steps_ok_p(tail(steps), vmap, shadow, bmap)
        else:
            return None

# Verify per-argument proof certificates for a bottom-up optimized operator application.
def xao_cert_arg_pcerts_ok_p(origs, opts, pcs, vmap, shadow, bmap):
    if ((origs is None) and (opts is None) and (pcs is None)):
        return True
    elif ((origs is None) or (opts is None) or (pcs is None)):
        return None
    else:
        if al_truthy(xao_cert_pcert_ok_p(head(origs), head(opts), head(pcs), vmap, shadow, bmap)):
            return xao_cert_arg_pcerts_ok_p(tail(origs), tail(opts), tail(pcs), vmap, shadow, bmap)
        else:
            return None

# Verify binding RHS proof certificates for a let or let* form before Lean 4 emission.
def xao_cert_bcerts_ok_p(bcerts, vmap, shadow, seq_p, vmap_out, shadow_out, bmap):
    if (bcerts is None):
        return (True, vmap_out, shadow_out)
    else:
        bc = head(bcerts)
        if (bc is None):
            return (None, vmap_out, shadow_out)
        else:
            vs = al_at(bc, 0)
            ro = al_at(bc, 1)
            rn = al_at(bc, 2)
            rp = al_at(bc, 3)
            if ((vs is None) or
                al_eq(vs, sym("__xa_nil_sym")) or
                (not al_truthy(xao_cert_pcert_ok_p(ro, rn, rp, vmap, shadow, bmap)))):
                return (None, vmap_out, shadow_out)
            else:
                vm1 = map_put(vmap_out, vs, True)
                sh1 = map_put(shadow_out, vs, True)
                if al_truthy(seq_p):
                    return xao_cert_bcerts_ok_p(tail(bcerts), vm1, sh1, True, vm1, sh1, bmap)
                else:
                    return xao_cert_bcerts_ok_p(tail(bcerts), vmap, shadow, None, vm1, sh1, bmap)

# Decide whether a structured proof certificate can be emitted as a complete sorry-free Lean 4 proof.
def xao_cert_pcert_ok_p(orig, opt, pcert, vmap, shadow, bmap):
    if (pcert is None):
        return (xao_cert_expr_ok_p(orig, vmap, shadow) if al_equal(orig, opt) else None)
    else:
        tag = al_at(pcert, 0)
        if al_eq(tag, sym("steps")):
            return (
                (
                    xao_cert_steps_ok_p(al_at(pcert, 1), vmap, shadow, bmap)
                    if al_truthy(xao_cert_expr_ok_p(opt, vmap, shadow))
                    else None
                )
                if al_truthy(xao_cert_expr_ok_p(orig, vmap, shadow))
                else None
            )
        elif (al_eq(tag, sym("let*")) or al_eq(tag, sym("let"))):
            return (
                (
                    (
                        (
                            (
                                lambda ok, vm2, sh2:
                                    (
                                        xao_cert_pcert_ok_p(nth(2, orig), nth(2, opt), al_at(pcert, 2), vm2, sh2, bmap)
                                        if al_truthy(ok)
                                        else None
                                    )
                            )(*(xao_cert_bcerts_ok_p(al_at(pcert, 1), vmap, shadow, al_eq(tag, sym("let*")), vmap, shadow, bmap)))
                            if al_truthy(xao_list_len_eq(opt, 3))
                            else None
                        )
                        if al_truthy(xao_list_len_eq(orig, 3))
                        else None
                    )
                    if pairp(opt)
                    else None
                )
                if pairp(orig)
                else None
            )
        elif al_eq(tag, sym("app")):
            return (
                (
                    (
                        xao_cert_steps_ok_p(al_at(pcert, 5), vmap, shadow, bmap)
                        if al_truthy(xao_cert_arg_pcerts_ok_p(al_at(pcert, 2), al_at(pcert, 3), al_at(pcert, 4), vmap, shadow, bmap))
                        else None
                    )
                    if al_truthy(xao_cert_expr_ok_p(opt, vmap, shadow))
                    else None
                )
                if al_truthy(xao_cert_expr_ok_p(orig, vmap, shadow))
                else None
            )
        else:
            return None

# Return true if an inferred Lean 4 semantic predicate guarantees trap-free totality.
def xao_pred_is_total_p(pk):
    return (
        al_eq(pk, sym("tfix")) or
        (al_eq(pk, sym("tint")) or (al_eq(pk, sym("tlist")) or al_eq(pk, sym("total"))))
    )

# Return true if an inferred Lean 4 semantic predicate guarantees an integer result when ok.
def xao_pred_is_int_p(pk):
    return (
        al_eq(pk, sym("tfix")) or
        (al_eq(pk, sym("tint")) or (al_eq(pk, sym("fix")) or al_eq(pk, sym("int"))))
    )

# Return true if an inferred Lean 4 semantic predicate guarantees a total integer result.
def xao_pred_is_tint_p(pk):
    return (al_eq(pk, sym("tfix")) or al_eq(pk, sym("tint")))

# Return true if an inferred Lean 4 semantic predicate guarantees a 61-bit fixnum result when ok.
def xao_pred_is_fix_p(pk):
    return (al_eq(pk, sym("tfix")) or al_eq(pk, sym("fix")))

# Return true if an inferred Lean 4 semantic predicate guarantees a list result when ok.
def xao_pred_is_list_p(pk):
    return (al_eq(pk, sym("tlist")) or al_eq(pk, sym("list")))

# Join two branch predicates across an if-expression, preserving totality only when condition and both branches are total.
def xao_pred_join(p1, p2, c_total):
    if (al_truthy(c_total) and al_eq(p1, sym("tfix")) and al_eq(p2, sym("tfix"))):
        return sym("tfix")
    elif (al_truthy(xao_pred_is_fix_p(p1)) and al_truthy(xao_pred_is_fix_p(p2))):
        return sym("fix")
    elif (al_truthy(c_total) and al_truthy(xao_pred_is_tint_p(p1)) and al_truthy(xao_pred_is_tint_p(p2))):
        return sym("tint")
    elif (al_truthy(xao_pred_is_int_p(p1)) and al_truthy(xao_pred_is_int_p(p2))):
        return sym("int")
    elif (al_truthy(c_total) and al_eq(p1, sym("tlist")) and al_eq(p2, sym("tlist"))):
        return sym("tlist")
    elif (al_truthy(xao_pred_is_list_p(p1)) and al_truthy(xao_pred_is_list_p(p2))):
        return sym("list")
    elif (al_truthy(c_total) and
        al_truthy(xao_pred_is_total_p(p1)) and
        al_truthy(xao_pred_is_total_p(p2))):
        return sym("total")
    else:
        return None

# Check that every argument expression infers a total Lean 4 semantic predicate.
def xao_cert_all_total_p(args, pmap, shadow):
    if (args is None):
        return True
    elif al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(head(args), pmap, shadow))):
        return xao_cert_all_total_p(tail(args), pmap, shadow)
    else:
        return None

# Infer the strongest AlienOptRules result predicate (tfix/fix/tint/int/tlist/list/total) for let-binding proof hygiene.
def xao_cert_infer_pred(expr, pmap: XaoSymAnyMap, shadow: XaoShadowSet):
    if (expr is None):
        if (sym("__xa_nil_sym") in shadow):
            return None
        else:
            return sym("tlist")
    elif al_eq(expr, True):
        if (True in shadow):
            return None
        else:
            return sym("total")
    elif al_truthy(xao_int_lit_p(expr)):
        if al_truthy(xao_fixnum_fits(expr)):
            return sym("tfix")
        else:
            return sym("tint")
    elif symbolp(expr):
        return al_map_get_or(pmap, expr, None)
    elif (not (pairp(expr) and al_truthy(xao_proper_list_p(expr)) and symbolp(head(expr)))):
        return None
    else:
        op = head(expr)
        args = tail(expr)
        if (op in shadow):
            return None
        elif al_truthy(xao_fix_op_p(op)):
            if al_truthy(xao_list_len_eq(args, 2)):
                if (al_eq(xao_cert_infer_pred(nth(0, args), pmap, shadow), sym("tfix")) and
                    al_eq(xao_cert_infer_pred(nth(1, args), pmap, shadow), sym("tfix"))):
                    return sym("tfix")
                else:
                    return sym("fix")
            else:
                return None
        elif (al_eq(op, sym("+")) or al_eq(op, sym("-")) or al_eq(op, sym("*"))):
            if al_truthy(xao_list_len_eq(args, 2)):
                p0 = xao_cert_infer_pred(nth(0, args), pmap, shadow)
                p1 = xao_cert_infer_pred(nth(1, args), pmap, shadow)
                if (al_truthy(xao_pred_is_tint_p(p0)) and al_truthy(xao_pred_is_tint_p(p1))):
                    return sym("tint")
                elif (al_truthy(xao_pred_is_int_p(p0)) and al_truthy(xao_pred_is_int_p(p1))):
                    return sym("int")
                else:
                    return None
            else:
                return None
        elif al_eq(op, sym("list")):
            if al_truthy(xao_cert_all_total_p(args, pmap, shadow)):
                return sym("tlist")
            else:
                return sym("list")
        elif (al_eq(op, sym("cons")) and al_truthy(xao_list_len_eq(args, 2))):
            pa = xao_cert_infer_pred(nth(0, args), pmap, shadow)
            pd = xao_cert_infer_pred(nth(1, args), pmap, shadow)
            if (al_truthy(xao_pred_is_total_p(pa)) and al_eq(pd, sym("tlist"))):
                return sym("tlist")
            elif al_truthy(xao_pred_is_list_p(pd)):
                return sym("list")
            elif (al_truthy(xao_pred_is_total_p(pa)) and al_truthy(xao_pred_is_total_p(pd))):
                return sym("total")
            else:
                return None
        elif (al_eq(op, sym("reverse")) and al_truthy(xao_list_len_eq(args, 1))):
            if al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))):
                return sym("tlist")
            else:
                return sym("list")
        elif (al_eq(op, sym("append")) and al_truthy(xao_list_len_eq(args, 2))):
            pa = xao_cert_infer_pred(nth(0, args), pmap, shadow)
            pb = xao_cert_infer_pred(nth(1, args), pmap, shadow)
            if (al_truthy(xao_pred_is_total_p(pa)) and al_eq(pb, sym("tlist"))):
                return sym("tlist")
            elif al_truthy(xao_pred_is_list_p(pb)):
                return sym("list")
            elif (al_truthy(xao_pred_is_total_p(pa)) and al_truthy(xao_pred_is_total_p(pb))):
                return sym("total")
            else:
                return None
        elif (al_eq(op, sym("if")) and al_truthy(xao_list_len_eq(args, 3))):
            return xao_pred_join(xao_cert_infer_pred(nth(1, args), pmap, shadow), xao_cert_infer_pred(nth(2, args), pmap, shadow), xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow)))
        elif ((al_eq(op, sym("not")) or
                al_eq(op, sym("null")) or
                al_eq(op, sym("pairp")) or
                al_eq(op, sym("numberp"))) and
            al_truthy(xao_list_len_eq(args, 1))):
            if al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))):
                return sym("total")
            else:
                return None
        elif ((al_eq(op, sym("and")) or al_eq(op, sym("or")) or al_eq(op, sym("equal"))) and
            al_truthy(xao_list_len_eq(args, 2))):
            if (al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) and
                al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(nth(1, args), pmap, shadow)))):
                return sym("total")
            else:
                return None
        elif (al_truthy(xao_total_cmp_fix_op_p(op)) and al_truthy(xao_list_len_eq(args, 2))):
            if (al_eq(xao_cert_infer_pred(nth(0, args), pmap, shadow), sym("tfix")) and
                al_eq(xao_cert_infer_pred(nth(1, args), pmap, shadow), sym("tfix"))):
                return sym("total")
            else:
                return None
        elif (al_truthy(xao_total_cmp_int_op_p(op)) and al_truthy(xao_list_len_eq(args, 2))):
            if (al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(nth(0, args), pmap, shadow))) and
                al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(nth(1, args), pmap, shadow)))):
                return sym("total")
            else:
                return None
        else:
            return None

# Map an internal semantic predicate tag to its Lean 4 predicate name in AlienOptRules.
def xao_cert_pred_lean_name(pk):
    __xar_case_k = pk
    if al_equal(__xar_case_k, sym("tfix")):
        return "isTotalFixRes"
    elif al_equal(__xar_case_k, sym("fix")):
        return "isFixRes"
    elif al_equal(__xar_case_k, sym("tint")):
        return "isTotalIntRes"
    elif al_equal(__xar_case_k, sym("int")):
        return "isIntRes"
    elif al_equal(__xar_case_k, sym("tlist")):
        return "isTotalListRes"
    elif al_equal(__xar_case_k, sym("list")):
        return "isListRes"
    elif al_equal(__xar_case_k, sym("total")):
        return "isTotalRes"
    else:
        return None

# Emit Lean 4 AlienOptRules evaluation terms for a list of call arguments.
def xao_emit_cert_args(args: list[Any], vmap: XaoSymStrMap, ctr: int, acc: XaoStrList) -> tuple[XaoStrList, int]:
    if (args is None):
        return (reverse(acc), ctr)
    else:
        s, c1 = xao_emit_cert_expr(head(args), vmap, ctr)
        return xao_emit_cert_args(tail(args), vmap, c1, cons(s, acc))

# Emit nested evalCons / (.ok .nil) Lean 4 terms for a (list ...) expression.
def xao_emit_cert_list_elems(elems: list[Any], vmap: XaoSymStrMap, ctr: int) -> tuple[str, int]:
    if (elems is None):
        return ("(.ok .nil)", ctr)
    else:
        sh, c1 = xao_emit_cert_expr(head(elems), vmap, ctr)
        st, c2 = xao_emit_cert_list_elems(tail(elems), vmap, c1)
        return (("(evalCons " + sh + " " + st + ")"), c2)

# Emit nested evalLet Lean 4 terms for sequential let* bindings with fresh _lv_ binders.
def xao_emit_cert_letstar(binds: list[Any], body, vmap: XaoSymStrMap, ctr: int) -> tuple[str, int]:
    if (binds is None):
        return xao_emit_cert_expr(body, vmap, ctr)
    else:
        b = head(binds)
        vs = xao_bind_var_sym(b)
        lid = ("_lv_" + str(ctr))
        rs, c1 = xao_emit_cert_expr(head(tail(b)), vmap, al_wrap((ctr + 1)))
        bs, c2 = xao_emit_cert_letstar(tail(binds), body, map_put(vmap, vs, ("(.ok " + lid + ")")), c1)
        return (("(evalLet " + rs + " (fun " + lid + " => " + bs + "))"), c2)

# Emit nested evalLet Lean 4 terms for parallel let bindings evaluating all RHSes in the outer env.
def xao_emit_cert_let(binds: list[Any], body, eval_vmap: XaoSymStrMap, body_vmap: XaoSymStrMap, ctr: int) -> tuple[str, int]:
    if (binds is None):
        return xao_emit_cert_expr(body, body_vmap, ctr)
    else:
        b = head(binds)
        vs = xao_bind_var_sym(b)
        lid = ("_lv_" + str(ctr))
        rs, c1 = xao_emit_cert_expr(head(tail(b)), eval_vmap, al_wrap((ctr + 1)))
        bs, c2 = xao_emit_cert_let(tail(binds), body, eval_vmap, map_put(body_vmap, vs, ("(.ok " + lid + ")")), c1)
        return (("(evalLet " + rs + " (fun " + lid + " => " + bs + "))"), c2)

# Translate a certificateable Alien expression into its AlienOptRules Lean 4 evaluation term.
def xao_emit_cert_expr(expr, vmap: XaoSymStrMap, ctr: int) -> tuple[str, int]:
    if (expr is None):
        return ("(.ok .nil)", ctr)
    elif al_eq(expr, True):
        return ("(.ok .tVal)", ctr)
    elif al_truthy(xao_int_lit_p(expr)):
        if al_truthy(xao_fixnum_fits(expr)):
            return (("(.ok (ofFix " + xao_lean_int(expr) + "))"), ctr)
        else:
            return (("(.ok (ofInt " + xao_lean_int(expr) + "))"), ctr)
    elif symbolp(expr):
        return (vmap.get(expr), ctr)
    elif pairp(expr):
        hd = head(expr)
        args = tail(expr)
        if al_eq(hd, sym("let*")):
            return xao_emit_cert_letstar(head(args), head(tail(args)), vmap, ctr)
        elif al_eq(hd, sym("let")):
            return xao_emit_cert_let(head(args), head(tail(args)), vmap, vmap, ctr)
        elif al_eq(hd, sym("list")):
            return xao_emit_cert_list_elems(args, vmap, ctr)
        else:
            info = xao_cert_op_info(hd)
            astrs, c1 = xao_emit_cert_args(args, vmap, ctr, None)
            return (("(" + tail(info) + " " + xao_join(astrs, " ") + ")"), c1)
    else:
        return ("(.ok .nil)", ctr)

# Emit the Lean 4 tactic proving one root rewrite step (decide for const-fold, or apply law_*_sound).
def xao_emit_cert_root_step(srule: str, sdir: str, law_map: XaoLawMap) -> str:
    if al_eq(srule, sym("const-fold")):
        return "decide"
    else:
        law = law_map.get(srule)
        thm = ("law_" + xao_lean_law_ident(srule) + "_sound")
        reqs = (xao_law_bwd_reqs(law) if al_eq(sdir, sym("bwd")) else xao_law_fwd_reqs(law))
        pfx = ("symm; apply " if al_eq(sdir, sym("bwd")) else "apply ")
        if (reqs is None):
            return (pfx + thm)
        else:
            return (pfx + thm + " <;> opt_guard")

# Return the 0-based index of the first differing element between two lists, or -1 if identical.
def xao_find_diff_idx_loop[A](xs: list[A], ys: list[A], idx: int) -> int:
    if ((xs is None) or (ys is None)):
        return -1
    elif al_equal(head(xs), head(ys)):
        return xao_find_diff_idx_loop(tail(xs), tail(ys), al_wrap((idx + 1)))
    else:
        return idx

# Emit Lean 4 call arguments with a single argument slot replaced by a congruence hole variable.
def xao_emit_cert_args_with_hole(args, idx, cur, hole_str, vmap, ctr, acc):
    if (args is None):
        return (reverse(acc), ctr)
    elif al_num_eq(cur, idx):
        return xao_emit_cert_args_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, ctr, cons(hole_str, acc))
    else:
        s, c1 = xao_emit_cert_expr(head(args), vmap, ctr)
        return xao_emit_cert_args_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, c1, cons(s, acc))

# Emit nested evalCons Lean 4 terms with one list element replaced by a congruence hole variable.
def xao_emit_cert_list_with_hole(args, idx, cur, hole_str, vmap, ctr):
    if (args is None):
        return ("(.ok .nil)", ctr)
    elif al_num_eq(cur, idx):
        st, c1 = xao_emit_cert_list_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, ctr)
        return (("(evalCons " + hole_str + " " + st + ")"), c1)
    else:
        sh, c1 = xao_emit_cert_expr(head(args), vmap, ctr)
        st, c2 = xao_emit_cert_list_with_hole(tail(args), idx, al_wrap((cur + 1)), hole_str, vmap, c1)
        return (("(evalCons " + sh + " " + st + ")"), c2)

# Emit the single-hole Lean 4 context lambda body for congrArg congruence lifting.
def xao_emit_cert_ctx_hole(op, args, idx, vmap, ctr):
    if al_eq(op, sym("list")):
        return xao_emit_cert_list_with_hole(args, idx, 0, "_xa_hole", vmap, ctr)
    else:
        info = xao_cert_op_info(op)
        astrs, c1 = xao_emit_cert_args_with_hole(args, idx, 0, "_xa_hole", vmap, ctr, None)
        return (("(" + tail(info) + " " + xao_join(astrs, " ") + ")"), c1)

# Emit a Lean 4 tactic proof for one equational rewrite step, wrapping nested edits in congrArg.
def xao_emit_cert_one_step(sfrom, sto, srule, sdir, vmap, shadow, int_vars, law_map, ctr):
    vshadow = xao_shadow_add_syms(map_keys(vmap), shadow)
    if al_equal(sfrom, sto):
        return ("rfl", ctr)
    elif al_truthy(xao_verify_root_step_k(sfrom, sto, srule, sdir, law_map, None, vshadow, int_vars, sym("untyped"))):
        return (xao_emit_cert_root_step(srule, sdir, law_map), ctr)
    elif (not (pairp(sfrom) and pairp(sto))):
        return ("rfl", ctr)
    else:
        op = head(sfrom)
        a1 = tail(sfrom)
        a2 = tail(sto)
        didx = xao_find_diff_idx_loop(a1, a2, 0)
        if (didx < 0):
            return ("rfl", ctr)
        else:
            ctx_s, c1 = xao_emit_cert_ctx_hole(op, a1, didx, vmap, ctr)
            sub_t, c2 = xao_emit_cert_one_step(nth(didx, a1), nth(didx, a2), srule, sdir, vmap, vshadow, int_vars, law_map, c1)
            return (("exact congrArg (fun _xa_hole => " + ctx_s + ") (by " + sub_t + ")"), c2)

# Accumulate Eq.trans prefixes in order, sharing one closing parenthesis per preceding step.
def xao_emit_cert_step_chain_loop(steps, vmap, shadow, int_vars, law_map, ctr, prefix: XaoStrList, suffix: XaoStrList):
    st = head(steps)
    from_ = head(st)
    to = head(tail(st))
    rule = head(tail(tail(st)))
    dir = head(tail(tail(tail(st))))
    if (tail(steps) is None):
        last, c1 = xao_emit_cert_one_step(from_, to, rule, dir, vmap, shadow, int_vars, law_map, ctr)
        return ((last if (prefix is None) else bytes_concat(xao_rev_append(prefix, cons(last, suffix)))), c1)
    else:
        mid_s, c1 = xao_emit_cert_expr(to, vmap, ctr)
        proof, c2 = xao_emit_cert_one_step(from_, to, rule, dir, vmap, shadow, int_vars, law_map, c1)
        return xao_emit_cert_step_chain_loop(tail(steps), vmap, shadow, int_vars, law_map, c2, cons(") (by ", cons(proof, cons(") (by ", cons(mid_s, cons("exact Eq.trans (b := ", prefix))))), cons(")", suffix))

# Chain Lean rewrite steps in one pass without repeatedly copying the remaining proof string.
def xao_emit_cert_step_chain(steps, vmap, shadow, int_vars, law_map, ctr):
    if (steps is None):
        return ("rfl", ctr)
    else:
        return xao_emit_cert_step_chain_loop(steps, vmap, shadow, int_vars, law_map, ctr, None, None)

# Replace the nth element of a list (used to step arguments one by one during app congruence proof emission).
def xao_replace_nth_loop[A](xs: list[A], idx: int, val: A, cur: int, acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    else:
        return xao_replace_nth_loop(tail(xs), idx, val, al_wrap((cur + 1)), cons((val if al_num_eq(cur, idx) else head(xs)), acc))

# Emit sequential congrArg + Eq.trans proofs for optimized call arguments followed by outer e-graph steps.
def xao_emit_cert_app_args(op, cur_args, arg_opts, arg_pcs, idx, vmap, pmap, shadow, int_vars, law_map, outer_steps, ctr):
    if (arg_pcs is None):
        if (outer_steps is None):
            return ("rfl", ctr)
        else:
            return xao_emit_cert_step_chain(outer_steps, vmap, shadow, int_vars, law_map, ctr)
    else:
        a_old = nth(idx, cur_args)
        a_new = head(arg_opts)
        apc = head(arg_pcs)
        if al_equal(a_old, a_new):
            return xao_emit_cert_app_args(op, cur_args, tail(arg_opts), tail(arg_pcs), al_wrap((idx + 1)), vmap, pmap, shadow, int_vars, law_map, outer_steps, ctr)
        else:
            next_args = xao_replace_nth_loop(cur_args, idx, a_new, 0, None)
            ctx_s, c1 = xao_emit_cert_ctx_hole(op, cur_args, idx, vmap, ctr)
            sub_t, c2 = xao_emit_cert_proof(a_old, a_new, apc, vmap, pmap, shadow, int_vars, law_map, c1)
            step_t = ("exact congrArg (fun _xa_hole => " + ctx_s + ") (by " + sub_t + ")")
            rest_t, c3 = xao_emit_cert_app_args(op, next_args, tail(arg_opts), tail(arg_pcs), al_wrap((idx + 1)), vmap, pmap, shadow, int_vars, law_map, outer_steps, c2)
            if al_equal(rest_t, "rfl"):
                return (step_t, c3)
            else:
                mid_s, c4 = xao_emit_cert_expr(cons(op, next_args), vmap, c3)
                return (("exact Eq.trans (b := " + mid_s + ") (by " + step_t + ") (by " + rest_t + ")"), c4)

# Unconditional AlienOptRules closure lemma for a partial fix (fx ops) or int (generic + - *) predicate, or nil.
def xao_cert_closure_lemma(pk, op):
    if al_eq(pk, sym("fix")):
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("fx+")):
            return "isFixRes_evalFxAdd"
        elif al_equal(__xar_case_k, sym("fx-")):
            return "isFixRes_evalFxSub"
        elif al_equal(__xar_case_k, sym("fx*")):
            return "isFixRes_evalFxMul"
        elif al_equal(__xar_case_k, sym("fxand")):
            return "isFixRes_evalFxAnd"
        elif al_equal(__xar_case_k, sym("fxor")):
            return "isFixRes_evalFxOr"
        elif al_equal(__xar_case_k, sym("fxxor")):
            return "isFixRes_evalFxXor"
        elif al_equal(__xar_case_k, sym("fxshl")):
            return "isFixRes_evalFxShl"
        elif al_equal(__xar_case_k, sym("fxshr")):
            return "isFixRes_evalFxShr"
        else:
            return None
    elif al_eq(pk, sym("int")):
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("+")):
            return "isIntRes_evalAdd"
        elif al_equal(__xar_case_k, sym("-")):
            return "isIntRes_evalSub"
        elif al_equal(__xar_case_k, sym("*")):
            return "isIntRes_evalMul"
        else:
            return None
    else:
        return None

# Tactic proving a let binding's predicate on its optimized RHS: a partial fix/int predicate of a binary fx or generic
# op uses its unconditional closure lemma directly (opt_guard's depth-first search can time out there).
def xao_cert_let_guard_tactic(pk, rn, shadow) -> str:
    lem = (
        xao_cert_closure_lemma(pk, head(rn))
        if (pairp(rn) and
            symbolp(head(rn)) and
            al_truthy(xao_list_len_eq(rn, 3)) and
            (not (head(rn) in shadow)))
        else None
    )
    if (lem is None):
        return "opt_guard"
    else:
        return ("exact " + lem + " _ _")

# Promote a binding RHS predicate to its total counterpart inside evalLet_congr_pred once evaluation succeeds.
def xao_cert_promote_let_pred(pk):
    __xar_case_k = pk
    if al_equal(__xar_case_k, sym("tfix")):
        return sym("tfix")
    elif al_equal(__xar_case_k, sym("fix")):
        return sym("tfix")
    elif al_equal(__xar_case_k, sym("tint")):
        return sym("tint")
    elif al_equal(__xar_case_k, sym("int")):
        return sym("tint")
    elif al_equal(__xar_case_k, sym("tlist")):
        return sym("tlist")
    elif al_equal(__xar_case_k, sym("list")):
        return sym("tlist")
    else:
        return sym("total")

# Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a sequential let* expression.
def xao_emit_cert_letstar_proof(bcerts, orig_body, opt_body, body_pc, vmap, pmap, shadow, int_vars, law_map, ctr):
    if (bcerts is None):
        return xao_emit_cert_proof(orig_body, opt_body, body_pc, vmap, pmap, shadow, int_vars, law_map, ctr)
    else:
        bc = head(bcerts)
        vs = al_at(bc, 0)
        ro = al_at(bc, 1)
        rn = al_at(bc, 2)
        rp = al_at(bc, 3)
        lid = ("_lv_" + str(ctr))
        hid = ("_hlv_" + str(ctr))
        rhs_t, c1 = xao_emit_cert_proof(ro, rn, rp, vmap, pmap, shadow, int_vars, law_map, al_wrap((ctr + 1)))
        pk = xao_cert_infer_pred(rn, pmap, shadow)
        pname = xao_cert_pred_lean_name(pk)
        vm1 = map_put(vmap, vs, ("(.ok " + lid + ")"))
        pm1 = map_put(pmap, vs, xao_cert_promote_let_pred(pk))
        sh1 = map_put(shadow, vs, True)
        blhs = al_vec_get_or(bc, 4, vs)
        iv1 = xao_bind_update_intvars([blhs, rn], shadow, int_vars)
        rest_t, c2 = xao_emit_cert_letstar_proof(tail(bcerts), orig_body, opt_body, body_pc, vm1, pm1, sh1, iv1, law_map, c1)
        if (not (pname is None)):
            return (("exact evalLet_congr_pred (P := " + pname + ") (by " + rhs_t + ") (by " + xao_cert_let_guard_tactic(pk, rn, shadow) + ") (fun " + lid + " " + hid + " => by " + rest_t + ")"), c2)
        else:
            return (("exact evalLet_congr (by " + rhs_t + ") (fun " + lid + " => by " + rest_t + ")"), c2)

# Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a parallel let expression.
def xao_emit_cert_let_proof(bcerts, orig_body, opt_body, body_pc, eval_vm, eval_pm, eval_sh, eval_iv, body_vm, body_pm, body_sh, body_iv, law_map, ctr):
    if (bcerts is None):
        return xao_emit_cert_proof(orig_body, opt_body, body_pc, body_vm, body_pm, body_sh, body_iv, law_map, ctr)
    else:
        bc = head(bcerts)
        vs = al_at(bc, 0)
        ro = al_at(bc, 1)
        rn = al_at(bc, 2)
        rp = al_at(bc, 3)
        lid = ("_lv_" + str(ctr))
        hid = ("_hlv_" + str(ctr))
        rhs_t, c1 = xao_emit_cert_proof(ro, rn, rp, eval_vm, eval_pm, eval_sh, eval_iv, law_map, al_wrap((ctr + 1)))
        pk = xao_cert_infer_pred(rn, eval_pm, eval_sh)
        pname = xao_cert_pred_lean_name(pk)
        bvm1 = map_put(body_vm, vs, ("(.ok " + lid + ")"))
        bpm1 = map_put(body_pm, vs, xao_cert_promote_let_pred(pk))
        bsh1 = map_put(body_sh, vs, True)
        blhs = al_vec_get_or(bc, 4, vs)
        biv1 = xao_bind_update_intvars_into([blhs, rn], eval_sh, eval_iv, body_iv)
        rest_t, c2 = xao_emit_cert_let_proof(tail(bcerts), orig_body, opt_body, body_pc, eval_vm, eval_pm, eval_sh, eval_iv, bvm1, bpm1, bsh1, biv1, law_map, c1)
        if (not (pname is None)):
            return (("exact evalLet_congr_pred (P := " + pname + ") (by " + rhs_t + ") (by " + xao_cert_let_guard_tactic(pk, rn, eval_sh) + ") (fun " + lid + " " + hid + " => by " + rest_t + ")"), c2)
        else:
            return (("exact evalLet_congr (by " + rhs_t + ") (fun " + lid + " => by " + rest_t + ")"), c2)

# Dispatch Lean 4 tactic proof generation over structured proof certificates (steps, let*, let, app).
def xao_emit_cert_proof(orig, opt, pcert, vmap, pmap, shadow, int_vars, law_map, ctr):
    if (al_equal(orig, opt) or (pcert is None)):
        return ("rfl", ctr)
    else:
        tag = al_at(pcert, 0)
        if al_eq(tag, sym("steps")):
            return xao_emit_cert_step_chain(al_at(pcert, 1), vmap, shadow, int_vars, law_map, ctr)
        elif al_eq(tag, sym("let*")):
            return xao_emit_cert_letstar_proof(al_at(pcert, 1), nth(2, orig), nth(2, opt), al_at(pcert, 2), vmap, pmap, shadow, int_vars, law_map, ctr)
        elif al_eq(tag, sym("let")):
            return xao_emit_cert_let_proof(al_at(pcert, 1), nth(2, orig), nth(2, opt), al_at(pcert, 2), vmap, pmap, shadow, int_vars, vmap, pmap, shadow, int_vars, law_map, ctr)
        elif al_eq(tag, sym("app")):
            return xao_emit_cert_app_args(al_at(pcert, 1), al_at(pcert, 2), al_at(pcert, 3), al_at(pcert, 4), 0, vmap, pmap, shadow, int_vars, law_map, al_at(pcert, 5), ctr)
        else:
            return ("rfl", ctr)

# Build Lean 4 theorem parameter binders, value mappings, and initial semantic predicates for a defun (skipping valid `&rest`).
def xao_build_param_cert_envs(params: list[Any], allow_big: bool, seen_lids: XaoStrSet, binders: XaoStrList, vmap: XaoSymStrMap, pmap: XaoSymAnyMap) -> tuple[bool, XaoStrList, XaoSymStrMap, XaoSymAnyMap]:
    if (params is None):
        return (True, reverse(binders), vmap, pmap)
    else:
        p = head(params)
        if al_truthy(xao_rest_kw_p(p)):
            if (pairp(tail(params)) and
                (tail(tail(params)) is None) and
                (not al_truthy(xao_rest_kw_p(head(tail(params)))))):
                return xao_build_param_cert_envs(tail(params), allow_big, seen_lids, binders, vmap, pmap)
            else:
                return (None, None, vmap, pmap)
        else:
            ps = xao_param_sym(p)
            pt = xao_param_type(p)
            if ((ps is None) or al_eq(ps, sym("__xa_nil_sym"))):
                return (None, None, vmap, pmap)
            else:
                lid = ("p_" + xao_lean_ident(ps))
                if ((lid in seen_lids) or (ps in vmap)):
                    return (None, None, vmap, pmap)
                else:
                    is_int = xao_int_type_p(pt)
                    bstr = (("(" + lid + " : BitVec 61)") if (al_truthy(is_int) and (allow_big is None)) else (("(" + lid + " : Int)") if al_truthy(is_int) else ("(" + lid + " : OptVal)")))
                    vexpr = (("(.ok (.fix " + lid + "))") if (al_truthy(is_int) and (allow_big is None)) else (("(.ok (ofInt " + lid + "))") if al_truthy(is_int) else ("(.ok " + lid + ")")))
                    pk = (sym("tfix") if (al_truthy(is_int) and (allow_big is None)) else (sym("tint") if al_truthy(is_int) else sym("total")))
                    return xao_build_param_cert_envs(tail(params), allow_big, map_put(seen_lids, lid, True), cons(bstr, binders), map_put(vmap, ps, vexpr), map_put(pmap, ps, pk))

# Disambiguate colliding Lean 4 theorem names by appending a numeric suffix.
def xao_pick_unique_thm_name_loop(base: str, idx: int, seen: XaoStrSet) -> str:
    cand = (base if al_num_eq(idx, 0) else (base + "_" + str(idx)))
    if (cand in seen):
        return xao_pick_unique_thm_name_loop(base, al_wrap((idx + 1)), seen)
    else:
        return cand

# Emit one Lean 4 equivalence theorem and `#print axioms` check inside a scratch arena so temporary string/proof allocations stay bounded.
def xao_emit_defun_cert_body(tname: str, bstr: str, e_orig, e_opt, pc, vmap: XaoSymStrMap, pmap: XaoSymAnyMap, psh: XaoShadowSet, piv: XaoSymAnyMap, law_map: XaoLawMap) -> str:
    # with-arena
    s_orig, _c1 = xao_emit_cert_expr(e_orig, vmap, 0)
    s_opt, _c2 = xao_emit_cert_expr(e_opt, vmap, 0)
    s_proof, _c3 = xao_emit_cert_proof(e_orig, e_opt, pc, vmap, pmap, psh, piv, law_map, 0)
    return ("theorem " + tname + bstr + " :\n" + "    " + s_orig + " =\n" + "    " + s_opt + " := by\n" + "  " + s_proof + "\n" + "#print axioms " + tname + "\n\n")

# Emit one complete Lean 4 soundness theorem and #print axioms check for a rewritten defun.
def xao_emit_defun_cert(rec: list[Any], law_map: XaoLawMap, bmap: XaoSymSet, seen_thms: XaoStrSet) -> tuple[str, XaoStrSet]:
    fname = al_at(rec, 0)
    params = al_at(rec, 1)
    allow_big = al_at(rec, 2)
    orig_body = al_at(rec, 3)
    opt_body = al_at(rec, 4)
    body_certs = al_at(rec, 5)
    chg = al_at(rec, 6)
    ok = al_at(rec, 7)
    psh = al_at(rec, 8)
    piv = al_at(rec, 9)
    if ((chg is None) or
        (ok is None) or
        (not al_truthy(xao_list_len_eq_fast(orig_body, 1))) or
        (not al_truthy(xao_list_len_eq_fast(opt_body, 1))) or
        (not al_truthy(xao_list_len_eq_fast(body_certs, 1)))):
        return ("", seen_thms)
    else:
        pok, binders, vmap, pmap = xao_build_param_cert_envs(params, allow_big, {}, None, {}, {})
        if (pok is None):
            return ("", seen_thms)
        else:
            e_orig = head(orig_body)
            e_opt = head(opt_body)
            pc = head(body_certs)
            if (al_equal(e_orig, e_opt) or
                (not al_truthy(xao_cert_pcert_ok_p(e_orig, e_opt, pc, vmap, psh, bmap)))):
                return ("", seen_thms)
            else:
                base_thm = ("opt_" + xao_lean_ident(fname) + "_sound")
                tname = xao_pick_unique_thm_name_loop(base_thm, 0, seen_thms)
                bstr = ("" if (binders is None) else (" " + xao_join(binders, " ")))
                return (xao_emit_defun_cert_body(tname, bstr, e_orig, e_opt, pc, vmap, pmap, psh, piv, law_map), map_put(seen_thms, tname, True))

# Emit Lean 4 soundness theorems for all certified defun records in a program.
def xao_emit_defun_certs_loop(crecs: list[list[Any]], law_map: XaoLawMap, bmap: XaoSymSet, seen_thms: XaoStrSet, acc: XaoStrList) -> str:
    if (crecs is None):
        return bytes_concat(reverse(acc))
    else:
        txt, seen2 = xao_emit_defun_cert(head(crecs), law_map, bmap, seen_thms)
        return xao_emit_defun_certs_loop(tail(crecs), law_map, bmap, seen2, (acc if al_num_eq(al_len(txt), 0) else cons(txt, acc)))

# Format a list of strings as a Lean 4 list literal for the usedLaws / usedSteps manifest.
def xao_lean_str_list(xs: XaoStrList, acc: XaoStrList) -> str:
    if (xs is None):
        return ("[" + xao_join(reverse(acc), ", ") + "]")
    else:
        return xao_lean_str_list(tail(xs), cons(xao_lean_str(head(xs)), acc))

# Assemble the full AlienOptCert Lean 4 certificate file with manifest decide-theorems and per-defun proofs.
def xao_emit_lean_proof_text_core(crecs, laws):
    law_map = xao_build_law_map(laws)
    bmap = xao_builtin_law_names_map()
    used_laws, used_steps = xao_collect_crecs_rules(crecs, None, None)
    init_seen = map_put(map_put({}, "opt_cert_laws_certified", True), "opt_cert_steps_certified", True)
    thms_txt = xao_emit_defun_certs_loop(crecs, law_map, bmap, init_seen, None)
    return bytes_concat(
        [
            "-- Mechanically generated proof-carrying optimization certificate by alien-opt\n",
            "-- Kernel-checked in Lean 4 against AlienOptRules (complete proof, Init only).\n",
            "import alien_opt_rules\n",
            "open AlienOptRules\n\n",
            "set_option linter.unusedVariables false\n\n",
            "namespace AlienOptCert\n\n",
            "def usedLaws : List String :=\n",
            "  ",
            xao_lean_str_list(used_laws, None),
            "\n\n",
            "def usedSteps : List String :=\n",
            "  ",
            xao_lean_str_list(used_steps, None),
            "\n\n",
            "theorem opt_cert_laws_certified : allLawsCertified usedLaws = true := by\n",
            "  decide\n",
            "#print axioms opt_cert_laws_certified\n\n",
            "theorem opt_cert_steps_certified : allStepsCertified usedSteps = true := by\n",
            "  decide\n",
            "#print axioms opt_cert_steps_certified\n\n",
            thms_txt,
            "end AlienOptCert\n"
        ]
    )

# Generate the complete Lean 4 optimization certificate inside a temporary allocation arena.
def xao_emit_lean_proof_text(crecs, laws):
    return xao_emit_lean_proof_text_core(crecs, laws)

# Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
# !caps: !io
def xao_st_report(name, ok, detail):
    print((("[PASS] " if al_truthy(ok) else "[FAIL] ") + name + ("" if al_num_eq(al_len(detail), 0) else (" -- " + detail))))
    return ok

# Self-test assertion verifying an expression optimizes to expected output with a verified proof.
# !caps: !io
def xao_st_check_opt(name, expr, expected, laws):
    opt, steps, ok = xao_optimize_expr(expr, laws, 4, 250)
    pass_ = (al_equal(opt, expected) if al_truthy(ok) else None)
    return xao_st_report(name, pass_, (format_sexp(expr) + " => " + format_sexp(opt) + " (expected " + format_sexp(expected) + ", steps=" + str(xao_proper_list_len(steps)) + ", verified=" + ("t" if al_truthy(ok) else "nil") + ")"))

# Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
# !caps: (!io !fs !try)
def xao_st_test_custom_laws(base_laws, tmp_dir):
    lpath = xao_path_join(tmp_dir, "custom-laws.aln")
    lsrc = ("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n" + "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n" + "(law comb-zero (x) (comb x zero) x)\n")
    write_file(lpath, lsrc)
    lres = xao_load_laws_file(lpath)
    if (head(lres) is None):
        return xao_st_report("custom-laws-load", None, tail(lres))
    else:
        merged = xao_append_fast(base_laws, tail(lres))
        ok1 = xao_st_check_opt("custom-law-dir", [sym("let"), [[sym("n"), 5]], [sym("+"), [sym("sq"), sym("n")], [sym("sq"), sym("n")]]], [sym("let"), [[sym("n"), 5]], [sym("fxshl"), [sym("sq"), sym("n")], 1]], merged)
        ok2 = xao_st_check_opt("custom-law-bidi", [sym("comb"), [sym("comb"), sym("a"), sym("zero")], sym("b")], [sym("comb"), sym("a"), sym("b")], merged)
        sh_res = xao_parse_law_forms([[sym("law"), sym("add-zero-r"), [sym("x")], [sym("+"), sym("x"), 0], 999]])
        cf_res = xao_parse_law_forms([[sym("law"), sym("const-fold"), [sym("x")], [sym("+"), sym("x"), 0], 999]])
        ok3 = xao_st_report("custom-law-builtin-collision-rejected", (al_bool((head(sh_res) is None)) and al_bool((head(cf_res) is None))), "rejected custom laws colliding with add-zero-r / const-fold")
        return ((ok3 if al_truthy(ok2) else None) if al_truthy(ok1) else None)

# Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
# !caps: !io
def xao_st_test_tampered(laws):
    r1 = xao_verify_rewrite([sym("+"), sym("a"), 0], sym("b"), [[[sym("+"), sym("a"), 0], sym("b"), sym("add-zero-r"), sym("fwd")]], laws)
    r2 = xao_verify_rewrite(sym("a"), [sym("+"), sym("a"), 0], [[sym("a"), [sym("+"), sym("a"), 0], sym("add-zero-r"), sym("bwd")]], laws)
    r3 = xao_verify_rewrite([sym("*"), [sym("print"), 1], 0], 0, [[[sym("*"), [sym("print"), 1], 0], 0, sym("mul-zero-r"), sym("fwd")]], laws)
    r4 = xao_verify_rewrite([sym("+"), 2, 3], 6, [[[sym("+"), 2, 3], 6, sym("const-fold"), sym("fwd")]], laws)
    r5 = xao_verify_rewrite([sym("+"), [sym("+"), sym("a"), 0], 0], sym("a"), [[[sym("+"), sym("a"), 0], sym("a"), sym("add-zero-r"), sym("fwd")]], laws)
    pass_ = (
        al_bool((r1 is None)) and
        (
            al_bool((r2 is None)) and
            (al_bool((r3 is None)) and (al_bool((r4 is None)) and al_bool((r5 is None))))
        )
    )
    return xao_st_report("tampered-proof-rejection", pass_, (
        "all 5 tampered proofs rejected"
        if al_truthy(pass_)
        else "FAILURE: a tampered proof was accepted!"
    ))

# Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
# !caps: (!fs-ro !exec)
def xao_resolve_compiler():
    ex = sys_exec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "")
    path = nth(1, ex)
    sib = (
        xao_path_join(xao_dirname(path), "alien-compiler")
        if (al_num_eq(head(ex), 0) and (al_len(path) > 0) and al_num_eq(al_at(path, 0), 47))
        else None
    )
    if ((not (sib is None)) and al_truthy(xao_executable_p(sib))):
        return sib
    elif al_truthy(xao_executable_p("build/alien-compiler")):
        return "build/alien-compiler"
    else:
        return None

# Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
# !caps: (!io !fs !exec)
def xao_st_e2e_parity(laws, tmp_dir):
    comp = xao_resolve_compiler()
    if (comp is None):
        return xao_st_report("e2e-compile-parity", None, "alien-compiler binary not found")
    else:
        orig_src_p = xao_path_join(tmp_dir, "original.aln")
        opt_src_p = xao_path_join(tmp_dir, "optimized.aln")
        orig_bin_p = xao_path_join(tmp_dir, "original.elf")
        opt_bin_p = xao_path_join(tmp_dir, "optimized.elf")
        prog_txt = ("(defun calc (a b c)\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n\n" + "(defun list-id (x y z)\n" + "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n" + "(defun keep-effect (x) !io\n" + "  (progn (* (print x) 0) (fx* x 4)))\n\n" + "(defun bigint-id-run ()\n" + "  (let ((x 1152921504606846976))\n" + "    (eq x (+ x 0))))\n\n" + "(defun main () !io\n" + "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n")
        pres = xao_parse_lisp(prog_txt)
        if (head(pres) is None):
            return xao_st_report("e2e-compile-parity", None, tail(pres))
        else:
            oforms, dcnt, rcnt, vcnt, onodes, nnodes = xao_optimize_program(tail(pres), laws, 4, 250)
            opt_txt = format_program(oforms)
            write_file(orig_src_p, prog_txt)
            write_file(opt_src_p, opt_txt)
            c1 = sys_exec(
                [
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    orig_src_p,
                    "--out-elf",
                    orig_bin_p
                ],
                ""
            )
            c2 = sys_exec(
                [
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    opt_src_p,
                    "--out-elf",
                    opt_bin_p
                ],
                ""
            )
            rc1 = nth(0, c1)
            rc2 = nth(0, c2)
            if ((not al_num_eq(rc1, 0)) or (not al_num_eq(rc2, 0))):
                return xao_st_report("e2e-compile-parity", None, ("compile failed rc1=" + str(rc1) + " rc2=" + str(rc2)))
            else:
                r1 = sys_exec([orig_bin_p, "--call", "main"], "")
                r2 = sys_exec([opt_bin_p, "--call", "main"], "")
                big1 = sys_exec([orig_bin_p, "--call", "bigint-id-run"], "")
                big2 = sys_exec([opt_bin_p, "--call", "bigint-id-run"], "")
                rrc1 = nth(0, r1)
                rrc2 = nth(0, r2)
                out1 = nth(1, r1)
                out2 = nth(1, r2)
                pass_ = (
                    al_bool(al_num_eq(rrc1, 0)) and
                    (
                        al_bool(al_num_eq(rrc2, 0)) and
                        (
                            al_equal(out1, out2) and
                            (
                                al_bool(al_num_eq(head(big1), 0)) and
                                (
                                    al_bool(al_num_eq(head(big2), 0)) and
                                    (
                                        al_equal(nth(1, big1), "nil\n") and
                                        (
                                            al_equal(big1, big2) and
                                            (al_bool(al_num_eq(rcnt, 2)) and (al_bool(al_num_eq(vcnt, 2)) and al_bool((nnodes < onodes))))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
                return xao_st_report("e2e-compile-parity", pass_, ("defuns=" + str(dcnt) + " rewritten=" + str(rcnt) + " verified=" + str(vcnt) + " nodes=" + str(onodes) + "->" + str(nnodes) + " parity=" + ("EXACT" if al_equal(out1, out2) else "MISMATCH")))

# Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
# !caps: !io
def xao_st_check_prog(name, src, expected_forms, laws):
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, dcnt, rcnt, vcnt, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        pass_ = (al_equal(oforms, expected_forms) and al_bool(al_num_eq(rcnt, vcnt)))
        return xao_st_report(name, pass_, (format_program(oforms) + " (expected " + format_program(expected_forms) + ")"))

# Self-test assertion checking whole-program optimization and print-back text formatting.
# !caps: !io
def xao_st_check_text(name, src, expected_text, laws):
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, dcnt, rcnt, vcnt, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        out = xao_format_out(oforms)
        pass_ = (al_equal(out, expected_text) and al_bool(al_num_eq(rcnt, vcnt)))
        return xao_st_report(name, pass_, (out + " (expected " + expected_text + ")"))

# f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
# 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
# !caps: !io
def xao_st_test_float_literals(laws):
    f1 = xao_st_check_text("float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n", laws)
    f2 = xao_st_check_text("float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n", laws)
    f3 = xao_st_check_text("float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n", laws)
    f4 = xao_st_check_text("float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n", laws)
    f5 = xao_st_check_text("float-var-laws-kept", "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))", "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n", laws)
    f6 = xao_st_check_text("float-signed-zero-distinct", "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))", "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n", laws)
    f7 = xao_st_check_text("float-quoted-signed-zero", "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))", "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n", laws)
    f8 = xao_st_check_text("float-if-same-and-int-fold", "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))", "(def f (c) (list 1.5 5))\n", laws)
    return (
        (
            (
                (
                    (((f8 if al_truthy(f7) else None) if al_truthy(f6) else None) if al_truthy(f5) else None)
                    if al_truthy(f4)
                    else None
                )
                if al_truthy(f3)
                else None
            )
            if al_truthy(f2)
            else None
        )
        if al_truthy(f1)
        else None
    )

# Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
# !caps: !io
def xao_st_test_soundness(laws):
    return xao_all_pass(xao_st_kept("unsound-not-not-kept", [sym("not"), [sym("not"), sym("x")]], laws), xao_st_kept("unsound-and-x-t-kept", [sym("and"), sym("x"), True], laws), xao_st_kept("unsound-or-x-nil-kept", [sym("or"), sym("x"), None], laws), xao_st_kept("untyped-mul-zero-kept", [sym("*"), sym("x"), 0], laws), xao_st_kept("untyped-sub-self-kept", [sym("-"), sym("x"), sym("x")], laws), xao_st_kept("untyped-add-zero-kept", [sym("+"), sym("x"), 0], laws), xao_st_kept("untyped-mul-one-kept", [sym("*"), sym("x"), 1], laws), xao_st_kept("untyped-cancel-kept", [sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")], laws), xao_st_kept("partial-vec-ref-if-same", [sym("if"), sym("c"), [sym("vec-ref"), sym("v"), 0], [sym("vec-ref"), sym("v"), 0]], laws), xao_st_kept("shadow-op-let", [
        sym("let"),
        [[sym("fx*"), [sym("lambda"), [sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]]]],
        [sym("fx*"), sym("x"), 8]
    ], laws), xao_st_kept("shadow-rhs-op-let", [sym("let"), [[sym("fxshl"), [sym("lambda"), [sym("a"), sym("b")], 0]]], [sym("fx*"), sym("x"), 8]], laws), xao_st_check_prog("def-typed-int-laws", "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))", [
        [
            sym("def"),
            sym("f1"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("requires"), [sym(">="), sym("x"), 0]],
            0
        ],
        [sym("def-"), sym("f2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
    ], laws), (
        lambda opt, _st, ok:
            xao_st_report("zero-cap-cutoff-safe", (al_equal(opt, [sym("fx*"), sym("x"), 8]) if al_truthy(ok) else None), "cutoff preserved expr")
    )(*(xao_optimize_expr([sym("fx*"), sym("x"), 8], laws, 0, 0))), xao_st_kept("untyped-rev-rev-kept", [sym("reverse"), [sym("reverse"), sym("x")]], laws), xao_st_kept("untyped-append-nil-r-kept", [sym("append"), sym("x"), None], laws), xao_st_kept("improper-list-rev-rev-kept", [sym("reverse"), [sym("reverse"), [sym("quote"), cons(1, 2)]]], laws), xao_st_kept("improper-list-append-nil-r-kept", [sym("append"), [sym("quote"), cons(1, 2)], None], laws), xao_st_kept("proper-list-rev-rev-keeps-copy", [sym("reverse"), [sym("reverse"), [sym("list"), sym("a"), sym("b")]]], laws), xao_st_kept("proper-list-append-keeps-copy", [sym("append"), [sym("cons"), sym("a"), None], None], laws), xao_st_check_prog("list-copy-identity", "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))", [
        [
            sym("def"),
            sym("f"),
            [sym("a"), sym("b")],
            [
                sym("let"),
                [[sym("xs"), [sym("list"), sym("a"), sym("b")]]],
                [
                    sym("list"),
                    [sym("eq"), sym("xs"), [sym("append"), sym("xs"), None]],
                    [sym("eq"), sym("xs"), [sym("reverse"), [sym("reverse"), sym("xs")]]]
                ]
            ]
        ]
    ], laws), xao_st_kept("trapping-cond-if-same-kept", [sym("if"), [sym("car"), 42], 1, 1], laws), xao_st_kept("trapping-cdr-car-cons-kept", [sym("car"), [sym("cons"), 1, [sym("car"), 42]]], laws), xao_st_kept("trapping-car-cdr-cons-kept", [sym("cdr"), [sym("cons"), [sym("car"), 42], 1]], laws), xao_st_kept("impure-fxadd-assoc-kept", [sym("fx+"), [sym("fx+"), sym("a"), sym("b")], [sym("print"), 1]], laws), xao_st_check_prog("bignum-fxmul-zero-kept", "(def f ((x i64) (y i64)) (fx* (+ x y) 0))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            [sym("fx*"), [sym("+"), sym("x"), sym("y")], 0]
        ]
    ], laws), xao_st_check_prog("typed-fxmul-distrib-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("c"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx*"), sym("a"), [sym("fx+"), sym("b"), sym("c")]]
        ]
    ], laws), xao_st_check_prog("bind-shadows-intvar", "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            [sym("bind"), [sym("x"), sym("y")], [sym("values"), "a", 1], [sym("fx+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("bind-preserves-outer-intvar", "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("bind"), [sym("a"), sym("b")], [sym("values"), 1, 2], sym("x")]
        ]
    ], laws), xao_st_check_prog("match-pat-shadows-intvar", "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")], [sym("p"), sym("any")]],
            [
                sym("match"),
                sym("p"),
                [[sym("cons"), sym("x"), sym("y")], [sym("fx+"), sym("x"), 0]],
                [sym("_"), 0]
            ]
        ]
    ], laws), xao_st_check_prog("let-shadow-kills-intvar", "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            [sym("let"), [[sym("x"), "str"]], [sym("fx+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("recv-match-pat-kills-intvar", "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("!actors"),
            [sym("recv-match"), [sym("x"), [sym("fx+"), sym("x"), 0]]]
        ]
    ], laws), xao_all_pass(xao_st_check_prog("fix-result-exact-arity-3arg-kept", "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("a"), sym("i64")]],
            [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1, 2]]], [sym("fx*"), sym("y"), 0]]
        ]
    ], laws), xao_st_check_prog("fix-result-exact-arity-2arg-opt", "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("a"), sym("i64")]],
            [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1]]], 0]
        ]
    ], laws)), xao_st_check_prog("data-variant-top-shadow", "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))", [
        [sym("data"), sym("foo"), [sym("car"), [sym("x"), sym("i64")]]],
        [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1]]]
    ], laws), xao_st_check_prog("letstar-bind-verify-int", "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("let*"), [[sym("a"), sym("x")], [sym("b"), sym("a")]], sym("b")]
        ]
    ], laws), xao_st_check_prog("list-param-rev-rev-kept", "(def f ((xs list)) (reverse (reverse xs)))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("reverse"), [sym("reverse"), sym("xs")]]]], laws), xao_st_check_prog("list-param-append-nil-kept", "(def f ((xs list)) (append xs nil))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("append"), sym("xs"), None]]], laws), xao_st_check_prog("unchecked-let-ann-kept", "(def f () (let (((x i64) \"boom\")) (fx* x 0)))", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("let"), [[[sym("x"), sym("i64")], "boom"]], [sym("fx*"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("unchecked-letstar-ann-kept", "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("let*"), [[[sym("x"), sym("i64")], "boom"]], [sym("fx+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("unchecked-lambda-ann-kept", "(def f () (lambda ((x i64)) (fx* x 0)))", [[sym("def"), sym("f"), None, [sym("lambda"), [[sym("x"), sym("i64")]], [sym("fx*"), sym("x"), 0]]]], laws), xao_st_check_prog("lambda-param-kills-intvar", "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            [sym("funcall"), [sym("lambda"), [sym("x")], [sym("fx+"), sym("x"), 0]], "s"]
        ]
    ], laws), xao_st_check_prog("letstar-shadow-kills-outer-intvar", "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("let*"), [[sym("x"), 1], [sym("x"), "s"]], [sym("fx+"), sym("x"), 0]]
        ]
    ], laws), (
        lambda t1:
            (
                lambda t2:
                    (
                        lambda ok:
                            xao_st_report("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands")
                    )((al_bool((t1 is None)) and al_bool((t2 is None))))
            )(xao_verify_rewrite([sym("+"), [sym("len"), 5], [sym("car"), 5]], [sym("+"), [sym("car"), 5], [sym("len"), 5]], [
                    [
                        [sym("+"), [sym("len"), 5], [sym("car"), 5]],
                        [sym("+"), [sym("car"), 5], [sym("len"), 5]],
                        sym("add-comm"),
                        sym("fwd")
                    ]
                ], laws))
    )(xao_verify_rewrite([sym("fx+"), [sym("fx/"), 1, 0], [sym("car"), 5]], [sym("fx+"), [sym("car"), 5], [sym("fx/"), 1, 0]], [
            [
                [sym("fx+"), [sym("fx/"), 1, 0], [sym("car"), 5]],
                [sym("fx+"), [sym("car"), 5], [sym("fx/"), 1, 0]],
                sym("fxadd-comm"),
                sym("fwd")
            ]
        ], laws)), xao_st_check_prog("allowbig-struct-ret-int-not-fix", "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))", [
        [sym("defstruct"), sym("pair2"), [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
        [
            sym("def"),
            sym("mk"),
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            sym("pair2"),
            [sym("make-pair2"), [sym("fx+"), sym("x"), 0], [sym("fx*"), sym("y"), 0]]
        ]
    ], laws), xao_st_check_prog("int-result-exact-arity-len-kept", "(def f (x) (let ((y (len x 1))) (fx+ y 0)))", [
        [
            sym("def"),
            sym("f"),
            [sym("x")],
            [sym("let"), [[sym("y"), [sym("len"), sym("x"), 1]]], [sym("fx+"), sym("y"), 0]]
        ]
    ], laws), (
        lambda imp_let:
            xao_st_report("improper-let-impure", al_bool((xao_pure_expr_p(imp_let) is None)), "improper let rejected as impure")
    )(cons(sym("let"), cons(cons([sym("x"), [sym("print"), 1]], sym("bad")), [1]))), xao_st_check_prog("match-pattern-preserved", "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))", [
        [
            sym("def"),
            sym("f"),
            [sym("p")],
            [sym("match"), sym("p"), [[sym("cons"), [sym("fx+"), 1, 0], sym("y")], 5], [sym("_"), 0]]
        ]
    ], laws), (
        lambda sh:
            (
                lambda ok:
                    xao_st_report("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed")
            )((
                    al_bool((sym("mybox") in sh)) and
                    (
                        al_bool((sym("make-mybox") in sh)) and
                        (
                            al_bool((sym("mybox-p") in sh)) and
                            (al_bool((sym("mybox-val") in sh)) and al_bool((sym("mybox-with-val") in sh)))
                        )
                    )
                ))
    )(xao_collect_top_shadow([[sym("defstruct"), sym("mybox"), [sym("val"), sym("i64")]]], {})), xao_st_check_prog("shadow-t-if-true-kept", "(def f (t) (if t 1 2))", [[sym("def"), sym("f"), [True], [sym("if"), True, 1, 2]]], laws), xao_st_check_prog("shadow-nil-append-kept", "(def f (nil) (append nil (list 1)))", [[sym("def"), sym("f"), [None], [sym("append"), None, [sym("list"), 1]]]], laws))

# t1: macro-call guard, custom-law honesty
# !caps: (!io !fs-ro !try)
def xao_st_test_macro_guard_and_laws(laws):
    src1 = ("(defmacro nm (x) (if (pairp x) (len x) -1))" + "(defmacro qq (x) (quasiquote (quote (unquote x))))" + "(def f ((x int)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))" + "(def g ((x int)) (fx+ x 0))")
    exp1 = [
        [
            sym("defmacro"),
            sym("nm"),
            [sym("x")],
            [sym("if"), [sym("pairp"), sym("x")], [sym("len"), sym("x")], -1]
        ],
        [
            sym("defmacro"),
            sym("qq"),
            [sym("x")],
            [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
        ],
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("int")]],
            [
                sym("list"),
                [sym("nm"), [sym("fx+"), 1, 2]],
                [sym("qq"), [sym("fx+"), sym("x"), 0]],
                [sym("fx+"), sym("x"), 0]
            ]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("int")]], sym("x")]
    ]
    p1 = xao_parse_lisp(src1)
    r1 = (
        None
        if (head(p1) is None)
        else (
            lambda of, sv, cr:
                al_equal(of, exp1)
        )(*(xao_optimize_program_guarded(tail(p1), laws, 4, 250, None, ".")))
    )
    a1 = xao_st_report("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim")
    src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))"
    exp2 = [
        [sym("import"), sym("nosuchmod")],
        [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("mystery"), [sym("fx+"), 1, 2]]],
        [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("fx+"), sym("x"), 0]]
    ]
    p2 = xao_parse_lisp(src2)
    r2 = (
        None
        if (head(p2) is None)
        else (
            lambda of, sv, cr:
                (
                    al_equal(of, exp2) and
                    (
                        al_bool(al_num_eq(al_at(sv, 1), 0)) and
                        (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool((cr is None)))
                    )
                )
        )(*(xao_optimize_program_guarded(tail(p2), laws, 4, 250, None, ".")))
    )
    a2 = xao_st_report("unresolved-import-unknown-head-kept", r2, "unresolved import fails closed (unknown heads and builtins kept verbatim)")
    bad = xao_parse_law_forms([[sym("law"), sym("bad-inc"), [sym("x")], [sym("+"), sym("x"), 1], sym("x")]])
    a3 = xao_st_report("custom-law-differential-reject", al_bool((head(bad) is None)), "(law bad (x) (+ x 1) x) rejected")
    good = xao_parse_law_forms([
        [
            sym("law"),
            sym("dsq-t1"),
            [sym("x")],
            [sym("+"), [sym("*"), sym("x"), 2], [sym("*"), sym("x"), 2]],
            [sym("*"), sym("x"), 4]
        ]
    ])
    r4 = (
        None
        if (head(good) is None)
        else (
            lambda p4:
                (
                    lambda of, sv, cr:
                        (
                            al_bool(al_num_eq(al_at(sv, 1), 1)) and
                            (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool(al_num_eq(al_at(sv, 5), 1)))
                        )
                )(*(xao_optimize_program_guarded(tail(p4), xao_append_fast(laws, tail(good)), 4, 250, None, ".")))
        )(xao_parse_lisp("(def f ((x int)) -> int (+ (* x 2) (* x 2)))"))
    )
    a4 = xao_st_report("custom-law-rewrite-not-counted-verified", r4, "rewritten=1 verified=0 unverified_custom=1")
    src5 = ("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))" + "(gen dm)" + "(def f ((x int)) (dm (+ x 0)))" + "(def g ((x int)) (+ x 0))")
    exp5 = [
        [
            sym("defmacro"),
            sym("gen"),
            [sym("name")],
            [
                sym("quasiquote"),
                [
                    sym("defmacro"),
                    [sym("unquote"), sym("name")],
                    [sym("x")],
                    [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
                ]
            ]
        ],
        [sym("gen"), sym("dm")],
        [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("dm"), [sym("+"), sym("x"), 0]]],
        [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("+"), sym("x"), 0]]
    ]
    p5 = xao_parse_lisp(src5)
    r5 = (
        None
        if (head(p5) is None)
        else (
            lambda of, sv, cr:
                (
                    al_equal(of, exp5) and
                    (
                        al_bool(al_num_eq(al_at(sv, 0), 2)) and
                        (
                            al_bool(al_num_eq(al_at(sv, 1), 0)) and
                            (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool((cr is None)))
                        )
                    )
                )
        )(*(xao_optimize_program_guarded(tail(p5), laws, 4, 250, True, ".")))
    )
    a5 = xao_st_report("macro-generated-macro-args-not-rewritten", r5, "a top-level macro call fails closed: every def kept, no Lean records")
    bigl = xao_parse_law_forms([[sym("law"), sym("bigonly"), [sym("x")], [sym("fxand"), [sym("*"), sym("x"), sym("x")], 1024], 0]])
    a6 = xao_st_report("custom-law-big-values-rejected", al_bool((head(bigl) is None)), "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)")
    fxw = xao_parse_law_forms([
        [
            sym("law"),
            sym("fxwrap"),
            [sym("x")],
            [sym("fx*"), sym("x"), sym("x")],
            [sym("*"), sym("x"), sym("x")]
        ]
    ])
    a7 = xao_st_report("custom-law-fx-wrap-semantics", al_bool((head(fxw) is None)), "fx* wraps at 61 bits, * does not")
    okl = xao_parse_law_forms([
        [
            sym("law"),
            sym("fxcomm2"),
            [sym("x"), sym("y")],
            [sym("fx*"), sym("x"), sym("y")],
            [sym("fx*"), sym("y"), sym("x")]
        ],
        [
            sym("law"),
            sym("adist"),
            [sym("x"), sym("y"), sym("z")],
            [sym("*"), sym("x"), [sym("+"), sym("y"), sym("z")]],
            [sym("+"), [sym("*"), sym("x"), sym("y")], [sym("*"), sym("x"), sym("z")]]
        ]
    ])
    a8 = xao_st_report("custom-law-valid-accepted", al_bool((not (head(okl) is None))), "valid fx/generic laws accepted")
    lenl = xao_parse_law_forms([[sym("law"), sym("lenlaw"), [sym("x")], [sym("len"), sym("x")], [sym("len"), sym("x")]]])
    a9 = xao_st_report("custom-law-unsupported-op-noted", (
        al_bool((not (head(lenl) is None))) and
        al_equal(xao_ls_unsupported(xao_law_lhs(head(tail(lenl)))), "len")
    ), "laws with unevaluable operators are reported as unchecked")
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xao_st_check_prog("quasiquote-template-kept", "(def f ((x int)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))", [
                                            [
                                                sym("def"),
                                                sym("f"),
                                                [[sym("x"), sym("int")]],
                                                [
                                                    sym("list"),
                                                    [sym("quasiquote"), [sym("a"), [sym("unquote"), [sym("fx+"), sym("x"), 0]], [sym("fx+"), 1, 2]]],
                                                    sym("x")
                                                ]
                                            ]
                                        ], laws)
                                        if al_truthy(a9)
                                        else None
                                    )
                                    if al_truthy(a8)
                                    else None
                                )
                                if al_truthy(a7)
                                else None
                            )
                            if al_truthy(a6)
                            else None
                        )
                        if al_truthy(a5)
                        else None
                    )
                    if al_truthy(a4)
                    else None
                )
                if al_truthy(a3)
                else None
            )
            if al_truthy(a2)
            else None
        )
        if al_truthy(a1)
        else None
    )

# Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
# local
def xao_st_extraction_cost_overflow() -> bool:
    max_cost = 1152921504606846975
    args = [0, 0]
    slots: list[int] = ([-1] * 4)  # !unique
    slots_2: list[int] = map_put(slots, 0, max_cost)  # !unique
    sparse: XaoUniqSparseCosts = map_put({}, 0, cons(max_cost, 0))
    d = xao_cost_relax_all(None, None, None, 1, 1, args, 10, {}, slots_2, {}, {}, {}, None, 1)
    s = xao_cost_relax_sparse(None, None, None, 1, 1, args, 10, {}, sparse, {}, {}, {}, None, 1)
    return (al_bool(al_num_eq(xao_cost_best_nid(d, 1), -1)) and al_bool((not (1 in s))))

# Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
# !caps: !io
def xao_st_test_emit_lean_proof(laws):
    src = ("(def calc ((a i64) (b i64) (c i64)) -> i64\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n" + "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" + "(def app-id ((x i64)) -> i64 (fx- x x))\n" + "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n" + "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n")
    pres = xao_parse_lisp(src)
    cond_src = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n"
    pres_cond = xao_parse_lisp(cond_src)
    if ((head(pres) is None) or (head(pres_cond) is None)):
        return xao_st_report("emit-lean-proof-cert", None, "parse failed")
    else:
        _oforms, sv, crecs = xao_optimize_program_cert(tail(pres), laws, 4, 250)
        oforms_c, sv_c, _crecs_c = xao_optimize_program_cert(tail(pres_cond), laws, 4, 250)
        _oforms_nc, _dc_nc, rcnt_nc, _vc_nc, _on_nc, _nn_nc = xao_optimize_program(tail(pres_cond), laws, 4, 250)
        rcnt = al_at(sv, 1)
        vcnt = al_at(sv, 2)
        lean_txt = xao_emit_lean_proof_text(crecs, laws)
        has_imp = xao_str_contains_p(lean_txt, "import alien_opt_rules")
        has_ns = xao_str_contains_p(lean_txt, "namespace AlienOptCert")
        has_man = xao_str_contains_p(lean_txt, "theorem opt_cert_laws_certified")
        has_calc = xao_str_contains_p(lean_txt, "theorem opt_calc_v_sound")
        has_dead = xao_str_contains_p(lean_txt, "theorem opt_dead_br_sound")
        has_app = xao_str_contains_p(lean_txt, "theorem opt_app_id_sound")
        has_slet = (
            (
                xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
                if al_truthy(xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"))
                else None
            )
            if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_strict_let_sound (p_x : OptVal)"))
            else None
        )
        has_hy = xao_str_contains_p(lean_txt, "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)")
        has_ax = xao_str_contains_p(lean_txt, "#print axioms opt_calc_v_sound")
        no_sorry = (
            al_bool((not al_truthy(xao_str_contains_p(lean_txt, "sorry")))) and
            (
                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "admit")))) and
                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "axiom "))))
            )
        )
        cond_reverted = (
            al_equal(oforms_c, tail(pres_cond)) and
            (
                al_bool(al_num_eq(al_at(sv_c, 1), 0)) and
                (al_bool(al_num_eq(al_at(sv_c, 2), 0)) and al_bool(al_num_eq(rcnt_nc, 1)))
            )
        )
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
                                                        (xao_st_extraction_cost_overflow() if al_truthy(cond_reverted) else None)
                                                        if al_truthy(no_sorry)
                                                        else None
                                                    )
                                                    if al_truthy(has_ax)
                                                    else None
                                                )
                                                if al_truthy(has_hy)
                                                else None
                                            )
                                            if al_truthy(has_slet)
                                            else None
                                        )
                                        if al_truthy(has_app)
                                        else None
                                    )
                                    if al_truthy(has_dead)
                                    else None
                                )
                                if al_truthy(has_calc)
                                else None
                            )
                            if al_truthy(has_man)
                            else None
                        )
                        if al_truthy(has_ns)
                        else None
                    )
                    if al_truthy(has_imp)
                    else None
                )
                if al_num_eq(vcnt, 5)
                else None
            )
            if al_num_eq(rcnt, 5)
            else None
        )
        return xao_st_report("emit-lean-proof-cert", pass_, (
            ("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, " + str(al_len(lean_txt)) + " B)")
            if al_truthy(pass_)
            else "FAILED Lean 4 certificate generation checks"
        ))

# Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
# !caps: !io
def xao_st_test_sprint234(laws):
    vec_ops_ok = (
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
                                                                                                                                                                        al_bool((xao_valid_cap_spec_p(sym("!pure")) is None)) and
                                                                                                                                                                        al_bool((xao_valid_cap_spec_p([sym("!pure"), sym("!io")]) is None))
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xao_valid_cap_spec_p([sym("!io"), sym("!dyn")]))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xao_valid_cap_spec_p(sym("!dyn")))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if (xao_pure_expr_p([sym("while"), None, 1]) is None)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if (xao_pure_expr_p([sym("setq"), sym("x"), 1]) is None)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if (xao_pure_expr_p([sym("defvar"), sym("g"), 1]) is None)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if (xao_pure_expr_p([sym("import"), sym("m")]) is None)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if (xao_pure_expr_p([sym("module"), sym("m")]) is None)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (xao_pure_expr_p([sym("recv-match"), [sym("_"), 1]]) is None)
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if (xao_pure_expr_p([sym("with-arena"), [sym("print"), 1]]) is None)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xao_pure_expr_p([sym("with-arena"), [sym("+"), sym("x"), 0]]))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xao_pure_expr_p([sym("u8-vec-find"), sym("buf"), 65, 0]))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xao_pure_expr_p([sym("i32-vec-sum"), sym("v")]))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xao_pure_expr_p([sym("f32-vec-dot"), sym("a"), sym("b")]))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xao_pure_op_p(sym("u8-vec-sum")))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xao_pure_op_p(sym("u8-vec-find")))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xao_pure_op_p(sym("u8-vec-set")))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xao_pure_op_p(sym("u8-vec-ref")))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xao_pure_op_p(sym("u8-vec-len")))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xao_pure_op_p(sym("u8-vecp")))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xao_pure_op_p(sym("u8-vec-from-list")))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xao_pure_op_p(sym("u8-vec-make")))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xao_pure_op_p(sym("i32-vec-sum")))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xao_pure_op_p(sym("i32-vec-dot")))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xao_pure_op_p(sym("i32-vec-add")))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xao_pure_op_p(sym("i32-vec-set")))
                                                                    else None
                                                                )
                                                                if al_truthy(xao_pure_op_p(sym("i32-vec-ref")))
                                                                else None
                                                            )
                                                            if al_truthy(xao_pure_op_p(sym("i32-vec-len")))
                                                            else None
                                                        )
                                                        if al_truthy(xao_pure_op_p(sym("i32-vecp")))
                                                        else None
                                                    )
                                                    if al_truthy(xao_pure_op_p(sym("i32-vec-from-list")))
                                                    else None
                                                )
                                                if al_truthy(xao_pure_op_p(sym("i32-vec-make")))
                                                else None
                                            )
                                            if al_truthy(xao_pure_op_p(sym("f32-vec-sum")))
                                            else None
                                        )
                                        if al_truthy(xao_pure_op_p(sym("f32-vec-scale")))
                                        else None
                                    )
                                    if al_truthy(xao_pure_op_p(sym("f32-vec-add")))
                                    else None
                                )
                                if al_truthy(xao_pure_op_p(sym("f32-vec-dot")))
                                else None
                            )
                            if al_truthy(xao_pure_op_p(sym("f32-vec-set")))
                            else None
                        )
                        if al_truthy(xao_pure_op_p(sym("f32-vec-ref")))
                        else None
                    )
                    if al_truthy(xao_pure_op_p(sym("f32-vec-len")))
                    else None
                )
                if al_truthy(xao_pure_op_p(sym("f32-vecp")))
                else None
            )
            if al_truthy(xao_pure_op_p(sym("f32-vec-from-list")))
            else None
        )
        if al_truthy(xao_pure_op_p(sym("f32-vec-make")))
        else None
    )
    t1 = xao_st_report("sp234-27vecs-and-purity", vec_ops_ok, "27 packed vecs + with-arena/recv-match/module/cap purity checks ok")
    t2 = xao_st_check_opt("sp234-pred-if-same", [
        sym("let"),
        [[sym("c"), 1]],
        [sym("if"), sym("c"), [sym("f32-vecp"), sym("x")], [sym("f32-vecp"), sym("x")]]
    ], [sym("let"), [[sym("c"), 1]], [sym("f32-vecp"), sym("x")]], laws)
    t3 = (
        (
            xao_st_check_opt("sp234-partial-vec-ifsame-opt", [
                sym("let"),
                [[sym("c"), 1]],
                [sym("if"), sym("c"), [sym("f32-vec-ref"), sym("v"), 0], [sym("f32-vec-ref"), sym("v"), 0]]
            ], [sym("let"), [[sym("c"), 1]], [sym("f32-vec-ref"), sym("v"), 0]], laws)
            if al_truthy(xao_st_check_opt("sp234-partial-vec-carcons-guarded", [sym("car"), [sym("cons"), 1, [sym("f32-vec-ref"), sym("v"), 0]]], [sym("car"), [sym("cons"), 1, [sym("f32-vec-ref"), sym("v"), 0]]], laws))
            else None
        )
        if al_truthy(xao_st_check_opt("sp234-partial-vec-cond-guarded", [sym("if"), [sym("f32-vec-ref"), sym("v"), 0], 1, 1], [sym("if"), [sym("f32-vec-ref"), sym("v"), 0], 1, 1], laws))
        else None
    )
    t4 = xao_st_check_opt("sp234-arena-recv-zero-guarded", [
        sym("list"),
        [sym("*"), [sym("with-arena"), [sym("print"), 1]], 0],
        [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0]
    ], [
        sym("list"),
        [sym("*"), [sym("with-arena"), [sym("print"), 1]], 0],
        [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0]
    ], laws)
    prog_src = ("(data (Option a) (None) (Some (val a)))\n" + "(struct (Box a) (val a))\n" + "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (with-arena\n" + "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n" + "      (fx+ x 0))))\n" + "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n" + "  (match o\n" + "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" + "    ((Some v) (fx+ v 0))\n" + "    (None 0)))\n" + "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n" + "  (funcall f (fx+ x 0)))\n" + "(def recv-opt ((k i64)) -> i64 !actors\n" + "  (recv-match\n" + "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" + "    ((:after (fx+ 10 5)) (fx+ k 0))))\n" + "(module Geo\n" + "  (export norm2 Box make-box)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (struct (Box a) (val a))\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (fx+ x 0)))\n")
    exp_forms = [
        [sym("data"), [sym("option"), sym("a")], [sym("none")], [sym("some"), [sym("val"), sym("a")]]],
        [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
        [
            sym("def"),
            sym("ref-caps"),
            [[sym("x"), sym("i64"), [sym(">"), sym("x"), 0]], [sym("v"), sym("!f32-vec")]],
            sym("->"),
            [sym("i64"), [sym(">="), sym("result"), 0]],
            [sym("!io"), sym("!fs-ro")],
            [
                sym("with-arena"),
                [sym("let"), [[[sym("tmp"), sym("!i32-vec")], [sym("i32-vec-make"), 2, 0]]], sym("x")]
            ]
        ],
        [
            sym("def"),
            sym("match-when-opt"),
            [[sym("o"), [sym("option"), sym("i64")]], [sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("match"),
                sym("o"),
                [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0], sym("k")],
                [[sym("some"), sym("v")], [sym("fx+"), sym("v"), 0]],
                [sym("none"), 0]
            ]
        ],
        [
            sym("def"),
            sym("dyn-call"),
            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64")]], [sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("!io"), sym("!dyn")],
            [sym("funcall"), sym("f"), sym("x")]
        ],
        [
            sym("def"),
            sym("recv-opt"),
            [[sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!actors"),
            [
                sym("recv-match"),
                [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0], sym("k")],
                [[sym(":after"), 15], sym("k")]
            ]
        ],
        [
            sym("module"),
            sym("geo"),
            [sym("export"), sym("norm2"), sym("box"), sym("make-box")],
            [sym("import"), sym("extra"), sym(":only"), [sym("helper")], sym(":as"), sym("ex")],
            [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
            [sym("def"), sym("norm2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ]
    ]
    t5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", prog_src, exp_forms, laws)
    mod_sh_src = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))"
    mod_sh_exp = [
        [
            sym("module"),
            sym("m"),
            [sym("export"), sym("f"), sym("car")],
            [sym("def"), sym("car"), [sym("p")], sym("p")],
            [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1]]]
        ]
    ]
    t6 = xao_st_check_prog("sp234-module-local-shadow", mod_sh_src, mod_sh_exp, laws)
    imp_sh_src = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))"
    imp_sh_exp = [
        [
            sym("module"),
            sym("m"),
            [sym("export"), sym("car")],
            [sym("def"), sym("car"), [sym("p")], sym("p")]
        ],
        [sym("import"), sym("m")],
        [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1]]]
    ]
    t6b = xao_st_check_prog("sp234-import-shadow", imp_sh_src, imp_sh_exp, laws)
    sh_gen = xao_collect_top_shadow([
        [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
        [sym("data"), [sym("opt"), sym("a")], [sym("n")], [sym("s"), [sym("v"), sym("a")]]],
        [sym("module"), sym("q"), [sym("def"), sym("h"), [sym("x")], sym("x")]]
    ], {})
    sh_ok = (
        al_bool((sym("box") in sh_gen)) and
        (
            al_bool((sym("make-box") in sh_gen)) and
            (
                al_bool((sym("box-val") in sh_gen)) and
                (
                    al_bool((sym("opt") in sh_gen)) and
                    (
                        al_bool((sym("opt-p") in sh_gen)) and
                        (al_bool((sym("s-v") in sh_gen)) and al_bool((sym("q/h") in sh_gen)))
                    )
                )
            )
        )
    )
    t7 = xao_st_report("sp234-generic-and-mod-shadow", sh_ok, "generic Box/Opt and module shadows collected")
    else_src = ("(data Wrapper (WrapElse (item any)))\n" + "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n")
    else_exp = [
        [sym("data"), sym("wrapper"), [sym("wrapelse"), [sym("item"), sym("any")]]],
        [
            sym("def"),
            sym("f"),
            [[sym("else"), sym("i64")]],
            [
                sym("match"),
                [sym("wrapelse"), "s"],
                [[sym("wrapelse"), sym("else")], [sym("fx*"), sym("else"), 0]],
                [sym("else"), sym("else")]
            ]
        ]
    ]
    t8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", else_src, else_exp, laws)
    return (
        (
            (
                (
                    (
                        (((t8 if al_truthy(t7) else None) if al_truthy(t6b) else None) if al_truthy(t6) else None)
                        if al_truthy(t5)
                        else None
                    )
                    if al_truthy(t4)
                    else None
                )
                if al_truthy(t3)
                else None
            )
            if al_truthy(t2)
            else None
        )
        if al_truthy(t1)
        else None
    )

# Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
# !caps: !io
def xao_st_test_parallel_parity(laws):
    top_src = ("(struct (Pair2 a) (fst a) (snd a))\n" + "(def p0 ((x i64)) -> i64 (fx+ x 0))\n" + "(def- p1 ((x i64)) -> i64 (fx* x 1))\n" + "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" + "(def p3 ((x i64)) -> i64 (fx* x 8))\n" + "(def p4 ((x i64)) -> i64 (fx- x x))\n" + "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n" + "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n" + "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n" + "(module SubMod\n" + "  (export m0 m1)\n" + "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n" + "  (def m1 ((x i64)) -> i64 (fx* x 4))\n" + "  (def m2 ((x i64)) -> i64 (fx- x x))\n" + "  (def m3 ((x i64)) -> i64 (fx* x 0))\n" + "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n" + "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n" + "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n" + "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n" + "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n")
    mod_src = ("(module BigMod\n" + "  (export b0 b1)\n" + "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n" + "  (def b1 ((x i64)) -> i64 (fx* x 1))\n" + "  (def b2 ((x i64)) -> i64 (fx* x 8))\n" + "  (def b3 ((x i64)) -> i64 (fx- x x))\n" + "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n" + "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n" + "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n" + "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n")
    pres1 = xao_parse_lisp(top_src)
    pres2 = xao_parse_lisp(mod_src)
    if ((head(pres1) is None) or (head(pres2) is None)):
        return xao_st_report("parallel-pmap-vec-parity", None, "parse failed")
    else:
        f1 = tail(pres1)
        f2 = tail(pres2)
        imp1 = xao_find_impure_defuns(f1)
        sh1 = xao_collect_top_shadow(f1, {})
        imp2 = xao_find_impure_defuns(f2)
        sh2 = xao_collect_top_shadow(f2, {})
        bmap = xao_builtin_law_names_map()
        par_of1, par_sv1, par_cr1 = xao_optimize_program_cert(f1, laws, 4, 250)
        seq_of1, seq_cnt1, seq_cr1 = xao_opt_program_seq_loop(f1, laws, 4, 250, imp1, sh1, True, bmap, None, None, None, 0, 0, 0)
        par_of2, par_sv2, par_cr2 = xao_optimize_program_cert(f2, laws, 4, 250)
        seq_of2, seq_cnt2, seq_cr2 = xao_opt_program_seq_loop(f2, laws, 4, 250, imp2, sh2, True, bmap, None, None, None, 0, 0, 0)
        par_of3, _dc3, rc3, vc3, on3, nn3 = xao_optimize_program(f1, laws, 4, 250)
        lean_p1 = xao_emit_lean_proof_text(par_cr1, laws)
        lean_s1 = xao_emit_lean_proof_text(seq_cr1, laws)
        lean_p2 = xao_emit_lean_proof_text(par_cr2, laws)
        lean_s2 = xao_emit_lean_proof_text(seq_cr2, laws)
        task0 = xao_opt_one_form_task([sym("def"), sym("t0"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0]], laws, 4, 250, None, {}, True, bmap)
        pass_ = (
            al_equal(par_of1, seq_of1) and
            (
                al_bool(al_num_eq(al_at(par_sv1, 0), al_at(seq_cnt1, 0))) and
                (
                    al_bool(al_num_eq(al_at(par_sv1, 1), al_at(seq_cnt1, 1))) and
                    (
                        al_bool(al_num_eq(al_at(par_sv1, 2), al_at(seq_cnt1, 2))) and
                        (
                            al_equal(lean_p1, lean_s1) and
                            (
                                al_equal(par_of2, seq_of2) and
                                (
                                    al_bool(al_num_eq(al_at(par_sv2, 0), al_at(seq_cnt2, 0))) and
                                    (
                                        al_bool(al_num_eq(al_at(par_sv2, 1), al_at(seq_cnt2, 1))) and
                                        (
                                            al_bool(al_num_eq(al_at(par_sv2, 2), al_at(seq_cnt2, 2))) and
                                            (
                                                al_equal(lean_p2, lean_s2) and
                                                (
                                                    al_bool(al_num_eq(al_at(par_sv1, 0), 17)) and
                                                    (
                                                        al_bool(al_num_eq(al_at(par_sv1, 1), 15)) and
                                                        (
                                                            al_bool(al_num_eq(rc3, 16)) and
                                                            (
                                                                al_bool(al_num_eq(vc3, 16)) and
                                                                (
                                                                    al_bool((nn3 < on3)) and
                                                                    (
                                                                        al_bool((not al_equal(par_of3, par_of1))) and
                                                                        (al_bool(al_num_eq(al_at(task0, 1), 1)) and al_bool(al_num_eq(al_at(task0, 2), 1)))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
        return xao_st_report("parallel-pmap-vec-parity", pass_, (
            "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity"
            if al_truthy(pass_)
            else "FAILED parallel pmap-vec parity"
        ))

# Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
# vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
# !caps: (!io !fs !exec)
def xao_st_test_encoding(laws):
    e1 = xao_st_check_text("enc-user-f64-form-quoted", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n", laws)
    e2 = xao_st_check_text("enc-dotted-float-tail", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n", laws)
    e3 = xao_st_check_text("enc-vector-and-escapes", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n", laws)
    e4 = xao_st_check_text("enc-string-mentions-sentinel", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n", laws)
    e5 = xao_st_check_text("inf-literals-print-back", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n", laws)
    e6 = xao_st_check_text("bar-escaped-bar-sentinel-text", "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)", "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n", laws)
    e7 = xao_st_check_text("bar-escaped-bar-tilde-text", "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)", "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n", laws)
    e8 = xao_st_check_text("bar-backslash-and-string-escapes", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n", laws)
    q1 = xao_parse_program("(def f (x) (quote . b))")
    q2 = xao_parse_program("(def f (x) '(quote . b))")
    q3 = xao_st_report("quote-improper-clean-error", (
        (head(q2) if al_equal(tail(q1), "malformed quote: improper argument list") else None)
        if (head(q1) is None)
        else None
    ), (tail(q1) if (head(q1) is None) else "malformed quote accepted"))
    g1 = xao_st_report("self-test-in-dir-guard", (
        al_bool((xao_self_test_dir_ok_p("/tmp") is None)) and
        (
            al_bool((xao_self_test_dir_ok_p("/nonexistent-xyz-dir") is None)) and
            al_bool((xao_self_test_dir_ok_p("") is None))
        )
    ), "world-writable, missing and empty dirs refused")
    r1 = xao_parse_program("(def f (x) (a . b))")
    r2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))")
    r3 = xao_parse_program("(def f (x) (a . 1.5))")
    p1 = ((al_bool((head(r3) is None)) if al_truthy(head(r2)) else None) if (head(r1) is None) else None)
    u1 = xao_st_report("dotted-code-clean-error", p1, (tail(r1) if (head(r1) is None) else "dotted code accepted"))
    return (
        (
            (
                (
                    (
                        (
                            (
                                (((u1 if al_truthy(g1) else None) if al_truthy(q3) else None) if al_truthy(e8) else None)
                                if al_truthy(e7)
                                else None
                            )
                            if al_truthy(e6)
                            else None
                        )
                        if al_truthy(e5)
                        else None
                    )
                    if al_truthy(e4)
                    else None
                )
                if al_truthy(e3)
                else None
            )
            if al_truthy(e2)
            else None
        )
        if al_truthy(e1)
        else None
    )

# Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
# print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
def xao_rc_snippets():
    return [
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ]

# Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
def xao_rc_same(a, b):
    return (al_equal(a, b) and al_equal(format_program(a), format_program(b)))

# Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
# !caps: !try
def xao_rc_check(txt):
    b = xa_try((lambda : parse_lisp(txt)))
    m = xao_parse_lisp(txt)
    if al_eq(al_at(b, 0), sym("ok")):
        if (head(m) is None):
            return "tool rejects input the compiler accepts"
        elif al_truthy(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m)))):
            return None
        elif (not al_truthy(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m))))):
            return "AST differs from the compiler's reader"
        else:
            return None
    elif al_truthy(head(m)):
        return "tool accepts input the compiler rejects"
    else:
        return None

# Run reader-parity checks across every snippet in the built-in edge-case corpus.
# !caps: !try
def xao_rc_check_all(items, i):
    if (items is None):
        return None
    else:
        e = xao_rc_check(head(items))
        if (e is None):
            return xao_rc_check_all(tail(items), al_wrap((i + 1)))
        else:
            return ("snippet " + str(i) + ": " + e)

# Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
# !caps: !fs-ro
def xao_rc_corpus_path():
    if (not (sys_stat("tests/reader_corpus.aln") is None)):
        return "tests/reader_corpus.aln"
    elif (not (sys_stat("../tests/reader_corpus.aln") is None)):
        return "../tests/reader_corpus.aln"
    else:
        return None

# Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
# !caps: (!io !fs-ro !try)
def xao_st_test_reader_parity(laws):
    e1 = xao_rc_check_all(xao_rc_snippets(), 0)
    cp = xao_rc_corpus_path()
    e2 = (None if (cp is None) else xao_rc_check(read_file(cp)))
    r1 = xao_st_check_text("bar-symbols-kept-in-print-back", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n", laws)
    r2 = xao_st_check_text("bar-symbols-and-floats-with-opt", "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))", "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n", laws)
    ok = (al_bool((e1 is None)) and al_bool((e2 is None)))
    if (cp is None):
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
    else:
        print((("[PASS] " if (e2 is None) else "[FAIL] ") + "reader-corpus " + cp + ("" if (e2 is None) else (": " + e2))))
    print((("[PASS] " if (e1 is None) else "[FAIL] ") + "reader-snippets" + ("" if (e1 is None) else (": " + e1))))
    return ((r2 if al_truthy(r1) else None) if al_truthy(ok) else None)

# Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
# !caps: (!io !fs !try)
def xao_st_test_r5_r4_soundness(laws, tmp_dir):
    mv_src = ("(def ret2 () (values 10 20))\n" + "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n" + "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n" + "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n" + "(def f-tail () (append nil (ret2)))\n" + "(def mv-vals () (append nil (values 1 2)))\n" + "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n")
    mv_exp = [
        [sym("def"), sym("ret2"), None, [sym("values"), 10, 20]],
        [
            sym("def"),
            sym("mv-append"),
            None,
            [
                sym("bind"),
                [sym("a"), sym("b")],
                [sym("append"), None, [sym("ret2")]],
                [sym("list"), sym("a"), sym("b")]
            ]
        ],
        [
            sym("def"),
            sym("mv-car-cons"),
            None,
            [
                sym("bind"),
                [sym("a"), sym("b")],
                [sym("car"), [sym("cons"), [sym("ret2")], 1]],
                [sym("list"), sym("a"), sym("b")]
            ]
        ],
        [
            sym("def"),
            sym("mv-cdr-cons"),
            None,
            [
                sym("bind"),
                [sym("a"), sym("b")],
                [sym("cdr"), [sym("cons"), 1, [sym("ret2")]]],
                [sym("list"), sym("a"), sym("b")]
            ]
        ],
        [sym("def"), sym("f-tail"), None, [sym("append"), None, [sym("ret2")]]],
        [sym("def"), sym("mv-vals"), None, [sym("append"), None, [sym("values"), 1, 2]]],
        [
            sym("def"),
            sym("sv-ok"),
            [sym("xs")],
            [sym("car"), [sym("cons"), [sym("append"), None, sym("xs")], 1]]
        ]
    ]
    r5_5 = xao_st_check_prog("r5-5-mv-truncation-safe", mv_src, mv_exp, laws)
    mac_src = ("(module mymac\n" + "  (export quote-it)\n" + "  (defmacro quote-it (e) (list 'quote e)))\n" + "(import mymac :as m)\n" + "(def f () (m/quote-it (fx+ 1 2)))\n" + "(def g () (mymac/quote-it (fx+ 1 2)))\n" + "(def h ((x i64)) -> i64 (fx+ x 0))\n")
    pmac = xao_parse_program(mac_src)
    r5_6_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, [
                    [
                        sym("module"),
                        sym("mymac"),
                        [sym("export"), sym("quote-it")],
                        [
                            sym("defmacro"),
                            sym("quote-it"),
                            [sym("e")],
                            [sym("list"), [sym("quote"), sym("quote")], sym("e")]
                        ]
                    ],
                    [sym("import"), sym("mymac"), sym(":as"), sym("m")],
                    [sym("def"), sym("f"), None, [sym("m/quote-it"), [sym("fx+"), 1, 2]]],
                    [sym("def"), sym("g"), None, [sym("mymac/quote-it"), [sym("fx+"), 1, 2]]],
                    [sym("def"), sym("h"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
                ])
        )(*(xao_optimize_program_guarded(tail(pmac), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(pmac))
        else None
    )
    r5_6 = xao_st_report("r5-6-inline-mod-macro-guard", r5_6_ok, (
        "inline module defmacro via m/quote-it and mymac/quote-it protected"
        if al_truthy(r5_6_ok)
        else "inline module macro call was rewritten"
    ))
    _w1 = write_file(
        xao_path_join(tmp_dir, "r5extmod.aln"),
        "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
    )
    _w2 = write_file(
        xao_path_join(tmp_dir, "r5midmod.aln"),
        "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
    )
    _w3 = write_file(xao_path_join(tmp_dir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n")
    _w4 = write_file(xao_path_join(tmp_dir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n")
    ext_src = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
    mid_src = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
    cyc_src = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
    pext = xao_parse_program(ext_src)
    pmid = xao_parse_program(mid_src)
    pcyc = xao_parse_program(cyc_src)
    r5_7_ok = (
        (
            (
                (
                    lambda of1, _sv1, _cr1:
                        (
                            lambda of2, _sv2, _cr2:
                                (
                                    lambda of3, _sv3, _cr3:
                                        (
                                            al_equal(of1, [
                                                [sym("import"), sym("r5extmod")],
                                                [
                                                    sym("def"),
                                                    sym("f"),
                                                    None,
                                                    [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0]]
                                                ]
                                            ]) and
                                            (
                                                al_equal(of2, [
                                                    [sym("import"), sym("r5midmod")],
                                                    [
                                                        sym("def"),
                                                        sym("g"),
                                                        None,
                                                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0]]
                                                    ]
                                                ]) and
                                                al_equal(of3, [
                                                    [sym("import"), sym("r5cyca")],
                                                    [
                                                        sym("def"),
                                                        sym("h"),
                                                        None,
                                                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0]]
                                                    ]
                                                ])
                                            )
                                        )
                                )(*(xao_optimize_program_guarded(tail(pcyc), laws, 4, 250, None, tmp_dir)))
                        )(*(xao_optimize_program_guarded(tail(pmid), laws, 4, 250, None, tmp_dir)))
                )(*(xao_optimize_program_guarded(tail(pext), laws, 4, 250, None, tmp_dir)))
                if al_truthy(head(pcyc))
                else None
            )
            if al_truthy(head(pmid))
            else None
        )
        if al_truthy(head(pext))
        else None
    )
    r5_7 = xao_st_report("r5-7-external-import-shadow", r5_7_ok, (
        "direct, transitive, and cyclic bare external import exports shadow builtin tables"
        if al_truthy(r5_7_ok)
        else "external import export failed to shadow char-code"
    ))
    c1 = ("(def main () !io (print (str '|a" + bytes_byte(1) + "%f64pinf|)) (print (str '|a" + bytes_byte(12) + "%f64~x|)) (print (str '|" + bytes_byte(31) + "%f64ninf|)))")
    pc1 = xao_parse_program(c1)
    r4_5_ok = (
        (
            lambda of, _sv, _cr:
                (
                    lambda out:
                        (
                            lambda re:
                                (
                                    (al_equal(tail(re), tail(pc1)) and al_bool((not al_truthy(xao_str_contains_p(out, "1e999")))))
                                    if al_truthy(head(re))
                                    else None
                                )
                        )(xao_parse_program(out))
                )(xao_format_out(of))
        )(*(xao_optimize_program_guarded(tail(pc1), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(pc1))
        else None
    )
    r4_5 = xao_st_report("r4-5-ctrl-byte-f64-symbol", r4_5_ok, (
        "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact"
        if al_truthy(r4_5_ok)
        else "control byte symbol was corrupted"
    ))
    t_bad = (
        al_bool((head(xao_parse_program("(def f () (->>))")) is None)) and
        (
            al_bool((head(xao_parse_program("(def f (x) (->> x (and t)))")) is None)) and
            (
                al_bool((head(xao_parse_program("(def f (x) (->> x nil))")) is None)) and
                (
                    al_bool((head(xao_parse_program("(def f (x) (->> x 1.5))")) is None)) and
                    (
                        al_bool((head(xao_parse_program("(def f (x) (->> x 42))")) is None)) and
                        (
                            al_bool((head(xao_parse_program("(def f (x) (->> x (nil 1)))")) is None)) and
                            (
                                al_bool((head(xao_parse_program("(def f () (|-\\>\\>|))")) is None)) and
                                (
                                    al_bool((head(xao_parse_program("(def f (x) (|-\\>\\>| x if))")) is None)) and
                                    (
                                        al_bool((head(xao_parse_program("(def f () `#(,(->>)))")) is None)) and
                                        (
                                            al_bool((head(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))")) is None)) and
                                            (
                                                al_bool((head(xao_parse_program("(def f () ``(a ,,(->>)))")) is None)) and
                                                al_bool((head(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))")) is None))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    t_good = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        head(xao_parse_program("(def f () ``#(,(->>)))"))
                                        if al_truthy(head(xao_parse_program("(def f () `#((->>)))")))
                                        else None
                                    )
                                    if al_truthy(head(xao_parse_program("(def f () ``(a ,(->>)))")))
                                    else None
                                )
                                if al_truthy(head(xao_parse_program("(def f () #((->>)))")))
                                else None
                            )
                            if al_truthy(head(xao_parse_program("(def f () '(->> x t))")))
                            else None
                        )
                        if al_truthy(head(xao_parse_program("(def f () '(->>))")))
                        else None
                    )
                    if al_truthy(head(xao_parse_program("(def g (t) (->> 1 (t 2)))")))
                    else None
                )
                if al_truthy(head(xao_parse_program("(def f (t) (->> 1 t))")))
                else None
            )
            if al_truthy(head(xao_parse_program("(def f (x) (->> x))")))
            else None
        )
        if al_truthy(head(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))")))
        else None
    )
    r4_13 = xao_st_report("r4-13-thread-shape-parity", (t_good if al_truthy(t_bad) else None), (
        "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)"
        if (al_truthy(t_bad) and al_truthy(t_good))
        else ("t-bad=" + ("ok" if al_truthy(t_bad) else "FAIL") + " t-good=" + ("ok" if al_truthy(t_good) else "FAIL"))
    ))
    return (
        (
            ((r4_13 if al_truthy(r4_5) else None) if al_truthy(r5_7) else None)
            if al_truthy(r5_6)
            else None
        )
        if al_truthy(r5_5)
        else None
    )

# Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
# !caps: (!io !fs !try)
def xao_st_test_w2c(laws, tmp_dir):
    type_src = ("(type IntVec (vec i64))\n" + "(type (PairOf a b) (pair a b))\n" + "(def use-type ((x i64)) -> i64 (fx+ x 0))\n" + "(module TM\n" + "  (type LocalPV (pvec i64))\n" + "  (type (Res ok err) (pair ok err))\n" + "  (def inner ((n i64)) -> i64 (fx* n 1)))\n")
    type_exp = [
        [sym("type"), sym("intvec"), [sym("vec"), sym("i64")]],
        [sym("type"), [sym("pairof"), sym("a"), sym("b")], [sym("pair"), sym("a"), sym("b")]],
        [sym("def"), sym("use-type"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [
            sym("module"),
            sym("tm"),
            [sym("type"), sym("localpv"), [sym("pvec"), sym("i64")]],
            [sym("type"), [sym("res"), sym("ok"), sym("err")], [sym("pair"), sym("ok"), sym("err")]],
            [sym("def"), sym("inner"), [[sym("n"), sym("i64")]], sym("->"), sym("i64"), sym("n")]
        ]
    ]
    pt = xao_parse_program(type_src)
    t_type_ok = (
        (
            al_bool((not (head(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n")) is None)))
            if al_truthy((
                lambda of, _sv, _cr:
                    al_equal(of, type_exp)
            )(*(xao_optimize_program_guarded(tail(pt), laws, 4, 250, None, tmp_dir))))
            else None
        )
        if al_truthy(head(pt))
        else None
    )
    r1 = xao_st_report("w2c-type-decls-passthrough", t_type_ok, (
        "top-level and module (type ...) passed through without strict-mode fallback"
        if al_truthy(t_type_ok)
        else "type decl passthrough or strict-mode check failed"
    ))
    gen_src = ("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n" + "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n" + "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n" + "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n" + "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n" + "(module GM\n" + "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n")
    gen_exp = [
        [
            sym("def"),
            [sym("swap"), sym("a"), sym("b")],
            [[sym("x"), sym("a")], [sym("y"), sym("b")]],
            sym("->"),
            [sym("pair"), sym("b"), sym("a")],
            [sym("cons"), sym("y"), [sym("if"), True, sym("x"), sym("y")]]
        ],
        [
            sym("def-"),
            [sym("id"), sym("a")],
            [[sym("x"), sym("a")]],
            sym("->"),
            [sym("a"), [sym("not"), [sym("null"), sym("result")]]],
            sym("x")
        ],
        [
            sym("def"),
            [sym("keep-big"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("a"),
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            [sym("opt-i64"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        [
            sym("defun-local"),
            [sym("loc-id"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        [
            sym("module"),
            sym("gm"),
            [
                sym("def"),
                [sym("m-opt"), sym("a")],
                [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
                sym("->"),
                sym("i64"),
                sym("n")
            ]
        ]
    ]
    pg = xao_parse_program(gen_src)
    gen_opt_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, gen_exp)
        )(*(xao_optimize_program_guarded(tail(pg), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(pg))
        else None
    )
    gen_sh_src = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n"
    gen_sh_ok = xao_st_check_prog("w2c-gen-fn-shadow", gen_sh_src, [
        [sym("def"), [sym("car"), sym("a")], [[sym("x"), sym("a")]], sym("->"), sym("a"), sym("x")],
        [sym("def"), sym("f"), [sym("x")], [sym("car"), [sym("cons"), sym("x"), 1]]]
    ], laws)
    gen_imp_forms = tail(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"))
    gen_imp_map = xao_find_impure_defuns(gen_imp_forms)
    gen_imp_ok = (al_bool((sym("imp") in gen_imp_map)) and al_bool((not (sym("ok") in gen_imp_map))))
    gen_mac_src = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n"
    gen_mac_p = xao_parse_program(gen_mac_src)
    gen_mac_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, [
                    [sym("defmacro"), sym("mym"), [sym("x")], sym("x")],
                    [
                        sym("def"),
                        [sym("use-m"), sym("a")],
                        [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
                        sym("->"),
                        sym("i64"),
                        [sym("mym"), [sym("fx+"), sym("n"), 0]]
                    ]
                ])
        )(*(xao_optimize_program_guarded(tail(gen_mac_p), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(gen_mac_p))
        else None
    )
    gen_cert_p = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))")
    gen_cert_ok = (
        (
            lambda of, _sv, cr:
                (
                    xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_id_lean_sound")
                    if al_equal(of, [
                        [
                            sym("def"),
                            [sym("id-lean"), sym("a")],
                            [[sym("x"), sym("i64")], [sym("y"), sym("a")]],
                            sym("->"),
                            sym("i64"),
                            sym("x")
                        ]
                    ])
                    else None
                )
        )(*(xao_optimize_program_cert_ex(tail(gen_cert_p), laws, 4, 250, True)))
        if al_truthy(head(gen_cert_p))
        else None
    )
    gen_bad_p = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n")
    gen_bad_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, [
                    [sym("def"), [sym("bad")], [sym("x")], [sym("+"), sym("x"), 0]],
                    [sym("def"), [sym("bad2"), 1], [sym("x")], [sym("+"), sym("x"), 0]]
                ])
        )(*(xao_optimize_program_guarded(tail(gen_bad_p), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(gen_bad_p))
        else None
    )
    gen_thr_ok = (
        al_bool((head(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)")) is None)) and
        al_bool((not (head(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)")) is None)))
    )
    r2 = xao_st_report("w2c-gen-fn-headers", (
        (
            (
                (
                    ((gen_thr_ok if al_truthy(gen_bad_ok) else None) if al_truthy(gen_cert_ok) else None)
                    if al_truthy(gen_mac_ok)
                    else None
                )
                if al_truthy(gen_imp_ok)
                else None
            )
            if al_truthy(gen_sh_ok)
            else None
        )
        if al_truthy(gen_opt_ok)
        else None
    ), "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked")
    tp_a = map_put({}, "a", True)
    ctors_ok = (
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
                                                                                                                                                                                                    al_bool((head(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)")) is None)) and
                                                                                                                                                                                                    al_bool((not (head(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")) is None)))
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(xao_user_struct_ret_p([sym("struct"), sym("foo")]))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xao_user_struct_ret_p([sym("option"), sym("i64")]))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xao_user_struct_ret_p_with(sym("a"), tp_a))
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if (xao_user_struct_ret_p([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) is None)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if (xao_user_struct_ret_p([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0]]) is None)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if (xao_user_struct_ret_p([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0]]) is None)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if (xao_user_struct_ret_p([sym("!vec"), [sym("list"), sym("i64")]]) is None)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if (xao_user_struct_ret_p([sym("pvec"), [sym("vec"), sym("i64")]]) is None)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if (xao_user_struct_ret_p([sym("fn"), [sym("i64")], sym("i64")]) is None)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if (xao_user_struct_ret_p([sym("!map"), sym("str"), sym("i64")]) is None)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if (xao_user_struct_ret_p([sym("!vec"), sym("i64")]) is None)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if (xao_user_struct_ret_p([sym("pvec"), sym("i64")]) is None)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if (xao_type_expr_p_with(sym("!"), None, True) is None)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if (xao_type_expr_loop([cons([sym("!vec"), sym("i64")], True)], None, True) is None)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_equal(xao_split_ret_refinement_with([sym("mybox"), [sym("!vec"), sym("i64")]], None), cons(sym("mybox"), [sym("!vec"), sym("i64")]))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_equal(xao_split_ret_refinement_with([sym("option"), [sym(">"), sym("result"), 0]], None), cons(sym("option"), [sym(">"), sym("result"), 0]))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_equal(xao_split_ret_refinement_with([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], None), cons([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], None))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_equal(xao_split_ret_refinement_with([sym("option"), [sym("box"), sym("i64")]], None), cons([sym("option"), [sym("box"), sym("i64")]], None))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_equal(xao_split_ret_base_type_with([sym("a"), [sym(">"), sym("result"), 0]], tp_a), sym("a"))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_equal(xao_split_ret_base_type([sym("!vec"), [sym(">"), [sym("vec-len"), sym("result")], 0]]), sym("!vec"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(xao_split_ret_base_type([sym("pvec"), [sym(">"), [sym("pvec-len"), sym("result")], 0]]), sym("pvec"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_equal(xao_split_ret_base_type([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]), [sym("fn"), [sym("i64")], sym("i64")])
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(xao_split_ret_base_type([[sym("!map"), sym("str"), sym("i64")], [sym(">"), [sym("map-len"), sym("result")], 0]]), [sym("!map"), sym("str"), sym("i64")])
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_equal(xao_split_ret_base_type([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0]]), [sym("pvec"), sym("i64")])
                                                                                                    else None
                                                                                                )
                                                                                                if al_equal(xao_split_ret_base_type([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0]]), [sym("!vec"), sym("i64")])
                                                                                                else None
                                                                                            )
                                                                                            if al_equal(xao_split_ret_base_type([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]), [sym("!map"), sym("str"), [sym("pvec"), sym("i64")]])
                                                                                            else None
                                                                                        )
                                                                                        if al_equal(xao_split_ret_base_type([sym("!vec"), [sym("list"), sym("i64")]]), [sym("!vec"), [sym("list"), sym("i64")]])
                                                                                        else None
                                                                                    )
                                                                                    if al_equal(xao_split_ret_base_type([sym("pvec"), [sym("vec"), sym("i64")]]), [sym("pvec"), [sym("vec"), sym("i64")]])
                                                                                    else None
                                                                                )
                                                                                if (xao_type_expr_p_with([sym("!vec"), sym("i64"), sym("str")], None, None) is None)
                                                                                else None
                                                                            )
                                                                            if (xao_type_expr_p_with([sym("vec"), [sym("!vec"), sym("i64")]], None, None) is None)
                                                                            else None
                                                                        )
                                                                        if al_truthy(xao_type_expr_p_with([sym("fn"), [[sym("pvec"), sym("a")], sym("i64")], [sym("pair"), sym("a"), sym("bool")]], tp_a, None))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xao_type_expr_p_with([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]], None, None))
                                                                    else None
                                                                )
                                                                if al_truthy(xao_type_expr_p_with([sym("!vec"), [sym("list"), sym("i64")]], None, None))
                                                                else None
                                                            )
                                                            if al_truthy(xao_type_expr_p_with([sym("pvec"), [sym("vec"), sym("i64")]], None, None))
                                                            else None
                                                        )
                                                        if al_truthy(xao_type_expr_p_with([sym("!map"), sym("str"), sym("i64")], None, None))
                                                        else None
                                                    )
                                                    if al_truthy(xao_type_expr_p_with([sym("!vec"), sym("i64")], None, None))
                                                    else None
                                                )
                                                if al_truthy(xao_type_expr_p_with([sym("pvec"), sym("i64")], None, None))
                                                else None
                                            )
                                            if al_truthy(xao_known_field_type_p([sym("fn"), [sym("i64")], sym("i64")]))
                                            else None
                                        )
                                        if al_truthy(xao_known_field_type_p([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]))
                                        else None
                                    )
                                    if al_truthy(xao_known_field_type_p([sym("pvec"), [sym("vec"), sym("i64")]]))
                                    else None
                                )
                                if al_truthy(xao_known_field_type_p([sym("!vec"), sym("i64")]))
                                else None
                            )
                            if al_truthy(xao_known_field_type_p(sym("fn")))
                            else None
                        )
                        if al_truthy(xao_known_field_type_p(sym("pvec")))
                        else None
                    )
                    if al_truthy(xao_builtin_type_ctor_p("fn"))
                    else None
                )
                if al_truthy(xao_builtin_type_ctor_p("!map"))
                else None
            )
            if al_truthy(xao_builtin_type_ctor_p("!vec"))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("pvec"))
        else None
    )
    cont_src = ("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n" + "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n" + "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n" + "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n" + "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n" + "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n")
    cont_exp = [
        [
            sym("def"),
            sym("c1"),
            [[sym("v"), [sym("!vec"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0]],
            [sym("vec-set"), sym("v"), 0, sym("n")]
        ],
        [
            sym("def"),
            sym("c2"),
            [[sym("pv"), [sym("pvec"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0]],
            [sym("pvec-push"), sym("pv"), sym("n")]
        ],
        [
            sym("def"),
            sym("c3"),
            [[sym("m"), [sym("!map"), sym("str"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("!map"), sym("str"), sym("i64")],
            [sym("map-put"), sym("m"), "k", sym("n")]
        ],
        [
            sym("def"),
            sym("c4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
            [sym("lambda"), [[sym("y"), sym("i64")]], [sym("+"), sym("y"), sym("n")]]
        ],
        [
            sym("def"),
            sym("c5"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("pvec"), [sym("vec"), sym("i64")]],
            [sym("pvec-push"), [sym("pvec-empty")], [sym("vec"), sym("n")]]
        ],
        [
            sym("def"),
            sym("c6"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("!vec"), [sym("list"), sym("i64")]],
            [sym("vec"), [sym("list"), sym("n")]]
        ]
    ]
    cont_prog_ok = xao_st_check_prog("w2c-containers-prog", cont_src, cont_exp, laws)
    r3 = xao_st_report("w2c-param-unique-containers", (cont_prog_ok if al_truthy(ctors_ok) else None), "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled")
    helpers_pure_ok = (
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
                                                        al_bool((xao_total_expr_p([sym("map-get-or"), sym("m"), sym("k"), 0], {}, {}) is None)) and
                                                        (
                                                            al_bool((xao_total_expr_p([sym("get-or"), sym("m"), sym("k"), 0], {}, {}) is None)) and
                                                            (
                                                                al_bool((xao_total_expr_p([sym("vec-get-or"), sym("v"), 0, 0], {}, {}) is None)) and
                                                                (
                                                                    al_bool((xao_total_expr_p([sym("pvec-get-or"), sym("pv"), 0, 0], {}, {}) is None)) and
                                                                    (
                                                                        al_bool((xao_total_expr_p([sym("list-head-or"), sym("xs"), 0], {}, {}) is None)) and
                                                                        al_bool((xao_total_expr_p([sym("try-parse-lisp"), sym("s")], {}, {}) is None))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                    if al_truthy(xao_pure_expr_p([sym("try-parse-lisp"), sym("s")]))
                                                    else None
                                                )
                                                if al_truthy(xao_pure_expr_p([sym("list-head-or"), sym("xs"), 0]))
                                                else None
                                            )
                                            if al_truthy(xao_pure_expr_p([sym("pvec-get-or"), sym("pv"), 0, 0]))
                                            else None
                                        )
                                        if al_truthy(xao_pure_expr_p([sym("vec-get-or"), sym("v"), 0, 0]))
                                        else None
                                    )
                                    if al_truthy(xao_pure_expr_p([sym("get-or"), sym("m"), sym("k"), 0]))
                                    else None
                                )
                                if al_truthy(xao_pure_expr_p([sym("map-get-or"), sym("m"), sym("k"), 0]))
                                else None
                            )
                            if al_truthy(xao_pure_op_p(sym("try-parse-lisp")))
                            else None
                        )
                        if al_truthy(xao_pure_op_p(sym("list-head-or")))
                        else None
                    )
                    if al_truthy(xao_pure_op_p(sym("pvec-get-or")))
                    else None
                )
                if al_truthy(xao_pure_op_p(sym("vec-get-or")))
                else None
            )
            if al_truthy(xao_pure_op_p(sym("get-or")))
            else None
        )
        if al_truthy(xao_pure_op_p(sym("map-get-or")))
        else None
    )
    helpers_sound_ok = (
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
                                                            xao_st_check_prog("w2c-shadow-map-get-or", "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))", [
                                                                [
                                                                    sym("def"),
                                                                    sym("map-get-or"),
                                                                    [sym("m"), sym("k"), sym("d")],
                                                                    sym("!io"),
                                                                    [sym("print"), sym("k")],
                                                                    sym("d")
                                                                ],
                                                                [
                                                                    sym("def"),
                                                                    sym("f"),
                                                                    [sym("c"), sym("m"), sym("k")],
                                                                    [
                                                                        sym("if"),
                                                                        sym("c"),
                                                                        [sym("map-get-or"), sym("m"), sym("k"), 0],
                                                                        [sym("map-get-or"), sym("m"), sym("k"), 0]
                                                                    ]
                                                                ]
                                                            ], laws)
                                                            if al_truthy(xao_st_kept("w2c-map-get-or-impure-arg", [
                                                                sym("if"),
                                                                sym("c"),
                                                                [sym("map-get-or"), [sym("print"), 1], sym("k"), 0],
                                                                [sym("map-get-or"), [sym("print"), 1], sym("k"), 0]
                                                            ], laws))
                                                            else None
                                                        )
                                                        if al_truthy(xao_st_check_opt("w2c-try-parse-lisp-ifsame", [
                                                            sym("let"),
                                                            [[sym("c"), 1]],
                                                            [sym("if"), sym("c"), [sym("try-parse-lisp"), sym("s")], [sym("try-parse-lisp"), sym("s")]]
                                                        ], [sym("let"), [[sym("c"), 1]], [sym("try-parse-lisp"), sym("s")]], laws))
                                                        else None
                                                    )
                                                    if al_truthy(xao_st_check_opt("w2c-list-head-or-ifsame", [
                                                        sym("let"),
                                                        [[sym("c"), 1]],
                                                        [sym("if"), sym("c"), [sym("list-head-or"), sym("xs"), 0], [sym("list-head-or"), sym("xs"), 0]]
                                                    ], [sym("let"), [[sym("c"), 1]], [sym("list-head-or"), sym("xs"), 0]], laws))
                                                    else None
                                                )
                                                if al_truthy(xao_st_check_opt("w2c-pvec-get-or-ifsame", [
                                                    sym("let"),
                                                    [[sym("c"), 1]],
                                                    [
                                                        sym("if"),
                                                        sym("c"),
                                                        [sym("pvec-get-or"), sym("pv"), sym("i"), 0],
                                                        [sym("pvec-get-or"), sym("pv"), sym("i"), 0]
                                                    ]
                                                ], [sym("let"), [[sym("c"), 1]], [sym("pvec-get-or"), sym("pv"), sym("i"), 0]], laws))
                                                else None
                                            )
                                            if al_truthy(xao_st_check_opt("w2c-vec-get-or-ifsame", [
                                                sym("let"),
                                                [[sym("c"), 1]],
                                                [
                                                    sym("if"),
                                                    sym("c"),
                                                    [sym("vec-get-or"), sym("v"), sym("i"), 0],
                                                    [sym("vec-get-or"), sym("v"), sym("i"), 0]
                                                ]
                                            ], [sym("let"), [[sym("c"), 1]], [sym("vec-get-or"), sym("v"), sym("i"), 0]], laws))
                                            else None
                                        )
                                        if al_truthy(xao_st_check_opt("w2c-get-or-ifsame", [
                                            sym("let"),
                                            [[sym("c"), 1]],
                                            [
                                                sym("if"),
                                                sym("c"),
                                                [sym("get-or"), sym("m"), sym("k"), 0],
                                                [sym("get-or"), sym("m"), sym("k"), 0]
                                            ]
                                        ], [sym("let"), [[sym("c"), 1]], [sym("get-or"), sym("m"), sym("k"), 0]], laws))
                                        else None
                                    )
                                    if al_truthy(xao_st_check_opt("w2c-map-get-or-ifsame", [
                                        sym("let"),
                                        [[sym("c"), 1]],
                                        [
                                            sym("if"),
                                            sym("c"),
                                            [sym("map-get-or"), sym("m"), sym("k"), 0],
                                            [sym("map-get-or"), sym("m"), sym("k"), 0]
                                        ]
                                    ], [sym("let"), [[sym("c"), 1]], [sym("map-get-or"), sym("m"), sym("k"), 0]], laws))
                                    else None
                                )
                                if al_truthy(xao_st_kept("w2c-try-parse-lisp-carcons-kept", [sym("car"), [sym("cons"), 1, [sym("try-parse-lisp"), sym("s")]]], laws))
                                else None
                            )
                            if al_truthy(xao_st_kept("w2c-try-parse-lisp-cond-kept", [sym("if"), [sym("try-parse-lisp"), sym("s")], 1, 1], laws))
                            else None
                        )
                        if al_truthy(xao_st_kept("w2c-list-head-or-cond-kept", [sym("if"), [sym("list-head-or"), sym("xs"), 0], 1, 1], laws))
                        else None
                    )
                    if al_truthy(xao_st_kept("w2c-pvec-get-or-mul0-kept", [sym("*"), [sym("pvec-get-or"), sym("pv"), 0, 0], 0], laws))
                    else None
                )
                if al_truthy(xao_st_kept("w2c-vec-get-or-cdrcons-kept", [sym("cdr"), [sym("cons"), [sym("vec-get-or"), sym("v"), 0, 0], 1]], laws))
                else None
            )
            if al_truthy(xao_st_kept("w2c-get-or-carcons-kept", [sym("car"), [sym("cons"), 1, [sym("get-or"), sym("m"), sym("k"), 0]]], laws))
            else None
        )
        if al_truthy(xao_st_kept("w2c-map-get-or-cond-kept", [sym("if"), [sym("map-get-or"), sym("m"), sym("k"), 0], 1, 1], laws))
        else None
    )
    helpers_imp_forms = tail(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"))
    helpers_imp_map = xao_find_impure_defuns(helpers_imp_forms)
    helpers_imp_ok = (
        al_bool((not (sym("lk") in helpers_imp_map))) and
        al_bool((not (sym("tp") in helpers_imp_map)))
    )
    drop_lres = xao_parse_law_forms([
        [
            sym("law"),
            sym("drop-snd"),
            [sym("x"), sym("y")],
            [sym("keep-first"), sym("x"), sym("y")],
            sym("x")
        ]
    ])
    drop_laws = (xao_append_fast(laws, tail(drop_lres)) if al_truthy(head(drop_lres)) else laws)
    m1_add_p = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))")
    m1_add_ok = (
        (
            lambda of, sv, _cr:
                (
                    al_equal(of, [[sym("def"), sym("f"), [[sym("a"), sym("i64")], [sym("x"), sym("any")]], sym("x")]]) and
                    (
                        al_bool(al_num_eq(al_at(sv, 1), 1)) and
                        (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool(al_num_eq(al_at(sv, 5), 1)))
                    )
                )
        )(*(xao_optimize_program_guarded(tail(m1_add_p), drop_laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(m1_add_p))
        else None
    )
    m1_custom_ok = (
        (
            (
                (
                    xao_st_report("w2c-m1-custom-drop-total-add-ok", m1_add_ok, "custom dropping law drops provably total (+ a 1) on i64 param")
                    if al_truthy(xao_st_check_opt("w2c-m1-custom-drop-lit-ok", [sym("let"), [[sym("x"), 1]], [sym("keep-first"), sym("x"), 42]], [sym("let"), [[sym("x"), 1]], sym("x")], drop_laws))
                    else None
                )
                if al_truthy(xao_st_kept("w2c-m1-custom-drop-try-parse-kept", [sym("keep-first"), sym("x"), [sym("try-parse-lisp"), sym("s")]], drop_laws))
                else None
            )
            if al_truthy(xao_st_kept("w2c-m1-custom-drop-map-get-or-kept", [sym("keep-first"), sym("x"), [sym("map-get-or"), sym("m"), "k", 0]], drop_laws))
            else None
        )
        if al_truthy(head(drop_lres))
        else None
    )
    r4 = xao_st_report("w2c-pure-stdlib-helpers", (
        ((m1_custom_ok if al_truthy(helpers_imp_ok) else None) if al_truthy(helpers_sound_ok) else None)
        if al_truthy(helpers_pure_ok)
        else None
    ), "6 pure stdlib helpers pure/non-total classification and soundness guards verified")
    return (((r4 if al_truthy(r3) else None) if al_truthy(r2) else None) if al_truthy(r1) else None)

# Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
# !caps: (!io !fs !try)
def xao_st_test_n07_import_soundness(laws, tmp_dir):
    rel_root = xao_path_join(tmp_dir, "n07rel")
    rel_sub = xao_path_join(rel_root, "sub")
    lib1 = xao_path_join(tmp_dir, "n07lib1")
    lib1_sub = xao_path_join(lib1, "sub")
    lib2 = xao_path_join(tmp_dir, "n07lib2")
    lib2_sub = xao_path_join(lib2, "sub")
    empty_dir = xao_path_join(tmp_dir, "n07empty")
    _m1 = sys_mkdir(rel_root)
    _m2 = sys_mkdir(rel_sub)
    _m3 = sys_mkdir(lib1)
    _m4 = sys_mkdir(lib1_sub)
    _m5 = sys_mkdir(lib2)
    _m6 = sys_mkdir(lib2_sub)
    _m7 = sys_mkdir(empty_dir)
    evil_src = ("(module sub.evil\n" + "  (export fx+ fx-)\n" + "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" + "  (def fx- (a b) 777))\n")
    sneaky_src = ("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" + "(module sub.sneaky\n" + "  (export foo)\n" + "  (def foo () 42))\n")
    badmid_src = ("(module sub.badmid\n" + "  (import sub.doesnotexist)\n" + "  (export ok)\n" + "  (def ok () 1))\n")
    _w1 = write_file(xao_path_join(rel_sub, "evil.aln"), evil_src)
    _w2 = write_file(xao_path_join(rel_sub, "sneaky.aln"), sneaky_src)
    _w3 = write_file(xao_path_join(rel_sub, "badmid.aln"), badmid_src)
    _w4 = write_file(xao_path_join(lib1_sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n")
    _w5 = write_file(xao_path_join(lib2_sub, "evil.aln"), evil_src)
    body_src = ("(def f ((x i64)) -> i64 (fx+ x 0))\n" + "(def g () -> i64 (fx+ 10 3))\n" + "(def h () -> i64 (fx- 5 5))\n" + "(def k ((y i64)) -> i64 (fx* y 1))\n")
    p_bare = xao_parse_program(("(import nonexistent)\n" + body_src))
    p_dot = xao_parse_program(("(import sub.nonexistent)\n" + body_src))
    p_trav = xao_parse_program(("(import |../evil|)\n" + body_src))
    p_badopt = xao_parse_program(("(import sub.evil :hiding (+))\n" + body_src))
    p_trans = xao_parse_program(("(import sub.badmid)\n" + body_src))
    unres_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            lambda of5, sv5, cr5:
                                                (
                                                    al_equal(of5, tail(p_trans)) and
                                                    (al_bool(al_num_eq(al_at(sv5, 1), 0)) and al_bool((cr5 is None)))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_trans), laws, 4, 250, True, rel_root, None)))
                                        if al_truthy((
                                            lambda of4, sv4, cr4:
                                                (
                                                    al_equal(of4, tail(p_badopt)) and
                                                    (al_bool(al_num_eq(al_at(sv4, 1), 0)) and al_bool((cr4 is None)))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_badopt), laws, 4, 250, True, rel_root, None))))
                                        else None
                                    )
                                    if al_truthy((
                                        lambda of3, sv3, cr3:
                                            (
                                                al_equal(of3, tail(p_trav)) and
                                                (al_bool(al_num_eq(al_at(sv3, 1), 0)) and al_bool((cr3 is None)))
                                            )
                                    )(*(xao_optimize_program_guarded_ex(tail(p_trav), laws, 4, 250, True, rel_root, None))))
                                    else None
                                )
                                if al_truthy((
                                    lambda of2, sv2, cr2:
                                        (
                                            al_equal(of2, tail(p_dot)) and
                                            (
                                                al_bool(al_num_eq(al_at(sv2, 1), 0)) and
                                                (al_bool(al_num_eq(al_at(sv2, 2), 0)) and al_bool((cr2 is None)))
                                            )
                                        )
                                )(*(xao_optimize_program_guarded_ex(tail(p_dot), laws, 4, 250, True, empty_dir, None))))
                                else None
                            )
                            if al_truthy((
                                lambda of1, sv1, cr1:
                                    (
                                        lambda lean1:
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_f_sound")))) and
                                                                        (
                                                                            al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_g_sound")))) and
                                                                            (
                                                                                al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_h_sound")))) and
                                                                                al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_k_sound"))))
                                                                            )
                                                                        )
                                                                    )
                                                                    if al_truthy(xao_str_contains_p(lean1, "def usedLaws : List String :=\n  []"))
                                                                    else None
                                                                )
                                                                if (cr1 is None)
                                                                else None
                                                            )
                                                            if al_num_eq(al_at(sv1, 2), 0)
                                                            else None
                                                        )
                                                        if al_num_eq(al_at(sv1, 1), 0)
                                                        else None
                                                    )
                                                    if al_num_eq(al_at(sv1, 0), 4)
                                                    else None
                                                )
                                                if al_equal(of1, tail(p_bare))
                                                else None
                                            )
                                    )(xao_emit_lean_proof_text(cr1, laws))
                            )(*(xao_optimize_program_guarded_ex(tail(p_bare), laws, 4, 250, True, empty_dir, None))))
                            else None
                        )
                        if al_truthy(head(p_trans))
                        else None
                    )
                    if al_truthy(head(p_badopt))
                    else None
                )
                if al_truthy(head(p_trav))
                else None
            )
            if al_truthy(head(p_dot))
            else None
        )
        if al_truthy(head(p_bare))
        else None
    )
    r1 = xao_st_report("n07-unresolved-imports-fail-closed", unres_ok, "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0")
    p_evil = xao_parse_program(("(import sub.evil)\n" + body_src))
    exp_evil = [
        [sym("import"), sym("sub.evil")],
        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0]],
        [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("fx+"), 10, 3]],
        [sym("def"), sym("h"), None, sym("->"), sym("i64"), [sym("fx-"), 5, 5]],
        [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ]
    res_rel_ok = (
        (
            lambda of, sv, cr:
                (
                    lambda lean_txt:
                        (
                            (
                                (
                                    (
                                        (
                                            al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_f_sound")))) and
                                            (
                                                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_g_sound")))) and
                                                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_h_sound"))))
                                            )
                                        )
                                        if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_k_sound"))
                                        else None
                                    )
                                    if al_num_eq(al_at(sv, 2), 1)
                                    else None
                                )
                                if al_num_eq(al_at(sv, 1), 1)
                                else None
                            )
                            if al_equal(of, exp_evil)
                            else None
                        )
                )(xao_emit_lean_proof_text(cr, laws))
        )(*(xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, True, rel_root, None)))
        if al_truthy(head(p_evil))
        else None
    )
    res_libdir_ok = (
        (
            (
                lambda of1, sv1, cr1:
                    (
                        al_equal(of1, exp_evil) and
                        (
                            al_bool(al_num_eq(al_at(sv1, 1), 1)) and
                            (al_bool(al_num_eq(al_at(sv1, 2), 1)) and al_bool((not (cr1 is None))))
                        )
                    )
            )(*(xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, True, empty_dir, [lib1, lib2])))
            if al_truthy((
                lambda of0, sv0, cr0:
                    (
                        al_equal(of0, tail(p_evil)) and
                        (
                            al_bool(al_num_eq(al_at(sv0, 1), 0)) and
                            (al_bool(al_num_eq(al_at(sv0, 2), 0)) and al_bool((cr0 is None)))
                        )
                    )
            )(*(xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, True, empty_dir, None))))
            else None
        )
        if al_truthy(head(p_evil))
        else None
    )
    r2 = xao_st_report("n07-dotted-import-rel-and-libdir", (res_libdir_ok if al_truthy(res_rel_ok) else None), "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)")
    p_as_miss = xao_parse_program(("(import sub.missing :as m)\n" + body_src))
    p_as_res = xao_parse_program(("(import sub.evil :as e)\n" + "(def f ((x i64)) -> i64 (fx+ x 0))\n" + "(def g () -> i64 (e/fx+ 10 3))\n" + "(def h () -> i64 (fx- 5 5))\n"))
    p_as_sneak = xao_parse_program(("(import sub.sneaky :as s)\n" + "(def g () -> i64 (fx+ 10 3))\n" + "(def k ((y i64)) -> i64 (fx* y 1))\n"))
    p_only_plus = xao_parse_program(("(import sub.evil :only (fx+))\n" + body_src))
    p_only_empty = xao_parse_program(("(import sub.evil :only ())\n" + body_src))
    as_only_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            lambda ofe, sve, _cre:
                                                (
                                                    al_equal(ofe, [
                                                        [sym("import"), sym("sub.evil"), sym(":only"), None],
                                                        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                                        [sym("def"), sym("g"), None, sym("->"), sym("i64"), 13],
                                                        [sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                        [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                    ]) and
                                                    al_bool(al_num_eq(al_at(sve, 1), 4))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_only_empty), laws, 4, 250, None, rel_root, None)))
                                        if al_truthy((
                                            lambda ofo, svo, _cro:
                                                (
                                                    al_equal(ofo, [
                                                        [sym("import"), sym("sub.evil"), sym(":only"), [sym("fx+")]],
                                                        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0]],
                                                        [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("fx+"), 10, 3]],
                                                        [sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                        [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                    ]) and
                                                    al_bool(al_num_eq(al_at(svo, 1), 2))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_only_plus), laws, 4, 250, None, rel_root, None))))
                                        else None
                                    )
                                    if al_truthy((
                                        lambda ofs, svs, _crs:
                                            (
                                                al_equal(ofs, [
                                                    [sym("import"), sym("sub.sneaky"), sym(":as"), sym("s")],
                                                    [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("fx+"), 10, 3]],
                                                    [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                ]) and
                                                al_bool(al_num_eq(al_at(svs, 1), 1))
                                            )
                                    )(*(xao_optimize_program_guarded_ex(tail(p_as_sneak), laws, 4, 250, None, rel_root, None))))
                                    else None
                                )
                                if al_truthy((
                                    lambda ofr, svr, _crr:
                                        (
                                            al_equal(ofr, [
                                                [sym("import"), sym("sub.evil"), sym(":as"), sym("e")],
                                                [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                                [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("e/fx+"), 10, 3]],
                                                [sym("def"), sym("h"), None, sym("->"), sym("i64"), 0]
                                            ]) and
                                            al_bool(al_num_eq(al_at(svr, 1), 2))
                                        )
                                )(*(xao_optimize_program_guarded_ex(tail(p_as_res), laws, 4, 250, None, rel_root, None))))
                                else None
                            )
                            if al_truthy((
                                lambda ofm, svm, crm:
                                    (
                                        al_equal(ofm, tail(p_as_miss)) and
                                        (
                                            al_bool(al_num_eq(al_at(svm, 1), 0)) and
                                            (al_bool(al_num_eq(al_at(svm, 2), 0)) and al_bool((crm is None)))
                                        )
                                    )
                            )(*(xao_optimize_program_guarded_ex(tail(p_as_miss), laws, 4, 250, True, empty_dir, None))))
                            else None
                        )
                        if al_truthy(head(p_only_empty))
                        else None
                    )
                    if al_truthy(head(p_only_plus))
                    else None
                )
                if al_truthy(head(p_as_sneak))
                else None
            )
            if al_truthy(head(p_as_res))
            else None
        )
        if al_truthy(head(p_as_miss))
        else None
    )
    r3 = xao_st_report("n07-import-as-and-only-semantics", as_only_ok, "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics")
    cli_res = xao_parse_args_loop(["--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"], xao_default_opts())
    cli_miss = xao_parse_args_loop(["--lib-dir"], xao_default_opts())
    cli_ok = (
        (
            al_equal(reverse(tail(cli_res).get("lib-dirs")), [lib1, lib2]) and
            (
                al_bool((xao_validate_lib_dirs([lib1, lib2]) is None)) and
                (
                    al_bool((not (xao_validate_lib_dirs([xao_path_join(tmp_dir, "no-such-dir")]) is None))) and
                    al_bool((head(cli_miss) is None))
                )
            )
        )
        if al_truthy(head(cli_res))
        else None
    )
    r4 = xao_st_report("n07-cli-lib-dir-flag", cli_ok, "repeatable --lib-dir preserves order and validates existing directories")
    return (((r4 if al_truthy(r3) else None) if al_truthy(r2) else None) if al_truthy(r1) else None)

# Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
# !caps: (!io !fs !try)
def xao_st_test_t7(laws, tmp_dir):
    tp_a = map_put({}, "a", True)
    ep_e = map_put({}, "!e", True)
    val_types_ok = (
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
                                                al_bool((xao_valid_typed_binders_p([[sym("a"), sym("!vec")], sym("b")]) is None)) and
                                                (
                                                    al_bool((xao_valid_typed_binders_p([[sym("a"), [sym("!vec"), sym("i64")]], sym("b")]) is None)) and
                                                    (
                                                        al_bool((xao_valid_typed_binders_p([[sym("a"), sym("!map")]]) is None)) and
                                                        (
                                                            al_bool((xao_valid_typed_binders_p([[sym("a"), [sym("!map"), sym("str"), sym("i64")]]]) is None)) and
                                                            (
                                                                al_bool((xao_valid_typed_binders_p([[sym("a"), sym("!i64-vec")]]) is None)) and
                                                                (
                                                                    al_bool((xao_valid_typed_binders_p([[sym("a"), [sym("?"), sym("!vec")]]]) is None)) and
                                                                    al_bool((xao_valid_typed_binders_p([[sym("a"), sym("i64"), [sym(">"), sym("a"), 0]]]) is None))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                            if al_truthy(xao_valid_typed_binders_p([sym("a"), [sym("b"), sym("i64")], [sym("c"), [sym("?"), sym("str")]]]))
                                            else None
                                        )
                                        if (xao_user_struct_ret_p([sym("values"), sym("i64"), sym("str")]) is None)
                                        else None
                                    )
                                    if al_equal(xao_split_ret_refinement_with([sym("values"), [sym("list"), sym("i64")]], None), cons([sym("values"), [sym("list"), sym("i64")]], None))
                                    else None
                                )
                                if (xao_type_expr_p_with([sym("values"), sym("i64"), [sym("!vec"), sym("i64")]], None, True) is None)
                                else None
                            )
                            if (xao_type_expr_p_with([sym("values"), sym("!vec")], None, True) is None)
                            else None
                        )
                        if (xao_type_expr_p_with([sym("values")], None, True) is None)
                        else None
                    )
                    if (xao_type_expr_p_with(sym("values"), None, True) is None)
                    else None
                )
                if al_truthy(xao_type_expr_p_with([sym("values"), [sym("?"), sym("i64")], [sym("tuple"), sym("i64"), sym("str")]], None, None))
                else None
            )
            if al_truthy(xao_type_expr_p_with([sym("values"), sym("i64"), sym("str")], None, None))
            else None
        )
        if al_truthy(xao_type_expr_p_with([sym("values"), sym("i64")], None, None))
        else None
    )
    bind_src = ("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n" + "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n" + "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n" + "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n" + "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n" + "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n")
    bind_exp = [
        [
            sym("def"),
            sym("b1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("values"), sym("i64"), sym("str")],
            [sym("values"), sym("n"), "ok"]
        ],
        [
            sym("def"),
            sym("b2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("a"), sym("i64")], sym("b"), [sym("c"), [sym("?"), sym("str")]]],
                [sym("values"), sym("n"), 2, None],
                sym("n")
            ]
        ],
        [
            sym("def"),
            sym("b3"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("mv-let"),
                [[sym("a"), sym("i64")], [sym("b"), sym("str")]],
                [sym("values"), sym("n"), "s"],
                sym("n")
            ]
        ],
        [
            sym("def"),
            sym("b4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("n"), sym("i64")], [sym("b"), sym("str")]],
                [sym("values"), "bad", "s"],
                [sym("fx+"), sym("n"), 0]
            ]
        ],
        [
            sym("def"),
            sym("b5"),
            None,
            [sym("bind"), [[sym("fx+"), sym("i64")], sym("b")], [sym("values"), 1, 2], [sym("fx+"), 1, 2]]
        ],
        [
            sym("def"),
            sym("b6"),
            [[sym("n"), sym("i64")], [sym("v"), sym("vec")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("a"), sym("!vec")], [sym("b"), sym("i64")]],
                [sym("values"), sym("v"), [sym("fx+"), sym("n"), 0]],
                [sym("fx+"), sym("n"), 0]
            ]
        ]
    ]
    bind_prog_ok = xao_st_check_prog("t7-typed-bind-prog", bind_src, bind_exp, laws)
    lmap = xao_build_law_map(laws)
    iv_n = map_put({}, sym("n"), sym("fix"))
    bind_ver_ok = (
        (
            (
                al_bool((xao_verify_one_step_ctx([
                    sym("bind"),
                    [[sym("a"), sym("!vec")], sym("b")],
                    [sym("values"), sym("v"), 1],
                    [sym("fx+"), sym("n"), 0]
                ], [sym("bind"), [[sym("a"), sym("!vec")], sym("b")], [sym("values"), sym("v"), 1], sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n) is None)) and
                al_bool((xao_verify_one_step_ctx([sym("bind"), [[sym("a"), [sym("fx+"), sym("n"), 0]], sym("b")], [sym("values"), 1, 2], sym("a")], [sym("bind"), [[sym("a"), sym("n")], sym("b")], [sym("values"), 1, 2], sym("a")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n) is None))
            )
            if al_truthy(xao_verify_one_step_ctx([
                sym("mv-let"),
                [[sym("a"), sym("i64")], sym("b")],
                [sym("values"), 1, 2],
                [sym("fx+"), sym("n"), 0]
            ], [sym("mv-let"), [[sym("a"), sym("i64")], sym("b")], [sym("values"), 1, 2], sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n))
            else None
        )
        if al_truthy(xao_verify_one_step_ctx([
            sym("bind"),
            [[sym("a"), sym("i64")], sym("b")],
            [sym("values"), [sym("fx+"), sym("n"), 0], 1],
            [sym("fx+"), sym("n"), 0]
        ], [
            sym("bind"),
            [[sym("a"), sym("i64")], sym("b")],
            [sym("values"), sym("n"), 1],
            [sym("fx+"), sym("n"), 0]
        ], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n))
        else None
    )
    r1 = xao_st_report("t7-values-and-typed-bind", ((bind_ver_ok if al_truthy(bind_prog_ok) else None) if al_truthy(val_types_ok) else None), (
        "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected"
        if (al_truthy(val_types_ok) and al_truthy(bind_prog_ok) and al_truthy(bind_ver_ok))
        else ("val=" + str(val_types_ok) + " prog=" + str(bind_prog_ok) + " ver=" + str(bind_ver_ok))
    ))
    opt_types_ok = (
        (
            (
                (
                    (
                        (
                            al_bool((xao_type_expr_p_with(sym("?"), None, True) is None)) and
                            (
                                al_bool((xao_type_expr_p_with([sym("?")], None, True) is None)) and
                                (
                                    al_bool((xao_type_expr_p_with([sym("?"), sym("i64"), sym("str")], None, True) is None)) and
                                    (
                                        al_bool((xao_type_expr_p_with([sym("?"), sym("!vec")], None, True) is None)) and
                                        (
                                            al_bool((xao_type_expr_p_with([sym("?"), [sym("!vec"), sym("i64")]], None, True) is None)) and
                                            (
                                                al_bool((xao_type_expr_p_with([sym("?"), [sym("?"), sym("!vec")]], None, True) is None)) and
                                                (
                                                    al_equal(xao_split_ret_refinement_with([sym("?"), [sym("list"), sym("i64")]], None), cons([sym("?"), [sym("list"), sym("i64")]], None)) and
                                                    (
                                                        al_equal(xao_split_ret_refinement_with([sym("?"), [sym("?"), sym("i64")]], None), cons([sym("?"), [sym("?"), sym("i64")]], None)) and
                                                        (
                                                            al_equal(xao_split_ret_refinement_with([[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]], None), cons([sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) and
                                                            (
                                                                al_equal(xao_split_ret_refinement_with([sym("option"), [sym("?"), sym("i64")]], None), cons([sym("option"), [sym("?"), sym("i64")]], None)) and
                                                                (
                                                                    al_bool((xao_user_struct_ret_p([sym("?"), sym("i64")]) is None)) and
                                                                    al_bool((xao_user_struct_ret_p([[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) is None))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                        if al_truthy(xao_type_expr_p_with([sym("?"), sym("a")], tp_a, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with([sym("?"), [sym("?"), sym("i64")]], None, None))
                    else None
                )
                if al_truthy(xao_type_expr_p_with([sym("?"), [sym("list"), sym("i64")]], None, None))
                else None
            )
            if al_truthy(xao_type_expr_p_with([sym("?"), sym("i64")], None, None))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("?"))
        else None
    )
    opt_src = ("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n" + "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n" + "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n" + "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n")
    opt_exp = [
        [
            sym("def"),
            sym("q1"),
            [[sym("x"), [sym("?"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("?"), sym("i64")],
            [sym("if"), [sym("null"), sym("x")], None, sym("n")]
        ],
        [
            sym("def"),
            sym("q2"),
            [[sym("x"), [sym("?"), sym("i64")]]],
            sym("->"),
            [sym("?"), sym("i64")],
            [sym("fx+"), sym("x"), 0]
        ],
        [
            sym("def"),
            sym("q3"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
            sym("n")
        ],
        [
            sym("def"),
            sym("q4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("?"), [sym("?"), sym("i64")]],
            sym("n")
        ]
    ]
    opt_prog_ok = xao_st_check_prog("t7-nullable-prog", opt_src, opt_exp, laws)
    r2 = xao_st_report("t7-nullable-type", (opt_prog_ok if al_truthy(opt_types_ok) else None), "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected")
    lam_val_ok = (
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
                                                                    al_bool((xao_pure_expr_p([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")]) is None)) and
                                                                    (
                                                                        al_bool((xao_pure_expr_p([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")]) is None)) and
                                                                        (
                                                                            al_bool((xao_total_expr_p([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")], {}, {}) is None)) and
                                                                            al_bool((xao_total_expr_p([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")], {}, {}) is None))
                                                                        )
                                                                    )
                                                                )
                                                                if al_truthy(xao_pure_expr_p([
                                                                    sym("lambda"),
                                                                    [[sym("x"), sym("i64")], sym("y")],
                                                                    sym("->"),
                                                                    sym("i64"),
                                                                    [sym("+"), sym("x"), sym("y")]
                                                                ]))
                                                                else None
                                                            )
                                                            if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("tuple")], sym("x")]) is None)
                                                            else None
                                                        )
                                                        if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("?"), sym("x")]) is None)
                                                        else None
                                                    )
                                                    if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("i64")]) is None)
                                                    else None
                                                )
                                                if (xao_valid_lambda_form_p([sym("lambda"), [sym("x")], sym("->"), sym("!i64-vec"), sym("x")]) is None)
                                                else None
                                            )
                                            if (xao_valid_lambda_form_p([sym("lambda"), [sym("x")], sym("->"), [sym("!vec"), sym("i64")], sym("x")]) is None)
                                            else None
                                        )
                                        if (xao_valid_lambda_form_p([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")]) is None)
                                        else None
                                    )
                                    if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("!i64-vec")]], sym("x")]) is None)
                                    else None
                                )
                                if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), [sym("!vec"), sym("i64")]]], sym("x")]) is None)
                                else None
                            )
                            if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")]) is None)
                            else None
                        )
                        if al_truthy(xao_valid_lambda_form_with_p([
                            sym("lambda"),
                            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                            sym("->"),
                            sym("i64"),
                            [sym("funcall"), sym("f"), 1]
                        ], ep_e))
                        else None
                    )
                    if (xao_valid_lambda_form_p([
                        sym("lambda"),
                        [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                        sym("->"),
                        sym("i64"),
                        [sym("funcall"), sym("f"), 1]
                    ]) is None)
                    else None
                )
                if al_truthy(xao_valid_lambda_form_p([sym("lambda"), None, sym("->"), [sym("?"), sym("i64")], None]))
                else None
            )
            if al_truthy(xao_valid_lambda_form_p([
                sym("lambda"),
                [[sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                [sym("+"), sym("x"), sym("y")]
            ]))
            else None
        )
        if al_truthy(xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")], sym("y")], [sym("+"), sym("x"), sym("y")]]))
        else None
    )
    lam_src = ("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n" + "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n" + "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n" + "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n" + "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n" + "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n")
    lam_exp = [
        [
            sym("def"),
            sym("l1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64"), sym("any")], sym("i64")],
            [sym("lambda"), [[sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")]
        ],
        [
            sym("def"),
            sym("l2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64")], [sym("tuple"), sym("i64"), sym("str")]],
            [
                sym("lambda"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                [sym("tuple"), sym("i64"), sym("str")],
                [sym("vec"), sym("n"), "a"]
            ]
        ],
        [
            sym("def"),
            sym("l3"),
            [[sym("x"), sym("i64")]],
            [
                sym("lambda"),
                [[sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                [sym("fx+"), sym("x"), 0]
            ]
        ],
        [
            sym("def"),
            sym("l4"),
            None,
            [sym("lambda"), [[sym("fx+"), sym("i64")], sym("y")], sym("->"), sym("i64"), [sym("fx+"), 1, 2]]
        ],
        [
            sym("def"),
            sym("l5"),
            [[sym("n"), sym("i64")]],
            [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0]]
        ],
        [
            sym("def"),
            sym("l6"),
            [[sym("n"), sym("i64")]],
            [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), [sym("fx+"), sym("n"), 0]]
        ]
    ]
    lam_prog_ok = xao_st_check_prog("t7-typed-lambda-prog", lam_src, lam_exp, laws)
    lam_ver_ok = (
        (
            al_bool((xao_verify_one_step_ctx([
                sym("lambda"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                [sym("tuple"), [sym("fx+"), sym("n"), 0], sym("str")],
                sym("x")
            ], [sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("tuple"), sym("n"), sym("str")], sym("x")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n) is None)) and
            (
                al_bool((xao_verify_one_step_ctx([sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0]], [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n) is None)) and
                (
                    al_bool((xao_verify_one_step_ctx([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), [sym("fx+"), sym("n"), 0]], [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n) is None)) and
                    (
                        al_bool((not (head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))")) is None))) and
                        al_bool((head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->>)))")) is None))
                    )
                )
            )
        )
        if al_truthy(xao_verify_one_step_ctx([
            sym("lambda"),
            [[sym("x"), sym("i64")], sym("y")],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ], [sym("lambda"), [[sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_n))
        else None
    )
    r3 = xao_st_report("t7-typed-lambda", ((lam_ver_ok if al_truthy(lam_prog_ok) else None) if al_truthy(lam_val_ok) else None), "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected")
    eff_hdr_ok = (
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
                                                                                                                                                                                                al_bool((xao_valid_cap_spec_with_p(sym("!e"), None) is None)) and
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(xao_split_ret_refinement_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], None, ep_e), cons([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], None)) and
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(xao_split_ret_refinement_with_eff([[sym("fn"), [sym("i64")], sym("i64"), sym("!e")], [sym("not"), [sym("null"), sym("result")]]], None, ep_e), cons([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], [sym("not"), [sym("null"), sym("result")]])) and
                                                                                                                                                                                                        al_equal(xao_split_ret_refinement_with_eff([sym("option"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], None, ep_e), cons([sym("option"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], None))
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xao_valid_cap_spec_with_p([sym("!io"), sym("!e")], ep_e))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xao_valid_cap_spec_with_p(sym("!e"), ep_e))
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("foo")], None, ep_e, True) is None)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!vec")], None, ep_e, True) is None)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), [sym("!pure"), sym("!io")]], None, ep_e, True) is None)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), [sym("!io"), sym("!e")]], None, None, True) is None)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], None, None, True) is None)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("a")], sym("a"), [sym("!io"), sym("!e")]], tp_a, ep_e, None))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("a")], sym("a"), sym("!e")], tp_a, ep_e, None))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), [sym("!io"), sym("!fs-ro")]], None, None, None))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!io")], None, None, None))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!pure")], None, None, None))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), None], None, None, None))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (xao_type_hdr_valid_p([sym("box")]) is None)
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if (xao_type_hdr_valid_p([sym("box"), sym("a"), sym("a")]) is None)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if (xao_type_hdr_valid_p([sym("box"), sym("a"), sym("!e")]) is None)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (xao_type_hdr_valid_p([sym("box"), sym("!e")]) is None)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xao_type_hdr_valid_p([sym("box"), sym("a")]))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xao_type_hdr_valid_p(sym("box")))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if (xao_fn_hdr_valid_p([sym("f"), sym("!")]) is None)
                                                                                                                else None
                                                                                                            )
                                                                                                            if (xao_fn_hdr_valid_p([sym("f"), sym("!vec")]) is None)
                                                                                                            else None
                                                                                                        )
                                                                                                        if (xao_fn_hdr_valid_p([sym("f"), sym("!pure")]) is None)
                                                                                                        else None
                                                                                                    )
                                                                                                    if (xao_fn_hdr_valid_p([sym("f"), sym("!io")]) is None)
                                                                                                    else None
                                                                                                )
                                                                                                if (xao_fn_hdr_valid_p([sym("f"), sym("!e"), sym("!e")]) is None)
                                                                                                else None
                                                                                            )
                                                                                            if (xao_fn_hdr_valid_p([sym("f"), sym("!e"), sym("!e")]) is None)
                                                                                            else None
                                                                                        )
                                                                                        if (xao_fn_hdr_valid_p([sym("f"), sym("a"), sym("a")]) is None)
                                                                                        else None
                                                                                    )
                                                                                    if (xao_fn_hdr_valid_p([sym("f"), sym("a"), sym("a")]) is None)
                                                                                    else None
                                                                                )
                                                                                if al_equal(xao_fn_hdr_eparams([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]), [sym("!e1"), sym("!e2")])
                                                                                else None
                                                                            )
                                                                            if al_equal(xao_fn_hdr_tparams([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]), [sym("a"), sym("b")])
                                                                            else None
                                                                        )
                                                                        if al_truthy(xao_fn_hdr_valid_p([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]))
                                                                        else None
                                                                    )
                                                                    if al_equal(xao_fn_hdr_eparams([sym("f"), sym("!e")]), [sym("!e")])
                                                                    else None
                                                                )
                                                                if (xao_fn_hdr_tparams([sym("f"), sym("!e")]) is None)
                                                                else None
                                                            )
                                                            if al_equal(xao_fn_hdr_name([sym("f"), sym("!e")]), sym("f"))
                                                            else None
                                                        )
                                                        if al_truthy(xao_fn_hdr_valid_p([sym("f"), sym("!e")]))
                                                        else None
                                                    )
                                                    if (xao_eparam_sym_p(sym("e")) is None)
                                                    else None
                                                )
                                                if (xao_eparam_sym_p(sym("!u8-vec")) is None)
                                                else None
                                            )
                                            if (xao_eparam_sym_p(sym("!i64-vec")) is None)
                                            else None
                                        )
                                        if (xao_eparam_sym_p(sym("!map")) is None)
                                        else None
                                    )
                                    if (xao_eparam_sym_p(sym("!vec")) is None)
                                    else None
                                )
                                if (xao_eparam_sym_p(sym("!dyn")) is None)
                                else None
                            )
                            if (xao_eparam_sym_p(sym("!pure")) is None)
                            else None
                        )
                        if (xao_eparam_sym_p(sym("!fs-ro")) is None)
                        else None
                    )
                    if (xao_eparam_sym_p(sym("!io")) is None)
                    else None
                )
                if (xao_eparam_sym_p(sym("!")) is None)
                else None
            )
            if al_truthy(xao_eparam_sym_p(sym("!eff1")))
            else None
        )
        if al_truthy(xao_eparam_sym_p(sym("!e")))
        else None
    )
    eff_src = ("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n" + "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n" + "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n" + "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n" + "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n")
    eff_exp = [
        [
            sym("def"),
            [sym("apply1"), sym("!e")],
            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            [sym("funcall"), sym("f"), sym("n")]
        ],
        [
            sym("def-"),
            [sym("apply2"), sym("a"), sym("!e")],
            [
                [sym("f"), [sym("fn"), [sym("a")], sym("a"), sym("!e")]],
                [sym("x"), sym("a")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            sym("a"),
            [sym("!io"), sym("!e")],
            [sym("print"), [sym("fx+"), sym("n"), 0]],
            [sym("funcall"), sym("f"), sym("x")]
        ],
        [
            sym("defun"),
            [sym("make-fn"), sym("!e")],
            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64")], sym("i64"), sym("!e")],
            [
                sym("lambda"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                [sym("funcall"), sym("f"), sym("n")]
            ]
        ],
        [
            sym("def"),
            [sym("bad-cap"), sym("!io")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            [sym("bad-dup"), sym("!e"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ]
    ]
    eff_prog_ok = xao_st_check_prog("t7-effect-poly-prog", eff_src, eff_exp, laws)
    eff_imp_forms = tail(xao_parse_program("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"))
    eff_imp_map = xao_find_impure_defuns(eff_imp_forms)
    eff_cert_p = xao_parse_program("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))")
    eff_extra_ok = (
        (
            (
                (
                    (
                        al_bool((not (head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))")) is None))) and
                        al_bool((head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->>))")) is None))
                    )
                    if al_truthy((
                        lambda of, _sv, cr:
                            (
                                xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_poly_lean_sound")
                                if al_equal(of, [
                                    [
                                        sym("def"),
                                        [sym("poly-lean"), sym("!e")],
                                        [[sym("n"), sym("i64")]],
                                        sym("->"),
                                        sym("i64"),
                                        sym("!e"),
                                        sym("n")
                                    ]
                                ])
                                else None
                            )
                    )(*(xao_optimize_program_cert_ex(tail(eff_cert_p), laws, 4, 250, True))))
                    else None
                )
                if al_truthy(head(eff_cert_p))
                else None
            )
            if (not (sym("pure-a") in eff_imp_map))
            else None
        )
        if (sym("poly-e") in eff_imp_map)
        else None
    )
    r4 = xao_st_report("t7-effect-fn-and-poly-headers", ((eff_extra_ok if al_truthy(eff_prog_ok) else None) if al_truthy(eff_hdr_ok) else None), "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and struct/data !e rejection verified")
    ft_types_ok = (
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
                                                            al_bool((xao_type_expr_p_with(sym("tuple"), None, True) is None)) and
                                                            (
                                                                al_bool((xao_type_expr_p_with([sym("tuple")], None, True) is None)) and
                                                                (
                                                                    al_bool((xao_type_expr_p_with([sym("tuple"), sym("!vec")], None, True) is None)) and
                                                                    (
                                                                        al_bool((xao_type_expr_p_with([sym("tuple"), sym("i64"), [sym("!vec"), sym("i64")]], None, True) is None)) and
                                                                        (
                                                                            al_equal(xao_split_ret_refinement_with([sym("future"), [sym("list"), sym("i64")]], None), cons([sym("future"), [sym("list"), sym("i64")]], None)) and
                                                                            (
                                                                                al_equal(xao_split_ret_refinement_with([sym("future"), [sym("not"), [sym("null"), sym("result")]]], None), cons(sym("future"), [sym("not"), [sym("null"), sym("result")]])) and
                                                                                (
                                                                                    al_equal(xao_split_ret_refinement_with([[sym("future"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]], None), cons([sym("future"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) and
                                                                                    (
                                                                                        al_equal(xao_split_ret_refinement_with([sym("tuple"), [sym("list"), sym("i64")]], None), cons([sym("tuple"), [sym("list"), sym("i64")]], None)) and
                                                                                        (
                                                                                            al_equal(xao_split_ret_refinement_with([[sym("tuple"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]]], None), cons([sym("tuple"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]])) and
                                                                                            (
                                                                                                al_bool((xao_user_struct_ret_p(sym("future")) is None)) and
                                                                                                (
                                                                                                    al_bool((xao_user_struct_ret_p([sym("future"), sym("i64")]) is None)) and
                                                                                                    (
                                                                                                        al_bool((xao_user_struct_ret_p([sym("tuple"), sym("i64"), sym("str")]) is None)) and
                                                                                                        (
                                                                                                            al_bool((xao_pure_expr_p([sym("future"), [sym("+"), 1, 2]]) is None)) and
                                                                                                            (
                                                                                                                al_bool((xao_pure_expr_p([sym("spawn-future"), [sym("+"), 1, 2]]) is None)) and
                                                                                                                al_bool((xao_pure_expr_p([sym("force"), sym("f")]) is None))
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                        if al_truthy(xao_type_expr_p_with([sym("tuple"), [sym("?"), sym("i64")], [sym("future"), sym("str")]], None, None))
                                                        else None
                                                    )
                                                    if al_truthy(xao_type_expr_p_with([sym("tuple"), sym("i64"), sym("str"), sym("bool")], None, None))
                                                    else None
                                                )
                                                if al_truthy(xao_type_expr_p_with([sym("tuple"), sym("i64")], None, None))
                                                else None
                                            )
                                            if (xao_type_expr_p_with([sym("future"), [sym("!vec"), sym("i64")]], None, True) is None)
                                            else None
                                        )
                                        if (xao_type_expr_p_with([sym("future"), sym("!vec")], None, True) is None)
                                        else None
                                    )
                                    if (xao_type_expr_p_with([sym("future"), sym("i64"), sym("str")], None, True) is None)
                                    else None
                                )
                                if (xao_type_expr_p_with([sym("future")], None, True) is None)
                                else None
                            )
                            if al_truthy(xao_type_expr_p_with([sym("future"), [sym("list"), sym("i64")]], None, None))
                            else None
                        )
                        if al_truthy(xao_type_expr_p_with([sym("future"), sym("i64")], None, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with(sym("future"), None, None))
                    else None
                )
                if al_truthy(xao_known_field_type_p(sym("future")))
                else None
            )
            if al_truthy(xao_builtin_type_ctor_p("tuple"))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("future"))
        else None
    )
    ft_src = ("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n" + "(def f2 ((n i64)) -> future (future (fx* n 1)))\n" + "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n" + "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n")
    ft_exp = [
        [
            sym("def"),
            sym("f1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("future"), sym("i64")],
            [sym("future"), sym("n")]
        ],
        [
            sym("def"),
            sym("f2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("future"),
            [sym("future"), sym("n")]
        ],
        [
            sym("def"),
            sym("f3"),
            [[sym("n"), sym("i64")], [sym("t1"), [sym("tuple"), sym("i64"), sym("str")]]],
            sym("->"),
            [sym("tuple"), sym("i64"), sym("str")],
            [sym("vec"), sym("n"), "x"]
        ],
        [
            sym("def"),
            sym("f4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [[sym("tuple"), sym("i64"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
            [sym("vec"), sym("n"), sym("n")]
        ]
    ]
    ft_prog_ok = xao_st_check_prog("t7-future-tuple-prog", ft_src, ft_exp, laws)
    r5 = xao_st_report("t7-future-and-tuple-types", (ft_prog_ok if al_truthy(ft_types_ok) else None), "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized")
    empty_sym = string_to_symbol("")
    h1_ok = (
        (
            (
                (
                    (
                        (
                            (
                                lambda p_emp:
                                    (
                                        (
                                            lambda of, _sv, _cr:
                                                al_equal(of, tail(p_emp))
                                        )(*(xao_optimize_program_guarded(tail(p_emp), laws, 4, 250, None, tmp_dir)))
                                        if al_truthy(head(p_emp))
                                        else None
                                    )
                            )(xao_parse_program("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n"))
                            if (xao_type_hdr_valid_p([empty_sym, sym("a")]) is None)
                            else None
                        )
                        if (xao_type_hdr_valid_p([sym("box"), empty_sym]) is None)
                        else None
                    )
                    if (xao_type_hdr_valid_p(empty_sym) is None)
                    else None
                )
                if (xao_fn_hdr_valid_p([empty_sym, sym("a")]) is None)
                else None
            )
            if (xao_fn_hdr_valid_p(empty_sym) is None)
            else None
        )
        if (xao_fn_hdr_valid_p([sym("f"), empty_sym]) is None)
        else None
    )
    m1_src = ("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n" + "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n" + "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n" + "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" + "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" + "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n" + "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n")
    m1_exp = [
        [
            sym("def"),
            sym("f1"),
            None,
            [
                sym("car"),
                [
                    sym("cons"),
                    42,
                    [
                        sym("lambda"),
                        [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                        sym("->"),
                        sym("i64"),
                        1
                    ]
                ]
            ]
        ],
        [
            sym("def"),
            sym("f2"),
            None,
            [
                sym("car"),
                [
                    sym("cons"),
                    42,
                    [
                        sym("lambda"),
                        [[sym("x"), sym("i64")]],
                        sym("->"),
                        [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")],
                        sym("x")
                    ]
                ]
            ]
        ],
        [
            sym("def"),
            sym("f3"),
            None,
            [
                sym("if"),
                [
                    sym("lambda"),
                    [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                    sym("->"),
                    sym("i64"),
                    1
                ],
                42,
                42
            ]
        ],
        [
            sym("def"),
            sym("f4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                [sym("values"), 1],
                [sym("fx+"), sym("n"), 0]
            ]
        ],
        [
            sym("def"),
            [sym("f5"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            [
                sym("bind"),
                [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                [sym("values"), 1],
                [sym("fx+"), sym("n"), 0]
            ]
        ],
        [
            sym("def"),
            [sym("g-poly"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            [
                sym("bind"),
                [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                [
                    sym("values"),
                    [sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("+"), sym("x"), 1]]
                ],
                sym("n")
            ]
        ],
        [
            sym("def"),
            [sym("h-poly"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [[sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], sym("i64"), sym("!e")],
            [
                sym("lambda"),
                [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                sym("->"),
                sym("i64"),
                [sym("funcall"), sym("f"), sym("n")]
            ]
        ]
    ]
    m1_ok = (
        (
            (
                (
                    xao_st_check_prog("t7-m1-undeclared-eff-prog", m1_src, m1_exp, laws)
                    if al_truthy(xao_valid_lambda_form_with_p([
                        sym("lambda"),
                        [[sym("x"), sym("i64")]],
                        sym("->"),
                        [sym("fn"), [sym("i64")], sym("i64"), sym("!e")],
                        sym("x")
                    ], ep_e))
                    else None
                )
                if (xao_valid_lambda_form_p([
                    sym("lambda"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")],
                    sym("x")
                ]) is None)
                else None
            )
            if al_truthy(xao_valid_typed_binders_with_p([[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]], ep_e))
            else None
        )
        if (xao_valid_typed_binders_p([[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]]) is None)
        else None
    )
    l1_ok = (
        (
            al_bool((xao_type_expr_p_with([sym("struct"), sym("!vec")], None, True) is None)) and
            (
                al_bool((xao_type_expr_p_with([sym("struct"), sym("!e")], None, True) is None)) and
                (
                    al_bool((xao_type_expr_p_with_eff([sym("struct"), sym("!e")], None, ep_e, True) is None)) and
                    al_bool((xao_type_expr_p_with([sym("struct"), empty_sym], None, True) is None))
                )
            )
        )
        if al_truthy(xao_type_expr_p_with([sym("struct"), sym("foo")], None, None))
        else None
    )
    r6 = xao_st_report("t7-audit-regressions-h1-m1-l1", ((l1_ok if al_truthy(m1_ok) else None) if al_truthy(h1_ok) else None), (
        "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified"
        if (al_truthy(h1_ok) and al_truthy(m1_ok) and al_truthy(l1_ok))
        else ("h1=" + str(h1_ok) + " m1=" + str(m1_ok) + " l1=" + str(l1_ok))
    ))
    return (
        (
            (((r6 if al_truthy(r5) else None) if al_truthy(r4) else None) if al_truthy(r3) else None)
            if al_truthy(r2)
            else None
        )
        if al_truthy(r1)
        else None
    )

# Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
# rewritten == verified == rcnt.
# !caps: (!io !fs-ro !try)
def xao_st_check_guarded(name, src, expected_forms, rcnt: int, dir, laws):
    pres = xao_parse_program(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, sv, _cr = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir)
        return xao_st_report(name, (
            al_equal(oforms, expected_forms) and
            (al_bool(al_num_eq(al_at(sv, 1), rcnt)) and al_bool(al_num_eq(al_at(sv, 2), rcnt)))
        ), (format_program(xao_fl_dec(oforms)) + " rewritten=" + str(al_at(sv, 1)) + " verified=" + str(al_at(sv, 2))))

# Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
# rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
# !caps: (!io !fs-ro !try)
def xao_st_kept_guarded(name, src, dir, laws):
    pres = xao_parse_program(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        of1, sv1, _c1 = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir)
        of2, sv2, cr2 = xao_optimize_program_guarded(tail(pres), laws, 4, 250, True, dir)
        return xao_st_report(name, (
            al_equal(of1, tail(pres)) and
            (
                al_equal(of2, tail(pres)) and
                (
                    al_bool(al_num_eq(al_at(sv1, 1), 0)) and
                    (
                        al_bool(al_num_eq(al_at(sv1, 2), 0)) and
                        (al_bool(al_num_eq(al_at(sv2, 1), 0)) and al_bool((cr2 is None)))
                    )
                )
            )
        ), (format_program(xao_fl_dec(of1)) + " rewritten=" + str(al_at(sv1, 1))))

# Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
# def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
# !caps: (!io !fs-ro !try)
def xao_st_test_syntax_slots(laws, tmp_dir):
    return xao_all_pass(xao_st_kept_guarded("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-literals", "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-verbatim", "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))", tmp_dir, laws), xao_st_kept_guarded("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))", tmp_dir, laws), xao_st_check_guarded("opt1-dyn-head-args-opt", "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))", [
        [
            sym("def"),
            sym("f"),
            [sym("and"), [sym("y"), sym("i64")]],
            [[sym("if"), True, sym("and"), sym("and")], sym("y"), 20]
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-requires", "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-after-ret-and-cap", "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)", tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-after-contract", "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)", tmp_dir, laws), xao_st_check_guarded("opt2-hdr-rest-still-opt", "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))", [
        [sym("def"), sym("requires"), [sym("s")], sym("!io"), [sym("print"), sym("s")], None],
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("!io"),
            [sym("if"), True, [sym("requires"), "S"], [sym("requires"), "S"]],
            sym("x")
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))", tmp_dir, laws), xao_st_kept_guarded("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))", tmp_dir, laws), xao_st_kept_guarded("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))", tmp_dir, laws), xao_st_kept_guarded("opt3-recv-match-when", "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))", tmp_dir, laws), xao_st_check_guarded("opt3-match-rest-still-opt", "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))", [
        [
            sym("def"),
            sym("f"),
            [sym(":when"), [sym("x"), sym("i64")]],
            [sym("match"), 1, [sym("_"), [sym("if"), True, sym(":when"), sym(":when")], sym("x"), 42]]
        ]
    ], 1, tmp_dir, laws), xao_st_check_guarded("opt3-guarded-body-free", "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))", [
        [
            sym("def"),
            sym("f"),
            [sym(":when"), [sym("x"), sym("i64")]],
            [sym("match"), 1, [sym("_"), sym(":when"), True, sym(":when"), sym("x")]]
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))", tmp_dir, laws), xao_st_kept_guarded("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))", tmp_dir, laws), xao_st_check_guarded("opt3-cond-test-still-opt", "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            [sym("cond"), [[sym(">"), sym("x"), 0], 1], [True, 2]]
        ]
    ], 1, tmp_dir, laws))

# Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
# clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
# !caps: (!io !fs !try)
def xao_st_test_macro_guard_2(laws, tmp_dir):
    libd = xao_path_join(tmp_dir, "o4lib")
    _m1 = sys_mkdir(libd)
    _w1 = write_file(xao_path_join(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n")
    _w2 = write_file(
        xao_path_join(tmp_dir, "genmod.aln"),
        "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    )
    _w3 = write_file(
        xao_path_join(tmp_dir, "o5gen.aln"),
        "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    )
    _w4 = write_file(xao_path_join(tmp_dir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n")
    _w5 = write_file(
        xao_path_join(tmp_dir, "o5mm.aln"),
        "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
    )
    _w6 = write_file(
        xao_path_join(tmp_dir, "o9mq.aln"),
        "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
    )
    o9_path = xao_path_join(tmp_dir, "o9main.aln")
    _w7 = write_file(o9_path, "(import o9mq)\n(def main () (qi (->>)))\n")
    o9b_path = xao_path_join(tmp_dir, "o9miss.aln")
    _w8 = write_file(o9b_path, "(import o9nosuch)\n(def main () (foo (->>)))\n")
    o4_src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
    o4_p = xao_parse_program(o4_src)
    o4_lean_ok = (
        (
            lambda _of, sv, cr:
                (
                    lambda lean:
                        (
                            al_bool(al_num_eq(al_at(sv, 0), 2)) and
                            (
                                al_bool(al_num_eq(al_at(sv, 1), 0)) and
                                (
                                    al_bool(al_num_eq(al_at(sv, 2), 0)) and
                                    (
                                        al_bool((cr is None)) and
                                        al_bool((not al_truthy(xao_str_contains_p(lean, "theorem opt_f_sound"))))
                                    )
                                )
                            )
                        )
                )(xao_emit_lean_proof_text(cr, laws))
        )(*(xao_optimize_program_guarded(tail(o4_p), laws, 4, 250, True, tmp_dir)))
        if al_truthy(head(o4_p))
        else None
    )
    o4_lib_p = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))")
    o4_lib_ok = (
        (
            lambda of, sv, _cr:
                (
                    al_equal(of, [
                        [sym("import"), sym("o4ext")],
                        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx*"), sym("x"), 8]],
                        [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                    ]) and
                    al_bool(al_num_eq(al_at(sv, 1), 1))
                )
        )(*(xao_optimize_program_guarded_ex(tail(o4_lib_p), laws, 4, 250, None, tmp_dir, [libd])))
        if al_truthy(head(o4_lib_p))
        else None
    )
    o9_file = xao_parse_program_file(o9_path, None)
    o9_miss = xao_parse_program_file(o9b_path, None)
    big_src = ("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))" + " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))")
    return xao_all_pass(xao_st_report("opt4-strict-lean-honest", o4_lean_ok, "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"), xao_st_kept_guarded("opt4-strict-car", o4_src, tmp_dir, laws), xao_st_kept_guarded("opt4-strict-plus", "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))", tmp_dir, laws), xao_st_kept_guarded("opt4-strict-fxmul", "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt4-strict-in-module", "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))", tmp_dir, laws), xao_st_kept_guarded("opt4-unresolved-import", "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))", tmp_dir, laws), xao_st_report("opt4-lib-dir-import-shadows", o4_lib_ok, "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"), xao_st_kept_guarded("opt5-ext-module-macro-call", "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))", tmp_dir, laws), xao_st_kept_guarded("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("opt6-case-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))", tmp_dir, laws), xao_st_kept_guarded("opt6-cond-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))", tmp_dir, laws), xao_st_kept_guarded("opt6-let-quote-binding", "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))", tmp_dir, laws), xao_st_check_guarded("opt6-other-defs-still-opt", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))", [
        [sym("defmacro"), sym("mym"), [sym("x")], [sym("list"), [sym("quote"), sym("quote")], sym("x")]],
        [
            sym("def"),
            sym("f"),
            [sym("k")],
            [sym("case"), sym("k"), [sym("quote"), [sym("mym"), [sym("fx+"), 1, 2]]], [sym("else"), 0]]
        ],
        [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("opt7-kept-sentinel-swap", "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))", tmp_dir, laws), xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", big_src, tmp_dir, laws), xao_st_check_guarded("opt7-positional-restore", "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))", [
        [sym("defmacro"), sym("idm"), [sym("x")], sym("x")],
        [
            sym("module"),
            sym("a"),
            [sym("export"), sym("f"), sym("g")],
            [sym("def"), sym("f"), [sym("x")], [sym("idm"), [sym("+"), sym("x"), 1]]],
            [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
        ],
        [
            sym("module"),
            sym("b"),
            [sym("export"), sym("f")],
            [sym("def"), sym("f"), [sym("x")], [sym("idm"), sym("x")]],
            [sym("def"), sym("h"), [[sym("z"), sym("i64")]], sym("->"), sym("i64"), sym("z")]
        ]
    ], 2, tmp_dir, laws), xao_st_kept_guarded("opt8-dotted-qq", "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))", tmp_dir, laws), xao_st_kept_guarded("opt8-nested-dotted-qq", "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))", tmp_dir, laws), xao_st_kept_guarded("opt8-defmacro-dotted-rest", "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))", tmp_dir, laws), xao_st_report("opt8-improper-still-rejected", (
        al_bool((head(xao_parse_program("(def f (x) `(a ,(b . c)))")) is None)) and
        (
            al_bool((head(xao_parse_program("(def f () (quote a . 1.5))")) is None)) and
            (
                al_bool((head(xao_parse_program("(def f () `(a (unquote b . 1.5)))")) is None)) and
                (
                    al_bool((head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)")) is None)) and
                    (
                        al_bool((head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)")) is None)) and
                        (
                            al_bool((head(xao_parse_program("(def f (x) `(a ,@(list . x)))")) is None)) and
                            (
                                al_bool((head(xao_parse_program("(defmacro m (a . 5) a)")) is None)) and
                                (
                                    al_bool((head(xao_parse_program("(def f (a . rest) a)")) is None)) and
                                    (
                                        al_bool((head(xao_parse_program("(def f (x) `(a (unquote . x)))")) is None)) and
                                        (
                                            al_bool((head(xao_parse_program("(def f (x) (quasiquote . x))")) is None)) and
                                            (
                                                al_bool((head(xao_parse_program("quote (a . b)")) is None)) and
                                                al_bool((head(xao_parse_program("quasiquote (def f (x) (a . b))")) is None))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    ), "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"), xao_st_kept_guarded("opt9-thread-in-macro-arg", "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))", tmp_dir, laws), xao_st_kept_guarded("opt9-thread-macro-in-step-args", "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))", tmp_dir, laws), xao_st_report("opt9-thread-macro-step-head-is-code", al_bool((head(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))")) is None)), "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"), xao_st_kept_guarded("opt9-thread-in-module-macro", "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))", tmp_dir, laws), xao_st_report("opt9-thread-outside-macro-rejected", (
        al_bool((head(xao_parse_program("(def g (x) x) (def f () (g (->>)))")) is None)) and
        al_bool((head(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")) is None))
    ), "malformed ->> in ordinary code still rejected"), xao_st_report("opt9-cli-imported-macro-and-fail-closed", (
        (
            (
                lambda of, _sv, _cr:
                    al_equal(of, al_at(tail(o9_miss), 0))
            )(*(xao_optimize_program_guarded_res(al_at(tail(o9_miss), 0), laws, 4, 250, None, al_at(tail(o9_miss), 1))))
            if al_truthy(head(o9_miss))
            else None
        )
        if al_truthy(head(o9_file))
        else None
    ), "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"), xao_st_report("opt9-fail-closed-still-checks-code", (
        (
            head(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"))
            if (head(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))")) is None)
            else None
        )
        if (head(xao_parse_program("(import o9nosuch) (def f () (->>))")) is None)
        else None
    ), "under fail-closed guards ->> is still validated outside possible macro calls"))

# Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
# contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
# reverted custom-law rewrites keep honest stats.
# !caps: (!io !fs !try)
def xao_st_test_redteam_fixes(laws, tmp_dir):
    _w1 = write_file(
        xao_path_join(tmp_dir, "o10typ.aln"),
        ("(module o10typ (export helper) (def helper () 1))\n" + "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
    )
    _w2 = write_file(
        xao_path_join(tmp_dir, "o11mq.aln"),
        "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
    )
    o11_path = xao_path_join(tmp_dir, "o11main.aln")
    _w3 = write_file(o11_path, "(import o11mq)\n(def main () (cp (1 . 2)))\n")
    o11 = xao_parse_program_file(o11_path, None)
    cl = xao_parse_law_forms([
        [sym("law"), sym("to-else"), [sym("x")], [sym("cons"), sym("x"), 1], sym("else")],
        [sym("law"), sym("to-when"), [sym("x")], [sym("cons"), sym("x"), 2], sym(":when")]
    ])
    claws = (xao_append_fast(laws, tail(cl)) if al_truthy(head(cl)) else laws)
    cs_p = xao_parse_program(("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n" + "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"))
    cs_ok = (
        (
            (
                lambda of, sv, _cr:
                    (
                        al_equal(of, [
                            [
                                sym("def"),
                                sym("f"),
                                [[sym("x"), sym("i64")]],
                                sym("->"),
                                sym("i64"),
                                [sym("cond"), [[sym("cons"), 0, 1], sym("x")], [True, 2]]
                            ],
                            [
                                sym("def"),
                                sym("g"),
                                [[sym("x"), sym("i64")]],
                                sym("->"),
                                sym("i64"),
                                [sym("match"), 1, [sym("_"), [sym("cons"), 0, 2], sym("x"), 42], [sym("_"), 99]]
                            ]
                        ]) and
                        (
                            al_bool(al_num_eq(al_at(sv, 1), 2)) and
                            (al_bool(al_num_eq(al_at(sv, 2), 2)) and al_bool(al_num_eq(al_at(sv, 5), 0)))
                        )
                    )
            )(*(xao_optimize_program_guarded(tail(cs_p), claws, 4, 250, None, tmp_dir)))
            if al_truthy(head(cs_p))
            else None
        )
        if al_truthy(head(cl))
        else None
    )
    return xao_all_pass(xao_st_kept_guarded("rev1-type-macro-local", "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))", tmp_dir, laws), xao_st_kept_guarded("rev1-type-macro-imported", "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))", tmp_dir, laws), xao_st_kept_guarded("rev1-type-macro-generates-macro", "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))", tmp_dir, laws), xao_st_kept_guarded("rev2-single-form-contract-in-module", "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))", tmp_dir, laws), xao_st_kept_guarded("rev2-single-form-requires-decreases", "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))", tmp_dir, laws), xao_st_kept_guarded("rev3-lambda-typed-let", "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))", tmp_dir, laws), xao_st_kept_guarded("rev3-lambda-ho-arg", "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))", tmp_dir, laws), xao_st_kept_guarded("rev3-lambda-pmap-xa-try", "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))", tmp_dir, laws), xao_st_check_guarded("rev3-lambda-unmoved-still-opt", "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("y"), sym("i64")]],
            [sym("list"), [sym("lambda"), [sym("x")], sym("x")], sym("y")]
        ]
    ], 1, tmp_dir, laws), xao_st_kept_guarded("rev4-dotted-macro-arg", "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))", tmp_dir, laws), xao_st_kept_guarded("rev4-dotted-toplevel-macro-arg", "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))", tmp_dir, laws), xao_st_kept_guarded("rev4-dotted-case-key-and-pattern", "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))", tmp_dir, laws), xao_st_report("rev4-dotted-code-still-rejected", (
        al_bool((head(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))")) is None)) and
        (
            al_bool((head(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))")) is None)) and
            (
                al_bool((head(xao_parse_program("(def f (x) (match x (_ (a . b))))")) is None)) and
                (
                    al_bool((head(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))")) is None)) and
                    (
                        al_bool((head(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))")) is None)) and
                        al_bool((head(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))")) is None))
                    )
                )
            )
        )
    ), "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"), xao_st_report("rev4-cli-imported-macro-dotted-arg", head(o11), "a resolved imported macro may take dotted data"), xao_st_report("rev6-reverted-custom-law-stats", cs_ok, "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0"))

# Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
# macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
# !caps: (!io !fs !exec !try)
def xao_st_test_r2_fixes(laws, tmp_dir):
    _w1 = write_file(
        xao_path_join(tmp_dir, "o12vmm.aln"),
        "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
    )
    secret = xao_path_join(tmp_dir, "o12secret.aln")
    _w2 = write_file(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n")
    _c1 = sys_exec(["/bin/chmod", "000", secret], "")
    rd_ok = al_eq(al_at(xa_try((lambda : read_file(secret))), 0), sym("ok"))
    pf = xao_parse_program_file(secret, None)
    lf = xao_load_laws_file(secret)
    f7_ok = (
        rd_ok
        if al_truthy(rd_ok)
        else (
            al_bool((head(pf) is None)) and
            (
                al_equal(tail(pf), ("cannot read file: " + secret)) and
                (al_bool((head(lf) is None)) and al_equal(tail(lf), ("cannot read file: " + secret)))
            )
        )
    )
    _c2 = sys_exec(["/bin/chmod", "600", secret], "")
    par_src = ("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n" + "(def a2 ((x i64)) -> i64 (fx* x 8))\n" + "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n" + "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n" + "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n")
    par_exp = [
        [sym("defmacro"), sym("idm"), [sym("x")], sym("x")],
        [sym("def"), sym("a1"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [sym("def"), sym("p1"), [sym("x")], [sym("idm"), [sym("fx+"), 1, 2]]],
        [
            sym("def"),
            sym("a2"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fxshl"), sym("x"), 3]
        ],
        [
            sym("module"),
            sym("m"),
            [sym("export"), sym("p2"), sym("a3")],
            [sym("def"), sym("p2"), [sym("x")], [sym("idm"), sym("x")]],
            [sym("def"), sym("a3"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), 0]
        ],
        [sym("def"), sym("a4"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [sym("def"), sym("p3"), None, [sym("idm"), 7]],
        [sym("def"), sym("a5"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 1]],
        [sym("def"), sym("a6"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [sym("def"), sym("p4"), [sym("x")], [sym("idm"), [sym("fx*"), sym("x"), 4]]]
    ]
    par_p = xao_parse_program(par_src)
    par_ok = (
        (
            (
                lambda of, sv, _cr:
                    (
                        al_equal(of, par_exp) and
                        (al_bool(al_num_eq(al_at(sv, 1), 6)) and al_bool(al_num_eq(al_at(sv, 2), 6)))
                    )
            )(*(xao_optimize_program_guarded(tail(par_p), laws, 4, 250, None, tmp_dir)))
            if (al_len(tail(par_p)) >= 8)
            else None
        )
        if al_truthy(head(par_p))
        else None
    )
    mm_forms = [
        [sym("defmacro"), sym("m"), [sym("x")], sym("x")],
        [sym("def"), sym("f"), None, [sym("m"), 1]],
        [
            sym("module"),
            sym("m"),
            [sym("def"), sym("g"), None, [sym("m"), 2]],
            [sym("def"), sym("h"), None, 3]
        ]
    ]
    mm_macros = map_put({}, sym("m"), True)
    mm_ok = (
        lambda pforms, _n:
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda kf, ksv, kcr:
                                            (
                                                al_equal(kf, mm_forms) and
                                                (
                                                    al_bool(al_num_eq(al_at(ksv, 1), 0)) and
                                                    (al_bool(al_num_eq(al_at(ksv, 2), 0)) and al_bool((kcr is None)))
                                                )
                                            )
                                    )(*(xao_guard_keep_all(mm_forms)))
                                    if (head(xao_mg_restore_loop(mm_forms, xao_append_fast(pforms, [[sym("def"), sym("extra"), None, 1]]), mm_macros, None)) is None)
                                    else None
                                )
                                if (head(xao_mg_restore_loop(mm_forms, [
                                    head(pforms),
                                    nth(1, pforms),
                                    [sym("module"), sym("n"), [sym("def"), sym("g"), None, 1], [sym("def"), sym("h"), None, 3]]
                                ], mm_macros, None)) is None)
                                else None
                            )
                            if (head(xao_mg_restore_loop(mm_forms, [head(pforms), nth(1, pforms), [sym("module"), sym("m"), [sym("def"), sym("g"), None, 1]]], mm_macros, None)) is None)
                            else None
                        )
                        if (head(xao_mg_restore_loop(mm_forms, tail(pforms), mm_macros, None)) is None)
                        else None
                    )
                    if al_equal(tail(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)), mm_forms)
                    else None
                )
                if al_truthy(head(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)))
                else None
            )
    )(*(xao_mg_protect_loop(mm_forms, mm_macros, None, 0)))
    return xao_all_pass(xao_st_kept_guarded("r2-f1-vec-pvec-tag", "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-struct-tag", "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-adt-tag-const-fold", "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))", tmp_dir, laws), xao_st_kept_guarded("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))", tmp_dir, laws), xao_st_check_guarded("r2-f1-vec-other-slots-still-opt", "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))", [
        [
            sym("def"),
            sym("f"),
            [[sym("y"), sym("i64")]],
            [
                sym("list"),
                [sym("vec"), [sym("quote"), sym("__pvec")], sym("y"), 2, 3, 4],
                [sym("vec"), sym("y"), [sym("fxshl"), sym("y"), 1]]
            ]
        ]
    ], 1, tmp_dir, laws), xao_st_kept("r2-f2-and-true-kept", [sym("and"), True, sym("x")], laws), xao_st_kept("r2-f2-or-false-kept", [sym("or"), None, sym("x")], laws), xao_st_kept("r2-f2-and-false-kept", [sym("and"), None, sym("x")], laws), xao_st_kept("r2-f2-or-true-kept", [sym("or"), True, sym("x")], laws), xao_st_kept("r2-f2-car-cons-kept", [sym("car"), [sym("cons"), "bad", 0]], laws), xao_st_kept("r2-f2-cdr-cons-kept", [sym("cdr"), [sym("cons"), 0, "bad"]], laws), xao_st_kept("r2-f2-append-nil-kept", [sym("append"), None, [sym("list"), 1]], laws), xao_st_kept("r2-f2-generic-fold-kept", [sym("list"), [sym("+"), 1, 2], [sym("-"), 0, 5], [sym("*"), 62, 65536]], laws), xao_st_kept("r2-f2-if-mixed-kept", [
        sym("list"),
        [sym("if"), True, "s", 0],
        [sym("if"), True, True, 0],
        [sym("if"), None, 0, sym("two")],
        [sym("if"), True, 99999999999999999999, 1]
    ], laws), xao_st_check_opt("r2-f2-if-same-class-int", [sym("if"), True, 1, 2], 1, laws), xao_st_check_opt("r2-f2-if-same-class-str", [sym("if"), None, "a", "b"], "b", laws), xao_st_check_prog("r2-f2-typed-arith-kept", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))", [
        [
            sym("def"),
            sym("f"),
            [sym("c"), [sym("y"), sym("i64")]],
            [
                sym("if"),
                sym("c"),
                [
                    sym("list"),
                    [sym("string-length"), [sym("+"), sym("y"), 0]],
                    [sym("string-length"), [sym("*"), sym("y"), 1]],
                    [sym("string-length"), [sym("-"), sym("y"), sym("y")]],
                    [sym("string-length"), [sym("-"), [sym("+"), sym("y"), 1], 1]]
                ],
                7
            ]
        ]
    ], laws), xao_st_check_prog("r2-f2-if-fix-vars", "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("x")
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("len"), "ab"]],
        [sym("def"), sym("h"), [[sym("x"), sym("i64")], sym("z")], [sym("if"), True, sym("x"), sym("z")]]
    ], laws), xao_st_report("r2-f2-verifier-rejects-narrowing", (
        (
            (
                (
                    xao_verify_rewrite([sym("fx+"), 1, 2], 3, [[[sym("fx+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], laws)
                    if al_truthy(xao_verify_rewrite([sym("if"), True, 1, 2], 1, [[[sym("if"), True, 1, 2], 1, sym("if-true"), sym("fwd")]], laws))
                    else None
                )
                if (xao_verify_rewrite([sym("if"), True, "s", 0], "s", [[[sym("if"), True, "s", 0], "s", sym("if-true"), sym("fwd")]], laws) is None)
                else None
            )
            if (xao_verify_rewrite([sym("+"), 1, 2], 3, [[[sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], laws) is None)
            else None
        )
        if (xao_verify_rewrite([sym("car"), [sym("cons"), 1, 2]], 1, [[[sym("car"), [sym("cons"), 1, 2]], 1, sym("car-cons"), sym("fwd")]], laws) is None)
        else None
    ), "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"), xao_st_report("r2-f3-vector-macro-args", (
        (
            (
                al_bool((head(xao_parse_program("(def f () `#(,(foo (->>))))")) is None))
                if al_truthy(head(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))")))
                else None
            )
            if al_truthy(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))")))
            else None
        )
        if al_truthy(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))")))
        else None
    ), "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"), xao_st_report("r2-f4-dotted-float-tails", (
        (
            (
                (
                    (
                        (
                            (
                                head(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"))
                                if al_truthy(head(xao_parse_program("(def f () (quote (a . 1.5)))")))
                                else None
                            )
                            if (head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)")) is None)
                            else None
                        )
                        if (head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)")) is None)
                        else None
                    )
                    if (head(xao_parse_program("(def f () (quasiquote a . 1.5))")) is None)
                    else None
                )
                if (head(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))")) is None)
                else None
            )
            if (head(xao_parse_program("(def f () `(a (unquote b . 1.5)))")) is None)
            else None
        )
        if (head(xao_parse_program("(def f () (quote a . 1.5))")) is None)
        else None
    ), "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"), xao_st_kept_guarded("r2-f5-ext-vector-macro-generator", "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_kept_guarded("r2-f5-local-vector-macro-generator", "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws), xao_st_report("r2-f6-single-cap-slot", (
        (
            (
                (
                    head(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"))
                    if al_truthy(head(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))")))
                    else None
                )
                if al_truthy(head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)")))
                else None
            )
            if (head(xao_parse_program("(def f () -> i64 !io (->>) 42)")) is None)
            else None
        )
        if (head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)")) is None)
        else None
    ), "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"), xao_st_report("r2-f7-unreadable-inputs", f7_ok, (
        "running as a user who can read mode-000 files; clean-error path not exercised"
        if al_truthy(rd_ok)
        else "unreadable --file and --laws inputs give a clean cannot-read error"
    )), xao_st_report("r2-f8-parallel-lockstep-restore", par_ok, "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"), xao_st_report("r2-f8-restore-mismatch-fails-closed", mm_ok, "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms"))

# Self-test review round 3: the declared-return root exception (cancel-demo in plain and Lean-cert mode, no exception
# without a plain matching return type or below the root), trivial dropped if branches, and the run_verify live module.
# !caps: (!io !fs !exec !try)
def xao_st_test_r3_root(laws, tmp_dir):
    cd_src = "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))"
    cd_exp = [
        [
            sym("def"),
            sym("cancel-demo"),
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("x")
        ]
    ]
    cd_p = xao_parse_program(cd_src)
    cd_lean_ok = (
        (
            lambda of, sv, cr:
                (
                    (
                        (
                            xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_cancel_demo_sound")
                            if al_num_eq(al_at(sv, 2), 1)
                            else None
                        )
                        if al_num_eq(al_at(sv, 1), 1)
                        else None
                    )
                    if al_equal(of, cd_exp)
                    else None
                )
        )(*(xao_optimize_program_guarded(tail(cd_p), laws, 4, 250, True, tmp_dir)))
        if al_truthy(head(cd_p))
        else None
    )
    oc_src = ("(def factor-demo ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" + "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" + "(def strength-demo ((x i64)) -> i64 (fx* x 8))\n" + "(def dead-branch-demo ((c bool) (x i64) (y i64)) -> i64 (+ (if t x y) (if c y y)))\n" + "(def let-demo ((x i64) (y i64)) -> i64 (let* ((a (+ x 0)) (b (fx* a 4))) (- (+ b y) y)))\n" + "(def strict-let-demo (x) (let ((a (car x))) (if a 1 1)))\n")
    oc_p = xao_parse_program(oc_src)
    oc_lean = (
        (
            lambda _of, sv, cr:
                (
                    xao_emit_lean_proof_text(cr, laws)
                    if (al_num_eq(al_at(sv, 1), 6) and al_num_eq(al_at(sv, 2), 6))
                    else ""
                )
        )(*(xao_optimize_program_guarded(tail(oc_p), laws, 4, 250, True, tmp_dir)))
        if al_truthy(head(oc_p))
        else ""
    )
    oc_thm_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xao_str_contains_p(oc_lean, "(by exact isFixRes_evalFxShl _ _)")
                                    if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_strict_let_demo_sound"))
                                    else None
                                )
                                if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_let_demo_sound"))
                                else None
                            )
                            if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_dead_branch_demo_sound"))
                            else None
                        )
                        if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_strength_demo_sound"))
                        else None
                    )
                    if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_cancel_demo_sound"))
                    else None
                )
                if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_factor_demo_sound"))
                else None
            )
            if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_cert_steps_certified"))
            else None
        )
        if al_truthy(xao_str_contains_p(oc_lean, "theorem opt_cert_laws_certified"))
        else None
    )
    iv = map_put(map_put({}, sym("x"), sym("fix")), sym("y"), sym("fix"))
    lm = xao_build_law_map(laws)
    st1 = [[[sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), sym("sub-add-cancel"), sym("fwd")]]
    st2 = [[[sym("list"), [sym("+"), sym("x"), 0]], [sym("list"), sym("x")], sym("add-zero-r"), sym("fwd")]]
    vk_ok = (
        (
            (
                (
                    (
                        al_bool((xao_verify_chain_loop_k([sym("+"), 1, 2], 3, [[[sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], lm, None, {}, iv, sym("str")) is None))
                        if al_truthy(xao_verify_chain_loop_k([sym("+"), 1, 2], 3, [[[sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]], lm, None, {}, iv, sym("i64")))
                        else None
                    )
                    if (xao_verify_chain_loop_k([sym("list"), [sym("+"), sym("x"), 0]], [sym("list"), sym("x")], st2, lm, None, {}, iv, sym("i64")) is None)
                    else None
                )
                if (xao_verify_chain_loop_k([sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), st1, lm, None, {}, iv, sym("str")) is None)
                else None
            )
            if (xao_verify_chain_loop_k([sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), st1, lm, None, {}, iv, None) is None)
            else None
        )
        if al_truthy(xao_verify_chain_loop_k([sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")], sym("x"), st1, lm, None, {}, iv, sym("i64")))
        else None
    )
    return xao_all_pass(xao_st_check_guarded("r3-root-cancel-demo", cd_src, cd_exp, 1, tmp_dir, laws), xao_st_report("r3-root-cancel-demo-lean", cd_lean_ok, "cancel-demo rewritten and certified (opt_cancel_demo_sound) in Lean-cert mode"), xao_st_kept_guarded("r3-root-no-return-type", "(def cancel-demo ((x i64) (y i64)) (- (+ x y) y))", tmp_dir, laws), xao_st_kept_guarded("r3-root-mismatched-type", "(def cancel-demo ((x i64) (y i64)) -> str (- (+ x y) y))", tmp_dir, laws), xao_st_kept_guarded("r3-root-excluded-defs", ("(def f1 ((x i64) (y i64)) -> i64 1 (- (+ x y) y)) (def (f2 a) ((x i64) (y i64) (z a)) -> i64 (- (+ x y) y))" + " (def f3 ((x i64) (y i64)) -> i64 (ensures (> result 0)) (- (+ x y) y))" + " (def f4 ((x i64) (y i64)) -> (i64 (> result 0)) (- (+ x y) y)) (def f5 ((x i64) (y i64)) -> bool (- (+ x y) y))"), tmp_dir, laws), xao_st_check_guarded("r3-root-forms", ("(def a () -> i64 (+ 1 2)) (def b ((x i64)) -> int (car (cons x 0))) (def c () -> string (and t \"s\"))" + " (def e () -> symbol (car (cons (quote q) 0))) (def g ((x i64)) -> fixnum (* x 1))"), [
        [sym("def"), sym("a"), None, sym("->"), sym("i64"), 3],
        [sym("def"), sym("b"), [[sym("x"), sym("i64")]], sym("->"), sym("int"), sym("x")],
        [sym("def"), sym("c"), None, sym("->"), sym("string"), "s"],
        [sym("def"), sym("e"), None, sym("->"), sym("symbol"), [sym("quote"), sym("q")]],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("fixnum"), sym("x")]
    ], 5, tmp_dir, laws), xao_st_check_text("r3-root-float", "(def d () -> float (or nil 1.5)) (def k () -> f64 (+ 1.5 0))", "(def d nil -> float 1.5)\n\n(def k nil -> f64 (+ 1.5 0))\n", laws), xao_st_kept_guarded("r3-root-kept-cases", ("(def a () (+ 1 2)) (def b () -> str (+ 1 2)) (def c ((x i64) (y i64)) -> i64 (car (cons x (fx+ y 1))))" + " (def d ((x i64)) -> i64 (if t x \"s\")) (def e ((x i64) (c bool)) -> i64 (if c (+ x 0) x))" + " (def f ((x i64)) -> i64 (list (+ x 0))) (def g () -> i64 (car (cons 1 undefined-var)))"), tmp_dir, laws), xao_st_report("r3-root-verifier", vk_ok, "root narrowing and generic folds verify only on the whole expression with the declared class; nested narrowing never"), xao_st_kept_guarded("r3-if-drop-trivial", "(def f () (if t 1 (fx+ undefined 1))) (def g ((x i64)) (if nil (fx+ x 1) 5))", tmp_dir, laws), xao_st_report("r3-live-module-8-theorems", oc_thm_ok, "run_verify live module: rewritten=6 verified=6 with all 8 required theorems and a direct fx closure guard"), (
        xao_st_report("r3-live-module-lean-kernel", None, "no certificate emitted")
        if al_num_eq(al_len(oc_lean), 0)
        else xao_st_lean_kernel_check_named("r3-live-module-lean-kernel", oc_lean, tmp_dir)
    ))

# Locate a trusted Lean 4 executable like alien-verify does (PATH hit, else an owner-verified ~/.local or ~/.elan
# install); nil when absent.
# !caps: (!fs-ro !exec)
def xao_st_probe_lean():
    sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi"
    ex = sys_exec(["/bin/sh", "-c", sh_cmd], "")
    out = nth(1, ex)
    if ((al_len(out) > 0) and al_num_eq(al_at(out, 0), 47) and al_truthy(xao_executable_p(out))):
        return out
    else:
        return None

# bench/verify/alien_opt_rules.lean of the checkout this binary was built in, or nil.
# !caps: (!fs-ro !exec)
def xao_st_rules_file():
    ex = sys_exec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "")
    path = nth(1, ex)
    cand = (
        xao_path_join(xao_dirname(xao_dirname(path)), "bench/verify/alien_opt_rules.lean")
        if (al_num_eq(head(ex), 0) and (al_len(path) > 0) and al_num_eq(al_at(path, 0), 47))
        else None
    )
    if ((not (cand is None)) and al_truthy(xao_regular_file_p(cand))):
        return cand
    else:
        return None

# Kernel-check an emitted certificate with lean against the checkout's alien_opt_rules.lean ([SKIP] without lean or
# the rules file): build the rules olean in tmp-dir, then require exit 0 and no sorry.
# !caps: (!io !fs !exec !try)
def xao_st_lean_kernel_check(lean_txt, tmp_dir):
    return xao_st_lean_kernel_check_named("opt-e2e-lean-kernel", lean_txt, tmp_dir)

# xao-st-lean-kernel-check reporting under a given test name (each call uses its own scratch subdirectory).
# !caps: (!io !fs !exec !try)
def xao_st_lean_kernel_check_named(name, lean_txt, tmp_dir):
    lean = xao_st_probe_lean()
    rules = xao_st_rules_file()
    if (lean is None):
        print(("[SKIP] " + name + ": lean not found"))
        return True
    elif (rules is None):
        print(("[SKIP] " + name + ": bench/verify/alien_opt_rules.lean not found"))
        return True
    else:
        ldir = xao_path_join(tmp_dir, ("leanchk-" + name))
        _m = sys_mkdir(ldir)
        rl = xao_path_join(ldir, "alien_opt_rules.lean")
        _w1 = write_file(rl, read_file(rules))
        c1 = sys_exec([lean, "-R", ldir, "-o", xao_path_join(ldir, "alien_opt_rules.olean"), rl], "")
        cp = xao_path_join(ldir, "cert.lean")
        _w2 = write_file(cp, lean_txt)
        c2 = (
            sys_exec(["/bin/sh", "-c", "LEAN_PATH=\"$1\" exec \"$2\" \"$3\"", "sh", ldir, lean, cp], "")
            if al_num_eq(head(c1), 0)
            else c1
        )
        out = nth(1, c2)
        ok = (
            al_bool(al_num_eq(head(c1), 0)) and
            (al_bool(al_num_eq(head(c2), 0)) and al_bool((not al_truthy(xao_str_contains_p(out, "sorry")))))
        )
        return xao_st_report(name, ok, (
            "Lean-mode certificate kernel-checked (exit 0, no sorry)"
            if al_truthy(ok)
            else ("lean exit " + str(head(c1)) + "/" + str(head(c2)) + " " + (out if (al_len(out) < 300) else al_sub(out, 0, 300)))
        ))

# E2E parity in Lean-certificate mode: the cert-mode output compiles and runs like the original, the type-narrowing
# cases get no theorem, and the certificate kernel-checks with lean when it is installed.
# !caps: (!io !fs !exec !try)
def xao_st_test_opt_e2e_lean(laws, tmp_dir):
    comp = xao_resolve_compiler()
    if (comp is None):
        return xao_st_report("opt-e2e-lean-parity", None, "alien-compiler binary not found")
    else:
        src = ("(def fold ((x i64)) -> i64 (fx+ (fx* x 8) (fx+ 2 3)))\n" + "(def dead ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" + "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" + "(def fold3 () -> i64 (+ 1 2))\n" + "(def n1 ((c bool)) (if c (+ (if t t 0) 1) 7))\n" + "(def n2 (c) (if c (string-length (car (cons 5 0))) 7))\n" + "(def n3 (c (y i64)) (if c (string-length (+ y 0)) 7))\n" + "(def main () (list (fold 5) (dead 1 2) (cancel-demo 3 4) (fold3) (n1 nil) (n2 nil) (n3 nil 2)))\n")
        pres = xao_parse_program(src)
        if (head(pres) is None):
            return xao_st_report("opt-e2e-lean-parity", None, tail(pres))
        else:
            oforms, sv, cr = xao_optimize_program_guarded(tail(pres), laws, 4, 250, True, tmp_dir)
            lean_txt = xao_emit_lean_proof_text(cr, laws)
            sp = xao_path_join(tmp_dir, "lean-e2e-orig.aln")
            op = xao_path_join(tmp_dir, "lean-e2e-opt.aln")
            sb = xao_path_join(tmp_dir, "lean-e2e-orig.elf")
            ob = xao_path_join(tmp_dir, "lean-e2e-opt.elf")
            _w1 = write_file(sp, src)
            _w2 = write_file(op, xao_format_out(oforms))
            c1 = sys_exec(
                [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", sp, "--out-elf", sb],
                ""
            )
            c2 = sys_exec(
                [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
                ""
            )
            r1 = (sys_exec([sb, "--call", "main"], "") if al_num_eq(head(c1), 0) else [1, ""])
            r2 = (sys_exec([ob, "--call", "main"], "") if al_num_eq(head(c2), 0) else [1, ""])
            par = (
                al_bool(al_num_eq(head(c1), 0)) and
                (
                    al_bool(al_num_eq(head(c2), 0)) and
                    (
                        al_bool(al_num_eq(head(r1), 0)) and
                        (al_bool(al_num_eq(head(r2), 0)) and al_equal(nth(1, r1), nth(1, r2)))
                    )
                )
            )
            thm = (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_n1_sound")))) and
                                (
                                    al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_n2_sound")))) and
                                    al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_n3_sound"))))
                                )
                            )
                            if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_fold3_sound"))
                            else None
                        )
                        if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_cancel_demo_sound"))
                        else None
                    )
                    if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_dead_sound"))
                    else None
                )
                if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_fold_sound"))
                else None
            )
            ok = (
                (
                    (al_bool(al_num_eq(al_at(sv, 1), 4)) and al_bool(al_num_eq(al_at(sv, 2), 4)))
                    if al_truthy(thm)
                    else None
                )
                if al_truthy(par)
                else None
            )
            return (
                xao_st_lean_kernel_check(lean_txt, tmp_dir)
                if al_truthy(xao_st_report("opt-e2e-lean-parity", ok, ("cert-mode rewritten=" + str(al_at(sv, 1)) + " verified=" + str(al_at(sv, 2)) + (" parity=EXACT" if al_truthy(par) else " parity=MISMATCH") + ("" if al_truthy(thm) else " theorems=WRONG"))))
                else None
            )

# E2E parity for one program: compile the source and its guarded-optimized print-back with the sibling compiler, run
# main in both, and require the same compile and run exit codes and the same output.
# !caps: (!io !fs !exec !try)
def xao_st_e2e_pair(comp, tmp_dir, tag, src, laws):
    pres = xao_parse_program(src)
    if (head(pres) is None):
        return cons(None, (tag + ": " + tail(pres)))
    else:
        oforms, sv, _cr = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, tmp_dir)
        sp = xao_path_join(tmp_dir, (tag + "-orig.aln"))
        op = xao_path_join(tmp_dir, (tag + "-opt.aln"))
        sb = xao_path_join(tmp_dir, (tag + "-orig.elf"))
        ob = xao_path_join(tmp_dir, (tag + "-opt.elf"))
        _w1 = write_file(sp, src)
        _w2 = write_file(op, xao_format_out(oforms))
        c1 = sys_exec(
            [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", sp, "--out-elf", sb],
            ""
        )
        c2 = sys_exec(
            [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
            ""
        )
        if (not al_num_eq(head(c1), 0)):
            return cons(None, (tag + ": original failed to compile"))
        elif (not al_num_eq(head(c2), 0)):
            return cons(None, (tag + ": optimized output failed to compile"))
        else:
            r1 = sys_exec([sb, "--call", "main"], "")
            r2 = sys_exec([ob, "--call", "main"], "")
            if (al_num_eq(head(r1), head(r2)) and al_equal(nth(1, r1), nth(1, r2))):
                return cons(True, (tag + " rewritten=" + str(al_at(sv, 1))))
            else:
                return cons(
                    None,
                    (tag + ": run mismatch " + str(head(r1)) + "/" + str(head(r2)) + " " + format_sexp(nth(1, r1)) + " vs " + format_sexp(nth(1, r2)))
                )

# Run every e2e parity program, stopping at the first mismatch; returns (ok . detail).
# !caps: (!io !fs !exec !try)
def xao_st_e2e_pairs(comp, tmp_dir, items, laws):
    if (items is None):
        return cons(True, "")
    else:
        r = xao_st_e2e_pair(comp, tmp_dir, head(head(items)), tail(head(items)), laws)
        if al_truthy(head(r)):
            return xao_st_e2e_pairs(comp, tmp_dir, tail(items), laws)
        else:
            return r

# E2E parity for the OPT-1..9 and review-round reproducers: original and optimized programs behave identically when
# compiled.
# !caps: (!io !fs !exec !try)
def xao_st_test_opt_e2e(laws, tmp_dir):
    comp = xao_resolve_compiler()
    if (comp is None):
        return xao_st_report("opt-e2e-parity", None, "alien-compiler binary not found")
    else:
        main_src = ("(defmacro mym (x) (list (quote quote) x))\n" + "(defmacro idm (x) x)\n" + "(defmacro mylist (a . rest) `(list ,a ,@rest))\n" + "(defmacro quote-it (x) (list (quote quote) x))\n" + "(def requires (s) !io (print s) nil)\n" + "(def o1a (and) ((if t and and) 10 20))\n" + "(def o1b (if) ((if t if if) 10 20))\n" + "(def o1c (progn) ((if t progn progn) 10 20))\n" + "(def o1d (or) ((if t or or) 10 20))\n" + "(def o1e (values) ((if t values values) 10 20))\n" + "(def o1f (let) ((if t let let) 10 20))\n" + "(def o1g (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))\n" + "(def o1i (if) ((car (cons if 0)) 10 20))\n" + "(def o1h (c g h) ((if c (car (cons g 0)) h) 10 20))\n" + "(def o2a () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)\n" + "(def o2b (->) (if t -> ->))\n" + "(def o3a (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))\n" + "(def o3b (:when) !actors (progn (send (self) 1) (recv-match (_ (if t :when :when) nil 42) (_ 99))))\n" + "(def o6a (k) (case k (quote (mym (fx+ 1 2))) (else 0)))\n" + "(module A (export f) (def f (x) (idm (+ x 1))))\n" + "(def __xao-kept (n) (+ n 100))\n" + "(module B (export f) (def f (x) (__xao-kept 0)))\n" + "(import B :as b)\n" + "(def o8a (x) `(,x . 1))\n" + "(def main () (!io !actors)\n" + "  (list (o1a (lambda (a b) (+ a b))) (o1b (lambda (a b) (+ a b 30))) (o1c (lambda (a b) (+ a b)))\n" + "        (o1d (lambda (a b) (+ a b))) (o1e (lambda (a b) (+ a b))) (o1f (lambda (a b) (+ a b)))\n" + "        (o1g nil) (o1h t (lambda (a b) (- a b)) nil) (o1i (lambda (a b) (+ a b 30)))\n" + "        (o2a) (o2b 5) (o3a 0) (o3b 0)\n" + "        (o6a (quote quote)) (b/f 5) (o8a 42) (mylist 1 2 3) (quote-it (->>))))\n")
        items = [
            cons("o-main", main_src),
            cons("o-cap", "(def !io () (/ 1 0))\n(def f () (if t (!io) (!io)) 42)\n(def main () (f))\n"),
            cons(
                "o-arrow",
                "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)\n(def main () (f (lambda (x) x) 5))\n"
            ),
            cons("o-arrow2", "(def f (-> i64 x) (if t -> ->) i64 x)\n(def main () (f 1 2 \"s\"))\n"),
            cons(
                "o-strict",
                "(defmacro gen-fx () (quote (def fx* (a b) 999)))\n(gen-fx)\n(def f ((x i64)) -> i64 (fx* x 8))\n(def main () (f 42))\n"
            ),
            cons("o-type", "(def type ((x i64)) -> i64 (fx* x 8))\n(def main () (type 42))\n"),
            cons(
                "o-modens",
                ("(def ensures (x) (+ x 1000))\n(module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x))))\n" + "(import M :as m)\n(def main () (m/f 5))\n")
            ),
            cons(
                "o-lambda",
                ("(def apply2 ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n" + "(def k (c) (let ((g (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n" + "(def m (c) (let ((g (car (cons (lambda (x y) x) 0)))) (g 1 2)))\n" + "(def h (c) (apply2 (if c (lambda (x y) x) (lambda (x y) x))))\n" + "(def e (c) (let (((g (fn (i64 i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n" + "(def q (c) (funcall (car (cons (lambda (x y) x) 0)) 1 2))\n" + "(def p (c) !try (xa-try (if c (lambda () 1) (lambda () 1))))\n" + "(def main () !try (list (k nil) (m nil) (h nil) (e nil) (q nil) (p nil)))\n")
            ),
            cons(
                "o-dotted",
                ("(defmacro car-of-pair (p) (list (quote quote) (car p)))\n" + "(def f (t) (->> 1 t))\n" + "(def g (x) (match x ((quote (1 . 2)) 42) (_ 0)))\n" + "(def main () (list (car-of-pair (1 . 2)) (case (quote (1 . 2)) (((1 . 2)) 42) (else 0)) (f (lambda (x) (+ x 10))) (g (cons 1 2))))\n")
            ),
            cons(
                "r2-vec",
                ("(data myadt (mk (x i64)))\n(struct box (x str))\n(def take-vec ((v (vec any))) -> i64 (len v))\n" + "(def f1 () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))\n" + "(def f2 () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))\n" + "(def f3 () (take-vec (vec (fx+ 4416359 1) 1)))\n" + "(def main () (list (f1) (f2) (f3)))\n")
            ),
            cons("r2-narrow-a", "(def f ((c bool)) (if c (+ (if t t 0) 1) 7))\n(def main () (f nil))\n"),
            cons(
                "r2-narrow-b",
                "(def f ((c bool)) (if c (let ((tmp (if t t 0))) (let (((x i64) tmp)) (+ x 1))) 7))\n(def main () (f nil))\n"
            ),
            cons(
                "r2-narrow-c",
                ("(def two ((x i64) (y i64)) -> i64 x)\n(def apply1 ((g (fn (i64) i64))) -> i64 (g 1))\n" + "(def f (c) (if c (apply1 (if t two nil)) 7))\n(def main () (f nil))\n")
            ),
            cons(
                "r2-narrow-d",
                "(def apply1 ((x i64)) -> i64 (+ x 1))\n(def f (c) (if c (apply1 (car (cons \"bad\" 0))) 7))\n(def main () (f nil))\n"
            ),
            cons(
                "r2-narrow-e",
                "(def g ((x i64)) -> i64 x)\n(def f (c (x i64)) (if c ((if t (+ x 1) g) 1) 7))\n(def main () (f nil 5))\n"
            ),
            cons(
                "r2-narrow-arith",
                "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (- 0 5))) 7))\n(def main () (f nil 2))\n"
            ),
            cons(
                "r3-root",
                ("(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" + "(def fold3 () -> i64 (+ 1 2))\n(def cc ((x i64)) -> int (car (cons x 0)))\n" + "(def ss () -> string (or nil \"s\"))\n(def apply-o ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n" + "(def no-ret ((y i64)) (+ y 0))\n" + "(def main () (list (cancel-demo 5 7) (fold3) (cc 9) (ss) (apply-o cancel-demo) (no-ret 4)))\n")
            ),
            cons(
                "r3-root-untyped",
                ("(def h ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" + "(def mism ((x i64) (y i64)) -> str (- (+ x y) y))\n" + "(def f (c) (if c (string-length (no-ret 1)) (h 2 3)))\n(def no-ret ((y i64)) (+ y 0))\n" + "(def main () (list (f nil) (h 4 5)))\n")
            ),
            cons(
                "r2-vecscan",
                ("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x))))\n" + "(gen-mac)\n(def f () `#(,(mym (->>))))\n(def main () (f))\n")
            )
        ]
        r = xao_st_e2e_pairs(comp, tmp_dir, items, laws)
        return xao_st_report("opt-e2e-parity", head(r), (
            "OPT-1..9 and review-round reproducers: identical exit codes and output after optimization"
            if al_truthy(head(r))
            else tail(r)
        ))

# Self-test W8 optimizer regressions: lambda arrow hijack guard, Lean unusedVariables option, unbound if-same
# condition, and struct/ADT type names that shadow a builtin without naming any runtime value.
# !caps: (!io !fs !try)
def xao_st_test_w8_fixes(laws, tmp_dir):
    lam_src1 = "(def f ((-> i64) (str i64)) (funcall (lambda () (if t -> ->) str 42)))"
    lam_src2 = "(def f ((-> i64) (i64 i64)) (!io !dyn) (let ((list (lambda (v) (print v) (cons v nil)))) (funcall (lambda () (if t -> ->) (list i64) (list 1)))))"
    lam_src3 = "(def f ((-> i64) (str i64) (n i64)) (funcall (lambda () (if t -> ->) str (fx+ n 0))))"
    lam_exp3 = [
        [
            sym("def"),
            sym("f"),
            [[sym("->"), sym("i64")], [sym("str"), sym("i64")], [sym("n"), sym("i64")]],
            [
                sym("funcall"),
                [sym("lambda"), None, [sym("if"), True, sym("->"), sym("->")], sym("str"), sym("n")]
            ]
        ]
    ]
    r1 = (
        (
            xao_st_check_prog("w8-opt1-lambda-arrow-tail-opt", lam_src3, lam_exp3, laws)
            if al_truthy(xao_st_kept_guarded("w8-opt1-lambda-arrow-drop-call", lam_src2, tmp_dir, laws))
            else None
        )
        if al_truthy(xao_st_kept_guarded("w8-opt1-lambda-arrow-hijack", lam_src1, tmp_dir, laws))
        else None
    )
    unused_src = "(def (eff-f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 !e (fx+ n 0))\n(def f ((x (? i64)) (n i64)) -> i64 (fx+ n 0))\n"
    unused_p = xao_parse_program(unused_src)
    unused_lean = (
        (
            lambda _of, sv, cr:
                (
                    xao_emit_lean_proof_text(cr, laws)
                    if (al_num_eq(al_at(sv, 1), 2) and al_num_eq(al_at(sv, 2), 2))
                    else ""
                )
        )(*(xao_optimize_program_guarded(tail(unused_p), laws, 4, 250, True, tmp_dir)))
        if al_truthy(head(unused_p))
        else ""
    )
    r2 = xao_st_report("w8-opt2-lean-unused-vars-option", (
        (
            xao_str_contains_p(unused_lean, "theorem opt_f_sound")
            if al_truthy(xao_str_contains_p(unused_lean, "theorem opt_eff_f_sound"))
            else None
        )
        if al_truthy(xao_str_contains_p(unused_lean, "set_option linter.unusedVariables false"))
        else None
    ), "Lean cert emits set_option linter.unusedVariables false for unused params")
    undef_src1 = "(def f () -> i64 (if undefined-var 42 42))"
    undef_src2 = "(def f () -> i64 (if (numberp undefined-var) 42 42))"
    bound_src = "(def f ((c bool)) -> i64 (if c 42 42))"
    bound_exp = [[sym("def"), sym("f"), [[sym("c"), sym("bool")]], sym("->"), sym("i64"), 42]]
    r3 = (
        (
            xao_st_check_prog("w8-opt3-if-same-bound-var", bound_src, bound_exp, laws)
            if al_truthy(xao_st_kept_guarded("w8-opt3-if-same-undef-in-pred", undef_src2, tmp_dir, laws))
            else None
        )
        if al_truthy(xao_st_kept_guarded("w8-opt3-if-same-undef-var", undef_src1, tmp_dir, laws))
        else None
    )
    ty_src1 = "(struct Pt (x i64))\n(def f () -> i64 (if Pt 1 1))"
    ty_src2 = "(data Opt (None) (Some (v i64)))\n(def f () -> i64 (if (numberp Opt) 1 1))"
    ty_src3 = "(module Q (struct Pt (x i64)))\n(def f () -> i64 (if q/Pt 1 1))"
    ty_src4 = "(module M (export Pt) (struct Pt (x i64)) (def h (x) x))\n(import M)\n(def f () -> i64 (if Pt 1 1))"
    ty_src5 = "(module M (struct Pt (x i64)) (def h (x) x))\n(import M :only (Pt))\n(def f () -> i64 (if Pt 1 1))"
    bnd_src1 = "(struct Pt (x i64))\n(def f (Pt) -> i64 (if Pt 1 1))"
    bnd_exp1 = [
        [sym("struct"), sym("pt"), [sym("x"), sym("i64")]],
        [sym("def"), sym("f"), [sym("pt")], sym("->"), sym("i64"), 1]
    ]
    bnd_src2 = "(data Opt (None) (Some (v i64)))\n(def f () -> i64 (if None 1 1))"
    bnd_exp2 = [
        [sym("data"), sym("opt"), [sym("none")], [sym("some"), [sym("v"), sym("i64")]]],
        [sym("def"), sym("f"), None, sym("->"), sym("i64"), 1]
    ]
    bnd_src3 = "(module M (export h) (def h () 1))\n(import M)\n(def f () -> i64 (if h 1 1))"
    bnd_exp3 = [
        [sym("module"), sym("m"), [sym("export"), sym("h")], [sym("def"), sym("h"), None, 1]],
        [sym("import"), sym("m")],
        [sym("def"), sym("f"), None, sym("->"), sym("i64"), 1]
    ]
    r4 = (
        (
            (
                (
                    (
                        (
                            (
                                xao_st_check_guarded("w8-opt4-exported-defun-bound", bnd_src3, bnd_exp3, 1, tmp_dir, laws)
                                if al_truthy(xao_st_check_prog("w8-opt4-data-variant-bound", bnd_src2, bnd_exp2, laws))
                                else None
                            )
                            if al_truthy(xao_st_check_prog("w8-opt4-struct-param-bound", bnd_src1, bnd_exp1, laws))
                            else None
                        )
                        if al_truthy(xao_st_kept_guarded("w8-opt4-only-imported-type-name", ty_src5, tmp_dir, laws))
                        else None
                    )
                    if al_truthy(xao_st_kept_guarded("w8-opt4-exported-type-name", ty_src4, tmp_dir, laws))
                    else None
                )
                if al_truthy(xao_st_kept_guarded("w8-opt4-mod-qualified-type-name", ty_src3, tmp_dir, laws))
                else None
            )
            if al_truthy(xao_st_kept_guarded("w8-opt4-if-same-data-type-name-in-pred", ty_src2, tmp_dir, laws))
            else None
        )
        if al_truthy(xao_st_kept_guarded("w8-opt4-if-same-struct-type-name", ty_src1, tmp_dir, laws))
        else None
    )
    return (((r4 if al_truthy(r3) else None) if al_truthy(r2) else None) if al_truthy(r1) else None)

# Self-test Wave-T9A support: (pid M), (or T1 T2 ...) unions, &rest (xs (list T)), return-type vs refinement split, purity, i64 law guards, and round-trip preservation.
# !caps: (!io !fs !try)
def xao_st_test_t9a(laws, tmp_dir):
    tp_a = map_put({}, "a", True)
    ep_e = map_put({}, "!e", True)
    t_types_ok = (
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
                                                                    al_bool((xao_type_expr_p_with(sym("or"), None, True) is None)) and
                                                                    (
                                                                        al_bool((xao_type_expr_p_with([sym("or")], None, True) is None)) and
                                                                        (
                                                                            al_bool((xao_type_expr_p_with([sym("or"), sym("i64")], None, True) is None)) and
                                                                            (
                                                                                al_bool((xao_type_expr_p_with([sym("or"), None, None], None, True) is None)) and
                                                                                (
                                                                                    al_bool((xao_type_expr_p_with([sym("or"), None, [sym("or"), None, None]], None, True) is None)) and
                                                                                    (
                                                                                        al_bool((xao_type_expr_p_with([sym("or"), sym("!vec"), sym("i64")], None, True) is None)) and
                                                                                        (
                                                                                            al_bool((xao_type_expr_p_with([sym("or"), sym("i64"), [sym("!vec"), sym("i64")]], None, True) is None)) and
                                                                                            (
                                                                                                al_bool((xao_type_expr_p_with([sym("or"), sym("i64"), [sym("or"), sym("str"), sym("!map")]], None, True) is None)) and
                                                                                                (
                                                                                                    al_bool((xao_type_expr_p_with([sym("or"), [sym("list"), None], sym("i64")], None, True) is None)) and
                                                                                                    (
                                                                                                        al_bool((xao_type_expr_p_with([sym("pid")], None, True) is None)) and
                                                                                                        (
                                                                                                            al_bool((xao_type_expr_p_with([sym("pid"), sym("i64"), sym("str")], None, True) is None)) and
                                                                                                            (
                                                                                                                al_bool((xao_type_expr_p_with([sym("pid"), None], None, True) is None)) and
                                                                                                                (
                                                                                                                    al_bool((xao_type_expr_p_with([sym("pid"), sym("!vec")], None, True) is None)) and
                                                                                                                    (
                                                                                                                        al_bool((xao_type_expr_p_with([sym("pid"), [sym("!vec"), sym("i64")]], None, True) is None)) and
                                                                                                                        (
                                                                                                                            al_bool((xao_type_expr_p_with([sym("pid"), [sym("or"), sym("!vec"), sym("i64")]], None, True) is None)) and
                                                                                                                            (
                                                                                                                                al_bool((xao_type_expr_p_with_eff([sym("or"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")], sym("str")], None, None, True) is None)) and
                                                                                                                                al_bool((xao_type_expr_p_with_eff([sym("pid"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], None, None, True) is None))
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                                if al_truthy(xao_type_expr_p_with_eff([sym("pid"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], None, ep_e, None))
                                                                else None
                                                            )
                                                            if al_truthy(xao_type_expr_p_with_eff([sym("or"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")], sym("str")], None, ep_e, None))
                                                            else None
                                                        )
                                                        if al_truthy(xao_type_expr_p_with([sym("or"), [sym("pid"), sym("i64")], sym("str")], None, None))
                                                        else None
                                                    )
                                                    if al_truthy(xao_type_expr_p_with([sym("or"), [sym("or"), sym("i64"), None], sym("str")], None, None))
                                                    else None
                                                )
                                                if al_truthy(xao_type_expr_p_with([sym("or"), None, sym("i64")], None, None))
                                                else None
                                            )
                                            if al_truthy(xao_type_expr_p_with([sym("or"), sym("i64"), None], None, None))
                                            else None
                                        )
                                        if al_truthy(xao_type_expr_p_with([sym("or"), [sym("or"), sym("i64"), sym("str")], sym("bool")], None, None))
                                        else None
                                    )
                                    if al_truthy(xao_type_expr_p_with([sym("or"), sym("i64"), sym("str"), sym("bool")], None, None))
                                    else None
                                )
                                if al_truthy(xao_type_expr_p_with([sym("or"), sym("i64"), sym("str")], None, None))
                                else None
                            )
                            if al_truthy(xao_type_expr_p_with([sym("pid"), sym("a")], tp_a, None))
                            else None
                        )
                        if al_truthy(xao_type_expr_p_with([sym("pid"), [sym("or"), sym("i64"), sym("str")]], None, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with([sym("pid"), sym("i64")], None, None))
                    else None
                )
                if al_truthy(xao_type_expr_p_with(sym("pid"), None, None))
                else None
            )
            if al_truthy(xao_builtin_type_ctor_p("or"))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("pid"))
        else None
    )
    r1 = xao_st_report("t9a-type-validation", t_types_ok, "(pid M) and (or T1 T2 ...) validation, nested or, (or T nil), and !unique/arity rejections")
    ret_ok = (
        al_equal(xao_split_ret_refinement_with([sym("or"), sym("i64"), sym("str")], None), cons([sym("or"), sym("i64"), sym("str")], None)) and
        (
            al_equal(xao_split_ret_refinement_with([sym("or"), sym("i64"), sym("str"), sym("bool")], None), cons([sym("or"), sym("i64"), sym("str"), sym("bool")], None)) and
            (
                al_equal(xao_split_ret_refinement_with([sym("or"), sym("i64"), None], None), cons([sym("or"), sym("i64"), None], None)) and
                (
                    al_equal(xao_split_ret_refinement_with([[sym("or"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]]], None), cons([sym("or"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]])) and
                    (
                        al_equal(xao_split_ret_refinement_with([sym("pid"), sym("i64")], None), cons([sym("pid"), sym("i64")], None)) and
                        (
                            al_equal(xao_split_ret_refinement_with([sym("pid"), [sym("list"), sym("i64")]], None), cons([sym("pid"), [sym("list"), sym("i64")]], None)) and
                            (
                                al_equal(xao_split_ret_refinement_with([sym("pid"), [sym("or"), sym("i64"), sym("str")]], None), cons([sym("pid"), [sym("or"), sym("i64"), sym("str")]], None)) and
                                (
                                    al_equal(xao_split_ret_refinement_with([sym("list"), [sym("or"), sym("i64"), sym("str")]], None), cons([sym("list"), [sym("or"), sym("i64"), sym("str")]], None)) and
                                    (
                                        al_equal(xao_split_ret_refinement_with([sym("option"), [sym("or"), sym("i64"), sym("str")]], None), cons([sym("option"), [sym("or"), sym("i64"), sym("str")]], None)) and
                                        (
                                            al_equal(xao_split_ret_refinement_with([[sym("pid"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]], None), cons([sym("pid"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) and
                                            (
                                                al_equal(xao_split_ret_refinement_with([sym("pid"), [sym("not"), [sym("null"), sym("result")]]], None), cons(sym("pid"), [sym("not"), [sym("null"), sym("result")]])) and
                                                (
                                                    al_equal(xao_split_ret_refinement_with([sym("pid"), [sym("or"), [sym("eq"), sym("result"), sym("p")], [sym("null"), sym("result")]]], None), cons(sym("pid"), [sym("or"), [sym("eq"), sym("result"), sym("p")], [sym("null"), sym("result")]])) and
                                                    (
                                                        al_equal(xao_split_ret_refinement_with([sym("list"), [sym("or"), [sym(">"), sym("x"), 0], [sym("<"), sym("x"), 10]]], None), cons(sym("list"), [sym("or"), [sym(">"), sym("x"), 0], [sym("<"), sym("x"), 10]])) and
                                                        (
                                                            al_equal(xao_split_ret_refinement_with([sym("i64"), [sym("or"), [sym(">"), sym("result"), 0], [sym("="), sym("result"), -1]]], None), cons(sym("i64"), [sym("or"), [sym(">"), sym("result"), 0], [sym("="), sym("result"), -1]])) and
                                                            (
                                                                al_bool((xao_user_struct_ret_p([sym("or"), sym("i64"), sym("str")]) is None)) and
                                                                (
                                                                    al_bool((xao_user_struct_ret_p([sym("pid"), sym("i64")]) is None)) and
                                                                    (
                                                                        al_bool((xao_user_struct_ret_p([[sym("or"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]]]) is None)) and
                                                                        (
                                                                            al_bool((not (head(xao_parse_program("(def f ((x i64)) -> (or i64 str) (->> x (+ 1)))")) is None))) and
                                                                            al_bool((head(xao_parse_program("(def f ((x i64)) -> ((or i64 str) (->>)) x)")) is None))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    r2 = xao_st_report("t9a-ret-union-vs-refinement", ret_ok, "-> (or i64 str) and -> (pid M) parsed as types, not refinements; true refinements preserved")
    params_ok = (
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
                                                                                        al_bool((xao_valid_lambda_form_p([
                                                                                            sym("lambda"),
                                                                                            [[sym("f"), [sym("or"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")], sym("str")]]],
                                                                                            sym("->"),
                                                                                            sym("i64"),
                                                                                            1
                                                                                        ]) is None))
                                                                                        if al_truthy(xao_valid_lambda_form_with_p([
                                                                                            sym("lambda"),
                                                                                            [
                                                                                                [sym("f"), [sym("or"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")], sym("str")]],
                                                                                                sym("&rest"),
                                                                                                [sym("xs"), [sym("list"), sym("i64")]]
                                                                                            ],
                                                                                            sym("->"),
                                                                                            sym("i64"),
                                                                                            1
                                                                                        ], ep_e))
                                                                                        else None
                                                                                    )
                                                                                    if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("pid"), sym("!vec")], sym("x")]) is None)
                                                                                    else None
                                                                                )
                                                                                if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("or"), sym("!vec"), sym("i64")], sym("x")]) is None)
                                                                                else None
                                                                            )
                                                                            if (xao_valid_lambda_form_p([sym("lambda"), [[sym("p"), [sym("pid"), sym("!vec")]]], sym("p")]) is None)
                                                                            else None
                                                                        )
                                                                        if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), [sym("or"), sym("!vec"), sym("i64")]]], sym("x")]) is None)
                                                                        else None
                                                                    )
                                                                    if (xao_valid_lambda_form_p([sym("lambda"), [sym("&rest"), [sym("xs"), [sym("list"), sym("!vec")]]], sym("xs")]) is None)
                                                                    else None
                                                                )
                                                                if (xao_valid_lambda_form_p([sym("lambda"), [sym("&rest"), [sym("xs"), sym("i64")]], sym("xs")]) is None)
                                                                else None
                                                            )
                                                            if (xao_valid_lambda_form_p([sym("lambda"), [sym("x"), sym("&rest")], sym("x")]) is None)
                                                            else None
                                                        )
                                                        if al_truthy(xao_valid_lambda_form_p([sym("lambda"), [sym("x"), sym("&rest"), sym("xs")], sym("xs")]))
                                                        else None
                                                    )
                                                    if al_truthy(xao_valid_lambda_form_p([
                                                        sym("lambda"),
                                                        [
                                                            [sym("p"), [sym("pid"), sym("i64")]],
                                                            sym("&rest"),
                                                            [sym("xs"), [sym("list"), [sym("pid"), sym("i64")]]]
                                                        ],
                                                        sym("->"),
                                                        [sym("pid"), sym("i64")],
                                                        sym("p")
                                                    ]))
                                                    else None
                                                )
                                                if al_truthy(xao_valid_lambda_form_p([
                                                    sym("lambda"),
                                                    [[sym("x"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("str")]]],
                                                    sym("->"),
                                                    [sym("or"), sym("i64"), sym("str")],
                                                    sym("x")
                                                ]))
                                                else None
                                            )
                                            if al_truthy((
                                                lambda ok, _fp, _rp:
                                                    al_bool((ok is None))
                                            )(*(xao_parse_params([sym("a"), sym("&rest"), [sym("xs"), [sym("list"), sym("i64"), sym("str")]]]))))
                                            else None
                                        )
                                        if al_truthy((
                                            lambda ok, _fp, _rp:
                                                al_bool((ok is None))
                                        )(*(xao_parse_params([sym("a"), sym("&rest"), [sym("xs"), [sym("list"), sym("!vec")]]]))))
                                        else None
                                    )
                                    if al_truthy((
                                        lambda ok, _fp, _rp:
                                            al_bool((ok is None))
                                    )(*(xao_parse_params([sym("a"), sym("&rest"), [sym("xs"), sym("i64")]]))))
                                    else None
                                )
                                if al_truthy((lambda ok, _fp, _rp: al_bool((ok is None)))(*(xao_parse_params([sym("&rest"), sym("&rest")]))))
                                else None
                            )
                            if al_truthy((
                                lambda ok, _fp, _rp:
                                    al_bool((ok is None))
                            )(*(xao_parse_params([sym("&rest"), sym("a"), sym("b")]))))
                            else None
                        )
                        if al_truthy((lambda ok, _fp, _rp: al_bool((ok is None)))(*(xao_parse_params([sym("a"), sym("&rest")]))))
                        else None
                    )
                    if al_truthy((
                        lambda ok, fp, rp:
                            (
                                (
                                    al_equal(fp, [[sym("p"), [sym("pid"), sym("i64")]]]) and
                                    al_equal(rp, [sym("xs"), sym("list")])
                                )
                                if al_truthy(ok)
                                else None
                            )
                    )(*(xao_parse_params([[sym("p"), [sym("pid"), sym("i64")]], sym("&rest"), [sym("xs"), sym("list")]]))))
                    else None
                )
                if al_truthy((
                    lambda ok, fp, rp:
                        ((al_equal(fp, [sym("a")]) and al_equal(rp, sym("xs"))) if al_truthy(ok) else None)
                )(*(xao_parse_params([sym("a"), sym("&rest"), sym("xs")]))))
                else None
            )
            if al_truthy((
                lambda ok, fp, rp:
                    (
                        (
                            al_bool((fp is None)) and
                            al_equal(rp, [sym("xs"), [sym("list"), [sym("or"), sym("i64"), sym("str")]]])
                        )
                        if al_truthy(ok)
                        else None
                    )
            )(*(xao_parse_params([sym("&rest"), [sym("xs"), [sym("list"), [sym("or"), sym("i64"), sym("str")]]]]))))
            else None
        )
        if al_truthy((
            lambda ok, fp, rp:
                (
                    (
                        al_equal(fp, [[sym("a"), sym("i64")]]) and
                        al_equal(rp, [sym("xs"), [sym("list"), sym("str")]])
                    )
                    if al_truthy(ok)
                    else None
                )
        )(*(xao_parse_params([[sym("a"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("str")]]]))))
        else None
    )
    imp_forms = tail(xao_parse_program(("(def pid-pass ((p (pid i64))) -> (pid i64) p)\n" + "(def rest-pure ((n i64) &rest (xs (list (or i64 str)))) -> i64 n)\n" + "(def actor-send ((p (pid i64)) (m i64)) !actors (send p m))\n" + "(def bad-rest ((n i64) &rest (xs i64)) n)\n")))
    imp_map = xao_find_impure_defuns(imp_forms)
    pure_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool((xao_pure_expr_p([sym("bind"), [[sym("x"), [sym("or"), sym("!vec"), sym("i64")]]], sym("q"), sym("x")]) is None)) and
                                    (
                                        al_bool((xao_pure_expr_p([sym("bind"), [[sym("p"), [sym("pid"), sym("!vec")]]], sym("q"), sym("p")]) is None)) and
                                        (
                                            al_bool((xao_pure_expr_p([sym("send"), sym("p"), 1]) is None)) and
                                            (
                                                al_bool((xao_pure_expr_p([sym("recv")]) is None)) and
                                                (
                                                    al_bool((xao_pure_expr_p([sym("recv-match"), [sym("m"), sym("m")]]) is None)) and
                                                    (
                                                        al_bool((xao_pure_expr_p([sym("spawn"), sym("worker"), 0]) is None)) and
                                                        (
                                                            al_bool((xao_pure_expr_p([sym("self")]) is None)) and
                                                            (
                                                                al_bool((xao_pure_expr_p([sym("lambda"), [[sym("p"), [sym("pid"), sym("!vec")]]], sym("p")]) is None)) and
                                                                (
                                                                    al_bool((xao_pure_expr_p([sym("lambda"), [sym("x"), sym("&rest")], sym("x")]) is None)) and
                                                                    (
                                                                        al_bool((not (sym("pid-pass") in imp_map))) and
                                                                        (
                                                                            al_bool((not (sym("rest-pure") in imp_map))) and
                                                                            (al_bool((sym("actor-send") in imp_map)) and al_bool((sym("bad-rest") in imp_map)))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                                if al_truthy(xao_pure_expr_p([
                                    sym("bind"),
                                    [[sym("x"), [sym("or"), sym("i64"), sym("str")]], [sym("p"), [sym("pid"), sym("i64")]]],
                                    sym("q"),
                                    [sym("list"), sym("x"), sym("p")]
                                ]))
                                else None
                            )
                            if al_truthy(xao_pure_expr_p([
                                sym("let"),
                                [
                                    [[sym("x"), [sym("or"), sym("i64"), sym("str")]], 1],
                                    [[sym("p"), [sym("pid"), sym("i64")]], sym("q")]
                                ],
                                [sym("list"), sym("x"), sym("p")]
                            ]))
                            else None
                        )
                        if al_truthy(xao_pure_expr_p([
                            sym("lambda"),
                            [[sym("n"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("i64")]]],
                            sym("->"),
                            [sym("list"), sym("i64")],
                            sym("xs")
                        ]))
                        else None
                    )
                    if al_truthy(xao_pure_expr_p([
                        sym("lambda"),
                        [[sym("x"), [sym("or"), sym("i64"), sym("str")]]],
                        sym("->"),
                        [sym("or"), sym("i64"), sym("str")],
                        sym("x")
                    ]))
                    else None
                )
                if al_truthy(xao_pure_expr_p([
                    sym("lambda"),
                    [[sym("p"), [sym("pid"), sym("i64")]]],
                    sym("->"),
                    [sym("pid"), sym("i64")],
                    sym("p")
                ]))
                else None
            )
            if al_truthy(xao_pure_expr_p([sym("list"), sym("p"), sym("q")]))
            else None
        )
        if al_truthy(xao_pure_expr_p([sym("pidp"), sym("p")]))
        else None
    )
    r3 = xao_st_report("t9a-params-lambda-purity", (pure_ok if al_truthy(params_ok) else None), (
        "&rest params, lambda forms, pure (pid M)/union/rest values, and impure actor ops classified"
        if (al_truthy(params_ok) and al_truthy(pure_ok))
        else ("params=" + str(params_ok) + " pure=" + str(pure_ok))
    ))
    law_src = ("(def u-union ((x (or i64 str))) (list (fx+ x 0) (fx* x 1) (fx* x 0) (fx* x 8) (fx- x x) (+ x 0)))\n" + "(def u-opt ((x (or i64 nil))) (list (fx+ x 0) (fx* x 8)))\n" + "(def u-pid ((p (pid i64))) (list (fx+ p 0) (fx* p 8) (fx* p 0)))\n" + "(def u-pid-bare ((p pid)) (list (fx+ p 0) (fx* p 8)))\n" + "(def u-let () (let (((x (or i64 str)) 5)) (list (fx+ x 0) (fx* x 8))))\n" + "(def u-lam () (lambda ((x (or i64 str)) (p (pid i64))) -> (or i64 str) (list (fx+ x 0) (fx* x 8) (fx* p 8))))\n" + "(def u-bind ((q (pid i64))) (bind ((x (or i64 str)) (p (pid i64))) (values 5 q) (list (fx+ x 0) (fx* x 8) (fx* p 8))))\n" + "(def u-setq ((x (or i64 str))) (progn (setq x 5) (fx* x 8)))\n" + "(def ok-i64 ((x i64) (u (or i64 str)) (p (pid i64))) -> (or i64 str) (if (null u) (fx+ x 0) (fx* x 8)))\n" + "(def ok-rest ((n i64) &rest (xs (list i64))) -> i64 (if (null xs) (fx+ n 0) (fx* n 8)))\n" + "(def keep-rest-var ((n i64) &rest (xs (list i64))) (fx* xs 8))\n" + "(def bad-def-union ((x (or !vec i64)) (n i64)) -> i64 (fx+ n 0))\n" + "(def bad-def-pid ((p (pid !vec)) (n i64)) -> i64 (fx+ n 0))\n" + "(def bad-def-rest ((n i64) &rest (xs i64)) -> i64 (fx+ n 0))\n")
    law_exp = [
        [
            sym("def"),
            sym("u-union"),
            [[sym("x"), [sym("or"), sym("i64"), sym("str")]]],
            [
                sym("list"),
                [sym("fx+"), sym("x"), 0],
                [sym("fx*"), sym("x"), 1],
                [sym("fx*"), sym("x"), 0],
                [sym("fx*"), sym("x"), 8],
                [sym("fx-"), sym("x"), sym("x")],
                [sym("+"), sym("x"), 0]
            ]
        ],
        [
            sym("def"),
            sym("u-opt"),
            [[sym("x"), [sym("or"), sym("i64"), None]]],
            [sym("list"), [sym("fx+"), sym("x"), 0], [sym("fx*"), sym("x"), 8]]
        ],
        [
            sym("def"),
            sym("u-pid"),
            [[sym("p"), [sym("pid"), sym("i64")]]],
            [sym("list"), [sym("fx+"), sym("p"), 0], [sym("fx*"), sym("p"), 8], [sym("fx*"), sym("p"), 0]]
        ],
        [
            sym("def"),
            sym("u-pid-bare"),
            [[sym("p"), sym("pid")]],
            [sym("list"), [sym("fx+"), sym("p"), 0], [sym("fx*"), sym("p"), 8]]
        ],
        [
            sym("def"),
            sym("u-let"),
            None,
            [
                sym("let"),
                [[[sym("x"), [sym("or"), sym("i64"), sym("str")]], 5]],
                [sym("list"), [sym("fx+"), sym("x"), 0], [sym("fx*"), sym("x"), 8]]
            ]
        ],
        [
            sym("def"),
            sym("u-lam"),
            None,
            [
                sym("lambda"),
                [[sym("x"), [sym("or"), sym("i64"), sym("str")]], [sym("p"), [sym("pid"), sym("i64")]]],
                sym("->"),
                [sym("or"), sym("i64"), sym("str")],
                [sym("list"), [sym("fx+"), sym("x"), 0], [sym("fx*"), sym("x"), 8], [sym("fx*"), sym("p"), 8]]
            ]
        ],
        [
            sym("def"),
            sym("u-bind"),
            [[sym("q"), [sym("pid"), sym("i64")]]],
            [
                sym("bind"),
                [[sym("x"), [sym("or"), sym("i64"), sym("str")]], [sym("p"), [sym("pid"), sym("i64")]]],
                [sym("values"), 5, sym("q")],
                [sym("list"), [sym("fx+"), sym("x"), 0], [sym("fx*"), sym("x"), 8], [sym("fx*"), sym("p"), 8]]
            ]
        ],
        [
            sym("def"),
            sym("u-setq"),
            [[sym("x"), [sym("or"), sym("i64"), sym("str")]]],
            [sym("progn"), [sym("setq"), sym("x"), 5], [sym("fx*"), sym("x"), 8]]
        ],
        [
            sym("def"),
            sym("ok-i64"),
            [
                [sym("x"), sym("i64")],
                [sym("u"), [sym("or"), sym("i64"), sym("str")]],
                [sym("p"), [sym("pid"), sym("i64")]]
            ],
            sym("->"),
            [sym("or"), sym("i64"), sym("str")],
            [sym("if"), [sym("null"), sym("u")], sym("x"), [sym("fxshl"), sym("x"), 3]]
        ],
        [
            sym("def"),
            sym("ok-rest"),
            [[sym("n"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("i64")]]],
            sym("->"),
            sym("i64"),
            [sym("if"), [sym("null"), sym("xs")], sym("n"), [sym("fxshl"), sym("n"), 3]]
        ],
        [
            sym("def"),
            sym("keep-rest-var"),
            [[sym("n"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("i64")]]],
            [sym("fx*"), sym("xs"), 8]
        ],
        [
            sym("def"),
            sym("bad-def-union"),
            [[sym("x"), [sym("or"), sym("!vec"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("bad-def-pid"),
            [[sym("p"), [sym("pid"), sym("!vec")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("bad-def-rest"),
            [[sym("n"), sym("i64")], sym("&rest"), [sym("xs"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ]
    ]
    law_prog_ok = xao_st_check_prog("t9a-law-guards-prog", law_src, law_exp, laws)
    lmap = xao_build_law_map(laws)
    iv_nonint = map_put(map_put({}, sym("u"), sym("non-int")), sym("n"), sym("fix"))
    ver_ok = (
        (
            (
                xao_verify_one_step_ctx([
                    sym("lambda"),
                    [[sym("x"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("str")]]],
                    sym("->"),
                    [sym("or"), sym("i64"), sym("str")],
                    [sym("fx+"), sym("n"), 0]
                ], [
                    sym("lambda"),
                    [[sym("x"), sym("i64")], sym("&rest"), [sym("xs"), [sym("list"), sym("str")]]],
                    sym("->"),
                    [sym("or"), sym("i64"), sym("str")],
                    sym("n")
                ], sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_nonint)
                if al_truthy(xao_verify_one_step_ctx([sym("fx*"), sym("n"), 8], [sym("fxshl"), sym("n"), 3], sym("fxmul-8-r"), sym("fwd"), lmap, None, {}, iv_nonint))
                else None
            )
            if (xao_verify_one_step_ctx([sym("fx+"), sym("u"), 0], sym("u"), sym("fxadd-zero-r"), sym("fwd"), lmap, None, {}, iv_nonint) is None)
            else None
        )
        if (xao_verify_one_step_ctx([sym("fx*"), sym("u"), 8], [sym("fxshl"), sym("u"), 3], sym("fxmul-8-r"), sym("fwd"), lmap, None, {}, iv_nonint) is None)
        else None
    )
    r4 = xao_st_report("t9a-law-guards-and-verifier", (ver_ok if al_truthy(law_prog_ok) else None), "i64 laws blocked on union/pid/rest vars, active on plain i64, verifier consistent")
    rt_src = ("(type msg-t (or i64 str))\n" + "(struct box-t (val (or i64 str)) (dst (pid msg-t)))\n" + "(data ev-t (ping (p (pid i64))) (val-ev (v (or i64 str nil))))\n" + "(def rt-fn ((n i64) (p (pid msg-t)) &rest (xs (list (or i64 str)))) -> (or i64 str) (let (((u (or i64 str)) \"ok\")) (bind ((v (or i64 str)) (q (pid msg-t))) (values u p) (funcall (lambda ((k i64) &rest (ys (list i64))) -> (or i64 str) (if (null ys) v (fx+ n 0))) (fx+ n 0)))))\n")
    rt_exp = ("(type msg-t (or i64 str))\n\n" + "(struct box-t (val (or i64 str)) (dst (pid msg-t)))\n\n" + "(data ev-t (ping (p (pid i64))) (val-ev (v (or i64 str nil))))\n\n" + "(def rt-fn ((n i64) (p (pid msg-t)) &rest (xs (list (or i64 str)))) -> (or i64 str) (let (((u (or i64 str)) \"ok\")) (bind ((v (or i64 str)) (q (pid msg-t))) (values u p) (funcall (lambda ((k i64) &rest (ys (list i64))) -> (or i64 str) (if (null ys) v n)) n))))\n")
    rt_ok = xao_st_check_text("t9a-round-trip-text", rt_src, rt_exp, laws)
    cert_p = xao_parse_program(("(def cert-t9a ((n i64) (u (or i64 str)) (p (pid i64)) &rest (xs (list str))) -> i64 (fx+ n 0))\n" + "(def cert-t9a-let ((n i64)) -> i64 (let (((u (or i64 str)) 5)) (fx+ n 0)))\n"))
    cert_ok = (
        (
            lambda of, _sv, cr:
                (
                    lambda lean_txt:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    al_bool((not al_truthy(xao_str_contains_p(lean_txt, "p___rest"))))
                                                    if al_truthy(xao_str_contains_p(lean_txt, "(p_xs : OptVal)"))
                                                    else None
                                                )
                                                if al_truthy(xao_str_contains_p(lean_txt, "(p_p : OptVal)"))
                                                else None
                                            )
                                            if al_truthy(xao_str_contains_p(lean_txt, "(p_u : OptVal)"))
                                            else None
                                        )
                                        if al_truthy(xao_str_contains_p(lean_txt, "(p_n : BitVec 61)"))
                                        else None
                                    )
                                    if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_cert_t9a_let_sound"))
                                    else None
                                )
                                if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_cert_t9a_sound"))
                                else None
                            )
                            if al_equal(of, [
                                [
                                    sym("def"),
                                    sym("cert-t9a"),
                                    [
                                        [sym("n"), sym("i64")],
                                        [sym("u"), [sym("or"), sym("i64"), sym("str")]],
                                        [sym("p"), [sym("pid"), sym("i64")]],
                                        sym("&rest"),
                                        [sym("xs"), [sym("list"), sym("str")]]
                                    ],
                                    sym("->"),
                                    sym("i64"),
                                    sym("n")
                                ],
                                [
                                    sym("def"),
                                    sym("cert-t9a-let"),
                                    [[sym("n"), sym("i64")]],
                                    sym("->"),
                                    sym("i64"),
                                    [sym("let"), [[[sym("u"), [sym("or"), sym("i64"), sym("str")]], 5]], sym("n")]
                                ]
                            ])
                            else None
                        )
                )(xao_emit_lean_proof_text(cr, laws))
        )(*(xao_optimize_program_cert_ex(tail(cert_p), laws, 4, 250, True)))
        if al_truthy(head(cert_p))
        else None
    )
    r5 = xao_st_report("t9a-round-trip-and-lean-cert", (cert_ok if al_truthy(rt_ok) else None), "byte-identical annotation round-trip across def/lambda/let/bind/struct/data/type and Lean cert ok")
    adv_unit_ok = (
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
                                                            al_bool((xao_pure_expr_p([sym("let"), [[[sym("x"), [sym("or"), sym("!vec"), sym("i64")]], 1]], sym("x")]) is None)) and
                                                            (
                                                                al_bool((xao_pure_expr_p([sym("let"), [[[sym("p"), [sym("pid"), sym("!vec")]], sym("q")]], sym("p")]) is None)) and
                                                                (
                                                                    al_bool((xao_pure_expr_p([sym("let*"), [[[sym("x"), [sym("or"), None, None]], 1]], sym("x")]) is None)) and
                                                                    (
                                                                        al_bool((xao_pure_expr_p([sym("let"), [[[sym("&rest"), sym("i64")], 1]], 1]) is None)) and
                                                                        al_bool((xao_pure_expr_p([sym("let"), [[[sym("x"), sym("i64"), sym("extra")]], 1], sym("x")]) is None))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                        if al_truthy((
                                                            lambda ok, _fp, _rp:
                                                                ok
                                                        )(*(xao_parse_params([sym("_"), sym("_"), sym("&rest"), [sym("xs"), [sym("list"), sym("i64")]]]))))
                                                        else None
                                                    )
                                                    if (xao_valid_lambda_form_p([sym("lambda"), [sym("xs"), sym("&rest"), sym("xs")], sym("xs")]) is None)
                                                    else None
                                                )
                                                if al_truthy((
                                                    lambda ok, _fp, _rp:
                                                        al_bool((ok is None))
                                                )(*(xao_parse_params([sym("xs"), sym("&rest"), [sym("xs"), [sym("list"), sym("i64")]]]))))
                                                else None
                                            )
                                            if (xao_valid_lambda_form_p([sym("lambda"), [sym("a"), sym("&rest"), [True, [sym("list"), sym("i64")]]], sym("a")]) is None)
                                            else None
                                        )
                                        if al_truthy((
                                            lambda ok, _fp, _rp:
                                                al_bool((ok is None))
                                        )(*(xao_parse_params([sym("a"), sym("&rest"), True]))))
                                        else None
                                    )
                                    if al_equal(xao_split_ret_refinement_with([sym("option"), [sym("or"), sym("!vec"), sym("i64")]], None), cons([sym("option"), [sym("or"), sym("!vec"), sym("i64")]], None))
                                    else None
                                )
                                if al_equal(xao_split_ret_refinement_with([sym("pid"), [sym("or"), sym("!vec"), sym("i64")]], None), cons([sym("pid"), [sym("or"), sym("!vec"), sym("i64")]], None))
                                else None
                            )
                            if al_equal(xao_split_ret_refinement_with([sym("option"), [sym("result"), sym("i64"), sym("str")]], None), cons([sym("option"), [sym("result"), sym("i64"), sym("str")]], None))
                            else None
                        )
                        if al_equal(xao_split_ret_refinement_with([sym("list"), [sym("result"), sym("i64"), sym("str")]], None), cons([sym("list"), [sym("result"), sym("i64"), sym("str")]], None))
                        else None
                    )
                    if al_equal(xao_split_ret_refinement_with([sym("pid"), [sym("result"), sym("i64"), sym("str")]], None), cons([sym("pid"), [sym("result"), sym("i64"), sym("str")]], None))
                    else None
                )
                if al_truthy(xao_type_expr_p_with([sym("or"), [sym("result"), sym("i64"), sym("str")], None], None, True))
                else None
            )
            if al_truthy(xao_type_expr_p_with([sym("pid"), [sym("result"), sym("i64"), sym("str")]], None, True))
            else None
        )
        if al_truthy(xao_type_expr_p_with([sym("result"), sym("i64"), sym("str")], None, True))
        else None
    )
    adv_src = ("(type msg-t (or i64 str))\n" + "(def c1-compound ((u (or i64 str)) (p (pid i64)) &rest (xs (list (or i64 str)))) (list (fx* (let ((y u)) y) 8) (fx* (cond (t u)) 8) (fx* (match u (v v)) 8) (fx* (car xs) 8) (fx* (or u \"hi\") 8) (fx* (and t u) 8) (fx* (case 1 (1 p)) 8) (fx* (bind (a) u a) 8) (fx* (with-arena u) 8) (fx* (pidp p) 8) (fx* (list p) 8) (fx* 'foo 8)))\n" + "(def c2-alias ((c bool) (u (or i64 str)) (p (pid i64)) &rest xs) (list (let ((y u)) (fx* y 8)) (let* ((y p)) (fx* y 8)) (let ((y xs)) (fx* y 8)) (let ((y (if c u 5))) (fx* y 8)) (fx* xs 8) (lambda ((n i64) &rest ys) (fx* ys 8))))\n" + "(def c2-type-alias ((m msg-t)) (list (fx* m 8) (let (((k msg-t) 5)) (fx+ k 0))))\n" + "(def c2-match-setq ((u (or i64 str))) !actors (list (match u (v (fx* v 8))) (match u (u (fx* u 8))) (recv-match (m (fx* m 8))) (let ((y 5)) (setq y u) (fx* y 8))))\n" + "(def h1-result-param ((r (Result i64 str)) (n i64)) -> i64 (fx+ n 0))\n" + "(def h1-result-ret ((r (Result i64 str)) (n i64)) -> (Result i64 str) (Ok (fx+ 2 3)))\n" + "(def h2-bad1 ((n i64)) -> (pid (or !vec i64)) (fx+ n 0))\n" + "(def h2-bad2 ((n i64)) -> (list (or !vec i64)) (fx+ n 0))\n" + "(def h2-bad3 ((n i64)) -> (pid (or nil nil)) (fx+ n 0))\n" + "(def h2-bad4 ((n i64)) -> (pid (or i64)) (fx+ n 0))\n" + "(def h2-bad5 ((n i64)) -> (pid (or (fn (i64) i64 !e) str)) (fx+ n 0))\n" + "(def h2-bad6 ((n i64)) -> (Option (or !vec i64)) (fx+ n 0))\n" + "(def h3-bad-let ((n i64)) -> i64 (let (((x (or !vec i64)) 1)) (fx+ n 0)))\n")
    adv_exp = [
        [sym("type"), sym("msg-t"), [sym("or"), sym("i64"), sym("str")]],
        [
            sym("def"),
            sym("c1-compound"),
            [
                [sym("u"), [sym("or"), sym("i64"), sym("str")]],
                [sym("p"), [sym("pid"), sym("i64")]],
                sym("&rest"),
                [sym("xs"), [sym("list"), [sym("or"), sym("i64"), sym("str")]]]
            ],
            [
                sym("list"),
                [sym("fx*"), [sym("let"), [[sym("y"), sym("u")]], sym("y")], 8],
                [sym("fx*"), [sym("cond"), [True, sym("u")]], 8],
                [sym("fx*"), [sym("match"), sym("u"), [sym("v"), sym("v")]], 8],
                [sym("fx*"), [sym("car"), sym("xs")], 8],
                [sym("fx*"), [sym("or"), sym("u"), "hi"], 8],
                [sym("fx*"), [sym("and"), True, sym("u")], 8],
                [sym("fx*"), [sym("case"), 1, [1, sym("p")]], 8],
                [sym("fx*"), [sym("bind"), [sym("a")], sym("u"), sym("a")], 8],
                [sym("fx*"), [sym("with-arena"), sym("u")], 8],
                [sym("fx*"), [sym("pidp"), sym("p")], 8],
                [sym("fx*"), [sym("list"), sym("p")], 8],
                [sym("fx*"), [sym("quote"), sym("foo")], 8]
            ]
        ],
        [
            sym("def"),
            sym("c2-alias"),
            [
                [sym("c"), sym("bool")],
                [sym("u"), [sym("or"), sym("i64"), sym("str")]],
                [sym("p"), [sym("pid"), sym("i64")]],
                sym("&rest"),
                sym("xs")
            ],
            [
                sym("list"),
                [sym("let"), [[sym("y"), sym("u")]], [sym("fx*"), sym("y"), 8]],
                [sym("let*"), [[sym("y"), sym("p")]], [sym("fx*"), sym("y"), 8]],
                [sym("let"), [[sym("y"), sym("xs")]], [sym("fx*"), sym("y"), 8]],
                [sym("let"), [[sym("y"), [sym("if"), sym("c"), sym("u"), 5]]], [sym("fx*"), sym("y"), 8]],
                [sym("fx*"), sym("xs"), 8],
                [sym("lambda"), [[sym("n"), sym("i64")], sym("&rest"), sym("ys")], [sym("fx*"), sym("ys"), 8]]
            ]
        ],
        [
            sym("def"),
            sym("c2-type-alias"),
            [[sym("m"), sym("msg-t")]],
            [
                sym("list"),
                [sym("fx*"), sym("m"), 8],
                [sym("let"), [[[sym("k"), sym("msg-t")], 5]], [sym("fx+"), sym("k"), 0]]
            ]
        ],
        [
            sym("def"),
            sym("c2-match-setq"),
            [[sym("u"), [sym("or"), sym("i64"), sym("str")]]],
            sym("!actors"),
            [
                sym("list"),
                [sym("match"), sym("u"), [sym("v"), [sym("fx*"), sym("v"), 8]]],
                [sym("match"), sym("u"), [sym("u"), [sym("fx*"), sym("u"), 8]]],
                [sym("recv-match"), [sym("m"), [sym("fx*"), sym("m"), 8]]],
                [sym("let"), [[sym("y"), 5]], [sym("setq"), sym("y"), sym("u")], [sym("fx*"), sym("y"), 8]]
            ]
        ],
        [
            sym("def"),
            sym("h1-result-param"),
            [[sym("r"), [sym("result"), sym("i64"), sym("str")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        [
            sym("def"),
            sym("h1-result-ret"),
            [[sym("r"), [sym("result"), sym("i64"), sym("str")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("result"), sym("i64"), sym("str")],
            [sym("ok"), 5]
        ],
        [
            sym("def"),
            sym("h2-bad1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), sym("!vec"), sym("i64")]],
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("h2-bad2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("list"), [sym("or"), sym("!vec"), sym("i64")]],
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("h2-bad3"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), None, None]],
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("h2-bad4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), sym("i64")]],
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("h2-bad5"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")], sym("str")]],
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("h2-bad6"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("option"), [sym("or"), sym("!vec"), sym("i64")]],
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            sym("h3-bad-let"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("let"), [[[sym("x"), [sym("or"), sym("!vec"), sym("i64")]], 1]], [sym("fx+"), sym("n"), 0]]
        ]
    ]
    adv_prog_ok = xao_st_check_prog("t9a-adv-regressions-prog", adv_src, adv_exp, laws)
    res_imp_map = xao_find_impure_defuns(tail(xao_parse_program("(def h1-pure ((r (Result i64 str))) -> (Result i64 str) r)")))
    adv_imp_ok = al_bool((not (sym("h1-pure") in res_imp_map)))
    r6 = xao_st_report("t9a-adversarial-regressions", ((adv_imp_ok if al_truthy(adv_prog_ok) else None) if al_truthy(adv_unit_ok) else None), (
        "CRITICAL-1/2, HIGH-1/2/3, MEDIUM-1/2 regressions all verified"
        if (al_truthy(adv_unit_ok) and al_truthy(adv_prog_ok) and al_truthy(adv_imp_ok))
        else ("unit=" + str(adv_unit_ok) + " prog=" + str(adv_prog_ok) + " imp=" + str(adv_imp_ok))
    ))
    h2_src = ("(def (f !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 (let (((h (fn (i64) i64 !e)) g)) (fx+ n 0)))\n" + "(def (f2 !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 (fx* (let (((h (fn (i64) i64 !e)) g)) n) 8))\n" + "(def (f3 !e) ((g (fn (i64) i64 !e)) (n i64)) -> i64 (let* (((h (fn (i64) i64 !e)) g)) (fx+ n 0)))\n")
    h2_exp = [
        [
            sym("def"),
            [sym("f"), sym("!e")],
            [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("let"), [[[sym("h"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], sym("g")]], sym("n")]
        ],
        [
            sym("def"),
            [sym("f2"), sym("!e")],
            [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("fxshl"),
                [sym("let"), [[[sym("h"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], sym("g")]], sym("n")],
                3
            ]
        ],
        [
            sym("def"),
            [sym("f3"), sym("!e")],
            [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("let*"), [[[sym("h"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], sym("g")]], sym("n")]
        ]
    ]
    h2_p = xao_parse_program(h2_src)
    h2_ok = (
        (
            lambda of1, sv1, _cr1:
                (
                    lambda of2, sv2, cr2:
                        (
                            lambda lt:
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            xao_str_contains_p(lt, "theorem opt_f3_sound")
                                                            if al_truthy(xao_str_contains_p(lt, "theorem opt_f2_sound"))
                                                            else None
                                                        )
                                                        if al_truthy(xao_str_contains_p(lt, "theorem opt_f_sound"))
                                                        else None
                                                    )
                                                    if al_num_eq(al_at(sv2, 2), 3)
                                                    else None
                                                )
                                                if al_num_eq(al_at(sv2, 1), 3)
                                                else None
                                            )
                                            if al_num_eq(al_at(sv1, 1), 3)
                                            else None
                                        )
                                        if al_equal(of2, h2_exp)
                                        else None
                                    )
                                    if al_equal(of1, h2_exp)
                                    else None
                                )
                        )(xao_emit_lean_proof_text(cr2, laws))
                )(*(xao_optimize_program_cert_ex(tail(h2_p), laws, 4, 250, True)))
        )(*(xao_optimize_program_cert_ex(tail(h2_p), laws, 4, 250, None)))
        if al_truthy(head(h2_p))
        else None
    )
    h1_src = ("(def h1-a ((u (or i64 str))) (bind (x) (values u) (fx* x 8)))\n" + "(def h1-b ((p (pid i64))) (bind (x) (values p) (fx* x 8)))\n" + "(def h1-c ((u (or i64 str))) (mv-let (x) (values u) (fx* x 8)))\n" + "(def h1-d ((u (or i64 str)) (n i64)) (bind (x y) (values u n) (list (fx* x 8) (fx* y 8))))\n")
    h1_exp = [
        [
            sym("def"),
            sym("h1-a"),
            [[sym("u"), [sym("or"), sym("i64"), sym("str")]]],
            [sym("bind"), [sym("x")], [sym("values"), sym("u")], [sym("fx*"), sym("x"), 8]]
        ],
        [
            sym("def"),
            sym("h1-b"),
            [[sym("p"), [sym("pid"), sym("i64")]]],
            [sym("bind"), [sym("x")], [sym("values"), sym("p")], [sym("fx*"), sym("x"), 8]]
        ],
        [
            sym("def"),
            sym("h1-c"),
            [[sym("u"), [sym("or"), sym("i64"), sym("str")]]],
            [sym("mv-let"), [sym("x")], [sym("values"), sym("u")], [sym("fx*"), sym("x"), 8]]
        ],
        [
            sym("def"),
            sym("h1-d"),
            [[sym("u"), [sym("or"), sym("i64"), sym("str")]], [sym("n"), sym("i64")]],
            [
                sym("bind"),
                [sym("x"), sym("y")],
                [sym("values"), sym("u"), sym("n")],
                [sym("list"), [sym("fx*"), sym("x"), 8], [sym("fxshl"), sym("y"), 3]]
            ]
        ]
    ]
    h1_ok = xao_st_check_prog("t9a-r2-h1-bind-mv-prog", h1_src, h1_exp, laws)
    m1_src = ("(def ok-p ((x i64)) -> bool t)\n" + "(def m1-f ((p pid) (n i64)) -> (pid (or (ok-p n) (= n 0))) (progn (fx+ n 0) p))\n" + "(def m1-g ((p pid) (n i64)) -> (pid (or (ok-p n) (ok-p 1))) (progn (fx+ n 0) p))\n" + "(def m1-g2 ((p pid) (n i64)) -> (pid (or (ok-p n) (ok-p n))) (progn (fx+ n 0) p))\n" + "(def m1-h ((p pid)) -> (pid (or t)) p)\n")
    m1_exp = [
        [sym("def"), sym("ok-p"), [[sym("x"), sym("i64")]], sym("->"), sym("bool"), True],
        [
            sym("def"),
            sym("m1-f"),
            [[sym("p"), sym("pid")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), [sym("ok-p"), sym("n")], [sym("="), sym("n"), 0]]],
            [sym("progn"), sym("n"), sym("p")]
        ],
        [
            sym("def"),
            sym("m1-g"),
            [[sym("p"), sym("pid")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), [sym("ok-p"), sym("n")], [sym("ok-p"), 1]]],
            [sym("progn"), sym("n"), sym("p")]
        ],
        [
            sym("def"),
            sym("m1-g2"),
            [[sym("p"), sym("pid")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("pid"), [sym("or"), [sym("ok-p"), sym("n")], [sym("ok-p"), sym("n")]]],
            [sym("progn"), sym("n"), sym("p")]
        ],
        [
            sym("def"),
            sym("m1-h"),
            [[sym("p"), sym("pid")]],
            sym("->"),
            [sym("pid"), [sym("or"), True]],
            sym("p")
        ]
    ]
    m1_ok = xao_st_check_prog("t9a-r2-m1-or-pred-prog", m1_src, m1_exp, laws)
    m3_ok = (
        (
            (
                (
                    (
                        xao_st_check_prog("t9a-r2-m3f-cyclic-alias", "(type A B)\n(type B A)\n(def f ((n i64) (x A)) -> i64 (fx+ n 0))\n", [
                            [sym("type"), sym("a"), sym("b")],
                            [sym("type"), sym("b"), sym("a")],
                            [
                                sym("def"),
                                sym("f"),
                                [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
                                sym("->"),
                                sym("i64"),
                                [sym("fx+"), sym("n"), 0]
                            ]
                        ], laws)
                        if al_truthy(xao_st_check_prog("t9a-r2-m3e-bad-alias-arity", "(type U (or i64))\n(def f ((n i64)) -> i64 (fx+ n 0))\n", [
                            [sym("type"), sym("u"), [sym("or"), sym("i64")]],
                            [sym("def"), sym("f"), [[sym("n"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0]]
                        ], laws))
                        else None
                    )
                    if al_truthy(xao_st_check_prog("t9a-r2-m3d-bad-alias-nil-nil", "(type U (or nil nil))\n(def f ((n i64)) -> i64 (fx+ n 0))\n", [
                        [sym("type"), sym("u"), [sym("or"), None, None]],
                        [sym("def"), sym("f"), [[sym("n"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0]]
                    ], laws))
                    else None
                )
                if al_truthy(xao_st_check_prog("t9a-r2-m3c-reserved-pid-alias", "(type (pid a) (list a))\n(def f ((n i64) (p (pid i64))) -> i64 (fx+ n 0))\n", [
                    [sym("type"), [sym("pid"), sym("a")], [sym("list"), sym("a")]],
                    [
                        sym("def"),
                        sym("f"),
                        [[sym("n"), sym("i64")], [sym("p"), [sym("pid"), sym("i64")]]],
                        sym("->"),
                        sym("i64"),
                        [sym("fx+"), sym("n"), 0]
                    ]
                ], laws))
                else None
            )
            if al_truthy(xao_st_check_prog("t9a-r2-m3b-alias-rest-list", "(type StrList (list str))\n(def f ((n i64) &rest (xs StrList)) -> i64 !io (fx+ n 0))\n", [
                [sym("type"), sym("strlist"), [sym("list"), sym("str")]],
                [
                    sym("def"),
                    sym("f"),
                    [[sym("n"), sym("i64")], sym("&rest"), [sym("xs"), sym("strlist")]],
                    sym("->"),
                    sym("i64"),
                    sym("!io"),
                    sym("n")
                ]
            ], laws))
            else None
        )
        if al_truthy(xao_st_check_prog("t9a-r2-m3a-alias-uniq-reject", "(type UV (!vec i64))\n(def f ((n i64) (x (or i64 UV)) (p (pid UV))) -> i64 (fx+ n 0))\n", [
            [sym("type"), sym("uv"), [sym("!vec"), sym("i64")]],
            [
                sym("def"),
                sym("f"),
                [
                    [sym("n"), sym("i64")],
                    [sym("x"), [sym("or"), sym("i64"), sym("uv")]],
                    [sym("p"), [sym("pid"), sym("uv")]]
                ],
                sym("->"),
                sym("i64"),
                [sym("fx+"), sym("n"), 0]
            ]
        ], laws))
        else None
    )
    m4_l1_ok = (
        (
            (
                (
                    xao_st_check_prog("t9a-r2-l1-escaped-nil-reject", "(def f ((n i64) (x (or i64 |nil|))) -> i64 (fx+ n 0))\n", [
                        [
                            sym("def"),
                            sym("f"),
                            [[sym("n"), sym("i64")], [sym("x"), [sym("or"), sym("i64"), string_to_symbol("nil")]]],
                            sym("->"),
                            sym("i64"),
                            [sym("fx+"), sym("n"), 0]
                        ]
                    ], laws)
                    if al_truthy(xao_st_check_prog("t9a-r2-m4-nested-values-reject", "(def f ((n i64) (x (or i64 (values i64 str))) (p (pid (values i64 str)))) -> i64 (fx+ n 0))\n", [
                        [
                            sym("def"),
                            sym("f"),
                            [
                                [sym("n"), sym("i64")],
                                [sym("x"), [sym("or"), sym("i64"), [sym("values"), sym("i64"), sym("str")]]],
                                [sym("p"), [sym("pid"), [sym("values"), sym("i64"), sym("str")]]]
                            ],
                            sym("->"),
                            sym("i64"),
                            [sym("fx+"), sym("n"), 0]
                        ]
                    ], laws))
                    else None
                )
                if (xao_type_expr_p_with([sym("or"), sym("i64"), string_to_symbol("nil")], None, True) is None)
                else None
            )
            if (xao_type_expr_p_with([sym("pid"), [sym("values"), sym("i64"), sym("str")]], None, True) is None)
            else None
        )
        if (xao_type_expr_p_with([sym("or"), sym("i64"), [sym("values"), sym("i64"), sym("str")]], None, True) is None)
        else None
    )
    r7 = xao_st_report("t9a-round2-cross-tool-regressions", (
        (
            ((m4_l1_ok if al_truthy(m3_ok) else None) if al_truthy(m1_ok) else None)
            if al_truthy(h1_ok)
            else None
        )
        if al_truthy(h2_ok)
        else None
    ), (
        "HIGH-2, HIGH-1, MEDIUM-1, MEDIUM-3, MEDIUM-4, LOW-1 all verified"
        if (al_truthy(h2_ok) and
            al_truthy(h1_ok) and
            al_truthy(m1_ok) and
            al_truthy(m3_ok) and
            al_truthy(m4_l1_ok))
        else ("h2=" + str(h2_ok) + " h1=" + str(h1_ok) + " m1=" + str(m1_ok) + " m3=" + str(m3_ok) + " m4l1=" + str(m4_l1_ok))
    ))
    return (
        (
            (
                (((r7 if al_truthy(r6) else None) if al_truthy(r5) else None) if al_truthy(r4) else None)
                if al_truthy(r3)
                else None
            )
            if al_truthy(r2)
            else None
        )
        if al_truthy(r1)
        else None
    )

# R29 adversarial soundness regressions: quote arity, lambda totality, module/import visibility, case catch-all, and cert float arith.
# !caps: (!io !fs !try)
def xao_st_test_r29_soundness(laws, tmp_dir):
    _wext = write_file(
        xao_path_join(tmp_dir, "r29ext.aln"),
        "(module r29ext (export pub) (def pub () 1) (def priv () 2))\n"
    )
    ok_q2 = xao_st_kept_guarded("r29-quote-2arg-kept", "(def f () (if (quote 1 2) 1 1))", tmp_dir, laws)
    ok_q0 = xao_st_kept_guarded("r29-quote-0arg-kept", "(def f () (if (quote) 1 1))", tmp_dir, laws)
    ok_lam_tot = al_bool((xao_total_expr_p([sym("lambda"), [sym("x")], sym("unbound-r29")], {}, {}) is None))
    ok_lam_ver = al_bool((xao_verify_rewrite([sym("if"), [sym("lambda"), [sym("x")], sym("unbound-r29")], 1, 1], 1, [[[sym("if"), [sym("lambda"), [sym("x")], sym("unbound-r29")], 1, 1], 1, sym("if-same"), sym("fwd")]], laws) is None))
    ok_mod_priv = xao_st_kept_guarded("r29-mod-private-kept", "(module m (export a) (def a () 1) (def secret () 2)) (def f () (if m/secret 1 1))", tmp_dir, laws)
    ok_ext_as = xao_st_kept_guarded("r29-ext-alias-kept", "(import r29ext :as em) (def f () (if r29ext/priv 1 1)) (def g () (if r29ext/pub 1 1))", tmp_dir, laws)
    ok_imp_ord = xao_st_kept_guarded("r29-forward-import-kept", "(module m (export a) (def a () 1)) (def f () (if a 1 1)) (import m)", tmp_dir, laws)
    ok_no_exp = xao_st_kept_guarded("r29-no-export-mod-kept", "(module m (def secret () 2)) (import m) (def f () (if secret 1 1))", tmp_dir, laws)
    ok_case_ni = (
        al_bool((not al_truthy(xao_expr_may_be_non_int_p([sym("case"), sym("x"), [1, 5], [True, 6]], {}, map_put({}, sym("x"), sym("fix"))))))
        if al_truthy(xao_expr_may_be_non_int_p([sym("case"), sym("x"), [1, 5], [sym("otherwise"), 6]], {}, map_put({}, sym("x"), sym("fix"))))
        else None
    )
    ok_cert_fl = (
        al_bool((xao_cert_infer_pred([sym("+"), sym("a"), sym("b")], map_put(map_put({}, sym("a"), sym("total")), sym("b"), sym("total")), {}) is None)) and
        (
            al_eq(xao_cert_infer_pred([sym("+"), sym("a"), sym("b")], map_put(map_put({}, sym("a"), sym("int")), sym("b"), sym("int")), {}), sym("int")) and
            al_eq(xao_cert_infer_pred([sym("+"), sym("a"), sym("b")], map_put(map_put({}, sym("a"), sym("tint")), sym("b"), sym("tint")), {}), sym("tint"))
        )
    )
    ok_extra = xao_st_report("r29-totality-case-cert-guards", (
        ((ok_cert_fl if al_truthy(ok_case_ni) else None) if al_truthy(ok_lam_ver) else None)
        if al_truthy(ok_lam_tot)
        else None
    ), "lambda totality/verifier, case otherwise vs t non-int, and cert float + guard verified")
    return (
        (
            (
                (
                    ((ok_extra if al_truthy(ok_no_exp) else None) if al_truthy(ok_imp_ord) else None)
                    if al_truthy(ok_ext_as)
                    else None
                )
                if al_truthy(ok_mod_priv)
                else None
            )
            if al_truthy(ok_q0)
            else None
        )
        if al_truthy(ok_q2)
        else None
    )

# Execute the full internal optimizer self-test suite inside a pre-validated private scratch directory.
# !caps: (!io !fs !exec !try)
def xao_run_self_test_in(tmp_dir):
    t0 = sys_time_ns()
    laws = xao_builtin_laws()
    all_ok = xao_all_pass(xao_st_check_prog("greedy-trap-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("c"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("*"), sym("a"), [sym("+"), sym("b"), sym("c")]]
        ]
    ], laws), xao_st_check_prog("greedy-trap-cancel-r", "(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) y))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("x")
        ]
    ], laws), xao_st_check_prog("greedy-trap-cancel-comm", "(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) x))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("y")
        ]
    ], laws), xao_st_check_opt("strength-reduce-8", [sym("fx*"), sym("x"), 8], [sym("fxshl"), sym("x"), 3], laws), xao_st_check_opt("strength-reduce-4-l", [sym("fx*"), 4, sym("x")], [sym("fxshl"), sym("x"), 2], laws), xao_st_check_opt("dead-branch-same", [
        sym("let"),
        [[sym("c"), 1]],
        [sym("if"), sym("c"), [sym("+"), sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]]
    ], [sym("let"), [[sym("c"), 1]], [sym("+"), sym("a"), sym("b")]], laws), xao_st_check_opt("dead-branch-const", [sym("if"), True, 1, [sym("if"), None, 2, 3]], 1, laws), xao_st_check_prog("keep-reverse-copies", "(def f (a b) (reverse (reverse (list a b))))", [
        [
            sym("def"),
            sym("f"),
            [sym("a"), sym("b")],
            [sym("reverse"), [sym("reverse"), [sym("list"), sym("a"), sym("b")]]]
        ]
    ], laws), xao_st_kept("stream-fusion-car-cons-typed-any-kept", [sym("car"), [sym("cons"), [sym("append"), None, sym("xs")], sym("ys")]], laws), xao_st_check_opt("const-fold-fx", [sym("fx+"), [sym("fx*"), 3, 4], [sym("fx-"), 10, 5]], 17, laws), xao_st_kept("side-effect-mul-zero", [sym("*"), [sym("print"), 1], 0], laws), xao_st_kept("side-effect-if-same", [sym("if"), [sym("print"), 1], sym("a"), sym("a")], laws), xao_st_kept("side-effect-distrib", [sym("+"), [sym("*"), [sym("print"), 1], sym("b")], [sym("*"), [sym("print"), 1], sym("c")]], laws), xao_st_test_custom_laws(laws, tmp_dir), xao_st_test_tampered(laws), xao_st_e2e_parity(laws, tmp_dir), xao_st_test_soundness(laws), xao_st_test_emit_lean_proof(laws), xao_st_test_sprint234(laws), xao_st_test_parallel_parity(laws), xao_st_check_prog("par-let-no-ast-corrupt", "(def f () (par-let ((car (cons 1 2))) (let ((y 1)) y)))", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("par-let"), [[sym("car"), [sym("cons"), 1, 2]]], [sym("let"), [[sym("y"), 1]], sym("y")]]
        ]
    ], laws), xao_st_check_prog("par-let-shadow-intvar", "(def f ((x i64)) -> i64 (par-let ((x \"str\")) (+ x 0)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("par-let"), [[sym("x"), "str"]], [sym("+"), sym("x"), 0]]
        ]
    ], laws), xao_st_check_prog("par-let-shadow-plus", "(def f () (par-let ((+ (lambda (a b) 99))) (+ 1 2)))", [
        [
            sym("def"),
            sym("f"),
            None,
            [sym("par-let"), [[sym("+"), [sym("lambda"), [sym("a"), sym("b")], 99]]], [sym("+"), 1, 2]]
        ]
    ], laws), xao_st_check_prog("future-opt-preserve", "(def f ((x i64)) -> i64 (let ((a (future (/ 1 0))) (b (future (fx+ x 0)))) (force b)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("let"),
                [[sym("a"), [sym("future"), [sym("/"), 1, 0]]], [sym("b"), [sym("future"), sym("x")]]],
                [sym("force"), sym("b")]
            ]
        ]
    ], laws), xao_st_test_float_literals(laws), xao_st_test_reader_parity(laws), xao_st_test_encoding(laws), xao_st_check_prog("thread-last-opt-preserve", "(def f ((x i64)) -> i64 (->> x (+ 1) (* 2)))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("->>"), sym("x"), [sym("+"), 1], [sym("*"), 2]]
        ]
    ], laws), xao_st_check_prog("thread-last-nested-opaque", "(def f ((x int)) (+ 1 (->> x (+ 2 0)))) (def g ((x int)) (+ 1 (->> 5 (- x 0))))", [
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("int")]],
            [sym("+"), 1, [sym("->>"), sym("x"), [sym("+"), 2, 0]]]
        ],
        [
            sym("def"),
            sym("g"),
            [[sym("x"), sym("int")]],
            [sym("+"), 1, [sym("->>"), 5, [sym("-"), sym("x"), 0]]]
        ]
    ], laws), xao_st_check_prog("setq-in-quote-clause-kept", "(def s1 ((x i64) (k symbol)) (case k (quote (setq x \"boom\") (+ x 0)) (else 0))) (def s2 ((x i64)) (let ((quote (setq x \"boom\"))) (+ x 0))) (def s3 ((x i64)) (cond (quote (setq x \"boom\") (+ x 0)) (t 0))) (def s4 ((x i64) (k symbol)) (match k (quote (setq x \"boom\") (+ x 0))))", [
        [
            sym("def"),
            sym("s1"),
            [[sym("x"), sym("i64")], [sym("k"), sym("symbol")]],
            [
                sym("case"),
                sym("k"),
                [sym("quote"), [sym("setq"), sym("x"), "boom"], [sym("+"), sym("x"), 0]],
                [sym("else"), 0]
            ]
        ],
        [
            sym("def"),
            sym("s2"),
            [[sym("x"), sym("i64")]],
            [sym("let"), [[sym("quote"), [sym("setq"), sym("x"), "boom"]]], [sym("+"), sym("x"), 0]]
        ],
        [
            sym("def"),
            sym("s3"),
            [[sym("x"), sym("i64")]],
            [sym("cond"), [sym("quote"), [sym("setq"), sym("x"), "boom"], [sym("+"), sym("x"), 0]], [True, 0]]
        ],
        [
            sym("def"),
            sym("s4"),
            [[sym("x"), sym("i64")], [sym("k"), sym("symbol")]],
            [sym("match"), sym("k"), [sym("quote"), [sym("setq"), sym("x"), "boom"], [sym("+"), sym("x"), 0]]]
        ]
    ], laws), xao_st_test_macro_guard_and_laws(laws), xao_st_test_r5_r4_soundness(laws, tmp_dir), xao_st_test_w2c(laws, tmp_dir), xao_st_test_n07_import_soundness(laws, tmp_dir), xao_st_test_t7(laws, tmp_dir), xao_st_test_syntax_slots(laws, tmp_dir), xao_st_test_macro_guard_2(laws, tmp_dir), xao_st_test_redteam_fixes(laws, tmp_dir), xao_st_test_r2_fixes(laws, tmp_dir), xao_st_test_r3_root(laws, tmp_dir), xao_st_test_opt_e2e(laws, tmp_dir), xao_st_test_opt_e2e_lean(laws, tmp_dir), xao_st_test_w8_fixes(laws, tmp_dir), xao_st_test_t9a(laws, tmp_dir), xao_st_test_r29_soundness(laws, tmp_dir), (
        lambda bad_ver:
            (print(("  [" + ("PASS" if (bad_ver is None) else "FAIL") + "] thread-last-verify-reject")), al_bool((bad_ver is None)))[-1]
    )(xao_verify_one_step_ctx([sym("->>"), 5, [sym("-"), sym("x"), 0]], [sym("->>"), 5, sym("x")], "sub_zero_r", 0, xao_build_law_map(laws), {}, {}, map_put({}, sym("x"), True))))
    ms = xao_format_ms((sys_time_ns() - t0))
    print(("SELF-TEST " + ("ALL PASSED" if al_truthy(all_ok) else "FAILED") + " in " + ms + " ms"))
    if al_truthy(all_ok):
        return 0
    else:
        return 1

# --self-test-in is a hidden entry for the --self-test parent but is reachable by users, and the suite writes fixed file
# names into <dir>. Refuse unless <dir> is a real directory (not a symlink, no trailing-slash trick), owned by the
# invoking user, mode 0700 and empty; fail closed if the checking tools are unavailable. Contents are removed afterwards.
# !caps: !exec
def xao_self_test_dir_ok_p(dir: str) -> bool:
    return (
        stringp(dir) and
        (
            al_bool((al_len(dir) > 0)) and
            al_bool(al_num_eq(head(sys_exec(
                [
                    "/bin/sh",
                    "-c",
                    "d=$1; case $d in */) exit 1;; esac; [ ! -L \"$d\" ] && [ -d \"$d\" ] && [ \"$(/usr/bin/stat -c '%u %a' -- \"$d\")\" = \"$(/usr/bin/id -u) 700\" ] && [ -z \"$(/bin/ls -A -- \"$d\")\" ]",
                    "_",
                    dir
                ],
                ""
            )), 0))
        )
    )

# Validate the scratch directory passed to --self-test-in, run the suite, and delete all scratch contents.
# !caps: (!io !fs !exec !try)
def xao_run_self_test_in_guarded(dir: str) -> int:
    if al_truthy(xao_self_test_dir_ok_p(dir)):
        rc = xao_run_self_test_in(dir)
        cl = sys_exec(["/usr/bin/find", dir, "-mindepth", "1", "-delete"], "")
        return rc
    else:
        return xao_err("--self-test-in requires a fresh empty directory owned by you with mode 0700 (and not a symlink); use --self-test")

# Spawn an isolated child --self-test-in process with a private mktemp -d directory and always clean up.
# !caps: (!io !fs !exec)
def xao_run_self_test() -> int:
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-opt-test.XXXXXXXX"
        ],
        ""
    )
    out = nth(1, ex)
    if ((not al_num_eq(head(ex), 0)) or al_num_eq(al_len(out), 0)):
        return xao_err("could not create private optimizer self-test directory")
    else:
        tmp_dir = (al_sub(out, 0, al_wrap((al_len(out) - 1))) if al_num_eq(al_at(out, -1), 10) else out)
        child = sys_exec(["/proc/self/exe", "--self-test-in", tmp_dir], "")
        cleanup = sys_exec(["/usr/bin/rm", "-rf", "--", tmp_dir], "")
        if stringp(nth(1, child)):
            xao_write_stdout(nth(1, child))
        if (stringp(nth(2, child)) and (al_len(nth(2, child)) > 0)):
            xao_write_stderr(nth(2, child))
        if (not al_num_eq(head(cleanup), 0)):
            return xao_err("could not remove private optimizer self-test directory")
        elif al_num_eq(head(child), 0):
            return 0
        else:
            return xao_err(("optimizer self-test failed (child exit " + str(head(child)) + ")"))

# Print CLI usage and option descriptions for alien-opt.
# !caps: !io
def xao_print_help():
    print("Alien Proof-Carrying E-Graph AST Optimizer")
    print("")
    print("Usage: alien-opt [options]")
    print("  --file <in.aln>                 Input Alien source file to optimize")
    print("  --out <out.aln>                 Output optimized Alien path (default: stdout)")
    print("  --lib-dir <dir>                 Module search root for (import ...) (repeatable)")
    print("  --emit-lean-proof <out.lean>    Emit kernel-checkable Lean 4 optimization certificate")
    print("  --laws <laws.aln>              Optional custom (law ...) / (bidi-law ...) file")
    print("  --iters <N>                     Max e-graph saturation iterations (default: 4)")
    print("  --node-cap <N>                  Max e-nodes per expression (default: 250)")
    print("  --stats                         Print OPT stats line")
    print("  --list-builtin-laws             List built-in rewrite law names (one per line)")
    print("  --list-builtin-law-definitions  List exact built-in law definitions")
    print("  --self-test                     Run built-in verification & parity test suite")
    print("  --help, -h                      Show this help message")
    return 0

# Serialize a compiled built-in law's patterns and guards for --list-builtin-law-definitions.
def xao_law_definition(law):
    return [
        xao_law_name(law),
        xao_law_bidi(law),
        xao_law_vars(law),
        xao_law_lhs(law),
        xao_law_rhs(law),
        xao_law_fwd_pure(law),
        xao_law_bwd_pure(law),
        xao_law_fwd_reqs(law),
        xao_law_bwd_reqs(law)
    ]

# Print each built-in rewrite law's name or full compiled definition.
# !caps: !io
def xao_print_builtin_laws_loop(laws, definitions):
    if (laws is None):
        return 0
    else:
        law = head(laws)
        print((format_sexp(xao_law_definition(law)) if al_truthy(definitions) else str(xao_law_name(law))))
        return xao_print_builtin_laws_loop(tail(laws), definitions)

# Entrypoint for --list-builtin-laws and --list-builtin-law-definitions.
# !caps: !io
def xao_list_builtin_laws(definitions):
    return xao_print_builtin_laws_loop(xao_builtin_laws(), definitions)

# Construct the default CLI options map (iters=4, node-cap=250, lib-dirs=nil).
def xao_default_opts() -> XaoOptsMap:
    return map_put(map_put(map_put({}, "iters", 4), "node-cap", 250), "lib-dirs", None)

# Consume a required string option value during CLI argument parsing.
def xao_take_str(flag: str, rest: XaoStrList, opts: XaoOptsMap, key: str) -> tuple[bool, Any]:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        return xao_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))

# Consume a repeatable --lib-dir option value, preserving CLI order after reversing on use.
def xao_take_lib_dir(flag: str, rest: XaoStrList, opts: XaoOptsMap) -> tuple[bool, Any]:
    if (rest is None):
        return cons(None, ("missing value for " + flag))
    else:
        prev = opts.get("lib-dirs")
        return xao_parse_args_loop(tail(rest), map_put(opts, "lib-dirs", cons(head(rest), prev)))

# Consume, parse, and range-check a required non-negative integer option value (0..1000000) during CLI argument parsing.
def xao_take_uint(flag: str, rest: XaoStrList, opts: XaoOptsMap, key: str) -> tuple[bool, Any]:
    if (rest is None):
        return cons(None, ("missing integer value for " + flag))
    else:
        val = xao_parse_uint(head(rest))
        if ((val is None) or (val > 1000000)):
            return cons(None, ("invalid non-negative integer for " + flag + " (expected 0..1000000): " + head(rest)))
        else:
            return xao_parse_args_loop(tail(rest), map_put(opts, key, val))

# Parse alien-opt CLI flags and option arguments into an options map.
def xao_parse_args_loop(args: XaoStrList, opts: XaoOptsMap) -> tuple[bool, Any]:
    if (args is None):
        return cons(True, opts)
    else:
        a = head(args)
        rest = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xao_parse_args_loop(rest, map_put(opts, "help", True))
        elif al_equal(a, "--file"):
            return xao_take_str(a, rest, opts, "file")
        elif al_equal(a, "--out"):
            return xao_take_str(a, rest, opts, "out")
        elif al_equal(a, "--lib-dir"):
            return xao_take_lib_dir(a, rest, opts)
        elif al_equal(a, "--emit-lean-proof"):
            return xao_take_str(a, rest, opts, "emit-lean-proof")
        elif al_equal(a, "--laws"):
            return xao_take_str(a, rest, opts, "laws")
        elif al_equal(a, "--iters"):
            return xao_take_uint(a, rest, opts, "iters")
        elif al_equal(a, "--node-cap"):
            return xao_take_uint(a, rest, opts, "node-cap")
        elif al_equal(a, "--stats"):
            return xao_parse_args_loop(rest, map_put(opts, "stats", True))
        elif al_equal(a, "--list-builtin-laws"):
            return xao_parse_args_loop(rest, map_put(opts, "list-builtin-laws", True))
        elif al_equal(a, "--list-builtin-law-definitions"):
            return xao_parse_args_loop(rest, map_put(opts, "list-builtin-law-definitions", True))
        elif al_equal(a, "--self-test-in"):
            return xao_take_str(a, rest, opts, "self-test-in")
        elif al_equal(a, "--self-test"):
            return xao_parse_args_loop(rest, map_put(opts, "self-test", True))
        elif al_equal(a, "--"):
            return cons(True, opts)
        else:
            return cons(None, ("unknown argument: " + a))

# Record a macro name in unqualified, module-qualified, and alias-qualified forms for the macro-call guard.
def xao_mg_add_macro(name: str, mname, alias, m: XaoSymSet) -> XaoSymSet:
    m1 = map_put(m, name, True)
    m2 = (m1 if (mname is None) else map_put(m1, string_to_symbol((mname + "/" + str(name))), True))
    if (alias is None):
        return m2
    else:
        return map_put(m2, string_to_symbol((alias + "/" + str(name))), True)

# Collect all defmacro names defined directly or inside nested (module ...) forms.
def xao_mg_collect(forms: list[Any], mname, alias, m: XaoSymSet) -> XaoSymSet:
    if (forms is None):
        return m
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("defmacro")) and pairp(tail(f)) and symbolp(head(tail(f)))):
            return xao_mg_collect(tail(forms), mname, alias, xao_mg_add_macro(head(tail(f)), mname, alias, m))
        elif (pairp(f) and al_eq(head(f), sym("module")) and al_truthy(xao_proper_list_p(f))):
            subm = (string_downcase(str(head(tail(f)))) if (pairp(tail(f)) and symbolp(head(tail(f)))) else mname)
            sub_al = (alias if ((not (mname is None)) and al_equal(subm, mname)) else None)
            return xao_mg_collect(tail(forms), mname, alias, xao_mg_collect(tail(tail(f)), subm, sub_al, m))
        else:
            return xao_mg_collect(tail(forms), mname, alias, m)

# Collect defmacro names from an in-file `(module <target-mname> ...)` definition under both module and `:as` alias prefixes.
def xao_mg_collect_in_file_mod(forms: list[Any], target_mname: str, alias, m: XaoSymSet) -> XaoSymSet:
    if (forms is None):
        return m
    else:
        f = head(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            al_truthy(xao_proper_list_p(f)) and
            pairp(tail(f)) and
            symbolp(head(tail(f)))):
            subm = string_downcase(str(head(tail(f))))
            m1 = (
                xao_mg_collect(tail(tail(f)), target_mname, alias, m)
                if al_equal(subm, target_mname)
                else xao_mg_collect_in_file_mod(tail(tail(f)), target_mname, alias, m)
            )
            return xao_mg_collect_in_file_mod(tail(forms), target_mname, alias, m1)
        else:
            return xao_mg_collect_in_file_mod(tail(forms), target_mname, alias, m)

# all (import ...) forms, recursing into (module ...) bodies
def xao_mg_imports(forms: list[Any], acc: list[Any]) -> list[Any]:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("import"))):
            return xao_mg_imports(tail(forms), cons(f, acc))
        elif (pairp(f) and al_eq(head(f), sym("module")) and al_truthy(xao_proper_list_p(f))):
            return xao_mg_imports(tail(forms), xao_mg_imports(tail(tail(f)), acc))
        else:
            return xao_mg_imports(tail(forms), acc)

# Check whether an imported module name is already defined inside the current source file.
def xao_mg_in_file_module_p(forms: list[Any], mname: str) -> bool:
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            al_truthy(xao_proper_list_p(f)) and
            symbolp(head(tail(f)))):
            return (
                True
                if al_equal(string_downcase(str(head(tail(f)))), mname)
                else al_or(
                    xao_mg_in_file_module_p(tail(tail(f)), mname),
                    lambda: xao_mg_in_file_module_p(tail(forms), mname)
                )
            )
        else:
            return xao_mg_in_file_module_p(tail(forms), mname)

# Return true if a string contains a '/' separator byte.
def xao_str_has_slash(s: str) -> bool:
    return xao_str_has_slash_loop(s, 0)

# Byte-scan loop testing whether a string contains '/'.
def xao_str_has_slash_loop(s: str, i: int) -> bool:
    if (i >= al_len(s)):
        return None
    elif al_num_eq(al_at(s, i), 47):
        return True
    else:
        return xao_str_has_slash_loop(s, al_wrap((i + 1)))

# Probe candidate search roots in order for a validated module relative path, failing closed on stat I/O errors.
# !caps: (!fs-ro !try)
def xao_mg_find_mod_in_roots(roots: XaoStrList, rel1: str, rel2):
    if (roots is None):
        return None
    else:
        root = head(roots)
        p1 = xao_path_join(root, rel1)
        r1 = xao_mod_file_probe(p1)
        if al_eq(r1, sym("err")):
            return sym("err")
        elif al_eq(r1, True):
            return p1
        elif (not (rel2 is None)):
            p2 = xao_path_join(root, rel2)
            r2 = xao_mod_file_probe(p2)
            if al_eq(r2, sym("err")):
                return sym("err")
            elif al_eq(r2, True):
                return p2
            else:
                return xao_mg_find_mod_in_roots(tail(roots), rel1, rel2)
        else:
            return xao_mg_find_mod_in_roots(tail(roots), rel1, rel2)

# Locate an external module file across entry-dir and --lib-dir roots using dotted-to-path mapping.
# !caps: (!fs-ro !try)
def xao_mg_find_mod_file(roots: XaoStrList, raw_name: str, mname: str):
    rel1 = xao_mod_name_to_relpath(raw_name)
    rel2 = (None if al_equal(raw_name, mname) else xao_mod_name_to_relpath(mname))
    return xao_mg_find_mod_in_roots(roots, rel1, rel2)

# Resolve (import ...) declarations recursively across entry-dir and --lib-dir roots, returning macros, unresolved flag, exports, leaked top shadows, external strict flag, and visited paths.
# !caps: (!fs-ro !try)
def xao_mg_import_loop(imps: list[Any], forms: list[Any], search_roots: XaoStrList, m: XaoSymSet, unres: bool, mod_exps: XaoModExports, ext_top: XaoShadowSet, ext_strict: bool, visited: XaoStrSet) -> tuple[XaoSymSet, bool, XaoModExports, XaoShadowSet, bool, XaoStrSet]:
    if (imps is None):
        return (m, unres, mod_exps, ext_top, ext_strict, visited)
    else:
        imp = head(imps)
        raw_name = (str(head(tail(imp))) if (pairp(tail(imp)) and symbolp(head(tail(imp)))) else None)
        mname = (None if (raw_name is None) else string_downcase(raw_name))
        opts = (
            xao_parse_import_opts_strict(tail(tail(imp)), None, None, None)
            if ((not (raw_name is None)) and al_truthy(xao_proper_list_p(imp)))
            else [None, None, None, None]
        )
        opts_ok = al_at(opts, 0)
        alias = al_at(opts, 1)
        if ((raw_name is None) or (opts_ok is None) or (not al_truthy(xao_valid_mod_name_p(raw_name)))):
            return xao_mg_import_loop(tail(imps), forms, search_roots, m, True, mod_exps, ext_top, ext_strict, visited)
        elif al_truthy(xao_mg_in_file_module_p(forms, mname)):
            m1 = xao_mg_collect_in_file_mod(forms, mname, alias, m)
            return xao_mg_import_loop(tail(imps), forms, search_roots, m1, unres, mod_exps, ext_top, ext_strict, visited)
        else:
            path = xao_mg_find_mod_file(search_roots, raw_name, mname)
            if ((path is None) or al_eq(path, sym("err"))):
                return xao_mg_import_loop(tail(imps), forms, search_roots, m, True, mod_exps, ext_top, ext_strict, visited)
            else:
                rd = xa_try((lambda : read_file(path)))
                if (not al_eq(al_at(rd, 0), sym("ok"))):
                    return xao_mg_import_loop(tail(imps), forms, search_roots, m, True, mod_exps, ext_top, ext_strict, visited)
                else:
                    pr = xao_parse_program_raw(al_at(rd, 1))
                    if (head(pr) is None):
                        return xao_mg_import_loop(tail(imps), forms, search_roots, m, True, mod_exps, ext_top, ext_strict, visited)
                    else:
                        ext_forms = tail(pr)
                        m1 = xao_mg_collect(ext_forms, mname, alias, m)
                        if (path in visited):
                            return xao_mg_import_loop(tail(imps), forms, search_roots, m1, unres, mod_exps, ext_top, ext_strict, visited)
                        elif (al_len(visited) >= 256):
                            return xao_mg_import_loop(tail(imps), forms, search_roots, m1, True, mod_exps, ext_top, ext_strict, visited)
                        else:
                            vis1 = map_put(visited, path, True)
                            sub_imps = xao_mg_imports(ext_forms, None)
                            m2, unres2, me2, et2, es2, vis2 = xao_mg_import_loop(sub_imps, ext_forms, search_roots, m1, unres, mod_exps, ext_top, ext_strict, vis1)
                            me3 = xao_collect_ext_mod_exports(ext_forms, mname, me2)
                            sc_ext = xao_mg_scan_toplevel(ext_forms, es2, m2)
                            es3 = head(sc_ext)
                            m3 = tail(sc_ext)
                            et_local = xao_apply_imports_in_body(ext_forms, me3, xao_collect_top_shadow(ext_forms, {}))
                            et3 = xao_shadow_merge_op_only(et2, et_local)
                            return xao_mg_import_loop(tail(imps), forms, search_roots, m3, unres2, me3, et3, es3, vis2)

# Stack-walk an expression to detect any list headed by a known macro name. Quoted data is walked too: `(quote ...)`
# is also a case/cond/match clause or a binding named quote, and over-approximating only keeps more defs verbatim.
def xao_mg_walk(stk: list[Any], macros: Any) -> bool:
    if (stk is None):
        return None
    else:
        e = head(stk)
        if (not pairp(e)):
            return xao_mg_walk(tail(stk), macros)
        elif (symbolp(head(e)) and (head(e) in macros)):
            return True
        else:
            return xao_mg_walk(xao_mg_push_elems(e, tail(stk)), macros)

# Push proper list elements onto the macro-guard traversal stack.
def xao_mg_push_elems(l, stk: list[Any]) -> list[Any]:
    if pairp(l):
        return xao_mg_push_elems(tail(l), cons(head(l), stk))
    else:
        return stk

# Module form shape the optimizer recurses into (shared by the optimizer, the protect pass and the restore pass).
def xao_opt_module_form_p(f) -> bool:
    return (
        pairp(f) and
        (
            al_eq(head(f), sym("module")) and
            (al_bool((xao_proper_list_len(f) >= 2)) and symbolp(head(tail(f))))
        )
    )

# Def form the optimizer would rewrite whose tail mentions a known macro call, so it must be kept verbatim.
def xao_mg_guarded_def_p(f, macros: Any) -> bool:
    return (
        (
            (
                (
                    (xao_mg_walk(tail(tail(tail(f))), macros) if al_truthy(xao_proper_list_p(nth(2, f))) else None)
                    if al_truthy(xao_fn_hdr_valid_p(head(tail(f))))
                    else None
                )
                if (xao_proper_list_len(f) >= 4)
                else None
            )
            if al_truthy(xao_defun_head_p(head(f)))
            else None
        )
        if pairp(f)
        else None
    )

# Swap each guarded def for a same-header placeholder with an atom body (never rewritten, still shadows its name);
# returns (values forms count). Nothing in-band marks it: the restore pass matches forms by position.
def xao_mg_protect_loop(forms: list[Any], macros: Any, acc: list[Any], n: int) -> tuple[list[Any], int]:
    if (forms is None):
        return (reverse(acc), n)
    else:
        f = head(forms)
        if al_truthy(xao_opt_module_form_p(f)):
            sub, n2 = xao_mg_protect_loop(tail(tail(f)), macros, None, n)
            return xao_mg_protect_loop(tail(forms), macros, cons(cons(sym("module"), cons(head(tail(f)), sub)), acc), n2)
        elif al_truthy(xao_mg_guarded_def_p(f, macros)):
            return xao_mg_protect_loop(tail(forms), macros, cons([head(f), head(tail(f)), nth(2, f), None], acc), al_wrap((n + 1)))
        else:
            return xao_mg_protect_loop(tail(forms), macros, cons(f, acc), n)

# Walk original and optimized forms in lockstep (the optimizer keeps form count and order), putting every guarded
# def back verbatim; returns (ok . forms), ok = nil on any shape mismatch so the caller can fail closed.
def xao_mg_restore_loop(forms: list[Any], oforms: list[Any], macros: Any, acc: list[Any]) -> tuple[bool, Any]:
    if (forms is None):
        if (oforms is None):
            return cons(True, reverse(acc))
        else:
            return cons(None, None)
    elif (not pairp(oforms)):
        return cons(None, None)
    else:
        f = head(forms)
        of = head(oforms)
        if al_truthy(xao_opt_module_form_p(f)):
            if (pairp(of) and
                al_eq(head(of), sym("module")) and
                pairp(tail(of)) and
                al_equal(head(tail(of)), head(tail(f)))):
                sub = xao_mg_restore_loop(tail(tail(f)), tail(tail(of)), macros, None)
                if al_truthy(head(sub)):
                    return xao_mg_restore_loop(tail(forms), tail(oforms), macros, cons(cons(sym("module"), cons(head(tail(f)), tail(sub))), acc))
                else:
                    return sub
            else:
                return cons(None, None)
        elif al_truthy(xao_mg_guarded_def_p(f, macros)):
            return xao_mg_restore_loop(tail(forms), tail(oforms), macros, cons(f, acc))
        else:
            return xao_mg_restore_loop(tail(forms), tail(oforms), macros, cons(of, acc))

# Top-level forms that can only define/declare something by themselves.  ANY other top-level form is a
# macro call (or unknown form) that may itself generate defmacro/def forms alien-opt cannot see, so the whole file
# then falls back to strict mode (every call head must be a core form/builtin or defined by a literal def here).
def xao_mg_decl_head_p(hd: str) -> bool:
    return al_or(
        xao_defun_head_p(hd),
        lambda: (
            al_eq(hd, sym("defmacro")) or
            (
                al_eq(hd, sym("defstruct")) or
                (
                    al_eq(hd, sym("struct")) or
                    (
                        al_eq(hd, sym("data")) or
                        (
                            al_eq(hd, sym("type")) or
                            (al_eq(hd, sym("module")) or (al_eq(hd, sym("import")) or al_eq(hd, sym("export"))))
                        )
                    )
                )
            )
        )
    )

# Test whether a form mentions a given symbol anywhere in its tree, vectors included (used to spot macro-generating
# macros).
def xao_mg_mentions_p(stk: list[Any], sym_2: str) -> bool:
    if (stk is None):
        return None
    else:
        e = head(stk)
        if pairp(e):
            return xao_mg_mentions_p(cons(head(e), cons(tail(e), tail(stk))), sym_2)
        elif vecp(e):
            return xao_mg_mentions_p(xao_push_vec_elems(e, al_wrap((al_len(e) - 1)), tail(stk)), sym_2)
        elif al_eq(e, sym_2):
            return True
        else:
            return xao_mg_mentions_p(tail(stk), sym_2)

# Every symbol atom under the forms, vectors included (an unquote inside a quasiquoted #(...) is code), is a possible
# generated macro name.
def xao_mg_add_atoms(stk: list[Any], m: XaoSymSet) -> XaoSymSet:
    if (stk is None):
        return m
    else:
        e = head(stk)
        if pairp(e):
            return xao_mg_add_atoms(cons(head(e), cons(tail(e), tail(stk))), m)
        elif vecp(e):
            return xao_mg_add_atoms(xao_push_vec_elems(e, al_wrap((al_len(e) - 1)), tail(stk)), m)
        elif (symbolp(e) and (not (e is None))):
            return xao_mg_add_atoms(tail(stk), map_put(m, e, True))
        else:
            return xao_mg_add_atoms(tail(stk), m)

# Returns (cons strict-p macro-map). A form headed by a known macro is a macro call even when its name is a declaration
# keyword the compiler does not reserve for macros (`type`), so it makes the file strict.
def xao_mg_scan_toplevel(forms: list[Any], strict: bool, m: XaoSymSet) -> tuple[bool, XaoSymSet]:
    if (forms is None):
        return cons(strict, m)
    else:
        f = head(forms)
        if (not pairp(f)):
            return xao_mg_scan_toplevel(tail(forms), strict, m)
        elif (symbolp(head(f)) and al_eq(head(f), sym("module")) and al_truthy(xao_proper_list_p(f))):
            r = xao_mg_scan_toplevel(tail(tail(f)), strict, m)
            return xao_mg_scan_toplevel(tail(forms), head(r), tail(r))
        elif (symbolp(head(f)) and al_truthy(xao_mg_decl_head_p(head(f))) and (not (head(f) in m))):
            return xao_mg_scan_toplevel(tail(forms), (
                strict
                if al_truthy(strict)
                else (xao_mg_mentions_p([tail(f)], sym("defmacro")) if al_eq(head(f), sym("defmacro")) else None)
            ), m)
        else:
            return xao_mg_scan_toplevel(tail(forms), True, xao_mg_add_atoms([f], m))

# Count valid defun forms at top level and inside modules (for fail-closed stats when imports are unresolved).
def xao_count_defuns(forms: list[Any], acc: int) -> int:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            al_eq(head(f), sym("module")) and
            (xao_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            return xao_count_defuns(tail(forms), xao_count_defuns(tail(tail(f)), acc))
        elif (pairp(f) and
            al_truthy(xao_defun_head_p(head(f))) and
            (xao_proper_list_len(f) >= 4) and
            al_truthy(xao_fn_hdr_valid_p(head(tail(f)))) and
            al_truthy(xao_proper_list_p(nth(2, f)))):
            return xao_count_defuns(tail(forms), al_wrap((acc + 1)))
        else:
            return xao_count_defuns(tail(forms), acc)

# Resolve imports across dir and repeatable lib-dirs once for the guard and the ->> check:
# #(macros unresolved-p mod-exports ext-top-shadow ext-strict-p).
# !caps: (!fs-ro !try)
def xao_mg_resolve(forms: list[Any], dir: str, lib_dirs: XaoStrList) -> list[Any]:
    m0 = xao_mg_collect(forms, None, None, {})
    me0 = xao_collect_mod_exports_with_imps(forms, xao_collect_mod_exports(forms, {}))
    m1, unres, mod_exps, ext_top, ext_strict, _vis = xao_mg_import_loop(xao_mg_imports(forms, None), forms, cons(dir, lib_dirs), m0, None, me0, {}, None, {})
    return [m1, unres, mod_exps, ext_top, ext_strict]

# Fail-closed result: every form kept verbatim, defuns counted, rewritten=0 verified=0, no Lean certificate records.
def xao_guard_keep_all(forms: list[Any]):
    n = xao_prog_ast_size(forms)
    return (forms, [xao_count_defuns(forms, 0), 0, 0, n, n, 0], None)

# Guarded optimizer over a precomputed resolution. Fails closed (nothing rewritten) on an unresolved import or when a
# top-level macro call or macro-generating macro (here or in an imported file) may define, or shadow, any built-in;
# otherwise defs that call known macros are kept verbatim and restored by position.
def xao_optimize_program_guarded_res(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, res: list[Any]):
    if (al_truthy(al_at(res, 1)) or al_truthy(al_at(res, 4))):
        return xao_guard_keep_all(forms)
    else:
        sc = xao_mg_scan_toplevel(forms, None, al_at(res, 0))
        macros = tail(sc)
        if al_truthy(head(sc)):
            return xao_guard_keep_all(forms)
        else:
            mod_exps1 = xao_collect_mod_exports_with_imps(forms, al_at(res, 2))
            shadow = xao_shadow_merge(al_at(res, 3), xao_collect_top_shadow(forms, {}))
            if al_num_eq(al_len(macros), 0):
                return xao_optimize_program_cert_with_shadow_ex(forms, laws, max_iters, node_cap, require_lean_cert, shadow, mod_exps1)
            else:
                pforms, n = xao_mg_protect_loop(forms, macros, None, 0)
                if al_num_eq(n, 0):
                    return xao_optimize_program_cert_with_shadow_ex(forms, laws, max_iters, node_cap, require_lean_cert, shadow, mod_exps1)
                else:
                    oforms, sv, crecs = xao_optimize_program_cert_with_shadow_ex(pforms, laws, max_iters, node_cap, require_lean_cert, shadow, mod_exps1)
                    rr = xao_mg_restore_loop(forms, oforms, macros, None)
                    if (head(rr) is None):
                        return xao_guard_keep_all(forms)
                    else:
                        rforms = tail(rr)
                        onodes = xao_prog_ast_size(forms)
                        nnodes = (onodes if al_num_eq(al_at(sv, 1), 0) else xao_prog_ast_size(rforms))
                        return (rforms, [al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), onodes, nnodes, al_at(sv, 5)], crecs)

# Guarded optimizer resolving imports across dir and repeatable lib-dirs, failing closed on any unresolved or malformed import.
# !caps: (!fs-ro !try)
def xao_optimize_program_guarded_ex(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, dir: str, lib_dirs: XaoStrList):
    return xao_optimize_program_guarded_res(forms, laws, max_iters, node_cap, require_lean_cert, xao_mg_resolve(forms, dir, lib_dirs))

# Protect, optimize, and restore using entry directory dir with no additional --lib-dir search roots.
# !caps: (!fs-ro !try)
def xao_optimize_program_guarded(forms: list[Any], laws, max_iters: int, node_cap: int, require_lean_cert: bool, dir: str):
    return xao_optimize_program_guarded_ex(forms, laws, max_iters, node_cap, require_lean_cert, dir, None)

# one stderr note per custom law (not a built-in) that the differential check cannot evaluate
# !caps: (!io !fs)
def xao_law_notes_loop(laws: list[list[Any]], bmap: XaoSymSet):
    if (laws is None):
        return None
    else:
        if (xao_law_name(head(laws)) in bmap):
            None
        else:
            xao_law_unchecked_note(head(laws))
        return xao_law_notes_loop(tail(laws), bmap)

# Format the single-line OPT summary showing defun, rewrite, verified, custom, AST-node, and timing stats.
def xao_format_stats(dcnt: int, rcnt: int, vcnt: int, ucnt: int, custom: bool, onodes: int, nnodes: int, ms: int) -> str:
    return ("OPT defuns=" + str(dcnt) + " rewritten=" + str(rcnt) + " verified=" + str(vcnt) + ((" unverified_custom=" + str(ucnt)) if al_truthy(custom) else "") + " orig_nodes=" + str(onodes) + " opt_nodes=" + str(nnodes) + " ms=" + str(ms))

# CLI reader: parse a file, resolve its imports once, then reject dotted code and malformed ->> outside known
# macro-call arguments (precise unless the guard keeps the program verbatim); returns (t . #(forms res)) or (nil . msg).
# !caps: (!fs-ro !try)
def xao_parse_program_file(in_path: str, lib_dirs: XaoStrList) -> tuple[bool, Any]:
    rd = xa_try((lambda : read_file(in_path)))
    if (not al_eq(al_at(rd, 0), sym("ok"))):
        return cons(None, ("cannot read file: " + in_path))
    else:
        src = al_at(rd, 1)
        r = xao_parse_program_raw(src)
        if (head(r) is None):
            return cons(None, ("parse error in " + in_path + ": " + tail(r)))
        else:
            forms = tail(r)
            res = xao_mg_resolve(forms, xao_dirname(in_path), lib_dirs)
            err = xao_check_res(forms, src, res)
            if (err is None):
                return cons(True, [forms, res])
            else:
                return cons(None, ("parse error in " + in_path + ": " + err))

# Driver for --file mode: load laws, parse program, run guarded optimization, emit Lean cert, write output and stats.
# !caps: (!io !fs !try)
def xao_run_optimize_file(opts: XaoOptsMap) -> int:
    in_path = opts.get("file")
    laws_path = opts.get("laws")
    lean_proof_path = opts.get("emit-lean-proof")
    lib_dirs = reverse(opts.get("lib-dirs"))
    lib_err = xao_validate_lib_dirs(lib_dirs)
    if (in_path is None):
        return xao_err("missing --file <in.aln> (or pass --self-test / --list-builtin-laws / --help)")
    elif (not (lib_err is None)):
        return xao_err(lib_err)
    elif ((not (laws_path is None)) and (not (lean_proof_path is None))):
        return xao_err("--laws cannot be combined with --emit-lean-proof: custom uncertified laws cannot be emitted into a Lean 4 certificate")
    elif (not al_truthy(xao_regular_file_p(in_path))):
        return xao_err(("input file not found: " + in_path))
    else:
        t0 = sys_time_ns()
        base_laws = xao_builtin_laws()
        return xao_let_ok_or(xao_err, (laws(
            (
                cons(True, base_laws)
                if (laws_path is None)
                else xao_let_ok(claws(xao_load_laws_file(laws_path))(), cons(True, xao_append_fast(base_laws, claws)))
            )
        ))(pf(xao_parse_program_file(in_path, lib_dirs))), (
            lambda iters, ncap, out_path, want_stats:
                (
                    lambda oforms, sv, crecs:
                        (
                            lambda dcnt:
                                (
                                    lambda rcnt:
                                        (
                                            lambda vcnt:
                                                (
                                                    lambda onodes:
                                                        (
                                                            lambda nnodes:
                                                                (
                                                                    lambda out_txt:
                                                                        (
                                                                            lambda ms:
                                                                                (
                                                                                    lambda st_line:
                                                                                        ((xao_law_notes_loop(laws, xao_builtin_law_names_map()) if (not (laws_path is None)) else None), (
                                                                                            xao_write_stderr(("alien-opt: warning: custom laws from " + laws_path + " are TRUSTED, not proven (only a randomised integer sanity check ran); rewrites that use them are reported as unverified_custom=" + str(al_at(sv, 5)) + ", not verified\n"))
                                                                                            if (not (laws_path is None))
                                                                                            else None
                                                                                        ), (
                                                                                            write_file(lean_proof_path, xao_emit_lean_proof_text(crecs, laws))
                                                                                            if (not (lean_proof_path is None))
                                                                                            else None
                                                                                        ), (
                                                                                            (write_file(out_path, out_txt), (print(st_line) if al_truthy(want_stats) else None))[-1]
                                                                                            if (not (out_path is None))
                                                                                            else (xao_write_stdout(out_txt), (xao_write_stderr((st_line + "\n")) if al_truthy(want_stats) else None))[-1]
                                                                                        ), 0)[-1]
                                                                                )(xao_format_stats(dcnt, rcnt, vcnt, al_at(sv, 5), al_bool((not (laws_path is None))), onodes, nnodes, ms))
                                                                        )(xao_ms_since(t0))
                                                                )(xao_format_out(oforms))
                                                        )(al_at(sv, 4))
                                                )(al_at(sv, 3))
                                        )(al_at(sv, 2))
                                )(al_at(sv, 1))
                        )(al_at(sv, 0))
                )(*(xao_optimize_program_guarded_res(al_at(pf, 0), laws, iters, ncap, al_bool((not (lean_proof_path is None))), al_at(pf, 1))))
        )(opts.get("iters"), opts.get("node-cap"), opts.get("out"), opts.get("stats")))

# Exported CLI entrypoint dispatching help, built-in law listing, self-test, and file optimization modes.
# !caps: (!io !fs !exec !try)
def xa_cli_main():
    argv = sys_argv()
    args = (None if (argv is None) else tail(argv))
    if (args is None):
        return xao_err("no arguments given (use --help for usage)")
    else:
        return xao_let_ok_or(xao_err, (opts(xao_parse_args_loop(args, xao_default_opts())))(), (xao_print_help() if al_truthy(opts.get("help")) else (xao_list_builtin_laws(True) if al_truthy(opts.get("list-builtin-law-definitions")) else (xao_list_builtin_laws(None) if al_truthy(opts.get("list-builtin-laws")) else (xao_run_self_test_in_guarded(opts.get("self-test-in")) if al_truthy(opts.get("self-test-in")) else (xao_run_self_test() if al_truthy(opts.get("self-test")) else xao_run_optimize_file(opts)))))))

