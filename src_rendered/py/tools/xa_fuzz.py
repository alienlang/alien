# [Alien pure view (python) | 100 fns, 0 structs | 28 effectful]
# effects: sys-exec=7, spawn=1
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

# List of string tokens (argument vectors, generator pools, variable names, lines).
type XafzStrList = list[str]

# In-scope generated variable binding paired with its fix61-safety flag.
type XafzVarEntry = tuple[str, bool]

# Lexical environment of generated integer variables.
type XafzVarList = list[XafzVarEntry]

# Map from string case ID to formatted JIT output string.
type XafzStrMap = dict[str, str]

# Heterogeneous runtime configuration map for fuzz flags and helper binary paths.
type XafzCfg = dict[str, Any]

# Sampled JIT-batch case pairing case index with Alien source text.
type XafzEvalCase = tuple[int, str]

# List of sampled JIT-batch cases to cross-check against alien-eval.
type XafzEvalCaseList = list[XafzEvalCase]

# Success/failure status paired with a string payload (path or diagnostic message).
type XafzOkStr = tuple[bool, str]

# Success/failure status paired with an optional payload or diagnostic value.
type XafzOkAny = tuple[bool, Any]

# List of actor pool job descriptors or curated regression case tuples.
type XafzJobList = list[list[Any]]

# List of worker actor process IDs in the bounded parallel pool.
type XafzPidList = list[Pid]

# Map from worker actor PID to active job metadata.
type XafzActiveMap = dict[Pid, list[Any]]

# Map from deterministic job index to settled worker result tuple.
type XafzPoolResMap = dict[int, list[Any]]

# Predicate over an ASCII byte code for string scanning helpers.
type XafzBytePred = Callable[[int], bool]

# Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
def xaf_is_ws(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Check whether a byte code is an ASCII newline byte (LF or CR).
def xaf_is_nl(cc: int) -> bool:
    return (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13)))

# Advance from idx up to n while ASCII bytes satisfy the given byte predicate.
def xaf_scan_left_while(s: str, idx: int, n: int, pred: XafzBytePred) -> int:
    if (idx >= n):
        return n
    elif al_truthy(pred(al_at(s, idx))):
        return xaf_scan_left_while(s, al_wrap((idx + 1)), n, pred)
    else:
        return idx

# Retreat from end down to lo while preceding ASCII bytes satisfy the given byte predicate.
def xaf_scan_right_while(s: str, end: int, lo: int, pred: XafzBytePred) -> int:
    if (end <= lo):
        return lo
    elif al_truthy(pred(al_at(s, al_wrap((end - 1))))):
        return xaf_scan_right_while(s, al_wrap((end - 1)), lo, pred)
    else:
        return end

# Advance past leading ASCII whitespace to find the first non-blank index.
def xaf_trim_left(s: str, idx: int, n: int) -> int:
    return xaf_scan_left_while(s, idx, n, xaf_is_ws)

# Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
def xaf_trim_right(s: str, end: int, lo: int) -> int:
    return xaf_scan_right_while(s, end, lo, xaf_is_ws)

# Strip leading and trailing ASCII whitespace from captured tool output.
def xaf_trim(s: str) -> str:
    n = al_len(s)
    lo = xaf_trim_left(s, 0, n)
    hi = xaf_trim_right(s, n, lo)
    if (lo >= hi):
        return ""
    else:
        return al_sub(s, lo, hi)

# Test whether a substring appears anywhere in a string (used for output/axiom checks).
def xaf_contains(hay: str, needle: str) -> bool:
    return al_bool((string_find(hay, needle, 0) >= 0))

# Truncate diagnostic output to a bounded prefix for compact failure reports.
def xaf_trunc(s: str, maxn: int) -> str:
    if (al_len(s) <= maxn):
        return s
    else:
        return al_sub(s, 0, maxn)

# Join a directory and relative filename with a single slash separator.
def xaf_path_join(dir: str, name: str) -> str:
    n = al_len(dir)
    if al_num_eq(n, 0):
        return name
    elif al_num_eq(al_at(dir, al_wrap((n - 1))), 47):
        return (dir + name)
    else:
        return (dir + "/" + name)

# Check whether a path exists on disk via sys-stat.
# !caps: !fs-ro
def xaf_file_exists_p(path: str) -> bool:
    return al_bool((not (sys_stat(path) is None)))

# Check that a path is a non-directory entry with at least one execute mode bit set.
# !caps: !fs-ro
def xaf_executable_p(path: str) -> bool:
    st = sys_stat(path)
    return (
        al_bool((not (st is None))) and
        (al_bool((not al_truthy(nth(3, st)))) and al_bool((not al_num_eq((nth(2, st) & 73), 0))))
    )

# Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
# !caps: !io
def xaf_ms_since(t0: Any) -> Any:
    dt = (sys_time_ns() - t0)
    if (dt < 0):
        return 0
    else:
        return al_div(dt, 1000000)

# Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
def xaf_parse_uint_loop(s: str, i: int, n: int, acc: Any) -> Any:
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xaf_parse_uint_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        else:
            return None

# Parse a non-empty unsigned decimal integer string for CLI flags and batch counts.
def xaf_parse_uint(s: str) -> Any:
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    else:
        return xaf_parse_uint_loop(s, 0, n, 0)

# Return the element at a zero-based index in a list, or default if out of range.
def xaf_nth_list_or[A](xs: list[A], idx: int, default: A) -> A:
    if (idx <= 0):
        return al_list_head_or(xs, default)
    elif (xs is None):
        return default
    else:
        return xaf_nth_list_or(tail(xs), al_wrap((idx - 1)), default)

# Return the element at a zero-based index in a list, or nil if out of range.
def xaf_nth_list[A](xs: list[A], idx: int) -> Any:
    if (xs is None):
        return None
    elif (idx <= 0):
        return head(xs)
    else:
        return xaf_nth_list(tail(xs), al_wrap((idx - 1)))

# Tail-recursive accumulator helper counting elements in a list.
def xaf_list_len_loop[A](xs: list[A], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return xaf_list_len_loop(tail(xs), al_wrap((acc + 1)))

# Compute the length of a list without deep call-stack growth.
def xaf_list_len[A](xs: list[A]) -> int:
    return xaf_list_len_loop(xs, 0)

# Deduplicate shadowed variables and retain only fix61-safe bindings for Lean-compatible generation.
def xaf_filter_fix_vars(vars: XafzVarList, seen: XafzStrList, acc: XafzVarList) -> XafzVarList:
    if (vars is None):
        return reverse(acc)
    else:
        ent = head(vars)
        nm = head(ent)
        if al_truthy(member(nm, seen)):
            return xaf_filter_fix_vars(tail(vars), seen, acc)
        else:
            return xaf_filter_fix_vars(tail(vars), cons(nm, seen), (cons(ent, acc) if al_truthy(tail(ent)) else acc))

# Step the deterministic 32-bit Xorshift PRNG (seeding 0 to a nonzero default) and return state + 31-bit value.
def xaf_rng_next(seed: int):
    s0 = (seed & 4294967295)
    s1 = (2463534242 if al_num_eq(s0, 0) else s0)
    x1 = ((s1 ^ al_wrap((s1 << 13))) & 4294967295)
    x2 = (x1 ^ (x1 >> 17))
    x3 = ((x2 ^ al_wrap((x2 << 5))) & 4294967295)
    return (x3, (x3 & 2147483647))

# Sample a uniform integer in [0, n) from the pure Xorshift32 PRNG stream.
def xaf_rng_range(seed: int, n: int):
    s2, r = xaf_rng_next(seed)
    return (s2, (0 if (n <= 0) else (r % n)))

# Select a random element from a list using the pure PRNG stream.
def xaf_rng_pick[A](seed: int, xs: list[A]):
    n = xaf_list_len(xs)
    s2, idx = xaf_rng_range(seed, n)
    return (s2, xaf_nth_list(xs, idx))

# Pool of integer literals emphasizing zero, small values, and signed 61-bit fixnum extremes.
def xaf_int_boundary_pool() -> XafzStrList:
    return ["0", "1", "-1", "2", "-3", "7", "42", "1000", "1152921504606846975", "-1152921504606846976"]

# Pool of small integer constants used for ADT leaves, struct fields, and stress parameters.
def xaf_small_int_pool() -> XafzStrList:
    return ["0", "1", "-1", "2", "3", "5", "7", "11", "42", "100"]

# Map an index to a generic arbitrary-precision integer comparison operator.
def xaf_int_cmp_op(idx: int) -> str:
    return xaf_nth_list_or(["<", "<=", ">", ">=", "="], idx, "<")

# Map an index to a fixnum-specialized comparison operator.
def xaf_fx_cmp_op(idx: int) -> str:
    return xaf_nth_list_or(["fx<", "fx<=", "fx>", "fx>=", "fx="], idx, "fx<")

# Map an index to a generic arbitrary-precision integer binary arithmetic operator.
def xaf_int_bin_op(idx: int) -> str:
    return xaf_nth_list_or(["+", "-", "*"], idx, "+")

# Map an index to a fixnum-specialized binary arithmetic operator.
def xaf_fx_bin_op(idx: int) -> str:
    return xaf_nth_list_or(["fx+", "fx-", "fx*"], idx, "fx+")

# Generate an integer expression leaf, choosing an in-scope variable or a boundary constant.
def xaf_gen_int_leaf(seed: int, vars: XafzVarList, fix_only: bool):
    pool = (xaf_filter_fix_vars(vars, None, None) if al_truthy(fix_only) else vars)
    s2, k = xaf_rng_range(seed, 4)
    if ((not (pool is None)) and al_num_eq(k, 0)):
        s3, ent = xaf_rng_pick(s2, pool)
        return (s3, head(ent))
    else:
        return xaf_rng_pick(s2, xaf_int_boundary_pool())

# Note: xa_lean.aln xal-fix61-expr-p accepts constants, fix-marked vars,
# fx+ / fx- / fx*, and (if ...) of fix61 exprs (never let/let* inside fx args).
# Recursively synthesize a random integer/fixnum S-expression with branches, let, and shadowing let*.
def xaf_gen_int_expr(seed: int, depth: int, vars: XafzVarList, vid: int, fix_only: bool):
    if (depth <= 0):
        s2, leaf = xaf_gen_int_leaf(seed, vars, fix_only)
        return (s2, vid, leaf)
    else:
        s2, mode = xaf_rng_range(seed, (5 if al_truthy(fix_only) else 8))
        if al_num_eq(mode, 0):
            s3, leaf = xaf_gen_int_leaf(s2, vars, fix_only)
            return (s3, vid, leaf)
        elif (al_num_eq(mode, 1) or al_num_eq(mode, 2)):
            s3, op_idx = xaf_rng_range(s2, 3)
            op = (xaf_fx_bin_op(op_idx) if al_truthy(fix_only) else xaf_int_bin_op(op_idx))
            s4, v2, e1 = xaf_gen_int_expr(s3, al_wrap((depth - 1)), vars, vid, fix_only)
            s5, v3, e2 = xaf_gen_int_expr(s4, al_wrap((depth - 1)), vars, v2, fix_only)
            return (s5, v3, ("(" + op + " " + e1 + " " + e2 + ")"))
        elif al_num_eq(mode, 3):
            s3, op_idx = xaf_rng_range(s2, 5)
            cop = (xaf_fx_cmp_op(op_idx) if al_truthy(fix_only) else xaf_int_cmp_op(op_idx))
            s4, v2, c1 = xaf_gen_int_expr(s3, al_wrap((depth - 1)), vars, vid, fix_only)
            s5, v3, c2 = xaf_gen_int_expr(s4, al_wrap((depth - 1)), vars, v2, fix_only)
            s6, v4, t1 = xaf_gen_int_expr(s5, al_wrap((depth - 1)), vars, v3, fix_only)
            s7, v5, t2 = xaf_gen_int_expr(s6, al_wrap((depth - 1)), vars, v4, fix_only)
            return (s7, v5, ("(if (" + cop + " " + c1 + " " + c2 + ") " + t1 + " " + t2 + ")"))
        elif al_num_eq(mode, 4):
            s3, op_idx = xaf_rng_range(s2, 3)
            op = xaf_fx_bin_op(op_idx)
            s4, v2, e1 = xaf_gen_int_expr(s3, al_wrap((depth - 1)), vars, vid, True)
            s5, v3, e2 = xaf_gen_int_expr(s4, al_wrap((depth - 1)), vars, v2, True)
            return (s5, v3, ("(" + op + " " + e1 + " " + e2 + ")"))
        elif al_num_eq(mode, 5):
            n1 = ("v" + str(vid))
            n2 = ("v" + str(al_wrap((vid + 1))))
            vid2 = al_wrap((vid + 2))
            s3, f1r = xaf_rng_range(s2, 2)
            s4, f2r = xaf_rng_range(s3, 2)
            f1 = al_bool(al_num_eq(f1r, 0))
            f2 = al_bool(al_num_eq(f2r, 0))
            s5, v3, e1 = xaf_gen_int_expr(s4, al_wrap((depth - 1)), vars, vid2, f1)
            s6, v4, e2 = xaf_gen_int_expr(s5, al_wrap((depth - 1)), vars, v3, f2)
            vars2 = cons(cons(n1, f1), cons(cons(n2, f2), vars))
            s7, v5, bd = xaf_gen_int_expr(s6, al_wrap((depth - 1)), vars2, v4, None)
            return (s7, v5, ("(let ((" + n1 + " " + e1 + ") (" + n2 + " " + e2 + ")) " + bd + ")"))
        else:
            n1 = ("v" + str(vid))
            vid1 = al_wrap((vid + 1))
            s3, sh_r = xaf_rng_range(s2, 3)
            s4, f1r = xaf_rng_range(s3, 2)
            s5, f2r = xaf_rng_range(s4, 2)
            f1 = al_bool(al_num_eq(f1r, 0))
            f2 = al_bool(al_num_eq(f2r, 0))
            shad = (al_bool(al_num_eq(sh_r, 0)) and al_bool((not (vars is None))))
            n2 = (head(head(vars)) if al_truthy(shad) else ("v" + str(vid1)))
            vid2 = (vid1 if al_truthy(shad) else al_wrap((vid1 + 1)))
            s6, v3, e1 = xaf_gen_int_expr(s5, al_wrap((depth - 1)), vars, vid2, f1)
            vars1 = cons(cons(n1, f1), vars)
            s7, v4, e2 = xaf_gen_int_expr(s6, al_wrap((depth - 1)), vars1, v3, f2)
            vars2 = cons(cons(n2, f2), vars1)
            s8, v5, bd = xaf_gen_int_expr(s7, al_wrap((depth - 1)), vars2, v4, None)
            return (s8, v5, ("(let* ((" + n1 + " " + e1 + ") (" + n2 + " " + e2 + ")) " + bd + ")"))

# Synthesize a full typed integer/fixnum fuzz program (f-help + fuzz-main) compatible with the Lean 4 oracle.
def xaf_gen_int_prog(seed: int):
    hvars = [cons("a", True), cons("b", True)]
    s2, v1, hbody = xaf_gen_int_expr(seed, 2, hvars, 0, None)
    s3, v2, arg1 = xaf_gen_int_expr(s2, 2, None, v1, True)
    s4, v3, arg2 = xaf_gen_int_expr(s3, 2, None, v2, True)
    s5, v4, mbody = xaf_gen_int_expr(s4, 3, None, v3, None)
    src = string_join(
        [
            ("(def f-help ((a i64) (b i64)) " + hbody + ")"),
            ("(def fuzz-main () (+ (f-help " + arg1 + " " + arg2 + ") " + mbody + "))")
        ],
        "\n"
    )
    return (s5, src)

# Recursively synthesize a random FTree ADT literal up to the requested nesting depth.
def xaf_gen_ftree(seed: int, depth: int):
    if (depth <= 0):
        s2, kind = xaf_rng_range(seed, 3)
        if al_num_eq(kind, 0):
            return (s2, "(FZero)")
        else:
            s3, c = xaf_rng_pick(s2, xaf_small_int_pool())
            return (s3, ("(FLeaf " + c + ")"))
    else:
        s2, kind = xaf_rng_range(seed, 4)
        if al_num_eq(kind, 0):
            return (s2, "(FZero)")
        elif al_num_eq(kind, 1):
            s3, c = xaf_rng_pick(s2, xaf_small_int_pool())
            return (s3, ("(FLeaf " + c + ")"))
        else:
            s3, l = xaf_gen_ftree(s2, al_wrap((depth - 1)))
            s4, r = xaf_gen_ftree(s3, al_wrap((depth - 1)))
            return (s4, ("(FNode " + l + " " + r + ")"))

# Synthesize an ADT/struct/nested-match fuzz program exercising FTree constructors, FPair updates, and wildcards.
def xaf_gen_adt_prog(seed: int):
    s2, w1 = xaf_rng_pick(seed, xaf_small_int_pool())
    s3, w2 = xaf_rng_pick(s2, xaf_small_int_pool())
    s4, w3 = xaf_rng_pick(s3, xaf_small_int_pool())
    s5, w4 = xaf_rng_pick(s4, xaf_small_int_pool())
    s6, t1 = xaf_gen_ftree(s5, 3)
    s7, t2 = xaf_gen_ftree(s6, 2)
    s8, wild_kind = xaf_rng_range(s7, 2)
    s9, use_update = xaf_rng_range(s8, 2)
    wild_tok = ("_" if al_num_eq(wild_kind, 0) else "t")
    p_expr = (
        ("(make-fpair " + w1 + " " + w2 + ")")
        if al_num_eq(use_update, 0)
        else ("(fpair-with-a (make-fpair " + w1 + " " + w2 + ") " + w3 + ")")
    )
    src = string_join(
        [
            "(data FTree (FZero) (FLeaf (v i64)) (FNode (l FTree) (r FTree)))",
            "(struct FPair (a i64) (b i64))",
            "(def eval-ft ((tr FTree)) -> i64",
            "  (match tr",
            ("    ((FZero) " + w1 + ")"),
            "    ((FLeaf v) v)",
            ("    ((FNode (FLeaf x) (FLeaf y)) (+ " + w2 + " (+ x y)))"),
            ("    ((FNode (FLeaf x) _) (+ " + w3 + " x))"),
            "    ((FNode l r) (+ (eval-ft l) (eval-ft r)))))",
            "(def mix-fp ((p FPair) (k i64)) -> i64",
            "  (+ (fpair-a p) (+ (fpair-b p) k)))",
            "(def nested-chk ((tr FTree)) -> i64",
            "  (match tr",
            ("    ((FNode (FNode (FLeaf a) _) _) (+ a " + w4 + "))"),
            "    ((FNode _ (FLeaf b)) b)",
            "    ((FLeaf v) v)",
            ("    (" + wild_tok + " " + w1 + ")))"),
            "(def fuzz-main () -> i64",
            ("  (let* ((tr1 " + t1 + ")"),
            ("         (tr2 " + t2 + ")"),
            ("         (fp " + p_expr + "))"),
            "    (+ (eval-ft tr1) (+ (nested-chk tr2) (mix-fp fp (eval-ft tr2))))))"
        ],
        "\n"
    )
    return (s9, src)

# Synthesize a -O2 stress program covering lexical shadowing, closure capture, FBIP vector loops, aliasing, and LICM.
# Avoids reserved __xa_licm_0 naming when generating programs destined for the JIT batch harness.
def xaf_gen_o2_stress_prog_ex(seed: int, for_jit: bool):
    s2, n_raw = xaf_rng_range(seed, 20)
    s3, it_raw = xaf_rng_range(s2, 35)
    s4, k1 = xaf_rng_pick(s3, xaf_small_int_pool())
    s5, k2 = xaf_rng_pick(s4, xaf_small_int_pool())
    s6, k3 = xaf_rng_pick(s5, xaf_small_int_pool())
    s7, licm_n = xaf_rng_range(s6, 15)
    vlen = al_wrap((8 + n_raw))
    iters = al_wrap((12 + it_raw))
    ln = al_wrap((3 + licm_n))
    licm_bind = (
        "    (let ((licm-tmp (f64 999))"
        if al_truthy(for_jit)
        else "    (let ((__xa_licm_0 (f64 999))"
    )
    src = string_join(
        [
            "(def- o2-let-shad ((x i64) (y i64) (z i64) g)",
            "  (let ((a (cons x y)) (fx+ g))",
            "    (fx+ (fx+ x y) (fx+ (car a) z))))",
            "(def- o2-let-clo ((x i64) (k i64))",
            "  (let* ((a (cons x k))",
            "         (f (let ((c (car a))) (lambda (u) (+ u c))))",
            "         (k (fx+ k 7)))",
            "    (list (funcall f k) (cdr a))))",
            "(def- o2-iv-loop ((i i64) (n i64) (v i64-vec) (m i64)) -> i64-vec",
            "  (if (fx>= i n) v",
            "    (o2-iv-loop (fx+ i 1) n (i64-vec-set v (fxmod i m) (fx+ i 1)) m)))",
            "(def- o2-fv-loop ((i i64) (n i64) (v f64-vec) (m i64)) -> f64-vec",
            "  (if (fx>= i n) v",
            "    (o2-fv-loop (fx+ i 1) n (f64-vec-set v (fxmod i m) (f64 (fx+ i 2))) m)))",
            "(def- o2-vv-loop ((i i64) (n i64) (v vec) (m i64)) -> vec",
            "  (if (fx>= i n) v",
            "    (o2-vv-loop (fx+ i 1) n (vec-set v (fxmod i m) (fx+ i 3)) m)))",
            "(def- o2-mk-f64-list ((n i64) (acc list)) -> list",
            "  (if (fx<= n 0) acc (o2-mk-f64-list (fx- n 1) (cons (f64 1) acc))))",
            "(def- o2-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx>= i n) acc (o2-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))",
            "(def- o2-licm-loop ((a f64) (b f64) (c f64) (n i64)) -> f64",
            "  (if (fx<= n 0) a",
            licm_bind,
            "          (inv (f64+ (f64+ b b) (f64* c (f64 2)))))",
            "      (o2-licm-loop (f64+ a inv) b c (fx- n 1)))))",
            "(def fuzz-main ()",
            ("  (let* ((sh (o2-let-shad " + k1 + " " + k2 + " " + k3 + " (lambda (u v) (+ u (* v 2)))))"),
            ("         (cl (o2-let-clo " + k1 + " " + k2 + "))"),
            ("         (iv0 (i64-vec-make " + str(vlen) + " 5))"),
            ("         (iv1 (o2-iv-loop 0 " + str(iters) + " iv0 " + str(vlen) + "))"),
            ("         (fv0 (f64-vec-from-list (o2-mk-f64-list " + str(vlen) + " nil)))"),
            ("         (fv1 (o2-fv-loop 0 " + str(iters) + " fv0 " + str(vlen) + "))"),
            "         (vv0 (vec 0 0 0 0 0 0 0 0))",
            ("         (vv1 (o2-vv-loop 0 " + str(iters) + " vv0 8))"),
            "         (al0 (i64-vec-make 4 7))",
            "         (al1 (o2-iv-loop 0 4 al0 4))",
            ("         (lc (f64->int (o2-licm-loop (f64 0) (f64 " + k1 + ") (f64 " + k2 + ") " + str(ln) + "))))"),
            "    (list sh cl (i64-vec-sum iv1) (f64->int (f64-vec-sum fv1))",
            "          (o2-vec-sum vv1 0 8 0) (i64-vec-ref al0 0) (i64-vec-ref al1 0) lc)))"
        ],
        "\n"
    )
    return (s7, src)

# Synthesize the default AOT -O2 stress program (including __xa_licm_0 collision testing).
def xaf_gen_o2_stress_prog(seed: int):
    return xaf_gen_o2_stress_prog_ex(seed, None)

# Pool of out-of-bounds and fixnum-extreme indices for adversarial bounds-check fuzzing.
def xaf_adv_oob_pool() -> XafzStrList:
    return ["1000", "-1000", "99", "-99", "1152921504606846975", "-1152921504606846976"]

# Pool of ill-typed runtime values used to provoke dynamic type-tag errors under xa-try.
def xaf_adv_bad_pool() -> XafzStrList:
    return ["0", "nil", "t", "(vec 1 2)", "'(1 2)", "(f64 1)"]

# Synthesize one adversarial xa-try check probing OOB indexing or wrong-type string/vector operations.
def xaf_adv_pick_one(seed: int, idx: int):
    s2, oob = xaf_rng_pick(seed, xaf_adv_oob_pool())
    s3, bad = xaf_rng_pick(s2, xaf_adv_bad_pool())
    s4, kind = xaf_rng_range(s3, 14)
    expr = (lambda __xar_k: (("(adv-err-p (xa-try (lambda () (string-ref \"a\" " + oob + "))))") if al_equal(__xar_k, 0) else (("(adv-err-p (xa-try (lambda () (char-code-at \"abc\" " + oob + "))))") if al_equal(__xar_k, 1) else (("(adv-err-p (xa-try (lambda () (vec-ref (vec 1 2) " + oob + "))))") if al_equal(__xar_k, 2) else (("(adv-err-p (xa-try (lambda () (i64-vec-ref (i64-vec-make 2 7) " + oob + "))))") if al_equal(__xar_k, 3) else (("(adv-err-p (xa-try (lambda () (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 1))) " + oob + "))))") if al_equal(__xar_k, 4) else (("(stringp (substring \"abc\" " + oob + " 2))") if al_equal(__xar_k, 5) else (("(adv-err-p (xa-try (lambda () (string-ref (adv-dyn " + bad + ") 0))))") if al_equal(__xar_k, 6) else (("(adv-err-p (xa-try (lambda () (substring (adv-dyn " + bad + ") 0 1))))") if al_equal(__xar_k, 7) else (("(adv-err-p (xa-try (lambda () (string-length (adv-dyn " + bad + ")))))") if al_equal(__xar_k, 8) else (("(adv-err-p (xa-try (lambda () (char-code (adv-dyn " + bad + ")))))") if al_equal(__xar_k, 9) else (("(adv-err-p (xa-try (lambda () (string-downcase (adv-dyn " + bad + ")))))") if al_equal(__xar_k, 10) else (("(adv-err-p (xa-try (lambda () (string-append (adv-dyn " + bad + ") \"x\"))))") if al_equal(__xar_k, 11) else (("(adv-err-p (xa-try (lambda () (string-eq-at (adv-dyn " + bad + ") 0 \"a\"))))") if al_equal(__xar_k, 12) else ("(adv-err-p (xa-try (lambda () (string-find (adv-dyn " + bad + ") \"a\" 0))))")))))))))))))))(kind)
    return (s4, expr)

# Generate a list of k adversarial safety check expressions for a single fuzz program.
def xaf_adv_gen_list(seed: int, k: int, acc: XafzStrList):
    if (k <= 0):
        return (seed, reverse(acc))
    else:
        s2, e = xaf_adv_pick_one(seed, k)
        return xaf_adv_gen_list(s2, al_wrap((k - 1)), cons(e, acc))

# Synthesize a !try adversarial safety program pairing mandatory core probes with randomized OOB/type checks.
def xaf_gen_adv_prog(seed: int):
    s2, checks = xaf_adv_gen_list(seed, 7, None)
    all_chks = cons(
        "(adv-err-p (xa-try (lambda () (string-length (adv-dyn 0)))))",
        cons(
            "(adv-err-p (xa-try (lambda () (char-code (adv-dyn 0)))))",
            cons(
                "(adv-err-p (xa-try (lambda () (symbol-to-string (adv-dyn 0)))))",
                cons("(adv-err-p (xa-try (lambda () (string-to-number (adv-dyn 0)))))", checks)
            )
        )
    )
    src = string_join(
        [
            "(def adv-dyn (x) x)",
            "(def adv-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
            "(def fuzz-main () !try",
            ("  (list " + string_join(all_chks, " ") + "))")
        ],
        "\n"
    )
    return (s2, src)

# Pool of large f64 factors whose product overflows fixnum into BigInt during f64->int conversion.
def xaf_big_f64_mul_pool() -> XafzStrList:
    return ["1500000000", "2000000000", "2500000000", "3000000000", "4000000000", "-2000000000", "-3000000000"]

# Pool of small prime multipliers for closure and multi-value stress expressions.
def xaf_small_coef_pool() -> XafzStrList:
    return ["2", "3", "5", "7", "11"]

# First disjoint pool of string keys for HAMT map put/get/del stress.
def xaf_str_key_pool_a() -> XafzStrList:
    return ["\"ka\"", "\"alpha\"", "\"k0\"", "\"red\""]

# Second disjoint pool of string keys for HAMT map put/get/del stress.
def xaf_str_key_pool_b() -> XafzStrList:
    return ["\"kb\"", "\"beta\"", "\"k1\"", "\"blue\""]

# Third disjoint pool of string keys for HAMT map put/get/del stress.
def xaf_str_key_pool_c() -> XafzStrList:
    return ["\"kc\"", "\"gamma\"", "\"k2\"", "\"green\""]

# First disjoint pool of integer keys for HAMT map put/get/del stress.
def xaf_int_key_pool_a() -> XafzStrList:
    return ["-7", "-3", "101", "505"]

# Second disjoint pool of integer keys for HAMT map put/get/del stress.
def xaf_int_key_pool_b() -> XafzStrList:
    return ["77", "202", "999", "-42"]

# Synthesize a comprehensive stress program targeting builtin shadowing, closures, multi-values, HAMT maps, f64->int BigInt, and GC64K TCO.
def xaf_gen_jit_stress_prog(seed: int):
    s1, k1 = xaf_rng_pick(seed, xaf_small_int_pool())
    s2, k2 = xaf_rng_pick(s1, xaf_small_int_pool())
    s3, k3 = xaf_rng_pick(s2, xaf_small_int_pool())
    s4, c1 = xaf_rng_pick(s3, xaf_small_coef_pool())
    s5, c2 = xaf_rng_pick(s4, xaf_small_coef_pool())
    s6, c3 = xaf_rng_pick(s5, xaf_small_coef_pool())
    s7, sk1 = xaf_rng_pick(s6, xaf_str_key_pool_a())
    s8, sk2 = xaf_rng_pick(s7, xaf_str_key_pool_b())
    s9, sk3 = xaf_rng_pick(s8, xaf_str_key_pool_c())
    s10, ik1 = xaf_rng_pick(s9, xaf_int_key_pool_a())
    s11, ik2 = xaf_rng_pick(s10, xaf_int_key_pool_b())
    s12, big_mul = xaf_rng_pick(s11, xaf_big_f64_mul_pool())
    s13, mv_raw = xaf_rng_range(s12, 12)
    s14, it_raw = xaf_rng_range(s13, 141)
    s15, top_sh_kind = xaf_rng_range(s14, 2)
    s16, bi_sh_kind = xaf_rng_range(s15, 2)
    mv_n = al_wrap((4 + mv_raw))
    tco_iters = al_wrap((120 + it_raw))
    top_sh_def = (
        "(def i64-vec-len (x) (cat \"sh:\" (str x)))"
        if al_num_eq(top_sh_kind, 0)
        else "(def i64-vec-len (x) (list \"sh\" x (+ x 1)))"
    )
    bi_clo = (
        ("(lambda (v) (cat \"v:\" (str (+ (* v " + c1 + ") " + c2 + "))))")
        if al_num_eq(bi_sh_kind, 0)
        else ("(lambda (v) (+ (* v " + c1 + ") " + c2 + "))")
    )
    src = string_join(
        [
            top_sh_def,
            ("(def error (x) (if (numberp x) (+ x " + k1 + ") 0))"),
            "(def- f-id (v) v)",
            "(def f-typed-id ((n int)) -> int n)",
            "(def f-shad-bi (vec-len x) (vec-len x))",
            "(def f-shad-fx (fx+ x y) (fx+ x y))",
            "(def f-shad-fx2 (fx+ x) (progn (fx+ x \"ok\") x))",
            "(def- f-mv2 ((a i64) (b i64))",
            "  (values (+ a b) (- a b)))",
            "(def- f-mv3 ((n i64) (s i64) (p i64))",
            "  (if (fx<= n 0)",
            "    (values s p (+ s p))",
            ("    (f-mv3 (fx- n 1) (+ s n) (+ p (fx* n " + c2 + ")))))"),
            "(def- f-mk-clo ((base i64) (mult i64))",
            "  (let ((tag (cons base mult)))",
            "    (lambda (u v) (+ (* (+ u (car tag)) (cdr tag)) v))))",
            "(def- f-gc-tco ((i i64) (n i64) (lacc list) (vacc vec) (macc map) (sacc i64))",
            "  (if (fx>= i n)",
            "    (list sacc (len lacc) (vec-ref vacc 0) (vec-ref vacc 3) (len macc))",
            "    (let* ((nv (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3) (fx+ i 4) (fx+ i 5)))",
            "           (nl (cons (fx+ i (vec-ref nv 2)) lacc))",
            "           (nm (put macc (fxmod i 16) (vec-ref nv 1))))",
            "      (f-gc-tco (fx+ i 1) n nl nv nm (fx+ sacc (vec-ref nv 4))))))",
            "(def fuzz-main ()",
            ("  (bind (mv-a mv-b) (f-mv2 " + k1 + " " + k2 + ")"),
            ("    (bind (mv-s mv-p mv-t) (f-mv3 " + str(mv_n) + " mv-a mv-b)"),
            ("      (let* ((sh-top (f-id (i64-vec-len " + k2 + ")))"),
            ("             (sh-err (if nil \"dead\" (error " + k3 + ")))"),
            ("             (sh-bi (f-shad-bi " + bi_clo + " " + k1 + "))"),
            ("             (sh-fx (f-shad-fx (lambda (u v) (+ u (* v " + c3 + "))) " + k2 + " " + k3 + "))"),
            ("             (sh-fx2 (f-shad-fx2 (lambda (u s) s) (f-typed-id " + k2 + ")))"),
            ("             (clo (f-mk-clo " + k1 + " " + c2 + "))"),
            ("             (fc1 (funcall clo " + k2 + " " + k3 + "))"),
            ("             (fc2 (apply clo (list " + k3 + " " + k1 + ")))"),
            ("             (m0 (map " + sk1 + " " + k1 + " " + ik1 + " " + k2 + "))"),
            ("             (m1 (put (put m0 " + sk2 + " " + k3 + ") " + ik2 + " (+ " + k1 + " " + k2 + ")))"),
            ("             (m2 (del m1 " + sk1 + "))"),
            ("             (m3 (put (del m2 " + ik1 + ") " + sk3 + " (+ " + k2 + " " + k3 + ")))"),
            ("             (m-res (list (get m0 " + sk1 + ") (has m2 " + sk1 + ") (has m1 " + sk1 + ")"),
            ("                          (get m3 " + sk2 + ") (get m3 " + sk3 + ") (has m3 " + ik1 + ")"),
            ("                          (get m3 " + ik2 + ") (len m3)))"),
            ("             (fi-sm (f64->int (f64+ (f64 " + k1 + ") (f64* (f64 " + k2 + ") (f64 " + c3 + ")))))"),
            ("             (ii-sm (int (f64- (f64 " + k3 + ") (f64 " + k1 + "))))"),
            ("             (fb-big (f64* (f64 1000000000) (f64 " + big_mul + ")))"),
            "             (bi1 (f64->int fb-big))",
            "             (bi2 (int fb-big))",
            ("             (bi-res (list bi1 (+ bi1 " + k1 + ") bi2 (- bi2 " + k2 + ") (+ bi1 bi2)))"),
            ("             (tco-res (f-gc-tco 0 " + str(tco_iters) + " nil (vec 0 0 0 0) (map) 0)))"),
            "        (list sh-top sh-err sh-bi sh-fx sh-fx2",
            "              (list mv-a mv-b mv-s mv-p mv-t)",
            "              (list fc1 fc2) m-res",
            "              (list fi-sm ii-sm) bi-res tco-res)))))"
        ],
        "\n"
    )
    return (s16, src)

# Return the 5 deterministic curated regression programs run under --self-test across all generator families.
def xaf_curated_cases() -> XafzJobList:
    return [
        [
            0,
            "curated-int-boundary",
            string_join(
                [
                    "(def f-help ((a i64) (b i64)) -> i64",
                    "  (if (fx< a b) (fx+ a 1) (fx- b 1)))",
                    "(def fuzz-main ()",
                    "  (let* ((x 1152921504606846975)",
                    "         (y (- 0 1152921504606846976))",
                    "         (z (fx+ x 1)))",
                    "    (+ (+ x y) (+ z (f-help x 0)))))"
                ],
                "\n"
            )
        ],
        [
            1,
            "curated-adt-struct",
            string_join(
                [
                    "(data FTree (FZero) (FLeaf (v i64)) (FNode (l FTree) (r FTree)))",
                    "(struct FPair (a i64) (b i64))",
                    "(def eval-ft ((tr FTree)) -> i64",
                    "  (match tr",
                    "    ((FZero) 0)",
                    "    ((FLeaf v) v)",
                    "    ((FNode (FLeaf x) (FLeaf y)) (+ x y))",
                    "    ((FNode l r) (+ (eval-ft l) (eval-ft r)))))",
                    "(def fuzz-main () -> i64",
                    "  (let ((p (fpair-with-a (make-fpair 10 20) 30))",
                    "        (tr (FNode (FLeaf 7) (FNode (FLeaf 8) (FZero)))))",
                    "    (match tr",
                    "      ((FNode (FLeaf a) (FNode (FLeaf b) _)) (+ (+ a b) (+ (fpair-a p) (fpair-b p))))",
                    "      (t (eval-ft tr)))))"
                ],
                "\n"
            )
        ],
        [
            2,
            "curated-o2-stress",
            string_join(
                [
                    "(def- o2-shad ((x i64) (y i64) (z i64) g)",
                    "  (let ((a (cons x y)) (fx+ g))",
                    "    (fx+ (fx+ x y) (fx+ (car a) z))))",
                    "(def- o2-iv ((i i64) (n i64) (v i64-vec)) -> i64-vec",
                    "  (if (fx>= i n) v (o2-iv (fx+ i 1) n (i64-vec-set v i (fx* i 2)))))",
                    "(def- o2-licm ((a f64) (b f64) (n i64)) -> f64",
                    "  (if (fx<= n 0) a (let ((__xa_licm_0 (f64 777))) (o2-licm (f64+ a (f64+ b b)) b (fx- n 1)))))",
                    "(def fuzz-main ()",
                    "  (let ((v (o2-iv 0 10 (i64-vec-make 10 0))))",
                    "    (list (o2-shad 3 4 5 (lambda (u v) (+ u (* v 2)))) (i64-vec-sum v) (f64->int (o2-licm (f64 0) (f64 3) 4)))))"
                ],
                "\n"
            )
        ],
        [
            3,
            "curated-adv-safety",
            string_join(
                [
                    "(def adv-dyn (x) x)",
                    "(def adv-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
                    "(def fuzz-main () !try",
                    "  (list",
                    "    (adv-err-p (xa-try (lambda () (string-ref \"a\" 1000))))",
                    "    (adv-err-p (xa-try (lambda () (string-ref \"a\" -1000))))",
                    "    (adv-err-p (xa-try (lambda () (string-ref (adv-dyn 0) 0))))",
                    "    (adv-err-p (xa-try (lambda () (string-length (adv-dyn 0)))))",
                    "    (adv-err-p (xa-try (lambda () (char-code (adv-dyn 0)))))",
                    "    (adv-err-p (xa-try (lambda () (substring (adv-dyn 0) 0 1))))",
                    "    (adv-err-p (xa-try (lambda () (char-code-at \"abc\" 99))))",
                    "    (adv-err-p (xa-try (lambda () (vec-ref (vec 1 2) 9))))))"
                ],
                "\n"
            )
        ],
        [
            4,
            "curated-jit-shadow-hamt-mv",
            string_join(
                [
                    "(def i64-vec-len (x) (cat \"sh:\" (str x)))",
                    "(def error (x) (if (numberp x) (+ x 11) 0))",
                    "(def- f-id (v) v)",
                    "(def f-typed-id ((n int)) -> int n)",
                    "(def f-shad-bi (vec-len x) (vec-len x))",
                    "(def f-shad-fx (fx+ x y) (fx+ x y))",
                    "(def f-shad-fx2 (fx+ x) (progn (fx+ x \"ok\") x))",
                    "(def- f-mv2 ((a i64) (b i64)) (values (+ a b) (- a b)))",
                    "(def- f-mv3 ((n i64) (s i64) (p i64))",
                    "  (if (fx<= n 0) (values s p (+ s p))",
                    "    (f-mv3 (fx- n 1) (+ s n) (+ p (fx* n 3)))))",
                    "(def- f-mk-clo ((base i64) (mult i64))",
                    "  (let ((tag (cons base mult)))",
                    "    (lambda (u v) (+ (* (+ u (car tag)) (cdr tag)) v))))",
                    "(def- f-gc-tco ((i i64) (n i64) (lacc list) (vacc vec) (macc map) (sacc i64))",
                    "  (if (fx>= i n)",
                    "    (list sacc (len lacc) (vec-ref vacc 0) (vec-ref vacc 3) (len macc))",
                    "    (let* ((nv (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3) (fx+ i 4) (fx+ i 5)))",
                    "           (nl (cons (fx+ i (vec-ref nv 2)) lacc))",
                    "           (nm (put macc (fxmod i 16) (vec-ref nv 1))))",
                    "      (f-gc-tco (fx+ i 1) n nl nv nm (fx+ sacc (vec-ref nv 4))))))",
                    "(def fuzz-main ()",
                    "  (bind (mv-a mv-b) (f-mv2 17 5)",
                    "    (bind (mv-s mv-p mv-t) (f-mv3 10 mv-a mv-b)",
                    "      (let* ((sh-top (f-id (i64-vec-len 42)))",
                    "             (sh-err (if nil \"dead\" (error 9)))",
                    "             (sh-bi (f-shad-bi (lambda (v) (cat \"v:\" (str (+ v 5)))) 7))",
                    "             (sh-fx (f-shad-fx (lambda (u v) (+ u (* v 3))) 4 6))",
                    "             (sh-fx2 (f-shad-fx2 (lambda (u s) s) (f-typed-id 7)))",
                    "             (clo (f-mk-clo 10 3))",
                    "             (fc1 (funcall clo 4 5))",
                    "             (fc2 (apply clo (list 6 7)))",
                    "             (m0 (map \"alpha\" 10 -7 20))",
                    "             (m1 (put (put m0 \"beta\" 30) 202 40))",
                    "             (m2 (del m1 \"alpha\"))",
                    "             (m3 (put (del m2 -7) \"gamma\" 50))",
                    "             (m-res (list (get m0 \"alpha\") (has m2 \"alpha\") (has m1 \"alpha\")",
                    "                          (get m3 \"beta\") (get m3 \"gamma\") (has m3 -7)",
                    "                          (get m3 202) (len m3)))",
                    "             (fi-sm (f64->int (f64+ (f64 7) (f64* (f64 11) (f64 3)))))",
                    "             (ii-sm (int (f64- (f64 42) (f64 17))))",
                    "             (fb-big (f64* (f64 1000000000) (f64 2000000000)))",
                    "             (bi1 (f64->int fb-big))",
                    "             (bi2 (int fb-big))",
                    "             (bi-res (list bi1 (+ bi1 1) bi2 (+ bi2 2) (+ bi1 bi2)))",
                    "             (tco-res (f-gc-tco 0 180 nil (vec 0 0 0 0) (map) 0)))",
                    "        (list sh-top sh-err sh-bi sh-fx sh-fx2",
                    "              (list mv-a mv-b mv-s mv-p mv-t)",
                    "              (list fc1 fc2) m-res",
                    "              (list fi-sm ii-sm) bi-res tco-res)))))"
                ],
                "\n"
            )
        ]
    ]

# Locate an executable Lean 4 binary from an explicit path, owner-verified ~/.local/~/.elan installs, or PATH.
# !caps: (!fs-ro !exec)
def xaf_resolve_lean(explicit: Any) -> Any:
    if ((not (explicit is None)) and al_truthy(xaf_executable_p(explicit))):
        return explicit
    else:
        sh_cmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac"
        ex = sys_exec(["/bin/sh", "-c", sh_cmd], "")
        found = (xaf_trim(nth(1, ex)) if al_num_eq(nth(0, ex), 0) else "")
        if ((al_len(found) > 0) and al_truthy(xaf_executable_p(found))):
            return found
        elif al_truthy(xaf_executable_p("/usr/local/bin/lean")):
            return "/usr/local/bin/lean"
        elif al_truthy(xaf_executable_p("/usr/bin/lean")):
            return "/usr/bin/lean"
        else:
            return None

# Execute a subprocess and classify exit codes into ok output, normal failure, or signal crash diagnostics.
# !caps: !exec
def xaf_run_cmd(argv: XafzStrList, label: str):
    res = sys_exec(argv, "")
    rc = nth(0, res)
    out = nth(1, res)
    err = nth(2, res)
    if ((rc < 0) or (rc >= 128)):
        return (None, (label + " SIGNAL CRASH rc=" + str(rc) + " out=" + xaf_trunc(out, 160) + " err=" + xaf_trunc(err, 160)))
    elif (not al_num_eq(rc, 0)):
        return (None, (label + " failed rc=" + str(rc) + " out=" + xaf_trunc(out, 160) + " err=" + xaf_trunc(err, 160)))
    else:
        return (True, out)

# Parenthesize negative integer literals so they parse unambiguously in Lean 4 theorem statements.
def xaf_format_lean_int(s: str) -> str:
    if ((al_len(s) > 0) and al_num_eq(al_at(s, 0), 45)):
        return ("(" + s + ")")
    else:
        return s

# Scan forward from an offset to the next LF byte or end of string.
def xaf_find_nl(s: str, i: int, n: int) -> int:
    return xaf_scan_left_while(s, i, n, (lambda c: al_bool((not al_num_eq(c, 10)))))

# Whitelist standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound) for oracle proofs.
def xaf_allowed_axiom_p(ax: str) -> bool:
    return (al_equal(ax, "propext") or (al_equal(ax, "Classical.choice") or al_equal(ax, "Quot.sound")))

# Validate every comma-separated axiom name reported by Lean's #print axioms against the whitelist.
def xaf_check_axioms_csv(s: str, i: int, n: int) -> XafzOkAny:
    if (i > n):
        return cons(True, None)
    else:
        comma = string_find(s, ",", i)
        end = (n if (comma < 0) else comma)
        item = xaf_trim(al_sub(s, i, end))
        nxt = (al_wrap((n + 1)) if (comma < 0) else al_wrap((comma + 1)))
        if al_num_eq(al_len(item), 0):
            return xaf_check_axioms_csv(s, nxt, n)
        elif al_truthy(xaf_allowed_axiom_p(item)):
            return xaf_check_axioms_csv(s, nxt, n)
        else:
            return cons(None, item)

# Scan Lean 4 output line by line to reject warnings/forbidden axioms and require an oracle_match axiom report.
def xaf_verify_oracle_axioms_loop(text: str, i: int, n: int, found_ok: bool) -> XafzOkAny:
    if (i >= n):
        if al_truthy(found_ok):
            return cons(True, None)
        else:
            return cons(None, "missing #print axioms oracle_match report")
    else:
        nl = xaf_find_nl(text, i, n)
        line = al_sub(text, i, nl)
        nxt = (al_wrap((nl + 1)) if (nl < n) else n)
        low = string_downcase(line)
        if al_truthy(xaf_contains(low, "warning:")):
            return cons(None, ("lean emitted warning: " + xaf_trunc(line, 160)))
        else:
            noax_p = xaf_contains(line, "'oracle_match' does not depend on any axioms")
            dep_pos = string_find(line, "' depends on axioms: [", 0)
            if al_truthy(noax_p):
                return xaf_verify_oracle_axioms_loop(text, nxt, n, True)
            elif (dep_pos >= 0):
                lb = al_wrap((dep_pos + 22))
                rb = string_find(line, "]", lb)
                if (rb < 0):
                    return cons(None, ("malformed axiom line: " + xaf_trunc(line, 160)))
                else:
                    chk = xaf_check_axioms_csv(al_sub(line, lb, rb), 0, al_wrap((rb - lb)))
                    if (head(chk) is None):
                        return cons(None, ("forbidden axiom in Lean oracle: " + tail(chk)))
                    else:
                        return xaf_verify_oracle_axioms_loop(text, nxt, n, (found_ok if al_truthy(found_ok) else xaf_contains(line, "'oracle_match' depends on axioms:")))
            else:
                return xaf_verify_oracle_axioms_loop(text, nxt, n, found_ok)

# Extract a fuzz case to Lean 4 via alien-lean, append an oracle_match decide theorem, and kernel-check it with zero sorry/warnings.
# !caps: (!fs !exec)
def xaf_verify_lean_oracle(cfg: XafzCfg, td: str, case_id: str, lp: str, native_out: str) -> Any:
    lean_tool = cfg.get("lean")
    lean_bin = cfg.get("lean-bin")
    if ((lean_bin is None) or (not al_truthy(xaf_file_exists_p(lean_tool)))):
        return (case_id + " Lean oracle requested but lean tool/binary unavailable")
    else:
        lean_file = xaf_path_join(td, (case_id + ".lean"))
        ok_ex, msg_ex = xaf_run_cmd([lean_tool, "--file", lp, "--module", "FuzzCheck", "--out", lean_file], (case_id + " alien-lean"))
        if (ok_ex is None):
            return msg_ex
        else:
            lsrc = read_file(lean_file)
            lint = xaf_format_lean_int(native_out)
            has_typed = xaf_contains(lsrc, "def fuzz_main_typed")
            thm = (
                ("\n-- Differential fuzz oracle\n" + "theorem oracle_match : FuzzCheck.fuzz_main_typed = " + lint + " := by decide\n" + "#print axioms oracle_match\n")
                if al_truthy(has_typed)
                else ("\n-- Differential fuzz oracle (BigInt/AVal)\n" + "theorem oracle_match : FuzzCheck.fuzz_main = .int " + lint + " := by decide\n" + "#print axioms oracle_match\n")
            )
            full_lean = (lsrc + thm)
            if al_truthy(xaf_contains(full_lean, "sorry")):
                return (case_id + " generated Lean file contains sorry")
            else:
                write_file(lean_file, full_lean)
                res = sys_exec([lean_bin, lean_file], "")
                rc = nth(0, res)
                out = nth(1, res)
                err = nth(2, res)
                full_out = (out + "\n" + err)
                bt_sorry = ("uses " + bytes_byte(96) + "sorry" + bytes_byte(96))
                if ((rc < 0) or (rc >= 128)):
                    return (case_id + " lean SIGNAL CRASH rc=" + str(rc))
                elif (not al_num_eq(rc, 0)):
                    return (case_id + " lean oracle mismatch rc=" + str(rc) + " expected=" + native_out + " err=" + xaf_trunc(err, 240) + " out=" + xaf_trunc(out, 240))
                elif (al_truthy(xaf_contains(full_out, "sorryAx")) or
                    al_truthy(xaf_contains(full_out, "uses 'sorry'")) or
                    al_truthy(xaf_contains(full_out, bt_sorry))):
                    return (case_id + " lean oracle used sorryAx/sorry")
                else:
                    ax_chk = xaf_verify_oracle_axioms_loop(full_out, 0, al_len(full_out), None)
                    if (head(ax_chk) is None):
                        return (case_id + " lean oracle axiom/warning check failed: " + tail(ax_chk))
                    else:
                        return None

# Run the live alien-ir-verify CFG verifier on a fuzz program and require an explicit IR-VERIFY PASS marker.
# !caps: !exec
def xaf_verify_ir_case(cfg: XafzCfg, case_id: str, lp: str) -> Any:
    if (not al_truthy(cfg.get("ir-verify"))):
        return None
    else:
        ir_ver = cfg.get("ir-verifier")
        comp = cfg.get("compiler")
        res = sys_exec([ir_ver, "--compiler", comp, "--file", lp], "")
        rc = nth(0, res)
        out = nth(1, res)
        err = nth(2, res)
        if ((rc < 0) or (rc >= 128)):
            return (case_id + " alien-ir-verify SIGNAL CRASH rc=" + str(rc) + " out=" + xaf_trunc(out, 320) + " err=" + xaf_trunc(err, 320))
        elif (not al_num_eq(rc, 0)):
            return (case_id + " alien-ir-verify FAILED rc=" + str(rc) + " out=" + xaf_trunc(out, 320) + " err=" + xaf_trunc(err, 320))
        elif (not al_truthy(xaf_contains(out, "IR-VERIFY PASS"))):
            return (case_id + " alien-ir-verify missing IR-VERIFY PASS marker" + " out=" + xaf_trunc(out, 320) + " err=" + xaf_trunc(err, 320))
        else:
            return None

# Compile and execute an adversarial !try case across -O1, -O2, and GC64K, ensuring all guards fire with parity and pass IR verification.
# !caps: !exec
def xaf_verify_adv_case(cfg: XafzCfg, td: str, case_id: str, lp: str) -> Any:
    comp = cfg.get("compiler")
    bp1 = xaf_path_join(td, (case_id + "_o1"))
    bp2 = xaf_path_join(td, (case_id + "_o2"))
    ok_c1, m_c1 = xaf_run_cmd([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp1], (case_id + " compile -O1"))
    if (ok_c1 is None):
        return m_c1
    else:
        ok_c2, m_c2 = xaf_run_cmd([comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp, "--out-elf", bp2], (case_id + " compile -O2"))
        if (ok_c2 is None):
            return m_c2
        else:
            ok1, out1 = xaf_run_cmd([bp1, "--call", "fuzz-main"], (case_id + " run -O1"))
            if (ok1 is None):
                return out1
            else:
                ok2, out2 = xaf_run_cmd([bp2, "--call", "fuzz-main"], (case_id + " run -O2"))
                if (ok2 is None):
                    return out2
                else:
                    okg, outg = xaf_run_cmd([bp2, "--gc-size", "65536", "--call", "fuzz-main"], (case_id + " run GC64K"))
                    if (okg is None):
                        return outg
                    else:
                        s1 = xaf_trim(out1)
                        s2 = xaf_trim(out2)
                        sg = xaf_trim(outg)
                        if al_truthy(xaf_contains(s1, "nil")):
                            return (case_id + " adv check returned nil in -O1: " + s1)
                        elif (not al_equal(s1, s2)):
                            return (case_id + " adv -O1 vs -O2 mismatch: O1=" + s1 + " O2=" + s2)
                        elif (not al_equal(s1, sg)):
                            return (case_id + " adv -O2 vs GC64K mismatch: O2=" + s2 + " GC=" + sg)
                        else:
                            return xaf_verify_ir_case(cfg, case_id, lp)

# Run the full differential pipeline on a pure case: -O1, -O2, GC64K, alien-opt + -O2, alien-eval, optional IR verify, and Lean 4 oracle.
# !caps: (!fs !exec)
def xaf_verify_pure_case(cfg: XafzCfg, td: str, case_id: str, mode: int, lp: str) -> Any:
    comp = cfg.get("compiler")
    eval_bin = cfg.get("eval")
    opt_bin = cfg.get("opt")
    bp1 = xaf_path_join(td, (case_id + "_o1"))
    bp2 = xaf_path_join(td, (case_id + "_o2"))
    lp_opt = xaf_path_join(td, (case_id + "_opt.aln"))
    bp_opt = xaf_path_join(td, (case_id + "_opt_o2"))
    ok_c1, m_c1 = xaf_run_cmd([comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp1], (case_id + " compile -O1"))
    if (ok_c1 is None):
        return m_c1
    else:
        ok_c2, m_c2 = xaf_run_cmd([comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp, "--out-elf", bp2], (case_id + " compile -O2"))
        if (ok_c2 is None):
            return m_c2
        else:
            ok1, out1 = xaf_run_cmd([bp1, "--call", "fuzz-main"], (case_id + " run -O1"))
            if (ok1 is None):
                return out1
            else:
                ok2, out2 = xaf_run_cmd([bp2, "--call", "fuzz-main"], (case_id + " run -O2"))
                if (ok2 is None):
                    return out2
                else:
                    okg, outg = xaf_run_cmd([bp2, "--gc-size", "65536", "--call", "fuzz-main"], (case_id + " run GC64K"))
                    if (okg is None):
                        return outg
                    else:
                        s1 = xaf_trim(out1)
                        s2 = xaf_trim(out2)
                        sg = xaf_trim(outg)
                        if (not al_equal(s1, s2)):
                            return (case_id + " -O1 vs -O2 mismatch: O1=" + s1 + " O2=" + s2)
                        elif (not al_equal(s1, sg)):
                            return (case_id + " -O2 vs GC64K mismatch: O2=" + s2 + " GC=" + sg)
                        else:
                            e_opt = (
                                (case_id + " alien-opt binary not found: " + opt_bin)
                                if (not al_truthy(xaf_file_exists_p(opt_bin)))
                                else (
                                    lambda oko, mo:
                                        (
                                            mo
                                            if (oko is None)
                                            else (
                                                lambda okco, mco:
                                                    (
                                                        mco
                                                        if (okco is None)
                                                        else (
                                                            lambda okro, outo:
                                                                (outo if (okro is None) else (None if al_equal(xaf_trim(outo), s1) else (case_id + " OPT-O2 mismatch: O1=" + s1 + " OPT=" + xaf_trim(outo))))
                                                        )(*(xaf_run_cmd([bp_opt, "--call", "fuzz-main"], (case_id + " run opt-O2"))))
                                                    )
                                            )(*(xaf_run_cmd([comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp_opt, "--out-elf", bp_opt], (case_id + " compile opt-O2"))))
                                        )
                                )(*(xaf_run_cmd([opt_bin, "--file", lp, "--out", lp_opt], (case_id + " alien-opt"))))
                            )
                            if (not (e_opt is None)):
                                return e_opt
                            else:
                                e_ev = (
                                    (case_id + " alien-eval binary not found: " + eval_bin)
                                    if (not al_truthy(xaf_file_exists_p(eval_bin)))
                                    else (
                                        lambda okev, outev:
                                            (outev if (okev is None) else (None if al_equal(xaf_trim(outev), s1) else (case_id + " eval mismatch: O1=" + s1 + " EVAL=" + xaf_trim(outev))))
                                    )(*(xaf_run_cmd([eval_bin, "--eval-file", lp, "--call", "fuzz-main"], (case_id + " alien-eval"))))
                                )
                                if (not (e_ev is None)):
                                    return e_ev
                                else:
                                    e_ir = xaf_verify_ir_case(cfg, case_id, lp)
                                    if (not (e_ir is None)):
                                        return e_ir
                                    elif (al_truthy(cfg.get("lean-oracle")) and (al_num_eq(mode, 0) or al_num_eq(mode, 1))):
                                        return xaf_verify_lean_oracle(cfg, td, case_id, lp, s1)
                                    else:
                                        return None

# Materialize a fuzz case source file in the temp workspace and dispatch to either adversarial or pure verification.
# !caps: (!fs !exec)
def xaf_run_case(cfg: XafzCfg, td: str, case_id: str, mode: int, src: str) -> Any:
    lp = xaf_path_join(td, (case_id + ".aln"))
    write_file(lp, src)
    if al_num_eq(mode, 3):
        return xaf_verify_adv_case(cfg, td, case_id, lp)
    else:
        return xaf_verify_pure_case(cfg, td, case_id, mode, lp)

# Sequentially execute curated --self-test cases, stopping on the first mismatch while tallying Lean and IR checks.
# !caps: (!fs !exec)
def xaf_run_curated_loop(cfg: XafzCfg, td: str, cases: XafzJobList, lean_cnt: int, ir_cnt: int):
    if (cases is None):
        return (None, lean_cnt, ir_cnt)
    else:
        c = head(cases)
        mode = nth(0, c)
        cname = nth(1, c)
        src = nth(2, c)
        err = xaf_run_case(cfg, td, cname, mode, src)
        if (not (err is None)):
            return (err, lean_cnt, ir_cnt)
        else:
            nlean = (
                al_wrap((lean_cnt + 1))
                if (al_truthy(al_map_get_or(cfg, "lean-oracle", None)) and
                    (al_num_eq(mode, 0) or al_num_eq(mode, 1)))
                else lean_cnt
            )
            nir = (al_wrap((ir_cnt + 1)) if al_truthy(al_map_get_or(cfg, "ir-verify", None)) else ir_cnt)
            return xaf_run_curated_loop(cfg, td, tail(cases), nlean, nir)

# Dispatch a PRNG seed and generator mode (0..4) to the corresponding fuzz program synthesizer.
def xaf_gen_by_mode(seed: int, mode: int):
    __xar_case_k = mode
    if al_equal(__xar_case_k, 0):
        return xaf_gen_int_prog(seed)
    elif al_equal(__xar_case_k, 1):
        return xaf_gen_adt_prog(seed)
    elif al_equal(__xar_case_k, 2):
        return xaf_gen_o2_stress_prog(seed)
    elif al_equal(__xar_case_k, 3):
        return xaf_gen_adv_prog(seed)
    else:
        return xaf_gen_jit_stress_prog(seed)

# Sequentially synthesize and differentially verify random fuzz cases cycling across all 5 generator modes.
# !caps: (!fs !exec)
def xaf_run_fuzz_loop(cfg: XafzCfg, td: str, i: int, total: int, seed: int, lean_cnt: int, ir_cnt: int):
    if (i >= total):
        return (None, lean_cnt, ir_cnt, seed)
    else:
        mode = (i % 5)
        cid = ("fuzz_" + str(i))
        s2, src = xaf_gen_by_mode(seed, mode)
        err = xaf_run_case(cfg, td, cid, mode, src)
        if (not (err is None)):
            return (err, lean_cnt, ir_cnt, s2)
        else:
            nlean = (
                al_wrap((lean_cnt + 1))
                if (al_truthy(al_map_get_or(cfg, "lean-oracle", None)) and
                    (al_num_eq(mode, 0) or al_num_eq(mode, 1)))
                else lean_cnt
            )
            nir = (al_wrap((ir_cnt + 1)) if al_truthy(al_map_get_or(cfg, "ir-verify", None)) else ir_cnt)
            return xaf_run_fuzz_loop(cfg, td, al_wrap((i + 1)), total, s2, nlean, nir)

# Dispatch a JIT-batch generator mode (0,1,2,4) to a pure synthesizer safe for in-process JIT sandboxing.
def xaf_gen_jit_batch_by_mode(seed: int, mode: int):
    __xar_case_k = mode
    if al_equal(__xar_case_k, 0):
        return xaf_gen_int_prog(seed)
    elif al_equal(__xar_case_k, 1):
        return xaf_gen_adt_prog(seed)
    elif al_equal(__xar_case_k, 2):
        return xaf_gen_o2_stress_prog_ex(seed, True)
    else:
        return xaf_gen_jit_stress_prog(seed)

# Synthesize a batch of JIT fuzz cases into one S-expression table while sampling up to 16 cases for alien-eval cross-checking.
def xaf_gen_jit_batch_loop(i: int, n: int, seed: int, acc_lines: XafzStrList, eval_cases: XafzEvalCaseList, eval_cnt: int):
    if (i >= n):
        return (seed, string_join(reverse(acc_lines), "\n"), reverse(eval_cases))
    else:
        mode = xaf_nth_list_or([0, 1, 2, 4], (i % 4), 0)
        s2, src = xaf_gen_jit_batch_by_mode(seed, mode)
        datum = ("(" + str(i) + " " + format_sexp(src) + " (" + src + "))")
        take_ev = (al_bool(al_num_eq((i % 5), 0)) and al_bool((eval_cnt < 16)))
        nevs = (cons(cons(i, src), eval_cases) if al_truthy(take_ev) else eval_cases)
        nevc = (al_wrap((eval_cnt + 1)) if al_truthy(take_ev) else eval_cnt)
        return xaf_gen_jit_batch_loop(al_wrap((i + 1)), n, s2, cons(datum, acc_lines), nevs, nevc)

# Return the Alien driver source executed inside --jit-aln to run Tier-1 JIT and sampled Tier-2 seccomp-bpf parity checks.
def xaf_jit_batch_driver_src() -> str:
    return string_join(
        [
            "(def xaf-jb-ok-p (r)",
            "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'ok))))",
            "(def xaf-jb-loop (cases idx total t2-cnt) (!io !jit)",
            "  (if (null cases)",
            "    (progn",
            "      (print (cat \"BATCH_OK \" (str total) \" \" (str t2-cnt)))",
            "      0)",
            "    (let* ((ent (car cases))",
            "           (cid (nth 0 ent))",
            "           (src-str (nth 1 ent))",
            "           (forms (nth 2 ent))",
            "           (r1 (xa-jit-sandbox forms \"fuzz-main\" nil \"none\" 16777216 500000)))",
            "      (if (not (xaf-jb-ok-p r1))",
            "        (progn",
            "          (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier1 JIT failed: \" (format-sexp r1)))",
            "          1)",
            "        (let ((s1 (format-sexp (at r1 1)))",
            "              (do-t2 (fx= (fxmod idx 4) (fxmod (fxshr idx 2) 4))))",
            "          (if (not do-t2)",
            "            (progn",
            "              (print (cat \"CASE \" (str cid) \" \" s1))",
            "              (xaf-jb-loop (cdr cases) (fx+ idx 1) (fx+ total 1) t2-cnt))",
            "            (let ((r2 (xa-jit-sandbox-isolated src-str \"fuzz-main\" nil \"none\" 16777216 500000 5000)))",
            "              (if (not (xaf-jb-ok-p r2))",
            "                (progn",
            "                  (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier2 seccomp JIT failed: \" (format-sexp r2)))",
            "                  1)",
            "                (let ((s2 (format-sexp (at r2 1))))",
            "                  (if (not (equal s1 s2))",
            "                    (progn",
            "                      (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier1 vs Tier2 seccomp mismatch: T1=\" s1 \" T2=\" s2))",
            "                      1)",
            "                    (progn",
            "                      (print (cat \"CASE \" (str cid) \" \" s1))",
            "                      (xaf-jb-loop (cdr cases) (fx+ idx 1) (fx+ total 1) (fx+ t2-cnt 1)))))))))))))",
            "(def xaf-jit-batch-run (cases) (!io !jit)",
            "  (xaf-jb-loop cases 0 0 0))"
        ],
        "\n"
    )

# Parse CASE, BATCH_OK, and BATCH_ERR lines from the JIT batch driver and verify exact case and Tier-2 counts.
def xaf_parse_batch_out_loop(text: str, i: int, n: int, exp_n: int, res_map: XafzStrMap, ok_p: bool, t2_cnt: int):
    if (i >= n):
        if (al_truthy(ok_p) and al_num_eq(al_len(res_map), exp_n)):
            return (True, res_map, t2_cnt, None)
        else:
            return (None, res_map, t2_cnt, ("jit-batch incomplete output: parsed=" + str(al_len(res_map)) + " expected=" + str(exp_n)))
    else:
        nl = xaf_find_nl(text, i, n)
        line = xaf_trim(al_sub(text, i, nl))
        ln = al_len(line)
        nxt = (al_wrap((nl + 1)) if (nl < n) else n)
        if ((ln >= 10) and al_equal(al_sub(line, 0, 10), "BATCH_ERR ")):
            return (None, res_map, t2_cnt, al_sub(line, 10, ln))
        elif ((ln >= 5) and al_equal(al_sub(line, 0, 5), "CASE ")):
            sp = string_find(line, " ", 5)
            if (sp <= 5):
                return (None, res_map, t2_cnt, ("malformed CASE line: " + xaf_trunc(line, 160)))
            else:
                cid_s = al_sub(line, 5, sp)
                val_s = xaf_trim(al_sub(line, al_wrap((sp + 1)), ln))
                return xaf_parse_batch_out_loop(text, nxt, n, exp_n, map_put(res_map, cid_s, val_s), ok_p, t2_cnt)
        elif ((ln >= 9) and al_equal(al_sub(line, 0, 9), "BATCH_OK ")):
            sp = string_find(line, " ", 9)
            if (sp <= 9):
                return (None, res_map, t2_cnt, ("malformed BATCH_OK line: " + xaf_trunc(line, 160)))
            else:
                cnt_n = xaf_parse_uint(al_sub(line, 9, sp))
                t2_n = xaf_parse_uint(xaf_trim(al_sub(line, al_wrap((sp + 1)), ln)))
                if ((cnt_n is None) or
                    (t2_n is None) or
                    (not (al_num_eq(cnt_n, exp_n) and ((exp_n <= 0) or (t2_n > 0))))):
                    return (None, res_map, t2_cnt, ("unexpected BATCH_OK counts: " + xaf_trunc(line, 160)))
                else:
                    return xaf_parse_batch_out_loop(text, nxt, n, exp_n, res_map, True, t2_n)
        else:
            return xaf_parse_batch_out_loop(text, nxt, n, exp_n, res_map, ok_p, t2_cnt)

# Locate the first differing line between normal and GC64K JIT batch transcripts for failure diagnostics.
def xaf_first_line_diff(s1: str, s2: str, i1: int, i2: int, n1: int, n2: int, lno: int) -> str:
    if ((i1 >= n1) and (i2 >= n2)):
        return "outputs differed only in trailing whitespace"
    else:
        nl1 = xaf_find_nl(s1, i1, n1)
        nl2 = xaf_find_nl(s2, i2, n2)
        l1 = ("<EOF>" if (i1 >= n1) else al_sub(s1, i1, nl1))
        l2 = ("<EOF>" if (i2 >= n2) else al_sub(s2, i2, nl2))
        nx1 = (al_wrap((nl1 + 1)) if (nl1 < n1) else n1)
        nx2 = (al_wrap((nl2 + 1)) if (nl2 < n2) else n2)
        if (not al_equal(l1, l2)):
            return ("line " + str(lno) + " NORM=" + xaf_trunc(l1, 120) + " GC64K=" + xaf_trunc(l2, 120))
        else:
            return xaf_first_line_diff(s1, s2, nx1, nx2, n1, n2, al_wrap((lno + 1)))

# Cross-check sampled JIT batch outputs against the standalone alien-eval interpreter.
# !caps: (!fs !exec)
def xaf_verify_jit_eval_loop(eval_bin: str, td: str, eval_cases: XafzEvalCaseList, res_map: XafzStrMap, checked: int):
    if (eval_cases is None):
        return (None, checked)
    else:
        ent = head(eval_cases)
        cid = head(ent)
        src = tail(ent)
        cid_s = str(cid)
        lp = xaf_path_join(td, ("jit_ev_" + cid_s + ".aln"))
        if (not (cid_s in res_map)):
            return (("jit_batch_" + cid_s + " missing JIT result for eval cross-check"), checked)
        else:
            jval = al_map_get_or(res_map, cid_s, "")
            write_file(lp, src)
            okev, outev = xaf_run_cmd([eval_bin, "--eval-file", lp, "--call", "fuzz-main"], ("jit_batch_" + cid_s + " alien-eval"))
            if (okev is None):
                return (outev, checked)
            else:
                ev_s = xaf_trim(outev)
                if (not al_equal(ev_s, jval)):
                    return (("jit_batch_" + cid_s + " JIT vs alien-eval mismatch: JIT=" + jval + " EVAL=" + ev_s), checked)
                else:
                    return xaf_verify_jit_eval_loop(eval_bin, td, tail(eval_cases), res_map, al_wrap((checked + 1)))

# Execute the fast JIT batch harness under normal and GC64K heaps (Tier-1 + Tier-2 seccomp-bpf) and cross-check sampled cases with alien-eval.
# !caps: (!fs !exec)
def xaf_run_jit_batch(cfg: XafzCfg, td: str, jit_n: int, seed: int):
    if (jit_n <= 0):
        return (None, 0, 0)
    else:
        comp = cfg.get("compiler")
        eval_bin = cfg.get("eval")
        data_lp = xaf_path_join(td, "jit_batch.aln")
        drv_lp = xaf_path_join(td, "jit_batch_drv.aln")
        _s2, data_src, eval_cases = xaf_gen_jit_batch_loop(0, jit_n, (seed ^ 1659781337), None, None, 0)
        write_file(data_lp, data_src)
        write_file(drv_lp, xaf_jit_batch_driver_src())
        ok1, out1 = xaf_run_cmd([comp, "--jit-aln", drv_lp, "--call", "xaf-jit-batch-run", "--aln-file-arg", data_lp], "jit-batch Run 1 (Tier1 + Tier2 seccomp)")
        if (ok1 is None):
            return (out1, 0, 0)
        else:
            pok1, res_map, t2_cnt, perr1 = xaf_parse_batch_out_loop(out1, 0, al_len(out1), jit_n, {}, None, 0)
            if (pok1 is None):
                return (("jit-batch Run 1 failed: " + perr1), 0, 0)
            else:
                ok2, out2 = xaf_run_cmd([
    comp,
    "--gc-size",
    "65536",
    "--jit-aln",
    drv_lp,
    "--call",
    "xaf-jit-batch-run",
    "--aln-file-arg",
    data_lp
], "jit-batch Run 2 (GC64K Tier1 + Tier2 seccomp)")
                if (ok2 is None):
                    return (out2, 0, 0)
                else:
                    t1 = xaf_trim(out1)
                    t2 = xaf_trim(out2)
                    if (not al_equal(t1, t2)):
                        return (("jit-batch normal vs GC64K mismatch: " + xaf_first_line_diff(t1, t2, 0, 0, al_len(t1), al_len(t2), 1)), 0, 0)
                    else:
                        eev, je_cnt = xaf_verify_jit_eval_loop(eval_bin, td, eval_cases, res_map, 0)
                        if (not (eev is None)):
                            return (eev, 0, 0)
                        else:
                            return (None, t2_cnt, je_cnt)

# Return the smaller of two fixnum integers.
def xaf_min2(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Pack the read-only worker tool paths and flags into a map for actor pool workers.
def xaf_worker_cfg(comp: str, opt_bin: str, eval_bin: str, ir_ver: str, ir_verify: bool, lean_tool: str, lean_bin: Any, lean_oracle: bool) -> XafzCfg:
    m = {}
    m_2 = map_put(m, "compiler", comp)
    m_3 = map_put(m_2, "opt", opt_bin)
    m_4 = map_put(m_3, "eval", eval_bin)
    m_5 = map_put(m_4, "ir-verifier", ir_ver)
    m_6 = map_put(m_5, "ir-verify", ir_verify)
    m_7 = map_put(m_6, "lean", lean_tool)
    m_8 = map_put(m_7, "lean-bin", lean_bin)
    m_9 = map_put(m_8, "lean-oracle", lean_oracle)
    return m_9

# Execute one queued pool job (either a full differential case or the JIT batch) inside a worker actor.
# !caps: (!fs !exec)
def xaf_exec_pool_job(cfg: XafzCfg, td: str, job: list[Any]) -> list[Any]:
    kind = nth(0, job)
    idx = nth(1, job)
    if al_eq(kind, sym("case")):
        cid = nth(2, job)
        mode = nth(3, job)
        src = nth(4, job)
        err = xaf_run_case(cfg, td, cid, mode, src)
        return [idx, cid, err, 0, 0]
    else:
        jit_n = nth(2, job)
        seed_after = nth(3, job)
        err, t2_n, je_n = xaf_run_jit_batch(cfg, td, jit_n, seed_after)
        return [idx, "jit-batch", err, t2_n, je_n]

# Extract the job index and human-readable case id for active-worker tracking and crash attribution.
def xaf_job_meta(job: list[Any]) -> list[Any]:
    idx = nth(1, job)
    cid = (nth(2, job) if al_eq(nth(0, job), sym("case")) else "jit-batch")
    return [idx, cid]

# Receive fuzz jobs from the coordinator, run each under xa-try, and send tagged results back until nil shutdown.
# !caps: (!actors !fs !exec !try)
def xaf_pool_worker_loop(parent: Pid, cfg: XafzCfg, td: str) -> Any:
    cont = (
        lambda __xar_m:
            (
                None
                if (__xar_m is None)
                else (lambda job: (
                    lambda tr:
                        (
                            lambda res:
                                (send(parent, cons(self(), res)), True)[-1]
                        )((
                                al_vec_get_or(tr, 1, None)
                                if (vecp(tr) and al_eq(al_vec_get_or(tr, 0, None), sym("ok")))
                                else (
                                    lambda meta:
                                        (
                                            lambda idx:
                                                (
                                                    lambda cid:
                                                        [idx, cid, ("fuzz worker exception: " + str(al_vec_get_or(tr, 1, None))), 0, 0]
                                                )(nth(1, meta))
                                        )(nth(0, meta))
                                )(xaf_job_meta(job))
                            ))
                )(xa_try((lambda : xaf_exec_pool_job(cfg, td, job)))))(__xar_m)
            )
    )(recv())
    if al_truthy(cont):
        return xaf_pool_worker_loop(parent, cfg, td)
    else:
        return None

# Actor entrypoint that reconstructs worker config from spawn arguments and enters the job loop.
# !caps: (!actors !fs !exec !try)
def xaf_pool_worker(parent: Pid, td: str, comp: str, opt_bin: str, eval_bin: str, ir_ver: str, ir_verify: bool, lean_tool: str, lean_bin: Any, lean_oracle: bool) -> Any:
    cfg = xaf_worker_cfg(comp, opt_bin, eval_bin, ir_ver, ir_verify, lean_tool, lean_bin, lean_oracle)
    return xaf_pool_worker_loop(parent, cfg, td)

# Spawn and monitor n worker actors for bounded parallel fuzz execution.
# !caps: (!actors !fs !exec !try)
def xaf_spawn_pool_workers(parent: Pid, n: int, td: str, cfg: XafzCfg, acc: XafzPidList) -> XafzPidList:
    if (n <= 0):
        return acc
    else:
        pid = spawn(
            xaf_pool_worker,
            [
                parent,
                td,
                cfg.get("compiler"),
                cfg.get("opt"),
                cfg.get("eval"),
                cfg.get("ir-verifier"),
                cfg.get("ir-verify"),
                cfg.get("lean"),
                cfg.get("lean-bin"),
                cfg.get("lean-oracle")
            ]
        )
        monitor(pid)
        return xaf_spawn_pool_workers(parent, al_wrap((n - 1)), td, cfg, cons(pid, acc))

# Prime each spawned worker actor with its first queued job (or nil if fewer jobs than workers).
# !caps: !actors
def xaf_dispatch_init(pids: XafzPidList, jobs: XafzJobList, pending: int, active: XafzActiveMap):
    if (pids is None):
        return (jobs, pending, active)
    elif (jobs is None):
        send(head(pids), None)
        return xaf_dispatch_init(tail(pids), None, pending, active)
    else:
        wpid = head(pids)
        job = head(jobs)
        send(wpid, job)
        return xaf_dispatch_init(tail(pids), tail(jobs), al_wrap((pending + 1)), map_put(active, wpid, xaf_job_meta(job)))

# Mark all remaining undispatched jobs as failed when no live workers remain after worker crashes.
def xaf_fail_queued(rem_jobs: XafzJobList, reason: Any, res_map: XafzPoolResMap) -> XafzPoolResMap:
    if (rem_jobs is None):
        return res_map
    else:
        meta = xaf_job_meta(head(rem_jobs))
        idx = nth(0, meta)
        cid = nth(1, meta)
        msg = ("fuzz worker crashed on " + cid + ": " + str(reason))
        return xaf_fail_queued(tail(rem_jobs), reason, map_put(res_map, idx, [cid, msg, 0, 0]))

# Coordinate worker completions, monitor 'down crash notices, and feed queued jobs until all results settle.
# !caps: !actors
def xaf_pool_loop(rem_jobs: XafzJobList, pending: int, res_map: XafzPoolResMap, active: XafzActiveMap) -> XafzPoolResMap:
    if (pending <= 0):
        return res_map
    else:
        wrap = recv()
        if (pairp(wrap) and al_eq(head(wrap), sym("down"))):
            wpid = nth(1, wrap)
            reason = nth(2, wrap)
            meta = al_map_get_or(active, wpid, None)
            if (meta is None):
                return xaf_pool_loop(rem_jobs, pending, res_map, active)
            else:
                idx = nth(0, meta)
                cid = nth(1, meta)
                msg = ("fuzz worker crashed on " + cid + ": " + str(reason))
                nactive = (map_del(active, wpid) if (wpid in active) else active)
                nrm = map_put(res_map, idx, [cid, msg, 0, 0])
                npend = al_wrap((pending - 1))
                if ((npend <= 0) and pairp(rem_jobs)):
                    return xaf_pool_loop(None, 0, xaf_fail_queued(rem_jobs, reason, nrm), nactive)
                else:
                    return xaf_pool_loop(rem_jobs, npend, nrm, nactive)
        else:
            wpid = head(wrap)
            res = tail(wrap)
            idx = nth(0, res)
            nactive = (map_del(active, wpid) if (wpid in active) else active)
            nrm = map_put(res_map, idx, tail(res))
            if (rem_jobs is None):
                send(wpid, None)
                return xaf_pool_loop(None, al_wrap((pending - 1)), nrm, nactive)
            else:
                njob = head(rem_jobs)
                send(wpid, njob)
                return xaf_pool_loop(tail(rem_jobs), pending, nrm, map_put(nactive, wpid, xaf_job_meta(njob)))

# Wrap curated --self-test cases into indexed actor pool jobs and pre-count expected Lean/IR checks.
def xaf_build_curated_jobs(cases: XafzJobList, idx: int, want_lean: bool, want_ir: bool, lean_cnt: int, ir_cnt: int, acc: XafzJobList):
    if (cases is None):
        return (reverse(acc), idx, lean_cnt, ir_cnt)
    else:
        c = head(cases)
        mode = nth(0, c)
        cname = nth(1, c)
        src = nth(2, c)
        job = [sym("case"), idx, cname, mode, src]
        nlean = (
            al_wrap((lean_cnt + 1))
            if (al_truthy(want_lean) and (al_num_eq(mode, 0) or al_num_eq(mode, 1)))
            else lean_cnt
        )
        nir = (al_wrap((ir_cnt + 1)) if al_truthy(want_ir) else ir_cnt)
        return xaf_build_curated_jobs(tail(cases), al_wrap((idx + 1)), want_lean, want_ir, nlean, nir, cons(job, acc))

# Pre-generate deterministic random fuzz programs into indexed actor pool jobs so parallelism preserves seed order.
def xaf_build_fuzz_jobs(i: int, total: int, idx: int, seed: int, want_lean: bool, want_ir: bool, lean_cnt: int, ir_cnt: int, acc: XafzJobList):
    if (i >= total):
        return (reverse(acc), idx, seed, lean_cnt, ir_cnt)
    else:
        mode = (i % 5)
        cid = ("fuzz_" + str(i))
        s2, src = xaf_gen_by_mode(seed, mode)
        job = [sym("case"), idx, cid, mode, src]
        nlean = (
            al_wrap((lean_cnt + 1))
            if (al_truthy(want_lean) and (al_num_eq(mode, 0) or al_num_eq(mode, 1)))
            else lean_cnt
        )
        nir = (al_wrap((ir_cnt + 1)) if al_truthy(want_ir) else ir_cnt)
        return xaf_build_fuzz_jobs(al_wrap((i + 1)), total, al_wrap((idx + 1)), s2, want_lean, want_ir, nlean, nir, cons(job, acc))

# Scan settled pool results in deterministic index order and return the first missing or failing case error.
def xaf_check_pool_cases(res_map: XafzPoolResMap, i: int, total: int) -> Any:
    if (i >= total):
        return None
    else:
        ent = al_map_get_or(res_map, i, None)
        if (ent is None):
            return ("missing pool result for case idx=" + str(i))
        elif (not (nth(1, ent) is None)):
            return nth(1, ent)
        else:
            return xaf_check_pool_cases(res_map, al_wrap((i + 1)), total)

# Run curated, random, and JIT-batch fuzz suites sequentially (--jobs 1).
# !caps: (!fs !exec)
def xaf_run_serial(cfg: XafzCfg, td: str, self_test: bool, count: int, jit_n: int):
    e_cur, lean_c0, ir_c0 = (
    xaf_run_curated_loop(cfg, td, xaf_curated_cases(), 0, 0)
    if al_truthy(self_test)
    else (None, 0, 0)
)
    if (not (e_cur is None)):
        return (e_cur, lean_c0, ir_c0, 0, 0)
    else:
        e_rnd, lean_c1, ir_c1, seed_after = xaf_run_fuzz_loop(cfg, td, 0, count, al_map_get_or(cfg, "seed", 1337), lean_c0, ir_c0)
        if (not (e_rnd is None)):
            return (e_rnd, lean_c1, ir_c1, 0, 0)
        else:
            e_jb, t2_n, je_n = xaf_run_jit_batch(cfg, td, jit_n, seed_after)
            if (not (e_jb is None)):
                return (e_jb, lean_c1, ir_c1, 0, 0)
            else:
                return (None, lean_c1, ir_c1, t2_n, je_n)

# Run curated, random, and JIT-batch fuzz suites across a bounded !actors worker pool with deterministic failure reporting.
# !caps: (!actors !fs !exec !try)
def xaf_run_parallel(cfg: XafzCfg, td: str, self_test: bool, count: int, jit_n: int, jobs: int):
    want_lean = al_map_get_or(cfg, "lean-oracle", None)
    want_ir = al_map_get_or(cfg, "ir-verify", None)
    seed0 = al_map_get_or(cfg, "seed", 1337)
    cur_jobs, idx1, lean_c0, ir_c0 = (
    xaf_build_curated_jobs(xaf_curated_cases(), 0, want_lean, want_ir, 0, 0, None)
    if al_truthy(self_test)
    else (None, 0, 0, 0)
)
    rnd_jobs, idx2, seed_after, lean_c1, ir_c1 = xaf_build_fuzz_jobs(0, count, idx1, seed0, want_lean, want_ir, lean_c0, ir_c0, None)
    case_jobs = append(cur_jobs, rnd_jobs)
    all_jobs = (cons([sym("jit"), idx2, jit_n, seed_after], case_jobs) if (jit_n > 0) else case_jobs)
    tot_jobs = xaf_list_len(all_jobs)
    if (tot_jobs <= 0):
        return (None, lean_c1, ir_c1, 0, 0)
    else:
        nw = xaf_min2(jobs, tot_jobs)
        pids = xaf_spawn_pool_workers(self(), nw, td, cfg, None)
        rem, pend, active = xaf_dispatch_init(pids, all_jobs, 0, {})
        res_map = xaf_pool_loop(rem, pend, {}, active)
        case_err = xaf_check_pool_cases(res_map, 0, idx2)
        if (not (case_err is None)):
            return (case_err, lean_c1, ir_c1, 0, 0)
        elif (jit_n <= 0):
            return (None, lean_c1, ir_c1, 0, 0)
        else:
            jres = al_map_get_or(res_map, idx2, None)
            if (jres is None):
                return ("missing pool result for jit-batch", lean_c1, ir_c1, 0, 0)
            elif (not (nth(1, jres) is None)):
                return (nth(1, jres), lean_c1, ir_c1, 0, 0)
            else:
                return (None, lean_c1, ir_c1, nth(2, jres), nth(3, jres))

# Print CLI usage, flags, and default sibling-binary paths for alien-fuzz.
# !caps: !io
def xaf_print_help() -> int:
    print("Alien Pure Differential Fuzzer + IR Verifier + Batch JIT + Lean 4 Oracle")
    print("")
    print("Usage: alien-fuzz [options]")
    print("  --seed <N>            PRNG seed (default: 1337)")
    print("  --count <K>           Full ELF/opt/eval/IR fuzz count (default: 15 self-test, 25 default)")
    print("  --jit-batch <N>       Fast batch JIT/GC64K/seccomp count (default: 40 self-test, 60 default; 0 disables)")
    print("  --jobs <N>            Parallel worker actors 1..16 (default: 6)")
    print("  --compiler <path>     Compiler binary (default: next to this executable: alien-compiler)")
    print("  --eval <path>         Evaluator binary (default: next to this executable: alien-eval)")
    print("  --opt <path>          Optimizer binary (default: next to this executable: alien-opt)")
    print("  --ir-verifier <path>  Live IR CFG verifier binary (default: next to this executable: alien-ir-verify)")
    print("  --ir-verify           Require live IR CFG verification on every full fuzz case")
    print("  --no-ir-verify        Disable live IR CFG verification")
    print("  --lean <path>         Lean extractor binary (default: next to this executable: alien-lean)")
    print("  --lean-bin <path>     Lean 4 binary (auto-detects PATH or ~/.local/lean4/bin/lean)")
    print("  --lean-oracle         Enable Lean 4 differential oracle")
    print("  --self-test           Run deterministic curated + random + batch JIT fuzz suite")
    print("  --help, -h            Show this help message")
    return 0

# Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
# resolved), never CWD-relative: running a tool inside an untrusted checkout must not
# execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
# Scan backward to find the last '/' separator in an absolute executable path.
def xaf_last_slash(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 47):
        return i
    else:
        return xaf_last_slash(s, al_wrap((i - 1)))

# Resolve the directory containing the running alien-fuzz binary via /proc/$PPID/exe.
# !caps: !exec
def xaf_self_dir() -> Any:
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
        i = xaf_last_slash(out, al_wrap((n - 1)))
        if (i > 0):
            return al_sub(out, 0, i)
        else:
            return "/"
    else:
        return None

# Construct a sibling binary path under the resolved executable directory.
def xaf_default_path(dir: Any, name: str) -> str:
    if (dir is None):
        return ""
    elif al_equal(dir, "/"):
        return ("/" + name)
    else:
        return (dir + "/" + name)

# Populate an unset tool-path config key with its default sibling executable path.
def xaf_fill_default(cfg: XafzCfg, key: str, name: str, dir: Any) -> XafzCfg:
    if (al_map_get_or(cfg, key, None) is None):
        return map_put(cfg, key, xaf_default_path(dir, name))
    else:
        return cfg

# Resolve sibling default paths for compiler, eval, opt, ir-verifier, and lean helper binaries.
# !caps: !exec
def xaf_fill_defaults(cfg: XafzCfg) -> XafzCfg:
    dir = xaf_self_dir()
    c1 = xaf_fill_default(cfg, "compiler", "alien-compiler", dir)
    c2 = xaf_fill_default(c1, "eval", "alien-eval", dir)
    c3 = xaf_fill_default(c2, "opt", "alien-opt", dir)
    c4 = xaf_fill_default(c3, "ir-verifier", "alien-ir-verify", dir)
    return xaf_fill_default(c4, "lean", "alien-lean", dir)

# Build the initial configuration map with default seed, concurrency, and unset tool overrides.
def xaf_default_cfg() -> XafzCfg:
    m = {}
    m_2 = map_put(m, "seed", 1337)
    m_3 = map_put(m_2, "count", None)
    m_4 = map_put(m_3, "jit-batch", None)
    m_5 = map_put(m_4, "jobs", 6)
    m_6 = map_put(m_5, "compiler", None)
    m_7 = map_put(m_6, "eval", None)
    m_8 = map_put(m_7, "opt", None)
    m_9 = map_put(m_8, "ir-verifier", None)
    m_10 = map_put(m_9, "ir-verify-mode", sym("auto"))
    m_11 = map_put(m_10, "ir-verify", None)
    m_12 = map_put(m_11, "lean", None)
    m_13 = map_put(m_12, "lean-bin", None)
    m_14 = map_put(m_13, "lean-oracle", None)
    m_15 = map_put(m_14, "self-test", None)
    m_16 = map_put(m_15, "help", None)
    return m_16

# Parse and validate alien-fuzz CLI flags into the configuration map.
def xaf_parse_args_loop(args: XafzStrList, cfg: XafzCfg) -> XafzOkAny:
    if (args is None):
        return cons(True, cfg)
    else:
        a = head(args)
        rem = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xaf_parse_args_loop(rem, map_put(cfg, "help", True))
        elif al_equal(a, "--seed"):
            if (rem is None):
                return cons(None, "missing value for --seed")
            else:
                v = xaf_parse_uint(head(rem))
                if ((v is None) or (v > 4294967295)):
                    return cons(None, ("invalid integer for --seed (expected 0..4294967295): " + head(rem)))
                else:
                    return xaf_parse_args_loop(tail(rem), map_put(cfg, "seed", v))
        elif al_equal(a, "--count"):
            if (rem is None):
                return cons(None, "missing value for --count")
            else:
                v = xaf_parse_uint(head(rem))
                if ((v is None) or (v > 1000000)):
                    return cons(None, ("invalid integer for --count (expected 0..1000000): " + head(rem)))
                else:
                    return xaf_parse_args_loop(tail(rem), map_put(cfg, "count", v))
        elif al_equal(a, "--jit-batch"):
            if (rem is None):
                return cons(None, "missing value for --jit-batch")
            else:
                v = xaf_parse_uint(head(rem))
                if ((v is None) or (v > 1000000)):
                    return cons(None, ("invalid integer for --jit-batch (expected 0..1000000): " + head(rem)))
                else:
                    return xaf_parse_args_loop(tail(rem), map_put(cfg, "jit-batch", v))
        elif al_equal(a, "--jobs"):
            if (rem is None):
                return cons(None, "missing value for --jobs")
            else:
                v = xaf_parse_uint(head(rem))
                if ((v is None) or (v < 1) or (v > 16)):
                    return cons(None, ("invalid value for --jobs (expected 1..16): " + head(rem)))
                else:
                    return xaf_parse_args_loop(tail(rem), map_put(cfg, "jobs", v))
        elif al_equal(a, "--compiler"):
            if (rem is None):
                return cons(None, "missing value for --compiler")
            else:
                return xaf_parse_args_loop(tail(rem), map_put(cfg, "compiler", head(rem)))
        elif al_equal(a, "--eval"):
            if (rem is None):
                return cons(None, "missing value for --eval")
            else:
                return xaf_parse_args_loop(tail(rem), map_put(cfg, "eval", head(rem)))
        elif al_equal(a, "--opt"):
            if (rem is None):
                return cons(None, "missing value for --opt")
            else:
                return xaf_parse_args_loop(tail(rem), map_put(cfg, "opt", head(rem)))
        elif al_equal(a, "--ir-verifier"):
            if (rem is None):
                return cons(None, "missing value for --ir-verifier")
            else:
                return xaf_parse_args_loop(tail(rem), map_put(cfg, "ir-verifier", head(rem)))
        elif al_equal(a, "--ir-verify"):
            return xaf_parse_args_loop(rem, map_put(cfg, "ir-verify-mode", sym("on")))
        elif al_equal(a, "--no-ir-verify"):
            return xaf_parse_args_loop(rem, map_put(cfg, "ir-verify-mode", sym("off")))
        elif al_equal(a, "--lean"):
            if (rem is None):
                return cons(None, "missing value for --lean")
            else:
                return xaf_parse_args_loop(tail(rem), map_put(cfg, "lean", head(rem)))
        elif al_equal(a, "--lean-bin"):
            if (rem is None):
                return cons(None, "missing value for --lean-bin")
            else:
                return xaf_parse_args_loop(tail(rem), map_put(cfg, "lean-bin", head(rem)))
        elif al_equal(a, "--lean-oracle"):
            return xaf_parse_args_loop(rem, map_put(cfg, "lean-oracle", True))
        elif al_equal(a, "--self-test"):
            return xaf_parse_args_loop(rem, map_put(cfg, "self-test", True))
        else:
            return cons(None, ("unknown argument: " + a))

# Strip trailing LF/CR bytes up to end using the shared right-scan helper.
def xaf_rstrip_nl_loop(s: str, end: int) -> str:
    hi = xaf_scan_right_while(s, end, 0, xaf_is_nl)
    if (hi <= 0):
        return ""
    else:
        return al_sub(s, 0, hi)

# Strip trailing newline bytes from a string.
def xaf_rstrip_nl(s: str) -> str:
    return xaf_rstrip_nl_loop(s, al_len(s))

# Create a private (umask 077) temporary workspace directory for per-run fuzz artifacts.
# !caps: !exec
def xaf_mktemp_dir() -> XafzOkStr:
    ex = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_fuzz.XXXXXXXX\""],
        ""
    )
    rc = nth(0, ex)
    td = xaf_rstrip_nl(nth(1, ex))
    if (al_num_eq(rc, 0) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47)):
        return cons(True, td)
    else:
        return cons(None, "failed to create private temporary directory")

# Remove the temporary fuzz workspace, print the timed PASS/SKIP/FAIL summary, and return the exit status.
# !caps: (!io !exec)
def xaf_cleanup_and_exit(td: Any, t0: Any, ok_p: Any, msg: str) -> int:
    _rm = (
        sys_exec(["/bin/rm", "-rf", "--", td], "")
        if ((not (td is None)) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47))
        else None
    )
    ms = xaf_ms_since(t0)
    if al_truthy(ok_p):
        if al_equal(ok_p, "skip"):
            print(("FUZZ PASSED WITH SKIPPED CHECKS (lean not found; Lean oracle NOT verified) (" + str(ms) + " ms): " + msg))
        else:
            print(("FUZZ PASS (" + str(ms) + " ms): " + msg))
        return 0
    else:
        print(("FUZZ FAIL (" + str(ms) + " ms): " + msg))
        return 1

# Standalone alien-fuzz entrypoint: parse flags, preflight tools, run serial/parallel fuzz suites, and report results.
# !caps: (!io !fs !exec !actors !try)
def xa_cli_main() -> int:
    t0 = sys_time_ns()
    pres = xaf_parse_args_loop(tail(sys_argv()), xaf_default_cfg())
    if (head(pres) is None):
        print(("alien-fuzz: error: " + tail(pres)))
        return 2
    else:
        cfg0 = xaf_fill_defaults(tail(pres))
        if al_truthy(cfg0.get("help")):
            return xaf_print_help()
        else:
            self_test = cfg0.get("self-test")
            raw_cnt = cfg0.get("count")
            count = ((15 if al_truthy(self_test) else 25) if (raw_cnt is None) else raw_cnt)
            raw_jb = cfg0.get("jit-batch")
            jit_n = ((40 if al_truthy(self_test) else 60) if (raw_jb is None) else raw_jb)
            lean_bin = xaf_resolve_lean(cfg0.get("lean-bin"))
            lean_skip = (al_or(cfg0.get("lean-oracle"), lambda: self_test) if (lean_bin is None) else None)
            _lsk = (print("[SKIP] Lean 4 differential oracle: lean not found") if al_truthy(lean_skip) else None)
            want_lean = (al_or(cfg0.get("lean-oracle"), lambda: self_test) if (not (lean_bin is None)) else None)
            ir_ver = cfg0.get("ir-verifier")
            ir_mode0 = cfg0.get("ir-verify-mode")
            ir_mode = (sym("on") if (al_truthy(self_test) and al_eq(ir_mode0, sym("auto"))) else ir_mode0)
            ir_avail = xaf_executable_p(ir_ver)
            want_ir = (True if al_eq(ir_mode, sym("on")) else (None if al_eq(ir_mode, sym("off")) else ir_avail))
            cfg1 = map_put(cfg0, "lean-bin", lean_bin)
            cfg2 = map_put(cfg1, "lean-oracle", want_lean)
            cfg = map_put(cfg2, "ir-verify", want_ir)
            comp = cfg.get("compiler")
            opt_bin = cfg.get("opt")
            eval_bin = cfg.get("eval")
            jobs = cfg.get("jobs")
            if (not al_truthy(xaf_file_exists_p(comp))):
                print(("alien-fuzz: compiler not found: " + comp))
                return 1
            elif (not al_truthy(xaf_file_exists_p(opt_bin))):
                print(("alien-fuzz: optimizer not found: " + opt_bin))
                return 1
            elif (not al_truthy(xaf_file_exists_p(eval_bin))):
                print(("alien-fuzz: evaluator not found: " + eval_bin))
                return 1
            elif (al_eq(ir_mode, sym("on")) and (not al_truthy(ir_avail))):
                print(("alien-fuzz: --ir-verify enabled but verifier not executable: " + ir_ver))
                return 1
            else:
                td_res = xaf_mktemp_dir()
                if (head(td_res) is None):
                    print(("alien-fuzz: " + tail(td_res)))
                    return 1
                else:
                    td = tail(td_res)
                    run_err, lean_c1, ir_c1, t2_n, je_n = (
    xaf_run_serial(cfg, td, self_test, count, jit_n)
    if (jobs <= 1)
    else xaf_run_parallel(cfg, td, self_test, count, jit_n, jobs)
)
                    if (not (run_err is None)):
                        return xaf_cleanup_and_exit(td, t0, None, run_err)
                    else:
                        cur_n = (xaf_list_len(xaf_curated_cases()) if al_truthy(self_test) else 0)
                        tot = al_wrap((al_wrap((cur_n + count)) + jit_n))
                        return xaf_cleanup_and_exit(td, t0, ("skip" if al_truthy(lean_skip) else True), ("cases=" + str(tot) + " curated=" + str(cur_n) + " random=" + str(count) + " seed=" + str(cfg.get("seed")) + " lean_oracles=" + str(lean_c1) + ("(SKIPPED: lean not found)" if al_truthy(lean_skip) else "") + " ir_verified=" + str(ir_c1) + " jit_batch=" + str(jit_n) + " tier2_seccomp=" + str(t2_n) + " jit_eval=" + str(je_n) + " mismatches=0 crashes=0"))

